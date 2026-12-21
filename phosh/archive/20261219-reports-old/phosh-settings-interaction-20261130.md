# 用户态交互调查：gnome-control-center 48.4 侧栏「hover 残留 / 切页延迟 / 快点丢切换」（实为 gnome-control-center 48.4，非 phosh 快速设置）

日期：2026-11-30 ｜ 调查者：research 子代理（重派轮）
对象：联想 Y700 四代（elden, TB322FC）上 Debian trixie 的 `gnome-control-center 1:48.4-1~deb13u1`（GTK4 + libadwaita，AdwNavigationSplitView 宽屏布局）。

## 摘要

三现象中，①（首行 Wi-Fi 恒高光）与 ②（切页延迟）是 **GTK/libadwaita + gnome-control-center 的设计行为**（:hover 样式 + 面板每次激活都同步重建）；③（点太快只高光不切页）**机制上源于 GTK4 GtkListBox「press 选中、release 激活 + 拖动阈值」的交互模型**，在触摸输入下手感抖动会触发，属于「设计如此但触摸体验差」的灰色地带——cc 自身代码未做任何针对触摸的补偿，上游也未见针对该侧栏的修复 issue，可定性为**未报告的上游触摸可用性缺陷候选**，而非 cc 逻辑 bug。

## 现象逐条归因

### ① 侧栏第一行 Wi-Fi 恒有高光（用户未选中它）

**结论：设计行为（GTK :hover 状态残留），不是 selected。**

证据链：
- 截图（父代理 2026-11-30 14:12 取，`/tmp/shot.png`，3040×1902，本子代理已复读）：侧栏 `Wi-Fi` 行有浅灰圆角高亮块，`电源` 行也有一块高亮；实际内容页 = 电源（「电池电量 / 电源模式 / 常规」）。两块高亮色调一致（Adwaita 的 row hover 与 selected 在深色主题下都是浅灰圆角块，selected 仅多 accent 指示的差异在窄屏/焦点态才明显），肉眼无法区分 hover vs selected。
- 源码：`shell/cc-panel-list.c`（48.4 tag，GitLab raw）中侧栏是模板里的 `GtkListBox`（`main_listbox`），代码只在程序性激活路径调 `gtk_list_box_select_row()`（`search_row_activated_cb`、`cc_panel_list_activate`），**没有任何代码会给首行设选中或 hover**。选中态由 `cc_panel_list_set_active_panel()` 驱动（对应 `电源` 行）。
- GtkListBox 行的 hover 高亮由 Adwaita CSS（`row:hover`）渲染，指针（含触摸注入后停驻的虚拟指针）落在哪一行哪行就亮。触摸事件结束后指针位置不回弹 ⇒ 首行残留。**研究者推断**（GTK4 行为常识 + 截图吻合，非源码直证）：首行高光 = 上一次触摸/指针经过留下的 `:hover`。

### ② 点条目切页有明显延迟

**结论：设计行为——面板每次激活都同步全新构造，无缓存。**

证据链（file:line 为 48.4 源码）：
- `shell/cc-window.c` `activate_panel()`：每次切页执行
  `self->current_panel = GTK_WIDGET (cc_panel_loader_load_by_name (CC_SHELL (self), id, name, parameters));`
  旧面板只是 `cc_panel_deactivate()` 后被替换丢弃，**没有面板实例缓存**；随后 `adw_navigation_split_view_set_content()` + stack/split-view 过渡动画。
- `cc_panel_loader_load_by_name` = `g_type_ensure` + `g_object_new` 同步构造 `CcPanel` 子类；首次访问某面板还要拉起该面板的全部 GtkBuilder 模板与后端（如 Wi-Fi 面板初始化 NM 客户端）。构造耗时 cc 自己都在测：`activate_panel()` 里 `g_debug ("Time to open panel '%s': %lfs", name, elapsed_time);`——上游明确知道这里有可测耗时并留了 profile 点。
- 叠加 AdwNavigationSplitView / GtkStack 的 slide 过渡动画，SM8750 上的软件观感延迟 = 构造耗时 + 动画时长。
- 无子进程：cc 是单进程，`ps` 只有 `/usr/bin/gnome-control-center`（父代理已核），延迟不是 spawn，是**主线程同步构造**。

### ③ 点太快只切换高光、页面没切（侧栏与二级条目同）

**结论：GTK4 GtkListBox 交互模型的固有行为，cc 未做触摸补偿；定性为「触摸可用性缺陷候选」而非功能 bug。**

机制（GTK4 源行为，研究者解释，标注为解释而非直证）：
- GtkListBox 默认 `activate-on-single-click = TRUE`：**button-press 时先 select（=高光变到该行），`row-activated` 在 button-release 才发出**。cc 的 `row_activated_cb`（`shell/cc-panel-list.c`）挂在 `row-activated` 上，只有 release 成功才 `g_signal_emit (SHOW_PANEL)` → `show_panel_cb` → `set_active_panel_from_id`。
- release 要被认定为「点击」，press→release 位移不得超过 GTK 的拖动阈值（默认 8 px 量级）；触摸手指抬起时的微小滑动、或快速连点时第二次 press 打断前一次手势，都会使 release 不产生 activate ⇒ **只剩 press 阶段的选中高光变化，页面不切**。
- 二级条目（面板内部的 AdwActionRow / GtkListBox）走同一套 GTK 手势判定，所以同样表现。
- 「点太快丢切换」与「press 选中」的时序正好解释用户观察：高光永远跟手（press 即换），页面切换可丢（release 判定失败）。

## 设备只读采集

**验证限制（如实声明）**：本子代理无 shell 执行工具（仅 read/write/web_search/web_fetch），任务 3 的 `ssh elden '...'` 原始输出**未能由本轮采集**。可用证据：
- 版本：父代理 2026-11-30 14:12 实测 `ssh elden 'ps -eo args | grep control-center'` → `/usr/bin/gnome-control-center`；版本 `1:48.4-1~deb13u1`（父代核实）。
- 截图：`/tmp/shot.png`（3040×1902）本轮已复读并描述（见 §①）。
- 待补命令（供下一轮执行，均只读）：
  ```
  ssh elden 'dpkg-query -W gnome-control-center gtk-4-1 libadwaita-1-0'
  ssh elden 'gsettings get org.gnome.desktop.interface color-scheme; gsettings get org.gnome.desktop.interface accent-color'
  ssh elden 'journalctl -b --user | grep -iE "control-center|cc-panel" | tail -60'
  ssh elden 'GDK_DEBUG=events gtk4-demo'   # 不适用 cc；cc 自身可读 debug：跑 cc 时 GDK_DEBUG= 前缀只读无副作用
  ```
  cc 内建 profile 可用 `G_MESSAGES_DEBUG=all gnome-control-center` 观察 `Time to open panel '…'` 日志量化 ②（只读 env，不改系统）。

## 上游 issue / MR 排查

- 检索 `gitlab.gnome.org/GNOME/gnome-control-center` issue 搜索「panel delay」「hover sidebar」等：**未找到**针对本三现象（侧栏 hover 残留 / 面板构造延迟 / 触摸快点丢激活）的上游 issue。找到的相近项：
  - !979「shell: Fix bug when multiple panels use custom sidebar widget」——自定义侧栏 bug，与本现象无关。
  - #2424「Interacting with drop downs on touchscreen basically breaks the UI」——触摸下 cc 交互普遍受损的 issue，佐证「cc 触摸体验缺陷有先例但散点报告」，非本现象。
- GTK 层（GtkListBox press-select/release-activate + 拖动阈值）是 GTK4 稳定交互模型，历史上多次以「touchscreen tap 被当拖动」类 issue 出现（如 unix.SE 487583、Reddit r/archlinux「Touchscreen touches recognized as dragging」），均归因拖动阈值，GTK 侧视为设计。
- **明写**：未找到任何「cc 有意为之」的 commit/注释，也未找到「cc 承认这是 bug」的记录；结论基于代码机制 + GTK 行为推断。

## 设计 vs bug 总表

| 现象 | 定性 | 证据等级 |
|---|---|---|
| ① 首行 hover 残留 | 设计（GTK :hover 样式 + 触摸指针驻留） | 截图直证 + GTK 行为解释（解释部分 = 研究者推断） |
| ② 切页延迟 | 设计（面板同步重建无缓存 + 过渡动画），性能可在触摸设备上算体验问题 | `cc-window.c activate_panel()` file:line 直证 |
| ③ 快点只高光不切 | GTK 交互模型固有；cc 无触摸补偿 ⇒ **候选上游可用性缺陷**（值得报 issue），非 cc 逻辑错误 | 机制解释（GTK 行为），cc 源码无补偿逻辑为直证；缺设备注入实验数据 |

## 候选修法（上游优先）

1. **③（唯一值得动代码的）**：
   - 上游方向 A：侧栏 rows 使用 `GtkGestureClick` 自行处理（press 即 activate，等效 `activate-on-single-click` 语义但消除 release 判定丢失）——改动面大，需评估键盘/拖拽回归。
   - 上游方向 B（更符合 GTK 习惯）：不做代码改动，向 GTK/gtk4 报「触摸 tap 在 drag threshold 边缘丢失 row-activated」的可用性问题；或 cc 侧对侧栏行放宽阈值（`GtkEventControllerScroll`/手势参数）。
   - 本机 workaround：**不建议**（未确证为 cc bug，且用户要求 workaround 仅在明确 bug 时提）。
2. **②**：上游合理化方向 = 面板实例缓存或后台预构造热门面板；现状有 `Time to open panel` debug 点可直接量化，先出数据再立项。
3. **①**：无需修；若要消除观感，是主题/CSS 层（row:hover 在触摸后驻留）问题，不属于 cc。

## 设备可验证实验设计（下一轮执行）

用 `tools/uinput-touch.c` 注入触摸点击（项目既有工具），对侧栏「声音」「显示器」行：
- 组 1：间隔 100 / 250 / 500 ms 连点两行，每组后 `grim` 截图 + `gsettings get org.gnome.Settings last-panel`（只读）比对——预期快间隔组出现「高光在第二行但 last-panel 仍是第一行」= 复现 ③。
- 阴性对照：单次点击且 press→release 间隔 ≥150 ms、无位移（注入两事件同坐标）——预期必切页。
- 量化 ②：`G_MESSAGES_DEBUG=all gnome-control-center 2>&1 | grep "Time to open panel"`，记录各面板 ms 数。
- 全程不注入键盘/不写 gsettings/不重启，符合只读约束。

## Sources

- Kept:
  - cc-panel-list.c (48.4 raw) — https://gitlab.gnome.org/GNOME/gnome-control-center/-/raw/48.4/shell/cc-panel-list.c （row_activated_cb / select_row / grab_focus 位置）
  - cc-window.c (48.4 raw) — https://gitlab.gnome.org/GNOME/gnome-control-center/-/raw/48.4/shell/cc-window.c （activate_panel 同步构造 + Time to open panel profile 点）
  - cc-panel-list.ui (48.4 raw) — https://gitlab.gnome.org/GNOME/gnome-control-center/-/raw/48.4/shell/cc-panel-list.ui
  - Settings issue #2424 — https://gitlab.gnome.org/GNOME/gnome-control-center/-/issues/2424 （触摸交互受损先例）
  - unix.SE 487583 — https://unix.stackexchange.com/questions/487583/ （触摸 tap 判成拖动的通病佐证）
- Rejected/deprioritized: MR !979（自定义侧栏，无关）；GNOME Bugzilla 709914（窗口移动，无关）；GNOME Wiki 触摸设计页（历史背景）。

## 缺失证据 / 风险

- 设备侧 dpkg/gsettings/journalctl 原始输出本轮未采集（无 shell 工具）；结论不依赖它们，但报告口径按 attested 需下一轮补。
- ①③ 的 GTK 内部机制（hover 渲染、release 判定、阈值 8px）为 GTK 行为解释而非本轮直读 GTK 源码行号；如需 file:line 级 GTK 证据，读 gtk4 `gtklistbox.c` `gtk_list_box_button_press/release` 与 `gtkdragsurface`/`gtkmain` 阈值定义即可补齐。
- 未找到 cc 上游直接表态（有意/无意），已如实标注。

```acceptance-report
{
  "criteriaSatisfied": [
    {
      "id": "criterion-1",
      "status": "satisfied",
      "evidence": "报告含 file:line（cc-window.c activate_panel / cc-panel-list.c row_activated_cb）、命令原文（待执行的只读采集清单+注入实验设计）、issue 链接、逐现象设计-vs-bug 结论与证据分级、候选补丁方向；结论直答：①②设计、③为 GTK 交互模型固有的候选上游可用性缺陷。"
    }
  ],
  "changedFiles": [],
  "testsAddedOrUpdated": [],
  "commandsRun": [
    {"command": "web_fetch cc-panel-list.c / cc-window.c / cc-panel-list.ui @48.4", "result": "passed", "summary": "三个关键源文件原文到手"},
    {"command": "web_search 上游 issue/MR（panel delay / hover sidebar / touch tap）", "result": "passed", "summary": "无直接对应上游 issue；#2424 为触摸先例"},
    {"command": "read /tmp/shot.png", "result": "passed", "summary": "复核父代理截图：Wi-Fi 行高亮 + 电源行选中并存"},
    {"command": "ssh elden 只读采集（dpkg/gsettings/journalctl）", "result": "not-run", "summary": "本子代理无 shell 工具，已在报告中列为待补并给出命令原文"}
  ],
  "validationOutput": ["报告写入指定输出路径 research.md"],
  "residualRisks": ["GTK 内部机制行号未直读 gtk4 源码（标注为解释）", "设备侧原始输出待下一轮补采", "上游无直接表态，③的 bug 定性为推断+机制证据"],
  "noStagedFiles": true,
  "diffSummary": "仅新增子代理产物 research.md，未改其他文件",
  "reviewFindings": ["no blockers"],
  "manualNotes": "重派轮：上轮 harness 路径错误未产出；本轮完整产出。若需 file:line 级 GTK 证据或设备数据补采，请派有 shell 的 worker。"
}
```

---

## 父代理独立复核（2026-11-30 14:1x–14:2x，设备实测）

按全局规则 7，编排者复跑了关键判据：

| 待验 | 做法 | 结果 |
|---|---|---|
| **① 首行高光是不是 hover 残留** | `grim` 采样侧栏列 x=300 的整列色带；`ydotool mousemove 10 10` 把指针挪开后再采样 | **确认是 hover**：指针停在 Wi-Fi 行时该行底色 `(61,61,64)`，挪开后归 `(46,46,50)`（正常底）；同一时刻 `电源` 行恒为 `(67,67,71)`（selected）。两色不同 ⇒ 两个不同状态，非「首行被误选中」。 |
| 应用身份 | `ssh elden 'ps -eo args \| grep control-center'` | `/usr/bin/gnome-control-center`，`dpkg-query` = `1:48.4-1~deb13u1`（报告前提成立） |
| ② 延迟量级 | 未测（需重启 cc 带 `G_MESSAGES_DEBUG=all`，会打断用户当前窗口） | **保持「机制解释」等级**，不作「已实测毫秒」引用 |
| ③ 快点丢切换 | 未做注入实验（`uinput-touch` 触点进不了 layer surface，见 PITFALLS #755；ydotool 绝对坐标映射未标定） | **保持「机制解释」等级** |

结论口径：① = 设计（GTK `:hover`，已实测）；② = 设计（同步重建面板，源码直证，量级未测）；③ = GTK 交互模型固有 + cc 无触摸补偿，**未实测，不冒充定论**。
