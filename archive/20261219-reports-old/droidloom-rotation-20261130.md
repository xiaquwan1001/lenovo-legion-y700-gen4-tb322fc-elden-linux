# droidloom「旋转后 Android 分辨率 / 布局不对」定位（2026-11-30，子代理上机）

> 任务：定位 `droidloom 0.1.0-54` 上「横竖屏切换后 Android 分辨率与布局不对」，交付 **根因 + 可上机判据 + 上游 issue 草稿 + 本机最小修法可行性**。
> 边界：只做可回退的 cell 启停 / 输出旋转 / 输出 scale 归位；不刷机、不改内核、不重启设备、不装任何包、不解锁会话、不动 Mesa / phoc / 输入法。
> 结论分级：**[实测]** = 本机命令原始输出；**[静态]** = 源码行号；**[推断]** = 由前两者推出、本机未直接取证。

---

## 0. 一页结论

**根因（主）= Denial 的合成坐标系被「第一帧 configure」钉死，而 SurfaceFlinger 的坐标系跟着「最新一次 configure」走。旋转会改变画布尺寸，于是两边分道扬镳。**

| # | 判断 | 级别 | 一句话证据 |
|---|---|---|---|
| R1 | `graphics/droidloom-composer-aidl/src/denial.rs:452` → `pin_android_display_extent()`（`:1187` = `extent.get_or_insert(...)`）把 **Android 显示坐标系**冻在首个 configure；而 SF 侧的显示尺寸取自 `latest_configure()`（`service.rs:962-982`），且每次 configure 变化都用 `refresh()`（`service.rs:697-720`）重新 hotplug 让 SF 重读 ⇒ 第 2 次 configure 起两边坐标系不一致 ⇒ 合成被缩放到错误的像素空间 | [静态] | 两处源码对读；单测 `denial.rs:1206` 把这个错误假设写死 |
| R2 | 旋转**确实**会让 Android 显示区实时改变：`3040x1904 ⇄ 1904x3040`，**不需要重启 cell** | [实测] | 见 §2 表 B/D：`wlr-randr --transform` 后 `dumpsys window displays` 第 3 行立刻翻转 |
| R3 | 旋转**不会**重新 configure 已开的 App 窗口：窗口 bounds 留在旧方向；且 `window-policy-v1.json` 的 `windowed 1904x3040`（竖）在横屏画布上被 phoc 钳成 **634x634 逻辑 / 1902x1902 缓冲** 的方块 | [实测] | 见 §2 表 B/D + `mBounds=Rect(0,0-1902,1902)` |
| R4 | `droidloomctl restart`（父代理设想的 workaround）在本机 **ssh 上下文直接失败**：`pkexec … droidloom-package-helper setup … exit status: 127`；可用的等价物是 `systemctl --user restart droidloom.service` | [实测] | 见 §7 原始回执 |
| R5 | 「重启就能修」只对 R1 的**画布级**钉死成立（重启后 pin = 新画布 = SF 的坐标系，两边重新对齐）；对 R3 的窗口尺寸问题**无效**（重启后同一 App 仍是 `634x634 → 1902x1902`） | [实测] | 08:59 重启后 09:01:08 的新任务 configure 序列与重启前逐字相同 |

**一句话给产品**：旋转后 `Android 显示`（SF）已经翻成新方向，但 droidloom **合成器**还在按「cell 启动那一刻的画布」解释同一批图层，所以整屏内容被按旧宽高比缩放/裁切；**已开的 App 窗口还停在旧方向的尺寸**（横屏下还被窗口策略钳成方块）。重启 cell 能修前者，修不了后者。

**可见幅度未取证**：设备当前停在 greeter（锁屏），`grim` 只能抓到锁屏（§2 表 A 附截图），按纪律不擅自解锁；R1 的**像素级**后果（缩放比 = 新旧画布之比）为 [推断]，判据见 §4。

---

## 1. 代码面收全（先复核父代理的定位，再补全）

### 1.1 钉死点（父代理已定位，本轮逐行复核，成立）

```rust
// graphics/droidloom-composer-aidl/src/denial.rs:452  （apply_task_event）
if let AppliedDenialEvent::Configure { width, height, serial, .. } = &event {
    pin_android_display_extent(&mut task.android_display_extent, *width, *height)?;
    task.target_demand.configure(*serial);
}
// :1187
fn pin_android_display_extent(extent: &mut Option<(u32,u32)>, width: u32, height: u32) -> … {
    …
    extent.get_or_insert((width, height));   // ← 第一次之后再也不会更新
}
// :1135-1139 字段注释
/// SurfaceFlinger display space pinned by the first hotplug configure.
/// Denial may resize or scale the target independently, while Android
/// layer frames remain in this stable coordinate space.
// :1206 单测
fn android_display_extent_remains_the_hotplug_size() { … 480x800 之后 1264x2684 仍返回 480x800 }
```

### 1.2 消费者（`android_display_extent()` 只有两条）

| 位置 | 用途 |
|---|---|
| `denial.rs:784` (`submit_frame`) | 取 extent → 传给 `compose()` |
| `denial.rs:994` (`fn android_display_extent`) | 定义；`None` 时报 `"Android display extent is not configured"` |
| `gles.rs:319-330` (`compose_current`) | **唯一实际用法**：注释写「SF 仍按 hotplug 时的坐标空间描述图层」，然后把 `display_extent` 当作 `draw_layer(layer, display_width, display_height)` 的**裁剪空间除数** |
| `gles.rs:589-631` (`vertices`) | `left = 2*frame.left/target_width - 1`：`layer.display_frame`（SF 给的显示坐标）**除以 extent** 得到 clip space。extent 偏小 ⇒ 内容被放大并裁到左上角；extent 宽高比与 SF 不同 ⇒ 被拉伸 |

关键点：`vertices()` 里 `target_width/height` 参数名虽叫 target，实参是 **display_extent**，不是渲染目标尺寸（渲染目标尺寸只用于 `glViewport`）。所以 extent 错 = 合成尺度错，且**不报错**。

### 1.3 第二条更新路径（父代理问的那条）——**存在，而且是矛盾所在**

```rust
// graphics/droidloom-composer-aidl/src/service.rs:962-982
fn getDisplayAttribute(display, config, attribute) -> … {
    let configure = configured_display(&self.session, display)?;   // = latest_configure()
    DisplayAttribute::WIDTH  => configure.width,
    DisplayAttribute::HEIGHT => configure.height,
    …
}
// :1340-1348
fn configured_display(…) { … .composer_for_display(display)….latest_configure() … }

// :697-720  refresh()
/// SurfaceFlinger caches physical display modes. onRefresh alone redraws
/// layers without rereading the changed vsync period. Reannounce this
/// existing display so it reloads the mode while preserving its identity;
/// only changed host configures get here.
callback.onHotplugEvent(display, DisplayHotplugEvent::CONNECTED)?;   // ← 每次 configure 变化都重新 hotplug
callback.onRefresh(display)?;
```

`graphics/droidloom-transport/src/lib.rs:230` 里 `configure()` 每次都 **替换** `latest_configure`（不保留首个）。

触发链（`graphics/droidloom-composer-service/src/main.rs:351-372`）：

```rust
AppliedDenialEvent::Configure { width, height, .. } => {
    if coordinator.is_direct_task(object) {                 // ← App 任务走这条
        queue_window_command(TaskAction::Resize { width, height });   // 只改 Android 侧 task bounds
        return Ok(());
    }
    if lifecycle.is_connected(display)? { lifecycle.refresh(display)? }   // ← 显示区走这条：重 hotplug
    else { lifecycle.connect_display(display)? }
}
```

⇒ 对**显示区**（Android display 0，即 `composer_display=1` 这条非 direct 通道）：每次 configure 都让 SF 重读宽高；对 **App 任务**（`composer_display=2/3…`，direct）：configure 只变成 Android 侧 `TaskAction::Resize`，SF 把 task 子树按 1:1 渲进 Denial 窗口（`android/surfaceflinger/0001-droidloom-direct-denial-render-surface.patch`：`sourceCrop` = task bounds、`reqBufferSize = targetSize`、注释「Preserve 1:1 pixels」）。

**这就是根因的准确形态**：`denial.rs` 的「extent 永不变」假设（注释 :1135）与 `service.rs` 的「每次 configure 都让 SF 重读」实现在同一个进程里互相矛盾。前者来自上游把「extent = hotplug 尺寸、之后只是 host 侧 scale」当公理，后者恰恰在每次变化时把新尺寸告诉 SF。

### 1.4 configure 尺寸的来源（`graphics/droidloom-wayland` + `runtime/droidloom-window-policy`）

```rust
// main.rs:1056 configure_task()
let buffer_width  = scale_dimension(width, scale_120)?;      // 逻辑 × scale
…
// main.rs:1112 send_configure(object, serial, buffer_width, buffer_height,
//                              scale_120, FRACTIONAL_SCALE_DENOMINATOR,
//                              Transform::Normal, refresh)   // ← Transform 恒为 Normal
// main.rs:685-720 update_task_refresh(): refresh 未变就早退，不重发 configure
// main.rs:2497 transform_changed(): 空实现
// main.rs:771 reconfigure_bootstrap(): 用 host_canvas_size()（= oriented_output_size(mode, transform)）
// main.rs:2779 update_output():     reconfigure_bootstrap() + update_output_refreshes()
```

- `runtime/droidloom-window-policy/src/lib.rs:290-321 resolve_initial()`：`suggested_bounds` 或 `output_size(逻辑)` 作 bounds，desktop 会话用 `policy.default`（`windowed`），最后 `.clamped_to(bounds)`。
- 设备上 `~xuqianhui1001/.config/droidloom/window-policy-v1.json` = `default: windowed 1904x3040`（11-26 那轮留下的**竖屏**尺寸）。
- App 侧的初始 task bounds 由 `android/framework/droidloom-window-policy/java/…/DroidloomTaskShellCommand.java` 的 `--resolution`（可选）决定，缺省交给框架。
- 结论：**configure 的 width/height = 窗口缓冲尺寸（逻辑×输出 scale），不是 Android 显示尺寸**；`Transform` 永远是 `Normal`（即 droidloom 从不通过协议表达旋转）。

### 1.5 顺带发现的次要缺陷（与旋转耦合，但不是旋转特有）

`configure #1` 一直是在 **输出 scale 还是 1.0** 时发出去的，`#2` 才带上真实 scale（本机 3.0）：

```
08:55:49 configure=1 size=634x634    → configure=2 size=1902x1902     (×3.0)
08:58:20 configure=1 size=634x1013   → configure=2 size=1902x3039     (×3.0)
```

因为 `pin` 只吃 `#1`，**任何 scale≠1.0 的会话里 extent 天生就比 SF 的坐标系小一个 scale 倍**（本机 3×）。这解释了为什么 scale=1.0 的机器上上游单测与实机都「看起来没问题」。

---

## 2. 上机实测（原始读数）

身份纪律：所有 cell 命令一律 `sudo -u xuqianhui1001 env XDG_RUNTIME_DIR=/run/user/1001 …`（root 跑会写 `/root/.config/droidloom/`，静默失效——11-26 已踩）。

### 表 A：环境基线

| 项 | 值 | 命令 |
|---|---|---|
| 设备 | `elden 7.3.6-debug-vk189-suspend-ga6726a2def8f #4 aarch64`，uptime 12:50 | `ssh root@192.168.7.1 uname -a` |
| 包版本 | `/usr/share/droidloom/package.json` → `release: 54, version: 0.1.0` | `cat`（设备侧） |
| 输出 | `DSI-1`，模式 `1904x3040@165Hz`（preferred,current），`transform=90`，`scale=3.0`，`enabled` 到机时=**否**（DPMS 灭屏） | `wlr-randr --json` |
| 因此逻辑画布 | **3040x1904**（横），逻辑分辨率 1013x634 | `3040/3≈1013`、`1904/3≈634` |
| Android 显示 | `init=3040x1904 213dpi base=3040x1904 690dpi cur=3040x1904 app=3040x1904`，单显示 `mDisplayId=0` | `adb shell dumpsys window displays` |
| SF 只认一个 HWC 显示 | `Display 0 (HWC display 1)`、`Display 0 (physical, "Primary display")` | `adb shell dumpsys SurfaceFlinger` |
| 属性 | `ro.vendor.droidloom.surfaceflinger_tasks=true`、`..._direct=true` | `adb shell getprop` |
| 会话模式 | `Droidloom session mode: desktop`（非 Mobile ⇒ window-policy 用 `default`，不走 `fit_output`） | journal |
| grim | 锁屏遮挡：整屏黑 + 中央 spinner，3040x1902（=1013×3 / 634×3 的取整），**看不到 App** | `grim -` → 本地查看（未落盘设备） |

### 表 B：旋转 + 启动顺序矩阵（同一 cell 进程 `droidloom-wayland[420428]`，08:54:55 起）

| 步 | 动作 | host transform | Android display 0 | 已开窗口 `mBounds` | 新增 configure 行 |
|---|---|---|---|---|---|
| A | 起 cell（横） | 90 | `3040x1904` | — | — |
| A' | `launch com.android.settings` | 90 | `3040x1904` | `Rect(0,0-1902,1902)`（settings）+ `Rect(0,0-3040,1904)`（4 个系统层） | `#1 634x634` → `#2 1902x1902` |
| B | `wlr-randr --output DSI-1 --transform normal` | normal | **`1904x3040`**（实时变） | settings 仍 `1902x1902` | **无** |
| C | `launch com.android.documentsui`（竖屏下新开） | normal | `1904x3040` | documentsui `Rect(0,0-1902,3039)`；settings 仍 `1902x1902` | `#1 634x1013` → `#2 1902x3039` |
| D | `wlr-randr --output DSI-1 --transform 90`（转回横） | 90 | **`3040x1904`**（实时变回） | documentsui **仍 `1902x3039`（竖的窗口留在横屏里）**；settings 仍 `1902x1902` | **无** |

> 表 B 的三条硬结论：① Android 显示区**随旋转实时变**（B、D 两次都变，未重启 cell）；② 已开窗口**不重新 configure**（B、D 都没有新 configure 行）；③ 窗口尺寸与方向无关地由 `window-policy 1904x3040` 决定，横屏下被钳成 **方块**。

原始命令（每条可复跑）：

```sh
U="sudo -u xuqianhui1001 env XDG_RUNTIME_DIR=/run/user/1001"
$U WAYLAND_DISPLAY=wayland-0 wlr-randr --output DSI-1 --transform normal   # 或 90
$U WAYLAND_DISPLAY=wayland-0 wlr-randr --json | python3 -c 'import json,sys;d=json.load(sys.stdin)[0];print(d["transform"],d["scale"],d["enabled"])'
$U adb shell "dumpsys window displays | sed -n 3p"
$U adb shell "dumpsys window windows | grep -oE 'mBounds=Rect\([^)]+\)' | sort | uniq -c"
journalctl -b --no-pager _UID=1001 | grep "composition targets" | tail -4
```

### 表 C：`restart` 前后（验证「首帧钉死 / 重启能否修」）

| 时刻 | 动作 | configure 序列（新任务） | `mBounds` |
|---|---|---|---|
| 08:55:49 | 重启前 launch settings | `634x634` → `1902x1902` | `1902x1902` |
| 09:01:08 | `systemctl --user restart droidloom.service` 之后 launch settings | **`634x634` → `1902x1902`（逐字相同）** | `1902x1902` |

⇒ 重启**不会**改变「#1 用 scale=1.0、#2 才带 scale」的序列，因此 R1 在 App 通道上的 scale 倍差重启也修不掉；重启修的是**显示区**那条通道的画布钉死（重启后 display 0 的尺寸与 pin 重新一致）。

### 表 D：`droidloomctl restart` 失败回执（原文）

```
This incident has been reported.
Droidloom package setup failed: "/usr/bin/pkexec" "/usr/lib/droidloom/droidloom-package-helper" "setup"
  "--uid" "1001" "--data-home" "/home/xuqianhui1001/.local/share"
  "--state-home" "/home/xuqianhui1001/.local/state" failed: exit status: 127
droidloomctl: Droidloom setup did not complete; the runtime was not started
```

`pkexec` 与 helper 都在（`/usr/bin/pkexec`、`/usr/lib/droidloom/droidloom-package-helper`，755），从 root 的 ssh 会话里 `sudo -u` 过去没有 polkit agent，set-up 阶段直接 127 ⇒ **cell 未被停止**（旧进程 `420428` 仍在，`droidloomctl status` = running）。随后 `systemctl --user restart droidloom.service` 生效（新 pid `430833`）。

---

## 3. 根因分解

| 层 | 内容 | 影响面 | 级别 |
|---|---|---|---|
| **R1（主因）** | `android_display_extent` = 首个 configure，永不更新（`denial.rs:452/1187`）；SF 的显示尺寸 = `latest_configure` 且每次变化都重 hotplug（`service.rs:697-720/962-982`）⇒ 除数 ≠ 坐标系 | **整块 Android 显示区**（composer display 1 / Android display 0）在旋转后按旧画布解释新图层：整屏被缩放 + 宽高比错 + 裁切，直到 cell 重启 | [静态] + [实测：坐标系确实变] / 像素后果 [推断] |
| **R1'（Scale 变种）** | `#1` 在 scale=1.0 时发出、`#2` 才带 3.0 ⇒ 即便不旋转，pin 也小 3× | 显示区；若走 GLES fallback 的 App 通道同理 | [实测：序列]/[静态：pin 只吃 #1] |
| **R2（旋转特有·窗口）** | 旋转不重发 task configure：`update_task_refresh` 只在 refresh 变时重发（`main.rs:685-720`）、`transform_changed` 空实现（`main.rs:2497`）、phoc 也不会重排浮动窗 | 已开的每个 App：窗口留在旧方向 | [实测：表 B 的 B、D 无新增 configure] |
| **R3（配置层）** | `window-policy-v1.json` = `windowed 1904x3040`（竖）+ desktop 会话不走 `fit_output` ⇒ 横屏下 phoc 钳成 634x634 逻辑 / 1902x1902 缓冲的**方块** | 横屏下每个新开 App 都是方块（"分辨率不对"的另一半） | [实测] |

**为什么用户说「旋转后」**：横→竖时画布 3040x1904→1904x3040（R1 触发，整屏错），同时已开窗口不动（R2）；竖→横时窗口被策略钳成方块（R3）。三者叠在一起就是「分辨率和布局都不对」。

---

## 4. 可上机判据（父代理/后续 lane 直接照抄跑；需要**已解锁**会话才能拍可见结论）

### 4.1 数值判据（锁屏也能跑，已在 §2 验证）

| 判据 | 期望（无 bug） | 现在（有 bug） |
|---|---|---|
| J1 `dumpsys window displays` 第 3 行在旋转后是否翻转 | 翻转（**已验证会翻**） | — 说明 SF 侧是好的，问题在合成器 |
| J2 `journalctl … grep "composition targets"`，同一任务 `configure=1` 与 `configure=2` 的 size 是否相等 | 应当相等（或至少逻辑尺寸相等） | `634x634` vs `1902x1902`、`634x1013` vs `1902x3039` ⇒ **不符** |
| J3 旋转后是否出现新的 configure 行（针对已开窗口） | 出现（窗口按新方向重配） | **不出现** ⇒ R2 |
| J4 `mBounds` 宽高比 vs 当前 `wlr-randr` 画布宽高比 | 一致 | 横屏下 `1902x1902`（方块）；竖转横后 `1902x3039`（竖窗留横屏）⇒ 不符 |

### 4.2 决定性 A/B（需解锁；只读 + 可回退）

1. **scale=1.0 对照**（关掉 R1' 的 3× 因子）：
   ```sh
   $U WAYLAND_DISPLAY=wayland-0 wlr-randr --output DSI-1 --scale 1
   $U droidloomctl window-mode fit-output        # 只在用户配置里，事后可改回 windowed
   $U systemctl --user restart droidloom.service
   # 开 App，记录 J2：此时 configure#1 应等于 #2
   ```
   若 J2 变「相等」而旋转后仍然错 ⇒ 只剩 R1 的画布通道 + R2；若 J2 仍不等 ⇒ 还有第三个 scale 时序问题。
   **回退**：`wlr-randr --output DSI-1 --scale 3`；`droidloomctl window-mode windowed --width 1904 --height 3040`（以用户 1001 身份）。
2. **R1 直证**（最想拿到的一张图）：
   ```sh
   # 解锁后，横屏开一个 App，记 grim 图；wlr-randr --transform normal；再 grim
   $U WAYLAND_DISPLAY=wayland-0 grim -   # 完全填充的 App 在旋转后应保持正确比例；现在预期被拉伸/裁切
   $U systemctl --user restart droidloom.service   # 重启后同一 App 应恢复正常 ⇒ R1 分类成立
   ```
   判读：**旋转后错、重启后对** ⇒ R1（画布通道钉死）；**旋转后错、重启仍错** ⇒ 主要矛盾在 R2/R3。

### 4.3 否证条件（避免自欺）

- 若 J1 显示旋转后 display 0 **不**翻转 ⇒ R1 不成立（但我这轮两次都翻转了）。
- 若在已解锁会话里旋转后画面**完全正确**、重启后也一致 ⇒ `android_display_extent` 实际未被合成路径使用（可能 fallback 未启用），则根因只剩 R2/R3。
- 若把 `surfaceflinger_tasks`/`_direct` 任一关掉后现象消失 ⇒ 说明走的是另一条渲染路径，需重画结论（**不要**在本轮改这两个属性）。

---

## 5. 上游 issue 草稿（**不发送**，供用户/父代理裁决后提交）

> **Title**: Rotation (host output transform change) leaves the Android display composited in the previous display space until the cell restarts
>
> **Repo**: `denialwm/droidloom` · **Version**: `0.1.0-54` (aarch64, phoc 0.59-rc1 host, `transform=90`, `scale=3.0`, panel 1904x3040)
>
> **What happens**
> With the cell already running, rotating the host output (`wlr-randr --output DSI-1 --transform normal|90`) updates Android's display geometry live — `dumpsys window displays` flips `init/cur/app` from `3040x1904` to `1904x3040` and back with no cell restart — but the composited screen keeps the **previous** display space: content is scaled/clipped by the ratio of the old canvas to the new one (aspect flipped). Restarting the cell restores a correct composition, which points at state frozen at the first hotplug configure.
>
> **Where**
> - `graphics/droidloom-composer-aidl/src/denial.rs:452` → `pin_android_display_extent(&mut task.android_display_extent, width, height)`
> - `graphics/droidloom-composer-aidl/src/denial.rs:1187` — `extent.get_or_insert((width, height))` (first configure wins, forever)
> - `graphics/droidloom-composer-aidl/src/denial.rs:1135-1139` — "SurfaceFlinger display space pinned by the first hotplug configure … layer frames remain in this stable coordinate space"
> - `graphics/droidloom-composer-aidl/src/denial.rs:1206` — `android_display_extent_remains_the_hotplug_size` encodes that assumption
> - `graphics/droidloom-composer-aidl/src/gles.rs:319-330` + `:589-631` — the pinned extent is the divisor that maps `LayerDisplayFrame` into clip space
> - **Contradiction**: `graphics/droidloom-composer-aidl/src/service.rs:962-982` reports display WIDTH/HEIGHT from `latest_configure()`, and `service.rs:697-720` (`refresh()`) re-announces `onHotplugEvent(CONNECTED)` on *every changed host configure* so SurfaceFlinger reloads the mode. So SurfaceFlinger does **not** stay in the first-configure space.
>
> **Minimal reproduction (host, no Android changes)**
> 1. Start the cell in landscape (`wlr-randr --output DSI-1 --transform 90`), launch any app.
> 2. `wlr-randr --output DSI-1 --transform normal` (or 90, either direction).
> 3. `adb shell dumpsys window displays` → Android display flips orientation immediately.
> 4. `journalctl --user -b | grep "composition targets"` → no new configure for the open task.
> 5. Screen content is composed in the old space (fix by restarting the cell).
>
> **Expected semantics (our reading of the code)**
> Either
> (a) the composition space must follow the configure whose generation the frames belong to (key `android_display_extent` by `configure_serial`, or simply use the latest configure for the display channel), or
> (b) if holding a stable space is intentional (to let the host scale a fixed Android resolution into a resizable window), the display space must be a **separate, explicit** field on `DenialMessage::Configure` — today the only width/height on the wire is the *window buffer* size, and SurfaceFlinger is told it is the display size (`getDisplayAttribute`), so the two meanings cannot be told apart.
> Also worth deciding: who is responsible for Android-side rotation when the host transform changes — the host currently sends `Transform::Normal` unconditionally (`graphics/droidloom-wayland/src/main.rs:1112`) and `transform_changed` is a no-op (`:2497`), while Android's display geometry does follow the rotation through the bootstrap/canvas configure.
>
> **Secondary observation (same class, no rotation needed)**: the first configure is emitted while the output scale is still 1.0 and the second one carries the real scale (`634x634` → `1902x1902`, `634x1013` → `1902x3039` with `scale=3.0`), so on any fractional/super-scaled host the pinned extent is off by the output scale factor even without rotating.
>
> **We are willing to submit an MR** with (a) + a regression test that drives two configures with different sizes and asserts the composition divisor follows the one that faces SurfaceFlinger, plus a note in `KNOWN_ISSUES.md`. We can also test on this device (Xiaomi Pad 6-class, aarch64, phoc, 1904x3040) and attach before/after captures.

---

## 6. 本机最小修法可行性（**只评估，未改代码**）

### 6.1 路线 (i)：把 `pin_android_display_extent` 改成「跟着 configure 走」

| 项 | 评估 |
|---|---|
| 要碰的 crate | 仅 `graphics/droidloom-composer-aidl`：`src/denial.rs`（452 的调用点、1135-1140 字段注释、1187 的实现、1206 的单测）、`src/gles.rs:319-330` 的注释。**不动协议、不动 Android 侧补丁、不动 wayland 侧** |
| 最干净的最小改法 | 把 extent 存进 `HostRenderTarget`（已有 `configure_serial`），合成时用**该帧所属 generation** 的 extent；或退一步：显示通道（非 direct）直接用 `latest_configure()`，direct 任务保持现状（它由 SF 1:1 渲染，用不到 extent） |
| 判据 | ① 单测：把 `android_display_extent_remains_the_hotplug_size` 反转成「第二个 configure 生效」，新增「同一 task 两次 configure 后合成除数 = 后者」；② `cargo test -p droidloom-composer-aidl`（主机侧，无需设备）；③ 上机：§4.2 的「旋转后 grim」+ J2；④ 回归：`journalctl` 不得出现 `composition failed` / `Android display extent is not configured` |
| 风险 | · 若上游确实想保留「host 独立缩放」语义（把固定 Android 分辨率塞进可变窗口），直接跟最新 configure 会**拿走**这个能力——但当前没有任何 host 侧代码传第二个坐标系，所以现在等于「没有这个功能，只有这个 bug」；· 混合 generation 的 in-flight 帧（`register_render_target` 带 `configure_serial`）必须按 generation 取 extent，否则会引入新的撕裂/错帧；· 需要同时决定 `Transform::Normal` 硬编码是否要改（否则 Android 侧仍由画布变化驱动、而非协议驱动） |
| 工作量 | 代码 1-2 小时 + 单测；上机验证 30 分钟（一条 rotate+grim A/B）。**不需要动 `patches/local/` 或 `packaging/`**，可作为本地补丁串在 `build/droidloom-54-src` 上重编 `droidloom-composer` 组件 |

**注意**：这条修的是 R1/R1'。R2（窗口不重配）与 R3（策略尺寸）**不在同一条补丁里**，见 6.2。

### 6.2 纯用户侧 workaround

| 方案 | 能否接受 | 代价 |
|---|---|---|
| 旋转后 `systemctl --user restart droidloom.service` | **能修 R1**（画布重新 pin），修不了 R2 的旧窗口（重启会把任务全销毁重建，等于间接修了） | 40 s 左右；`droidloomctl restart` **本机不可用**（pkexec 127），必须用 systemctl 形式；中断前台 App 状态 |
| 旋转后重开当前 App | 修该 App 的 R2；R1 仍在（整屏坐标系还是旧的） | 秒级，但如果 R1 成立则「重开也没用」⇒ 判据见 §4.2 |
| 把 `window-policy-v1.json` 改成 `fit-output`（或跟随方向的尺寸） | 修 R3（横屏下不再出方块） | 一次写用户配置；`droidloomctl window-mode fit-output`，以用户 1001 身份；本机 **未改**（属用户配置，见边界） |
| 把输出 scale 设回 1.0 | 消掉 R1' 的 3× 因子 | 改变整机 UI 尺寸与 dpi 设定（690 是 11-26 为手机档调的），**不建议**单方面改 |

**建议给用户的短期操作**：横竖切换后如果画面比例不对 → 用桌面重开 App 试一次；仍不对 → `systemctl --user restart droidloom.service`（**不要**用 `droidloomctl restart`），等 40 s 重开 App。

---

## 7. 设备动作与回退记录（可复核）

| # | 动作 | 回退 | 结果 |
|---|---|---|---|
| 1 | 只读巡检：`droidloomctl status`、`wlr-randr --json`、`dumpsys window displays/display/windows`、`dumpsys SurfaceFlinger`、`getprop`、`/sys/class/drm/card0-DSI-1/{status,enabled}`、`/etc/droidloom/cell.json`、`~xuqianhui1001/.config/droidloom/window-policy-v1.json` | — | 全部只读 |
| 2 | `wlr-randr --output DSI-1 --on`（来机时 DPMS 灭屏，取不到 transform） | 靠 DPMS 自灭 | **同一分钟内 greeter 的 phoc 重启了一次（logind 新 greeter 会话 828，08:54:20），cell 随之停**；原因未定（可能与 `--on` 相关），记录在此 |
| 3 | `systemctl --user start droidloom.service` | `stop` | `Android is ready` |
| 4 | `launch com.android.settings` / `launch com.android.documentsui` | `adb shell am force-stop <pkg>`（已做） | 表 B/C 数据 |
| 5 | `wlr-randr --transform normal` → `--transform 90` | 已回 `90`（= 来机状态） | 表 B |
| 6 | `wlr-randr --scale 1` → `--scale 3` | 已回 `3`（= 来机状态） | 那次 scale 切换后 configure 又变（`#3 634x634`、新任务 `#1 634x1013` + `mBounds 948x1013`），说明 scale 变化也会触发重配 ⇒ J2 判据在 scale 切换后同样成立 |
| 7 | `droidloomctl restart`（失败，见 §2 表 D） | 无需（未停 cell） | pkexec 127 |
| 8 | `systemctl --user restart droidloom.service` | — | 新 `droidloom-wayland[430833]`，`Android is ready` |
| 9 | 收尾核对 | — | `transform 90 / scale 3.0 / enabled: yes`；`cell u1001 is running … Android is ready`；`dumpsys window displays` = `3040x1904`；两个 App 已 `am force-stop` |

未做（按边界）：不改 phoc/wlroots/Mesa/OSK、不装包、不写 `packaging/`、`patches/local/`、不提交 git、不解锁会话、不发上游 issue、不跑全仓 grep。

---

## 8. 下一步（分组）

**需要用户账号 / 已解锁会话**
1. §4.2 的两张 grim 对照（旋转前 / 旋转后 / 重启后），确认 R1 的**可见**幅度，并顺便给上游 issue 附图。
2. 决定 `window-policy-v1.json` 是否改成 `fit-output` 或按方向切换（R3）。

**需要设备写（本 lane 未做）**
3. 按 §6.1 打最小补丁 → 本地重编 `droidloom-composer`（不改打包）→ 上机 A/B（J1~J4 + grim）。
4. 若走「explicit display space」方案，需要同时改 `droidloom-denial-protocol`（加字段）与 Android 侧补丁 —— 属协议变更，另立 lane。
5. `droidloomctl restart` 的 pkexec 127 值得单独记一条 PITFALLS（ssh/非 polkit 会话下不可用；workaround = `systemctl --user restart droidloom.service`）。
