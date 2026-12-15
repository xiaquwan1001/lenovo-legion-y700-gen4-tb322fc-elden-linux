> 会话进度见本目录 `sessions/`；本文件为该角度策展 SSOT。
# 任务拆解与进度（TASKS）

> 本角度文件夹的策展 SSOT（`README.md`）；`sessions/` 存以会话为单位的进度。标准见 `INDEX.md` §2。
> **本文件是唯一任务台账**：所有 ID、状态、下一步只在这里维护；专题文档只放过程与证据。
> 纪律：worker 只报「命令 + 原始日志」，编排者**独立复跑**；每步留回退；设备锁串行、主机侧并行。

---

## 0. 进度总览（数字）

| 目标 | 已完成 | 进行中 | 未开始 | 完成度 |
|---|---|---|---|---|
| **G1** 完整 Linux + 上游化 | **🔒 需求期封账 36/38（历史快照，2026-12-08 定格）** | — | — | **36/38**（封账快照，口径见下注） |
| **G1 阻塞项速览**（**本行只列 ID**；状态/样本数/口径唯一权威 = §5 的 Q 行） | — | 🟢 **Q28/Q32 已结项 =「已规避」**（2026-10-24，用户裁决不补样本）；⛔ **Q24 已关闭**（2026-10-24，根因已指名） | — | — |
| **G2** 安卓容器（可用性 + 风控/完整性等级） | **🔒 需求期封账 10/13（历史快照，2026-12-08 定格）** | — | — | **10/13**（封账快照，口径见下注） |
| **G3** x86 模拟（Steam 载体） | 2（①**Alpine 期** Box64+Wine PoC（2026-10-02，宿主 musl 1.2.6，环境已从设备清除、Debian 根未复现）；②**Debian sid 期**官方 ARM64 原生 Steam 起到登录界面（2026-10-28，**3 轮运行** `WaitingForCredentials` 全过 = **已证**，**窗口截图 = 未证实**，**客户端已从设备删除 = 现不可复现**），证据 `reports/g3-steam-20261028.md` + 审计 `reports/g3-claim-audit-20261129.md`） | 1（x86 游戏端到端：FEX/box64 层待接，与「起客户端」已解耦；前提 = 先重建环境） | Steam 游戏端到端（图形/音频/性能） | PoC ✅（历史 / 环境失效）/ Steam 登录界面 ✅ **日志级已证**（截图未证实、现不可复现） |
| **拓展** UEFI 间接引导 · Gunyah VM | 1（UEFI **两种形态都通**（2026-11-10 深夜，真根因 = `dtbo_a`，`reports/uefi-dtbo-a-rootcause-20261110.md`）；Gunyah =「有条件重启」不等已结项，`reports/gunyah-restart-assessment-20261111.md`） | 0（UEFI 剩余仅菜单交互目视 + `boot_a` 冷起回归，非阻塞） | 0 | ⬜ 非主线 |
| 运维/资产 | **在机状态与资产快照一律只读 `DEVICE/README.md` §1.1 / `RESOURCES/README.md` §3（本行不再记快照与 sha）**；**验证面口径（2026-11-19，行数已按 2026-12-08 r63 门读数订正）**：`build/` 内核树与 `geekidos-linux/` 已被清理 ⇒ §5d 内核身份表 23 行「暂不可核」（身份表 158 行，另 31 项已登记例外；r63 现查 = `reports/gate-health-r63-20261208.md` L34；登记 `versions/kernel-src-archive.tsv`、恢复命令见 `versions/layout.tsv` 注释），影响与处置 = `reports/disk-cleanup-20261119-validation-impact.md` | — | — | — |

> **封账口径（2026-12-08）**：§1/§2 数字 = **需求期封账快照**，不再随行内标记更新（「改数字只改行内标记」纪律封账后不再适用）；明细/证据在 `TASKS/G1.md` / `TASKS/G2.md`，未完成项清点见 `reports/paradigm-migration-inventory-20261208.md`，现役上游化台账只读 §7。现状：**G1 36/38**、**G2 10/13**（`check-progress-counts.sh --selftest` 断言此快照）。

---

## 章节路由（§N → 文件；2026-11-26 拆分，正文逐字节原样搬运）

> **本文件 = 任务台账的唯一索引**：§0 状态数字 + 本路由表 + 维护纪律；**正文在下列章节文件**。
> 仓库里历史写法 `TASKS/README.md §7` / `§4` / `§5`（INDEX/AGENT-OPS/PITFALLS/报告里很多）一律按本表解析，
> **不改写历史文档**；要改任务内容就去对应章节文件。

| 原节 | 文件 | 内容 | 章节标题（逐字保留，机器解析依赖） |
|---|---|---|---|
| §1 | `TASKS/G1.md` | G1 任务分解（Linux 功能完整 + 原厂固件；34 KB） | `## 1. G1 任务分解…` |
| §2 · §3 | `TASKS/G2.md` | G2 任务分解 + 已作废/合并的旧任务线（23 KB） | `## 2. G2 任务分解…` |
| §4 | `TASKS/NEXT.md` + `TASKS/dim/` + `TASKS/next/` | 下一步与「维度总表」短表（体积现查 `wc -c TASKS/NEXT.md`）；24 个维度的现状/开放项/需设备/指针在 `TASKS/dim/D##.md`（拆分前原行逐字，索引 `TASKS/dim/README.md`）；§4.0a 开放项原行逐字在 `TASKS/next/T##.md`（索引 `TASKS/next/README.md`），已收口行在 `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` | `## 4. 下一步…` |
| §5 | `TASKS/GAPS.md` | 查漏补缺（GAPS / Q 表；32 KB） | `## 5. 查漏补缺…` |
| §6 | `TASKS/ANDROID-COMPAT.md` | G2 安卓兼容方案（ANDROID-COMPAT；14 KB） | `## 6. G2 安卓兼容方案…` |
| §7 | `TASKS/UPSTREAM.md` | 上游化任务（M 系列台账；26 KB） | `## 7. 上游化任务…` |

**机器消费入口（别手数）**：`scripts/check-progress-counts.sh` 读 `TASKS/G1.md` + `TASKS/G2.md` 的行内标记现算
⇒ `scripts/doctor/s16-tasks-counts.py` 与本文件 §0 手写数字比对；`scripts/check-doc-assets.sh` 默认扫描本文件 + 6 章 + `TASKS/dim/*.md`；
`scripts/doctor/s07-08-docs.py` 的入口/表格门同样覆盖 6 章。

## 维护纪律（拆分后不变）

- **状态数字只在本文件 §0**：改完成度 = 改章节文件里的行内 emoji 标记，再跑 `check-progress-counts.sh`（`--selftest` 断言封账快照 36/38、10/13）；手改 §0 数字必被 s16 判红。**G1/G2 已于 2026-12-08 需求期封账（见 §0 封账口径），本条对其不再适用**。
- **章节标题行必须逐字保留**（`## 1. G1` … `## 7. 上游化`）：计数门按前缀匹配，改标题即 `FAIL: 找不到章节标题`。
- **新增任务行写进对应章节文件**，不要往本文件塞正文（本文件目标 < 20 KB）。
- 拆分沿革与验收 = `.pi/plans/2026-11-26-TASKS拆分.md`；历史叙事继续下沉 `TASKS/sessions/`（本索引不承载过程）。

## 指针
- 第一百一十一轮（2026-12-15 晚）三 lane：**Android 启动 GPT 审计**（只读：label 近 1 月未改；大小仅 `userdata` 449.748→256.748 GiB，11-18 20:09 晚于首败；`super` 22 GiB/metadata 未变；新发现现态 LUN4 `boot_a.type==abl_a.type` ⇒ a 侧 GUID 非法，已在 r110 报告订正；下一步 N1 修 GUID 后复测）= `reports/android-gpt-audit-r111-20261215.md`、`reports/review-r111-android-20261215.md`；**Stevia MR !350 guido 评审处理**（fixes/prep/feature 三提交 `887cee2`/`0690e08`/`d9e43aa` 推 fork，派生类 `PosOskSplitWidget` + `test-osk-split-widget` 6 子测，回帖 note 2966723/4/5，CI `#1165969` success）= `reports/stevia-mr350-r111-20261215.md`、`patches-userland/stevia-split-kbd-r111-20261215/`、`reports/review-r111-stevia-20261215.md`；**Qualcomm Gjorgji 来信**（USTC INBOX seq 14094，v3 未投递、链接=RESEND v2；已回信实发 MID `<179732818987.2283109.9290228283533765433@mail.ustc.edu.cn>`，判词：streams 系列解决多 RDI 但受 v4l2 `enable_streams_api=false` 门控，v3-0002 冲突建议 hold、0001 仍独立成立）= `reports/camss-gjorgji-20261215.md`、`reports/review-r111-mail-20261215.md`；会话 = `TASKS/sessions/2026-12-15-第111轮.md`、计划 = `.pi/plans/2026-12-15-r111.md`。
- 第一百一十轮（2026-12-15 晚）三 lane：U2 安卓 a 槽启动尝试（先读历史：不重跑已排除变量；E1 零新变量失败回落 `_b`、E3 `console=ttyGS0` 同样 USB 零枚举失败回落，~60 s；`dtbo_a`/LUN4 GPT GUID/切槽脚本三件已核实排除；设备已复原；下一步 E2 需人按键 = H57）= `reports/android-a-slot-r110-20261215.md`；ATL 上游实投 **MR !375**（OpenXR NULL guard，opened/mergeable/pipeline `3200681163` success，提交 `10ac6a43…`，`#129` note；02 包留待下轮）= `reports/atl-upstream-send-r110-20261215.md`；ATL 功能面落 WebView JavaScript 接口（`evaluateJavascript`/`loadUrl javascript:`；三臂 `js-baseline FAIL/eval-stub` ↔ `js-fixed PASS/js-eval-ok` ↔ `js-blank FAIL/negative-control-blank`，自检 36/0）= `reports/atl-func-r110-20261215.md`；独立复核 = `reports/review-r110-20261215.md`；回执 = `TASKS/sessions/2026-12-15-第110轮.md`、计划 = `.pi/plans/2026-12-15-r110.md`。
- 第一百零九轮（2026-12-15 下午）四 lane：ATL 功能面（能力矩阵行 7 剪贴板读路径：`native_get_clipboard` + ClipData/ClipDescription，三臂 `clip-baseline FAIL/clip-read-stub` ↔ `clip-fixed PASS/clip-roundtrip-ok` ↔ `clip-blank FAIL/negative-control-blank`，`scripts/atl-clipboard.sh` 自检 31/0）= `reports/atl-func-r109-20261215.md`；ATL 上游化草案（`!368/!369/!373/!374` 与 `#129/#130` 无新回复；14 目录判词；两套草案包 01 OpenXR NULL guard / 02 FragmentTransaction onActivityCreated，`git apply --check` 2/2、clang-format rc=0，**未外发**）= `reports/atl-upstream-draft-20261215.md`、`patches-userland/atl-upstream-draft-20261215/`；limbus root 捕获套件（U1 未接 USB → `BLOCKED_H56`；6 脚本 `--self-test` 83/83 含 43 项阴性对照，R1–R4 runbook）= `reports/limbus-rootcap-kit-20261215.md`、`scripts/limbus-rootcap/`；项目精简归档（删 13 项可重建/重复大件 1 942 090 939 B，backup/cleanup-r109-20261215 账+SHA256SUMS 20/20+ROLLBACK --check rc=0；账本改 6+增 2；out-status/repo-slim rc=0；`/tmp` 零删除）= `reports/cleanup-r109-20261215.md`；独立复核 = `reports/review-r109-20261215.md`；回执 = `TASKS/sessions/2026-12-15-第109轮.md`、计划 = `.pi/plans/2026-12-15-r109.md`。
- 第一百零八轮（2026-12-15 下午）五 lane：**硬复位**对账补齐 E1/E2/E3 宿主状态（三次均在宿主关机后；15 次硬复位宿主 UP:OFF=8:7 ⇒ 宿主关机/USB 缺位非必要非充分，fstrim 仅 1/15 新线索）= `reports/reboot-r108-correlation-20261215.md`；**死前埋点**上机（`elden-hb.service` 每 10 s 写 `/dev/kmsg` → pstore/blk console 归档 + `hub-tick.timer` 每 60 s；计划重启验证 8 条心跳/ABL 留存）= `reports/reboot-r108-instrument-20261215.md`；**limbus root 捕获方案**（首选 U1 stock259 已 root，7 方法对比 + R0–R8 实验矩阵，修补三档仅环境修在边界内）= `reports/limbus-rootcap-plan-20261215.md`；**limbus 证据面**（U1 `.sealing_reports` 464 件无明文检测项 / U2 139 包可疑命中 0 / U4 内核品牌串 0 / U6 TracerPid 全 0）= `reports/limbus-evidence-r108-20261215.md`；**M8 mdss v8 修订**（回应 Krzysztof：共享 minItems 1 + 28 平台 maxItems 1 + sm8750 minItems 2，已回信实发 MID `<179731390898.2248249.1404454949053631449@mail.ustc.edu.cn>`，v8 备料未发）= `reports/m8-krzysztof-r108-20261215.md`；独立复核 = `reports/review-r108-20261215.md`；回执 = `TASKS/sessions/2026-12-15-第108轮.md`、计划 = `.pi/plans/2026-12-15-r108.md`。
- 第一百零七轮（2026-12-15 下午）两 lane：CAMSS v2 2/2 人类来信（Vijay，多 RDI 共享 CSID/sensor/PHY 回滚疑问 + 前缀 nit）**已回信实发**（MID `<179730876205.3750818.10757791282486815026@mail.ustc.edu.cn>`，承认连带停 shared sensor/PHY、接受 `media: qcom: camss:`，v3 已备料于 `patches/upstream/camss-20261209/`、频率闸最早 2026-12-16T00:44Z）= `reports/camss-human-20261215.md`；stevia MR !350 pipeline 失败（`test-layouts`：`us-split` 非 xkb 布局名导致 NULL/Handy-CRITICAL）**已修复**并 amend 为 `bb9269d1…`，新 pipeline `#1165762` **success**，MR 描述升级为多行版（952 字符/15 行）= `reports/stevia-ci-r107-20261215.md`；回执 = `TASKS/sessions/2026-12-15-第107轮.md`、计划（已扁平化）= `.pi/plans/2026-12-15-r107.md`。
- 第一百零六轮（2026-12-15）六 lane：WCN7861 BT v5 sashiko `[Medium]` 复评 = **部分接受**（核心诉求有据反驳、接受改 commit message）⇒ v6 备料（YAML diff 同 v5，待审批未外发）= `reports/wcn-bot-v5-triage-20261215.md`、`patches/upstream/wcn7861-bt-v6-20261215/`；ATL 功能面落地 **WebView 双档判据**（关档 unavailable / 开档 page-rendered / blank 阴性判红，`scripts/atl-webview.sh` 30/0）= `reports/atl-func-r106-20261215.md`；stevia 分栏键盘剥离成单提交、rebase 上游 main 并开 **Draft MR !350**（同题 issue #72；HTTPS 全站 406 故描述单行 950 字符）= `reports/stevia-upstream-prep-20261215.md`、`patches-userland/stevia-split-kbd-upstream-20261215/`；limbus 运行不了原因整理并**微信送达**（AppSealing Root_Detection/20059，免重编=0，推荐 R-d）= `reports/limbus-cant-run-20261215.md`；droidloom 功能面（音频输出图级 PASS / PCM 未证实，opControlAudio 静音）+ issue 跟进（新开 #130；#111/#112 已 closed，#119/#121/#106 零回复不动）= `reports/droidloom-func-r106-20261215.md`、`reports/droidloom-issues-followup-r106-20261215.md`；硬复位 × 平板侧 pi-hub/自主 agent 线索（4/4 有会话活跃但非必要条件、不能升因果）= `reports/reboot-investigation-hub-20261215.md`；独立复核 = `reports/review-r106-20261215.md`；回执 = `TASKS/sessions/2026-12-15-第106轮.md`、计划（已扁平化）= `.pi/plans/2026-12-15-r106.md`。
- 第一百零五轮（2026-12-15 续）改账本+清理：`out/` 释放 ~20.68 GiB（r96–r99 7 棵 worktree+9 个 obj 目录+sensors-r94/dl64，保留 boot/rollback/bundle/modstage/gate/日志）；`~/elden-cache` 净删 ~13.43 GiB（g7-tree/g7a-tree bundle 后删；replay-20261129 因挂着活树保留，仅删 downloads/out-7.3.6）；账本 `out-artifacts.tsv`/`repo-boundaries.tsv` 同步；r101 sha 两套读数已解（img fd5f vs boot_b 回读 ef62）并订正。账 = `reports/cleanup-r105-20261215.md`、`reports/cache-cleanup-r105-20261215.md`，复核 = `reports/review-r105-20261215.md`。
- 第一百零四轮（2026-12-15）四 lane：ATL 功能面（multitouch TMPDIR 夹具修复 → `5-window/ran_ok`，自检 17/0+5/0）+ 上游 `!374` 实投（`!373` 无新评论）；硬复位续查（候选触发者全反对/无区分力，校正「放电中」；ABL dump 裁剪修复经真重启验证）；仓库精简（`repo-slim.py` 0 零争议件，大头候选出裁定）；文档精简（5 文件下沉 −44,722 B）+ 过时命令/主机过时脚本 22 件清理。回执 = `TASKS/sessions/2026-12-15-第104轮.md`、`TASKS/sessions/2026-12-15-r104-lane-{A,B,C,D}.md`；计划 = `.pi/plans/2026-12-15-r104.md`。
- 第九十九轮（2026-12-14 夜续）**T135 收口三件**（用户态包装件采集清单迁 systemd 期的余项）：① 两条「设备上有、仓库无源」的 systemd 单元归类 —— `droidloom-braun-camera-stub.service`（真源 = `patches-userland/droidloom-camera-stub-20261212/*.service.in`，`.in` 模板按实际用户渲染）与 `droidloomd.service`（droidloom 上游发布包自带，`dpkg -S` 无属主、升级脚本只启停）**都不进 `files/`**，登记进新件 `packaging/elden-userland/tools/uncovered-allow.tsv`（一行一条 path+理由+证据）；② `sync-from-device.sh --list-uncovered --check` **接成门**（判据 = 空或每条有登记理由，rc=1 有未登记），接进 `verify.sh` **I 段**（缺设备/`--offline` 打诚实 `SKIP`），`--selftest` **8/8**（含「只在注释里出现 ≠ 登记」「空登记表 ⇒ 拒」），阴性对照 = `UNCOVERED_ALLOW=/dev/null` ⇒ `verify.sh` **FAIL 48→49**；③ 新 **A2 段**静态断言「同一 dst 只能有一个源」——实测 **5 件真双源**（`elden-{powerlog-mark,bootlog,bt-alias}.sh`、`pstore-catch.sh`、`gunyah-modprobe.sh`，`files/` 与 `extra/` 当时逐字相同但无机制保证）⇒ 删 `extra/` 侧副本、单源留 `files/`（MANIFEST/部署/在线比对都指向它），负例 = 塞回副本 ⇒ A2 `FAIL 双源`。收尾读数：`verify.sh` **FAIL=48 WARN=0**、`check-userland-mirror.sh --check` **0 FAIL / 1 白名单 WARN**（两项均与迁移前同）；新坑 `PITFALLS #934`。= `TASKS/next/T135.md`
- 第九十八轮（2026-12-14 夜）T134 ⑤ 收官两件：**触控手势单变量 ×10 = 0 复位**（在 cell 内注入手势；非空性 = 定向点按必须换 `mCurrentFocus`，1 轮因起点已在下一级页面记 NOEFFECT 不进分母 ⇒ 有效 9 轮、同轮静置对照 vk211 **60 点 / 1 h / 0 复位**）—— 执行件新增 `touch` 模式，`--selftest` **19 条断言全绿**（含 3 条 touch 正反例）；同轮两条硬读数：**宿主 uinput 虚拟触屏到不了 droidloom 的 Android**（按住 5 s 期间 `TouchStatesByDisplay: <no displays touched>`，而宿主 phosh 自己的 UI 照旧有反应 ⇒ 只看宿主截图必假绿，`PITFALLS #932`）、**atouch 在 cell 内不可用**（无 `/dev/uinput` 也无 `/dev/input`，`mknod` = EPERM，`PITFALLS #933` ⇒ 触控手势在「内核触摸路径」这一层不可脚本化，实测只能做「输入派发」层）= `reports/t134-reset-repro-20261214.md` §8；**包装件 `files/` 侧 sync 评审 = 拒绝重拉**（`/tmp` 副本实跑：MANIFEST 152 → 49 行、`files/etc/init.d/greetd` 会被设备 2026-08-17 原版回退；采集清单仍是 OpenRC 期）⇒ 脚本加**收缩闸**（丢行即拒，`--allow-shrink` 才放行）+ 旧副本 ⚠，逐件裁定写进 `packaging/elden-userland/README.md`。同轮并行 lane = **ATL 功能面（解码可见性）**：上一轮 `decode=FAIL` 判为**判据自伤**（抓屏四次挤在 91 ms 内且在建窗前 + 探针 `put` 后未 `flip` 而 ATL `queueInputBuffer` 忽略 `(offset,size)`），修后 decode 臂 **PASS**（`first_frame_ms=5`、窗口 3030 色）/ 阴性臂 **PASS**（67 色）/ 判据自证源 `gles3jni` 15702 色、阈值 12→500 —— **这是 ATL 面「MediaCodec 解码可见性」从 0 到 1 的判据落地，不是 App 可用性结论**（GLES/SurfaceView 墙仍未通，T105 决策②）= `reports/atl-func-20261214.md`（真墙残留 = ATL 忽略 `queueInputBuffer` 的 offset/size ⇒ 已出**上游补丁**：阴性未修档 67 色 / 正向已修 3030 色 / 兼容旧写法 3030 色，单变量 = 两前缀只差 `api-impl.jar` 一处；**已投 MR !373**（rebase 到上游 `master` `2db81583`、CI pipeline `3196584350` success；`SEND-STATUS: SENT`），件在 `patches-userland/atl-upstream-20261214-queueinput-offset-size/`）= `reports/atl-upstream-queueinput-offset-size-20261214.md`。
- 第九十七轮（2026-12-14 下午 → 夜）T134 三件收口：**⑤ `cell` 启停 ×10 = 0 复位 / 0 空转 + 静置 65 点 0 复位**（判据 = `boot_id` 换新；非空性 = 每轮 `system_server` etimes 17–18 s→2 s、`host_pid` 换新；执行件 `scripts/t134-reset-repro.sh`，`--selftest` 12 断言；关键口径 = `droidloomctl stop` 在 root 下假成功、`systemctl stop/start droidloomd` 不是 cell 启停 ⇒ 真入口 = user unit，`PITFALLS #920` 补记）= `reports/t134-reset-repro-20261214.md`；**② 欠账① `/var/crash` 轮转** 上机（`extra/…/elden-crash-rotate.sh` 双判据 + timer，dry-run 读到 2 组真实 dump 均 keep，`PITFALLS #931`）= `reports/crash-rotation-20261214.md`；**② 欠账② `crashkernel` 1024M→640M** 上机绿（QEMU 预检 + `gate.sh` PASS=9 + `crash_size` 805 306 368 + `MemTotal` **+384 MiB** + panic 现场仍落盘 + `makedumpfile` 两层 rc=0，vk211）= `reports/crashkernel-640m-r101-20261214.md`。
 → 12-14 06:1x）一页读数（五 lane：droidloom 64→66 / pms#26 四改+回帖 / 内核无基可抬 / ATL 伪造返回值判死 / Limbus 情报 23 行）= `reports/round-96-summary-20261213.md`；同轮报告 = `reports/droidloom-66-land-r96-20261213.md`、`reports/pms-26-review-r96-20261213.md`、`reports/kernel-delta-r96-20261213.md`。
- 第九十五轮（2026-12-13）T131 收尾三件：声明面收窄上机（`pm list features \| grep sensor` 5 → **3**，镜像 `vendor-r95-sensors-narrow.img`）+ 宿主桩持久化（user unit → system unit + `StateDirectory` + `enabled`）+ 投影幂等入口 `enable-sensors-projection.py`；终态 `Total 3 h/w sensors, 3 running`、cell.json sha `4cb7a14e…`；新增 **L0 一致性判据**（声明面条数 == HAL 列表台数）与「10 台合成 vs 3 台桩版」裁决（桩版为默认交付、参考实现版降离线探针件），均写进 `TASKS/next/T131.md`；新坑 = `PITFALLS #924`（宿主 uid 1001 在 cell 内是 `radio`，目录 0770 ⇒ `system` 进不去）。读数 = `out/sensors-r95/readings-narrow.txt`，未验项 = 跨重启。
- 第九十四轮（2026-12-13）G2 传感器 0→1（T131 路 B）：cell 内 AIDL `ISensors` HAL 探针上机 —— `devInitCheck : -19 → 0`、10 台 h/w 传感器、事件 ~15 Hz；**同日第二迭代接宿主桩**（目录投影 + `ssccli`/`iio-sensor-proxy`）⇒ 3 台真数据传感器、事件 5 Hz、cell 值与宿主同刻一致、F2 宿主计数 19→24/10 s；镜像 +5 件 / 0 改、e2fsck clean、A/B/C 三段 + 回归；同时定位 `droidloomctl restart` 假重启 / `cell.json` 被清 0（`PITFALLS #920`）与「AIDL HAL 不注册卡住 system_server 开机、`devInitCheck -19` 只对应服务缺席」（`PITFALLS #921`，T131 的 N1 判据已按此改写）= `reports/sensors-r94-20261213.md`；产物 = `patches-userland/droidloom-sensors-hal-20261213/`。
- 第九十三轮（2026-12-13）四方向：机判化（E3 A/B + 录屏/区域选框机驱，`tools/uimdrag.c`；顺手查出 phosh 截图 D-Bus 本会话静默失效 = `PITFALLS #919`）= `reports/t127-e3-r93-20261213.md`；phoc 三指下滑出件（双架构编译，未上机）= `reports/phoc-touch-swipe-20261213.md`；M8 v8 核实（形态结构性不可行 + 修正路线 + 四封日历预跑）= `reports/upstream-r93-20261213.md`；G2 传感器 0→1 路径判定 = `reports/sensors-path-r93-20261213.md`。
- 第九十三轮独立复核（14 PASS / 1 FAIL 已订正 / 4 未证实 + 三条判据自证）= `reports/review-r93-20261213.md`；同轮一页读数 = `reports/round-93-summary-20261213.md`。
- 第九十一轮（2026-12-13）一页读数（六 lane 数字结论 + 未完项）= `reports/round-91-summary-20261213.md`。
- 分栏键盘 v3 上机读数（空格文字、可读性、竖屏错落、回滚） = `reports/stevia-split-kbd-v3-20261213.md`。
- 上游 M 线 2026-12-13 当日备料与日历对账 = `reports/upstream-r91-20261213.md`。
- r91 触屏友好功能草案（三指截屏、区域/全屏录制入口） = `reports/touch-feature-proposal-r91-20261213.md`；G2 vendor 镜像离线演练 = `reports/droidloom-vendor-repack-r91-20261213.md`；G3 环境重建方案 = `reports/g3-x86-rebuild-r91-20261213.md`。
- r91 六 lane 独立复核（首轮矩阵 + 复跑订正） = `reports/review-r91-20261213.md`。
- 第七十五轮（2026-12-11）两封上游来信的后续处置一页读数 = `reports/round-75-summary-20261211.md`；增量邮件分诊 = `reports/mail-triage-20261211-b.md`；send-rate 日限层答复语义修复 = `reports/send-rate-reply-semantics-20261211.md`。
- TPLG 改投上游的 PR #99 提交与回读（含正文比对、重建 sha、动作序列）= `reports/audioreach-tplg-pr99-20261211.md`。
- r75 收口独立复核（七项 verdict、重建二进制含阴性对照、台账/文档一致性、三处低危瑕疵与修复）= `reports/r75-review-20261211.md`。
- r76 通信时序（12-12→12-21 逐日频门双读数、ping-06 信封预演、0011/0012 排期）= `reports/mail-calendar-r76-20261211.md`。
- r76 相机出图判据门（真帧 15.6 MB / 链路 entity / 阴性对照）= `reports/camera-frame-r76-20261211.md`；T120 elden7 上机读数 = `reports/t120-deploy-r76-20261211.md`。
- 第七十六轮一页读数（复核 / T120 / 相机 / 0003 self-NACK）= `reports/round-76-summary-20261211.md`。
- 第七十七轮一页读数（UX 四件 / elden8 上机 / phoc 隔离门 / 验收机判化立项）= `reports/round-77-summary-20261211.md`；派单 = `.pi/plans/2026-12-11-第七十七轮/`。
- 第七十九轮（2026-12-11 19:5x）一页 = `reports/round-79-summary-20261211.md`（H43 关 / H41 复核作废 + phosh 降回 elden7 / 抬基线台账 M 档机检化 + doctor §63 / send-rate 答复 cap 死代码修复）；会话 = `TASKS/sessions/2026-12-11-第七十九轮.md`；判词 = `reports/h41-review-r79-20261211.md`、`out/gitlab-r79/SENT.md`、`PITFALLS #906/#907`。
- M8 回 Konrad 的两条评审已实发（lore 两处命中、频门计数已补记）= `reports/m8-reply-r79-20261211.md`；M3-DTS 的内容级复核（三条提交都在 `qcom-arm64-for-7.5-2` 历史里，v13 整篇投作废）= `reports/m3-dts-merged-check-r79-20261211.md`。
- aw88461 v2 备料（替换件形态、门读数、族名陷阱）= `reports/aw88461-v2-prep-20261211.md`；follow-up 形态（叠 11 枚之后零冲突，门读数）= `reports/aw88461-v2-followup-prep-20261211.md`。
- 上游通信分诊（USTC 邮箱窗口逐封判定 + 回信草稿/已发读数）= `reports/mail-triage-20261211.md`；本轮实发两封回信的台账 = `out/mail-r74/SENT.md`。
- S2 抬基线（7.4-rc6）的重放裁决与门读数 = `reports/lts-74-s2-20261210.md`；iris 0003 在 7.4 上的符号级等价判定 = `reports/iris-static-s274-20261211.md`。
- S2 的视频硬解实证（硬解 vs 软解 90/90 全等）= `reports/iris-framemd5-s274-20261211.md`；相机只到 probe 级抽检（出图未验）= `reports/camera-s274-20261211.md`。
- 第九十轮 G3 bot-review（子代理 lane）：`reports/bot-review-triage-r90-20261212.md` 把 6 个未核目录逐条定性、抽查 39 条 High 的判词；同轮新增 §64 多入口一致性门（`scripts/human-ledger-check.py`）。
- 第九十轮（2026-12-12）主会话两条：`reports/human-entries-audit-20261212.md`（人工项多入口盘点 + 21 条陈旧项归档判据，8 个写入面 / 3 套编号 / 0 道一致性门）· `reports/warn-triage-r90-20261212.md`（check-doctor 20 条 WARN 逐条归类与到期，本轮修 2 条）。
- **只有人能做/能放行的事 = `TASKS/HUMAN.md`**（放行 / 真手指验收 / 等外部回复三类，做完的行移到底部「已完成」）。agent 可自主推进的项不进该文件。
- （2026-12-02，会话进度核实）
- 上一会话「会话里做了 vs 文档记载」三类偏差审计（含被杀子代理的产物是否落盘）：`reports/session-progress-audit-20261202.md`。
- 12-12 ping-06 的当日预演与 runbook 更正（`--send-sh` 只接 SEND.sh）、gate guard 刷新理由 = `reports/ping06-preflight-r79-20261211.md`。
