# 工作区索引 — TB322FC "elden"（SM8750P）固件与驱动研究

> **入口。** 新会话：**§0（现在一页）→ §2「入口阶梯」**（含时间序权重）→ 需要细节再进对应文档/专题档案。
> **唯一入口 = 本文件**；根目录 = 入口 `INDEX.md` + 项目身份 `AGENTS.md` + 公开 `README`/`PROGRESS`（**公开门面，agent 默认不读**），**7 个角度文件夹**（`DEVICE/` `TASKS/` `RESOURCES/` `RUNBOOK-BRINGUP/` `PITFALLS/` `SESSIONS/` `HISTORY/`），各自 `README.md`（策展 SSOT）+ `sessions/`（会话进度）；标准见 §2。
> 2026-10-03：git 纳管 + 文档收敛（12→6）；自检 `scripts/check-doctor.sh`；不再有 SQLite/生成物。

> **历次轮次日志（2026-11-29 → 2026-12-06，21 段）逐字下沉** → `TASKS/sessions/2026-12-08-INDEX轮次日志下沉.md` §A（本文件只留最近 1 段 = 2026-12-07 第三十九轮；更早各轮不再进本文件）

> **📚 2026-12-05 全天轮次的逐轮叙事已逐字下沉**（原 `INDEX.md` 77–145 行）→ `archive/topics/INDEX-§0-20261205-轮次下沉.md`
> （本仓内简称 **`INK-§0-20261205-轮次下沉`**＝第二十六轮 lane b 门 B4 的 grep 串，改名请同步 `gates/_common.sh`）；零删改，抽段区间 / sha 对 / 回滚见 `reports/doc-trim4-20261205.md`。当日读数查那里，**不要据此判现状**。

> **★ 2026-12-07 06:0x– CST（第三十九轮：T111 收口 / 上机回归 / 门禁拆分；需求 = 可上机、不发邮件、一个子代理拆门禁）**（账 = `TASKS/sessions/2026-12-07-第三十九轮.md`，gate `a/b/c` 全绿色）：
> ① **T111 结项**：全树 `bot-review-check` 从 **rc=2（未核 1）→ rc=0（未核 0）**，唯一成因 = `v4l2-compliance-iris-20261127/V3-SEND.md` 里一句人话占位串被正则当真 MID（真发记录其实齐全）——修文档不改工具，`reports/t111-close-r39-20261207.md`。
> ② **上机回归**：`device-regression.sh` **9 PASS / 0 FAIL / 1 SKIP**（首跑 2 FAIL 定因 = 屏 DPMS Off，唤醒后转绿）+ G1-39 两条持久化面 boot 后仍生效（`tcp_mtu_probing=1` / `mtu 1400` / `problems=0`）+ droidloom `Android is ready`，`reports/device-regression-r39-20261207.md`。
> ③ **门禁拆分**：唯一子代理把单体门拆成 `gates/{a,b,c}.sh` + `_common.sh` + 薄调度器，`round-gate-split --check` rc=0、`--all` rc=0、删入口阴性对照 rc=1。
> ④ 零外发（无邮件/MR/issue 评论）；设备动作仅只读 + 一次唤醒屏。

## 0. 现在一页（**唯一的状态入口**；核对日期：2026-12-12（09:0x CST，**H45/H16 已放行：回 Marco 信已发 + 12-13 并入 v2 + 5 封 ping 放行**；上一条 = 第七十九轮收口））
> **★ 2026-12-12 09:0x CST（H45/H16 放行执行；一页 = `reports/aw88461-h45-exec-r84-20261212.md`，doctor **FAIL=0/WARN=16 存量**）**：
> ① **回 Marco 的信已发**：`2026-12-12T00:37:30Z`，MID `<179703583346.2569142.3381923611816641105@mail.ustc.edu.cn>`，lore 命中（`00:37:17Z`）；发前 `send-rate --check --series reply-marco-20261212` rc=0。
> ② **12-13 日位撤销、并入 v2**：单枚 follow-up 不发了（与信里「v2 不早于 12-18」自相矛盾）⇒ 折进 `patches/upstream/aw88461-v2-20261220/`（`PLAN.md` §3 八条 + `parts/` 副本）；v2 目标日 **2026-12-20**（12-18/12-19 被 ping-07/ping-01 占 lkml）。
> ③ **H16 五封 ping 一次性放行**：12-14 ping-03 / 12-16 ping-04 / 12-17 ping-08 / 12-18 ping-07 / 12-19 ping-01，每封当天三闸现跑；台账 ledger **B25**。
> ④ 判据坑已记录：`send-rate` 间隔层用真实 now 算 ⇒ 未来日预检假红（口径写进 `PLAN.md` §2，未改工具）。
> **★ 2026-12-12 07:0x CST（aw88461：Marco 人评 + sashiko 分诊；回信草稿未发，待 H45）**：
> ① **dvdd 指控成立（真 bug）**：`0003` 用 `devm_regulator_get_enable_optional()`（`devres.c:83-99` 把 `-ENODEV` 原样返回）而 `0001` 刚把 `dvdd-supply` 改成可选 ⇒ 没写轨的板 probe 失败；v2 改非 optional。
> ② **I2SEN 指控本机不复现**：寄存器实测（新工具 `scripts/dev/aw88461-i2c.py`）—— 空闲 `SYSCTRL=0xd343`（profile 已置 I2SEN）、I2SEN=0 时 PLL 仍锁（`SYSST=0x0211`、NOCLKS bit5=0），置回 I2SEN 才出现 SWITCHING(bit8) ⇒ 按他建议 **v2 删全部 I2SEN 动作**。
> ③ sashiko 10 封去重 4 类（dvdd 7 封 / shutdown 5 封 / FW_LOADER 1 封 / Fixes: 3 封）；回信草稿 44 行在 `out/mail-r82/`。**12-13 是否停排待裁**。
> 判据 = `reports/aw88461-marco-review-r82-20261212.md`。
> **★ 2026-12-12 06:2x CST（M 线取件清扫：2 封 ping 撤销，内容级可证）**：`msm-next` 已取 **M6 DSI-PHY**（`ad98aa1f1119e3`，committed 2026-12-06T11:50:28Z）与 **P3 gamma LUT**（`85ed774d54ab`，09:56:33Z），两者 diff 与本地件逐字相同 ⇒ 台账 M6 `合入✅`、M2 的 P3 结项，**ping-06/ping-02 撤销**（CALENDAR 行 `CANCELLED`），H16 的 7 封 ping 降为 **4 封**。
> 另 4 个未取件（A2 battmgr / dwc3 v17 / pstore / coresight / camss CSID 的签名在各自维护者树 0 命中）⇒ ping 照排。本批零外发、未上机。判据 = `reports/{m6-merged-check,m-series-pickup-sweep}-20261212.md`。
> **★ 2026-12-12 00:0x CST（平板 dev 工作站；一页 = `reports/tablet-dev-workstation-20261212.md`）**：主机 24:00 侧断电，`Median`/`PiliPlus`/`pi-hub` 的自主面迁平板。
> ① 已装（回读值）：Flutter **3.50.2**（dart-sdk 按 arm64 重下，`flutter doctor` Linux toolchain ✓）、JDK **21.0.13.1**、Node **24.22.0**、pi **1.9.1**、pi-hub **0.28.0**（systemd user + `linger=yes`，`0.0.0.0:6768`，health 401）。
> ② 模型走 **公网 USTC 直连**（`api.llm.ustc.edu.cn/v1`，provider `ustc-direct`，4 模型可见），不依赖主机 litellm；硬约束 = key 预算 3h/$30 + 12h/$70（12h 档部署时已用满，`reset_at` 00:00）。
> ③ 三仓已落 `/root/work/`；**Median 是 Kotlin/AGP 工程（不是 Flutter）**，Android SDK 组件安装中，`aapt2` 仅 x86_64 的架构风险待定论。
> **★ 2026-12-11 19:5x CST（第七十九轮；一页 = `reports/round-79-summary-20261211.md`，doctor **FAIL=0/WARN=17**，**零新增下游功能补丁**）**：
> ① **H43 已办**：phoc#436 回帖 note **2963638** + `state=closed`（`11:03:54Z`），回读逐字相等 ⇒ `out/gitlab-r79/SENT.md`。
> ② **H41 作废（用户交办复核，结论同 H42）**：docked 那枚改的是上游**语义包**（`docked-manager.c:300-311` 与 `is-phone`/`auto-maximize` 同段），
> swipe-away 那枚与已作废 T126-A 同族且 **`end-swipe` 不分输入类型 ⇒ 手指拖 25% 也关窗**（H41③ 结构性测不到）
> ⇒ 在役 phosh 降回 `+elden7`（`573e57e1…`、`dpkg -V` 空、1×phoc+1×phosh、hold 补回）；两目录标 `WITHDRAWN.md`；新坑 `PITFALLS #906`。
> ③ **邮件（子代理）**：新信 16 / 人类 2（Konrad @oss.qualcomm.com）/ 需回 1 线程 2 封 ⇒ **已回**（`11:32:27Z`，lore 两处命中）；
> **M3-DTS 内容级复核通过**：板 DTS `ca0eb21c2777` + board binding `65f5541efa94` + ADSP non-secure `6b032524be16` 都在
> Bjorn `qcom-arm64-for-7.5-2` 历史里 ⇒ 台账 **`合入✅`**；**v13 照投 12-21**（上游板文件无 `&iris`、blob 与 v13 pre-image 逐字节同，零 rebase；初判「作废」已当日更正，`PITFALLS #908`）
> ⇒ `reports/mail-triage-20261211-d.md`、`reports/m8-reply-r79-20261211.md`、`reports/m3-dts-merged-check-r79-20261211.md`。
> ④ **频门修好**：`send-rate.py` 答复 3 封/天上限原是**死代码**（拦截值没并进 `blocked_all` + 拒发分支缺 `return 1`）⇒ selftest 42→**47 PASS/0 FAIL**（新增走真实 CLI 的接线用例），`PITFALLS #907`。
> ⑤ **抬基线实做**：`versions/kernel-local-ledger.tsv` 加 **§2b M 档桶 33 行**覆盖 7.4 树 **132 个 M 文件**（此前 4 行且**无门调用**）
> ⇒ 新门 **doctor §63**（A/M 双覆盖 0 缺 + glob 0 命中 WARN），自证 5/5、负例恰 5 FAIL。
>
> **★ 2026-12-11 18:5x CST（第七十八轮收口；一页/会话 = `TASKS/sessions/2026-12-11-第七十八轮.md`，gate **PASS=32/FAIL=0/SKIP=0**，doctor FAIL=0/WARN=17）**：
> ① **用户改令（最重要）**：外接鼠标实测后 —— 「只分析，不再做下游改动」。判据 = `reports/ux-upstream-vs-downstream-r78-20261211.md`：
> **「鼠标关进程」上游已解决**（hover 进程卡片 ⇒ 右上角 ❌：`src/activity.c:507-527` + `src/ui/activity.ui:97-105`）⇒ **T126-A 作废**；
> **「收起后又弹」是我们自己的两层补丁**（phoc T98 每次 press/touch-down 发 `activate` + stevia `pos-app.c:214` 重显）⇒ 新台账 **T128（只登记不改）**；C 不上机（**H42 取消**）；在役三件不动。
> ② **五 lane**：A `ds-probe`+`uhid-kbd` 已装设备（`capabilities: 4`、create→10/destroy→9）；B E5 标定 **620×** 判别（`#895` 的 `t==270` 支证伪）；
> C aw88461 v2 互斥两枚备料（12-13 独占日，**不编 Fixes:**）；D 窗口 161 封（**需我方回 0**、bot rc=1/未处理 36、12-12 ping-06 预演 2 条程序性红项）；E 前摄 **两轮 PASS**（9 987 840 B / 0.9994 / 54.65·54.85）。
> ③ **新增**：`PITFALLS #905`、`out/mail-r78/runbook-20261212.md`（12-12 六步 + 必须 `--base v7.3.6`）；**待你** = **H43**（phoc#436 关/不关）、**H41**（elden8 余两条）、B24。
> ⚠️ **口径（2026-12-12 r90）**：本 §0 各轮段里的「待你 = Hxx」是**当日快照**，不代表现状；H 编号的现行状态只读 `TASKS/HUMAN.md`（§A/§B/§C 现行 + §D 已归档）。多入口盘点 = `reports/human-entries-audit-20261212.md`。
> **★ 2026-12-11 17:0x CST（第七十七轮续二：phoc 隔离门过 / lane C 待上机 / 新增「输入模拟 ⇒ 机械可判」调研）**：
> ① **phoc extkbd 补丁的隔离验证通过**：三件套实测 = 在役 `acfd3d9e` 不崩 / 旧件 `109518b4` 崩（16:00 建，
> **实为未修复的旧逻辑**，件 mtime 比修复提交 `e685087a47` 早 9 分钟）/ 候选件 `a9ea1617…` 不崩；
> instrumented 件取证 `wlr_virtual_keyboard_v1` 的 `is_libinput=0 / is_keyboard=0`（`PITFALLS #904` 补记，
> 新坑 = 「README 说重编了但件比源旧」，判据 = 件 mtime > 源 mtime，已进 r77 gate）。
> ② **lane C 上机前移到 H41 之后**（避免与 elden8 验收混变量），插拔判据 = `TASKS/HUMAN.md` **H42**。
> ③ **新立项（用户加单）= `TASKS/next/T127.md`**：把人工验收转成机械可判——触屏模拟已成熟（`uinput-touch` 在役
> `f1f874e8…`）、假物理键盘只剩 **uhid** 一条路（`uinput` 的 syspath 正是 lane C 补丁要排除的）、假鼠标走 `wlrctl pointer`
> （不产 evdev）、光标/落点两个已知限制都有机判替代（`TouchPoints` D-Bus 画触点 / `ext_image_copy_capture` 的 `PAINT_CURSORS`）；
> **约 70% 动作面可下沉**，缺件 = `ds-probe`/`uhid-kbd`/`cursor-capture`；报告 = `reports/input-sim-feasibility-r77-20261211.md`。
> ④ 门禁：r77 `gate.sh` **PASS=22 / FAIL=0 / SKIP=0**（lane D 加单后 16→22）；收口 `check-doctor` **FAIL=0 / WARN=18**（C 类存量；墙钟 22.8 s 超 20 s 预算，只 WARN）。
> ⑤ **r77 收口**（一页 = `reports/round-77-summary-20261211.md`）+ **r78 已派发**（派单 = `.pi/plans/2026-12-11-第七十八轮/{PLAN.md,gate.sh}`：
> T127 出件 `ds-probe`/`uhid-kbd`、E5 触屏标定修 `device-ctl`（`#895` 镜像支）、aw88461 v2 替换件备料（B23）、D10 通信、前摄取帧（gc08a8 链）。
> **★ 2026-12-11 16:4x CST（第七十七轮续：UX 批 + elden8 上机）**：
> ① **T125 已收口**（用户 H40「验收通过」）；鼠标拖抽屉能停中间态、短按仍开关、OSK 可拖收起、触屏零回归。
> ② **T126 四件**：U 采样器 `scripts/ux-capture.sh`（`--selftest` 32 PASS）已交；A 卡片滑清定因（libhandy snap 点靠速度投影
> ⇒ 鼠标 6/7 弹回）+ 补丁；B OSK 下滑两补丁（鼠标那枚 **已上机** stevia `55a7aba7…`）；C 外接键盘收敛出件完成但**被 phoc 检测补丁阻塞**。
> ③ **elden8 已上机**：`phosh`/`phosh-common` = `0.59.0-1+b1+elden8`，`/usr/libexec/phosh` = `daba3194…`（包内同 sha）、`dpkg -V` 空、
> 1×phoc+1×phosh+1×OSK；两枚补丁 = 卡片拖过 1/4 收尾 + docked 只在 dock 带键盘时撤屏幕键盘（对齐 `mode-manager.h:54` 的上游 TODO）。
> ④ **事故与恢复**：phoc「uinput 不算物理键盘」补丁上机后 SIGABRT + greetd `start-limit-hit` 双锁（`PITFALLS #904`），
> 90 秒回滚恢复；该补丁已改顺序但**仍未上机**（需 headless 隔离验证）。行为验收 = **H41**。
> **★ 2026-12-11 14:3x CST（第七十七轮：T125 定因 + 两枚补丁上机；下条已覆盖其后续）**：
> ① **T125 定因完成（源码级）**：鼠标能点不能拖 = phoc 的**相对**指针运动从来没喂进手势系统
> （`src/cursor.c:1505` 缺 `handle_gestures_for_event_at()`，绝对路径 `:1534` 有）；`drag_mode`/`point_is_handle` 不是瓶颈。
> ② **OSK 下滑收起（同轮第三条待查）** = stevia `pos-input-surface.c:2564` 的 `swipe_down` 写了 `"touch-only", TRUE`。
> ③ **两枚补丁已上机**：`patches-userland/phoc-pointer-drag-20261211/`（相对运动喂手势 + 拖拽延后到移动 >4 px + 指针拖拽不发 touch cancel）
> ⇒ `/usr/bin/phoc` = `acfd3d9e…`；`patches-userland/stevia-pointer-swipe-20261211/` ⇒ `/usr/bin/phosh-osk-stevia` = `dd0e9ac3…`；
> divert+hold 在位、`dpkg -V` 空、会话 1×phoc/1×phosh；**行为 = H40 待用户 3 分钟验收**（读数 `reports/t125-pointer-drag-r77-20261211.md`）。
> ④ **两个发送窗口备料齐**：12-12 ping-06（`out/mail-r76/runbook-20261212.md`，D4 已刷到 75 行，频门 rc=0）、
> 12-13 aw88461 follow-up（`out/mail-r77/runbook-20261213.md`，H39 已批，族名必须 `aw88461-followup-v2-20261213`）。
> **★ 2026-12-11 13:1x CST（第七十六轮；派单 = `.pi/plans/2026-12-11-第七十六轮/{PLAN.md,gate.sh}`，`gate.sh --all` = PASS=26 / FAIL=0 / SKIP=1；一页 = `reports/round-76-summary-20261211.md`）**：
> ① **r75 独立复核**：七项实质结论全 VERIFIED（PR #99 内容/正文、重建 sha 含阴性对照、11/11 `250` 且台账净 +1 无重发、approval 指纹、send-rate 阴性）；三处低危瑕疵已修（`reports/r75-review-20261211.md`）。
> ② **T120 上机**：`elden7` 已装（`/usr/libexec/phosh=573e57e1…` ≠ elden6），`dpkg -V` 空、会话健康、未回滚；配套 = 设备 `apt-mark hold` + doctor 自编件注册 elden6→elden7；**H38 = 3 分钟手指验收**（`reports/t120-deploy-r76-20261211.md`）。
> ③ **相机出图判据打通**：真帧 **15 679 488 B / nonzero 0.9392**（`s5kjns→csiphy3→csid0→vfe0_rdi0→/dev/video0`），门 `scripts/camera-frame-gate.sh`（`--selftest` 4/0、阴性对照必 Fake）。
> ④ **0003 真 bug（sashiko High）**：`devm_regulator_get_enable_optional()` 把 `-ENODEV` 当致命 ⇒ 无 dvdd 板 probe 失败；已发 **self-NACK**（04:41:45Z）+ 台账 **B23**（v2 替换件，最早 12-13T04:00Z，需独占一天 + 批准）。
> ⑤ **时序件**：12-12→12-21 逐日双读数（`--date` 不移动节奏层 ⇒ `PITFALLS #902`）；ping-06 信封已备（`#901`）；`gate.sh --refresh-guard` 已刷新。
> **★ 2026-12-11 11:0x CST（第七十五轮；派单 = `.pi/plans/2026-12-11-第七十五轮/{PLAN.md,gate.sh}`，`gate.sh --all` = PASS=28 / FAIL=0 / SKIP=1；一页 = `reports/round-75-summary-20261211.md`）**：
> ① **邮件面**：Dmitry/Marco 两封已在 r74 回掉（本轮不重复回）；窗口 762 封扫描 ⇒ **待回=0**；Gopikrishna 线程（`q6v5_pas` DTB firmware）发**一行闭口信**（02:45:27Z，撤回在档 + 他系列未合入）；Marco 的 trigger 线索**实测结果已回**（02:53:44Z，等价）。
> ② **audioreach-topology PR 备料到只差点按钮**：`out/audioreach-topology-pr-20261211/`（分支 `sm8750-lenovo-y700-gen4`，m4 + TPLGS 净增 1 行），仓内 CMake 重建 **18236 B / sha256 `c6fffdbc…73eb42`** 与在跑件逐字节相等，阴性对照见 `BUILD-LOG.txt`（→ 同轮已 push 并开 **PR #99**，见 ⑤）。
> ③ **aw88461 DAPM-vs-trigger 结论 = 等价**：八项对表 + 本板冷/热播放回归（`PREPARED` 窗口内放大器 PWDN 保持；整 boot dmesg 0 条 `start failure`）⇒ 不出增量补丁（`reports/aw88461-trigger-r75-20261211.md`）。
> ④ **门禁缺陷自修**：`send-rate.py` 日限层把 reply 行算进 series 额度（与 §7③ 矛盾）⇒ 一行过滤 + 3 条自测（**45/0**），aw88461 系列**投前** `--check` 由 7 键 BLOCKED → **8 键 clear rc=0**（投后同日重发按设计 rc=1，是正确拦截）。
> ⑤ **两件人工门同轮执行完**（用户 2026-12-11「h37、h35可发」）：**H37 ⇒ `audioreach-topology` PR #99** OPEN（`sm8750/SM8750-Lenovo-Y700-Gen4.m4` + TPLGS 一行，正文回读逐字相等；读数 `reports/audioreach-tplg-pr99-20261211.md`）；**H35 ⇒ aw88461 11 枚系列实发** `2026-12-11T03:58:26Z`，**11/11 `Result: 250`**，MID `<20261211035836.2233433-1..11…>`，投前 preflight OK / send-rate 8 键 clear（账 = `patches/upstream/aw88461-followup-20261210/SENT.md` §6–§9；0011/0012 留 deferred 到 ≥12-13）。
> **★ 2026-12-11 10:2x CST（第七十四轮；派单 = `.pi/plans/2026-12-11-第七十四轮/{PLAN.md,gate.sh}`，`gate.sh --all` = PASS=46 / FAIL=0）**：
> ① **S2 抬基线完成**：内核 **7.4-rc6**（`v7.4-base` + 16 枚 + 0017/0018）**冷启写入 boot_b = vk205**，UTS `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`；四判据 + `renderD128`/`Adreno (TM) 830` + `device-regression --quick` 8P/0F/2S 全绿（账 = `reports/s2-74-device-20261211.md`）。
> ② **两次上机各抓到一处「上游形状变更没跟」**：0017 = DT compatible 必须与 catalog 的 chip id 降级同号（否则 GPU 组件根本不建，`unsupported GPU` 判据假绿）；0018 = 7.4 把 zap `firmware-name` 挪到板级（否则 `gpu hw init failed: -2` + GMU OOB 死循环，看着像 GMU 地址问题——已用只换 dtb 的 A/B 证伪）。
> ③ **iris**：framemd5 h264/hevc 各 **90/90** 与软解全等、capture 格式 4 项（ubwc 分支）；相机只到 probe（出图未验，缺一条可复跑取帧门）。
> ④ **通信**：分诊 575 封窗口信 → 待回 3 封，**实发 2 封回信**（Marco 的 trigger 拆分答复、Dmitry 的 TPLG 撤回声明），均已在 lore 复核在档；**aw88461 系列 11 封只到申请单**（指纹 `36fff6f6…`，等用户一句批准），0011/0012 已移 `deferred/`。
> ⑤ 新坑 = `PITFALLS #899`（外树裸 `make` 触发 oldconfig 写坏 `.config`）、`#900`（zap 固件名板级化）；顺手修 `scripts/reports-orphan-check.py` 语料重复计数的假孤儿 bug（selftest 15/15）。

> **设备现态（2026-12-11 10:2x 复核：`scripts/device-ctl who` + `ssh root@192.168.7.1 uname -r` + `sha256sum /dev/disk/by-partlabel/boot_b`；与 `DEVICE/README.md` §1.1 首条同值）**：在机 **vk205**（`7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`，`boot_b` sha `4e6737e9…5510ee`），桌面 phoc/phosh 在线、`--failed` 空、GPU `renderD128` 在（`Adreno (TM) 830`）、音频卡在；cell `u1001` 状态未查（本轮未动安卓面）。细节与沿革只读 `DEVICE/README.md` §1.1。
> **★ 2026-12-10 15:1x CST（第七十三轮；派单 = `.pi/plans/2026-12-10-第七十三轮/{PLAN.md,gate.sh}`，一页 = `reports/round-73-summary-20261210.md`；`gate.sh --all` = PASS=58 / FAIL=0 / SKIP=1）**：
> ① **Mobian 上游动向定案**：per-device 分支已整体迁 **7.3**（4 个 SoC 到 7.3.8，12-06/07；7.2 线停 11-01/02），新设备 `milos` 走「新切 `mobian-<soc>-7.3` + `wip/<user>/7.3-<soc>` + draft MR `!65`」；**形态 = quilt + 4 层 fragment、`Source: linux-7.3-<soc>`、目标分支不含 `debian/`**；issue **#61 仍零回复 6 天**（`reports/mobian-upstream-survey-r73-20261210.md`）。
> ② **两件备料做实**：树内 `wip/mobian-sm8750-7.3`（base `upstream/7.3.8` = `5c986616`，6 枚提交全重放 + 8 处冲突裁决，`183 files +40710 −655`）= `reports/mobian-7.3-rebase-preflight-r73-20261210.md`；`patches/distro/mobian-sm8750-7.3-20261210/`（`Source: linux-7.3-sm8750` + `config/sm8750.config` 660 行 + **11 枚 quilt patch**，硬判据 = 非 debian 路径 0 差异，L0 独立复跑）= `reports/mobian-7.3-quilt-pack-r73-20261210.md`。
> ③ **「Pipeline #1161145 failed」= 陈旧件**（旧 sha `ba689419f4` 的 commit-log 小写问题，r70 已修）；当前 MR 头管线 `1161994` = 18 success / 0 failed / 2 manual；`abi-compliance-checker` **不阻塞合并**（近 5 个已合 MR 管线全是 `manual`）⇒ **不 play**。
> ④ **T114 上游成品包备好（零外发）**：补丁 +91/−3 + issue 27 行 + MR 28 行 + `SEND-PLAN.md`；L0 复核 = 被改文件与 `v0.59.0` 逐字节相同、`#409`/`#430` 真实同题、三态 MR 无同修法、失败来自环境 wlroots 头（阴性对照）= `reports/phoc-t114-upstream-r73-20261210.md`；**等 H25 一句放行**。
> ⑤ **通信**：无新的我方线程来信；12-10 只 1 封实发（B14 `01:14:13Z`）；逐日频门 12-11…12-21 **除 12-15 外全 rc=0**（12-15 假红 = `send-rate.py --date` 不移动节奏层 `now`，见 `scripts/send-rate.py:721`）；aw88461 整包只差 `BASELINE.tsv` + `SEND.sh` + 放行（新台账 `B22` / 人工门 **H35**）。
> ⑥ **T120 局部修**：展开态 `drag_mode=NONE` 降级删掉（**+5/−7**，718/718 PASS，**未部署**）；「放宽折叠态 15 px 把手」经几何复算判无效（surface 只有 15 px 在屏）；顶栏抽屉/Esc/Alt+F4 仍未修 = `reports/phosh-t120-drag-r73-20261210.md`。
> ⑦ 收口：`check-doctor` **FAIL=0**；**零外发 / 零推仓 / 零设备写入**；本轮新坑 = `send-rate --date` 语义、salsa `v7.3.8` 不存在（只有 `upstream/7.3.8`）、共享 phosh 树被并发还原、chroot 编译错误被 `tail -20` 吃掉。

> **★ 2026-12-10 11:2x CST（第七十二轮收口；过程 = `TASKS/sessions/2026-12-10-第七十二轮.md`，一页 = `reports/round-72-summary-20261210.md`）**：
> ① **常驻真机 UX 抽检（D26）**：`TASKS/UX-FIELD.md`（情景矩阵 + 判据清单）+ `scripts/ux-probe.sh`（13 条机检、三态、`--selftest`）+ user 级 systemd timer `elden-ux-probe.timer`（6 h，active）；台账条目 = T114–T122。
> ② **本机 UX 修复**：T114 = phoc tap 判定（`im_activate` 移到 touch-up，位移 ≤10 px 且 ≤400 ms，`/usr/bin/phoc` = `345d1e64…`；上游化草案 `patches/upstream/phoc-osk-activate-intent-20261210/`）；T116/T117 = stevia 中文候选空格 + word 补全门控（`733828df…`）；T119 = 删未受 dpkg 管理的 `bettbox.desktop`；T121 = 电源键/旋转（用户验收通过）；T123 = 会话重拉真因 `gnome-session-init-worker` 撞 `TransactionIsDestructive`（`PITFALLS #889`）。
> ③ **T115（外接键盘 Alt+Tab）**：二阶缺陷已上机（`phosh_overview_focus_active_activity()` + `home.c` 改 `focus_app_switcher`），并重打成 **`phosh/phosh-common 0.59.0-1+b1+elden2`** 成对安装 ⇒ `dpkg -V` 六件空输出、会话未重启（`reports/phosh-repack-deb-r72-20261210.md`）；剩余 = MRU 循环键位（方案 `reports/phosh-alt-tab-r72-20261210.md` §5）。
> ④ **aw88461（G-E1）**：Marco Giunta 三封评审 11 组逐条判词（两条真 bug 成立、binding 四条成立、可读性整批成立；DAPM-vs-work-item 需上机、地址白名单无出处直接删）⇒ **10 枚增量补丁 + 3 封回信草稿**在 `patches/upstream/aw88461-followup-20261210/`（checkpatch 10/10 0E/0W、`W=1` 编译 0 告警、`dt_binding_check` rc=0、`dt-validate` 4→0、msg-style 全 GREEN），**零外发**（`reports/aw88461-marco-triage-r72-20261210.md`）。
> ⑤ **T124（GPU 挂死）**：事故内核 7.3.1（`a6xx_gmu_set_oob` 超时 → hangcheck → GPU reset，offending = phoc）；7.3.6 上 4 种压力 ~7 min 未复现，但 `DSI-1 atomic commit EBUSY` 90 s 内 7 次可复现（`reports/t124-gpu-hang-repro-r72-20261210.md`）。
> ⑥ 读数：`check-doctor` **FAIL=0 / WARN=24**（逐条归类见 §「本轮收尾」）；人工门 = H33（T114 三分钟验收）、H34（T115 外接键盘 Alt+Tab）。

> **★ 2026-12-09 21:2x CST（第七十一轮；派单 = `.pi/plans/2026-12-09-第七十一轮/PLAN.md`，gate `--lane a..e` 全绿 13/8/9/6/11）**：
> ① **ATL（lane a）**：`FragmentTransaction.commit()` 同步派发 fragment 生命周期是 flower_finder `Restarter` 的真因 ⇒ 交还宿主 Activity 派发后 `5-window/ran_ok`（零回归）；
> 安卓版 **PiliNara** 两档判词（arm64 APK 在 x86_64 宿主 = ABI 面墙；x86_64 变体卡 ATL api-impl 缺类，未到 Impeller）；
> **limbus 用 ATL 替代 droidloom = 不能**（ABI/形态/密文判定体三重独立否决）。
> ② **Turnip（lane b）**：上游 `main` 已收 DRM `0xffff44050001`（`2061a5ee`，2026-08-19）⇒ 上游不必再投；`26.2` 分支仍缺 ⇒ 本机 Debian 26.2 线继续自维护，撤销触发 = 发行版件跨 26.3。
> ③ **审阅者矩阵（lane c）**：7 人风格/格式偏好矩阵落盘（每条带 MID/note 指针），2 封草稿风格门 GREEN、零实发；Konrad 那封收尾 ack 判「不回」。
> ④ **自动旋转（lane e/e2/e3/e4）**：根因 = 12-02 forky 刷新把 `phosh 0.59.0-elden1` 降级成原生件（reclaim 补丁丢失）；已用 sysroot 51.0 重编 ABI21 件 `0.59.0-1+b1+elden1` 装回并 hold，
> `restart greetd` 后 **phosh 启动 1 s 即 ClaimAccelerometer**，用户实测**自动旋转已生效**；遗留仅属性面 `AccelerometerOrientation=undefined`（不影响功能）。
> ⑤ **门禁教训（本轮自查）**：`gate.sh` 原用 `grep 'FAIL=0'` 判定 doctor 汇总，被各门 selftest 字串骗成假绿 ⇒ 改为行首锚定最终汇总 + `verdict.txt` 用 `-s`，并对其余「子串可满足」判据逐条收紧+阴性对照（`reports/r71-review-20261209.md`）。
> ⑥ 读数：`check-doctor` **FAIL=0 / WARN=20**、四条 lane 门禁复跑全绿、零外发；H31（旋转物理验收）已完成，H30（#343 回 @agx）**放行已给但 API 被反垃圾挡 ⇒ 待浏览器粘贴**（`out/gitlab-20261209-r71/BLOCKED.md`）。


> **★ 2026-12-09 18:2x CST（第七十轮；派单 = `.pi/plans/2026-12-09-第七十轮/PLAN.md`，gate `--lane a/e` 全绿）**：
> ① **a T113 收口（真读数，非 SKIP）**：给 cell 一条受控出网通路 ⇒ `cell → droidguard.googleapis.com:443` **通**（阴性对照直连 8 s Timeout/0 B；阳性 TLS 1.3、`PEER-CN=upload.video.google.com`），
> SPIC 回 **`deviceRecognitionVerdict: []`**（`MEETS_*`=0、`NO_INTEGRITY`；logcat `requestIntegrityToken() finished`，r69b 是 `-17` 超时）⇒ **阻断②（环境性）打掉，阻断①（无 TEE 证明锚）结构性不变**（有读数、仍进不了 DEVICE 档）；
> 通路形态 = cell netns `OUTPUT nat` → cell 内 mihomo（redir + fake-ip DNS + `MATCH,ws`）→ 工作站 mixed 17890；**否决**原建议的宿主 `prerouting`（supervisor input 链 drop iif=dlh1001 + 本内核无 `nft_redir`）；
> 工具 `scripts/cell-egress-proxy.sh`（apply/revert/check/--selftest）；回滚核实 = `net-selfheal --check` rc=0 / release 61 / 包数 139 / gms 0 / nft 6 原表 / `/data/local/tmp/mihomo-t113` 已删。
> ② **e Krzysztof 线程**：他 2026-12-09T08:04:03Z 那封是**回 v4**（MID `<20261209-manipulative-cinnamon-lizard-0afd8c@quoll>`；贴文里的 12-07 13:22 是引用的我方 v4 时间）；
> v5 已把他 12-05 三条（build 命令行 / 无关 schema 段 / fallback 论证）全部关掉（`msg-style` GREEN、`grep dt_binding_check|make` = 0）；**回信定 12-10**（approved，指纹 `234879aa…d155`，频门八键 clear）。
> ③ **H19 已裁 = A（fallback pair + `firmware-name` 两项）**；AI 披露已进 v5 补丁 `---` 撕线之下（sha `cd8f43f1…890d` → `389cb8f9…1080`，`BASELINE.tsv` 同步，门全绿）；**「不另发答 Krzysztof 的回信」旧口径作废**。
> ④ **phosh !2018 CI 已修绿**：唯一失败项 = `commit-log-check`，根因 = MR 头 commit subject `rotation-manager: add …` 违反 `.gitlab-ci/commit-rules.yml` 的 `^[^:]+: [a-z]`（描述须大写）⇒ 改 `Add` 后 force-push（`ba689419` → `aed8d78`），pipeline **1161994 = 18 success / 0 failed / 2 manual**。
> ⑤ **仓库整理域（L1 自派 4 叶）**：死链 8 处已修、死脚本 30 个登记、移件 12 件入 `.pi/trash`；编译 lane 实测 **`out/boot-elden.img` 实为 lts72-dsc 实验内核**（在机 vk200 本身三列对齐 PASS）、现役脚本 7 处过时构建命令（如 `deploy-v4l2loopback.sh:64` 的 `-j26`）⇒ 处置并入 `TASKS/`。
> ⑥ **读数**：`gate.sh --lane a` = 11 PASS / 0 FAIL；`--lane e` = 6 PASS / 0 FAIL；零外发（12-09 仍 2 封）。
> **设备现态（2026-12-09 18:1x 复核：L0 锁内只读）**：在机 **vk200**（`7.3.6-debug-vk189-suspend-ga6726a2def8f`），cell `u1001` running / `Android is ready` / **release 61** / 包数 **139** / gms 0。细节与沿革只读 `DEVICE/README.md` §1.1。

> **★ 2026-12-09 13:4x CST（第六十九轮 = 零实发；6 lane 全收；账 = `TASKS/sessions/2026-12-09-第六十九轮.md`，一页读数 = `reports/round-69-summary-20261209.md`）**：
> ① **a ATL 缺口收口**：`AndroidComposeView.setTransitionGroup(Z)V` 判层 = `api-impl` 的 `ViewGroup` 桩缺 setter（不是缺系统服务）⇒ 已实现，
> spic `java_class/SIGABRT` → **`5-window/ran_ok`**，覆盖面 **11/16 → 12/16**（阴性对照只差 jar 仍 `java_class`）；`Restarter` 判「非单签名可收口」只出判词。
> ② **b phosh/phoc**：`!2018` 无新评审 ⇒ 未改版（pipeline `1161145` = `manual/Blocked`）；T28 断点落到函数+行号
> （`input-popup.c:83`，早退 `:90/:95/:102` + `relay.c:231` 门A）⇒ 已给一条可上机区分实验；`!2013` 已 closed、`phoc#125` 指向 `phoc!829`（→ HUMAN）。
> ③ **c droidloom**：上游零推进（仍 `0.1.0-63`、`origin/main` 距离 0、`#106` 零回复）；T110 台账 retire 0 / keep 7 / unknown 0；
> 新增判据脚本 `scripts/droidloom-rotation-check.sh`（`--selftest` PASS=12 FAIL=0，含造坏与容差两侧）。
> ④ **d limbus 反作弊裁决**：**推荐放弃在 droidloom 上过关**、明确不做「重建 image identity/props 面」，四条路线各带推翻条件；
> 新证 = PI 客户端 94 类/225 方法引用全在 `classes2.dex` 且调用点在 `firebase/auth/internal/{zzb,zze}`（**PI 属 Firebase Auth，不是 AppSealing**）、
> `.so` 明文 PI/SafetyNet/Widevine **0** 命中。
> ⑤ **e 设备（零写盘）**：**T73 在 release 61 不复现** —— 旋转每步触发 `xdg_toplevel.configure`（12-04 期 = 0）、`mBounds` `1902×2898 ↔ 3039×1761`、
> 两向截图无拉伸、90→normal→90 逐项一致；完整性面判否：**GMS 包 0/139**、`media.drm` 服务不存在、DRM 仅 `clearkey`。
> ⑥ **f D10**：零实发（`send-log` 12-09 仍 2 条）；窗内增量 4 封全不需行动；bot-review 未处理 **High 0**；B14 三闸全绿 ⇒ **2026-12-10T00:10Z 可发**。
> ⑦ **工具面**：新 `PITFALLS #879`（`send-rate` 重复 `--cc` 只取最后一个 ⇒ 频门假绿）、**#880**（门禁引号包 glob + 族通配串 lane ⇒ 判据假红）、
> **#881**（子代理后台 `nohup` 占设备锁，失败后留 2 小时空锁）；`#866` 出口口径补正（GitLab 只有列表端点可读）。
> **设备现态（2026-12-09 13:0x 复核：lane e 收尾读数）**：在机 **vk200**（`7.3.6-debug-vk189-suspend-ga6726a2def8f`），`slot _b` Active=1/Successful=1，
> `systemctl --failed` 空、设备锁 free。细节与沿革只读 `DEVICE/README.md` §1.1。
> **★ 2026-12-09 12:1x CST（第六十八轮 = 零实发；3 lane 全收；账 = `TASKS/sessions/2026-12-09-第六十八轮.md`，一页读数 = `reports/round-68-summary-20261209.md`）**：
> ① **a 外发就绪**：B14 回 Konrad（12-11）五门逐条实测 —— 频门 **rc=0**、申请单 pending（指纹 `1b002880…`，等用户 `--approve`，`HUMAN H24`）、风格门 **GREEN**、`out/mail-20261209/gate.sh` rc=0；三个统计数字（10,000 / p86 / p70.7）已指回 `corpus/`；B15（12-20）/B17（12-15）就绪 rc=0；D10：人类 11 封全无关、H22 tplg **lore 已进档**（12-16 未回再 ping）、bot-review High 0。
> ② **b ath12k-rescan 饥饿修好并上机两轮**：对照 **+248.97 s** → 修法 **+9.3 s**（同一镜像零写盘；wlan0 `UP 114.214.230.81/21`）；**实证纠偏 = drop-in 改不掉主 unit 的 `After=`** ⇒ 落件改整件 unit + `apply.sh`（`patches/local/ath12k-vht-only-20261208/systemd/`），新 `PITFALLS #878`；收尾 vk200 / slot b Active=1 Successful=1 / unit sha 复原。
> ③ **c B21 v13 投递件成件**（12-21）：`patches/upstream/elden-dts-v13-20261209/`；G1/G2/G5 绿、G3 SKIP、G4 RED 4 条 = 存量（净增 0）、阴性对照 4→11 红；preflight 内容门全绿、仅 G8 频率红（今日 4 键满，12-21 当天必须重跑）；12-21 频门 rc=0；**投前待裁 = Subject 版本号（v13 vs 1/1）**。
> ④ **本轮零实发**（`send-log` 12-09 仍 2 条：01:55 tplg / 03:23 回 Loic）；`gate.sh --all` = **PASS=38 FAIL=0 SKIP=0**。
> **设备现态（2026-12-09 12:1x 复核：`ssh elden` 只读 `uname -r` + `slot-switch.sh status`）**：在机 **vk200**（`7.3.6-debug-vk189-suspend-ga6726a2def8f`），`slot b` Active=1/Successful=1。细节与沿革只读 `DEVICE/README.md` §1.1。
> **★ 2026-12-09 11:4x CST（第六十七轮 = 用户交办「P40 先记下、其余全派」；账 = `TASKS/sessions/2026-12-09-第六十七轮.md`，一页读数 = `reports/round-67-summary-20261209.md`）**：
> ① **4 lane 全收**（`gate.sh --all` PASS=22 FAIL=0 SKIP=1）：a ath12k 判据修复 + 零写盘上机（`0002` +24/−18、checkpatch 0E/0W/0C、整核 `-vk202-ath12k` rc=0；**`mode 0x0a` 降级判据 SKIP-需 P40 窗口**）· b 外发/通信（**0 封实发**，B19 频门 rc=1）· c 板 DTS **v13 备料**（1 枚 4 行 `&iris{okay}`；G4 净增 0 诊断、阴性对照判红）· d 主机卫生（`/tmp` 实删 **1279 项 13.59 GB**，`df` avail +13.41 GiB）。
> ② **推翻 r66 归因**：`op_vif_cfg_changed(BSS_CHANGED_ASSOC)` 对非 MLD STA 不可达（`mlme.c:4456-4460`），r66 的 stop→start 是 `op_change_chanctx` 的 vdev-not-up 分支 ⇒ 0002 改成 `he_support` 显式传参 + hook 挪到 `op_bss_info_changed`；顺带定因 `ath12k-rescan` 不是失败而是 +240 s 才跑（被 `elden-sensorproxy-sync` 的 `TimeoutStartSec=240` 饿死）。
> ③ **P40 热点 = 只记账不测**（用户 2026-12-09：手机被别的项目占用）：口令明文只存主机 `~/.config/elden/p40-hotspot.psk`（0600，仓库外，gate 有「仓库零明文」判据）；`TASKS/HUMAN.md` H23 / ledger `B20` = 等用户宣布窗口。
> ④ **外发改期（逐日实测 rc=0）**：B19 → **12-10**、B14 → 12-11、B15 → **12-20**、`ping-01` 12-11 → **12-19**（7 封 ping 全保留）；另修掉 `out/mail-20261209/gate.sh` 两处**自毁判据**（D4 guard 无刷新入口 ⇒ 加 `--refresh-guard`；D5 拿草稿旧日期当判据 ⇒ 改以 CALENDAR 为准）。
> ⑤ 新增 **`PITFALLS #876`**：派单写过期代次 ⇒ 子代理仓库考古空转（lane c 第一次 22 min 零产物，已停重派）；板 DTS 代次口径校正为「v11 已归档 / 当前未投件 v12 / 下一版 v13」。
> **设备现态（2026-12-09 11:4x 复核：`ssh elden` 只读 `uname -r`）**：在机 **vk200**（`7.3.6-debug-vk189-suspend-ga6726a2def8f`），`slot b` Active=1/Successful=1。细节与沿革只读 `DEVICE/README.md` §1.1。
> **r66 及更早**：断电恢复轮（git 修复 + r65 三 lane 补齐）原文仍在下一段，只作沿革。
> **★ 2026-12-09 06:0x–06:4x CST（第六十六轮 = 断电恢复轮；账 = `TASKS/sessions/2026-12-09-断电恢复与git修复.md`）**：
> ① 开机发现仓库不可用 —— 2026-12-08 **23:29:22 非正常掉电**把 `.git/refs/heads/main` 指向 0 字节 commit、`index` cache-tree 引用缺失子树、`.pi/pending/ledger.jsonl` 尾部写进 37 字节 NUL；已全修（`git fsck` rc=0，HEAD = `7ce9ce7793`，含「树不完整」第二层损坏的修法）；**判据教训**：断电后必须 `git fsck` 全量 + `find .git/objects -size 0`，`--connectivity-only` 会漏报。
> ② 断电丢掉的三件 lane 补做完成：lane a `reports/t82-r65-20261208.md`（两枚 binding 纯上游树 apply/validate 绿）、lane d N4/N2/D10 三报告 + tplg 备料目录、lane f ath12k 补丁草案（**原判据被推翻**：`link_conf->he_support` 在 vdev_start 恒 false ⇒ 改 `BSS_CHANGED_ASSOC` 后 stop→start，checkpatch 0E0W、单对象编译 rc=0）。`gate.sh --lane all` = **FAIL=0 SKIP=0**。
> ③ **N4 tplg 已投 linux-firmware**（2026-12-09T01:55Z，1 封 `Result: 250`，MID `<20261209015542.2776979-1-…>`；形态 = git binary diff，`WHENCE` 两行 + 18236 B 载荷；判据 = 打到上游 WHENCE 快照后产物 sha256 与设备件逐字节同；`patches/upstream/linux-firmware-sm8750-tplg-20261208/SENT.md`；lore 归档待复核，12-16 未进档就 ping）。
> ④ **§62 tree-lease 迁移**：回收 **17 棵 / 18.92 GiB**（`reports/tree-lease-migration-20261209.md`），③ 22→5、① 8→7，剩余全是硬约束在用树。
> ⑤ **ath12k VHT-only A/B 第一轮**（零写盘 `fastboot boot`）：补丁能编能起、5 GHz **HE** AP 拿到 DHCP（`114.214.230.81`）；但**降级分支没触发**（关联后 stop→start 仍 `mode 0x1a`，疑内层 `cfg.assoc` 为 false）+ **P40 Pro profile PSK 错**（`WRONG_KEY`）⇒ 判据未达成，台账 `B20` + 人侧 `H23`，报告 `reports/ath12k-vht-ab-r66-20261209.md`；设备已回 `boot_b`（vk200）。
> **设备现态（2026-12-09 06:4x 复核：`ssh elden` 只读 `uname -r` 与 `systemctl --failed` 均与下句一致）**：在机 **vk200**（`uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`，`boot_b` sha `7bb214c4…2bb3bd` = `out/boot-elden-vk200.img`；`systemctl --failed` 空）。细节与沿革只读 `DEVICE/README.md` §1.1。
> **r49–r63 摘要不在本节**（已逐字下沉，见 §0 下方指针与 `TASKS/sessions/`）；本节只保证「现态一句 + 最近一轮指针」。
> **仓库重整（2026-12-08，派单 = `.pi/plans/2026-12-08-仓库重整/PLAN.md`）**：三 lane 只读盘点（管理面去重 11 行 / 门禁缺口 125 行 / 废弃隔离 66 行）→ 批次 2 执行：
> ① **不造轮子**：`.pi/agents/` 9 张零命中卡搬 `_parked/`（`subagents.agentExcludeDirs` 排除）、`.pi/missions/` 整目录退役、`CONCURRENCY.md` 收窄为项目增量、`maxSubagentDepth` 定 3。
> ② **机械化**：doctor 新增 **§50–54**（pending / close-txn / host-queue / device-job / build-slot，全带阴性控制、进 fast）；退役脚本台账 `versions/retired-scripts.tsv` 接 §4+§24；`check-doc-assets` 扩扫描面并纳入 `.pi/plans`（修掉 53 处死指针）。
> ③ **隔离**：tablet 夜间 runner 6 件 + 13 个零引用历史轮次目录进 `archive/`（带 MANIFEST/恢复方式）。
> 盘点在 `reports/reorg-{mgmt,gates,obsolete}-20261208.md`；本轮记录 `TASKS/sessions/2026-12-08-仓库重整批次2.md`。
> **批次 3（同日收口）**：① dedup 真值件 4 件落地 —— `scripts/lib-gate-report.sh`（5 种 `a_check_report` 口径）、`scripts/doc-sink-verify.py`（多重集回找，4 份薄壳+2 份退役）、`versions/mail-ledger-thresholds.tsv`+`scripts/mail-ledger-check.py`（三处轮次阈值）、`scripts/no-send-claim-check.py`（零外发事后判据），doctor **§58–60** 接线；② 40 件已封账 T##/D## 正文逐字下沉（现查 31+9，原位留指针）；③ 记录 `TASKS/sessions/2026-12-08-仓库重整批次3.md`；`gate-b3.sh` 与 `check-doctor`（全量）FAIL=0。
> **只有人能做/能放行的事 → `TASKS/HUMAN.md`**（放行 / 真手指验收 / 等外部回复三类；agent 可自推的不进该文件）。
> **第二十六轮（3 lane，父代理独立复跑 + 造坏对照）**：
> ① limbus：非属性通道收窄成 **14 行判决矩阵**（6 in-window / 7 out / 1 undecided），`reports/limbus-channels-r26-20261205.md`、`TASKS/next/T57.md`。
> ② 文档：12-05 轮次叙事逐字下沉 ⇒ INDEX 112131→79671 B、NEXT 98682→54957 B（零丢失复核），`reports/doc-trim4-20261205.md`。
> ③ ATL：音频判据常态化为矩阵列（tunnel audible RMS=4632.3）、MediaCodec 判「整块未构造」，`reports/atl-audio-matrix-r26-20261205.md`。
> ④ 发信：**频率硬门**（PITFALLS #847）三处接线；WCN7861 v3 **冻结不发**，`reports/send-rate-limit-20261205.md`。

> **最近一轮摘要（第二十五轮 2026-12-05 22:5x；更早各轮的逐字叙事在上面那行指针里）**
> ① **T108 前提被推翻并收口**：ATL 输入**没有** ABI 缺陷 —— App 只用 `AMotionEvent_*`/`AInputEvent_*` 访问器、不读结构体；「跳表只认 6..13」是索引=`type` 读错（1/2/3 = Down/Up/Move）⇒ `reports/atl-input-r25-20261205.md`、PITFALLS #844/#845/#846。
> ② **ATL 音频机判 audible**：`atl-audio-probe.sh --run tunnel --tap` = audible（RMS=4632.4，rc=0）、无 `--tap` = silent（RMS=0.0，rc=1）；sandbox 默认前缀探测 wrap + `--tap`(xdotool/XTEST) + parec 优先 + shim Enqueue 计数（self-test 14/0）。
> ③ **WCN7861 v3 备料未发**：只改 1/2 subject 加 `Bluetooth:`、cover 说明 MAINTAINERS，两枚正文与 v2 逐字节同 ⇒ `msg-style GREEN`、`SEND.sh --dry-run` 3 封；实发等 12-06 早上解禁轮（本轮零外发）。
> ④ 开放项与状态数字只在 `TASKS/NEXT.md` §4.0/§4.0a 与 `TASKS/README.md` §0，本文件不复述。

> **📚 2026-12-02 版的 §0**（原第二个 `## 0.` 块，208–356 行）已于 2026-12-05 逐字下沉 → `archive/topics/INDEX-§0-沿革-20261202.md`（第十八轮 lane b 查出「双 §0」，父代理执行）。

---

## 1. 使命与范围（3 行；目标定义只在一处）

- **机型唯一**：只研究 **TB322FC / elden / SM8750(P)**，不做别的机型移植；研究面 = 让本机在主线 Linux 上功能完整（固件/驱动为主，刷写只是手段）。
- **G1 / G2 / G3 / 拓展 / 核心原则（设备等价 / 存储 / 构建并发 / 上游发信授权）= 唯一正文在 `AGENTS.md`**（每轮自动注入，此处不复述）。
- **术语**：设备称 **U1 / U2**；备份目录 `backup/<SN>-<容量档>/`；禁用 `new-tablet` 与「两轨分机」旧口径；容量裁定见 `DEVICE/README.md` §3。

---

## 2. ★ 文档结构（文件夹＝角度；会话进度进 sessions/）

> **文档 v2（2026-10-14 起）**：每个**角度** = 一个**文件夹**，内含 `README.md`（该角度**策展 SSOT 正文**，唯一维护面）+ `sessions/`（**以会话为单位**的进度文件）。
> **会话进度文件**：命名 `YYYY-MM-DD-<主题>.md`（同日多主题加 `-2`）；文件头记 日期 / pi 会话 id / 主题 / 结论 / 证据指针 / **★SSOT 待并入**。
> **记录时的区分度**（取代自检脚本的计数/索引）：写入时就靠 文件夹(角度) + 文件名(日期+主题) + pi 会话 id 区分。
> **会话检索** = pi 原生项目会话（`.pi/sessions/*.jsonl`，项目级 `sessionDir`）：`scripts/sess.sh` / `/resume`；不手抄索引表。
> **SSOT**：数字/结论只在该角度 `README.md` 维护，其余用链接；跨会话新增先落 `sessions/`，由宿主择机并入 `README.md`。
> **阅读顺序只在一处声明**：唯一路径 = 下面「入口阶梯」（按新鲜度加权；与 `.pi/AGENT-OPS.md` §0 开工三件事是同一阶梯）。

### ★ 会话结束时写什么（唯一规则，8 条）

> 目标：**增量记录**——每次会话只新增文件，不改旧文件；状态数字只有一处出口。

1. **只写 1 个新文件**：`<角度>/sessions/YYYY-MM-DD-<主题>.md`；同一会话多主题加 `-2`。**不新建目录、不改已存在的 sessions 文件、不建索引表**。
2. **可用角度 5 个**：`TASKS/`（任务/进度/未解）、`PITFALLS/`（踩坑）、`DEVICE/`（单元/镜像状态）、`RESOURCES/`（资产/资源）、`RUNBOOK-BRINGUP/`（bringup 流程与相变记录）。
   `SESSIONS/` **冻结不写**；`HISTORY/` 由脚本生成**不手写**；`RUNBOOK-BRINGUP/` 已有正文（Phase −1…9 + `sessions/`），属可写角度。跨角度时写**主角度**一个文件，其余角度补一行指针。
3. 文件头只写 6 个字段：`日期 / pi 会话 id / 主题 / 结论 / 证据指针 / ★SSOT 待并入`。`pi 会话 id` 取 `$PI_SESSION_ID`。
4. **状态数字只改一处**：`TASKS/README.md` §0（总览）/ `TASKS/GAPS.md` §5（Q 行）。任务行状态标记在 `TASKS/G1.md`/`G2.md`（2026-11-26 拆分，README 留路由表）。其它任何地方**不写状态数字**，只写指针。
5. **会话全文不复述、不复制**——它就在 `.pi/sessions/*.jsonl`；文件里只放「结论 + 指向证据的路径/命令」。
6. **索引只放一句话主题**：`PITFALLS/README.md` 的索引行 ≤800 B，结论/命令/数字一律在正文。超长会被 `check-doctor §8` 判 FAIL。
7. **不写死计数**：任何「共 N 条 / N 个文件 / N 个提交」都必须现查（`scripts/gen-history.sh --stats`、`ls`、`check-doctor §8`）。写死必漂，且漂了没人发现。
8. **收尾判据**（`.pi/AGENT-OPS.md` §5）：产物落盘 + SSOT 同步 + `check-doctor.sh` **FAIL=0** + `git commit` + 工作区干净。


### ★ 时间序裁决（同一事实出现多个说法时的**唯一**规则）

> 目的：文档里**不准并列两说**。历史上多次出现「旧结论 + 勘误 + 再勘误」同时躺在正文里，
> 新会话无法判断哪个算数 —— 实测代价 = 每轮开工先花几十分钟考古。

1. **同一事实只允许一个「当前口径」**，写在**离它职责最近的那一份 SSOT** 里（状态 → 本文件 §0 / `TASKS`；设备事实 → `DEVICE`；经验 → `PITFALLS`；行为 → `.pi/AGENT-OPS.md`）。
2. **胜负判定 = 证据强度优先，其次日期**：会话内**实测证据（命令 + 原始输出）** > 带日期的报告（`reports/*.md`）> 文档叙述；同类证据取**日期更新**者。无日期、无证据的叙述直接输。
3. **输了的那条只有两种待遇**：① 与现状无沿革价值 → **删**（commit 信息写明「删除旧口径 + 依据」）；② 有沿革价值（曾被当真、影响过判断）→ 就地改成一行 `~~旧说法~~ **作废（YYYY-MM-DD，真因 + 指针）**`，**不得**在别处再复述一遍旧的。
4. **改口径必须同轮改完所有引用点**（grep 旧结论的关键词），并在提交信息里写「口径更正（YYYY-MM-DD）：旧 X → 新 Y（证据）」。发现新的实测证据与本文件 §0 冲突时，**先改本文件 §0 的结论与核对日期**，再改下游文档。
5. **本节自身有门**：`scripts/check-doctor.sh` §15 做两项比对（落后就 WARN、矛盾就 FAIL）：
   §0「核对日期」vs **最新会话证据日期**；以及 **§0 写的「在机 `vkNN`」必须出现在 `DEVICE` §1.1 首条**
   （§1.1 只允许一个 `★★` 权威行 —— 2026-11-14 之前那里同时挂着 vk190/vk191 两套说法，就是本节的实测代价反例）。

### ★ 入口阶梯（**唯一**路径；数字越小越权威，冲突时上位胜 —— 这就是时间序权重）

| # | 读什么 | 为什么它在这个位置 |
|---|---|---|
| 0 | 本文件 **§0 现在一页**（做到哪 / 卡什么 / 下一步） | 最新会话证据的摘要，标题带核对日期 |
| 1 | **`scripts/recent-sessions.sh 3`** + `*/sessions/` 最新 2 篇的「结论 / ★SSOT 待并入」 | **比任何 README 新**：本轮及上两轮的实测结论 |
| 2 | **`.pi/AGENT-OPS.md` §0**（开工三件事）→ §1–§5 | 行为唯一入口；§0 直接要求先做第 1 行 |
| 3 | **`PITFALLS/README.md` §0**（零号纪律）+ 索引 | 动手前必查的既有结论 |
| 4 | **`TASKS/README.md`**（索引：§0 数字 + 章节路由）→ `TASKS/{G1,G2,NEXT,GAPS,ANDROID-COMPAT,UPSTREAM}.md` | 状态数字与台账的唯一出处；§1–§7 正文在章文件，`§N` 旧写法按 README 路由表解析（2026-11-26 拆分） |
| 5 | `DEVICE` §1.1（在机）/ `RESOURCES` §3（资产）/ `RUNBOOK-BRINGUP`（步骤） | 按需展开 |
| 5b | **`RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md`**（＋`scripts/linux-state-audit.sh`） | **设备状态被改后重建 Linux 的唯一入口**：8 项清单 / S0–S9 步骤 / 卡 BL 误判防护 / 反向回 Android |
| 5b2 | **`RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md`**（＋`scripts/deploy-desktop-shell.sh`） | **EDL/fastboot → 可用桌面的端到端链路（2026-11-19 实测）**：S1–S12 每步命令/判据/失败形态/回退 + 一页速查 + 溯源表 |
| 5c | **`RUNBOOK-BRINGUP/GPT-MINIMAL-DESIGN.md`**（＋`scripts/gpt-minimal-build.py`） | **分区表如何简化 + 最小 Debian 刷机件清单**（LUN0 18→10 项、单 `linux` 472 GiB）；与 5b 是同一目标的两层 |
| 6 | `reports/*.md`（按日期）→ `archive/` · `SESSIONS/` · `PROGRESS.md` · `HISTORY/` | **只作沿革与证据，不得当「当前结论」引用** |

> `reports/` 内部查全用 **`reports/README.md`**（机器生成目录，`scripts/reports-index.py` 产；`--check` 过期即 rc=1。**篇数不写死**：现查 `ls reports/*.md | wc -l`）。
> 它**不是入口**，不承载结论，只解决「reports 里到底有什么、哪篇没人引用」——2026-11-15 实测有 135 个报告/台账文件名全仓只出现 1 次（**快照，已过时；现数以本文件顶部报告总数与 `scripts/reports-index.py` 重跑为准**）。

> **权重规则（硬）**：第 1 行（最近会话）与第 4–6 行冲突时，**先按会话读**，并在**同一提交**内把下行文档改成一致；
> 不允许「两边都写着，读者自己判」。`README.md` / `PROGRESS.md` 是**公开门面**，agent 默认不读（不占入口位）。

### ★ 根目录四文件的职责边界（单一事实源；2026-10-15 收敛）

> 收敛前：机型规格出现 4 处、G1–G3 目标在 4 个文件各复述一遍 ⇒ 必然漂移（实测 `README.md`
> 的机型表与 `AGENTS.md` 重复、目标段与 `INDEX.md` §1 重复）。现按「一条事实只有一个正文位置」
> 收敛如下，**其余位置一律只给链接**：

| 文件 | 唯一职责（正文位置） | 不得复述 |
|---|---|---|
| **`AGENTS.md`** | **项目身份**：机型唯一性、G1–G3 目标定义与优先级、核心原则（设备等价/存储/SSOT） | 不写进度数字 |
| **`INDEX.md`**（本文件） | **路由**：入口阶梯（含时间序权重）、文件夹地图与 SSOT 口径、§0 现状摘要、快速命令 | 不写状态数字（指向 `TASKS` §0）、不复述目标（指向 `AGENTS`） |
| **`README.md`** | **公开门面**：面向 GitHub 读者的定位、免责/许可、快速开始 | 机型表/目标只留速查副本 + 指向 `DEVICE`/`AGENTS` |
| **`PROGRESS.md`** | **公开时间线**：诚实进度叙事（含被推翻的结论） | 不写权威台账（指向 `TASKS`） |

细节（机型规格、分区、单元台账）以 `DEVICE/README.md` 为准；状态数字以 `TASKS/README.md` §0 为准。

### 规范入口（agent 行为唯一入口）

| 入口 | 文件（权威） | 装什么 |
|---|---|---|
| **行为/规范** | **`.pi/AGENT-OPS.md`** | agent **自主优先**、物理干预边界、设备安全纪律、研发纪律、文档写入权限、汇报/时间盒；并发细则见 `.pi/CONCURRENCY.md`，三层编排见 `.pi/ORCHESTRATION.md` |

> 项目描述（机型/目标/设备等价）在 `AGENTS.md`；各角度 `README.md` 不再复述规范与经验。
> （原「1 分钟版」三步已于 2026-11-14 并入上方「入口阶梯」第 0/2/3 行，不再单列。）

### 角度文件夹（`README.md` = 权威正文；子目录 = 以会话/单元为单位的记录）

| 角度 | 文件夹 | 装什么 |
|---|---|---|
| **设备状态 + 设备描述** | **`DEVICE/`** | 机型规格、固件清单与通路、驱动矩阵、单元台账 U1/U2、状态→任务分派、GPT 参数、**§3 Linux 容量策略**、**`CAPABILITIES.md` = 硬件能力集合五桶表（缺什么/为什么/下一步）** |
| **任务 / 进度 / 未解 / 方案** | **`TASKS/`** | **唯一任务台账 + 进度权威**（§0）；G1/C/A 任务（§1–4）；**§5 查漏补缺（GAPS，Q 编号以表内为准）**；**§6 G2 安卓兼容方案**；**§7 上游化（M 系列，以 §7 为准）** |
| **资源 / 资产 / 会话** | **`RESOURCES/`** | §1 外部参考 · §2 本地资源 · **§3 文件与资产台账（git 边界/可清理）** · §4 会话检索（pi 原生） |
| **上机手册** | **`RUNBOOK-BRINGUP/`** | 任一单元从原厂状态做到 b 槽直启 + 持久根的 Phase −1…9 |
| **开发经验 / 踩坑** | **`PITFALLS/`** | **开发经验唯一入口**：`README.md` = §0 零号纪律 + 索引表（条数以该表实际行数为准，勿在此写死）；正文在 `sessions/NN-*.md`（含 **§15 过时/废弃登记**） |
| **会话档案（逐会话）** | **`SESSIONS/`** | ⚠ **已冻结的历史快照（2026-10-15 起不再增补）**：`README.md` = 索引表/统计/内核时间线 + `sessions/YYYY-MM-DD-<名称>.md`。**新会话一律不进本目录**；会话身份与全文检索 = pi 原生会话（`scripts/sess.sh` / `/resume`）。此处保留仅为档案 + `check-sessions.sh` 校验基准 |
| **git 提交史（逐提交）** | **`HISTORY/`** | 提交视角权威：`README.md` = 规范/查询入口（**不写死数字**）+ `days/YYYY-MM-DD.md`（机械生成）。统计现查 `scripts/gen-history.sh --stats` |

### 顶层布局（5 区 + AI 大脑；**逐项 = 机器表**）

> **机器真源 = `versions/layout.tsv`**（人读 `scripts/check-layout.sh --list`），门 = `check-layout.sh`（`check-doctor.sh` §14：
> **每条路径必须在本节出现且磁盘存在**）。规则：**根目录新增条目先登记 `versions/layout.tsv`**，未登记即 FAIL。
> 本节只回答「这个目录能不能删、要不要入库」的**分区级**口径；逐条职责/删除风险读 `RESOURCES/README.md` §3。

| 区 | 顶层条目（与 `layout.tsv` 同源） | 版本控制 |
|---|---|---|
| 入口 | `AGENTS.md` `INDEX.md` `README.md` `PROGRESS.md` `LICENSE` `REPOS.md` | track |
| 角度文档 | `DEVICE/` `TASKS/` `RESOURCES/` `RUNBOOK-BRINGUP/` `PITFALLS/` `SESSIONS/` `HISTORY/` `archive/` | track |
| 源码/补丁/工具 | `scripts/` `tools/` `patches/` `patches-userland/` `reference/` `versions/` `packaging/` `initramfs/` `rootfs/` `probes/` `net/` `waydroid-ota/` `restore-259/` `cycle.sh` `elden-net.sh` `.githooks/` `.gitignore` | track |
| 证据/备份 | `reports/`（md 入库，大件 ignore）· `backup/`（**不可再生**：删前必须云盘或 bundle 兜底）· `assets/`（原厂安卓资产提取树，2026-11-19 起；专有、仅本机用、不入库，脚本可重建） | track / ignore |
| 工作区（**可再生成**） | `out/` `logs/` `runs/` `bootslot-b/` `env-pass/` `dl-cam/` `wt/` + 软链 `linux` | ignore（`runs/` = lane 实跑回执工作区，2026-11-20 起） |
| **缓存（可再生 / 同机可共享；物理在 `~/elden-cache/`）** | `build/`（36 G 内核树）· `geekidos-linux/`（6.4 G 上游克隆）· `Y700-elden-linux/`（28 M 旧克隆）· `external/`（895 M 第三方工作区）· `dl-cam/`（630 M 相机交叉编译，仓库内只留 231 纳管源件 + 12 软链） | ignore（**台账 = `versions/cache-ledger.tsv`**：逐条「能不能删 / 能不能共享 / 怎么重建」；门 = `scripts/cache-audit.sh --check`） |
| ↳ **现状（2026-11-26）** | ① 11-19 清理掉的内核树与上游克隆已于 11-21 恢复（恢复配方见 `versions/layout.tsv` 表头）；② **11-26 缓存搬家**：上表五个缓存目录物理移到 `~/elden-cache/`，仓库只留软链 ⇒ 仓库目录 123 G → **80 G**；逐条判读 = `versions/cache-ledger.tsv` | — |
| AI 大脑 | `.pi/`（规范/并发/编排/技能/记忆/会话；分工见 `.pi/README.md`） | track |


### 证据层（`archive/`，追加为主）

> 专题档案＝**过程证据**；结论一律以领域层为准，archive 不得被引用为「当前结论」。
> **追加为主**；允许为更正错误 / 回填结果做带日期的最小修订（不改写既有结论口径，权威恒在领域层）。

### 机器可查（无 SQLite，无生成物）

> **项目资产归属（2026-11-02）**：记忆/技能/会话全在仓库内——`.pi/memory/`（记忆 SSOT，`~/.pi/agent/projects-memory/y700-elden` 只是软链，自检 `scripts/check-project-memory.sh`）、
> `.pi/skills/`（项目技能，Pi 按工作目录叠加加载）、`.pi/sessions/`（会话轨迹，ignore）。lane 工作树在 `../wt/`、外部工作区在 `../external/`（均 ignore，`scripts/lane.sh` 默认 `WT_ROOT=<repo>/wt`）。

- 文本搜索：`rg` / `grep`（`PITFALLS/README.md` 找踩坑、`RESOURCES/README.md` 找资源、`TASKS/README.md` 找任务）。
- 会话回忆：pi 原生会话选择器（`/resume`）/ `scripts/sess.sh`；**逐会话快照** `SESSIONS/`、**逐提交史** `HISTORY/`（`scripts/gen-sessions.py` / `gen-history.sh` 再生）。
- 机器账自检：`scripts/check-doctor.sh`（退场入口 / vk 版本账 §5+§5d / manifest §5e / **§5f ABI 敏感项一致性（`.config`↔模块树）** / 静态卫生 /
  **§7 入口文档完整性（围栏·截断·证据指针泄漏）** / **§8 索引↔磁盘对账（编号撞车·索引行超长）** /
  **§9 SESSIONS 快照** / **§10 HISTORY 对账** / **§11 提交钩子生效性** / **§14 顶层布局注册表** /
  **§15 时间序健康（§0 核对日期 vs 最新会话证据；见 §2「时间序裁决」）**）。
  顶层布局真源 = **`versions/layout.tsv`**（项数现查 `scripts/check-layout.sh --list | wc -l`；5 区：入口/文档 · 源码/补丁 · 证据/备份 · 工作区 · 缓存（`~/elden-cache/`，台账 `versions/cache-ledger.tsv`）；人读面 = 本节「顶层布局」表，门 = `scripts/check-layout.sh`）。
  **入库前门已接线**（`core.hooksPath=.githooks`）：`pre-commit` 跑 `--staged-fast`（§7/§8/§9/§10/§11/§13/§14，实测亚秒级（量级见 `reports/script-audit-20261105.md`）；§12 内核 config 门不在这一档）。
  全量 `scripts/check-doctor.sh` 现为**并发子门**（`scripts/doctor/`），稳态 **~1.4 s**（旧版单体串行 12.5 s）；口径与实测见 `reports/script-audit-20261105.md`。
  > 2026-11-27 复测现值：30 子门规模下旧数已失效；同日门禁改造后争用口径（同机另有 lane）full **14.5 s**（load1=35）／`--staged-fast` **3.0 s**；idle: not-measured。逐子门秒数 + 软阈值 WARN（fast>5 s/full>10 s）已打进 doctor 输出与 `--json`（`secs`/`total`）。
- **打包前门**：`scripts/assert-kernel-sane.sh`（config 锚点 / System.map 符号 / UTS 对齐 / 非陈旧 / **§1b ABI 敏感项**，后者调 `scripts/check-abi-config.sh` 比对 SSOT config 的 27 项）。
- 版本对账：**`versions/vk-kernel-identity.tsv`**（构建号 ↔ 内核二进制 ↔ 源提交，含每个镜像的失真标记）。
  它是本目录**唯一入 git 的派生表**（破例理由：兼作版本欠账账本）；由 `scripts/vk-identity.py` 重生成，
  `check-doctor` §5d 强新鲜度（过期即 FAIL）。“vkN 是什么”的口径见 `PITFALLS` #135。

---

## 3. 去哪读（**细节指针**；本节不写状态、不写结论）

> 本文件 §0 = 唯一状态入口；数字 = `TASKS/README.md` §0；设备/镜像 = `DEVICE/README.md` §1.1/§2.2。
> 本节只回答「某个细节去哪找」，不重复任何结论。

| 要查什么 | 去哪 |
|---|---|
| 任务台账 / 未解（Q 表）/ 待办 / 上游化（M 系列） | `TASKS/README.md`（§0 + 路由表）→ `TASKS/G1.md`、`G2.md`、`NEXT.md`(§4)、`GAPS.md`(§5)、`UPSTREAM.md`(§7)、`ANDROID-COMPAT.md`(§6) |
| 上游投递现状（当前一页） | `reports/upstream-status-20261125.md` |
| 在机内核 / 槽位 / 单元台账 / 存储策略 | `DEVICE/README.md` §1.1 / §2.2 / §3 |
| 动手前的坑 | `PITFALLS/README.md` §0 + 索引 |
| 从原厂到 b 槽直启的操作步骤 | `RUNBOOK-BRINGUP/README.md`（Phase −1…9） |
| 换机缺口 / 资产与 git 边界 | `RESOURCES/README.md` §3.5 / §3 |
| 文档去重执行账 / 审计依据 | `reports/docs-slim-20261114.md`（本轮：入口收敛二轮）、`reports/docs-slim-20261113.md`、`reports/doc-dedup-audit-20261112.md` |

**已定不做 / 搁置（勿重推）**：正文只在 `TASKS` §4「本轮不投入」+ §1 各 ID 行（`G1-26/27/28` 已出列、`G1-10` 无 NFC 硬件、
`G1-30` slim initramfs）与 `RUNBOOK` §0.5（BL 解锁已定稿关闭）；`kexec` 定位见 `TASKS` §4「迭代通道」条。
**两条不变的硬约束**（内核必须自编 / 传感器栈要 forky-sid 级 `iio-sensor-proxy`+`libssc2`）= 正文在 `DEVICE/README.md` §1.1 末条。


**保留但需知道的旧账**：换机缺口（`RESOURCES` §3.5 + `versions/migration-gaps-2026-10-17.tsv`）、
宿主 rootfs 方向（Alpine → Debian/Mobian，2026-10-26 用户定，`reports/mobian-migration-plan-20261021.md` + `TASKS` T14（T17 已随 sessions 下沉））、
单元台账（`DEVICE` §1）。
---

## 4. 快速入口命令

```bash
cd ~/y700-elden          # ★ 启动入口即此（旧 cd 包装与根目录兼容包装 build.sh/iterate.sh/pack.sh 均已移除 → PITFALLS §15.1）
# 【收尾自检】退场入口 / vk 版本账与内核身份 / manifest 完整性 / 静态卫生（全绿再收工）
scripts/check-doctor.sh
# 【版本对账】“这个 boot.img 里到底是哪个内核” / 重生成对齐表
python3 scripts/vk-identity.py --gate                    # 只看命名/溯源规则结果
python3 scripts/vk-identity.py > versions/vk-kernel-identity.tsv   # 重生成（随后连表一起提交）
# 【脚本账】全量可执行入口清单（live / hist-only / unreferenced；整理轮用，勿手改表）
python3 scripts/static-scan.py --inventory | sed '1d' > versions/scripts-inventory.tsv
# 【动手前 30 秒】引导链类问题（解锁/AVB/降级/GPT/EDL）先查本地既有结论（PITFALLS #87）
grep -rn -iE "unlock|解锁|sn\.img|rollback|testkey|073" \
  .pi/skills/*/references/*.md *.md archive/topics/*.md | grep -v '^Binary'
```

```bash
# 目标形态：b 槽直启 Linux（~5–9 s 进 Phosh），日常不需 fastboot
sudo bash elden-net.sh && ssh -o StrictHostKeyChecking=no root@192.168.7.1
# 内核迭代＝统一入口 scripts/iterate.sh（四档环，细则 RUNBOOK §迭代）
scripts/iterate.sh mod <driver-dir>              # 环0：=m 模块热载 ~30s 不重启（需先应用 fragment-modular）
#   成功判据 = build-id 匹配（脚本会自己打印 ✅/❌ 并在未确认时 rc=1；见 PITFALLS #447）
LOCALVERSION=-debug-vkNN scripts/mod-loop.sh <driver-dir> --reload <mod-name>
#   设备 UTS 与本树 KV 不一致时脚本会 REFUSING；跨 KV 只能用 --bootstrap 或 --allow-mismatch
scripts/iterate.sh kernel VERSION=vkNN           # 全量重编（零写盘快环：kexec 可用，但目标无显示/USB，见 §4「迭代通道」条）
scripts/iterate.sh kernel --flash VERSION=vkNN   # 写回 boot_b（设备写：按 .pi/AGENT-OPS.md 先备份后执行）
scripts/device-lock.sh --status                  # 谁占着设备；并发子代理写操作前必查
# ★ 绝不跑 olddefconfig（会删 CONFIG_ARCH_QCOM → 死内核，PITFALLS #162）
ssh elden-root 'sync; reboot bootloader'   # 唯一软路径进 fastboot（PITFALLS #650）
#   ⛔ 作废（2026-11-19）：`./cycle.sh --soft`（sysrq-b 暖复位，到不了 ABL）与 `eldroid-bootctl` 均不可用（PITFALLS #690）
fastboot boot bootslot-b/boot_b-minbase-labellinux-20261119.img  # 零写盘·持久变体（vk192 核/DTB/initrd + 磁盘根，cmdline LABEL=linux），功能测试用（PITFALLS #93）
#   历史：boot_b-f2fs-root.img 的 cmdline = LABEL=linux18，而 linux18 已于 2026-10-31 删除 ⇒ 该件永久起不来，勿用
fastboot boot <img>                        # 零写盘·纯RAM变体（无桌面/服务）仅内核/引导级验证；先 blank 活跃槽 dtbo 否则卡 logo（PITFALLS #1/#10）
# 新单元开工三件套（先写台账，再备份，再手术）
fastboot getvar serialno; adb shell getprop ro.boot.hwboardid   # → 写进 DEVICE/README.md §2.2
sh scripts/gpt-dump.sh                                          # 打印本单元 backup_lba（禁跨容量档复用）
# b 槽三件套备份：本 ABL **无 fastboot fetch**（实测与报错全文见 PITFALLS #290）
ssh root@192.168.7.1 'dd if=/dev/disk/by-partlabel/boot_b of=/tmp/boot_b.img'  # 再取回；或从官方线刷包解出
python3 scripts/slot-attr.py show                               # 槽位属性（在 GPT attribute，非 misc）
# 设备侧三态判据（显示问题）：NOCARD / STORM / GOOD
scripts/q28-devprobe2.sh          # 在设备上跑（SSH 读全 dmesg + 查 card0）
scripts/trial.sh                  # 一次设备实验 = 一条机器可读记录（reports/trials/，--reset 必填）
```
