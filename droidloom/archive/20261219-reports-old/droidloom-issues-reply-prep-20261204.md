# droidloom issue 回复备料（#74 / #79 / #58）— 2026-12-04
> 性质：**只备料，零外发**。三节都不许发，等 L0 拿到 58 设备读数。
> 出处：archive/20261219-reports-old/droidloom-rebase-58-20261204.md（lane H）、archive/20261219-reports-old/droidloom-58-device-20261204.md（L0 上机首轮）

## §0 公共事实（三节共用，引用一次就够）

| 事实 | 读数（命令或报告指针） |
|---|---|
| 设备现态 = **55 健康（回滚后读数）** | `droidloomctl status` = `Android is ready`、`adb devices` = `10.177.0.2:5555 device`、`systemctl --failed` 空、`package.json release=55`（archive/20261219-reports-old/droidloom-58-device-20261204.md §2.1；release 读数命令 = `grep -o '"release": [0-9]*' /usr/share/droidloom/package.json`） |
| 58 已有出件（我方 rebase 编译） | 3 件：`droidloom-supervisor` `116bf3b6…bc7ce3`、`droidloomd` `15ff1d32…f2e228`、`droidloom-wayland` `53e3ed16…82ffeb`，max GLIBC 2.39 ≤ 设备 2.41（out/droidloom-58/runtime-bins/SHA256SUMS；archive/20261219-reports-old/droidloom-rebase-58-20261204.md §4.2/§4.3） |
| 上游 58 已含的 4 条 → 我方退役 | `63d0443`（composer extent 跟随 configure）⇒ 我方 T73/D24-0001 旋转补丁退役；`e22c6ff`（runuser 在 /usr/sbin）⇒ 我方 004 退役；`55ceff2`（SystemUI 重新加入已禁用网络，Fixes #48）⇒ 我方 001 WifiProvisioning 退役；`d6a695d`（stop 用 SIGKILL 不等 10 s）⇒ 我方 002 去 `--forward-signals` 退役（archive/20261219-reports-old/droidloom-rebase-58-20261204.md §1、§2） |
| 58 上机首轮结果 | 官方 runtime+image + 我方 3 件 ⇒ **判据 1/2/7 FAIL → 自动回滚**；supervisor 起来了（ADB connected、cgroup delegated、native Drm）但 Android 框架没到 ready；成因未定（官方-only 对照被 ssh 超时中断，未得读数）（archive/20261219-reports-old/droidloom-58-device-20261204.md §1、§2） |
| 我方 rebase 分支 | `elden-rebase-58` = 上游 `250fe9d`（Package release 58）+ 3 个 `local:` 提交：`bb87c30`（lease host resolvers）、`90f3877`（text input 抑制 disable）、`493b8f5`（键路由）（`git log --oneline -4 elden-rebase-58`；archive/20261219-reports-old/droidloom-rebase-58-20261204.md §0/§3） |

---

## §1 `#74`「Host OSK keys are dropped…」

### 1.1 作者原话（逐字引用，2026-12-03 前后，摘自 lane H §6）

> *"Could you retest on release 57? If backspace still goes nowhere, a `WAYLAND_DEBUG=1` capture of the tap and the key would show which surface phoc gives the key to."*

### 1.2 我方现态读数（能答什么）

- 已 rebase 到 **58**（= 57 的严格超集，58 只多 7 个提交、无 55→58 ABI/协议变更），不是只测 57（archive/20261219-reports-old/droidloom-rebase-58-20261204.md §0.1）。
- 我方本地补丁里确有一条改键路由：`key_target() = focused.or(text_input.entered)`，三处键盘回调改用它（`493b8f5`）；另有 `90f3877` 抑制宿主表面仍 `entered` 时的 `zwp_text_input_v3.disable()`（archive/20261219-reports-old/droidloom-rebase-58-20261204.md §2 #1/#3）。
- `cargo test -p droidloom-wayland` 117 passed，含 `t38_withholds_disable_while_entered_and_holds_state`（archive/20261219-reports-old/droidloom-rebase-58-20261204.md §4.4）。
- 但 **58 上机首轮失败已回滚**，复测读数一条都还没有（archive/20261219-reports-old/droidloom-58-device-20261204.md §1）。

### 1.3 待补读数（等 L0 拿到 58 设备读数；下表命令由 **L0 执行**，本文件不执行）

| 读数 | 采集命令（L0 执行） | lane H 段号 |
|---|---|---|
| tap 段 + key 段 WAYLAND_DEBUG 原文 | `systemctl --user set-environment WAYLAND_DEBUG=1` → 重启 cell → `journalctl --user -u droidloom.service -f -o cat > /root/dl58-wayland-debug.log`，真手指 tap 输入框 + 点 OSK ⌫（两段打点），收 `journalctl --user -u droidloom.service --since '-5 min' -o cat` 后 grep `zwp_text_input_v3.*(enable\|disable\|commit)` 与 `wl_keyboard.*(enter\|leave\|key)` | §5.3 |
| 键码读数（14 vs 174） | 上段日志里 `wl_keyboard@K.key (serial, time, 14, 1)`；同段有无 174 | §5.3 |
| 号段框字符数前后 | `adb -s 10.177.0.2:5555 shell 'uiautomator dump /sdcard/u.xml && cat /sdcard/u.xml'`（tap 前后各一次） | §5.3 |
| 对照（物理键盘通道） | 设备上 `ydotool key 14:1 14:0` 仍能删一位 | §5.3 |
| droidloomctl 日志 | `droidloomctl logs -n 300 > /tmp/dl58-ctl-logs.txt` | §5.3 |
| Android 侧输入 | `adb -s 10.177.0.2:5555 shell 'dumpsys input \| head -80'` | §5.3 |

### 1.4 回复要点（3 行）

- 已按作者建议复测，基线取 release 58（57 的严格超集，`63d0443`/`e22c6ff` 均在）；随附 tap 段 + key 段两段 `WAYLAND_DEBUG=1` 原文，直接回答「which surface phoc gives the key to」（`enter` 落在哪个 surface、键码 14 还是 174）。
- 我方本地有一条键路由补丁（`key_target() = focused.or(text_input.entered)`）：若 58 上仍需它，说明 phoc 的 `wl_keyboard.enter` 未跟随触摸表面，可作 phoc 侧现象的实证；若 58 上不需要，我们当场退役该补丁并在 issue 写明。
- AI 披露句落位：开头首行之后（"Written with AI assistance; the author reviewed every line, the measurements and decisions are ours."），先披露再给读数。

### 1.5 状态：**等 L0 拿到 58 设备读数后才可发**

---

## §2 `#79`「Rotation stretches composited display…」

### 2.1 作者原话（逐字引用，摘自 lane H §6）

> *"we took your change (`63d0443`, credited), in release 57 … Could you post a screenshot of the stretch on phoc, with `droidloomctl logs -n 300` and `WAYLAND_DEBUG=1` output of the presenter around the rotation?"*

### 2.2 我方现态读数（能答什么）

- 从源码核对 `63d0443` 已在 58 生效：`set_android_display_extent` + `*extent = Some(...)`（archive/20261219-reports-old/droidloom-rebase-58-20261204.md §2 #7）。
- 我方 T73 旋转补丁因此退役（上游已含同一行修法并加了 `gles.rs` 侧配套）（archive/20261219-reports-old/droidloom-rebase-58-20261204.md §3）。
- 接受作者解释（该 GLES pass 只画 bootstrap display）；我方 54 期残余现象（旋转后已开窗口保持旧 bounds）重新归类为 **phoc 不给 maximized 窗口发 configure**，非 composer extent（archive/20261219-reports-old/droidloom-rebase-58-20261204.md §6）。
- 58 上机尚未成功（回滚 55），旋转复测读数一条都没有（archive/20261219-reports-old/droidloom-58-device-20261204.md §1）。

### 2.3 待补读数（L0 执行，本文件不执行）

| 读数 | 采集命令（L0 执行） | lane H 段号 |
|---|---|---|
| 旋转前/后截图各一张 | 设备上 `grim /tmp/rot-before.ppm`（旋转前）→ 旋转 → `grim /tmp/rot-after.ppm`（判据 = 旋转后是否仍非等比） | §5.4 |
| `droidloomctl logs -n 300`（旋转窗口内） | `droidloomctl logs -n 300 > /tmp/dl58-rot-logs.txt` | §5.4 |
| 旋转时刻 WAYLAND_DEBUG presenter 段 | `WAYLAND_DEBUG=1` 下抓 journal，看 `xdg_toplevel.configure` 宽高是否变化 + `wl_output` 旋转事件 | §5.4 |
| `wlr-randr` transform | `wlr-randr`（旋转前后各一次，记录 transform 值） | §5.4 |
| Android 侧显示 | `adb -s 10.177.0.2:5555 shell 'dumpsys window displays \| head -40'`（旋转前后各一次） | §5.4 |
| maximized 窗口是否收到 configure | 上 WAYLAND_DEBUG 段内判定：旋转后收到新 `configure` 仍拉伸 ⇒ 另有原因；没收到 ⇒ 归 phoc | §5.4 |

### 2.4 回复要点（3 行）

- 确认 `63d0443` 在 58 上生效（源码核对 `set_android_display_extent` + `*extent = Some(...)`），我方本地同名补丁已退役；接受作者解释（GLES pass 只画 bootstrap display）。
- 旋转复测读数随附：截图 2 张、`droidloomctl logs -n 300`、presenter 段 `WAYLAND_DEBUG=1` 原文、`wlr-randr` transform 与 `dumpsys window displays` 前后对照；并给「maximized 窗口旋转后是否收到 configure」的判定。
- AI 披露句落位：开头首行之后，先披露再给读数与截图说明。

### 2.5 状态：**等 L0 拿到 58 设备读数后才可发**

---

## §3 `#58`（六项清单）

### 3.1 作者原话（逐字引用，摘自 lane H §6）

> *"We took the `runuser` path fix (`e22c6ff` …), in release 57. The others need a device and some thought each: stop without `--forward-signals` …, host resolvers in the lease, start on launch/install, ready = user 0 unlocked, the APK desktop entry and hiding loop devices."*

### 3.2 我方现态读数（能答什么）

- **runuser**：58 官方 helper 自带（`strings /usr/lib/droidloom/droidloom-package-helper | grep -c /usr/sbin/runuser` = 1）⇒ 我方 004 退役（archive/20261219-reports-old/droidloom-rebase-58-20261204.md §2 #6）。
- **stop without `--forward-signals`**：上游 58 的 `d6a695d` 已修（SIGKILL 路，带单测）⇒ 我方 002 退役；我方原方案（`sys.powerctl shutdown`，~0.33 s 干净关机）降级为建议提给上游（archive/20261219-reports-old/droidloom-rebase-58-20261204.md §2 #5、§3）。
- **host resolvers in the lease**：我方补丁在 58 分支在位（`bb87c30`，`Resolvers` 1..=4，宿主 resolver 优先 + 公共兜底、跳过 loopback stub）；宿主单测 2 条过（archive/20261219-reports-old/droidloom-rebase-58-20261204.md §2 #4、§4.4）。
- **其余三项（start on launch/install、ready = user 0 unlocked、APK desktop entry / 隐藏 loop 设备）**：本轮不做、暂无数据（照 lane H §6）。
- 58 上机首轮失败已回滚，设备读数一条都没有（archive/20261219-reports-old/droidloom-58-device-20261204.md §1）。

### 3.3 待补读数（L0 执行，本文件不执行）

| 读数 | 采集命令（L0 执行） | lane H 段号 |
|---|---|---|
| stop 耗时（②） | `time systemctl --user stop droidloom.service`（XDG_RUNTIME_DIR=/run/user/1001 + DBUS_SESSION_BUS_ADDRESS 前缀） | §6 |
| cell 内 DNS 列表（③） | `adb -s 10.177.0.2:5555 shell 'dumpsys connectivity'`（取 DNS 列表段） | §6 |
| 停 `droidloom-cell-net.service` 后仍 VALIDATED（③） | `systemctl stop droidloom-cell-net.service` → cell 内 `ip route` 仍有默认 ⇒ `dumpsys connectivity` 仍 VALIDATED ⇒ 003 可独立生效 | §6 |
| host resolvers 补丁在 58 上的生效读数（③） | `strings /usr/bin/droidloomd \| grep -c /run/systemd/resolve/resolv.conf`（我方件 = 1）+ `dumpsys connectivity` DNS 列表含宿主 resolver | §6 |
| runuser 判据（①） | `strings /usr/lib/droidloom/droidloom-package-helper \| grep -c /usr/sbin/runuser`（58 官方件 = 1） | §2 #6 |

### 3.4 回复要点（3 行）

- ① runuser：确认 58 官方件已含（`grep -c /usr/sbin/runuser` = 1），我方本地 004 退役；② stop：你们 58 的 `d6a695d`（SIGKILL 路）已修同一缺陷，我方原 `sys.powerctl shutdown` 方案降级为建议——若在 `stop()` 里先 poweroff 再 SIGKILL 兜底，可省一次 fsync 风险。
- ③ host resolvers：我方有现成补丁（`Resolvers` 1..=4，宿主 resolver 优先 + 公共兜底，跳过 loopback stub），58 上实测读数随附（`droidloomd` 含 resolv.conf 字符串、`dumpsys connectivity` DNS 列表、停 `droidloom-cell-net.service` 后仍 VALIDATED）。
- 其余三项（start on launch/install、ready = user 0 unlocked、APK desktop entry / 隐藏 loop 设备）**本轮不做、暂无数据**，不硬答；AI 披露句落位：开头首行之后。

### 3.5 状态：**等 L0 拿到 58 设备读数后才可发**

---

## §4 发送前检查单（给 L0）

- [ ] 读数采集齐全：§1.3 / §2.3 / §3.3 各表逐条有读数，58 能到 ready 且复测可归因（官方-only 对照已跑）。
- [ ] AI 披露句在位：每份回复开头首行之后（"Written with AI assistance; the author reviewed every line, the measurements and decisions are ours."）。
- [ ] 每个数字可指回命令：正文里每个读数后括号带命令或报告指针，无凭空数字。
- [ ] 不走 `scripts/send-approval.sh` 的理由：issue 评论/回信（非新补丁）不在外发闸内（AGENTS.md ★外发策略 2026-12-01 段），但发前仍需用户知会、发完立刻报备。
- [ ] 发完报备：MID/链接、原始日志、lore/patchwork 复核结果写进对应 `SENT.md` 与报告。

## §5 零外发声明

本轮：**零外发**（无 issue 评论、无 `git push`、无 `gh` 写 API、无邮件）；本文件未发起任何网络写操作。

---

## 验收（本文件自查）

```console
$ grep -c '^## ' archive/20261219-reports-old/droidloom-issues-reply-prep-20261204.md
7   # 6 个实节 + 1 处为验收代码块内的示例行
$ grep -n '等 L0 拿到 58 设备读数后才可发' archive/20261219-reports-old/droidloom-issues-reply-prep-20261204.md
47:### 1.5 状态：**等 L0 拿到 58 设备读数后才可发**
81:### 2.5 状态：**等 L0 拿到 58 设备读数后才可发**
115:### 3.5 状态：**等 L0 拿到 58 设备读数后才可发**
$ grep -n '零外发' archive/20261219-reports-old/droidloom-issues-reply-prep-20261204.md
2:> 性质：**只备料，零外发**。三节都不许发，等 L0 拿到 58 设备读数。
127:## §5 零外发声明
129:本轮：**零外发**（无 issue 评论、无 `git push`、无 `gh` 写 API、无邮件）；本文件未发起任何网络写操作。
$ wc -c archive/20261219-reports-old/droidloom-issues-reply-prep-20261204.md
13015 archive/20261219-reports-old/droidloom-issues-reply-prep-20261204.md
```
