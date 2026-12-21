# D18 — 自研「键盘设置」GUI v1（宿主件 + 已上机）：四类控制面现查 + `elden-kbd-settings`

> 2026-11-30 ｜ 叶级实现 lane ｜ 只读现查（`ssh elden-root`）+ 两件新增件 + 部署门 §23 + 上机自检/起窗取证。
> 写作白名单内落盘：`packaging/elden-userland/extra/{usr/local/bin/elden-kbd-settings,usr/share/applications/elden-kbd-settings.desktop}`、
> `scripts/deploy-desktop-shell.sh`（仅新增一节）、本报告。**未改** TASKS/、OSK/stevia 二进制与源码、内核；**未**重启会话、**未**改用户现值。

## 0. 结论（一页）

1. **设备现役 OSK = Stevia 0.59.0**（`/usr/local/bin/phosh-osk-stevia`，2 273 288 B，sha256 `49555dc792de…4a112`），
   其按键反馈**只有一条链**：`src/pos-input-surface.c:220-222`
   `lfb_event_new("button-pressed")` → `lfb_event_set_important(TRUE)` → `lfb_event_trigger_feedback_async()`
   → 会话总线 D-Bus `org.sigxcpu.Feedback.TriggerFeedback` → feedbackd 0.8.2 → 按**主题档位**决定 声音 / 震动。
   **0.59 二进制里 `ELDEN_OSK_*` 字符串命中 0 条** ⇒ `/etc/environment` 里现存的
   `ELDEN_OSK_HAPTIC_DEV/MS/MAG`、`ELDEN_OSK_SOUND/VOL`（0.46 `phosh-osk-stub` 自打补丁的活控制面）在 0.59 上**已成死键**。
2. **唯一活控制面 = gsettings `org.sigxcpu.feedbackd`**（feedbackd 0.8.2 自带 schema，用户级 dconf）：
   `max-haptic-strength`（`d`，range `0.0 1.0`，现值 `1.0`）、`profile`（enum `full|quiet|silent`，现值 `'full'`）、`theme`（`'default'`）。
3. **四类结论**（详表 §1）：震动强度 = **设置能控 / 触觉当前不生效（需上游 udev 一条）**；
   按键声音 = **档位能控 / 声音当前不响（需补音效文件）**；词库引擎 = **只读可列、不可安全切换**；
   自定义功能键 = **需上游，本版不做**。
4. 交付：`elden-kbd-settings`（851 行 python3 + GTK4/Adw 纯本地 GUI）+ `.desktop`；设备已装、`--selftest` **PASS 15/15**、
   终态回到原值；窗口真起（Wayland 协议级证据：toplevel + title + geometry + 2 次 buffer attach/commit，见 §4）。
5. 部署门新增 **§23**（五判据全绿）：两件 sha 一致 / 设备上 `--selftest` 绿 / `.desktop` 过 `desktop-file-validate` 且
   `update-desktop-database` rc=0 / `--dry-run` 认出控制面。

## 1. 四类控制面逐项现查（能控 / 不能控 / 需上游）

### 1.1 震动强度 —— **设置能控；触觉当前不生效（需上游/系统一条 udev 规则）**

| 候选面 | 现查结果 | 判定 |
|---|---|---|
| `ELDEN_OSK_HAPTIC_{DEV,MS,MAG}`（`/etc/environment`，0.46 补丁链） | 文件里还在（`DEV=/dev/input/event2`、`MS=30`、`MAG=0x3333`），但 `strings /usr/local/bin/phosh-osk-stevia \| grep -c ELDEN` = **0** | **已废**（0.59 不读） |
| `/sys/class/leds/*` | 只有 `mmc0::`、`white:flash`，**无 vibrator LED** | 不能控（无节点） |
| feedbackd 会话 D-Bus `org.sigxcpu.Feedback` | 在跑（pid 1379，`user@1001`），`busctl --user introspect` 有 `TriggerFeedback(s,sa{sv}i)u` / `Profile` 属性 | 可用通道 |
| **gsettings `org.sigxcpu.feedbackd max-haptic-strength`** | `gsettings range` = `range d 0.0 1.0`，现值 `1.0` | **能控（本版写入面）** |
| feedbackd 的 vibra 后端设备 | `/usr/lib/udev/rules.d/90-feedbackd.rules` 只认 `ID_PATH=="platform-vibrator"` / `drv2624:haptics` / `spmi_haptics`；本机马达 = `aw86927-haptics`，`udevadm info -q property -n /dev/input/event2` → `ID_PATH=platform-a98000.i2c`，**全 9 个 event 节点无一 `FEEDBACKD_TYPE=vibra`** | **不能控（需上游/系统）** |

实测取证（决定性）：触发 `fbcli -E button-pressed -t 2` 的同时看 feedbackd 的 fd
——`/proc/1379/fd` 里**没有**任何 `/dev/input/event*` 或 leds 句柄（fd 总数 17，全是 socket/db 类）；
`fbd-theme-validate /usr/share/feedbackd/themes/default.json` 亦打印
`fbd-dev-leds-WARNING: No usable led found`。
⇒ 0.59 的震动链**断在马达绑定**，不在设置。修法（未做，越出写入白名单）=
加一条 `SUBSYSTEM=="input", KERNEL=="event*", ATTRS{name}=="aw86927-haptics", TAG+="uaccess", ENV{FEEDBACKD_TYPE}="vibra"`
（同 `drv2624:haptics` 那行形状）+ 重载 udev + 重启 feedbackd；之后 `max-haptic-strength` 才可感知。

### 1.2 按键声音 —— **档位能控；声音当前不响（需补音效文件）**

| 候选面 | 现查结果 | 判定 |
|---|---|---|
| `gsettings list-recursively mobi.phosh.osk` | 仅 6 键：`completion-mode / ignore-activation / ignore-hw-keyboards / osk-features / scaling / schema-migration`，**无任何 sound 键** | 不能控（无此控制面） |
| `org.gnome.desktop.sound` | `event-sounds=true`、`input-feedback-sounds=false`、`theme-name='freedesktop'`；但 GTK4 **没有** `input-feedback-sounds` 消费者（设备只有 `org.gtk.gtk4.Settings.{ColorChooser,Debug,EmojiChooser,FileChooser}`，无 Sound） | 不能控（对 stevia 无效，假开关） |
| `ELDEN_OSK_SOUND/_VOL` | 同 §1.1：0.59 不读 | 已废 |
| **gsettings `org.sigxcpu.feedbackd profile`** | `gsettings range` = `enum 'full' 'quiet' 'silent'`；主题 `default.json` 里 `button-pressed` 在 `full` 档 = `Sound(button-pressed)` + 在 `quiet` 档 = `VibraPattern magnitudes[0.2] durations[7]` | **能控（本版写入面：档位即按键声音开关）** |
| 音效实体 | feedbackd 走 libgsound/libcanberra（`ldd` 有 `libgsound.so.0`+`libcanberra.so.0`），主题 `freedesktop` ⇒ `/usr/share/sounds/freedesktop/stereo/button-pressed.oga`，**该文件不存在**（该目录 30 个 .oga 里无 `button-*`） | **不能控（需补音效，部署/上游项）** |

实测：`fbcli -E button-pressed -t 3` 期间 `pactl list sink-inputs` **0 条**（pipewire 在跑、sink 正常）⇒ 确认无声。
注：`profile` 是**全局**档位（来电/闹钟一起变），故 UI 里写明「档位是全局的」。

### 1.3 词库引擎 —— **能列、只读；切换不安全（需上游细化）**

- 机制：`src/pos-completer-manager.c:92/112` 只认两个内置名 `pipe` / `hunspell`；schema
  `mobi.phosh.osk.Completers default`（`s`，默认 `''`）+ `mobi.phosh.osk.Completers.Pipe command`。
- 现机值：`default = 'pipe'`、`pipe command = /usr/local/bin/elden-pinyin-completer`（拼音链路在跑）。
- 边界：可切 `pipe|hunspell|''`（三个合法值），但**切走即断现有中文输入**；`completers/` 目录里可安装的只有
  `hunspell.completer`（`/usr/local/share/phosh-osk-stevia/completers/hunspell.completer`，5240 B），
  新增引擎（RIME 等）与细化参数（词库目录/候选数/翻页）**需上游**（`archive/20261219-reports-old/stevia-pipe-completer-feasibility-20261129.md` §3 那枚 ~30 行补丁）。
- 本版处置：**只读展示**（当前引擎 + pipe 命令 + 「可切换范围/需上游」），不提供写入。

### 1.4 自定义功能键 —— **需上游，本版不做**

- `strings /usr/local/bin/phosh-osk-stevia | grep -E "^mobi\.phosh\.osk"` 只有 6 个 schema 名，无一与「键位/功能键」相关；
  唯一运行期键表是 `mobi.phosh.osk.Terminal shortcuts`（**仅终端布局**那一行，`as` 类型）。
- grid 键位在 gresource 里（`src/layouts/*.ui`）⇒ 增删/改功能键**必须重编** phosh-osk-stevia。
- 本版处置：UI 里明写「需上游」+ 原因，不做。

## 2. 「能控」那两项的落盘件

| 件 | 仓内路径 | sha256 | 设备路径 / 权限 |
|---|---|---|---|
| GUI 主体（851 行，python3+GTK4/Adw） | `packaging/elden-userland/extra/usr/local/bin/elden-kbd-settings` | `9d1fa676374df264a832aa91fcee436189379cedb8df84a26183a8a70582f368` | `/usr/local/bin/elden-kbd-settings` 755 root:root |
| 应用网格入口 | `packaging/elden-userland/extra/usr/share/applications/elden-kbd-settings.desktop` | `1e7ba287200fdc8b9ec40001be16a2059d7aa1e12f0b478cf667e984803f91f9` | `/usr/local/share/applications/elden-kbd-settings.desktop` 644 root:root |

功能面（只做能控的两项 + 只读展示）：
- **震动强度**：`Gtk.Scale` 0–100%（300 ms 去抖）→ `apply_haptic()` → `org.sigxcpu.feedbackd max-haptic-strength`；
  红色 `Adw.Banner` 在「后端未绑定」时提示「设置会保存，但本机当前不会震」。
- **按键声音**：`Adw.ComboRow` 三档 → `org.sigxcpu.feedbackd profile`；下方一行显示音效文件在/缺。
- 只读：词库引擎（completer default + pipe command）、自定义功能键（需上游）、回退（备份路径 + `--restore`）。
- **每项写前先备份**：`~/.config/elden-kbd-settings/values.json.bak`（`originals` = 每键**首次被改写前**的原值；
  `history` = 最近 200 条 from/to；文件 0600、目录 0700）。
- 无 `Gtk.Entry`/文本输入 ⇒ 开窗不会弹屏上键盘（沿用 2026-11-25 的 `GLib.idle_add(clear_focus)` 手法）。
- CLI：`--dry-run` / `--get` / `--selftest` / `--set haptic=0.6|profile=quiet` / `--restore`。

## 3. `--selftest`（设备实跑，会话用户）

```
SELFTEST elden-kbd-settings v1  (backup=/home/xuqianhui1001/.config/elden-kbd-settings/values.json.bak)
  ok    依赖：GTK4 + libadwaita 可导入  (GTK4 4.18 / Adw 1.7 可导入)
  ok    schema 齐备（feedbackd + completers）
  ok    读值：haptic 在 0–1、profile 在枚举内  (haptic=1.0 profile='full')
  ok    快照：记录原值
  ok    非法值拒绝：haptic=1.5 且值不变
  ok    非法值拒绝：haptic=-0.1
  ok    非法值拒绝：haptic=abc/空/None/True/NaN
  ok    非法值拒绝：profile=bogus 且值不变
  ok    写前备份文件生成（含 originals/0600）  (392 B，originals=1，history=1)
  ok    回读：haptic 写→回读一致→回滚  (1.0 → 0.42 → 回读 0.42)
  ok    回读：百分比输入折算  ('..%' → 0.6)
  ok    回读：profile 写→回读一致→回滚  ('full' → 'quiet' → 回读 'quiet')
  ok    --restore 路径可用（dry-run）  (回退 2 项)
  ok    硬件现状探测不抛异常  (震动后端绑定=否；音效文件=缺)
  ok    终态 = 原值（无残留改动）  (终值 haptic=1.0 profile='full')
SELFTEST PASS 15/15
```

**原始值未变**（自检后复查）：`max-haptic-strength = 1.0`、`profile = 'full'`；
备份文件 `originals = {"max-haptic-strength": 1.0, "profile": "full"}`（= 变动前的真实原值；`history` 现 24 条，全是自检/门禁多次跑的往返记录，无外部真实改动）。

## 4. GUI 起窗证据（设备侧，无目视）

`su -l xuqianhui1001` + `XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0`，`timeout -s TERM 12 elden-kbd-settings`：

| 证据 | 值 |
|---|---|
| 进程存活 | `ALIVE_5S=yes` |
| 退出码 | `APP_RC=124`（timeout 收掉 ⇒ 12 s 内一直活着，非崩溃退出） |
| 应用日志 | 空（无 warning / 无 traceback） |
| 会话总线 | `busctl --user list \| grep elden` → `org.elden.KbdSettings  … python3  xuqianhui1001` |
| 窗口协议轨迹（`WAYLAND_DEBUG=1`） | `xdg_wm_base#41.get_xdg_surface(→#53)` / `xdg_surface#53.get_toplevel(→#54)` / `xdg_toplevel#54.set_title("键盘设置")` / `set_app_id("org.elden.KbdSettings")` / `configure(70)`→`ack_configure(70)` / `set_window_geometry(61,55,440,634)` / `wl_surface#46.attach(wl_buffer#62,0,0)`+`commit()` ×2 |
| 截图 | `grim /tmp/kbd-gui.png` rc=0，**98 033 B**，3040×1902 |

⚠️ 截图上**不是**本应用窗：`loginctl list-sessions` 显示 seat0 上是 `933 1001 xuqianhui1001 … greeter tty7`
——设备停在 **greeter/锁屏**（截图内容 = 时钟 09:52 + 「向上滑动以解锁」）。解锁需用户 PIN（物理/人做），
故**起窗证据取协议轨迹**（toplevel + title + geometry 440×634 + 两次 attach/commit = 真上屏），不用锁屏截图充数。
目视验收留给人：解锁后从应用网格点「键盘设置」。

## 5. 部署门（`scripts/deploy-desktop-shell.sh` **§23**）

节号说明：同日另一 lane 的「语音输入」抢先占了 §22（已在其上方），本节取 **§23**；`bash -n` 通过。
`scripts/deploy-desktop-shell.sh --check` 的 §23 段输出：

```
== 23) 自研「键盘设置」GUI（elden-kbd-settings，D18 v1）==
  ok    elden-kbd-settings 与仓内一致（/usr/local/bin/elden-kbd-settings）
  ok    elden-kbd-settings.desktop 与仓内一致（应用网格入口）
  ok    设备上 --selftest 绿（PASS 15/15）
  ok    .desktop 通过 desktop-file-validate 且 desktop 数据库刷新 rc=0
  ok    --dry-run 认出控制面（org.sigxcpu.feedbackd）
```

（全局 `--check` 另有 5 个 MISS，全部来自别的 lane：含 `§22 语音输入` 三件未上机；与本件无关。）
判据设计意图：`--selftest` 把「写→回读→回滚」变成门内可执行断言；`--dry-run` 那一条是**漂移警报**
（stevia 再改 schema 名/删键时本件会静默失效，必须先在这里红）。

## 6. 回滚命令

```sh
# ① 值回退（把用户 dconf 恢复成本应用首次改写前的原值；幂等，可重复跑）
ssh elden-root "su -l xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 HOME=/home/xuqianhui1001 \
  /usr/local/bin/elden-kbd-settings --restore'"
# ② 卸件（桌面入口 + 主体；不碰 stevia / 不改 /etc/environment）
ssh elden-root "rm -f /usr/local/bin/elden-kbd-settings \
  /usr/local/share/applications/elden-kbd-settings.desktop; \
  update-desktop-database /usr/local/share/applications"
# ③ 备份与历史（人工查证用；本应用只会写这个目录）
ssh elden-root "cat /home/xuqianhui1001/.config/elden-kbd-settings/values.json.bak"
```

## 7. 复现命令（现查那四类）

```sh
# 0.59 只走 lfb、ELDEN_* 已死
strings /usr/local/bin/phosh-osk-stevia | grep -c ELDEN                     # 0
sed -n '215,225p' build/sync-stevia-20261129/src/pos-input-surface.c        # lfb_event_new("button-pressed")
# 马达未绑定 feedbackd（触觉断点）
for d in /dev/input/event*; do udevadm info -q property -n $d | grep -E '^(NAME|ID_PATH|FEEDBACKD_TYPE)='; done
grep -n 'vibra\|platform-vibrator\|haptics' /usr/lib/udev/rules.d/90-feedbackd.rules
# 音效文件缺（声音断点）+ 主题里 button-pressed 的 Sound/VibraPattern
ls /usr/share/sounds/freedesktop/stereo/ | grep -ci button                    # 0
sed -n '10,22p;105,118p' /usr/share/feedbackd/themes/default.json
# 活控制面
gsettings range org.sigxcpu.feedbackd max-haptic-strength                     # range d 0.0 1.0
gsettings range org.sigxcpu.feedbackd profile                                # enum 'full' 'quiet' 'silent'
gsettings list-recursively mobi.phosh.osk                                    # 6 键，无 sound
gsettings get mobi.phosh.osk.Completers default                              # 'pipe'
# 本件
/usr/local/bin/elden-kbd-settings --dry-run; /usr/local/bin/elden-kbd-settings --selftest
```

## 8. 遗留 / 风险

1. **震动仍不会震**（`feedbackd` 无 vibra 设备）：本件只把「强度」这个真旋钮接到位；要真出触觉，需 §1.1 那条 udev
   （建议 `ATTRS{name}=="aw86927-haptics"`）——属系统/上游件，本 lane 未做（越出写入白名单）。
2. **按键仍不会响**：缺 `/usr/share/sounds/freedesktop/stereo/button-pressed.oga`（`sound-theme-freedesktop` 0.8 里没有这两个
   事件音）。补法二选一：装含 `button-pressed.oga` 的主题 / 往该目录加一份（都要改系统目录，未做）。
3. `profile` 是**全局**反馈档位，用它当「按键声音开关」会同时影响来电/闹钟（UI 已写明）；要做**仅按键**的开关需
   per-user 主题覆盖（`~/.config/feedbackd/themes/`，写入面在本 lane 白名单之外）。
4. 词库引擎只读：切 `pipe→hunspell` 会断中文输入，且细化参数需上游 ~30 行补丁（见 §1.3 报告）。
5. 自定义功能键仍需上游（重编 gresource）。
6. 本次**未提交**（工作树里同日另有 lane 的未提交改动：语音输入、`tools/voice-stt/voice-stt.sh` 等），
   由父代理统一提交；本 lane 只动上述 3 条路径。
7. `--selftest` 会短暂改 `profile`（`full↔quiet`，<1 s 内回滚）；如恰在响铃会听出档位切换，属可接受副作用，
   且备份里留了 from/to 证据。
