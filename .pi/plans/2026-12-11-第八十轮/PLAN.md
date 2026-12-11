# 第八十轮 PLAN（2026-12-11 20:2x 派发）

> 用户交办三件：① **上游化备料**（下游分叉/私有改动逐渐收束）；② **phosh 外接键盘的协议/产品草案**（接键盘时虚拟键盘收起、或只留 word-completion 一栏 — 是否需要一个新「外接键盘」语义）；③ **droidloom / ATL 等项目的进度跟踪**。
> **设备本轮不可用** ⇒ 四条 lane 全主机侧（零 `ssh`、零 `fastboot`、零上机）；需要设备才能判的项一律标「未上机/未证实」，不得写成完成。
> L0 = 本会话；四条 L1 并行（`custom.ustc-pool/*`）；**零外发**（不发邮件、不提 MR/issue、不改任何 SENT/审批台账）。
> SSOT（`TASKS/`、`INDEX.md`、`AGENTS.md`、`DEVICE/`、`RESOURCES/`、`PITFALLS/`）只有 L0 写。

## 0 起点（r79 收口读数，2026-12-11 19:5x）

- r79：`gate.sh` 全绿；`check-doctor` FAIL=0 / WARN=17；**在役 phosh 降回 elden7**（`573e57e1…`），H41/H42 作废；`versions/kernel-local-ledger.tsv` 新门 doctor §63。
- 内核基座：**7.4-rc6 已进 boot_b**（vk205 冷启全绿，`reports/s2-74-device-20261211.md`）；S1（7.3.8）已在 12-10 结项（`reports/lts-738-s1-20261210.md`）⇒ **本轮不重做 S1/S2**。
- 现查红项（L0 亲跑）：`python3 scripts/kernel-local-ledger.py --check` **rc=1**，唯一 FAIL = `drivers/usb/typec/mux.c` 未被 §2/§2b 覆盖。
- 设备侧最后已知件（**本轮不现查**，设备不可用）：phoc `acfd3d9e…` / stevia `55a7aba7…` / phosh `573e57e1…`（elden7），详见 `reports/round-79-summary-20261211.md`。

## 1 lane 表

| lane | 角色 / 模型 | 目标 | 边界（写权白名单） | 交付 | gate |
|---|---|---|---|---|---|
| **A** `kernel-priv` | `code-boundary` / `ustc-glm` | **内核私有改动收束**：① 修 C5 覆盖红（`typec/mux.c`）并把 §2/§2b 覆盖补到 rc=0；② 把 §2/§2b 的「永久本地」逐件写成**退役条件 + 可上游化判定**；③ 出 1–2 件可直接投的上游备料（优先 `audioreach send_cmd_sync` 返回值检查、`psci vendor reset`、`dpu dce_bytes_per_line`） | `versions/kernel-local-ledger.tsv`（**只增行/改覆盖，不删行**）、`reports/kernel-priv-converge-r80-20261211.md`、`out/kernel-converge-r80/`、`patches/upstream/r80-*/`（新建） | ① `--check` rc=0 的原始读数；② 候选 TSV（≥10 行，含三问门/查重/退役条件）；③ 备料 series（checkpatch 0E/0W + msg-style GREEN + `git apply --check`） | `kernel-local-ledger.py --check` rc=0；TSV 行数/列数；新 series 目录存在且**无 SENT.md** |
| **B** `phosh-extkbd` | `researcher` / `ustc-dsf` | **外接键盘语义调研 + issue/MR 草案**：判「要不要新语义」——现成件 = phoc `zphoc_device_state_v1` KEYBOARD 位（上游已有）+ stevia `ignore-hw-keyboards`/`candidate-bar-only`；缺口 = 硬件键进不了 IMF（stevia 不 grab，`#120`）。产出三条候选设计 + 推荐 + 逐行草案 | `reports/phosh-extkbd-semantics-r80-20261211.md`、`out/phosh-extkbd-r80/`（`ISSUE-*.md`、`MR-PLAN.md`、`DEDUPE.tsv`、证据落盘） | 事实表（`file:line` + GitLab URL）· 3 方案（协议层/合成器层/IME 层）· 推荐与推翻条件 · `ISSUE`/`MR-PLAN` 草案 · 查重台账 | 报告含 ≥10 处 `file:line` 与 3 个方案标记；草案 3 件齐；`patches-userland/` 零改动 |
| **C** `userland-divert` | `userland-decouple` / `ustc-glm` | **用户态 divert/hold 收束**：7 个 hold + 2 个 divert + iio-sensor-proxy 3 补丁 + libssc + hexagonrpcd 逐件分流 = `上游可投` / `等上游版本(0.6x)` / `永久本地`，每件给退役条件与前置件 | `reports/userland-divert-r80-20261211.md`、`out/userland-divert-r80/` | 决策 TSV（≥12 行 × 7 列：件/在役 sha/上游现态/判定/退役条件/前置件/证据） | TSV 行数 ≥12、列数 ≥7、判定词封闭集；≥8 行带 URL/sha |
| **D** `projects-track` | `doc-audit-lead` / `ustc-qwen` | **多项目进度跟踪**（只读现查 + 台账对账）：droidloom、ATL（3 仓）、limbus、phosh 系（phosh/phoc/stevia/p-m-s/gmobile）、wayland-protocols、Mobian、droid-juicer —— 上游最新 release/tag/commit/issue 现状 · 我方台账指针与最近动作 · 静默天数 · 下一动作+触发条件 | `reports/project-track-r80-20261211.md`、`out/projects-r80/` | 一页读数 + `status.tsv`（每项目一行，含现查时点/URL） | TSV ≥8 行；每行有 `2026-` 日期与 URL；报告覆盖 6 个必列项目 |

## 2 依赖、资源、网络

- **无设备**：四条 lane 都不许 `ssh`/`adb`/`fastboot`；需要设备读数的结论标「未现查（设备不可用）」，并引最近一次报告作证据。
- 构建：lane A 若要编译单文件/单目录，走 `slots run elden:r80-kernel --mb 4000 -- kbuild <目标>`（不手写 `-j26`）；能静态判就不编。
- **网络口径（现查实测）**：`gitlab.gnome.org` 必须 **`curl -6 --noproxy '*'`**（IPv4 代理出口恒 406，`PITFALLS #866`）；GitHub 用 `gh api`（走代理可用）；kernel.org 走默认代理。所有网络命令套 `timeout -k 5 30`。
- 查重纪律：GitLab 未认证 `search=` ≈30 次 429 ⇒ **全量列表落盘 + 本地 grep**（`TASKS/next/T109.md` 坑②）。
- 时间盒：每条 lane 内部 `timeout -k 60 7200`；单条 lane 连续空转 2 次由 L0 自己做（全局规则 21）。
- 写路径互不重叠（见 lane 表白名单）；lane 之间不得互改产物。

## 3 验收（本批）

- `bash .pi/plans/2026-12-11-第八十轮/gate.sh --all` 三态；交付未到 = **SKIP**，如实 FAIL 不遮。
- 每 lane 一页报告，**数字先行**，每个数字指回一条命令或 `file:line`/URL；未上机项显式标「未上机」。
- **零外发**：`out/mail-*`、`versions/send-log.tsv`、`versions/send-approvals.tsv` 无新增行（gate 用 `git status` 判）。
- **零设备写**：本批不产生任何设备命令；gate 不检查设备可达性（设备本就不可用）。
- L0 收口：合并四份报告 → `TASKS/NEXT.md` / `TASKS/UPSTREAM.md` §7 / `TASKS/next/T*.md` 的增量由 L0 写；本轮 gate 全绿后再跑 `check-doctor`（FAIL=0）。

## 4 已知前提（防重踩）

- `PITFALLS #903`（schema 与二进制必须同批）、`#904`（件 mtime 必须晚于源）、`#906`（改上游语义包 ≠ 修 bug）、`#866`（GitLab 406）、`#895`（落点镜像）——B/C 判「能不能上游化」时逐条对照。
- 用户 2026-12-11 17:5x 裁决：**停止下游改动**（`TASKS/next/T126.md` §2.1）⇒ B/C 只出**上游**件与判定，不出新的本机补丁；候选件只能引用已存在的（`patches-userland/stevia-extkbd-candidate-bar-20261211/` 等），不得新增下游补丁。
- S1/S2 已完成，别重跑：7.3.8 读数 = `reports/lts-738-s1-20261210.md`；7.4 重放/上机 = `reports/lts-74-s2-20261210.md`、`reports/s2-74-device-20261211.md`。
- 上游投递口径不变：备料 ≠ 发；实发要 `send-approval --request/--approve` + preflight 全绿（本轮一律不发）。

## 5 派单回执格式（每条 lane）

`结论（≤5 行，数字先行）` / `产物（绝对路径）` / `关键读数（命令原文，≤10 行）` / `未做与原因（含「需上机」项）` / `下一步（1–3 条，可执行）`。
报告正文写进各自路径，回执 ≤1 页。
