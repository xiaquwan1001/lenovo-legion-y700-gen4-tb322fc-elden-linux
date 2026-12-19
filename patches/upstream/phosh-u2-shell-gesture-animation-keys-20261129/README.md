# U2 — phosh：`home-drag-threshold` 与 `animation-speed` 两个配置键（T29 U2）

> **来源**：`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §5（P1/P2/P8/P12）、§6（U2）。
> **状态**：**草案齐（README + mr-draft + 伪 diff），但优先级被用户裁决降级** —— 见 §6 门结论与 §7 R1。
> **形态**：`World/Phosh/phosh` **issue（特性请求）**，不是 MR（无代码可交；键的语义要维护者定）。
> **本轮未发、未 clone `main`** ⇒ 所有 diff 为**伪 diff（不可 apply）**，行号取自本机 `0.46.0` tarball 并注明。

## 1. 问题陈述

phosh 的手势/动效参数**全部硬编码**，且到 `main`（0.59/0.60-dev）也**没有任何**动画或手势键：

| 参数 | 现位置（本机 0.46.0 逐行核对） | 值 | 可配 |
|---|---|---|---|
| home 上滑阈值（整屏高度比例） | `src/home.c:31` `#define PHOSH_HOME_DRAG_THRESHOLD 0.3`；用在 `src/home.c:730` `"threshold", PHOSH_HOME_DRAG_THRESHOLD` | 0.3（1904×3040 ⇒ ≈912 px） | ❌ |
| home bar 高度/可拖区 | `src/home.h:16` `#define PHOSH_HOME_BAR_HEIGHT 15`；`src/home.c:725,729` | 15 px | ❌ |
| revealer 过渡 | `src/revealer.c:194` `self->transition_duration = 400;` | 400 ms | ❌ |
| app-grid deck 过渡 | `src/app-grid.c:783` `hdy_deck_set_transition_duration (HDY_DECK (priv->deck), 200);` | 200 ms | ❌ |
| 全部动效总闸 | `src/animation.c:223` `if (!hdy_get_enable_animations (widget) …) return;` | 布尔（`org.gnome.desktop.interface enable-animations`） | ✅ 全有/全无 |

唯一「手势手感」类键 = `osk-unfold-delay`（`data/mobi.phosh.shell.gschema.xml:110-118`，
`type="d"`，默认 `1.0`，**范围 [0.5,2.0] 只写在 `<description>` 里**，`src/settings.c` 无 clamp；
绑定在 `src/home.c:705` `g_settings_bind (… "osk-unfold-delay" … "delay-factor")`）—— 这就是**可照抄的键样板**。

键表规模：0.46.0 tarball 的 legacy schema `sm.puri.phosh` = **10 个键**（`data/mobi.phosh.shell.gschema.xml:16-120`），
上游 `main` 迁到 `mobi.phosh.shell`（MR **!1927**「Move schema to mobi.phosh」merged 2026-11-04）后为 **22 个键** ——
两代都**没有** animation / gesture / threshold / transition / radius 类键。

## 2. 现状证据（本仓实测）

- 设备 `gsettings list-recursively` 全量（`reports/artifacts/phosh-gestures-20261128/device-probe.log`）：
  `sm.puri.phosh` 10 键、`sm.puri.phoc` 2 键（`auto-maximize=false` 偏离默认 / `scale-to-fit=false`），
  **零个**手势/动画/圆角键（`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §1.3）。
- `phoc --help` 只有 `-C/-E/-S/-X/-v/--version`；`phoc.ini` 只有 `[core] xwayland` + 每输出 11 项（同报告 §1.2）。
- 动效总闸现值 = `org.gnome.desktop.interface enable-animations` **true**（同报告 §1.3-C）。
- 上游判据（2026-11-27 抓取，`reports/artifacts/phosh-gestures-20261128/gl-*.json`）：近 90 天 phosh MR 64 / issue 26，
  与手势/动画相关 14/6 条，**无一条**加配置键。

## 3. 拟改文件与函数（若维护者要代码，而非只讨论）

| 文件 | 改动（草案，见 `proposed-change.diff`） |
|---|---|
| `data/mobi.phosh.shell.gschema.xml` | `+` `<key name="home-drag-threshold" type="d"><default>0.3</default> …`（照 `osk-unfold-delay` 的形态，范围写 description）；`+` `<key name="animation-speed" type="d"><default>1.0</default> …` |
| `src/home.c` | `:31` 的宏保留为默认值；`:730` 的 `"threshold"` 改为读键（`g_settings_bind` 或 `on_threshold_changed` 后 `g_object_set`） |
| `src/revealer.c:194` / `src/app-grid.c:783` | 400/200 乘 `animation-speed` 后再赋（或统一走 `phosh_animation` 的 duration 换算） |

**边界**：只加**两个** double 键，不动硬编码默认值（默认行为必须逐字节等价）；
`animation-speed` 语义 = 倍率（>1 更慢），与 `enable-animations` 的总闸叠加而非替代。

## 4. 风险与兼容性

- **API/ABI**：GSettings schema 加键是向后兼容的；但 0.46→0.59 的 schema id 迁移（`sm.puri.phosh` → `mobi.phosh.shell`）
  已在 `!1927` 完成 ⇒ 新键**只能加在新 id 下**，不要再碰 legacy 块。
- **行为回归**：`home-drag-threshold` 是可拖区比例，改大 ⇒ home bar 拖拽在中间松手会回弹，语义不变；改小 ⇒ 更易误触。
  上游若要，建议同时评估与 `phoc #385`（底部下拉 = reachability）的交互，避免两个手势抢同一片底部区域。
  （`phoc #385` 状态：opened，2024-12-17 创建，1 note —— 本轮 2026-11-29 API 现查。）
- **可测性**：phosh 的 CI 有截图对比测试（`tests/`），加键不改变默认 ⇒ 截图应零差异；这是本提案可以承诺的验收条件。
- **i18n/文档**：新键需进 `man`/`NEWS`（上游习惯：`data/` 改动 + `NEWS` 一行）。

## 5. 验收判据（可复核命令）

```sh
# 若提案被接受，验收 = 默认值逐字节等价 + 键存在
gsettings list-keys mobi.phosh.shell | grep -E '^(home-drag-threshold|animation-speed)$'   # 期望 2 行
gsettings range mobi.phosh.shell home-drag-threshold                                        # 期望 'd'
gsettings reset mobi.phosh.shell home-drag-threshold && gsettings get mobi.phosh.shell home-drag-threshold  # 0.3
# 行为判据（需人目视，属 T36 同窗）：阈值 0.3 vs 0.5 时「上滑到 overview」的起效点不同，其它行为不变
# 默认不回退：meson test -C build   # 上游 tests/ 截图对比应 0 差异
```

## 6. 上游化三问门

### Q1 — 是否重复（同一件事已有 issue/MR？）

**就这两个键而言不重复**。逐条核过 phosh issues 全量前 3 页（300 条，2026-11-29 现查）标题中含
`threshold|animation|speed|duration|gesture` 的：`#1368`（折叠末尾闪烁）、`#1365`（closed）、`#1271`（锁屏误触丢数据）、
`#1198`（**open**，2025-03-28，3 notes，「Window switching fade does not obey
`org/gnome/desktop/interface.enable-animations`」）—— **没有一条**要求「阈值/时长可配」。
最相邻的是 **#1198**：它要的是「总闸要真的管事」，与 `animation-speed` **同族但不同诉求**（一个是 obey-or-not，一个是倍率）。
⇒ 投之前必须在正文里**显式引用 #1198** 并说明差异，否则会被并单。

### Q2 — 是否上游已在做（in-flight）

**不在做，且方向相反**。近 90 天相关动作全是**把动画做对/做省**，不是「让它可调」：
phosh **!1950**（`drag-surface: Separate animation from dragging`，merged 2026-10-12）、
**!1953**（`home: Let thumbnail-overlay animation default to off`，merged 2026-08-13）、
**!1944**（zoom-to-overview，merged 2026-10-26）+ phoc **!804**（merged 2026-10-03）。
phosh MR 列表（前 100 条，2026-11-29 现查）标题含 `schema|animation|threshold|setting` 的**无一条加配置键**。
⇒ 该提案在 upstream 属「新诉求」，不是在办事项的重复劳动。

### Q3 — 归属层（phosh / phoc / wlroots / 协议）

**phosh**，且只有 `home-drag-threshold` 严格属 phosh（阈值在 `src/home.c:31`，由 phosh 消费）。
`animation-speed` 是个**跨组件**问题，必须在正文里拆开说清：
- phosh 侧（revealer 400 ms / deck 200 ms）→ phosh 键；
- phoc 侧（窗口淡入 `src/view.c:28` `PHOC_ANIM_DURATION_WINDOW_FADE 150`、手势捕获窗 `src/gesture-swipe.c:21` `CAPTURE_THRESHOLD_MS 150`）→ 若要一起可调，得是 **phoc 的键**（`mobi.phosh.phoc`）；
- **不该进 wlroots**（wlroots 不持有时长语义），**不该进协议**（纯本地偏好）。

### 门结论（三问合成 ⇒ 该不该投、按什么顺序）

**技术上门是通的（无重复、无在办冲突、归属层清楚），但「值得投」这一步被用户裁决否掉了本机动机**：

- `archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §9（用户 2026-11-28 真机裁决）：
  「**底部 home-bar 手势**（P7 zoom 过渡等）→ **保持 phosh 默认即可，是正常的** ⇒ 本报告 §5 的 home-bar 项**关闭**」；
  「revealer 400 ms / deck 200 ms 硬编码（P9 等）→ **暂不评价，等收集场景反馈** ⇒ **挂起**」。
- ⇒ 本机**没有**「我需要这个键」的诉求了。剩余可投理由只有「可配性本身对上游有用」这一条泛化主张，**弱**。
- **建议**：**置底**（不进下一轮投递队列）。若日后要投，顺序 = ① `animation-speed`（有 #1198 可引用、痛点更普适）
  ② `home-drag-threshold`（只在有人真的抱怨「上滑太远/太近」时）。

## 7. 残留 / 未证实

| # | 项 | 状态 |
|---|---|---|
| R1 | 用户 2026-11-28 裁决已关闭本机 home-bar 手势诉求、挂起时长诉求 ⇒ **U2 的立项动机失效** | 见 §6 门结论（本 lane 只记录，不改 TASKS） |
| R2 | 上游 `main` 的 `src/home.c` 行号 = `:37`（`archive/20261219-reports-old/phosh-gestures-assessment-20261128.md` §2.2 记），本 lane **未 clone main 复核** | 未证实（本目录行号一律取 0.46.0 tarball） |
| R3 | `mobi.phosh.shell` 22 个键的逐条清单来自报告 §2.3，本 lane 未用 API 重抓 | 未复核（API 单件端点本轮 406） |
| R4 | 「GSettings 加键不改截图」是推断（依赖默认值不变） | 未证实（无 CI 跑） |
| R5 | 0.46 `osk-unfold-delay` 的 [0.5,2.0] 范围**无代码 clamp**（grep `0.5|2.0` 于 `src/settings.c` 零命中）⇒ 新键若照抄该形态，范围只是文档约定 | 已核实到「找不到 clamp」，不等于「上游不打算 clamp」 |
