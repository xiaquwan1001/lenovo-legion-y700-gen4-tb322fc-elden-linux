# phosh 系上游同步盘点（phosh / phoc / stevia / gmobile）—— 只调研不升级

> 日期 2026-11-29 ｜ lane H ｜ 形态 = **只读 + 浅克隆**（`build/sync-<repo>-20261129`），**未改设备、未装包、未改 `TASKS/` `INDEX.md`**。
> 上游口径：GitLab `gitlab.gnome.org/World/Phosh/{phosh,phoc,stevia,gmobile}` + `guidog/phosh-osk-stub`（见 §1.1 更名事实）。
> Debian 口径：`sources.debian.org` API（suites 权威）+ `packages.debian.org` HTML 交叉核对。
> 所有外网命令 = `curl -sS --noproxy '*'` + `timeout -k 5 <秒>`；关键判据的原始输出见 §6。

---

## 0. 结论先行（一句话）

四个仓全部落后**一个完整小版本循环 + 半年以上**（phosh/phoc/stevia 落后 14–16 个 tag、19.5 个月；gmobile 落后 9 个 tag），
但**"直接吃 Debian forky/sid 新包"这条路是断的**（`phosh 0.59` 硬 `Breaks: gnome-settings-daemon (<< 49)`，trixie 只有 48.1），
所以现实路径 = **继续自编交叉 + divert/hold**；自编件的 rebase 量集中在 **osk/stevia 的 RIME completer 接线**（唯一"中–大"项），
phosh 侧有现成 `upstream-main` diff **零改动通过 0.59**，phoc 侧两枚补丁**逐字通过 0.59**。

---

## 1. 逐仓现查上游（tag / 日期 / NEWS 首段）

### 1.1 一个必须先记的仓库更名事实

**`World/Phosh/phosh-osk-stub` 已不存在（HTTP 404），上游更名 = `World/Phosh/stevia`，发行名 `phosh-osk-stevia`。**

| 判据 | 实测 |
|---|---|
| API 项目路径 | `curl …/projects/World%2FPhosh%2Fphosh-osk-stub` → `{"message":"404 Project Not Found"}` |
| `git ls-remote` | `…/World/Phosh/phosh-osk-stub.git` → `remote: The project you were looking for could not be found` |
| 同一 commit 的两个入口 | `stevia@v0.59.0` 与 `guidog/phosh-osk-stub@v0.59.0` 均 = `810aba74e86109f08f34af6d32632ac4d6eaaeda`；两棵克隆工作树 `diff -rq` 仅 `.git/*` 不同 |
| 包内自述 | `debian/control:1 Source: phosh-osk-stevia`；`NEWS:1 phosh-osk-stevia 0.59.0` |
| 项目创建时间 | stevia project id `19269` `created_at 2022-02-07`（= 旧 osk-stub 的创建时间）⇒ **改名而非新建** |

⇒ 本报告后续把"stevia"与"在机 phosh-osk-stub"视为**同一代码库的两个版本**。

### 1.2 最新 tag / release 日期 / NEWS 首段

| 仓 | 最新 tag | tag commit 日期 (UTC) | latest release 首段（节选） |
|---|---|---|---|
| phosh | `v0.59.0` | **2026-11-15** | PIN 长度取自 systemd-homed / 新增截图与 SSH 快捷设置 / 相机指示灯插件 / **缩略图合成移到 phoc** / **gsettings 迁 `mobi.phosh`** |
| phoc | `v0.59.0` | **2026-11-15** | 新协议 `phoc-foreign-toplevel-identifier-v1` / 运行时改工作区数 / 多项崩溃修复 / Contributors 含 **Xu Qianhui** |
| stevia | `v0.59.0` | **2026-11-14** | **vosk 语音输入（初版）** / 若干修复与清理 / issues 33 |
| gmobile | `v0.7.5` | **2026-11-05** | display-panel + wakeup key 支持 SHIFT8 / Moto G10（无 rc，纯 patch 版） |

tag 命名口径：phosh/phoc/stevia 的 rc 是 `v0.59_rc1`（下划线，无点），正式版 `v0.59.0`；gmobile 无 rc。

> 我自己贡献的那枚 phoc 提交也在 0.59.0 里：`bb1f7465 input-method-relay: Fix keyboard-grab NULL deref`（2026-10-26，`author=Qianhui` API 查询唯一命中），
> 对应 `phoc 0.59.0` NEWS 的 `Xu Qianhui`。

### 1.3 Debian 打包版本（含 suite 与 URL）

| 源码包 | trixie | trixie-backports | sid / forky | URL（自检命令见 §6.2） |
|---|---|---|---|---|
| `phosh` | **0.46.0-3+deb13u1** | **无**（Error 页） | **0.59.0-1** | `https://sources.debian.org/api/src/phosh/` |
| `phoc` | **0.46.0-1** | **无** | **0.59.0-1** | `https://sources.debian.org/api/src/phoc/` |
| `phosh-osk-stub`（旧名） | **0.46.0-1** | **无** | — （sid 已无此源码包） | `https://sources.debian.org/api/src/phosh-osk-stub/` |
| `phosh-osk-stevia`（新名） | **无** | **无** | **0.59.0-1** | `https://sources.debian.org/api/src/phosh-osk-stevia/` |
| `gmobile` | **0.3.1-1**（二进制 `libgmobile0`） | **无**（`No such package`） | **0.7.5-1** | `https://sources.debian.org/api/src/gmobile/` |

trixie-backports 判据：`packages.debian.org/trixie-backports/{phosh,phoc,phosh-osk-stevia}` 都是 HTTP **200 但 `<h1>Error</h1>`**，
`sources.debian.org` 的 `suites` 数组里也不含 `trixie-backports` ⇒ **四个包在 trixie-backports 全部没有**，不存在"backports 折中"。

### 1.4 与本项目相关的上游变化（每仓 3–5 条）

- **phosh 0.59**：① 缩略图合成下放 phoc（少一轮 CPU 拷贝，对 165 Hz 高刷+高 scale 有直接收益）② **schema 由 `sm.puri.phosh` 迁 `mobi.phosh`**（我方 dconf/IME 判据全部引用旧名，见 §4.3）③ layer-shell-effects 升到 **v4 并限制版本**，对旧合成器会弹 "outdated compositor" ④ 新增截图/SSH 快捷设置、相机指示灯 ⑤ `phosh 0.59` 的 `Breaks: phosh-osk-stub`（§4.1 断链根因之一）。
- **phoc 0.59**：① layer-shell-effects **v4**（`protocols/phoc-layer-shell-effects-unstable-v1.xml:28 version="4"`，draggable 也是 v4；0.46 是 **v3/v2**）② 新协议 `phoc-foreign-toplevel-identifier-v1` ③ 运行时调工作区数 ④ 崩溃修复 ⑤ **我方 `bb1f7465` 已入版**。
- **stevia 0.59**：① 更名全套（二进制 `phosh-osk-stevia`、autostart `mobi.phosh.Stevia.desktop`、schema `mobi.phosh.osk.*`、`meson_options.txt`→`meson.options`）② vosk 语音输入 ③ 新增 **pipe completer**（可当 RIME 的新接入路线，见 §3.3）与 uim completer ④ completion-bar 改为 `GtkScrolledWindow` ⑤ **keypad 字面量 bug 的上游修已发布，但 `KEY_BACKSPACE` 那条仍在**（§3.4，实证）。
- **gmobile 0.7.5**：① `corner-radii`（4 值）取代标量 `border-radius`，后者 **`Deprecated: 0.6.0`**（`src/gm-display-panel.c:345`）② 设备面板数据库持续扩充（仍**无** elden/TB322FC）③ 0.6.0 起 hwdb+udev 配手电筒最小亮度 ④ 0.4.0 起 MCC→ISO 国家码 ⑤ **ABI 未变**：`src/meson.build:50 soversion: '0'`，包名仍 `libgmobile0` ⇒ 库槽可原地替换。

---

## 2. 本地落后矩阵

在机版本取自父代理现查 + 仓内就地复核（`archive/20261219-reports-old/gmobile-panel-entry-prep-20261128.md:21` 等）。

| 仓 | 本地（在机） | 上游最新 | Debian 可用（trixie / sid） | 落后跨度 | 主要变化（见 §1.4） |
|---|---|---|---|---|---|
| phosh | `0.46.0-3+deb13u1`（`/usr/libexec/phosh` = 自编 `+elden3`） | `v0.59.0`（2026-11-15） | `0.46.0-3+deb13u1` / `0.59.0-1` | **0.46.0 (2025-03-31) → 0.59.0**，**16 个 tag**，≈**19.5 个月** | 缩略图下放 phoc、schema 迁 `mobi.phosh`、layer-shell-effects v4 绑定、新快捷设置 |
| phoc | `0.46.0-1`（+ 2 枚本地补丁件：`phoc.syncobj-20261111` 等） | `v0.59.0`（2026-11-15） | `0.46.0-1` / `0.59.0-1` | **0.46.0 (2025-03-31) → 0.59.0**，**14 个 tag** | layer-shell-effects v4（v3→v4）、foreign-toplevel-identifier、崩溃修复 |
| stevia（在机名 `phosh-osk-stub`） | `0.46.0-1` + **9 枚本地补丁按序**（`zh-ime-rime-20261123/BUILD.md` §1） | `v0.59.0`（2026-11-14） | 无（旧名 `0.46.0-1`）/ `0.59.0-1`（新名） | **0.46.0 (2025-03-30) → 0.59.0**，**15 个 tag** | 更名全套、vosk、pipe completer、completion-bar 可滚动 |
| gmobile | `libgmobile0 0.3.1-1`（内置 display-panels **26 条**，无 lenovo） | `v0.7.5`（2026-11-05） | `0.3.1-1` / `0.7.5-1` | **0.3.1 (2025-05-29) → 0.7.5**，**9 个 tag** | `corner-radii` 取代 `border-radius`、面板库扩充（仍无 elden） |

> **注**：在机 osk-stub 的"6 条补丁"是旧口径；`patches-userland/zh-ime-rime-20261123/BUILD.md` §1 现列 **9 枚且顺序固定**
> （`rime/0003,0004,0005` + `haptic/0001` + `layout/0002,0003,0004` + `po/0005` + `layout/0006`）。漏打会静默丢功能（`PITFALLS #350`/`#654`）。

---

## 3. 本地补丁与自编件台账（含 rebase 工作量实测）

**方法**：在 `build/sync-<repo>-20261129` 里 `git apply --check -v <绝对路径补丁>`。
注意 `build/` 是**符号链接**（`build -> /home/xuqianhui/elden-cache/build`）⇒ 补丁路径必须写成 **仓库绝对路径**，相对路径 `../../patches-userland` 会打不开（实测踩到）。
档位口径：无 = 直接过；小 <30 min；中 0.5–2 h；大 >2 h。

### 3.1 phosh：`patches-userland/phosh-reclaim-20261128/`（T53）

| 补丁 | 目标@版本 | `apply --check` | 失败点 | rebase 档位 | 可丢弃? |
|---|---|---|---|---|---|
| `0001-…reclaim…patch`（首版，`notify::g-name-owner`） | phosh v0.59.0 | **PASS**（偏移 10/7/7） | — | 无 | **yes**（目录内已标"首版已废"，仅存证） |
| `0002-…reclaim…patch`（终版，只改 `src/rotation-manager.c`，+173/−29） | phosh v0.59.0 | **FAIL** | hunk2 `@@ -374,44`：`on_sensor_proxy_name_owner_changed` 整块在 0.59 不存在（0.59 该文件 761 行） | **中 0.5–2 h**（纯新增块重排，API 未变） | **no**（0.59 无 reclaim：`grep -n 'g-name-owner\|g_bus_watch_name\|NameOwnerChanged' src/rotation-manager.c` = **0 命中**） |
| `upstream-main/0001-…-main.diff`（已给上游 main 的端口版） | phosh v0.59.0 | **PASS（零偏移报错）** | — | **无** | 这是 **升级捷径**：直接用它替代 0002 |

**判据细节**：0.59 的 `rotation-manager.c` 与 0.46 同构 —— `phosh_dbus_sensor_proxy_call_claim/release_accelerometer`（:207/:213）、`get_has_accelerometer`（:231）用法未变；
`claim_or_release_accelerometer` 在 **:294**，构造器的两处 `notify::` 连接在 **:500/:506**，dispose 在 **:545**。
`g_bus_watch_name` 在 0.59 仍是现役惯用法（`src/idle-manager.c:175`、`src/location-manager.c:469`）⇒ **没有 API 断代，只有上下文搬家**。
（正统修法仍是"owner 变化时重建 `PhoshSensorProxyManager`"，未做。）

**连带**：phosh 0.59 已迁 schema 到 `mobi.phosh`（`data/` 只剩 `mobi.phosh.shell.gschema.xml`，`grep -r 'sm.puri.phosh' data/*.gschema.xml` = 0）
⇒ 我方任何引用 `sm.puri.phosh.*` 的 dconf/脚本在升级后**静默失效**（`gsettings get` 报 schema 不存在，脚本里 `2>/dev/null` 会吞掉 → 判据变空串）。

### 3.2 phoc：`patches-userland/phoc-gesture-20261129/`（!828 回移，U3/U4）+ 在机另两枚

| 补丁 | 目标@版本 | `apply --check` | 判据 | rebase 档位 | 可丢弃? |
|---|---|---|---|---|---|
| `0001-layer-shell-effects-Log-drag-offsets-per-update` | phoc v0.59.0 | **PASS**（偏移 4 → :1482） | 目标函数 `phoc_draggable_layer_surface_drag_update` 仍在（0.59 :1455 起） | 无 | 可选（纯 `g_debug`，诊断窗口期留） |
| `0002-layer-shell-effects-Compensate-for-offset-when-accepting-drag`（上游 !828 逐字回移） | phoc v0.59.0 | **PASS** | **!828 未入 0.59**：0.59 `src/layer-shell-effects.c:1522` 仍是 `accept_drag (drag_surface, off_x, off_y);`，struct `drag`（:64–:70）无 `accept_off_x/y`，`grep -i 'compensat\|accept_off'` 仅 :650 一处无关命中 | 无 | **no**（要么带着，要么等 0.60） |
| `patches/phoc-osk-versiongate-20261111/0001-input-method-relay-activate-osk-on-enable` | phoc v0.59.0 | **PASS** | 版本门代码仍在（`PITFALLS #615` 的 1 行 `return` 未被上游修） | 无 | **no**（删了 OSK 就不弹） |
| `patches/phoc-syncobj-20261111/0001-desktop-advertise-linux-drm-syncobj-v1` | phoc v0.59.0 | **FAIL** | `src/desktop.c:96` 上下文变了（0.59 该文件重排） | **小 <30 min**（单文件加 3–5 行 advertise 段） | **no**（`grep -rn syncobj` 0.59 全树 0 命中） |

协议版本：0.46 `zphoc_layer_shell_effects_v1 = version 3` / `draggable = 2`；0.59 = **4 / 4**（`protocols/phoc-layer-shell-effects-unstable-v1.xml:28,:114`）。

### 3.3 stevia/osk-stub：`patches-userland/zh-ime-rime-20261123/`（9 枚 + 附带件）

| # | 补丁 | 目标文件 | `apply --check` vs v0.59.0 | 上游是否已修 | 档位 | 可丢弃 |
|---|---|---|---|---|---|---|
| 1 | `rime/0003-rime-completer-wiring`（597 行） | `data/sm.puri.phosh.osk.gschema.xml`、`meson.build`、`meson_options.txt`、`src/completers/*`、`pos-completer-rime.{c,h}` | **FAIL**（schema 文件改名、`meson_options.txt`→`meson.options`、completers 段重写） | 否（无 rime completer） | **中–大 >2 h** | **no** |
| 2 | `rime/0004-rime-userdir-fallback` | 同上 2 文件 + `pos-completer-rime.c` | **FAIL**（目标文件不存在） | 否 | 小（依赖 0003 先落） | **no**（`PITFALLS #713`） |
| 3 | `rime/0005-rime-completer-always-active` | `src/pos-input-surface.c` | **PASS**（偏移 ~+520） | 否 | 小 | **no** |
| 4 | `haptic/0001-keypress-haptic-hook`（ffrumble 直调，env 门） | `src/pos-input-surface.c:386` | **FAIL** | **功能层面可能已被 `pos_input_surface_trigger_feedback()` 覆盖**（0.59 :214–222，多处 `KEY_PRESS_EVENT`） | 小（挂到 `trigger_feedback`） | **待定，不可直接丢**（见下） |
| 5 | `layout/0002-terminal-arrows` | `pos-vk-driver.c`、`layouts/terminal.json` | **PASS** | 否 | 小（验编） | **no** |
| 6 | `layout/0003-keypad-menu-return`（T49） | `src/pos-input-surface.c` | **FAIL**（`pos-input-surface.c:709`） | 否 | 小–中 | **no**（§3.4） |
| 7 | `layout/0004-keypad-menu-key`（T49 余项） | `keypad.ui`、`input-surface.ui`、`pos-keypad.c`、`pos-input-surface.c` | **FAIL**（`input-surface.ui:58`） | 否 | 小 | **no** |
| 8 | `po/0005-zh-CN-translation` | `po/LINGUAS`、`po/POTFILES.in`、`po/zh_CN.po` | **FAIL**（`po/LINGUAS:1` 重排） | 否（`LINGUAS` 无 zh_CN） | 小（翻译本体照抄） | 可延后但**不建议丢** |
| 9 | `layout/0006-backspace-via-input-method`（`PITFALLS #774`） | `src/pos-input-surface.c` | **FAIL** | **否（实证，见 §3.4）** | 小–中 | **no** |

`verify/`（`aarch64/*` 二进制 + `rime_api.h` + `ime-zh-rime-verify.sh`）是上机验证件，非补丁。

**关于 haptic 的诚实边界**：上游 0.59 的 `trigger_feedback()` 走 libfeedback 事件（`key-pressed`），我方钩子走 `/usr/local/bin/ffrumble`
（`MANIFEST.tsv:44` 在册）直接驱动马达。两者**语义重叠但通路不同**；仓内没有"lfb `key-pressed` 在 elden 上不驱动马达"的反证记录，
也没有"能驱动"的实测记录 ⇒ **不可判"可丢"，必须一次上机对照**（判据：卸掉 ffrumble 钩子件后每键仍有震感）。

### 3.4 stevia 两处"上游已修/未修"必须分开看（实证，纠正旧口径）

- **已修**：`keypad 字面量 bug` —— 0.59 `on_keypad_symbol_pressed()`（:821–835）在 IM 活跃时改走 `pos_input_method_send_string()`，
  不再是 0.46 的"把符号当字符串直接 commit"（`archive/20261219-reports-old/droidloom-osk-backspace-20261129.md:75` 口径成立）。
- **未修（仍是我方缺口，值得上游化）**：`⌫` 在 keypad 上仍发 `"KEY_BACKSPACE"`（`src/pos-keypad.c:109`）⇒ 0.59 的 `on_keypad_symbol_pressed()`
  IM 活跃分支会 `commit_string("KEY_BACKSPACE")` **把这串字面量写进应用**；主布局 `pos_input_surface_submit_symbol()`（:614–627）遇到 bs 仍走
  `pos_vk_driver_key_down("KEY_BACKSPACE")`（`PITFALLS #774` ②）。⇒ `layout/0006` 的两条 hunk **都还要**，且按项目规则（能力缺口默认上游化）**够开 issue/MR**。
- **T49 仍未修**：0.59 `on_keypad_done()`（:839–842）只有 `pos_input_surface_reset_layout()`，菜单里无 `Keypad` 项 ⇒ 数字面板切走后仍无回程入口。

### 3.5 gmobile：`patches-userland/gmobile-elden-20261128/`（!131 已提）

| 件 | 形态 | 上游 v0.7.5 判据 | 工作量 |
|---|---|---|---|
| `lenovo,elden.json`（标量 `border-radius: 80`） | 数据文件，非补丁 | 合法但**已 deprecated**（`gm-display-panel.c:345`）；0.3.1 在机只能用这个 | 无（0 行代码） |
| `lenovo,elden.upstream.json`（`corner-radii: [80,80,80,80]`） | 同上 | 0.7.5 同时支持两种键（`gm-display-panel.c:180`/`:232` 两条路径） | 无 |
| 落位 | `data/devices/display-panels/<compatible>.json` + 登记 `data/gmobile.gresources.xml`（现有 38 条 `display-panels` 行，`src/gm-device-info.c:169` 按 compatible 拼 `%s.json` 从 resource 读） | `grep -rn -i 'elden\|TB322FC'` v0.7.5 全树 = **0 命中**（未被上游吸收） | **无/小（<30 min）= 两个文件 + 两行 gresources** |

gmobile !131 的分支/MR 状态在 `--depth 1` 浅克隆里**不可见**（无本地 ref），本报告不做判断。

---

## 4. 升级顺序与风险

### 4.1 先裁决一件事：**能不能直接吃 Debian forky/sid 的新包？——不能**

不是"版本号不够新"，而是**断链**：

| 阻挡项 | 实测 | 后果 |
|---|---|---|
| `phosh 0.59.0-1` 的 `Breaks: gnome-settings-daemon (<< 49)` | `sources.debian.org/data/main/p/phosh/0.59.0-1/debian/control` 命中；trixie `gnome-settings-daemon` = **48.1-1**、forky/sid = 51.0-2 | 装 Debian 的 phosh 0.59 ⇒ **dpkg 要卸 trixie 的 g-s-d**，或把 g-s-d 51（GNOME 51 整条链）一起拉进来 ⇒ 实质等于半升级发行版 |
| `phosh 0.59.0-1` 的 `Breaks: phosh-osk-stub` | 同上 control 文件命中；`Recommends: phosh-osk-stevia` | **在机 osk-stub 包会被移除**，我方 divert/hold 的件与 dpkg 状态机打架（`PITFALLS #347` 的"hold 让包状态门常红"会复发） |
| `phoc 0.59` 要求 **wlroots-0.20 ≥ 0.20.2**（`meson.build:72`） | trixie `wlroots` = **0.18.2-3**；Debian 自己的打法 = `-Dembed-wlroots=enabled --default-library=static`（`build/phoc-src-0.59~rc1/debian-x/debian/rules:5`） | **自编必须内嵌 wlroots**（与 Alpine 期同构），不能指望系统库 |
| 其余依赖 | wayland trixie **1.23.1**（phoc 要 ≥1.23.1，**刚好达标**）、libinput 1.28.1（要 ≥1.27）✓、pixman 0.44.0（要 ≥0.43.4）✓、libfeedback 0.8.2（phosh 要 ≥0.7.0）✓、`gsettings-desktop-schemas` 48.0（要 ≥47）✓、libgmobile 0.3.1（`meson.build:141` 只要 ≥**0.1.0**，且 0.7.5 仍导出 deprecated `gm_display_panel_get_border_radius`）✓ | 依赖侧**不是**障碍；障碍只在 g-s-d / 包名断链 |

⇒ **结论：维持"自编交叉 + divert/hold"，不做发行版半升级。** 只有在将来整体迁 forky 时才吃包。

### 4.2 建议顺序（4 步，每步可独立回滚）

| 步 | 动作 | 为什么这个顺序 | 回滚 |
|---|---|---|---|
| **S1** | **gmobile 0.3.1 → 0.7.5**（`libgmobile0` 原地替换）+ 落地 `lenovo,elden.upstream.json`（`corner-radii`） | ABI 未变（`soversion: '0'`，包名 `libgmobile0`），phosh 0.46 只要 ≥0.1.0 ⇒ **不动 phosh 也能升**；先把"面板/圆角"数据面拉平，后续 phosh 升级不必再动这里 | 保留 trixie `libgmobile0_0.3.1-1_arm64.deb`，`dpkg -i` 回装；JSON 是纯资源，删文件即回退 |
| **S2** | **phoc 0.46 → 0.59**（内嵌 wlroots 0.20.2，static）+ 站住 4 枚补丁（`syncobj` 需 30 min rebase；`osk-versiongate`/gesture 0001/0002 直接过） | phoc 是"协议提供方"，v4 向后兼容 v3 客户端 ⇒ **可以单独先升，phosh 仍 0.46**（phosh 0.46 只要求 `phoc >= 0.45.0`）。先升 phoc 能最大程度隔离"合成器层"风险 | `dpkg-divert --rename --remove` + `apt-mark unhold phoc` + `dpkg -i` 原件；或 `phoc.dpkg-dist` 直接 `install`；`systemctl restart greetd`；`PITFALLS #654` |
| **S3** | **phosh 0.46 → 0.59（与 S2 同批验收）**，`rotation-manager` 用 `upstream-main/0001-*.diff`（**零 rebase**）+ 清掉所有 `sm.puri.phosh*` 引用改 `mobi.phosh*` | phosh 0.59 **协议侧要求 layer-shell-effects v4**（`protocol/xml version="4"`）⇒ **S2 必须先落地**；两者同批做验收最省设备窗 | 回滚 = 恢复 `phosh_0.46.0-3+deb13u1+elden3_arm64.deb`（仓内有件，`/usr/libexec/phosh` sha256 `9c01c259…ebeb80`）+ `scripts/deploy-phosh-reclaim.sh --rollback` 惯例；dconf 迁移需反向（`mobi.phosh`→`sm.puri.phosh`，**这一步没有现成脚本，是回滚的薄弱环节**） |
| **S4** | **stevia 0.46 → 0.59**（更名全套 + 9 枚补丁重排；先做 `rime/0003` 接线，其余按 §3.3 顺序） | 工作量最大且**只影响 OSK**，放最后；也可先用上游原版 stevia 0.59 跑通"键盘能弹、能输入"，再逐枚加 RIME | 二进制 + autostart + schema 三件回退（`/root/osk-stub-backup-20261129-t49` 等）；旧 `phosh-osk-stub` 包若已被 `Breaks` 移除，需 `dpkg -i` 回装 + divert 重建 |

**不建议**的组合：`phosh 0.59 + phoc 0.46`（协议 v4 缺失，phosh 会报 outdated compositor，缩略图/拖拽路径退化）；
`stevia 0.59 + phosh 0.46`（autostart 名 `mobi.phosh.Stevia.desktop`、schema 名全换，phosh 0.46 找不到 `sm.puri.OSK0` 的启动项 ⇒ **键盘可能根本不弹**）。

### 4.3 会打断"输入法单栈"（`scripts/ime-single-stack.sh` C1–C9）的项

| 判据 | 换到 0.59 后 | 依据 |
|---|---|---|
| **C1** `screen-keyboard-enabled` | 不失效 | a11y schema 未迁 |
| **C2** `Completers default`=`rime` | **失效** | 脚本 `:122/:126` 读 **`sm.puri.phosh.osk.Completers`**；0.59 = **`mobi.phosh.osk.Completers`**（`data/mobi.phosh.osk.gschema.xml:2`，path `/mobi/phosh/osk/`） |
| **C3** `Completers.Rime user-data` | **失效（双因）** | schema 名变 + `Completers.Rime` 这个 relocatable schema **本身由我方 `rime/0003` 提供**，新树里不存在 |
| **C4/C5/C6** fcitx5 / focusd / NoDisplay | 不失效 | 与应用版本无关 |
| **C7** osk 进程 + `sm.puri.OSK0` + 无 `Input method unavailable` | **半失效** | D-Bus 名仍是 `sm.puri.OSK0`（`src/pos-osk-dbus.c:18`，**活**）；进程/二进制名变 `phosh-osk-stevia`（`src/meson.build:140`）、autostart 变 `mobi.phosh.Stevia.desktop`（`data/mobi.phosh.Stevia.service.in`，`Exec=@bindir@/phosh-osk-stevia --allow-replacement`）⇒ `ps | grep -cx phosh-osk-stub` 与 `/usr/bin/phosh-osk-stub` **全部要改** |
| **C8** `strings … \| grep -c ELDEN_OSK_HAPTIC` = 3 | **失效** | 二进制名换 + 钩子是否保留取决于 §3.3 的决策（haptic 未定） |
| **C9** Rime `menu/page_size ≥ 6` | 不失效 | 判据在 Rime 配置侧，但前提是 RIME completer 已移植 |

**T49 关联**：T49 的三枚（`layout/0003`、`layout/0004`、`po/0005`）**全部 FAIL**，且上游 0.59 **仍未提供回程入口** ⇒ T49 的成果不能继承，必须重做（§3.4）。
**T53 关联**：`phosh +elden3` 的 `/usr/libexec/phosh`（sha256 `9c01c259…`）在 S3 会被整件替换；`upstream-main` diff 的判据（"只 `restart iio-sensor-proxy`、不重启会话，2 s 内 `Claimed accelerometer`"）**可直接复用**为 S3 的验收项。

### 4.4 其它风险点（必须写在计划里）

1. **dconf 迁移不可逆性**：phosh 0.59 会自动把 `sm.puri.phosh.*` 迁到 `mobi.phosh.*`（`dconf-migration` 帮手）。回滚到 0.46 时旧键已不在 ⇒ **回滚前先 `dconf dump / > /root/dconf-pre-059.txt`**。
2. **`build/` 是符号链接**（`-> /home/xuqianhui/elden-cache/build`）：浅克隆落在 `elden-cache` 里，**不受 git 管理、不进 `out-archive.py` 账**，清理时容易漏；本轮 5 个克隆共 `du -sh` 见 §6.3。
3. **slot/预算**：S2/S3/S4 都要真编（phoc 内嵌 wlroots 是最贵的一步），按规则 17 抢槽位 `build-slot take y700-elden:…`。
4. **过热**：本项目硬规则"不要在本机平板上编译" ⇒ 全部走 `aarch64-linux-gnu` 交叉（`scripts/build-phoc-cross.sh` 已有雏形）+ 现场 sysroot。

---

## 5. 结论：≤5 条可执行动作

| # | 动作 | 前置 | 验收判据 | 回滚 |
|---|---|---|---|---|
| **A1** | **先把 gmobile 升到 0.7.5**（交叉编 `libgmobile0`），并落地 `corner-radii` 版 `lenovo,elden.json` | trixie sysroot 有 `glib>=2.78`（现成）；`build/sync-gmobile-20261129` 作源 | `dpkg -s libgmobile0` = 0.7.5；`gm-display-panel-run-phosh --compatible lenovo,elden` 输出 1904×3040 / 圆角 80；phosh 0.46 起会话无新 warning；`gsettings` 桌面正常 | `dpkg -i` 回 0.3.1-1；JSON 删两文件 |
| **A2** | **phoc 升 0.59**（`-Dembed-wlroots=enabled --default-library=static`）+ rebase `syncobj`（唯一需改的） | A1 非必需但建议先做；`phoc-gesture` 0001/0002、`osk-versiongate` 已实测 PASS | `wayland-info` 里 `zphoc_layer_shell_effects_v1` **version=4**；`phoc` NEEDED 不再含 `libwlroots-0.18.so`；手势 U3 `jump_px` 不回归（`G_MESSAGES_DEBUG=phoc-layer-shell-effects` 抓日志）；C4–C6 不回归 | divert+hold 拆除 + `phoc.dpkg-dist` 回装 + `systemctl restart greetd`（`PITFALLS #654`） |
| **A3** | **phosh 升 0.59**，用 `upstream-main/0001-*.diff`（零 rebase）；同轮把所有 `sm.puri.phosh*` 引用改 `mobi.phosh*` | **A2 必须先绿**（协议 v4）；**先在 QEMU 对照**（`scripts/qemu-full-chain-smoke.sh`，判"phosh 能起、无 outdated compositor"）；存储侧先 `dconf dump` | T53 原判据：只 `restart iio-sensor-proxy`、不重启会话，2 s 内 `Claimed accelerometer`；`journalctl -b \| grep -c 'outdated compositor'` = 0；`meson test`（本地交叉不可跑则记"未跑"） | 回装 `phosh_0.46.0-3+deb13u1+elden3_arm64.deb` + 恢复 `dconf dump`；注意 schema 反迁无脚本（**先备 dump**） |
| **A4** | **stevia 0.59 移植**：先 `rime/0003` 接线（唯一 >2 h 项），再 `0004/0005`、`layout/0002/0003/0004/0006`、`po/0005`；`haptic/0001` 与 `sound/0002` **先做一次"上游 lfb 能否驱动马达/音效"的对照**再决定留不留 | A3 落地（否则 schema/autostart 双断）；`ime-single-stack.sh` C2/C3/C7/C8 **同轮改判据** | `ime-single-stack.sh --check` C1–C9 全绿（改判据后）；`strings /usr/bin/phosh-osk-stevia \| grep -c ELDEN_OSK_HAPTIC` = 3（若保留钩子）/ 或"每键有震感"（若吃 lfb）；T49 判据重测（数字面板 ⇄ 字母一键往返）；RIME 中文上屏 | 二进制/autostart/schema 三件回退到 `phosh-osk-stub 0.46` + 9 枚旧件（备份 `/root/osk-stub-backup-20261129-t49`） |
| **A5** | **把两个真空上游缺口提 issue/MR**：① stevia `⌫` 在 keypad IM 路径 commit 字面量 `"KEY_BACKSPACE"`、主布局 bs 仍走 vk driver（§3.4）② phoc !828 已 milestone 0.60，先只挂跟踪 | 按项目规则"能力缺口默认上游化"，**立项/备料/门禁/起草不等放行**；发信仍按 §7 | issue 有 MID/链接 + `SENT.md` 报备 + 三件前提（AI 披露 / 可复现证据 / 逐条回应） | 无需回滚（外发台账可改） |

**不做**：吃 Debian forky/sid 的 phosh/phoc 包（§4.1 三条硬断链）；`phosh 0.59 + phoc 0.46` 或 `stevia 0.59 + phosh 0.46` 的混搭。

---

## 6. 证据附录（原始命令 + 命中）

### 6.1 上游 tag / 日期 / NEWS

```
$ for p in phoc stevia gmobile; do curl -sS --noproxy '*' \
  "https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2F${p}/repository/tags?per_page=4" | python3 …; done
phoc    v0.59.0 2026-11-15T08:11:06Z  | v0.59_rc1 2026-11-08 | v0.58.0 2026-10-04
stevia  v0.59.0 2026-11-14T15:57:53Z  | v0.59_rc1 2026-11-07 | v0.58.0 2026-10-04
gmobile v0.7.5  2026-11-05T21:19:37Z  | v0.7.4 2026-09-30    | v0.7.3 2026-08-08
phosh   v0.59.0 2026-11-15T11:12:57Z  (release 正文见 §1.2)
$ curl -sS --noproxy '*' ".../phosh/repository/tags/v0.46.0"  → 2025-03-31
$ curl -sS --noproxy '*' ".../phoc/repository/tags/v0.46.0"   → 2025-03-31
$ curl -sS --noproxy '*' ".../stevia/repository/tags/v0.46.0" → 2025-03-30
$ curl -sS --noproxy '*' ".../gmobile/repository/tags/v0.3.1" → 2025-05-29
```

（`released_at` 在 API 里为 null，日期统一取 tag commit 的 `created_at` UTC。）

### 6.2 Debian suites

```
$ curl -sS --noproxy '*' https://sources.debian.org/api/src/phosh/
  0.59.0-1 ['forky','sid'] | 0.46.0-3+deb13u1 ['trixie'] | 0.24.0-1 ['bookworm'] | 0.8.0-1 ['bullseye']
$ … /phoc/            → 0.59.0-1 [forky,sid] | 0.46.0-1 [trixie] | 0.24.0-1 [bookworm]
$ … /phosh-osk-stub/  → 0.46.0-1 ['trixie']
$ … /phosh-osk-stevia/→ 0.59.0-1 ['forky','sid']
$ … /gmobile/         → 0.7.5-1 [forky,sid] | 0.3.1-1 [trixie]
$ … /gnome-settings-daemon/ → 51.0-2 [forky,sid] | 48.1-1 [trixie]
$ … /wlroots/         → 0.20.2-1 [forky,sid] | 0.18.2-3 [trixie]
$ … /wayland/         → 1.26.0-1 [forky,sid] | 1.23.1-3 [trixie]
$ curl -sS --noproxy '*' -o bo.html -w '%{http_code}' https://packages.debian.org/trixie-backports/phosh
  200  然后 <h1>Error</h1>   ⇒ trixie-backports 无此包
$ curl -sS --noproxy '*' https://sources.debian.org/data/main/p/phosh/0.59.0-1/debian/control | grep Breaks
  Breaks: phosh-osk-stevia (<< 0.51~), phosh-osk-stub, gnome-settings-daemon (<< 49),
          xdg-desktop-portal-phosh (<< 0.55.0)
```

### 6.3 本地 apply 判据（我自己复跑，与子代理独立结论一致）

```
$ cd build/sync-phosh-20261129
$ git apply --check /…/patches-userland/phosh-reclaim-20261128/0001-*.patch   → PASS
$ git apply --check /…/phosh-reclaim-20261128/0002-*.patch                   → FAIL src/rotation-manager.c:374
$ git apply --check /…/phosh-reclaim-20261128/upstream-main/0001-*.diff      → PASS
$ cd build/sync-phoc-20261129
$ git apply --check /…/phoc-gesture-20261129/0001-*.patch                    → PASS
$ git apply --check /…/phoc-gesture-20261129/0002-*.patch                    → PASS（!828 未入 0.59）
$ git apply --check /…/patches/phoc-osk-versiongate-20261111/0001-*.patch    → PASS
$ git apply --check /…/patches/phoc-syncobj-20261111/0001-*.patch            → FAIL src/desktop.c:96
$ cp -a build/sync-osk-stub-20261129 /tmp/h-chk && cd /tmp/h-chk          # stevia v0.59.0
  haptic/0001  FAIL pos-input-surface.c:386      sound/0002   FAIL :239
  layout/0002  PASS                              layout/0003  FAIL :709
  layout/0004  FAIL ui/input-surface.ui:58       layout/0006  FAIL :423
  po/0005      FAIL po/LINGUAS:1                 rime/0003    FAIL（gschema 文件改名）
  rime/0004    FAIL（同上）                       rime/0005    PASS
  rime/0006    FAIL ui/completion-bar.ui:18
```

克隆体积（`build/` 实为 `/home/xuqianhui/elden-cache/build`）：本轮新增 5 个 `--depth 1` 克隆，合计 **24 MB**：

```
13M build/sync-phosh-20261129     3.8M build/sync-phoc-20261129    3.2M build/sync-stevia-20261129
3.2M build/sync-osk-stub-20261129 1.1M build/sync-gmobile-20261129  24M 合计
```

（`sync-droidloom-20261129` 是既有目录，非本轮产物；`sync-osk-stub-20261129` 与 `sync-stevia-20261129` 内容等价，保留两份只为对得上两个 URL。）

### 6.4 关键源码行（0.59 树内）

```
phoc  protocols/phoc-layer-shell-effects-unstable-v1.xml:28  <interface name="zphoc_layer_shell_effects_v1" version="4">
phoc  src/layer-shell-effects.c:1522   accept_drag (drag_surface, off_x, off_y);      ← !828 未合
phoc  meson.build:72                   wlroots = dependency('wlroots-0.20', version: '>= 0.20.2')
phoc  debian/rules:5 (0.59~rc1 源包)    MESON_OPTS = -Dembed-wlroots=enabled -Dman=true --default-library=static
phosh src/rotation-manager.c           grep 'g-name-owner|g_bus_watch_name|NameOwnerChanged' → 0 命中
phosh src/layout-manager.c:266         gm_display_panel_get_border_radius (self->panel) / scale
stevia data/mobi.phosh.osk.gschema.xml:2  <schema id="mobi.phosh.osk" path="/mobi/phosh/osk/">
stevia src/meson.build:140             'phosh-osk-stevia'   (二进制名)
stevia data/mobi.phosh.Stevia.service.in  Exec=@bindir@/phosh-osk-stevia --allow-replacement
stevia src/pos-input-surface.c:839-842 on_keypad_done → 仅 reset_layout（T49 回程入口仍缺）
stevia src/pos-keypad.c:109            symbol_clicked (self, "KEY_BACKSPACE")
stevia src/pos-input-surface.c:821-835 on_keypad_symbol_pressed → IM 活跃时 commit_string(symbol)
gmobile src/meson.build:50             soversion: '0'
gmobile src/gm-display-panel.c:345     Deprecated: 0.6.0: Use [property@DisplayPanel:corner-radii] instead
gmobile data/gmobile.gresources.xml    38 行 display-panels 登记；grep -i 'elden|TB322FC' → 0 命中
```

---

## 7. 未闭环 / 诚实边界

1. **未做任何真编真跑**：本 lane 只做 `git apply --check` + 静态读码，**没有**交叉编、没有 QEMU、没有上机。所有"能过/能编"结论只到"补丁上下文与 API 未断"这一层。
2. **`phoc 0.59 + phosh 0.46` 混搭未实测**：结论"phoc 可先单独升"基于协议 v4 向后兼容 v3 客户端这一**设计意图**+ phosh 0.46 的 `Depends: phoc (>= 0.45.0)`；**没有实测**。
3. **haptic/sound 能否丢弃未定**：只有"上游存在 lfb `key-pressed` 通路"这一事实，**没有**"该通路在 elden 上真的驱动马达/喇叭"的实测；仓内也无反证。必须在 A4 前做一次对照。
4. **gmobile ABI 兼容性未做符号级 diff**：只有 `soversion: '0'` 与包名 `libgmobile0` 不变这两条弱证据。
5. **gmobile !131 的 MR 状态不可核**：`--depth 1` 浅克隆无分支 ref；GitLab `search` API 需认证（`401 Unauthorized`，实测）。
6. **stevia 更名进入 Debian 的时间点未查**（只知道 trixie 是旧名 `phosh-osk-stub 0.46.0-1`、sid 是新名 `phosh-osk-stevia 0.59.0-1`）；`Breaks: phosh-osk-stub` 是何时加的未追。
7. **phosh 0.46 → 0.59 的 dconf 反迁没有现成手段**：`dconf-migration` 只有正向（`sm.puri.phosh`→`mobi.phosh`）⇒ 这是 A3 回滚的真实薄弱点，已写进 A3。
8. 报告未改 `TASKS/` `INDEX.md`、未写 `reports/README.md` 索引（按 lane 边界，交父代理合并）。
9. 工作树里另有**非本 lane** 的改动/新增（`git status` 现查）：`M scripts/phosh-gesture-metrics.sh`、`?? archive/20261219-reports-old/upstream-sync-droidloom-20261129.md`。
   本 lane 只写入本文一个文件；上述两项由其它 lane 产生，勿归到 H lane。
