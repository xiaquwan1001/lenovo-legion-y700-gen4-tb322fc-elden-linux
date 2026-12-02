# Stevia 0.59「字母键盘上方一行空白」根因与修复（2026-12-02，只读诊断）

- 设备：TB322FC/elden，Debian trixie，phosh 0.59.0-elden1，phoc 0.59（`/usr/bin/phoc` = wrapper →
  `/usr/local/lib/phoc-ime-20261129/phoc`），OSK = 自编 `phosh-osk-stevia` 0.59.0（pid 1796，
  `/usr/local/bin/phosh-osk-stevia --allow-replacement`）。
- 本轮**零设备写操作**：只 ssh 读文件/进程/日志/gsettings（`gsettings` 一律用
  `setpriv --reuid=1001 … DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus` 以**用户身份**读，
  见 §7.1：以 root 读会读到 root 的 dconf，全部是默认值，会得出错误结论）。
- 源码基线：`build/sync-stevia-20261129`（HEAD `82e042b`，含 6 枚本地补丁）。

---

## 0. 结论（先看这段）

| 问题 | 结论 |
|---|---|
| 那一行是什么 | **`PosCompletionBar`（完成条）**，`src/ui/input-surface.ui:17-19`，高 32 px（`src/ui/completion-bar.ui:6`）。从左到右：**剪贴板粘贴键**、**语音输入键**、候选区、**模式键**。代码里**只有这一处**同时有「剪切板 + 语音输入」两个按钮，所以用户说的就是它。 |
| 为什么空白 | **整条被隐藏**（不是"画出来但空的"）：`visible` 绑在 `PosInputSurface:completer-active`（`input-surface.ui:18`），而 `pos_input_surface_is_completer_active()` 现在是 **FALSE**（`src/pos-input-surface.c:2655-2678`）。四项前置里挡在**第四条 `completion_enabled`**（`:2678`）：`completion-mode` = `['hint','manual']`（用户 dconf 实读），完成功能只在**客户端自己声明 `zwp_text_input_v3` 的 completion hint** 时才打开（`:1629-1642`），Firefox 地址栏这类应用不声明 ⇒ 关。 |
| 为什么"原本有" | 0.46 时代那条行为是本地补丁给的：`rime/0005`「自组词 completer 恒 active」→ 完成条常显。0.59 里该补丁已 rebase 成 `completer_composes_by_itself()`（`:2644-2656`），但**只认名字 `"Rime"`**；0.59 树里没有 Rime completer，实际在用的是 **`pipe`**（`mobi.phosh.osk.Completers default = 'pipe'`，命令 `/usr/local/bin/elden-pinyin-completer`）。⇒ 补丁**失效不报错**，完成条回到上游默认的"看 hint"。 |
| 是不是 data 没装 / meson 选项 / 依赖缺失 | **都不是**。`/usr/local/share/phosh-osk-stevia/{layouts.json,completers/hunspell.completer}`、gschema、desktop、systemd unit、22 个 .mo **全在位**（§2.2），二进制 = `payload/stevia-059-overlay.tar` 里那份（sha256 `49555dc7…`），且带全部本地补丁符号（`completer_composes_by_itself`、`layout-menu-requested` 均命中）。 |
| 是不是代码回归 | 是**行为回归**（0.59 无「常显」语义 + 本地补丁按名字失效），不是崩溃/绘制 bug：整机日志里 stevia 只有 2 条按键断言，**无任何 GTK 警告**（无 CSS 解析失败、无图标加载失败，见 §2.3）。 |
| 修复 | **必须重编 1 行**才能持久：`completer_composes_by_itself()` 加上我们的 completer 名（`"pipe"`）。**重编前**可临时用 OSK 菜单里的「Word completion」开关验证（本次会话有效，见 §3.1）。 |
| pms 的 layouts.json 报错 | **独立问题**，纯路径前缀不一致：stevia overlay 落 `/usr/local/share`，pms 编译期写死 `/usr/share/phosh-osk-stevia/…`（`build/pms-0.55.0/meson.build:186-190`）。一条 symlink 即修（§5）。 |

---

## 1. 那一行是什么：widget、组成、出现条件

### 1.1 位置与结构

`src/ui/input-surface.ui:17-19`（垂直 GtkBox 的第一个孩子，位于键区 `HdyDeck` 之上）：

```xml
<object class="PosCompletionBar" id="completion_bar">
  <property name="visible" bind-source="PosInputSurface" bind-property="completer-active" bind-flags="sync-create"/>
```

`src/ui/completion-bar.ui`（32 px 高，`height-request` at :6）四个孩子，按顺序：

| 位置 | 控件 | 定义 | 动作/条件 |
|---|---|---|---|
| 最左 | 剪贴板粘贴键 `GtkButton` | `completion-bar.ui:9-19`（图标 `edit-paste-symbolic` :15） | 动作 `win.clipboard-paste`（`pos-input-surface.c:2457`）；**enabled 绑 clipboard-manager 的 `has-text`**（`:1351-1356`）⇒ 剪贴板没文字时是灰的（但仍在） |
| 左二 | 语音输入键 `GtkToggleButton` | `completion-bar.ui:20-31` | `visible` 绑 `PosCompletionBar:speech-input-visible`（:23），后者绑 `PosSpeechInput:present`（`pos-input-surface.c:2552-2557`）；`present` 只在 **websocket 连上 `http://127.0.0.1:2700` 之后**置真（`pos-speech-input.c:32,283-291`）；图标随 active 在 `audio-input-microphone-symbolic` / `microphone-disabled-symbolic` 间切（`pos-completion-bar.c:30-31,112-121`）；动作 `win.speech-input` 是 stateful GAction（`pos-input-surface.c:2462,2374-2380`） |
| 中间 | 候选区 `GtkScrolledWindow`+`PosCompletionsBox` | `completion-bar.ui:32-42` | 内容由 completer 填（`pos-completion-bar.c:390-396`） |
| 最右 | 模式键 `GtkButton` | `completion-bar.ui:43-60` | label 绑 `mode-symbol`；短按 `mode-pressed` → `pos_completer_toggle_mode()`（`pos-input-surface.c:471-477`）；长按弹 mode popover（`pos-completion-bar.c:243-252`） |

不在这一行的（避免误判）：

- **emoji / Keypad / 各布局 / Keyboard Settings**：都在**布局菜单 popover**里（`input-surface.ui:60-110`；emoji = `menu_add_emoji_picker()` `pos-input-surface.c:960-976`，settings = `input-surface.ui:104-108`）。
- **菜单里另有一个粘贴键**（`input-surface.ui:112-146` 的 `cutnpaste` GtkButtonBox），动作同为 `win.clipboard-paste` ⇒ 即使完成条隐藏，剪贴板功能并非完全不可达。
- **另一条「上方一行」是 `PosShortcutsBar`**（`input-surface.ui:24-31`）：内容 = `mobi.phosh.osk.Terminal shortcuts`（设备实读 19 项：`Tab/Escape/<ctrl>/<alt>/方向键/<ctrl>v/<ctrl>c/Home/End…`），**只在 terminal 布局显示**（`pos-input-surface.c:389-401`，`POS_INPUT_SURFACE_IS_TERMINAL_LAYOUT`），与本次现象无关。

### 1.2 出现条件汇总

| 条件 | 出处 | 设备现状 |
|---|---|---|
| 编译：至少一个 completer | `meson.build:151-163`（无 completer 直接 `error()`） | ✅ 编进 `pipe` + `hunspell`（二进制里两串各命中 1；`presage/fzf/uim/varnam` 为 0） |
| 编译：`libsoup-3.0 >= 3.6.5`（语音） | `meson.build:133` | ✅ 二进制有 `speech-input-visible` 资源串 |
| data：`layouts.json`、`completers/*.completer` | `src/layouts/meson.build:76-94`、`data/completers/meson.build:1-9` | ✅ `/usr/local/share/phosh-osk-stevia/{layouts.json, completers/hunspell.completer}` |
| gsettings：`mobi.phosh.osk` schema | `data/mobi.phosh.osk.gschema.xml`（`data/meson.build:38-76`）+ `glib-compile-schemas` | ✅ `/usr/local/share/glib-2.0/schemas/mobi.phosh.osk.{gschema,enums}.xml` + `gschemas.compiled` |
| 运行时：IM 槽位 active | `pos-input-surface.c:2665` | ✅ stevia 持 `sm.puri.OSK0`（`busctl --user list` 实读，pid 1796） |
| 运行时：布局是 lang 布局 + purpose=NORMAL | `:2671-2677` | 视应用而定 |
| 运行时：`completion_enabled` | `:2678`（见 §2.1） | ❌ **本次的挡点** |
| 例外：completer 自组词 | `:2668-2669` + `:2644-2656` | ❌ 只认 `"Rime"`，我们是 `pipe` |
| 语音键出现：ws 连上 2700 | `pos-speech-input.c:32,283` | ✅ 桥 12:55:30 起连着（`elden-vosk-bridge` 日志 `连接建立 127.0.0.1:57196`） |
| 粘贴键可用：compositor 有 `ext_data_control_manager_v1` | `src/pos-wayland.c:90-93` + `pos-app.c:404-405` | ✅ 在役 phoc 0.59 有该协议（`strings /usr/local/lib/phoc-ime-20261129/phoc` 命中 10） |
| D-Bus 服务文件 | — | 上游 0.59 不再发 dbus-1/`*.service`，改 systemd user unit `mobi.phosh.OSK.service`（`data/meson.build:26-32`），设备在 `/usr/lib/systemd/user/`（`BusName=sm.puri.OSK0`, `ExecStart=/usr/local/bin/phosh-osk-stevia --allow-replacement`） |

---

## 2. 为什么是空白：证据链

### 2.1 门的形状（源码）

`src/pos-input-surface.c:2655-2678`：

```c
gboolean
pos_input_surface_is_completer_active (PosInputSurface *self)
{
  if (self->completer == NULL)                                  /* :2662  ① */
    return FALSE;
  if (pos_input_method_get_active (self->input_method) == FALSE) /* :2665  ② */
    return FALSE;
  if (completer_composes_by_itself (self->completer))            /* :2668  ③ */
    return TRUE;
  …
  if (self->completion_enabled == FALSE)                         /* :2678  ④ ← 挡在这 */
    return FALSE;
  if (!POS_INPUT_SURFACE_IS_LANG_LAYOUT (child)) return FALSE;   /* :2682 */
  return (pos_input_method_get_purpose (…) == …_PURPOSE_NORMAL);  /* :2685 */
}
```

`completion_enabled` 只有两个来源：

```c
/* :1629-1642 客户端 hint 变化时 */
if ((self->completion_mode & PHOSH_OSK_COMPLETION_MODE_HINT) == 0) return;
enable = !!(pos_input_method_get_hint (im) & POS_INPUT_METHOD_HINT_COMPLETION);
pos_input_surface_set_completion_enabled (self, enable);

/* :2343-2370 gsettings completion-mode 变化时 */
if (self->completion_mode & PHOSH_OSK_COMPLETION_MODE_MANUAL) return;   /* ← 直接返回，不改状态 */
if ((self->completion_mode & …_HINT) && self->input_method) { enable = hint…; }
else pos_input_surface_set_completion_enabled (self, FALSE);
```

⇒ 设计要求客户端声明 `CONTENT_HINT_COMPLETION`。这不是新知识：`TASKS/dim/D3.md` 已记
「HINT 要客户端 `CONTENT_HINT_COMPLETION`（Firefox 地址栏不给）⇒ 自组词 completer 收不到键」，
0.46 的解法就是 `rime/0005` 让 self-composing completer 恒 active。

### 2.2 0.59 上那条补丁已经不生效（关键）

`src/pos-input-surface.c:2644-2656`（本地补丁 `patches-userland/stevia-059-20261129/rime/0005-*.patch` 的 rebase 结果）：

```c
static gboolean
completer_composes_by_itself (PosCompleter *completer)
{
  …
  name = pos_completer_get_name (completer);
  return g_strcmp0 (name, "Rime") == 0;      /* ← 只认 "Rime" */
}
```

而 0.59 树里 completer 名字只有小写 id（`pos-completer-pipe.c:392 self->name = "pipe"`、
`pos-completer-hunspell.c:468 "hunspell"`），**Rime completer 根本没移植**（选路见
`patches-userland/stevia-059-20261129/README.md` §3：改走 pipe）；设备 completer 名的实读值：

```
$ setpriv … gsettings get mobi.phosh.osk.Completers default        → 'pipe'
$ setpriv … gsettings get mobi.phosh.osk.Completers.Pipe command   → '/usr/local/bin/elden-pinyin-completer'
```

⇒ `completer_composes_by_itself()` 恒 FALSE ⇒ 只能走 ④ `completion_enabled`。

### 2.3 设备侧实读（用户身份）

```
$ setpriv --reuid=1001 … gsettings list-recursively mobi.phosh.osk
mobi.phosh.osk completion-mode ['hint', 'manual']        ← HINT|MANUAL；MANUAL 让 gsettings 变更处理器早退
mobi.phosh.osk schema-migration uint32 1                 ← 0.46→0.59 dconf 迁移**已跑过**
mobi.phosh.osk osk-features ['key-indicator']
mobi.phosh.osk scaling ['auto-portrait','auto-landscape']
```

二进制与部署件一致（部署包里的那份 ≠ 后来重编的 `_b-059` 产物，但设备上恰好 = 部署包）：

```
$ sha256sum /usr/local/bin/phosh-osk-stevia
49555dc792de0c0e24b7c297b68fc3194e08d7f0e578037423ec7e294d14a112
$ tar -xf payload/stevia-059-overlay.tar usr/local/bin/phosh-osk-stevia && sha256sum …   → 49555dc7… （同）
$ strings -a /usr/local/bin/phosh-osk-stevia | grep -c completer_composes_by_itself        → 1
$ strings … | grep -c layout-menu-requested                                               → 1（本地补丁都在）
```

**排除"画出来但空"**：`pid 1796` 全程只有 2 条 `on_button_released: assertion 'self->long_press_id' failed`
（那是 `PosShortcutsBar` 的长按账，`pos-shortcuts-bar.c:215`，说明用户当时在 terminal 布局按过 Ctrl/Alt 键）
+ 2 条 ATK 断言；**没有任何 GTK 警告/CRITICAL**：

```
$ journalctl -b _PID=1796 -o cat | sort | uniq -c
  2 on_button_released: assertion 'self->long_press_id' failed
  1 impl_GetExtents: assertion 'ATK_IS_COMPONENT (user_data)' failed
  1 impl_GetActions: assertion 'ATK_IS_ACTION (user_data)' failed
```

若图标或 CSS 坏了，`Gtk-WARNING: Could not load icon …` / 主题解析告警会在这里；没有。
且图标本身在盘上（`/usr/share/icons/Adwaita/symbolic/{actions/edit-paste-symbolic,devices/audio-input-microphone-symbolic}.svg`）、
`icon-theme='Adwaita'`、进程 `XDG_DATA_DIRS` 未覆盖（未设 ⇒ glib 默认含 `/usr/share`）。

⇒ 结论：**这一行不是"渲染空"，是整条被隐藏**。用户看到的"空白"= 键区上方那片什么都没画。

---

## 3. 修复方案

### 3.1 立即（不重编、不改 gsettings）——用来先证明判断

OSK 的**布局菜单**里有一项「Word completion」（`input-surface.ui:97-103`，`win.word-completion`
= `completion-enabled` 的 GPropertyAction，`pos-input-surface.c:2485`；菜单项可见条件 =
`completer != NULL && completion_mode != NONE`，`:1026-1029` ⇒ 当前满足）。

1. 点键盘上的**菜单键**（布局菜单）→ 打开「Word completion」。
2. 完成条立刻出现：左上粘贴图标、其后麦克风图标（桥在线时）、右侧模式键。
3. 关掉 OSK 或 hint 变化后会复位（不是持久设置）。

这里也顺带解释了「语音输入点不了」：`on_speech_input_text()` 要求 `is_completion_mode()`
（`pos-input-surface.c:2409-2410`）⇒ 完成条不显时语音**即使录到也提交不上去**，且麦克风键本身在隐藏的条里。

### 3.2 持久（推荐）：1 行补丁 + 重编 + 重部署

补丁（`src/pos-input-surface.c:2655`，仍沿用本地补丁的落点，语义 = "我们的 completer 自己组词"）：

```diff
--- a/src/pos-input-surface.c
+++ b/src/pos-input-surface.c
@@ -2653,7 +2653,7 @@ completer_composes_by_itself (PosCompleter *completer)
   name = pos_completer_get_name (completer);
 
-  return g_strcmp0 (name, "Rime") == 0;
+  return g_strcmp0 (name, "Rime") == 0 || g_strcmp0 (name, "pipe") == 0;
 }
```

构建 + 安装命令（口径 = `patches-userland/stevia-059-20261129/README.md` §2，**未执行**）：

```sh
# 0) 抢槽位（项目规则 17）
build-slot take y700-elden:stevia-blankrow --jobs 8
cd /home/xuqianhui/y700-elden/build/sync-stevia-20261129
# 1) 打补丁 → 更新 patches-userland/stevia-059-20261129/rime/0005-*.patch（round-trip 需重跑）
git apply -p1 /tmp/0001-pipe-composes-by-itself.patch
# 2) 交叉编（-Dprefix 默认 /usr/local，落 /usr/local，不覆盖 dpkg 的 /usr/bin/phosh-osk-stub）
meson setup _b-059 --cross-file cross-aarch64-stevia.ini -Dtests=false -Dgtk_doc=false -Dman=false  # 已存在可省
ninja -C _b-059
# 3) 收集 overlay（DESTDIR 只用于打包，不装进宿主）
rm -rf /tmp/stevia-destdir && DESTDIR=/tmp/stevia-destdir meson install -C _b-059
#    注意：systemd user unit 要落到 /usr/lib/systemd/user/（README §2 已记这个挪位）
tar -C /tmp/stevia-destdir -cf packages…/payload/stevia-059-overlay.tar .   # 按 deploy.sh 期望的成员名
(cd payload && sha256sum stevia-059-overlay.tar > SHA256SUMS)
# 4) 上机（deploy.sh 会 pkill 现有 OSK 让 phosh 重拉 —— 需父代理批准，本轮不动）
patches-userland/stevia-059-20261129/deploy.sh --apply root@192.168.7.1
# 5) 收工
build-slot drop
```

**与 dpkg 的 `phosh-osk-stub` 共存**（现状已就绪，无需再动）：

```
$ dpkg-divert --list | grep osk
本地转移 /usr/bin/phosh-osk-stub 到 /usr/bin/phosh-osk-stub.dpkg-dist
$ apt-mark showhold | grep osk
phosh-osk-stub
```

即：0.46 的 `/usr/bin/phosh-osk-stub` 已 divert 成 `.dpkg-dist` 并被 hold，永不与 stevia 抢；
stevia 走 `/usr/local/bin`（XDG/PATH 优先），回退 = `deploy.sh --rollback`（删 `/usr/local` overlay）。

**可选的等价改法**（若父代理不想动 `completer_composes_by_itself` 的语义）：
把 `completion-mode` 的默认语义扩一个「always」flag（`src/phosh-osk-enums.h:23-27` + `:2343-2370`
+ schema 默认值），代价 = 3 处改动、且要重新讨论上游可接受性（`scripts/msg-style-check.py` 会盯
"平台特例"）。1 行名字表更小、与 0.46 的行为一致，**推荐前者**。

### 3.3 不建议的「快速补 data」

data 是齐的（§0 表），**补 data 不能修这条行**——行是运行时可见性算出来的，不是资源缺失。
补 data 只对 pms 有效（§5）。

---

## 4. 验证判据

前置：`mobi.phosh.osk.Completers default = 'pipe'`（已满足）、`elden-vosk-bridge` active（已满足）。

| # | 判据 | 怎么读 |
|---|---|---|
| V1 | 点输入框 → 键区上方出现 32 px 条，**最左有剪贴板图标**、其右有麦克风图标、最右有模式键（`abc`/`ABC` 之类） | 目视 / `grim` 截屏。伴证：条出现后键盘整体高度 +32 px（`pos_input_surface_check_resize()` `pos-input-surface.c:1904-1925` 用 preferred height 抬 layer surface） |
| V2 | 语音键能触发桥 | 点麦克风 → `journalctl -u elden-vosk-bridge -f` 应出现 `VAD 收段 …` / `result`；`ps -eo comm | grep -cx elden-vosk-bridge` = 1；（连接本身在 OSK 显示时就已建立，见 12:55:30 日志，所以"连接出现"不能当点击证据，要看 VAD/result） |
| V3 | 语音文本能上屏 | 录音结束后焦点输入框里出现文本 + 一个空格（`pos-input-surface.c:2404-2415` 会在 `is_completion_mode()` 为真时才发） |
| V4 | 剪贴板键读到 `wl-paste` 内容 | 另开一个应用 `wl-copy 'elden-test'` → 回焦点输入框点粘贴键 → 框内出现 `elden-test`；（键在剪贴板无文字时是灰的，`has-text` 未真属正常） |
| V5 | 拼音候选可用 | 敲 `nihao` → 候选区出现 你好/妳好…（`pipe` = `/usr/local/bin/elden-pinyin-completer`） |
| V6 | 不再依赖 hint | 在 **Firefox 地址栏**里重复 V1（这是最容易复现"空白"的地方） |

---

## 5. 独立问题：pms（phosh-mobile-settings）找不到 layouts.json / completers

**根因 = 路径前缀不一致，与 stevia 自身无关。**

- pms 编译期写死：`build/pms-0.55.0/meson.build:186-190`
  `MOBILE_SETTINGS_OSK_LAYOUTS = <datadir>/phosh-osk-stevia/layouts.json`、
  `MOBILE_SETTINGS_OSK_COMPLETERS_DIR = <datadir>/phosh-osk-stevia/completers`；
  设备 pms 是 dpkg 包（`prefix=/usr`）⇒ 实读字符串（`strings /usr/bin/phosh-mobile-settings`）：
  `/usr/share/phosh-osk-stevia/completers`。
- stevia 自编 overlay 用 meson 默认 `prefix=/usr/local` ⇒ 数据在 **`/usr/local/share/phosh-osk-stevia/`**（在，且完整）。
- 顺带后果：`journalctl` 里那句 `Enabled completer pipe unknown - please fix`（`ms-osk-panel.c:744-757`）
  也来自同一处——读不到 `*.completer` 就不能把 id `pipe` 映射成显示名。

### 修法（二选一，均未执行）

1. **一条 symlink（最小、可逆）**：
   ```sh
   ssh root@192.168.7.1 'ln -s /usr/local/share/phosh-osk-stevia /usr/share/phosh-osk-stevia'
   ```
   两条路径同时满足；风险 = 将来若有 deb 真提供 `/usr/share/phosh-osk-stevia` 要先删掉这条链接。
2. **改构建口径**：stevia 打包时用 `-Dprefix=/usr`（数据落 `/usr/share/phosh-osk-stevia`），
   二进制/unit 仍指 `/usr/local/bin`（unit 里 `ExecStart` 是部署时改的）。更"干净"但要注意
   `/usr/share/glib-2.0/schemas` 与 dpkg 共处 + 需要 `glib-compile-schemas /usr/share/glib-2.0/schemas`。

---

## 6. 附带发现（供父代理记账）

1. **`sm.puri.OSK0 was not provided by any .service files` 是良性的**：phosh 用
   `G_DBUS_PROXY_FLAGS_DO_NOT_AUTO_START_AT_CONSTRUCTION`（`build/sync-phosh-20261129/src/osk-manager.c:193-195`），
   会话刚起来时它先发了一次 `SetVisible` → GDBus 去 activation → 上游 0.59 已不再发 `dbus-1/services/*.service`
   （改 systemd user unit，`data/meson.build:26-32`）⇒ 报错。11 s 后 stevia 起来并持名，
   `busctl --user list` 实读 `sm.puri.OSK0  1796 phosh-osk-stevi`。不用修。
2. **`gsettings` 必须以用户身份读**（`setpriv --reuid=1001 … DBUS_SESSION_BUS_ADDRESS=…`）：
   以 root 读得到的是 root 的 dconf（全是默认值 `completion-mode ['hint']`、`Completers default ''`、
   `schema-migration 0`），据此会得出"配置全丢/迁移没跑"的**错误结论**——本轮第一遍就踩了。
3. **hunspell 只有 en_US 词典**（`/usr/share/hunspell/{en_US.aff,en_US.dic}`）⇒ 若把 completer 回退成
   hunspell，中文布局会 `Failed to set completion language: zh-CN` 并退化到 en-US
   （`pos-input-surface.c:1124-1141`、`pos-completer-hunspell.c:251-270`）。保持 `pipe`。
4. **`PosShortcutsBar` 有个真 bug**（不是本次现象）：`on_button_released` 的
   `g_return_val_if_fail (self->long_press_id, FALSE)`（`pos-shortcuts-bar.c:211-220`）在"按下没被记录"
   时刷断言（设备 12-02 14:13 两次）。上游问题，可另立 issue 素材。

---

## 7. 未做 / 风险

- **未做设备写操作**：没改 gsettings、没动 `/usr/share`、没 `pkill`、没截图（14:54 屏幕 DPMS 关，
  `grim` 报 `failed to copy output DSI-1`；唤醒需注入指针 = 设备动作，交由父代理决定）。
- 因此 §4 的 V1–V6 **本轮未执行**，判据是设计而非实测；V1 建议在 Firefox 地址栏复现（最稳的
  "无 hint" 场景）+ 同时用 terminal 布局作对照（那里上方是 `PosShortcutsBar`）。
- `completion-mode ['hint','manual']` 一旦重编补丁，`hint` 语义对 `pipe` 不再起作用（composer 恒 active）
  —— 与 0.46 行为一致；若要保留"某些应用关候选"的能力，需另设计（例如只对 pipe 且 completion-mode 含 manual 时恒 active）。
- `_b-059` 里的二进制与部署包里的那份不同（同尺寸、第 31282 字节起不同）⇒ 部署包可能不是当前
  工作树的最后产物；重编时务必重新打包 `payload/` 并重算 `SHA256SUMS`，别复用旧 tar。

---

## 8. 执行记录（2026-12-02 15:09–15:11，父代理）

按 §3.2 的 1 行方案**已重编并上机**：

| 步 | 结果 |
|---|---|
| 补丁 | `src/pos-input-surface.c:2652` → `"Rime" == 0 || "pipe" == 0`；另存 `patches-userland/stevia-059-20261129/rime/0006-pipe-completes-by-itself.patch` |
| 构建 | `ninja -C _b-059 -j1`（build-slot 只拿到 1 job；增量 4 步：编译 pos-input-surface.c → libpos.a → 两个 target） |
| 打包 | `DESTDIR=/tmp/stevia-destdir meson install -C _b-059` → `payload/stevia-059-overlay.tar`（旧件备份 `/tmp/stevia-059-overlay.prev.tar`）+ 更新 `SHA256SUMS` |
| 部署 | `deploy.sh --apply root@192.168.7.1`：sha 校验 OK、overlay 解包、`glib-compile-schemas` |
| 进程 | **deploy.sh 的 `pkill -x phosh-osk-stevia` 无效**（comm 截断 15 字符，PITFALLS 同类坑）；且新实例因旧进程仍持 `sm.puri.OSK0` 而 exit 1。实际生效做法 = `kill <旧 pid>`（1796），systemd 自动重拉 |
| 现态 | 新进程 pid 93917，`/proc/<pid>/exe` sha256 = `9d1991ee2454c0b34df8cdd0c023711eba98cf97fa41a5a16fdd4c8e7355626b`（新件，旧件为 `49555dc7…`）；`elden-vosk-bridge` 已重连（15:10:26） |
| 行为验收 | **待目视**：验证时屏幕已锁屏，未能触发输入框。判据 = §4 V1（完成条出现：剪贴板/麦克风/模式键）与 V6（Firefox 地址栏也出现）；解锁后点任意输入框即可确认 |

**回退**：`patches-userland/stevia-059-20261129/deploy.sh --rollback root@192.168.7.1`（移除 /usr/local overlay，包内 0.46 件回到现役），或把 `/tmp/stevia-059-overlay.prev.tar` 按同法解包回滚到上一版 stevia。
