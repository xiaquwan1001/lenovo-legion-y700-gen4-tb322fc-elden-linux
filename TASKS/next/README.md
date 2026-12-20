# §4.0a 开放项索引（T 系列；由 `TASKS/NEXT.md` §4.0a 拆分，2026-11-29）

> 本目录每个 `T##.md` = 拆分前 §4.0a「现役待办」表的**原行逐字**。
> 派发入口仍是 `TASKS/NEXT.md` §4.0a 短表；已收口行（19 行）逐字在 `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md`。
> 状态核对时点 **2026-12-06**（第三十八轮新增 T111）（真值序：`TASKS/NEXT.md` §4 短表/§4.0a → 各 `T##.md` 末节 → 最新 `reports/`）。

| # | 一句话状态 | 文件 |
|---|---|---|
| **T135** | ✅ 2026-12-14 r99 收口：主项四条硬化 + 余项三条全落地（两条无源单元登记进 `tools/uncovered-allow.tsv`；`--list-uncovered --check` 接进 `verify.sh` I 段，`--selftest` 8/8、阴性对照 FAIL 48→49；`files/` vs `extra/` 单源 A2 段 + 删 5 件双源副本）。读数 = `verify.sh` FAIL=48 WARN=0、mirror 0 FAIL/1 WARN | `TASKS/next/T135.md` |
| **T136** | 🟡 **2026-12-15 r112 立项（下一轮优先）**：屏幕旋转过渡动画（当前旋转是黑屏瞬切）——只写目标/判据/切入点，待只读调查 + 方案 | `TASKS/next/T136.md` |
| **T137** | ✅ **2026-12-16 上机 vk212；2026-12-17 09:01 CST 跨夜复核闭合**：无新 kdump、abort=0、tainted=0、failed=0、THP=`[always]`、DT `no-map`/无 `reusable`、fastrpc/sensorspd/droidloomd active（前一次 20:50 clean systemd-reboot，非硬复位） | `TASKS/next/T137.md` |
| **T138** | ✅ **2026-12-17 收口**：PMS `-Dgcc-panels=true` 构建 PASS（sha `861ec12a…`）并上机；下拉→Wi-Fi→Wi-Fi Settings 进入内嵌 Wi-Fi 面板，Connectivity 六面板齐、Applications 不回归；issue 草稿未外发（待裁落点） | `TASKS/next/T138.md` |
| **T139** | 🟡 **2026-12-20 用户立项**：stevia #120 外接键盘中文输入 grab 缺口——先写只读设计笔记（行号证据 + 投/不投建议），不写代码不提 MR | `TASKS/next/T139.md` |
| **T127** | 🟡 2026-12-11 r78：**D2/D4 已收口**（E5 标定 620× 判据、`ux-capture` 换 `wlrctl pointer`）；**D1 已出件**（`ds-probe`/`uhid-kbd` 装设备，读数 `reports/t127-d1-tools-r78-20261211.md`）；余 = E3（停/起 `ydotoold` A/B，需授权）+ `cursor-capture` | `TASKS/next/T127.md` |
| **T125** | ✅ 2026-12-11 r77 收口（用户 H40「验收通过」：鼠标拖抽屉可停中间态、短按仍开关、OSK 可拖收起、触屏零回归）；Esc 仍只出草案 | `TASKS/next/T125.md` |
| **T126** | ⛔ 2026-12-11 r78 **用户裁决停止下游改动**：A（鼠标上滑稳定关进程）**作废**（上游 hover ❌ 已覆盖）；B 保留在役不追改；C **不上机**（H42 取消）；余 = H41 三条验收；改判判据 = `reports/ux-upstream-vs-downstream-r78-20261211.md` | `TASKS/next/T126.md` |
| **T128** | 🟡 2026-12-11 r78 新登记（**只分析不改**）：OSK 下滑收起后再点同一输入框/只摸视图又弹回 = 我们自己 T98+stevia activate 重显链（`src/pos-app.c:214`） | `TASKS/next/T128.md`（待建，判据在 `reports/ux-upstream-vs-downstream-r78-20261211.md` §1） |
| **T55** | ✅ 2026-12-03 用户真机验收三条全过（Android ⌫/Enter、桌面 foot ⌫）；根因 = OSK 顺序码 174 → 已封账 2026-12-08 | `TASKS/next/T55.md` |
| **T7** | ⏸ upstream-gated：v10 在飞（v11 仅 cover 备料）；12-10 仍静默且 `qcom.yaml` 未取件 ⇒ 发 ping | `TASKS/next/T7.md` |
| **T44** | ✅ 2026-12-05 用户验收通过（真手指输入 / Android ⌫ / 应用切换正常） → 已封账 2026-12-08 | `TASKS/next/T44.md` |
| **T49** | ✅ 2026-12-03 用户验收通过（🌐 布局菜单 → `Keypad`；9 键入口常显补丁在机） → 已封账 2026-12-08 | `TASKS/next/T49.md` |
| **T51** | ✅ 验收通过（12-03 机判 + 点选；12-05 cell 内装/卸提示窗实测） | `TASKS/next/T51.md` |
| **T41** | 🟡 账号/分支就绪（fork `mobian-sm8750-7.2`=48bccc69 已推，issue #61 追问中）；余 = 维护者回复后开 MR | `TASKS/next/T41.md` |
| **T28** | 🟡 P2 件已出并在役；未闭合 = 可视层 popup + `text_input_rectangle`；余 = 解锁一次后复跑 | `TASKS/next/T28.md` |
| **T29** | ✅ 2026-11-30 收口（U1 已投 gmobile !131；U2 否、U3/U4 在机验证、U5 挂协议层、U6b 不发） | `TASKS/next/T29.md` |
| **T35** | ⏸ 等 phoc #125 维护者回复（MR 已转 Draft） | `TASKS/next/T35.md` |
| **T36** | ✅ 2026-12-03 人手三项全部通过（侧边返回 / OSK 弹出时左缘滑动 / 全屏视频内滑动） → 已封账 2026-12-08 | `TASKS/next/T36.md` |
| **T57** | 🟡 四类非属性通道 14 行矩阵（6 in / 7 out / 1 undecided）；未解 = 如何过 20059 | `TASKS/next/T57.md` |
| **T58** | ✅ 2026-12-03 用户裁定采用既有实测（无人 E2E PASS + 语音键桥协议级 PASS） → 已封账 2026-12-08 | `TASKS/next/T58.md` |
| **T60** | ✅ 2026-11-29 晚收口（`ime-single-stack` C1–C9 FAIL=0） → 已封账 2026-12-08 | `TASKS/next/T60.md` |
| **T67** | 🟡 已上机首验并翻绿（card0 / DSI-1 / `msm_dpu`=10 / phoc=1，用户确认无竖带）；余 = Mobian MR | `TASKS/next/T67.md` |
| **T69** | 🟡 B1 已上机、B3 真值已取（fuse `0xe8` ⇒ speedbin 2）；chip id 已定案 `0x44050001` | `TASKS/next/T69.md` |
| **T70** | ✅ 2026-11-29 晚收口（5001 上机 + vk199 持久化，830v1 硬件渲染） → 已封账 2026-12-08 | `TASKS/next/T70.md` |
| **T56** | 🟢 已结项（事实消解）：五行已合并；A2 v3 已于 11-29 实投 ⇒ ① 的二元消失 → 已封账 2026-12-08 | `TASKS/next/T56.md` |
| **T37** | 🟡 常设跟踪；余 = `phoc!829` 归档复核 + `phoc#125` 搬运待裁 | `TASKS/next/T37.md` |
| **T71** | ✅ 2026-11-29 晚已执行（116 升/0 删；自编件与内核不受影响） → 已封账 2026-12-08 | `TASKS/next/T71.md` |
| **T72** | ✅ 正解已落地（wrapper `WLR_XWAYLAND`）：`xdpyinfo` 通、软链已删 → 已封账 2026-12-08 | `TASKS/next/T72.md` |
| **T73** | 🟡 补丁出件（单测 3/3）未上机；12-04 已按作者要求回帖，主因落在 phoc 不重配 maximized | `TASKS/next/T73.md` |
| **T74** | 🟡 三个上游 PAT 在位且通；fd.o #343 实质回复已投；余 = 等回应 + 出 interface XML | `TASKS/next/T74.md` |
| **T75** | ✅ 结案：自动亮度开 ⇒ 不画填充（上游有意） → 已封账 2026-12-08 | `TASKS/next/T75.md` |
| **T76** | 🟡 实为 cc 48.4；① hover 残留=设计 ②③ 已机判结案（8 px 拖动阈值）；余 = 真手指触摸链 | `TASKS/next/T76.md` |
| **T77** | ✅ 入口已恢复（应用网格 Feedback → Haptic strength）；余 = 两份重复 .desktop → 已封账 2026-12-08 | `TASKS/next/T77.md` |
| **T78** | ✅ 已上机 pms 0.55.0-elden1；面板实测正常；余 = 震动手感调校 → 已封账 2026-12-08 | `TASKS/next/T78.md` |
| **T79** | 🟡 5 件已落地、投递已复核（`p-m-s#143` / `stevia!344` / `phosh!2005`）；余 = `phoc#125` 搬运 | `TASKS/next/T79.md` |
| **T80** | 🟡 两条工具缺口**已上机验收**（`kill-by-name` 真杀+零命中不假绿；`a11y-click` 加 `--origin` 闸，缺则 rc=7 拒点）；余 = 撕屏取证/音色听感（归人；`TASKS/HUMAN.md` H7） | `TASKS/next/T80.md` |
| **T81** | ✅ 2026-11-30 结项（四处裸 `scp` 全切 `put`；MISS=0，两处阴性对照成立） → 已封账 2026-12-08 | `TASKS/next/T81.md` |
| **T82** | 🟡 台账 45 行已按可修性重分档；3 枚 binding 已实发（2 被拒）、6 枚 examples 排序补丁走 `patches/local/` | `TASKS/next/T82.md` |
| **T83** | 🟡 零成本 3 件已备件（只 dry-run）；余 = 设备窗 + haptic/ACF 自造 | `TASKS/next/T83.md` |
| **T84** | 🟡 第一步三态机 + 机判已落（host 7/7）；余 = UI + 设备窗 | `TASKS/next/T84.md` |
| **T85** | 🟡 RFC 草案已出（wayland-scanner 三连绿）+ 7 组查重；余 = 等 ack / 客户端原型 | `TASKS/next/T85.md` |
| **T88** | 🟡 长期基线 = 对齐发行版全量包（12-03 裁决）；查重+备料已完；余 = P4/P5 | `TASKS/next/T88.md` |
| **T89** | ✅ GPU 已恢复（自编 mesa 26.2.7 加 1 行 device id）；余 = 上游化 | `TASKS/next/T89.md` |
| **T90** | ✅ 已上机，12-05 用户确认电源键唤醒正常；余 = 熄屏触摸唤醒（已拆台账 D13） → 已封账 2026-12-08 | `TASKS/next/T90.md` |
| **T91** | ✅ 已清理（27 路径 → 1 条 `zh_CN` .mo；白名单到期 2027-03-31） → 已封账 2026-12-08 | `TASKS/next/T91.md` |
| **T92** | ✅ 已上机（B6 改登记制 + 件重编 ABI 对齐后全绿）；余 = T100 余项 → 已封账 2026-12-08 | `TASKS/next/T92.md` |
| **T93** | ✅ 编译 + 上机（IME 单栈 FAIL=0；H1/H2 用户验收通过） → 已封账 2026-12-08 | `TASKS/next/T93.md` |
| **T94** | ✅ 结项（八判据 8/8，会话重启后复跑仍 8/8） → 已封账 2026-12-08 | `TASKS/next/T94.md` |
| **T95** | ✅ 2026-12-03 全部闭环（stevia MR !348 + phosh #1329 note `2955276`）；余 = 等维护者 | `TASKS/next/T95.md` |
| **T96** | ✅ 结项（两条判真伪 + 工具漏报定因 + 7 行登记） → 已封账 2026-12-08 | `TASKS/next/T96.md` |
| **T97** | ✅ 结项：前提不成立（假红）—— 补装 `wayland-utils` 后 syncobj = 1（58 globals） → 已封账 2026-12-08 | `TASKS/next/T97.md` |
| **T98** | ✅ 2026-12-03 用户真机验收通过（phoc+stevia 两件套，机判 P1–P5 全 PASS） → 已封账 2026-12-08 | `TASKS/next/T98.md` |
| **T99** | ✅ 2026-12-03 结项：jieba 四字格富化 +2 980 条上机，`kkkk`→坎坎坷坷 → 已封账 2026-12-08 | `TASKS/next/T99.md` |
| **T86** | 🟡 屏驱 v6 备件已出未发（v5 才 1 天、维护者无意见）；余 = 真手指 `evtest` 验收（人操作，`TASKS/HUMAN.md` H5） | `TASKS/next/T86.md` |
| **T87** | ✅ 2026-12-03 用户裁定「暂不需要收起键」（下滑手势 + DBus 已够） → 已封账 2026-12-08 | `TASKS/next/T87.md` |
| **T88** | 🟡 桌面栈已切 forky 并上机（V1–V5 绿）；余 = `droid-juicer` MR 未 push（人放行，`TASKS/HUMAN.md` H4） | `TASKS/next/T88.md` |
| **T100** | ✅ 结项：`ns 'osk'` 不在 draggable 表属结构必然（注册缺失在 stevia 侧、自洽），不影响 T92 P8 → 已封账 2026-12-08 | `TASKS/next/T100.md` |
| **T101** | ✅ 结项：竖带根因 = 7.2.15 `slice_per_pkt` 硬编码 1，`0005` backport 上机后人眼确认无竖带；余（不阻塞）= shutdown 与 droidloom 收尾互锁 → 已封账 2026-12-08 | `TASKS/next/T101.md` |
| **T102** | ✅ 结项：`droidloom-cell-net` boot 即全绿（路由/出网/adb），二次独立复现 → 已封账 2026-12-08 | `TASKS/next/T102.md` |
| **T103** | ✅ 结项：`send-preflight` 的 G1 基线支持 `BASELINE.tsv tree_ref`，不可判即 rc=2（不静默回落） → 已封账 2026-12-08（正文 = `TASKS/next/T103.md`） | `TASKS/next/T103.md` |
| **T104** | ✅ 61 已转正 + 跨重启四判据全绿；57–59 被 61 取代不复测，余 ≈ 上游 base > `0.1.0-49`（只影响未来代次） → 已封账 2026-12-08 | `TASKS/next/T104.md` |
| **T105** | ✅ ATL 主线结项：基线 4/4 `5-window ran_ok`，真墙①②③均已收口；余 = 上游 issue/MR（需批准） | `TASKS/next/T105.md` |
| **T106** | ✅ 已绿（pipeline 1229766 / 子 1229767 / job 10771730 success，2026-12-04T13:38Z；产出 2 枚 arm64 deb） | `TASKS/next/T106.md` |
| **T107** | 🟡 真墙①已跨过（真库沙箱档 ran_ok + audible RMS=5174.4）；余 = 上游缺口 issue/MR + shim 转正 | `TASKS/next/T107.md` |
| **T109** | 🟡 **常设 lane**：ATL 上游化通道（把 `patches-userland/atl-*` 尽量回流，防下游补丁堆积）；台账初版 6 行、首轮定「可提/不提+理由」 | `TASKS/next/T109.md` |
| **T108** | ✅ 结项：前提被推翻（ATL 输入无 ABI 缺陷，XTEST 点击有效）；同轮音频改判 audible → 已封账 2026-12-08 | `TASKS/next/T108.md` |
| **T110** | 🟡 **常设 lane**：droidloom 下游补丁台账（`patches-userland/droidloom-*` + `patches/local/droidloom-*` 对账到上游 61/63）；首轮 22 行 = retire 15 / keep 7 / unknown 0，keep 首选投递 = Debian 打包回帖 `#106` | `TASKS/next/T110.md` |
| **T111** | ✅ 结项（2026-12-07 第三十九轮）：全树重扫 **rc 2 → 0 / 未核 0**（未投递 24 = 自述不计 rc，未处理 0）；最后一条 = `V3-SEND.md` 占位串被当真 MID，修文档不改口径 → 已封账 2026-12-08 | `TASKS/next/T111.md` |
| **T114** | 🟡 OSK 无「意图收起」+ 滚动反复弹键盘（r72 定因：phoc T98 钩子 `cursor.c:1654`→`relay.c:722-742`） | `TASKS/next/T114.md` |
| **T115** | 🟡 已上机：Alt+Tab 展开不再聚焦搜索框（lane K，+41/−6）；余 = .deb 收口（lane M）+ 插键人肉验收 + 循环切换未实现 | `TASKS/next/T115.md` |
| **T116** | 🟡 已修并部署（r72：pipe 回落 `completion_enabled`，件 `733828df…`）⇒ 待人肉验收 H31 | `TASKS/next/T116.md` |
| **T117** | 🟡 已修并部署（末字符 ASCII 才补空格）⇒ 待人肉验收 H31 | `TASKS/next/T117.md` |
| **T118** | 🟡 4a 上游缺能力（前置）/ 4b 已出件未部署（默认关）/ 4c 接口现成待实现 | `TASKS/next/T118.md` |
| **T119** | ✅ 2026-12-10 已修（删未受 dpkg 管理的 `bettbox.desktop`，`ux-probe` P4 转 PASS） | `TASKS/next/T119.md` |
| **T121** | ✅ 2026-12-10 收口（电源键用户验收；H32 倾转后机检 `S5` 转绿、`right-up`） | `TASKS/next/T121.md` |
| **T123** | ✅ 2026-12-10 收口（取证 = init-worker `TransactionIsDestructive` 竞态，见 `PITFALLS #889`；用户复测不再重启） | `TASKS/next/T123.md` |
| **T120** | 🟡 外接键鼠：鼠标拖 bar / Esc / Alt+F4（r72：handle 带 15 px；Esc 上游缺能力；Alt+F4 待插上复测） | `TASKS/next/T120.md` |
| **T121** | 🟡 电源键不熄屏 + 传感器（r72：S4 orientation=undefined 真红；电源键被会话层吞；USB host 未现） | `TASKS/next/T121.md` |
| **T122** | 🟡 系统级文本选择手柄/浮动工具栏（r72：GTK3/4 自带，门=事件源 TOUCHSCREEN；壳层无实现） | `TASKS/next/T122.md` |
| **T129** | ✅ 2026-12-12 r86 收口（**实施方案 B**：不新鲜 + 设备 SSH 可达 + A4 **非红** + fanout 进程在 ⇒ WARN；A4 红仍硬红，A5 三条负例仍红；`check-doctor` FAIL=0） | `TASKS/next/T129.md` |
| **T130** | 🟡 2026-12-12 r86 立项（用户裁定：**不回搬 C binder，走 Rust binder**）：S2（7.4-rc6）已删 C binder ⇒ 现役 vk205 无 binder、droidloom/Waydroid 全线不可用；R1 工具链 / R2 配置真生效 / R3 编译 / R4 上机 | `TASKS/next/T130.md` |
