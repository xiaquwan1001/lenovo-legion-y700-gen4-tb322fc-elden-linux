# phosh 家族在飞 PR/MR 内容打磨建议书（第 141 轮 lane A，2026-12-19）

> 性质：**只读分析**（零外发：未改上游代码、未 push、未发评论/信、未开 MR；零设备动作；未改 SSOT）。
> 上游现查时间：2026-12-19（CST 晚）`env -u https_proxy … glab api --hostname gitlab.gnome.org` 直连；原始 JSON 落 `out/phosh-pr-polish-20261219/`。
> 标记：**【直接】**= API/本地文件原文；**【解读】**= 基于证据的判断；**【推断】**= 未证实（不进结论）。
> 本报告只给**建议**，所有外发/改代码动作留给后续批次（需用户/H54 等人工门）。

---

## 0. 一页结论表

| 对象 | 现态（note id / 日期，API 现查） | 主建议 | 优先级 | 依据：guido 建议 | 依据：本仓设计 | 依据：guido 活跃 MR/issue |
|---|---|---|---|---|---|---|
| **phosh !2005**（monitor power-save，T79） | `opened` 非 Draft；sha `521037e`；描述 941 字符；我方回帖 note **2969966/2969967**（2026-12-18T03:12Z）；guidog 末条 **2969350**（12-17T15:18Z，`resolved=True`）；全部讨论已 resolve；pipeline 1167857 `status=manual` | **不再改代码、不 ping**。等内容；若 guidog 再提「更精炼」（2969003），只压描述（≤700 字符，问题/改动/测试三段）。补查 1167857 阻塞 job 是否真跑 | P2 | 2969349/2969350 四点已逐条改完并回；「focus on the open MRs and have those in good shape」 | T79 判据：描述 ≤1200 字符 / ≤30 行 ✓；AI 披露 ✓ | guidog 12-17/18 仍在同仓评审（!2022/!2023/!2024/!2025/!2026）；他期望现有 MR「先磨好」 |
| **phosh !2018 + #1165**（rotation-suggest，T84） | !2018 `opened` 非 Draft，sha `aed8d787`（12-09）；描述 **1507 字符**；**MR 本身 0 条人工 note**；review 往返全在 #1165：guidog 末条 **2959715**（12-07T15:11Z），我方 **2960275**（12-08T01:04Z）；11 天静默 | **内容修：描述 1507→≈1000 字符（三段式），把「测试覆盖/未覆盖」一段压成两行**；按 7 天 ping 口径可发**一封**≤6 行简短 ping（只陈述状态、无长文）。不改代码 | P1 | 2953857/2958629/2959706/2959715 四点均已满足（独立 layer surface、无 gsettings key、orientation-lock 恒释放、`off/sensor/sensor-suggest` 枚举）；2959358「it's how you handle LLM interaction」 | D3 输入法/桌面交互约束（「点击=意图」、不做多余可配置性）；T84 MR scope 报告 | phosh#65/gtk!10010 是 GTK4 主线；rotation 邻域 guidog 在动 phoc #407（panel orientation sensor）、phosh !2018 无冲突 |
| **pms #26**（applications 自适应面板，T133/H54） | `opened`；guidog **2964976**（12-13T13:24Z，四条）+ **2969476**（12-17T16:47Z，副标题）；我方 **2965025**（12-13T15:10Z）+ **2969970**（12-18T03:16Z，已改+本地测试 13 条）；**未开 MR** | **先在 `applications-panel-26` 分支提交 comment 修复（现为未提交工作区）**；开 MR 前把描述压到 ≤1 屏（问题/形态/「只加 UI，不改 phosh 语义」/Closes #26）；描述里预告「app-filter-mode（#28）不在本 MR」以免预期错位；继续等 guidog 一句认可（H54） | P1 | 2952139（新面板+每 app 子页+整体 reset）、2964976 四条（已改）、2969476（已改） | D25（app 网格长按菜单已投 !2013 被否 ⇒ 落点就是 pms）；T133 C1–C6 全 PASS | pms !416（updates-panel，12-17）、!411（panels: Drop toast-overlays，12-10）、#128（panel-switcher list model）、#28（app-filter-mode 配置，明确 related #26） |
| **phoc !829 + #437**（edge-swipe，Draft，T35/D13） | !829 `opened` Draft；sha 仍 `c2d2bf38`（**11-28 后未改**）；描述 1315 字符（仍写「cursor close」旧形态）；guidog 7 条评审 **2966911–2966917**（12-15T13:12Z）+ 总评 2966917；我方回帖 **2967057**（12-15T14:48Z）承诺改，**6 条 inline 至今 `resolved=False`**；#437（12-15 开）**0 条人工回复** | **欠账最重**：按 2967057 逐条落代码（全边缘通用、阈值/属性化、只识别+发信号不做动作、类文档/版权/命名/signal=`swipe`）、改 MR 描述为 gesture-only 形态并压到 ≤900 字符、推后逐条 resolve；#437 暂不重复 ping（4 天，且协议侧等 #343） | **P0** | 2966911–2966917 六条代码评审 + 总评「can't move until there's a generic protocol **unless you want to work on the gesture itself (without any consumers) yet**」= 明确允许无消费者手势本体 | D13（lisgd 本地过渡已在役；协议层先行的用户裁决）；T35「验收改成协议层有结论后再交」；r134 报告：手势阈值/方向已真机验 | phoc !831（layer-surface 离屏 frame-done，12-14）、!828（layer-shell-effects 拖拽手势补偿，11-20）、#125（guidog，11-28）、!741/!785（wlroots 0.21-dev 跟踪）⇒ 手势/layer-surface 是他的活跃面 |
| **phoc !838 + #438**（per-output layout-transaction，T136） | !838 `opened` Draft；sha **`9311df36`**（12-17T05:02Z）；**pipeline 1167227 = success**（`build-gtkdoc` 已 success，CI 阻塞**已解**，T136 正文末节「未应用未 push」已过期）；描述 931 字符；**0 条人工 note**。 #438：guidog **2968452**（12-16T18:07Z），我方 **2968796**（12-17T02:40Z）；2 天静默 | **保持现状等评审**，不改描述；下一步（有设备窗时）补「transform→事务结束耗时 / freeze-only vs 动画 A/B」数字后再回 #438 一次；**不 ping** | P1 | 2968452 四点：区分 mode/transform ✓、per-output 事务 ✓、不硬编码时长 ✓（gschema 默认 250 ms/0 关）、GTK3 慢（!1986）⇒ 动画不额外拉长等待（待测量） | T136 本仓判据 R1–R5；r122 延迟 A/B 报告；T136 §「最末节」查重 0 同题 | phosh !2023（drag-surface unfolded margin，12-14，guidog）与 folded margin 交互；phoc !831 同属 layer-surface/动画链 |
| **stevia !350 + #72**（分栏键盘，Draft，T133/#72） | !350 `opened` Draft；sha `d9e43aa`（12-16T11:41Z）；pipeline `success`；描述 **1159 字符但仍是旧派生类形态**（与 14:22 回帖自相矛盾）；guidog 末条 **2968109**（12-16T11:26Z：current/split/wide 三变体 + 偏好「宽屏自动用 wide、split 为选项」）；我方 **2968136**（12-16T11:41Z：不同意自动切）；**16 条 resolvable note 全 `resolved=False`** | **先设计后代码**：不改代码（guidog 明确「pin down the full design first」2967240）；**立刻可做的内容修 = 把 MR 描述重写为已对齐方向**（regular layout + spring/spacer、无 split 分支、当前派生类为待议项），否则描述继续在展示他否掉的实现；下一封回帖只答「三变体 + 自动 vs 显式」一个决定并给数据模型（参照 #82 与 !351） | **P0**（描述重写）/ P1（回帖） | 2966956「Split layouts are regular wide layouts with some spring factor」；2966964 六问；2967240「pin down full design first」；2966664/!351（key 对象格式）；2968109 三变体 | 分栏用户裁决（`stevia-split-kbd-decisions-r96` D1 不自动切、D2 两枚 2u 空格贴内缘、D4 保留 stagger、D3 不做键位可编辑）；ux-ime-line（「tap vs 拖拽」交互事实） | stevia **!351**（guidog，12-15，note 2967462「v1.1 - Guard against NULL symbols per discussion in !350」⇒ NULL fix 已归他）；stevia **#82**（Automatic scale down for landscape，guidog）；!278（Port to GTK4 Draft） |
| **stevia #127**（欠一份 cleanup MR） | `closed` 12-02；我方 **2955056**（12-03）承诺「one-commit MR 删 `on_keypad_symbol_pressed()`」；至今未发 | 低优先；等 !350 收口后再发一枚 1-commit 小 MR（`references #127`），或并入下一批，不单独 ping | P2 | 2953881「Closing as discussed, feel free to send a cleanup MR separately」 | D3/ux-ime-line 已证该函数无调用方 | 与活跃线无冲突（纯删除） |
| **stevia #1329 / !348** | !348 merged 12-04；#1329 末条我方 12-02T10:54Z；无待投 | **零动作**（T95 已裁 #1329 更正不发） | — | — | T95/UPSTREAM §7 | — |
| **wayland-protocols #343**（T74/T85） | 本地快照（12-19 r134）：20 人工 note，末条 Quackdoc 12-18T21:00Z；Draft MR 备料包 `draft-20261219/` 就绪，**等用户批准**。本轮 fd.o API 匿名 401，**未现查** | 只记关联：它是 !829/#437 的协议前置；**不外发**（等用户批） | P2（背景） | 11-28 note 2949005「you need to establish that on a Wayland protocol level/toolkits first」 | T85/T74 立场：per-surface、`experimental/`+`xx_` | guidog 在 wayland-devel 11-30 表态（T85）；无新 gnome 侧动作 |
| **phosh#65 / gtk!10010**（背景路线） | !1563 已关账（12-18）；#65 `opened`（12-18 更新，阻塞项= GTK 自定义 surface）；gtk!10010 `Draft`，**author guidog**，updated **2026-12-18T10:22Z** | **不投入** !1563/gtk4-layer-shell 追加工作；若要帮 GTK4，唯一落点 = #65 的 main-ready 小项或 gtk!10010 实测反馈 | P2（背景） | 2969324「roads we're not going to take … working on a proper GTK side solution」 | `phosh-gtk4-route-map-20261218.md`、`phosh-1563-guidog-audit-20261218.md`、`gtk-nav-hook-surface-20261219.md` | gtk!10010（12-18 仍在更新）、#65 |

**跨对象总约束（最重要的一条）**：guidog 2026-12-17T15:18Z note **2969350**（!2005 内，`resolved=True`）：
> "Please be more careful. Rather than flooding other issues it would be better to focus on the open MRs and have those in good shape, otherwise I won't be able to review them."

⇒ 我们当前有 **5 个 open MR**（phosh !2005/!2018、phoc !829/!838、stevia !350）+ 1 个待开（pms #26）。本轮之后的外发口径建议：**不新开 MR、不跨 issue 刷屏、每次只推进一件「在飞件」**，优先把 P0（!829 欠账、!350 描述）做成可评审状态。

---

## 1. 逐对象详细建议

### 1.1 phosh !2005（monitor power-save；T79）—— P2，只等对方

**现状证据【直接】**
- MR：`opened`、非 Draft、sha `521037e5246…`、updated `2026-12-18T03:29:53Z`、描述 941 字符、`user_notes_count=27`；pipeline 列表最新 `1167857`（`status=manual`，`2026-12-18T03:34:31Z`）。
- guidog 12-17T15:18Z 四条 inline（2969347 无关缩进×2、2969349 `g_return_val_if_fail`/`g_assert` 里不能有程序流+「You still skip early and don't introduce a 2nd commit as requested」、2969350 上文总评），全部 `resolved=True`。
- 我方 12-18T03:12Z 回帖 **2969966**（逐条：还原两处无关格式、把 request 移出 `g_return_if_fail`、拆成 `7d2373d` + `75c0682` 两 commit）与 **2969967**（「I'll keep comments focused on the open MRs」）。
- 更早 guidog 2969003（12-17T11:07Z，`resolved=None`，非 inline）：「Looking better. We can still make this more to the point though, I think.」——针对描述/措辞。

**guido 要求逐条核对**

| 要求 | 来源 | 状态 |
|---|---|---|
| failed handler 里置 mode=on 并丢对象、每次重新请求（另一客户端走后再取回） | 2934439（11-14） | ✅ 已做（`phosh_monitor_request_output_power()` 共享） |
| 抽公共函数 | 2952579 | ✅ |
| 两条注释改「假设」语气 | 2952581/2952582 | ✅（描述里也写 "Both statements are assumptions"） |
| 不要无关缩进 | 2968998 / 2969347/2969348 | ✅ 2969966 已还原 |
| helper 改名 `update_power_mode()`、从 `wlr_output_power_handle_mode()` 同用 | 2968996/2969002 | ✅（12-17 `936d952`） |
| `request_output_power()` 返回 `gboolean` | 2969000 | ✅ |
| `g_assert`/`g_return_*_if_fail` 里不得有程序流 | 2969349 | ✅ 2969966 声称已移出 |
| 拆 2 commit | 2969349 | ✅ 2969966（`7d2373d` + `75c0682`） |
| 描述更精炼 | 2969003 | 🟡 941 字符已达标（T79 靶 ≤1200/≤30 行），是否再压 待 feedback |

**本仓设计约束**：T79「描述 ≤1 屏 / 不含背景段与自证段 / 不造术语」——现描述是「问题→改动→测试」三段，**已符合**；D3/桌面交互无关，不需额外章节。

**guidog 活跃投入带来的约束/机会**：他 12-14→12-17 在 phosh 连开 5 个 MR（!2022/!2023/!2024/!2025/!2026）。说明他的评审带宽正在 phosh 上；同样的品控口径（小 commit、无无关格式、少注释）适用于我们全部在飞件。

**具体调整建议**
1. **代码不改**；本轮无动作。
2. 复核 pipeline `1167857`（`status=manual`）里阻塞 job（build/unit）是否真跑过——本轮 API 对 pipeline/jobs 端点 404（WAF 抖动），**未核**，列为下一轮只读核对项（**不要**因此重推或 amend）。
3. 下一封回帖**只在 guidog 提问时**发；若他再说描述啰嗦，把「Tested on Lenovo Y700 …」压成 1 行、共 ≤700 字符。

---

### 1.2 phosh !2018 + issue #1165（rotation-suggest；T84）—— P1，内容修 + 可 ping 一次

**现状证据【直接】**
- MR !2018：`opened` 非 Draft、sha `aed8d787`（12-09T09:12Z）、updated `2026-12-09T09:12:57Z`、描述 **1507 字符**、**`user_notes_count=0`**（7 条 note 全是系统 note：2959025/2959030/2959031/2960276–2960278/2961461）。
- Issue #1165：`opened`、11 条人工 note；guidog 末条 **2959715**（12-07T15:11Z，枚举建议）、我方 **2960275**（12-08T01:04Z，已改并回）；#1165 的 9 条 resolvable note 全 `resolved=False`。
- 阻塞/等：guidog 评审（11 天）；pipeline `1160454` 从 12-07 起未见读数（T84 记「跟读」）。

**guido 要求逐条核对**

| 要求 | 来源 | 状态 |
|---|---|---|
| 不要「tilted ≥40° for ~300 ms」假 API（iio-sensor-proxy 只给 `AccelerometerOrientation` + Claim/Release） | 2953857 | ✅ MR 描述用 AccelerometerOrientation + 300 ms dwell |
| 按钮用独立 layer surface（既有 `PhoshLayerSurface` 模式） | 2953857 | ✅ `rotate-button.*` + 既有 pattern |
| 「不加可配置性」——不新增 gsettings key | 2953857、「nothing configurable」 | ✅ 无新 key |
| `orientation-lock` = 「never rotate」，打开时按钮绝不出、且**必须恒释放传感器** | 2959706/2959715 | ✅ `claim_or_release_accelerometer()` 只按 blanked/locked/mode；`should_hint()` 读 mode + not locked |
| 扩 `PhoshRotationManagerMode` 枚举（`off`/`sensor`/`sensor-suggest`）替代布尔 | 2959715 | ✅ 已改（ba68941）；标题已改 `rotation-manager: add a sensor-suggest mode` |
| 措辞翻转「written by me, reviewed by $tool」 | 2958629、2959358 | ✅ 描述已写 |

**本仓设计约束**：`TASKS/dim/D3`（输入法/桌面交互：点击才是意图，拖拽不算——本 MR 只有「点按钮」一种施加方式，符合）；T84 MR-scope 报告：`rotation_suggestions_enabled` 常量删除、无 sysfs 直读；D13/T85 的「协议先行」不适用于本 MR（不是 back 语义）。

**guidog 活跃投入带来的约束/机会**：phoc #407「Needs to apply panel orientation orientation sensor is active」（guidog）与 phosh !2018 的 `PhoshRotationManager` 同领域 ⇒ 评审对齐口径 = **传感器 claim 生命周期**（我们的 `claim_or_release_accelerometer()` 改动要经得起对读）。phosh !2022/!2023/!2024 显示他偏好「小而独立的 prep/fix 提交」——我们的 6 个提交里若还有「行为调整+新对象」混在同一 commit，需自查；本轮仅建议。

**具体调整建议**
1. **描述重写（不改代码）**：1507 → ≈1000–1100 字符 / ≤20 行，三段：
   - 问题：auto-rotate off 时只能进 quick settings 转回；Android 有 rotate 按钮；
   - 改动：`PHOSH_ROTATION_MANAGER_MODE_SENSOR_SUGGEST` + 只读 `suggested-transform`（~300 ms dwell、5 s 过期、不施加）+ 独立 layer-surface 按钮；
   - 测试：单测覆盖（生命周期/自然方向/四向几何/三种不该提示态）+ **明确写「claim 与 match 决策需 shell+sensor-proxy，未单测」**（保留诚实句，别删）。
   - 删掉可从 diff 读到的实现细节（保留 `Closes #1165`、`Assisted-by:`）。
2. **ping（可选，一封）**：按本仓 ping 口径（静默 >7 天且最后发言是我方 → 允许一次），且要在描述重写之后。≤6 行、只陈述：MR 自 12-08 已按枚举+lock 两点改完、测试与构建读数（`ninja 993/993`、`meson test Ok 2 / Fail 0`）、请评审；**不提新问题**。
3. **讨论收口**：#1165 里被 2960275 回掉的两条（2959706/2959715）是否 resolve 留给后端口径——**建议不主动 resolve 他人在 issue 里的提问**（避免「自说自话」；与 !2005 的 MR 内讨论不同：那里是我们自己的 MR）。
4. 下一轮只读核对 pipeline 1160454 的最终状态（本轮未取到）。

---

### 1.3 phosh-mobile-settings #26（applications 面板；T133/H54）—— P1，先把本地件整理成 MR-ready

**现状证据【直接】**
- issue #26：`opened`、18 条 note（`user_notes_count=15`）；guidog **2964976**（12-13T13:24Z，四条）+ **2969476**（12-17T16:47Z，副标题）；我方 **2965025**（12-13T15:10Z）+ **2969970**（12-18T03:16Z）。
- 本地：`~/src/pms-133-adaptive` 分支 `applications-panel-26`（基 `53eff94`）；12-18 的 comment 修复**仍在工作区未提交**（补丁 `patches-userland/pms-26-row-comment-20261218/0001-applications-panel-use-app-comment.patch` `git apply --check` rc=0；chroot 构建 384/384、`meson test force-adaptive application-sections` 2/2 suite 13 条 PASS）；**未开 MR**。

**guido 要求逐条核对**

| 要求 | 来源 | 状态 |
|---|---|---|
| 新「Applications」面板 + 每 app 子页（不用 toggle 列表） | 1800537 / 1800553 / 2952139 | ✅ |
| 面板级整表「Reset to default」（不是 per-app） | 2952139 / 2964976 | ✅ |
| 行尾 `>`（`go-next-symbolic`）而非对勾 | 2964976 | ✅ |
| 代码结构预留 portal/notification 权限（子类 + 注册表） | 2964976「Make sure to structure the code so that we can add portal and notification permissions as well」 | ✅ `MsApplicationSettingsSection` 基类 + `ms_application_sections` 注册表（r96 报告） |
| 面板别叫「adaptive apps 面板」 | 2964976 | ✅ 标题 Applications、子页内 `Adaptive` 分组 |
| 行显示应用名 + Comment（非 desktop 文件名） | 2969476 | ✅ 2969970 已改（`g_app_info_get_description()`，空则不设副标题） |

**本仓设计约束**：`TASKS/dim/D25`（app 网格长按「mark as adaptive」= 已投 !2013 被 guidog 判「distro feature→放 pms」⇒ 落点就是 pms#26，**不要再往 phosh 提**）；T133 C1–C6 判据全 PASS（UI→gsettings→行为双截图）；PITFALLS #654（上机替换必须 divert+hold）。

**guidog 活跃投入带来的约束/机会**
- pms !416（`updates-panel`，guidog，12-17）：正在把「启用特性」做成面板级列表 + `needs-attention`；!411（`panels: Drop toast-overlays`，12-10）正在删 toast 叠层 ⇒ 新面板**不要用 toast-overlays**、沿用当前 `MsPanel` 基类与 panel-switcher 的 `enabled_panels` 模型（#128）。
- pms #28「Allow to configure app-filter-mode」（guidog，明确 related #26）⇒ 将来「显示全部/仅自适应」的开关会落在同面板。**MR 描述里一句「app-filter-mode 设置不在本 MR，后续可加在同一面板」**可避免预期错位。

**具体调整建议**
1. **提交 comment 修复**到 `applications-panel-26`（现在只是工作区改动；不提交则 MR 开不出来）。
2. **开 MR 之前**：按 H54 等 guidog 一句认可；若 12-19 后仍无回复，可考虑在 #26 用 ≤5 行问一句「shape 按 12-13/12-17 已改完，可否开 MR？」（**不要**贴长截图墙；最多 1 张面板图）。
3. **MR 描述模板**（≤1200 字符 / ≤20 行）：一句「放哪+为什么放这」→ 形态（Applications 面板/每 app 子页/面板级 reset / 只写 `mobi.phosh.shell force-adaptive`，无新 schema key、无 polkit、不重启 shell）→ 测试（`force-adaptive` + `application-sections` 13 tests；`meson test` 全量 12 Ok/2 环境性 Fail，需在 MR 写清「2 条在未改基线树上同样失败」否则会被当回归）→ `Closes #26` + `Assisted-by:`。
4. 描述里**显式列出与 #28 / !416 / #128 的关系**（上面「活跃投入」两条），把 guido 的活跃方向接进来而不是绕开。

---

### 1.4 phoc !829 + issue #437（edge-swipe 手势；D13/T35）—— **P0（欠账最重）**

**现状证据【直接】**
- MR !829：`opened`、**Draft**、sha **`c2d2bf38e362…`**、created `2026-11-28T06:03Z`、updated `2026-12-15T14:48Z`（= 我们发回帖的时间，**代码自 11-28 起未变**）、描述 1315 字符、`head_pipeline=success`。
- guidog 12-15T13:12Z 六条 inline + 总评（`/notes` 现查）：
  - 2966911 `gesture-edge-swipe.c:2`：「There's no such thing, there's "The Phosh Developers", yourself of Phosh.mobi e.V. if you want to ensure we can keep copyright consitent.」
  - 2966912：「There's no class doc here, instead `new` documents it which is not the pattern used elsewhere.」
  - 2966913：「You also need a threshold for gesture acceptance / rejection.」
  - 2966914：「This needs to be a lot more generic to handle all screen edges.」
  - 2966915：「These should to be properties of the class, not hardcoded.」
  - 2966916：「This breaks layering. A gesture is about being detected and emitting state, not about the action taken.」
  - 2966917（总评）：「I left some comments, this can't move until there's a generic protocol **unless you want to work on the gesture itself (without any consumers) yet**.」
- 我方回帖 **2967057**（12-15T14:48Z）逐条承诺：改版权、阈值变 property、class doc 移上方、不调用 `phoc_gesture_set_sequence_state()` 直到过阈值、signal 改名 `swipe` 只带 edge、删 `send_touch_cancel()` 与 close 路径、枚举四边缘、阈值按垂直边缘距离量。**6 条 inline 至今 `resolved=False`；代码未改未 push**。
- issue #437（12-15T11:45Z 开）：1 条系统 note（mentioned in !829），**0 条人工回复**。

**guido 要求逐条核对**：6 条全部 **欠账（未落地）**；回帖承诺了「删 cursor close、去 consumers」，但 MR 描述 1315 字符仍在写「then closes the focused view … close keybinding action」——**描述与承诺矛盾**。

**本仓设计约束**
- D13：本地过渡 = `lisgd-edge-swipe`（在役）；协议层结论前不投消费者；用户 11-28 裁决：封装进合成器、允许开写 MR、目标含「应用返回→应用栈→shell 关闭」逐级意图（但该意图依赖 #343）。
- 手势「几何/阈值」已有真机取证（`reports/phoc-touch-swipe-20261213.md`、`device/archive/2026-12-21-decisions/touch-feature-proposal-r91-20261213.md` §3：`PhocGestureSwipe` 只吃 touchpad，触摸类只有我们的 `PhocGestureEdgeSwipe`；该报告同时指出「三指下滑」会是同型新类）⇒ 这个类会被复用，**通用性（2966914）不是可选项**。
- `reports/gtk-nav-hook-surface-20261219.md`：GTK 侧挂点选型 B（`GdkSurface` 信号 + `set_navigation_availability`）与 per-surface 规范稿一致 ⇒ 手势 signal 只带 `edge`（不含 back 语义）与协议方向一致。

**guidog 活跃投入带来的约束/机会**
- phoc !828（guidog，`layer-shell-effects: Compensate for offset when accepting drag gesture`，11-20）与 !831（`layer-surface: Send frame-done to off-screen surfaces`，12-14）显示他在动 **gesture acceptance / drag layer surface** 这条线；`PhocGestureDrag` / `layer-shell-effects` 的 accepted-offset 处理是我们「过阈值才 claim」最应抄的模式。
- phoc !785（`Track wlroots 0.21-dev`）⇒ 手势类不要依赖 wlroots 私有内部字段（**推断**：影响映射表，需 rebase 时核）。
- phoc #125 仍是他 11-28 挂着的同一议题；他 11-28 note 2949005 已要求「先协议、后代码」+ 减 verbosity ⇒ 我们的下一次动作必须**先是代码（gesture-only）与描述**，而不是再发解释性长文。

**具体调整建议（不改上游；给执行清单）**
1. **代码（后续批）**：按 2967057 落 6 条 —— ① 版权 `The Phosh Developers`；② `min-threshold`/`threshold-fraction` 变 GObject property（与 `edge-width` 并列）；③ 类文档移类上方；④ 四边缘通用（enum top/right/bottom/left，阈值按垂直边缘方向量）；⑤ 过阈值才 claim、沿边或第二指则 deny；⑥ signal `swipe` 只带 edge，**删** `send_touch_cancel()`/close/back 命名。
2. **描述改写**（可与代码同批，或现在先改？建议**与代码一起**改，避免描述先于代码「说空话」）：≤900 字符，结构 = 「只做手势识别与状态发射（无消费者）；边缘/阈值/claim 语义；编译/单测/真机读数；Draft 原因=等 #343 协议」，删掉所有「close」「back」措辞。
3. **讨论收口**：推送后**逐条**在对应 inline 回一句「done in <sha>」并 resolve（不要一条总评解决全部）。
4. **#437**：暂不 ping（4 天）；若要推进，等 #343 有维护者答复或 !829 手势-only 版推上去后，在 #437 贴一行「gesture-only 版已更新，协议侧仍等 #343」即可（≤3 行）。
5. **提交拆分**：prep（无行为：版权/文档/属性化）→ feature（信号与 claim 逻辑）→（若需要）tests；对齐 guido「fixes/prep/feature」偏好（2966575）。

---

### 1.5 phoc !838 + issue #438（per-output layout-transaction / 旋转过渡；T136）—— P1，现状健康，等评审

**现状证据【直接】**
- MR !838：`opened`、Draft、sha **`9311df362f2a…`**、updated `2026-12-17T05:02:15Z`、描述 931 字符、`user_notes_count=0`（2 条系统 note：2968820 加 2 commits、2968821 加 1 commit）、`head_pipeline=success`；pipeline 列表 `1167227 success (9311df36)`、`1167226 failed (96251761)`、`1167198 failed (f356af96)`。
- `changes` 现查：6 文件；`src/output.c` 已含 `Returns: (transfer none): The output's layout transaction`；`layout-transaction.c` 用 `int64_t starttime`。
- `reports/t136-mr838-ci-fix-r124-20261217.md` **已证**：CI 唯一阻塞 `build-gtkdoc` 已由并发 peer 修完并 push，pipeline `1167227` 全绿（13 success / 2 failed allow_failure / 1 manual）⇒ **T136 正文末节「修复草稿未应用未 push」为陈旧叙述，以本节为准**。
- #438：guidog **2968452**（12-16T18:07:39Z，四点），我方 **2968796**（12-17T02:40:32Z，四点计划 + 延迟测量承诺）；`user_notes_count=2`。

**guido 要求逐条核对**

| 要求 | 来源 | 状态 |
|---|---|---|
| 不只旋转，还要处理 mode change（或显式区分） | 2968452 | 🟡 本地序列 0005 已分类（transform/mode/scale）；**MR !838 只是 prep**，未含 |
| per-output 事务 | 2968452 | ✅ !838 本体（`PhocOutput` 持有 `PhocLayoutTransaction`；`PhocLayerSurface` 按输出 join/ack） |
| 不要硬编码动画时长 | 2968452 | 🟡 本地 0005 改 gschema `output-transition-duration` 默认 250 ms / 0 关（尚未进 MR） |
| GTK3 phosh 新 buffer 慢（phosh!1986），别拖长等待、可能不 feasible | 2968452 | 🟡 已回帖承诺「设备测 transform→事务结束耗时 + A/B」；**测量未做**（设备暂不在 phosh） |

**本仓设计约束**：T136 判据 R1–R5（R1 无黑屏、R2 过渡可见、R3 输入坐标、R4 不破坏在役、R5 回滚）；T136 专项调研 `t136-gtk3-gtk4-buffer-latency-20261217.md`：上游旋转等待 ~1.2 s、!1986 已关（等 GTK4）；`t136-latency-ab-r122` 为 A/B 计划。

**guidog 活跃投入带来的约束/机会**
- phosh !2023 `drag-surface: Fix setting of unfolded margin`（guidog，12-14）修了 unfolded margin 的拷贝粘贴错误 ⇒ 我们序列里「folded drag layer surface 尺寸变化跟新 folded margin」那枚 prep 的**前提正在变化**：合入后 folded margin 才真正生效，需要在 rebase 时复核该枚是否仍需与 phosh !2023 配套（**推断**：可能形成「phoc 侧 + phosh 侧」一对，描述可显式引用 !2023）。
- phoc !831（离屏 layer-surface 发 frame-done，12-14）⇒ 它会影响 layout transaction 里 layer-surface 的 ack 时机；!838 描述可加一句「不依赖 !831 但与之相邻」以免评审误会（**解读**：!831 说明 guidog 已在关注 layer-surface 配置/帧回路）。

**具体调整建议**
1. **不改代码、不改描述、不 ping**（2 天）；等 guidog 对 !838 的评审。
2. 有设备窗后先补 #438 的测量（transform→事务结束耗时分布；freeze-only vs 动画总时长 A/B；phosh 侧 ~1.2 s 基线对照），一条回帖 ≤8 行 + 1 张表；**这是解掉「你 likely not feasible」的唯一硬证据**。
3. 后续 feature MR 描述要显式写「默认 250 ms、0 关；不额外拉长总时长；mode 变化等比 fit」，并回答 gschema key 名的接受度（2968796 已问）。
4. 如果 !831 或 phosh !2023 先合入，rebase 后跑一遍 chroot 构建（T136 已定配方）再更新描述一行。

---

### 1.6 stevia !350 + issue #72（分栏键盘；Draft）—— **P0（描述）/ P1（设计回帖）**

**现状证据【直接】**
- MR !350：`opened`、Draft、sha `d9e43aa63c94…`（12-15T10:38Z 那轮；updated `2026-12-16T11:41:11Z` = 我们发设计回帖的时间）、pipeline `success`、描述 1159 字符。
- 描述现文（API 读取）仍写：「Plain layouts stay on PosOskWidget's regular grid; **PosOskSplitWidget derives from it** … The layout JSON spells out all keys (**`null` marks the switch to the right cluster** …) … Split into fixes (`Don't add NULL symbols to the symbol list`), prep, feature」——**与 12-15T14:22 我方回帖 2967008/2967009/2967010 承诺（改回 regular wide layout + spring/spacer、撤派生类、撤 NULL fix）完全矛盾**。
- guidog 12-15（第一/二轮）+ 12-16：2966574 `test_`？、2966575（为何不与普通布局统一/若不能为何不用派生类；要 fixes/prep/feature 拆；缺测试）、2966664「That's not how such keys are added. See !351」、2966956「**you can't break the layout code like this. Split layouts are regular wide layouts with some spring factor**」、2966957（NULL symbol 质疑）、2966964（六问：实现逻辑/配置怎么工作/spring 如何把两簇推到边/布局如何产生/如何选择/何时提供）、2967240「A `PosOskSplitWidget` might still be useful. That's why I'm arguing that you **pin down the full design first**」、2968109（12-16T11:26Z：三变体 current/split/wide；偏好「Detect modes were wide layouts work well (e.g. landscape on phones) and use them automatically. Then make `split` an option that uses those layouts to make them split.」）。
- 我方 12-16T04:05Z **2967915**（设计提案）→ 12-16T11:41Z **2968136**（同意 one file per base layout；**不同意自动切**，主张显式选择）。**guidog 之后无回复（3 天）**。
- **16 条 resolvable note 全 `resolved=False`**（含他的 7 条评审、我们的 3 份回帖与设计提案）。

**guido 要求逐条核对**

| 要求 | 来源 | 状态 |
|---|---|---|
| 单个 layout 不得有 split 特殊分支；split = regular wide layouts + spring factor | 2966956 | ❌ 代码仍是 `PosOskSplitWidget` + `null` 标记（未重写） |
| key 的加照 !351（key 对象，不是 marker helper） | 2966664 | 🟡 已改功能键为 key 对象（2966725），但 `null` cluster 标记与派生类仍在 |
| 拆 fixes/prep/feature + 测试 | 2966575 | ✅ 3 commits + 6 子测（`test-osk-split-widget`）；重写后应重新按新设计拆 |
| NULL symbol 质疑；不在本 MR | 2966957 | 🟡 已承诺撤；**guidog 已把修复收进 !351**（`stevia!351` note 2967462「v1.1 - Guard against `NULL` symbols per discussion in !350」）⇒ !350 直接删该 commit 即可 |
| 先讲清设计（六问） | 2966964 | 🟡 2967915 已答六问，但**三变体与自动选择未收敛**（2968109 vs 2968136） |
| 先 pin down full design 再写代码 | 2967240 | 待答 2968109 |

**本仓设计约束（重要冲突）**
- `phosh/archive/2026-12-21-decisions/stevia-split-kbd-decisions-r96-20261213.md`：**D1 = 横屏不自动切**（用户 12-13 裁决；开关 = 布局菜单两项 `English (US)` / `English (US) (Split)`；代价分析：自动切会让「手选满宽」在横屏不可达、需 override；新增 gschema key 还需 phosh 设置入口）；**D2 = 两枚 2u 空格贴两簇内缘**；**D4 = 保留 stagger**；**D3 = 不做键位可编辑（用户否决）**；**D5 = q 行 hint 兼长按（真机 PASS）**。
- `reports/ux-ime-line-r72-20261210.md`（D3 的「点才是意图」事实）：按键与手势要区分 tap/拖拽；OSK 的「隐藏但要候选栏」等需求说明 **stevia 表面高度/避让由 `exclusive-zone` 跟 configured-height**（分栏布局的中间留白/肩部不会改变避让逻辑，但 mode 变化会）。
- **⇒ 真正要用户/维护者裁的冲突**：guidog 的「横屏自动用 wide + split 作选项」（2968109）与用户 D1「不自动切」（12-13）相反。本仓已有书面代价分析（D1 行）；不能默默按 guido 意思改（会违反用户裁决），也不能不回（会卡住设计）。

**guidog 活跃投入带来的约束/机会**
- **stevia !351**（`layouts: Add all keys to the layout`，guidog，12-15T19:07Z，open）：把 C 里硬加的 enter/backspace 等挪进 JSON（#62）⇒ 一旦合入，**所有布局 JSON 形状变化**；我们的 `us-split.json`、`insert_xkb_*` 特判都可能要跟。**在 !351 合入前不要再堆布局代码**（省得二次返工）。
- **stevia #82**（`Automatic scale down for landscape on phones`，guidog，open）：他口中的「wide」布局 ≈ #82 的 landscape scale-down。**解法机会**：把「wide」做成 #82 的产物（同一套宽屏/缩高布局），并由本 MR 复用为 split 的基础 —— 这样三变体收敛成「wide 负责宽屏、split 是 wide 的可选变体」，与 guido 的偏好和用户 D1（不自动切 **split**）可以共存（**解读**：自动用 wide 与不自动切 split 并不矛盾；需 guido 确认）。
- stevia !278（Port to GTK4 Draft）不是当前线。

**具体调整建议**
1. **立即（内容，无代码）**：**重写 MR 描述**（≤1100 字符 / ≤20 行），只描述已对齐的方向：
   - 「Split = regular wide layout + spring/spacer key（中间 key 吸收剩余宽度；stagger 行小 spacer）；无 split 分支、无 `null` 标记」；
   - 「当前分支仍是旧版（`PosOskSplitWidget` + NULL fix），我将在设计确认后重写；NULL fix 已由 !351 覆盖」——**明说不让 description 撒谎**（或直接说明 Draft 待重写，别让评审读到旧设计）；
   - 「依赖 !351 的 key 对象格式」。
2. **下一封回帖（≤10 行，只问一个决定）**：回应 2968109，且**把用户 D1 的代价带上**：
   - 接受「current / wide / split 三变体」与「wide 在宽屏自动使用」作为 **follow-up**；
   - 说明「split 自动切」在本地用户裁决里被否（理由：横屏手选满宽会不可达、需 override；不提「用户裁决」字眼也可，说成 trade-off 即可）；
   - 提议：本 MR 只做「opt-in `us-split.json` + 菜单项」；宽屏自动（#82）与 split 自动可另开 follow-up 并咨询；
   - 问 guido 一句：是否接受这个拆分。**不要**同时贴代码或 20 行长文。
3. **设计确认后再写代码**：删 `887cee2`（NULL fix → !351）、删 `PosOskSplitWidget`（除非 guido 在 2967240 之后仍要）、去 `POS_TEST_LAYOUT` 特判（或通用化）、基到最新 main（若 !351 已合入，按新 JSON 形状重做 `us-split.json`）；commit 拆 prep（spacer/spring 通用支持 + 单测）/ feature（`us-split.json` + 菜单注册 + 测试）。
4. 推送后逐条回 2966574/2966575/2966664/2966956/2966957/2966964/2967240/2968109 并 resolve（16 条中属于已撤设计的两条也说明「superseded」）。
5. 与 stevia #127（cleanup MR）**不要同时发**：一次只推一件（guido 2969350）。

---

### 1.7 补充对象（零待投 / 只记录）

- **stevia #127**（`closed` 12-02；2953881 guidog「feel free to send a cleanup MR separately」；我方 2955056 承诺 1-commit MR 删 `on_keypad_symbol_pressed()`）：**未发**。P2，等 !350 收口后发；MR 描述 3 行（无调用方：`grep -c` = 2，定义 + 未绑定的 template callback；`references #127`、`Assisted-by:`）。
- **stevia #1329 / !348**：!348 merged 12-04T07:46Z；#1329 末条我方 12-02T10:54Z（两项均取自前轮 T95/UPSTREAM 快照，本轮端点 404 未现查），更正已裁不发（`out/gitlab-20261203/1329-NOT-TO-SEND.md`）⇒ **零动作**。
- **wayland-protocols #343**：本地快照（T85 12-19）：20 人工 note，末条 Quackdoc 12-18T21:00:47Z；`draft-20261219/` 9 文件备料就绪，等用户批准外发（本轮 fd.o API 匿名 401，未现查）。与 !829/#437 的关系：协议未定 ⇒ !829 只能手势-only；**不要**因 #343 停着而 ping agx/fd.o。
- **phosh#65 / gtk!10010**：gtk!10010 `Draft`、author **guidog**、updated 12-18T10:22Z（描述明说「mostly meant as an RFC」「to make any practical use of this we need !9851」）；#65 `opened`（updated 12-18T15:52Z，第一项未勾「blocked by not being able to use custom surfaces in GTK」）。⇒ 背景路线正确，**不追加** phosh!1563/gtk4-layer-shell 投入（!1563 已关账；guidog note 2969324）。

---

## 2. guido 活跃 MR/issue 清单与关联（2026-12-19 API 现查）

> 读法：`glab api projects/<path>/merge_requests?state=opened&per_page=100&order_by=updated_at`（issue 同）。数字 = **open 列表里 author=guidog 的数量**（issue 端点每页上限 100，取按 updated_at 排序前 100 条）。

**总量（现查）**：phosh open MR 43（guidog 16，最新更新 12-17）· phoc 15（guidog 8，最新 12-14）· stevia 11（guidog 3，最新 12-15）· pms 9（guidog 3，最新 12-17）；open issue（前 100）：phosh guidog 38、phoc 62、stevia 28、pms 28。

**与本报告对象直接相关的活跃件（按日期倒序）**

| 日期 | 对象 | 标题 | 与我们的关联 | 来源 |
|---|---|---|---|---|
| 2026-12-18 | gtk!10010 | Draft: Add GdkCustomSurface interface（author guidog） | GTK4 路线本体；phosh 侧唯一正确落点；勿走 !1563 | `projects/GNOME%2Fgtk/merge_requests/10010` |
| 2026-12-18 | phosh#65 | Investigate GTK4 switch | 跟踪 issue，main-ready 小步清单 | `issues/65` |
| 2026-12-17 | pms !416 | updates-panel: Use phosh-os-updater DBus API… | pms 面板形态/列表 API 参考；#26 新面板需对齐 `MsPanel` 惯例 | `pms/merge_requests/416` |
| 2026-12-17 | phosh !2026 | Allow to unlock via fingerprint | 他的评审节奏（小 MR 连续出） | `phosh/merge_requests/2026` |
| 2026-12-16 | phosh !2025 | portals: Enable background portal | 同上 | `phosh/merge_requests/2025` |
| 2026-12-16 | pms #26 note 2969476 | Allow to mark applications as adaptive | **我们的对象**：他 12-17 仍在跟这一 issue | note |
| 2026-12-15 | phoc #437 | （我们的 issue） | 0 人工回复；协议侧等 #343 | `phoc/issues/437` |
| 2026-12-15 | stevia !351 | layouts: Add all keys to the layout（note 2967462 v1.1 收 NULL fix） | **!350 的依赖/前置**：key 对象格式由此来；合入后 JSON 形状变化 | `stevia/merge_requests/351` |
| 2026-12-15 | phoc !829 评审 2966911–2966917 | Draft: cursor: Add an edge swipe back gesture | **我们的对象**：7 条待落地 | notes |
| 2026-12-14 | phosh !2023 | drag-surface: Fix setting of unfolded margin | 与 T136 folded-margin prep 交互 | `phosh/merge_requests/2023` |
| 2026-12-14 | phoc !831 | layer-surface: Send frame-done to off-screen surfaces | layout-transaction / 动画链相邻 | `phoc/merge_requests/831` |
| 2026-12-14 | phosh !2022 | app-grid-button: Don't load button icons sync | 品控口径 | — |
| 2026-12-14 | phosh !2024 | Fade out lockscreen on unlock | 品控口径 | — |
| 2026-12-10 | pms !411 | panels: Drop toast-overlays | #26 新面板别用 toast-overlays | `pms/merge_requests/411` |
| 2026-12-10 | pms #128 | panel-switcher: Use enabled_panels list model | #26 面板注册/切换模型 | `pms/issues/128` |
| 2026-11-20 | phoc !828 | layer-shell-effects: Compensate for offset when accepting drag gesture | !829 手势 claim 阈值实现参考 | `phoc/merge_requests/828` |
| 2026-11-28 | phoc #125 | Have a back gesture to close dialogs | !829/#437 源头；他 11-28 的立场 | `phoc/issues/125` |
| 2024-02-24 | pms #28 | Allow to configure app-filter-mode（related #26） | #26 后续面板扩展（**非本 MR**） | `pms/issues/28` |
| 2026-01-29 | stevia #82 | Automatic scale down for landscape on phones | 他说的「wide」≈ 本 issue；#350 三变体收敛的钥匙 | `stevia/issues/82` |
| 2025-11-20 | stevia #72 | Split layouts in landscape（+ 2610286 「nice, isolated project」） | !350 的目标 issue | `stevia/issues/72` |
| 2026-07-06 | phoc !785 | Track wlroots 0.21-dev | wlroots API 漂移风险（推断） | — |
| 2026-02-11 | phoc !741 | Draft: Use wlroots implementation for xdg-cutouts-v1 | 协议→phoc 实现顺序先例 | — |
| 2026-12-16 | 我 phoc #438 / 12-17 我回帖 | Add a rotation transition animation… | 他的 4 点在等测量 | `phoc/issues/438` |

**现查失败/未取项**：fd.o `wayland-protocols` API 匿名 **401**（#343 未现查，用本地 12-19 快照）；`pipelines/<id>/jobs` 端点本轮 404（WAF 抖动），故 !2005 pipeline `1167857` 的逐 job 未核；`stevia !348` 端点 404（已 merged，无需）。

---

## 3. 推荐执行顺序与「不要做」清单

### 3.1 推荐顺序（每项先做「内容」，代码另行批准）

| 步 | 动作（建议） | 对象 | 需外发? | 前置门 | 验收 |
|---|---|---|---|---|---|
| 1 | **重写 !350 MR 描述**为已对齐设计（regular wide layout + spring；旧实现待重写；NULL fix 归 !351） | stevia !350 | 是（编辑描述） | 用户过目 | 描述 ≤1100 字符、无 `null`/`PosOskSplitWidget` 作为「当前方案」的表述 |
| 2 | **!829 落 6 条代码 + 描述改 gesture-only + 推 + 逐条 resolve** | phoc !829 | 是（push/评论） | 用户过目；先读 `reports/gtk-nav-hook-surface` 与 `stevia` 无关 | 6 条 inline 逐条有回；描述 ≤900 字符；CI 绿 |
| 3 | **!350 回帖：三变体 + wide 自动 / split 显式 的拆分方案（≤10 行，只问一个决定）** | stevia !350 | 是 | 步 1 完成、用户过目 | 得到 guido 一句同意即可进重写 |
| 4 | **pms #26：提交 comment 修复到分支；备好 MR 描述** | pms #26 | 否（本地）；MR 待 H54 | 用户/ H54 | 分支干净、描述 ≤1200 字符 |
| 5 | **!2018 描述压到 ≤1100 字符；随后一封 ≤6 行 ping** | phosh !2018 | 是 | 描述改完 | ping 后 ≤24 h 内无二次发言 |
| 6 | **!838：等评审；有设备窗后补测量 → 回 #438 一次** | phoc !838/#438 | 是（一次） | 设备窗（当前无） | 回帖含耗时分布表 |
| 7 | **!2005：只读核 pipeline 1167857 阻塞 job；不发言** | phosh !2005 | 否 | — | jobs 读数记档 |
| 8 | stevia #127 cleanup MR（1 commit） | stevia | 是 | !350 收口后 | MR 1 文件、描述 3 行 |
| 9 | #343 Draft MR（备料已就绪） | wayland-protocols | 是 | **用户批准**（T85/T74） | 描述按 `draft-20261219/` |
| 10 | 背景：GTK4 只在 #65 清单/gtk!10010 反馈面上做，不碰 !1563 | phosh#65 | 是（少量） | 有实测才发 | — |

### 3.2 「不要做」清单

1. **不要新开 MR**（除 pms #26 待 H54 与 #343 待批）；guido 2969350：先把手上的 open MR 磨好，否则他不评审。
2. **不要在多个 issue 同时发言/刷屏**（2969350 原文 "Rather than flooding other issues"）；每次只推进一件。
3. **不要替 guidog 把 !350 改回派生类/或按「自动切 split」写代码**——`PosOskSplitWidget` 只在他明确要时保留；自动切 split 与用户 D1（12-13）冲突，必须先有裁决。
4. **不要在 !350 里保留 NULL-symbol fix**（guidog 已收进 !351 v1.1，note 2967462），也不要保留 `POS_TEST_LAYOUT` 特判（or 通用化）。
5. **不要在 !829 里保留 `send_touch_cancel()`/close/back 语义**（2966916 分层 + 2966917 协议前置）。
6. **不要在 !838 里硬编码动画时长 / 编造 GTK3 加速论**（2968452）；不要引用已关的 !1986 当「可复用方案」——它只作「GTK3 慢」的证据。
7. **不要碰 phosh !1563 / gtk4-layer-shell 补丁 / phoc 私有协议当「上游贡献」**（2969324 + `phosh-gtk4-route-map`）。
8. **不要 ping 正在 2–4 天静默的线程**（!350 3 天、!829 4 天、#438/!838 2 天、#26 1 天、!2005 2 天）；唯一可考虑 ping 的是 !2018/#1165（11 天，且按本仓 7 天口径）。
9. **不要写长描述/长回帖**：全部 ≤1200 字符 / ≤30 行（T79 硬线），回帖 ≤10 行，且不得有 `##` 分节/自证段（`upstream-pr-etiquette`）。
10. **不要在本轮/后续未经用户批准就外发**（本轮零外发；本轮只写本报告与 `out/` 原始证据）。

---

## 4. 证据、复现命令与诚实边界

### 4.1 采用的「本仓设计」文档（回答「我们的 ide 设计」）
- 检索结果：仓内**没有**字面名为「IDE 设计」的文档（`grep -ril 'ide 设计\|IDE 设计\|我们的 ide\|ide design' reports/*.md TASKS/dim/*.md TASKS/*.md DEVICE/*.md` 0 命中）。**如实记录**。
- 实际采用的设计/约束文档（按对象）：
  - 通用/交互：`TASKS/dim/D3.md`（输入法/桌面体验；「点击=意图」；单栈 osk）、`reports/ux-ime-line-r72-20261210.md`（stevia/phoc/phosh 行号级交互事实：收起路径、候选栏、外接键盘）、`device/archive/2026-12-21-decisions/touch-feature-proposal-r91-20261213.md`（phoc 手势框架现状，PhocGestureSwipe 只吃 touchpad）、`DEVICE/dev-terminal.md`（平板使用边界）。
  - !350：`phosh/archive/2026-12-21-decisions/stevia-split-kbd-decisions-r96-20261213.md`（用户裁决 D1–D6）、`reports/stevia-mr350-guido-timeline-20261216.md` §3、`reports/stevia-upstream-prep-20261215.md`。
  - !829：`TASKS/dim/D13.md`、`TASKS/next/T35.md`、`reports/gtk-nav-hook-surface-20261219.md`（GTK 挂点选型 B）、`reports/wayland-343-reconcile-toolkit-plan-20261219.md`。
  - !838：`TASKS/next/T136.md`、`reports/t136-mr838-ci-fix-r124-20261217.md`、`reports/t136-issue438-guidog-reply-20261217.md`、`reports/t136-latency-ab-r122-20261217.md`。
  - !2005：`TASKS/next/T79.md`（措辞/长度硬线、AI 披露政策）、`patches-userland/upstream/polish-pack-20261130/`。
  - !2018：`TASKS/next/T84.md`、`reports/t84-phosh-mr-2018-20261207.md`、`phosh/archive/2026-12-21-decisions/h15-phosh-rotation-mr-scope-20261207.md`。
  - #26：`TASKS/next/T133.md`、`reports/pms-26-row-comment-20261218.md`、`TASKS/dim/D25.md`。
  - 背景：`reports/phosh-1563-guidog-audit-20261218.md`、`reports/phosh-gtk4-route-map-20261218.md`、`reports/round-134-summary-20261219.md`、`reports/phosh-mobian-return-prep-20261219.md` §1.1/§1.2、`TASKS/UPSTREAM.md` §7 各行。

### 4.2 复现命令（只读；直连；`out/phosh-pr-polish-20261219/fetch.sh` 为带重试包装）

```sh
cd /home/xuqianhui/y700-elden/out/phosh-pr-polish-20261219
G() { env -u https_proxy -u http_proxy -u HTTPS_PROXY -u HTTP_PROXY -u all_proxy \
      timeout -k 10 60 glab api --hostname gitlab.gnome.org "$1"; }
# 各对象 MR/issue 本体 + notes（注意：WAF 间歇 404，需重试 2-6 次；fetch.sh 已封）
./fetch.sh 'projects/World%2FPhosh%2Fphosh/merge_requests/2005' phosh-mr2005.json
./fetch.sh 'projects/World%2FPhosh%2Fphosh/merge_requests/2005/notes?sort=asc&per_page=100' phosh-mr2005-notes.json
./fetch.sh 'projects/World%2FPhosh%2Fphosh/merge_requests/2018/notes?sort=asc&per_page=100' phosh-mr2018-notes.json
./fetch.sh 'projects/World%2FPhosh%2Fphosh/issues/1165/notes?sort=asc&per_page=100' phosh-issue1165-notes.json
./fetch.sh 'projects/World%2FPhosh%2Fphosh-mobile-settings/issues/26/notes?sort=asc&per_page=100' pms-issue26-notes.json
./fetch.sh 'projects/World%2FPhosh%2Fphoc/merge_requests/829/notes?sort=asc&per_page=100' phoc-mr829-notes.json
./fetch.sh 'projects/World%2FPhosh%2Fphoc/merge_requests/838/notes?sort=asc&per_page=100' phoc-mr838-notes.json
./fetch.sh 'projects/World%2FPhosh%2Fphoc/merge_requests/838/changes' phoc-mr838-diff.json
./fetch.sh 'projects/World%2FPhosh%2Fphoc/issues/438/notes?sort=asc&per_page=100' phoc-issue438-notes.json
./fetch.sh 'projects/World%2FPhosh%2Fstevia/merge_requests/350/notes?sort=asc&per_page=100' stevia-mr350-notes.json
./fetch.sh 'projects/World%2FPhosh%2Fstevia/merge_requests/351' stevia-mr351.json
# 活跃面（open 列表）
for p in phosh phoc stevia phosh-mobile-settings; do
  ./fetch.sh "projects/World%2FPhosh%2F${p}/merge_requests?state=opened&per_page=100&order_by=updated_at" "l-${p}-mrs.json"
  ./fetch.sh "projects/World%2FPhosh%2F${p}/issues?state=opened&per_page=100&order_by=updated_at" "l-${p}-issues.json"
done
./fetch.sh 'projects/GNOME%2Fgtk/merge_requests/10010' gtk-mr10010.json
./fetch.sh 'projects/World%2FPhosh%2Fphosh/issues/65' phosh-issue65.json
```
本地快照核对：`ls out/phosh-pr-polish-20261219/*.json`（47 个文件）；自检 `bash .pi/plans/2026-12-19-r141.gate.sh --lane A`。

### 4.3 诚实边界 / 未证实项
1. **fd.o wayland-protocols #343 未现查**（匿名 API 401）：#343 状态只引本地 12-19 快照（20 人工 note、末条 Quackdoc 12-18T21:00:47Z）。
2. **pipeline 逐 job 未核**：`pipelines/<id>/jobs` 端点本轮 404；!838 的「build-gtkdoc success」来自 `t136-mr838-ci-fix-r124` 报告（12-17 带 token 现查）+ 本轮 `head_pipeline=success` / pipelines 列表一致；!2005 的 `status=manual` 含义未核。
3. **issue 活跃面只取前 100 条**（按 updated_at 排序），guidog 的 open issue 计数是这 100 条内的；不代表全量。
4. **!838 描述之外未核提交 diff 与本地 `phoc-upstream-draft-20261217` 序列的逐行一致**（本轮不重推，只核了 gtkdoc 注释与 `int64_t` 已在 MR diff）。
5. 「自动用 wide + split 为选项」是否为 guidog 最终立场：只有他 2968109 一条（12-16），**未获确认**；「用户 D1 不自动切」是 12-13 用户裁决（本地文档）——冲突未解，本报告只提出拆分方案，不替任一方拍板。
6. 本报告内的「调整建议/优先级」属**解读**（基于上述原文与本地设计），不是上游表态；所有外发/代码动作均**未执行**（零外发、零 push、零改上游代码、零设备动作）。
