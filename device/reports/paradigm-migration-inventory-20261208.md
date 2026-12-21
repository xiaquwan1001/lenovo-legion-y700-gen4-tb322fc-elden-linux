# 范式迁移全量盘点：`TASKS/dim/D##` + `TASKS/next/T##` + G1/G2 未完成行

日期：2026-12-08 · 性质：**只读盘点（本轮不改任何任务文件）** · 判据来源：`.pi/plans/2026-12-08-上游化范式迁移.md` §2 + §4 第 4 步（「先出清单不动文件」）

## 0. 判类口径（本报告使用的定义，逐条判定按此复核）

| 类 | 含义（按 §2 的四类） | 迁移目标 |
|---|---|---|
| **A** | 上游面：该项剩余工作**本身就是一个上游对象**（series/MR/issue/缺口），在飞或已备料待投 | `TASKS/UPSTREAM.md` §7 台账行（给出已有 M 行名，或标「新建行」+ 拟用对象名） |
| **B** | 工程面：纯设备/本机/工具/文档工作，无上游接收面 | `.pi/plans/lane-<slug>/PLAN.md`（§3「lane 工作一律走 PLAN.md」） |
| **C** | 需人：剩余动作 = 放行/真手指验收/外部账号或配额审批/等非补丁类外部回复 | `TASKS/HUMAN.md`（H 行，注明现有或新建） |
| **D** | 已收口/封账：状态已 ✅/🟢/⛔/结项，无活动余项 | 只标注归档，不迁（原文件加「已封账」横幅即可） |

**判定纪律**（避免把推断当证据）：
1. **一行的类 = 该项「剩余动作」的性质**，不是它历史内容的性质。
2. 有**混合余项**的（如「上游候选件 + 真手指一次」），主判一类，另在「依据/指针」列以「＋A 片 / ＋C 片」显式标出拆分去向；此类列入尾节「需用户裁决」。
3. 每行的「现状一句话」都逐字或紧贴来源文件；指针给到**文件 + 可复查锚点**（行号或小节名）。
4. 判定基准时点：`TASKS/next/README.md` 表头声明「状态核对时点 **2026-12-06**」，D/T 文件正文多数已更新到 2026-12-07；**以各 `T##.md` 正文末节为准**（README 自身声明的真值序）。

---

## 1. D 系列（`TASKS/dim/`，25 项）

| 源 | 现状一句话 | 判类 | 迁移目标 | 依据/指针 |
|---|---|---|---|---|
| `TASKS/dim/D1.md` | ✅ 已日用（vk189 在机、桌面/音频/触觉全 ok）；开放项 5 条全为设备日常边角 | **B** | `.pi/plans/lane-device-daily/PLAN.md`；＋C 片（plymouth mask「未实施、需你拍板」）→ HUMAN 新建行 | D1.md L7 开放项①②④⑤；追加指针节 `archive/20261219-reports-old/apt-upgrade-feasibility-20261129.md` |
| `TASKS/dim/D2.md` | 「已进树 1 系列；SENT 8 系列；可投 4 件」；dwc3 v17 / elden DTS delta / awqz 类在飞 | **A** | `UPSTREAM.md` §7 现有行 **M2 / M3 / M3-DTS / M6 / M8**（不新建） | D2.md L7 全文；§7「2026-11-26 投递」表；`archive/2026-12-21-old-reports/upstream-status-20261205.md` |
| `TASKS/dim/D3.md` | ✅ 拼音/单栈可用；余 ①a 源码正解需重编 osk-stub、①b「屏上长句连续选词 = 需真人判读」、③④ | **B** | `.pi/plans/lane-ime-desktop/PLAN.md`；＋C 片（①b 真人）→ HUMAN 新建行 | D3.md L7 开放项①a/①b/③；`archive/20261219-reports-old/d3-rime-ondevice-20261124.md` |
| `TASKS/dim/D4.md` | 共存契约冻结；开放项 = 三个最小单变量实验 / KSU 件未上机 / slim v3 / Waydroid C5+C8+C9 | **B** | `.pi/plans/lane-android-coexist/PLAN.md`（与 G2 C5/C9 合并，见 §3） | D4.md L7 开放项①②③④ |
| `TASKS/dim/D5.md` | ✅「**本维度已收口（2026-11-24 对账）**…现无开放项」 | **D** | 归档（不迁） | D5.md L7 首句 + 开放项全部删除线 |
| `TASKS/dim/D6.md` | PITFALLS 降噪一轮完成；唯一剩余 = ③ §5 Q 表与 §7 增量块继续下沉 | **B** | `.pi/plans/lane-doc-condense/PLAN.md` | D6.md L7 开放项③；2026-11-27 增量节（D6③ 零欠账判据） |
| `TASKS/dim/D7.md` | UEFI Mu esp-first 84/0；三项待定（RAM vs flashed 形态、BDS 屏上取证、`boot_a` 冷起回归） | **B** | `.pi/plans/lane-uefi-boot/PLAN.md` | D7.md L7 开放项①②③ |
| `TASKS/dim/D8.md` | Steam 仅到过登录界面（日志级）；Box64+Wine PoC 环境已不存在；先做 D8-0 环境重建 | **B** | `.pi/plans/lane-g3-x86/PLAN.md` | D8.md L7；`archive/20261219-reports-old/g3-claim-audit-20261129.md` |
| `TASKS/dim/D9.md` | 主机稳定性/取证：13 脚本 O_DIRECT、Q28 根因「结项=运营判断」、新证据只记账 | **B** | `.pi/plans/lane-host-stability/PLAN.md` | D9.md L7 开放项①②③；HUMAN H2（arm-smmu 已判 HOLD） |
| `TASKS/dim/D10.md` | 常设通信巡检（邮件/lore/patchwork + Mobian/phosh GitLab），口径「只读：不回复、不外发、不推 MR」 | **B** | `.pi/plans/lane-comms-monitor/PLAN.md`；其**产出**是 UPSTREAM 台账的「静默天数/阶段」心跳源 | D10.md L7 开放项①–④ |
| `TASKS/dim/D11.md` | 热/功耗基线已采；s2idle 首闭环通过；GPU min_freq A/B 无收益 ⇒ 抓手 = 灭屏/面板断电 | **B** | `.pi/plans/lane-power-thermal/PLAN.md` | D11.md L7；`archive/20261219-reports-old/gpu-minfreq-ab-20261125.md`、`archive/20261219-reports-old/suspend-s2idle-20261125.md` |
| `TASKS/dim/D12.md` | ✅ 定型：Firefox「崩溃」= 合成器先死（EPIPE）；纪律已进 PITFALLS #716 | **D** | 归档 | D12.md L7（含「否（已收口）」） |
| `TASKS/dim/D13.md` | lisgd 侧滑返回**已端到端 PASS 并常驻**；余 = 吞事件/返回动画要走上游 phoc #125 | **A** | `UPSTREAM.md` §7 **新建行**「phoc: edge-swipe-back 手势（`PhocGestureSwipe`）」；与 T35 同一对象 | D13.md L7（★端到端 PoC = PASS 段）；`archive/20261219-reports-old/d13-gesture-leniency-20261128.md` |
| `TASKS/dim/D14.md` | ✅ 2026-11-28 上机结项（反向接法 9 V / +1.679 A）；上游已被 Joonhoe Kim 提交覆盖 ⇒ M12 不投 | **D** | 归档；`UPSTREAM.md` M12 保持「⛔ 不投」终态 | D14.md L7（★2026-11-28 结项段）；`archive/20261219-reports-old/d14-reverse-wiring-20261128.md`；UPSTREAM M12 行 |
| `TASKS/dim/D15.md` | 🟢 用户 11-25「Firefox 相关没太大问题」⇒ 降级不作缺陷跟踪；开放项①= 「问清用户测试输入的具体动作」（关键缺口） | **C** | `HUMAN.md` 新建行（一次口述确认）或直接随用户裁决销项 | D15.md L7 现状/开放项① |
| `TASKS/dim/D16.md` | ✅（索引标 ✅；5 条 FAIL 背后 = 自 patch 的 unit 未部署，已修） | **D** | 归档 | `TASKS/dim/README.md` D16 行；D16.md L7 |
| `TASKS/dim/D17.md` | ✅（索引标 ✅；A/B 守护单元块设备枚举竞态已解） | **D** | 归档 | `TASKS/dim/README.md` D17 行；D17.md L7 |
| `TASKS/dim/D18.md` | 自研「键盘设置」GUI v1 上机（selftest 15/15）；四控制面里 震动/按键声音「能写不生效」、词库引擎「能列不能改」、自定义功能键「需上游」 | **B** | `.pi/plans/lane-kbd-settings/PLAN.md`；＋C 片（GUI 目视一次）→ HUMAN；＋A 片（「新增引擎/自定义功能键需上游」→ 候选，见尾节裁决） | D18.md 「★2026-11-30 v1 上机」四类控制面表 + 「剩余（需人）：GUI 目视一次」；`archive/20261219-reports-old/d18-kbd-settings-v1-20261130.md` |
| `TASKS/dim/D19.md` | ✅ 无人值守 BL⇄Linux 闭环已实跑；遗留 1 项 = 无硬件看门狗 ⇒ **APSS watchdog 备料已出**（DT+binding，基址 0x16410000 静态复核中等偏强） | **A** | `UPSTREAM.md` §7 **新建行**「arm64: dts: qcom: sm8750 APSS watchdog（+binding）」 | D19.md L7（① APSS watchdog 段 + ★2026-11-26 B5 静态复核）；`patches/local/apss-wdt-20261125/`、`archive/20261219-reports-old/b5-apss-wdt-static-review-20261126.md` |
| `TASKS/dim/D20.md` | ⛔ 2026-11-28 用户裁决「过时了，删掉」⇒ 本维度不再跟踪 | **D** | 归档（历史行原样保留） | D20.md L7 首句 |
| `TASKS/dim/D21.md` | ✅ Gunyah 线结项：「不做、不进日常线」；子 VM 无接收面、`gunyah_wdt` 已在主线无补丁可投 | **D** | 归档；止损判据 R1/R2/R3 留在 `archive/20261219-reports-old/gunyah-daily-line-20261126.md` §0 | D21.md L7 + 「2026-11-26 午后裁定」节 |
| `TASKS/dim/D22.md` | 传感器「有问题」已核实（归因层错）；落地脚本 `deploy-ssc-sensors.sh` 备好，**放行后一条命令**；但 `-s` 前置 = 先建取证通道 | **C** | `HUMAN.md` 新建行「放行 `bash scripts/deploy-ssc-sensors.sh --from-debian`」；＋A 片（上游 udev 规则只打 `ssc-light/compass`，`drv-ssc-accel.c:36` 仍查 `ssc-accel`） | D22.md L7（★落地脚本段 + 硬门「先建取证通道」）；`archive/20261219-reports-old/sensor-ssc-deploy-20261126.md` |
| `TASKS/dim/D23.md` | ❌ 2026-12-01 关闭（用户裁决「测不到就不要了」）；kdump 4 轮上机全部否证，降级能力 = 串口 relay + `--list-boots` | **D** | 归档（「已出列，无开放项」） | D23.md L7 首句 |
| `TASKS/dim/D24.md` | 🟡 droidloom 附属仓库整理 + 上游缺陷/社区分叉评估（常设 lane）；首轮结论「只当实验」，4 个硬数字已复核 | **A** | `UPSTREAM.md` §7 **新建行**「droidloom: 上游缺陷/分叉对照（issue 聚类 + 我方 6 缺陷 2 覆盖）」；与 T110 同对象族 | D24.md「现状一句/开放项」两行 + 「首轮结论」节 |
| `TASKS/dim/D25.md` | ✅ 两项都已在机可用（真机屏幕级验证，含真卸载 1657→1656）；余 = 上游化决策：`Mark as Mobile Friendly` 可提 MR、卸载兜底**不投** | **A** | `UPSTREAM.md` §7 **新建行**「phosh: app-grid 长按菜单暴露 `force-adaptive`（MR）」 | D25.md「现状一句」「开放项②」两行；`patches-userland/phosh-appmenu-20261130/mr-draft.md` |

---

## 2. T 系列（`TASKS/next/`，59 个号 = 58 个 `T##.md` 文件 + T103 仅存在于 README 指针）

> 前缀 `TASKS/next/` 省略。所有行的时间锚 = 文件正文末节；README 行仅作交叉校验（其表头自述核对时点 2026-12-06）。

| 源 | 现状一句话 | 判类 | 迁移目标 | 依据/指针 |
|---|---|---|---|---|
| `T7.md` | ⏸ upstream-gated：elden DTS v10 在飞；v11 仅 cover 备料、不可发；12-10 静默则发 ping | **A** | 现有行 **M3-DTS**（阶段 = 等回复，到期日 12-10） | T7.md L5；UPSTREAM M3-DTS 行；`archive/20261219-reports-old/dts-v10-sashiko-20261126.md` |
| `T28.md` | 🟡 P2 件已出并在役；未闭合 = 可视层 popup + `text_input_rectangle`；决策已定「开写 P2」 | **A** | **新建行**「phoc: `zwp_input_popup_surface` 实现（P2）」 | T28.md L5（「✅ 2026-11-29 决策 = 开写 P2」）；`archive/20261219-reports-old/phosh-ime-popup-research-20261128.md` |
| `T29.md` | 🟡 U1 = gmobile **!131** 已提交留档；U2 动机被用户裁决否掉、置底；U3/U4/U6a 件已上机 | **A** | **新建行**「gmobile !131 评审跟进」+ 候选 U3/U4/U6a 备注（U2 标撤回） | T29.md L5 + 「★2026-11-30 父代理（外发已办）」节 |
| `T35.md` | ⏸ 等 **phoc #125** 维护者回复（MR 已转 Draft） | **A** | **新建行**「phoc #125 edge-swipe MR」（与 D13 同一对象，合并一行） | T35.md L5；`patches/phoc-edge-swipe-20261128/` |
| `T36.md` | ✅ 2026-12-03 人手三项全部通过（侧边返回 / OSK 时左缘滑动 / 全屏视频内滑动） | **D** | 归档 | T36.md L5；`TASKS/next/README.md` T36 行 |
| `T37.md` | 🟡 常设：四处上游线程（gmobile !131 / droidloom #69 / phoc #125 / phoc !829）跟进；余 = `phoc!829` 归档复核 + `#125` 搬运待裁 | **A** | 对象分散：!131→T29 新行、`!829`/`#125`→T35 新行、droidloom #69→D24/T110 新行；T37 自身降为 D10 lane 的巡检口径 | T37.md L5 + 「2026-11-29 三轮窗口」节 |
| `T41.md` | 🟡 salsa 账号已批；fork `mobian-sm8750-7.2` 已推；**issue #61 追问中**，余 = 维护者回复后开 MR | **A** | **新建行**「Mobian `qcom-linux` sm8750 支持（issue #61 + MR）」；阶段 = 等回复 | T41.md L5 + 「★2026-11-29 晚账号已批」「★2026-11-30 分支已推」两节 |
| `T44.md` | ✅ 2026-12-05 用户验收通过（真手指输入 / Android ⌫ / 应用切换） | **D** | 归档 | T44.md 「★2026-12-05 用户体检」节（「本项结项」） |
| `T49.md` | ✅ 12-03 用户验收通过（布局菜单 → `Keypad`）；件在机 | **D** | 归档；残余「真手指按 253×48 小键位一次」并入 HUMAN 现有 H 类目（若需保留） | T49.md 「剩余验收不变」段；README T49 行 |
| `T51.md` | 🟡 apk 基础设施 1–3 步已落地（`tools/apk-install/apk_install.py` selftest 6/6）；余 = 真装/真卸 roundtrip 机判串跑 | **B** | `.pi/plans/lane-apk-install/PLAN.md` | T51.md L5 + 「★2026-12-01 真装/真卸改机判」节 |
| `T55.md` | ✅ 2026-12-03 用户真机验收三条全过；根因 = OSK 顺序码 174 | **D** | 归档 | T55.md L5（「余：真手指按 ⌫ 的验收」已被 12-03 验收覆盖）；README T55 行 |
| `T56.md` | 🟢 已结项（事实消解）：M 系列 5 条漂移合并完；A2 v3 已于 11-29 实投 ⇒ ① 的二元消失 | **D** | 归档（其 A2 部分由 M2 行承载） | T56.md L5 |
| `T57.md` | 🟡 Limbus AppSealing 20059 未解；14 行通道矩阵（6 in / 7 out / 1 undecided）；下一步 = 只改 `ro.product.name` 单键 | **B** | `.pi/plans/lane-limbus-appsealing/PLAN.md` | T57.md L5 + 「下一步（唯一条）」节 |
| `T58.md` | ✅ 2026-12-03 用户裁定采用既有实测（无人 E2E PASS + 语音键桥协议级 PASS） | **D** | 归档；＋A 片（「把语音做进 OSK（vosk）」= stevia 0.59 上游路线）→ T28/T29 族候选备注 | T58.md L5 + 「剩余（需人）」段 |
| `T60.md` | ✅ 2026-11-29 晚收口（`ime-single-stack` C1–C9 FAIL=0）；残余 stevia 9 件 rebase 已由 T92/T93 承载 | **D** | 归档 | T60.md 顶部「★2026-11-29 晚收口」块 |
| `T67.md` | 🟡 LTS 7.2.15 重放件主机侧已出件；余 = Mobian MR（**投递需 §7 逐次批准**）；显示 BAD 已由 T101 结项 | **A** | 与 T41 合并为同一行「Mobian 内核 MR 前置（LTS 7.2 重放件）」 | T67.md L5 + 「余（不阻塞）：Mobian MR 仍未投」段 |
| `T69.md` | 🟡 B1 上机、B3 真值已取（fuse `0xe8` ⇒ speedbin 2）；chip id 定案 `0x44050001`；余 = 未来 7.4 stable 的 A/B 类删除 | **B** | `.pi/plans/lane-kernel-tracking/PLAN.md` | T69.md L5 + 「剩余 = ① 未来 7.4 进 stable…」段 |
| `T70.md` | ✅ 2026-11-29 晚收口（5001 上机 + vk199 持久化，830v1 硬件渲染） | **D** | 归档；＋A 片（Mesa 侧改动上游化）已由 T89 承载 | T70.md 顶部收口块 |
| `T71.md` | ✅ 已执行（116 升 / 0 删；自编件与内核不受影响） | **D** | 归档 | T71.md 标题行 + 「现状」表 |
| `T72.md` | ✅ 正解已落地（wrapper `WLR_XWAYLAND`）：`xdpyinfo` 通、软链已删 | **D** | 归档 | T72.md 「根因」表 + README T72 行 |
| `T73.md` | 🟡 本机补丁出件（单测 3/3）未上机；上游 **issue #79** 已发且候选修复已贴（PR 通道被 GitHub 拒） | **A** | **新建行**「droidloom #79 旋转后合成空间不跟随」（阶段 = 等回复 + 本机上机） | T73.md 「上游状态」表；`archive/20261219-reports-old/droidloom-rotation-20261130.md` |
| `T74.md` | 🟡 三个上游 PAT 在位且通；fd.o **#343** 实质回复已投；余 = 等回应 + 出 interface XML | **A** | **新建行**「wayland-protocols #343 / `wp_navigation_intent_v1`」 | T74.md 「下一步 = 等对方回应…」段；`archive/20261219-reports-old/wayland-protocols-issue-20261129.md` |
| `T75.md` | ✅ 结案：自动亮度开 ⇒ 不画填充（上游有意） | **D** | 归档 | T75.md 标题 + README T75 行 |
| `T76.md` | 🟡 实为 cc 48.4；①②③ 机判结案（8 px 拖动阈值）；余 = **真手指 dwell/抖动 + OSK layer** | **C** | `HUMAN.md` 新建行（真手指 dwell/抖动 + OSK layer 两项目视） | T76.md 「余人工」段 |
| `T77.md` | ✅ 入口已恢复（应用网格 Feedback → Haptic strength）；余 = 两份重复 `.desktop` | **D** | 归档（重复 desktop 并入 `.pi/plans/lane-device-daily`） | T77.md 标题 + README T77 行 |
| `T78.md` | ✅ 已上机 pms 0.55.0-elden1；面板实测正常；余 = 震动手感调校（归人，T77 已记） | **D** | 归档 | T78.md 标题 + README T78 行 |
| `T79.md` | 🟡 5 件已落地、投递已复核（`p-m-s#143` / `stevia!344` / `phosh!2005`）；余 = 回 `phosh!2005` 4 条 inline + `phoc#125` 搬运待裁 | **A** | **新建行**「phosh!2005 / stevia!344 / p-m-s#143 评审回应」 | T79.md 「余量（取代上面旧口径）」段 |
| `T80.md` | 🟡 两条工具缺口已上机验收；余 = 撕屏取证/音色听感（归人 H7）+ 3 项工具缺口 | **B** | `.pi/plans/lane-device-automation/PLAN.md`；＋C 片 = HUMAN 现有 **H7** | T80.md 「余（归人）：…见 `TASKS/HUMAN.md` H7」段 |
| `T81.md` | ✅ 2026-11-30 结项（四处裸 `scp` 全切 `put`；MISS=0，两阴性对照成立） | **D** | 归档 | T81.md 标题 + README T81 行 |
| `T82.md` | 🟡 45 行按可修性重分档；3 枚 binding 已实发（2 被拒）；6 枚 examples 排序补丁走 `patches/local/`；余 fix-dts 按 §7 逐次批准 | **A** | **新建行**「board-dts-conformance 系列（含 6 枚 examples）」+ `arm-smmu`/`q6apm-dai` 候选分列 | T82.md 「余 fix-dts 同批或单投，按 §7 逐次批准」段；`archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md` |
| `T83.md` | 🟡 零成本 3 件已备件（只 dry-run）；余 = 设备窗 + haptic/ACF 自造 | **B** | `.pi/plans/lane-firmware-blob/PLAN.md` | T83.md 「零成本项（先做）」表 + README T83 行 |
| `T84.md` | 🟡 第一步三态机 + 机判已落（host 7/7）；余 = UI + 设备窗 + **H15 放行后 push 开 MR** | **A** | **新建行**「phosh: 旋转意图建议按钮（MR）」；＋C 片 = HUMAN 现有 **H15** | T84.md 「剩余（需人）」段（`HUMAN.md` **H15**） |
| `T85.md` | 🟡 RFC 草案已出（wayland-scanner 三连绿）+ 7 组查重；余 = 等 ack / 客户端原型 | **A** | 与 T74 同一对象族（`xdg-nav` / intent 协议），合并一行 | T85.md 「下一步 = 出 interface XML RFC」段；`archive/20261219-reports-old/touch-input-infrastructure-survey-20261201.md` |
| `T86.md` | 🟡 屏驱 v6 备件已出未发（v5 才 1 天、维护者无意见）；余 = 真手指 `evtest` 验收 | **A** | **新建行**「nt36536 触屏驱动 v6」；＋C 片 = HUMAN 现有 **H5** | T86.md 「余项（唯一）：真手指 evtest」段；README T86 行 |
| `T87.md` | ✅ 2026-12-03 用户裁定「暂不需要收起键」（下滑手势 + DBus 已够） | **D** | 归档 | T87.md 标题 + README T87 行 |
| `T88.md` | 🟡 桌面栈已切 forky 并上机（V1–V5 绿）；余 = **`droid-juicer` MR 未 push（人放行 H4）** + P4 补丁分流 / P5 上游 | **C** | `HUMAN.md` 现有 **H4**（放行 droid-juicer MR）；＋A 片（P5 上游）→ 尾节裁决 | T88.md 标题下 ★ 段（V3 判定式失效 + T91）与 README 第二行「余 = `droid-juicer` MR 未 push（人放行，`TASKS/HUMAN.md` H4）」 |
| `T89.md` | ✅ 2026-12-02 已解决（mesa 26.2.7 加 1 行 device id，GL renderer = `Adreno (TM) 830v1`）；余 = 上游化 | **A** | **新建行**「mesa: turnip device table 补 `0x44050001`」 | T89.md 标题下「状态 = ✅ 已解决」+ README「余 = 上游化」 |
| `T90.md` | ✅ 已上机，12-05 用户确认电源键唤醒正常；余 = 熄屏触摸唤醒（已拆台账 D13） | **D** | 归档 | T90.md 标题 + README T90 行 |
| `T91.md` | ✅ 已清理（27 路径 → 1 条 `zh_CN` .mo；白名单到期 2027-03-31） | **D** | 归档 | T91.md 标题下「状态 = ✅」 |
| `T92.md` | ✅ 已上机（B6 改登记制 + 件重编 ABI 对齐后全绿）；余 = T100 余项 | **D** | 归档 | T92.md 标题 + README T92 行 |
| `T93.md` | ✅ 编译 + 上机（IME 单栈 FAIL=0；H1/H2 用户验收通过） | **D** | 归档 | T93.md 标题 + README T93 行 |
| `T94.md` | ✅ 结项（八判据 8/8，会话重启后复跑仍 8/8） | **D** | 归档 | T94.md 标题 + README T94 行 |
| `T95.md` | ✅ 2026-12-03 全部闭环（stevia MR !348 + phosh #1329 note `2955276`）；余 = 等维护者 | **A** | **新建行**「stevia!348 / phosh#1329 等回复」 | T95.md 标题 + `out/gitlab-20261203/1329-NOT-TO-SEND.md` 处置段 |
| `T96.md` | ✅ 结项（两条 sashiko 处置 + 工具缺陷修 + 7 行登记；v7 不发） | **D** | 归档 | T96.md 「剩余 = 零」段 |
| `T97.md` | ✅ 结项：前提不成立（假红）——补装 `wayland-utils` 后 syncobj = 1 | **D** | 归档 | T97.md 标题（含 【✅ 已结项：前提不成立】） |
| `T98.md` | ✅ 2026-12-03 用户真机验收通过（phoc+stevia 两件套，P1–P5 全 PASS）；余 = GTK 客户端/硬件键盘门控 | **D** | 归档 | T98.md 标题 + 「余：GTK 客户端…」段 |
| `T99.md` | ✅ 结项：jieba 四字格富化 +2 980 条上机，`kkkk`→坎坎坷坷 | **D** | 归档 | T99.md 标题 + README T99 行 |
| `T100.md` | ✅ 结项：`ns 'osk'` 不在 draggable 表属结构必然（注册缺失在 stevia 侧、自洽） | **D** | 归档 | T100.md 标题 + README T100 行 |
| `T101.md` | ✅ 结项：竖带根因 = 7.2.15 `slice_per_pkt` 硬编码 1；余（不阻塞）= shutdown 与 droidloom 收尾互锁 | **D** | 归档（互锁并入 `lane-device-daily`） | T101.md 标题 + README T101 行 |
| `T102.md` | ✅ 结项：`droidloom-cell-net` boot 即全绿（路由/出网/adb），二次独立复现 | **D** | 归档 | T102.md 标题 + README T102 行 |
| `T103.md`（**无文件，仅 README 行**） | ✅ 结项：`send-preflight` 的 G1 基线支持 `BASELINE.tsv tree_ref`，不可判即 rc=2 | **D** | 归档；**建议**把 README 该行改指向 `archive/20261219-reports-old/upstream-preflight-tree-ref-20261204.md`（消除无文件幽灵行） | `TASKS/next/README.md` T103 行（`ls TASKS/next/T103.md` 不存在） |
| `T104.md` | ✅ 61 已转正 + 跨重启四判据全绿；余 ≈ 上游 base > `0.1.0-49`（只影响未来代次） | **D** | 归档；上游 base 依赖留在 HUMAN 现有 **H10** | T104.md 「结论（8 个单变量档）」节 + 「剩余」段 |
| `T105.md` | ✅ ATL 主线结项：基线 4/4 `5-window ran_ok`；余 = 上游 issue/MR（**需批准**） | **A** | **新建行**「ATL 上游 issue/MR（native runtime 决策余项）」 | T105.md L5 + 「余 = 8 条先决决策其余 6 条…」段 |
| `T106.md` | 🟡 Mobian CI 已绿（pipeline 1229766 success）；余 = ① 常设抽查 ② fork 修法可合成 MR 给 `Mobian-team/packaging-tools`（未投，需 §7 批准） | **C** | `HUMAN.md` 现有 **H3**（放行 salsa 外部写）；＋A 片（fork 修法 MR）→ 尾节裁决；常设抽查并入 `lane-comms-monitor` | T106.md 标题下 ★ 段 + 「余项 = ① 常设抽查 ② 上游贡献…未投，需 §7 批准」 |
| `T107.md` | ✅ 结项（7 枚 = 整库缺失，装库即解）；余 = 上游缺口 issue/MR + shim 转正 | **A** | **新建行**「ATL: `libopensles-standalone` 打包/分发 upstream」 | T107.md 「★2026-12-06 第三十六轮：结项」节 |
| `T108.md` | ✅ 结项：前提被推翻（ATL 输入无 ABI 缺陷，XTEST 点击有效） | **D** | 归档 | T108.md 「结论（先看这条）」节 |
| `T109.md` | 🟡 **常设 lane**：ATL 上游化通道；台账初版 6 行（余 8 条为本地件）；下一步 = 第 1 轮发 #1+#2 | **A** | **新建行**「ATL `patches-userland/atl-*` 回流台账」——本文件即台账正身，行只留指针 | T109.md L5 + 「下一步（待父代理复核草案后）」段 |
| `T110.md` | 🟡 **常设 lane**：droidloom 下游补丁台账；首轮 22 行 = retire 15 / keep 7 / unknown 0，keep 首选 = Debian 打包回帖 `#106` | **A** | **新建行**「droidloom 下游补丁对账（`v0.1.0-61`/`-63`）」——与 D24 同族 | T110.md L5–L8 + 「下一步触发条件」段 |
| `T111.md` | ✅ 结项（2026-12-07 第三十九轮）：全树重扫 rc 2→0 / 未核 0 / 未处理 0 | **D** | 归档 | T111.md 顶部「✅ 收口」块 |

---

## 3. G1.md / G2.md 未完成行（13 行：G1 全 7 条非 ✅ 行 + G2 全 6 条非 ✅ 行）

> 取法：`awk -F'|'` 扫 `TASKS/G1.md` / `TASKS/G2.md` 中状态列**不含 ✅** 的行（2026-12-08 现查：G1 = G1-8/G1-10/G1-22/G1-30/G1-33/G1-38/G1-39；G2 = C0/C1/C3/C5/C8/C9）。

| 源 | 现状一句话 | 判类 | 迁移目标 | 依据/指针 |
|---|---|---|---|---|
| `TASKS/G1.md` G1-38 | 🟡 主链已通；**2026-12-06 上机把「四类边角样本」改写成一条链路段**：断点 = compositor 发给 stevia 只有 `deactivate()+done()`，`activate()` 一次没发 | **B** | `.pi/plans/lane-osk-autoshow/PLAN.md`；＋A 片（若判为 phoc input-method-relay 上游缺陷）→ 尾节裁决 | G1.md **L38**（★2026-12-06 段）；`archive/2026-12-21-old-reports/g1-38-osk-autoshow-relay-20261206.md`；HUMAN 现有 **H6** 已过期（文件自述「不再是需真人做四类样本」） |
| `TASKS/G1.md` G1-39 | 🟡 PMTU 黑洞：`tcp_mtu_probing=1` 三臂 A/B/C 已验并持久化；**未验**真实热点失败率、**未决** `mtu 1400` 是否降级为「仅热点」 | **B** | `.pi/plans/lane-net-selfheal/PLAN.md`；＋C 片（一次计划内重启验持久化）= HUMAN 现有 **H14** | G1.md **L39**（★2026-12-06 根治面已验段）；`archive/2026-12-21-old-reports/g1-39-tcp-mtu-probing-20261206.md` |
| `TASKS/G1.md` G1-22 | 🟢 根因已指名、停止采样；已按判据实测并改默认（相机常驻 10 min18 s 零复位） | **D** | 归档 | G1.md **L23** |
| `TASKS/G1.md` G1-30 | ❌ 口径更正：slim 不作日常启动（vk60 外设全不可用，归因 initramfs 非驱动） | **D** | 归档 | G1.md **L30** |
| `TASKS/G1.md` G1-33 | 🟢 已随根因指名结项（与 G1-22 同一条 bug，历史双 ID） | **D** | 归档 | G1.md **L33** |
| `TASKS/G1.md` G1-8 | 🟢 已出分（vkmark 25532 / es2gears 164 FPS / 温控峰 81.9 °C）；「GL vs Vulkan 公平对比未完成」 | **D** | 归档（对比缺口不阻塞，标「不追」） | G1.md **L61** |
| `TASKS/G1.md` G1-10 | ❌ 取消：本机无 NFC 硬件（vendor 无 hw xml / 无固件 / GSMArena `NFC: No`） | **D** | 归档 | G1.md **L63** |
| `TASKS/G2.md` C5 | 🟡 ②b 已达成（容器 1 个 camera device、真帧 Y mean 107）；**剩余 = U7（App 预览 / 前后摄切换）**；`config_nodes` 已持久绑 `/dev/video100` | **B** | `.pi/plans/lane-waydroid-camera/PLAN.md`（与 D4 开放项③ 合并） | G2.md **L14**（含「剩余 = U7…」） |
| `TASKS/G2.md` C8 | 🟡 书面结论已出：维持低优先不立项；2026-10-24 曾改「阶段 0 阳性，进入立项评估」，随后 D21 裁定「不做、不进日常线」 | **D** | 归档；结论由其继承者 `TASKS/dim/D21.md` + `archive/20261219-reports-old/gunyah-daily-line-20261126.md` 承载 | G2.md **L17**；D21.md 「2026-11-26 午后裁定」节（**本行状态词与 D21 结论已不一致，见 §5**） |
| `TASKS/G2.md` C9 | 🟡 首条真实商业反作弊样本入表（Limbus/AppSealing 20059）；**其余 5 维待出数** | **B** | `.pi/plans/lane-compat-scorecard/PLAN.md`（与 T57 同源，合并一个 lane） | G2.md **L18** |
| `TASKS/G2.md` C0 | 🟢 已采（U2 a 槽 stock 基线 22 文件 + SHA256SUMS，Widevine L1 / HDCP 2.3 等已固化） | **D** | 归档 | G2.md **L9** |
| `TASKS/G2.md` C1 | 🎯 治本完成（`CONFIG_IPV6_MULTIPLE_TABLES`）；vk103 实机无 workaround 即出网 | **D** | 归档 | G2.md **L10** |
| `TASKS/G2.md` C3 | 🟢 已实测收口（`deviceRecognitionVerdict = []` ⇒ BASIC/DEVICE/STRONG 全不满足；Widevine 只有 ClearKey） | **D** | 归档（G2 核心验收判据已落书面） | G2.md **L12**；`archive/20261219-reports-old/c3-spic-verdict-20261115.md` |

---

## 4. 四类计数

| 类 | D 系列（25） | T 系列（59） | G1/G2（13） | **合计** | 占全量 |
|---|---|---|---|---|---|
| **A 上游面** | 5（D2、D13、D19、D24、D25） | 20 | 0 | **25** | 25.8 % |
| **B 工程面** | 10（D1、D3、D4、D6、D7、D8、D9、D10、D11、D18） | 5（T51、T57、T69、T80、T83） | 4（G1-38、G1-39、C5、C9） | **19** | 19.6 % |
| **C 需人** | 2（D15、D22） | 3（T76、T88、T106） | 0 | **5** | 5.2 % |
| **D 已收口** | 8（D5、D12、D14、D16、D17、D20、D21、D23） | 31 | 9 | **48** | 49.5 % |
| **合计** | **25** | **59** | **13** | **97** | 100 % |

> 计数说明（可复算：`| ` 开头的表行按第 3 列首字母计类，D=25 / T=59 / G=13，无重号）。T 系列 59 = 58 个 `T##.md` 文件 + `T103`（README 有行、`ls TASKS/next/T103.md` 不存在，本报告按 §2 归 D）。D 系列 25 = `D1…D25` 全部（`TASKS/dim/README.md` 列 25 行，无缺号）。G1/G2 = 13 条非 ✅ 状态行。
> 混合项（主判一类 + 另有拆分片）共 **14** 项，已在表内以「＋A 片 / ＋C 片」标注，其拆分去向不影响上面的主判计数。

### 4.1 A 类落点：现有台账行 vs 需新建行

| 落点 | 项 | 备注 |
|---|---|---|
| **复用现有 `UPSTREAM.md` §7 行**（8 项） | D2→M2/M3/M3-DTS/M6/M8；T7→M3-DTS；T37→分散至 !131/!829/#125；D13/T35 可并 M 系列新行；T56/T70 已在 M 行收口 | 这 8 项**不改事实只补三列**（阶段/静默/下一动作），可直接批量迁 |
| **需新建台账行**（17 项） | D19（APSS watchdog）、D24+T110（droidloom 补丁/缺陷）、D25（phosh app-grid 菜单）、T28（phoc input-popup）、T29（gmobile !131）、T35+D13（phoc #125 手势）、T41+T67（Mobian qcom-linux）、T73（droidloom #79）、T74+T85（wayland-protocols #343 / xdg-nav）、T79（phosh!2005 等）、T82（board-dts-conformance）、T84（rotate-button）、T86（nt36536 v6）、T89（mesa turnip id）、T95（stevia!348 等）、T105（ATL issue/MR）、T107（ATL OpenSLES）、T109（ATL 回流台账） | `D24+T110`、`T74+T85`、`T41+T67`、`T35+D13` 各可合并为一行 ⇒ 实际新增约 **14 行** |

---

## 5. 分组：可直接批量迁 vs 需用户裁决

### A. 可直接批量迁（无歧义、判据已在文件内，agent 可一次做完）

- **D 类全部 48 项**：动作 = 在原文件头加「🔒 已封账/已收口，只读」横幅 + 在 `TASKS/next/README.md`／`TASKS/dim/README.md` 该行加「→ 归档」标记；**不搬正文**。
- **A 类中复用现有 M 行的 8 项**（D2、T7、T37 及 M 行已收口项）：动作 = 按 §1 字段给现成行补「阶段 / 最新代次 / 静默天数 / 下一动作+到期日 / 证据目录」，事实零改写。
- **B 类 19 项**：动作 = 每项建 `.pi/plans/lane-<slug>/PLAN.md`（骨架 = 现状一句 + 开放项 + 判据 + 指针），T/D 文件原位留一行指针。
- **C 类中已有 HUMAN 锚点的 4 项**（T80→H7、T84→H15、T86→H5、T88→H4）：动作 = 在对应 H 行加「源 = T##.md」反向指针，D/T 文件标「已并入 HUMAN Hx」。

### B. 需用户裁决（不做决定就会搬错）

1. **D18 的「需上游」两片**（词库引擎可切换集合、自定义功能键运行期入口）：是否立 A 类（新建 stevia 上游行），还是判「本版不做」直接 D 类封账 —— 文件只写「新增引擎需上游」，没有候选件/上游状态调查。
2. **G1-38 断点归属**：`activate()` 未发断在 compositor ⇒ 是**我们的 phoc rebase 件缺陷**（B）还是**上游 phoc input-method-relay 缺陷**（A，需新建行）？文件给了三条候选与判据，但没给出归属结论。
3. **T88 的 P5「上游」片 + T106 的「fork 修法可合成 MR」片**：两者都「未投、需 §7 批准」，是否直接进 A 台账（阶段=备料），还是先留在 HUMAN 等放行 —— 涉及「备料是否算立项」的口径。
4. **D1 的 plymouth mask**（「已归因…修法（未实施、需你拍板）」）：进 C（HUMAN 新行）还是并入 `lane-device-daily` 的 B 类执行清单。
5. **D22 的 `deploy-ssc-sensors.sh --from-debian`**：脚本就绪但前置硬门是「先建取证通道」，而 D23（取证通道）已于 12-01 关闭 ⇒ 这一条现在是「放行即可」还是「前置仍缺、应挂起」需裁决（文件自述两处口径冲突，见 §5）。
6. **D15 是否销项**：🟢「降级不作缺陷跟踪」但有开放项「问清用户动作」—— 保留为 C 一行，还是按用户 11-25 表态直接 D 类。
7. **T103 幽灵行**：`TASKS/next/README.md` 有 T103 行但 `TASKS/next/T103.md` 不存在（正文指向 `archive/20261219-reports-old/upstream-preflight-tree-ref-20261204.md`）—— 是否建文件、还是把行改成报告指针后从 T 系列出列。
8. **约 14 个新建台账行的对象命名**：拟名见 §4.1；台账行名一旦定下就是机读键，建议一次性过目。

---

## 6. 矛盾 / 缺失证据

1. **`TASKS/next/README.md` 有两条 T88 行且口径不同**：一条「长期基线 = 对齐发行版全量包（12-03 裁决）；余 = P4/P5」，另一条「桌面栈已切 forky 并上机（V1–V5 绿）；余 = `droid-juicer` MR 未 push（H4）」。本报告取**后者**（含 H4 指针），前者的 P4/P5 记为残余片。**未解决**：需确认是否删一条。
2. **T103 无文件**（见 §5-B7）：README 表里它对 `TASKS/next/T103.md` 做链接，实际路径不存在。
3. **G2 C8 与 D21 结论冲突**：C8 末段写「由『维持不立项』**改为**『阶段 0 阳性，进入立项评估』」，而 D21（2026-11-26）裁定「不做、不进日常线」。C8 行未回收该改判。本报告按 D21 判 C8 = D 类，**并在 C8 行留冲突标记**，不擅自改 C8 文字。
4. **D22 内部口径冲突**：一处写「⇒ 前置条件改为硬门：先建取证通道（物理串口或修 ramoops 窗口），再谈 `-s`」，另一处写「⇒ **放行后一条命令**：`bash scripts/deploy-ssc-sensors.sh --from-debian`」；而取证通道（D23）已于 2026-12-01 关闭。**两者不能同时成立**。
5. **HUMAN H6 已过期**：H6 = 「OSK 四类真人样本（G1-38 唯一剩余）」，但 G1-38 正文（2026-12-06）明写「⇒ 不再是『需真人做四类样本』」。迁 C 类时须先改 H6，否则会把已否证的动作塞回给人。
6. **README 的核对时点落后于正文**：README 表头「状态核对时点 2026-12-06」，而 T104–T111 正文已到 2026-12-07（T111 标「第三十九轮」）。本报告一律取正文，README 仅交叉校验。
7. **未见证据（本报告未判定的空白）**：T109/T110 的台账正文行数（「初版 6 行」/「首轮 22 行」）仅取自文件自述，未逐行复算；新建 A 行的「最新代次/静默天数」需在迁移执行时现查，本报告不代填。

---

## 7. 建议的迁移执行顺序（供 §4 第 4 步之后使用）

1. 先做 **D 类 48 项**的封账横幅 + 索引标记（零事实改写、零风险）。
2. 再做 **A 类复用 M 行的 8 项**（补三列，不搬家）。
3. 然后 **B 类 19 项**建 lane PLAN（可并行、互不依赖）。
4. 最后 **A 类新建 14 行 + C 类 5 项**（须先过 §5-B 的 8 个裁决）。

---

*本报告为只读盘点产物：未修改 `TASKS/` 下任何文件，未移动/删除任何 `T##.md` / `D##.md`。*
