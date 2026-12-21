# 外接键盘 ⇒ 屏幕键盘收敛成只剩候选词一栏（第七十七轮 lane，2026-12-11）

> 一句话：上游缺的不是「只剩候选栏」的画法（`../patches-userland/stevia-T118-candidate-only-r72/` 已证明能画），
> 缺的是**自动知道有外接键盘**。本轮把「检测」接到 stevia 早已绑定并消费的 `zphoc_device_state_v1` KEYBOARD 能力位上，
> 默认关闭，并额外发现/补掉一个**会让本机误判**的上游缺口（`ydotoold` 的 uinput 虚拟键盘被算成物理键盘）。
>
> 本轮**零设备写操作**：没有装包、没有改 `/usr/bin`、没有改 schema、没有重启服务。设备侧只做只读读数。
> 执行记录：`out/stevia-extkbd-r77/`（件 + schema），补丁：`patches-userland/stevia-extkbd-candidate-bar-20261211/`
> + 伴生 `patches-userland/phoc-extkbd-virtual-kbd-20261211/`。

---

## 0. 结论速览

| 问题 | 结论 |
|---|---|
| 「有外接键盘」用什么信号 | `zphoc_device_state_v1.capabilities` 的 `KEYBOARD` 位（phoc→stevia 已有现成链路，stevia 已在读） |
| 实现点 | `PosHwTracker` 加两个只读属性（`has-hw-kb` / `candidate-bar-only`）+ `PosInputSurface` 加 `candidate-bar-only` 属性 + 一条 GObject binding（`pos-app.c`） |
| 无实体键盘会误判吗 | **逻辑上不会**（phoc 只认 libinput 设备且要 `KEY_A`+`KEY_ENTER`+`KEY_SPACE`/`ID_INPUT_KEYBOARD`）；**但本机现在会**，原因 = `ydotoold` 的 uinput 全键表设备 ⇒ 需要伴生 phoc 补丁（§3.2） |
| 热插拔 | 插上/拔掉各一次 Wayland 事件 → 一帧内收敛/恢复，**不需要重启 OSK 或会话**（§4） |
| 件 | `out/stevia-extkbd-r77/phosh-osk-stevia` = `bbd507ef…` 2 281 728 B（在役件 `dd0e9ac3…` 2 278 216 B，+3 512 B） |
| schema | `d6cdc639…` 5 630 B，新增键默认 `false`；**必须与件同批装**（§5.4 实测 abort 复现） |
| 状态 | 只出件 + 只 apply 校验，**未部署**；phoc 伴生补丁**只编译到目标文件、未出件**（链接环境坏，§3.3） |

---

## 1. 「有外接键盘」的候选通道对比

信号检索面：phoc 源 `~/elden-cache/wt/phoc-pointer-drag-r77/src`（grep `keyboard|seat|device.state`）、
phosh 源 `out/phosh-t120-r73/src`（grep `keyboard`）、stevia 源 `~/elden-cache/wt/stevia-rebase-20261202`。

| # | 通道 | 能看见什么 | 成本（要改谁） | 判据问题 | 结论 |
|---|---|---|---|---|---|
| **1** | **`zphoc_device_state_v1.capabilities` 的 `KEYBOARD`（协议 v2）** | 「有物理键盘」这一位，phoc 变更时主动推 | **0 新增依赖**：stevia 已绑定（`stevia/src/pos-wayland.c:86-89`，`MIN (2, version)`）且已在消费（`stevia/src/pos-hw-tracker.c:47-66`）；phoc 已实现并广播（`phoc/src/device-state.c:19-20,391-392,406-438`，bind 时补发当前值 `:301-302`） | 语义 = 「物理键盘」，不是「任何键盘」 —— 正是我们要的 | **选中** |
| 2 | `wl_seat.capabilities` 的 `KEYBOARD` | 「本 seat 上有键盘」 | 0（stevia 已绑 `wl_seat`） | **语义太粗**：phoc 的 `seat_has_keyboard()`（`phoc/src/seat.c:700-718`）对**非 libinput** 设备直接返回 TRUE ⇒ stevia 自己的虚拟键盘 / `wtype` 一用就置位 ⇒ **OSK 自锁**；也无法区分注入设备 | 否 |
| 3 | `phosh_private` 协议 | 只有快捷键通道 `get_keyboard_event`（`/opt/elden/arm64-sid/build-phoc-mr-20261128/protocols/phosh-private.xml:69,141-215`），**没有**键盘能力事件 | 要新增 request/event ⇒ phoc + phosh + stevia + 协议 XML 四处同改、协议版本 bump | 纯新增面，收益低于 1 | 否 |
| 4 | PhoshShell 既有属性 | phosh 已把同一能力位合进自己的 `seat-capabilities`（`phosh/src/phosh-wayland.c:232-254`）；`PhoshModeManager` 的 `PHOSH_MODE_HW_KEYBOARD` 来自 **chassis/DMI**（`phosh/src/mode-manager.c:114-140`），不是热插拔 | 跨进程 ⇒ 必须新开 D-Bus/文件 IPC（phosh → stevia） | ① stevia 读不到进程内属性；② mode-manager 那一位是**静态**机型信息，热插拔根本不更新 ⇒ 用它做不了「拔掉就恢复」 | 否 |
| 5 | stevia 自己枚举 libinput/udev | 设备级明细（syspath、键位表、udev 属性） | 需要 `/dev/input` 访问（input 组/ACL）+ gudev 依赖 + 复制 phoc 的判据 + 自己做防抖 | **本机实测误判面最大**：`/proc/bus/input/devices` 里 6 个带 `kbd` handler 的设备只有 0 个是真键盘（§3.1）；且与合成器各算一套，两边会打架 | 否 |

**为什么选 1（成本最低的实现点）**：链路已经通到 `PosHwTracker` 里了，本轮只加两个只读属性和一条 binding：

```
phoc: phoc_seat_has_hw_keyboard()            (phoc/src/seat.c:1885-1898)
  → caps |= KEYBOARD                          (phoc/src/device-state.c:419-420)
  → zphoc_device_state_v1.capabilities 广播   (phoc/src/device-state.c:428-438)
stevia: device_state_handle_capabilities()    (stevia/src/pos-hw-tracker.c:47-66)  ← 已有，原来只喂 allow-active
  → PosHwTracker::has-hw-kb / candidate-bar-only（新，只读属性，explicit notify）
  → GObject binding                           (stevia/src/pos-app.c，紧邻 min-height/dead-zone 那两条)
  → PosInputSurface::candidate-bar-only        (stevia/src/pos-input-surface.c，隐藏 deck + 取消 min-height 地板)
```

---

## 2. 补丁（两枚，`git apply --check` 到 stevia 源树当前状态通过）

源树现态（先 `git status` 确认，未暂存部分 = T116/T117；工作树 = 在役件的源状态）：

```console
$ cd ~/elden-cache/wt/stevia-rebase-20261202 && git status --short
MM src/pos-input-surface.c    M src/pos-app.c    M src/pos-completion-bar.c    M src/pos-input-method.c
（+ 已暂存的 meson/po/layouts/keypad/vk-driver/ui 若干）
$ sha256sum _b-059-rebase/src/phosh-osk-stevia
dd0e9ac34dcae10e9543c3deb5c8e5188f186edeb99efcaa88841de642a9dc2e   ← 与设备在役件逐字节相同（§5.1）
```

| # | 补丁 | 改什么 | 行数 |
|---|---|---|---|
| 01 | `patches-userland/stevia-extkbd-candidate-bar-20261211/01-0017-gschema-ext-kbd-candidate-bar.patch` | `data/mobi.phosh.osk.gschema.xml` 新增 `ext-kbd-candidate-bar`（`b`，默认 `false`） | 10+/0− |
| 02 | `…/02-0018-ext-kbd-candidate-bar.patch` | `pos-hw-tracker.{c,h}`（`has-hw-kb` / `candidate-bar-only` 属性；键开时 `allow-active` 恒 TRUE）+ `pos-input-surface.c`（`candidate-bar-only` 属性 → 隐藏 `deck`、`check_resize` 取消 `min-height` 地板、`queue_resize`）+ `pos-app.c`（一条 binding） | 132+/4− |
| 03 | `patches-userland/phoc-extkbd-virtual-kbd-20261211/01-0001-input-device-ignore-uinput-keyboards.patch` | **伴生（本机必需）**：`phoc_input_device_get_is_hw_keyboard()` = `!uinput && is_keyboard`，`phoc_seat_has_hw_keyboard()` 改用它 | 43+/1− |

语义（新键**接管**「有外接键盘」这一分支，老分支逐条不变）：

| `ignore-hw-keyboards` | `ext-kbd-candidate-bar` | 有外接键盘 | 无外接键盘 |
|---|---|---|---|
| false（默认） | false（默认） | OSK **不显示**（上游现行为） | 完整键盘 |
| true | false | 完整键盘（上游现行为） | 完整键盘 |
| 任意 | **true** | **只显示候选栏** | 完整键盘 |

`git apply` 校验与逐字节回归：

```console
$ git apply --check 01-…   → OK ;  git apply --check 02-…   → OK
$ git apply 01-… && git apply 02-…
$ sha256sum src/pos-input-surface.c src/pos-hw-tracker.c src/pos-hw-tracker.h src/pos-app.c data/mobi.phosh.osk.gschema.xml
41223a40… 29387264… f934b615… b52e3456… d6cdc639…     ← 与出件树五文件逐字节相同
$ cd ~/elden-cache/wt/phoc-pointer-drag-r77 && git apply --check <phoc 补丁>   → OK
```

---

## 3. 「无实体键盘的手机不会误判」——三层论证 + 一个本机例外

### 3.1 逻辑层（源码判据）

1. **只算 libinput 设备**：`phoc_input_device_get_is_keyboard()` 第一关 `wlr_input_device_is_libinput()`，
   非 libinput（= `zwp_virtual_keyboard`：stevia 自己的虚拟键盘、`wtype`）直接判 FALSE
   （`phoc/src/input-device.c:315-318`；`phoc/src/virtual.c:13-22` 证明虚拟键盘确实走 `phoc_seat_add_device`
   → 成为 `PhocKeyboard`，所以这一关是必需的）⇒ **OSK 自己不会把自己压掉**。
2. **键位层**：要求 `KEY_A`+`KEY_ENTER`+`KEY_SPACE` 同时存在，或 udev `ID_INPUT_KEYBOARD=1`
   （`phoc/src/input-device.c:321-332`）。手机自带的电源/音量/线控键不满足。
3. **实测层（本机，只读）**：无外接键盘时这些「像键盘」的设备 key 位图只有 1 个键：

   ```console
   $ ssh root@192.168.7.1 'for e in 0 1 5 6 7 8; do …capabilities/key…'
   event0 pmic_pwrkey               key: 10000000000000 0        ← 只有 KEY_POWER(116)
   event1 pmic_resin                key: 4000000000000 0         ← 只有 KEY_RESET?
   event5 gpio-keys                 key: 8000000000000 0         ← 只有 KEY_VOLUMEUP/DOWN 之一
   event6 …Headset Jack             key: 40 0 0 0 0 30 400000000 0 c000000000000 0
   event7/8 ydotoold virtual device key: ffffffffff 0 ffffff0003007f …（整张键表）
   ```
   ⇒ event0/1/5/6 过不了第 2 关；**event7/8 过得去**（下一节）。

### 3.2 **本机例外（必须先修，否则新键永远生效）**

```console
$ ssh root@192.168.7.1 …                     # 全部只读
ps -eo comm | grep -cx ydotoold              → 2          ← 注入守护进程在跑
udevadm info -q property -n /dev/input/event7 | grep ID_INPUT
ID_INPUT=1 / ID_INPUT_KEY=1 / ID_INPUT_KEYBOARD=1        ← 两关都过
readlink -f /sys/class/input/event7/device   → /sys/devices/virtual/input/input7
setpriv … wayland-info | grep -A2 wl_seat
  capabilities: pointer keyboard touch                   ← seat 上确实有 KEYBOARD 位
interface: 'zphoc_device_state_v1',  version: 2, name: 57 ← 协议可用（版本够）
gsettings get mobi.phosh.osk ignore-hw-keyboards → false  ← 抑制逻辑是开着的
```

推导（源码 + sysfs + udev 三面吻合）：本机**没有**物理键盘，但 `ydotoold` 的 uinput 设备是 libinput 设备、
广告整张键表、udev 标 `ID_INPUT_KEYBOARD=1` ⇒ `phoc_seat_has_hw_keyboard()` 返回 TRUE ⇒
`zphoc_device_state_v1` 的 KEYBOARD 位置位 ⇒ stevia `allow-active = FALSE` ⇒
**上游的「有硬件键盘就不展开 OSK」在本机一直生效**（与 `PITFALLS #348` 的记载一致：
「`ydotoold virtual device` 在 `/proc/bus/input/devices` 里就是完整键盘 ⇒ 只要 ydotool 在用，OSK 永不展开」；
今天 OSK 之所以还能用，是靠 `elden-ime-focusd` 走 D-Bus `sm.puri.OSK0.SetVisible` 直通
`surface-visible`（`stevia/src/pos-app.c:318-337`：D-Bus `Visible` ↔ `surface-visible` 是双向直绑，只有 `input-method::active` → `surface-visible` 那条才过 `set_surface_prop_surface_visible`/`input_surface_can_show()` 过滤）。

**这对本特性的影响**：不修 phoc，一开 `ext-kbd-candidate-bar` 就会「永远只剩候选栏」（不是因为接了键盘）。
因此把修法做成**伴生补丁**（`patches-userland/phoc-extkbd-virtual-kbd-20261211/`）：uinput 设备
（syspath 直接落在 `/sys/devices/virtual/input/` 下）不算物理键盘。刻意**不改** `wl_seat` 能力面，
避免把 `PITFALLS #343`（无键盘 ⇒ 无 KEYBOARD 能力 ⇒ GTK `is-active` 恒假 ⇒ 相机 App 永远转圈）挖回来。

**残余不确定性（诚实标注）**：上面没有直接读到 `capabilities` 事件的值——`wayland-info` 不绑定私有协议，
会话里现成的客户端也不打印它（`WAYLAND_DEBUG=1 wayland-info` 只显示 global 版本 2，`device-state` 未被 bind）。
链条是「源码 + sysfs + udev + `ignore-hw-keyboards=false` 而 OSK 仍靠 D-Bus 兜底」四件事一致推出的。
上机一步可证（§6.4 的 P0 步骤）：装新件后开 `G_MESSAGES_DEBUG=pos-hw-tracker` 重启 OSK，
无外接键盘时日志里**不应**出现 `Device state capabilities: 0x4`；装了 phoc 伴生件后更不应出现
`Candidate bar only: 1`。

### 3.3 phoc 伴生补丁的验证状态

```console
$ slots run elden:phoc-extkbd --mb 4000 -- ninja -C /tmp/phoc059-r77-build src/phoc
[1/4] Compiling C object src/libphoc.so.p/input-device.c.o   ← 只有 sysroot 头文件的既有 -Wredundant-decls
[2/4] Compiling C object src/libphoc.so.p/seat.c.o           ← 同上
FAILED: src/phoc   ← 链接失败，与补丁无关：sysroot 漂移
  ld.bfd: warning: libglycin-2.so.0, needed by …/libgdk_pixbuf-2.0.so, not found
  ld.bfd: …/libglib-2.0.so: undefined reference to `pcre2_get_error_message_8@PCRE2_10.47'
```

⇒ **编译通过、链接环境坏**；phoc 出件/校验/上机属 r77 合成器 lane，本轮不做（见该目录 README 的补齐清单）。
另注：该 `/tmp` 构建目录上次产出的 `phoc`（`2304e8b4…`）本就不是在役件，本轮 link 失败把它删掉了；
在役件 `out/phoc-pointer-drag-r77/phoc`（`acfd3d9e…`）未受任何影响。

---

## 4. 热插拔行为（插上 / 拔掉各一条链）

**插上**（USB 或蓝牙键盘）：内核 input 设备 → udev → libinput backend → `wlr_backend.events.new_input`
（`phoc/src/input.c:78-96,111-112`）→ `phoc_seat_add_device()`（`phoc/src/seat.c:1063-1091`，末尾必调
`seat_update_capabilities()`）→ `seat_update_capabilities()`（`:724-746`）→ `phoc_device_state_update_capabilities()`
（`:742`）→ `caps |= KEYBOARD`（`phoc/src/device-state.c:419-420`；`caps` 没变则 return，变了才广播）

→ stevia 侧：`device_state_handle_capabilities()`（`pos-hw-tracker.c:47-66`）置 `has_hw_kb=TRUE` 并
notify `has-hw-kb` / `candidate-bar-only` / `allow-active` → binding（`pos-app.c`）把
`PosInputSurface::candidate-bar-only` 置 TRUE → setter 隐藏 `deck` + `queue_resize`
（`pos-input-surface.c`，`hdy_deck` 与候选栏是 vertical box 的兄弟，见 `src/ui/input-surface.ui`：
`PosCompletionBar` → `PosShortcutsBar` → `HdyDeck`）→ `check_resize` 不再抬 `min-height` 地板
（原 `:1977` 的 `MAX (min.height, self->min_height)` 变成「只在非候选栏模式生效」）→
`phosh_layer_surface_set_size(-1, min.height)` + `set_exclusive_zone(min.height)` 一帧内跟上。

**拔掉**：`device-destroy` → `on_keyboard_destroy()`（`phoc/src/seat.c:792-800`，末尾同样
`seat_update_capabilities()`）→ 清位 → 反向同一条链 → `deck` 复显、`min-height` 地板恢复、exclusive-zone 变回键盘高。

**用户可见时序**：插上/拔掉后**一帧内**（毫秒级，Wayland 事件 + 一次 resize），不需要重启 OSK、不需要重启会话、
不需要重新聚焦输入框。两种边角：

- OSK 正展开着插键盘 ⇒ 键盘区立即收起、候选栏留在原位、输入框不再被遮；
- OSK 没展开时插键盘 ⇒ 表面状态先变（不可见无所谓），下次被请求展开时直接就是候选栏形态（binding 是 `SYNC_CREATE`）；
- 拔掉后如果当时正在打字 ⇒ 完整键盘直接回来，光标位置/预编辑不丢（补丁不碰 IM 状态机）。

---

## 5. 件与 schema（`out/stevia-extkbd-r77/`）

### 5.1 基线读数（设备现态，只读 ssh，2026-12-11 15:2x）

| 项 | 值 |
|---|---|
| `/usr/bin/phosh-osk-stevia` | `dd0e9ac34dcae10e9543c3deb5c8e5188f186edeb99efcaa88841de642a9dc2e`，2 278 216 B |
| `/usr/bin/phosh-osk-stevia.dpkg-dist`（发行版原件） | `23b83b5b4c47e5d8aeda6a0e056eb4a0719eafda0e798a51e0595a94bf732e73` |
| `/usr/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml` | `7c0efb72c726538f9a592e133bfa4e6a184a4e438f2cc15e780da06a24f43111`（= 源树基线 xml，无 `ext-kbd-candidate-bar`） |
| `/usr/share/glib-2.0/schemas/gschemas.compiled` | `dc208ce025c874e56104678e303f368ded8177dfd4ec4bfebb81613bedc9c4f3`（glib 2.90.2） |
| divert | 1 条（`elden-stevia-059-override` → `.dpkg-dist`）；`apt-mark hold` = phoc/phosh/phosh-common/phosh-osk-stevia |
| 会话 | `mobi.phosh.OSK.service` active、1×phoc、1×`phosh-osk-stevi` |

源树 `_b-059-rebase/src/phosh-osk-stevia` 也是 `dd0e9ac3…` ⇒ **树状态 = 在役件**，所以 +3 512 B 的差分只可能来自本轮补丁。

### 5.2 产物

| 件 | sha256 | 尺寸 |
|---|---|---|
| `out/stevia-extkbd-r77/phosh-osk-stevia` | `bbd507ef1912372b0acfdb0dbc902b626872dd079701ddde1ac465d6342bce2c` | 2 281 728 B |
| `out/stevia-extkbd-r77/mobi.phosh.osk.gschema.xml` | `d6cdc6398a524f2c3d1dccdd4d582986fbe8229bd7580a3f437b0750bb9f93ef` | 5 630 B |

`scripts/preinstall-soname-check.sh out/stevia-extkbd-r77/phosh-osk-stevia` → `NEEDED 21 项全部可在设备解析`。

### 5.3 与在役件 `dd0e9ac3…`（2 278 216 B）的差异来源（+3 512 B）

节级分解（`readelf -S` 对比两件）：

| 节 | 在役 | 新件 | Δ | 来源 |
|---|---|---|---|---|
| `.text` | 155 872 | 156 576 | **+704** | `candidate-bar-only` setter（被内联进 `pos_input_surface_set_property`：0x3f8→0x4a8）、`on_ext_kbd_candidate_bar_changed`（0x64）、`pos_hw_tracker_get_candidate_bar_only`（0x88）、`check_resize` 0x1c0→0x1c8、两个 property getter/setter 分支 |
| `.rodata` | 42 734 | 42 982 | **+248** | 新增字符串：`candidate-bar-only`、`ext-kbd-candidate-bar`、`changed::ext-kbd-candidate-bar`、`has-hw-kb`、`Candidate bar only: %d` |
| `.eh_frame_hdr` | 5 876 | 5 892 | +16 | 新函数展开信息 |
| `.eh_frame` | 32 840 | 32 984 | +144 | 同上 |
| `.bss` | 2 288 | 2 320 | **+32** | `PosHwTracker::ext_kbd_candidate_bar` + `PosInputSurface::candidate_bar_only`（对齐到 8 字节） |
| `.debug_*` | — | — | **+3 336** | DWARF（新函数/新结构体字段；本轮未 strip） |
| `.symtab`/`.strtab` | 57 648/43 511 | 57 744/43 594 | +96/+83 | 两个新导出符号 |
| 合计 | | | 节增长 +4 659，**文件净 +3 512** | 差额 = 节对齐填充变化（负 ~1 100） |

`strings` diff 只有这 5 条新字面量 + 1 个符号（`pos_hw_tracker_get_candidate_bar_only`），**无其它变化** ⇒ 差分干净。
编译告警：唯一一条 `pos_input_surface_purpose_wants_keypad defined but not used` 是**既有**（撤补丁后重编同样出现；
`reports/t125-pointer-drag-r77-20261211.md:82` 已记为「既有」）。

撤补丁回归（防 `PITFALLS #903`）：

```console
$ cp 基线五文件回 src/ && git apply -R 01-… && git apply -R 02-…
$ git diff | sha256sum       → 37d6e6ea…（与改动前完全一致）
$ ninja -C _b-059-rebase     → dd0e9ac34dcae10e… / 2 278 216 B（= 在役件）
```

### 5.4 schema 与件**必须同批装**（本机实测复现 `#903`）

宿主小程（`g_settings_new("mobi.phosh.osk")` + `g_settings_get_boolean("ext-kbd-candidate-bar")`）：

```console
$ GSETTINGS_SCHEMA_DIR=<旧 schema 目录（= 设备现态 7c0efb72…）> ./probe-bin
GLib-GIO-ERROR **: Settings schema 'mobi.phosh.osk' does not contain a key named 'ext-kbd-candidate-bar'
rc=134（SIGABRT）
$ GSETTINGS_SCHEMA_DIR=<新 schema 目录（d6cdc639…）> ./probe-bin
ext-kbd-candidate-bar=0        rc=0
```

⇒ 只换件不换 schema，`PosHwTracker` 初始化时就 abort，OSK 直接起不来（现象同 `PITFALLS #903`：
`sm.puri.OSK0` 名不存在、phoc/phosh 都正常）。反向（先换 schema、后换件）是安全的：旧件不读这个键。

schema 自身校验：`glib-compile-schemas --strict`（含 mkenums 产出的 `mobi.phosh.osk.enums.xml`）绿；
`gsettings list-keys` 出现 `ext-kbd-candidate-bar`；默认值 `false`。

---

## 6. 上机步骤（**本轮未执行**，只是步骤）

> 前提：本机先装 phoc 伴生件（§3.3 出件后），否则跳过 `ext-kbd-candidate-bar=1` 那一步 —— 否则 OSK 会永远只剩候选栏。
> 现成的 divert（`elden-stevia-059-override`）与 `apt-mark hold` 都已在位，**不需要再 divert**。

### 6.1 落盘 + 备份（设备 `root@192.168.7.1`）

```sh
# 0) 回滚锚点（先记下来）
sha256sum /usr/bin/phosh-osk-stevia \
          /usr/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml \
          /usr/share/glib-2.0/schemas/gschemas.compiled
#   期望：dd0e9ac3… / 7c0efb72… / dc208ce0…

# 1) 备份（同目录，带 r77 后缀）
cp -a /usr/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml{,.bak-r77}
cp -a /usr/bin/phosh-osk-stevia{,.bak-r77}

# 2) 传件（宿主侧）
scp out/stevia-extkbd-r77/phosh-osk-stevia root@192.168.7.1:/tmp/phosh-osk-stevia-r77
scp out/stevia-extkbd-r77/mobi.phosh.osk.gschema.xml root@192.168.7.1:/tmp/mobi.phosh.osk.gschema.r77.xml
```

### 6.2 同批安装（schema → 编译 → 件 → 重启 OSK）

```sh
install -m 0644 /tmp/mobi.phosh.osk.gschema.r77.xml /usr/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml
glib-compile-schemas /usr/share/glib-2.0/schemas
gsettings get mobi.phosh.osk ext-kbd-candidate-bar        # → false（新键默认关闭，行为不变）

install -m 0755 /tmp/phosh-osk-stevia-r77 /usr/bin/phosh-osk-stevia
sha256sum /usr/bin/phosh-osk-stevia                        # → bbd507ef…
stat -c%s /usr/bin/phosh-osk-stevia                        # → 2281728

systemctl --user restart mobi.phosh.OSK.service            # 会话用户；或 systemctl restart greetd
ps -eo comm | grep -c phosh-osk-stev                        # → 1
```

### 6.3 回滚

```sh
# A. 只关特性（件与 schema 保留，零风险）
gsettings set mobi.phosh.osk ext-kbd-candidate-bar false

# B. 整体回滚到在役件
install -m 0755 /usr/bin/phosh-osk-stevia.bak-r77 /usr/bin/phosh-osk-stevia
install -m 0644 /usr/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml.bak-r77 \
                /usr/share/glib-2.0/schemas/mobi.phosh.osk.gschema.xml
glib-compile-schemas /usr/share/glib-2.0/schemas
sha256sum /usr/bin/phosh-osk-stevia                                   # → dd0e9ac3…
sha256sum /usr/share/glib-2.0/schemas/gschemas.compiled               # → dc208ce0…
systemctl --user reset-failed mobi.phosh.OSK.service
systemctl --user restart mobi.phosh.OSK.service
```

回滚 sha 一览：件 `dd0e9ac3…`（2 278 216 B）/ schema `7c0efb72…` / `gschemas.compiled` `dc208ce0…` /
发行版原件 `23b83b5b…`（`.dpkg-dist`，仍在位）。

### 6.4 判据（接键盘前 / 接上 / 拔掉）

| # | 状态 | 期望 | 读数 |
|---|---|---|---|
| P0 | 无外接键盘、键 `false` | 与今天完全一致：点文本框出完整键盘 | `gsettings get … ext-kbd-candidate-bar` = false；无 `Candidate bar only:` 日志 |
| P1 | 无外接键盘、键 `true` | **仍是完整键盘**（这是「不误判」的关键判据） | 表面高度 = 键盘高（`grep 'Candidate bar only' journalctl` **0 条**） |
| P2 | 接 USB/蓝牙键盘、键 `true` | 键盘区消失、只剩候选栏一行、输入框不被遮；外接键盘打字时候选栏继续更新、可点上屏 | journal（`G_MESSAGES_DEBUG=pos-input-surface`）出现 `Candidate bar only: 1`；表面高度 ≈ 候选栏高 |
| P3 | 拔掉键盘 | 1 帧内完整键盘回来 | `Candidate bar only: 0` |
| P4 | `ignore-hw-keyboards=true` + 键 `false` | 老行为不变：完整键盘 | — |

### 6.5 用户 2 分钟验收（人手，按顺序）

1. **0:00–0:20** 不接任何外接键盘：打开任意文本框（如终端或 Firefox 地址栏），屏幕键盘完整弹出 → ✅P0/P1。
2. **0:20–0:40** 会话里执行 `gsettings set mobi.phosh.osk ext-kbd-candidate-bar true`，
   再点一次文本框：**键盘仍完整**（这一步就是在验「没键盘不误判」）。
3. **0:40–1:10** 插上 USB 键盘（或蓝牙连一个）：**5 秒内**键盘区收起，只剩候选词一栏；输入框不再被遮 →
   用外接键盘敲几个字，候选栏跟着更新，点一个候选词能上屏。
4. **1:10–1:30** 拔掉键盘：**5 秒内**完整键盘回来。
5. **1:30–1:50** 想撤：`gsettings set mobi.phosh.osk ext-kbd-candidate-bar false`（立即回到上游行为）。
6. **1:50–2:00** 目视确认没有「表面变黑/输入框被永久遮住/OSK 唤不醒」的回归；有则走 §6.3 B 整体回滚。

---

## 7. 残留风险 / 未验

1. **R1（已定性，已备好修法）**：本机 `ydotoold` 的 uinput 全键表设备让 `has-hw-kb` 恒真 ⇒ 不装 phoc 伴生件时
   开新键会「永远只剩候选栏」。phoc 伴生件本轮**只编译到目标文件**，链接环境坏（sysroot 漂移），未出件、未上机。
2. **R2（未验）**：蓝牙键盘的 syspath 前缀假设（`/sys/devices/virtual/misc/uhid/…`）本轮没有真机蓝牙键盘可配，
   仅按内核 uhid sysfs 布局推理；上机前必须用真蓝牙键盘过一遍 P2。若判据不成立，改判据（例如按 udev
   `ID_PATH`/`ID_BUS` 是否为空）即可，不动 stevia 侧。
3. **R3（未验）**：`capabilities` 事件的实际值没有直接读到（§3.2），是四件事一致推出；P1 那次
   「无外接键盘时 0 条 `Candidate bar only:`」是最便宜的证实/推翻手段。
4. **R4（设计边角）**：候选栏只在 completer-active 时可见；若键开 + 键盘接 + 当前输入框**没有候选词**，
   表面会缩到近乎 0 高（等于「什么都不显示」）。这是「只剩候选栏」语义的直接后果，本轮没加兜底；
   若用户觉得空，可选兜底 = 无候选时保持一条 bar 的最小高度（需另一轮决定）。
5. **R5（未验，需肉眼）**：候选栏高度/exclusive-zone 在 `PosSizeManager` 的 `dead-zone` 绑定下是否会多留一段空
   （`input-surface.ui` 的 `clamp` margin-bottom 绑 `dead-zone`），需上机目视 P2。
6. **R6（环境）**：phoc 的 `/tmp/phoc059-r77-build` 链接坏、且本轮 link 失败删掉了该目录上次产出的
   `src/phoc`（`2304e8b4…`，本就不是在役件）。在役件与 `out/` 均未受影响；重出 phoc 件前需要先修 sysroot。

---

## 8. 下一步（建议顺序）

1. 修 sysroot → 出 phoc 伴生件（`out/phoc-extkbd-r77/`）→ 按 `patches-userland/phoc-extkbd-virtual-kbd-20261211/README.md`
   §验证 出件 + `preinstall-soname-check` + 上机（含 P1 那一步验证 `has-hw-kb` 变假）。
2. phoc 件到位后，按 §6 装 stevia 件 + schema，跑 §6.4 P0–P4 与 §6.5 两分钟验收。
3. 有真蓝牙键盘时补 R2。
4. 稳定后把 stevia 两枚补丁按上游口径整理（`ext-kbd-candidate-bar` 这个键名 + 属性命名可再和上游风格对齐），
   phoc 那枚单独走 `input-device.c` 的上游提交（「uinput 设备不是物理键盘」是干净的通例修复）。
