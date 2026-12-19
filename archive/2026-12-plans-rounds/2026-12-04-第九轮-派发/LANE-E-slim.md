# LANE E · 仓库精简候选清单（**只列不删**，2026-12-04 第九轮 L1）

> 性质：**只读盘点**。本 lane **未删除、未移动、未跑 `out-archive.py --apply`、未 ssh/adb/fastboot**。
> 唯一写入 = 本文件 + `LANE-E-docs.md`。所有「可删/可归档」均为**待 L0 裁决的候选**，不是已执行。
> 判据口径：技能 `disk-cleanup-triage`（keep-list 优先、去重先证、A/B/C 分档）+ `ssot-doc-drift-gates`（数字不手抄、诚实 SKIP）。
> 真源三件：`versions/out-artifacts.tsv`（out/ 逐目录生命周期）、`versions/backup-manifest.tsv`（backup/ 逐项 KEEP 等级）、
> `versions/layout.tsv` + `.gitignore`（入库/仓外边界）。

---

## 0. 盘面（现查，`df -h /home`）

| 项 | 读数 | 命令 |
|---|---|---|
| `/` | 937 G，已用 **658 G**，可用 **232 G**，74% | `df -h /home` |
| 仓内（`du -x --max-depth=1`） | **55 G** | `timeout -k 5 120 du -x --max-depth=1 -h .` |
| 仓外 symlink 目标 `~/elden-cache` | **75 G**（`build/` 62 G + `src/` 14 G…） | `du -x --max-depth=1 -h ~/elden-cache` |
| 项目总足迹 | **≈ 130 G** | 两行相加 |

### 0.1 仓内顶层（>300 M 全列，其余只记小项）

| 目录 | 体积 | 语义 | 台账真源 |
|---|---|---|---|
| `out/` | **18 G** | 造件/上机候选/sysroot/ATL（204 个目录 + 38 件 `*.img` 2.6 G） | `versions/out-artifacts.tsv`（29 行） |
| `backup/` | **23 G** | 原厂包/分区 dump/git bundle/历史镜像 | `versions/backup-manifest.tsv`（36 行） |
| `wt/` | **8.8 G** | 内核 worktree（3 棵） | 上一轮 `archive/20261219-reports-old/repo-slim-exec-20261129.md` §C |
| `reports/` | 1.7 G（其中 `artifacts/` **1.6 G**、`trials/` 28 M） | 报告 + 证据件 | `reports/README.md`（生成物） |
| `.pi/` | 1.1 G（其中 `sessions/` **1.1 G**、`subagent-artifacts/` 279 M） | harness 会话日志 | `.gitignore:106` `/\.pi/sessions/` |
| `.git/` | **893 M**（6 packs，`size-pack 880.17 MiB`，`in-pack 551888`，`garbage 0`） | 历史 | `git count-objects -vH` |
| `logs/` | 636 M | 取证日志（11-20/21 三批 ≈ 404 M） | `.gitignore:54` `/logs/` |
| `packaging/` | 516 M（`debian/` 509 M） | Debian 打包工作区 | — |
| `runs/` | 493 M（`laneBootAnalyze` 266 M + `laneDeviceV3` 226 M） | lane 工作区 | AGENT-OPS §5 |
| `bootslot-b/` | 424 M | boot_b 时点件（上轮 zst 归档后余件） | `archive/20261219-reports-old/repo-slim-exec-20261129.md` §B |
| `assets/` | 324 M（`android-20261119/` 319 M） | 素材 | — |
| `SESSIONS/` | 128 M（`archive/` 127 M） | 会话归档 | `SESSIONS/ARCHIVE-INDEX.tsv` |
| `archive/` | 58 M | 已压缩归档（`artifacts/` 45 M 为 `*.tar.zst`） | — |
| 其余小项 | `patches/` 17 M · `patches-userland/` 7.0 M · `dl-cam/` 6.9 M · `scripts/` 6.5 M · `reference/` 6.1 M · `TASKS/` 3.5 M · `PITFALLS/` 2.3 M | — | — |

### 0.2 仓外（`build/` `linux/` `external/` `geekidos-linux/` `Y700-elden-linux` 全是 symlink → `~/elden-cache`）

| 目标 | 体积 | 说明 |
|---|---|---|
| `~/elden-cache/build/` | **62 G** | `replay-20261129` 16 G · `g7a-tree` 9.3 G · `mobian-mr-20261129` 4.9 G · `g7-tree` 4.3 G · `eas-ab-20261202` 4.2 G · `nvt7-20261202` 3.9 G · `daily` 3.9 G · `mobian-lts-deb2-20261203` 3.8 G · `elden-tree` 2.6 G … |
| `~/elden-cache/src/` | **14 G** | `geekidos-linux` 8.2 G · `external` 3.5 G · `drm-misc-next` 952 M · `dl-cam` 639 M · `Y700-elden-linux` 28 M |
| `~/elden-cache/{models,out,wt}` | 340 M / 158 M / 29 M | — |

> **硬约束提醒**：`build/` 下任何删除前必须先有 bundle 结论（项目 AGENTS.md + `RESOURCES/README.md §3.3` B1 口径：
> detached HEAD 先建 `tidy-*` ref、脏树导 `tracked.diff`+`untracked.tgz`、共享 `.git` 走 bundle）。
> 本文件对 `build/` **只给体积，不给删除候选**。

---

## 1. A 档 · 可删（低风险：台账已判 superseded / manifest 已判 MERGE-DELETE / 明确不入库且可再生）

| # | 路径 | 体积 | 语义（哪条线） | 判据 | 风险 |
|---|---|---|---|---|---|
| A1 | `out/sysroot-trixie-arm64.dirty-20261129` | **1.2 G**（真回收 ≈ 1.14 G） | T47 sysroot lock 门重建前的混装态（wayland 1.26 + xkbcommon 1.13 多版本叠加） | `versions/out-artifacts.tsv:26` 状态 = **superseded**，指针 `archive/20261219-reports-old/t47-sysroot-lock-gate-20261129.md`；`out-status.py` 词表「superseded = 被取代可删候选」；`find -links 1` 累计 1137 MiB ⇒ **不是硬链接幻影，删了真回收** | 低。唯一影响 = T47 报告里「重建前长什么样」的现场不可再取；结论与 lock 数字在报告里 |
| A2 | `backup/git-history-rewrite-20261112` | **789 M** | 2026-11-12 git 历史重写前的两份 pre-rewrite bundle | `versions/backup-manifest.tsv` 该类 = **MERGE-DELETE**，理由原文：「两份 pre-rewrite bundle 被 `git-slim-20261113`/main-all 覆盖（refs/origin…）」 | 中低。**删前必须先证覆盖**：`git bundle list-heads backup/git-slim-20261113/main-all-*.bundle` 与 `git rev-list` 对比两份旧 bundle 头；证不了就别删（`backup/git-slim-20261113` 是「现役 git 备份唯一真源」） |
| A3 | `out/sysroot-sid-arm64.bak-20261203` | 表观 **2.6 G**，**真实可回收 ≈ 18 M** | 2026-12-03 sysroot 整包刷新前的硬链接快照 | `versions/out-artifacts.tsv:29` pending + 备注「确认新 sysroot 稳定后可删」；实测 32873 个文件中 **32639 个与 `out/sysroot-sid-arm64` 同 inode** ⇒ `du` 的 2.6 G 是**共享块重复计数** | 低风险但**低收益**。列出来是防误记账：**别把它当 2.6 G 的空间来源**；真要删，删它是安全的（live 侧同 inode 不受影响） |
| A4 | `logs/a-slot-forensics-20261121`（147 M）+ `logs/uefi-flashed-20261121`（135 M）+ `logs/forensics-20261120-2210`（122 M） | **404 M** | UEFI/a 槽刷写与 panic 取证日志（11-20/21 两夜） | `.gitignore:54` `/logs/` 整目录不入库（注释：「与 `/logs/` 同类：可再生成/体量大 ⇒ 整目录不入库；要长期留存的结论写进 `reports/` 或 `patches/` 下的 `runs/`」）；结论已落 `reports/uefi-*`、`reports/pitfalls-*` | 中低。这些是一次性串口/内核日志，**不可再生**；结论在报告里，原文细节只在日志里。建议先 `tar.zst` 再删（进 B 档更稳，见 B2） |
| A5 | 根目录/近根过期临时件（合计 < 200 KB） | < 200 K | 各线实验快照 | 逐条：`initramfs/init.bak-20260930`、`initramfs/init.bak-beforedbus-20260930`（9 月 init 备份）、`patches/config-before-fragment-20261127-{174153,190556}.bak`（config 片段化前快照）、`.git/config.bak-20261117-remotes`（remote 改写前快照） | 可忽略。**零收益**，只在「卫生」意义上处理 |

**A 档合计**：真实可回收 **≈ 2.0 GB**（A1 1.2 G + A2 789 M + A4 404 M，A3 仅 ~18 M，A5 忽略）。
**纪律**：A2 与 A4 都带「先证后删」前置，未过证不得动手；A1/A3 可直接裁决。

---

## 2. B 档 · 可归档（先压/先外置，再删原件；同盘 `mv` 净释放 0，必须 `tar.zst` 或外置）

| # | 路径 | 体积 | 语义 | 判据 | 风险 |
|---|---|---|---|---|---|
| B1 | `reports/artifacts/uefi-*`（249 个 `uefi-*` 目录，其中 60 个 ≥ 20 M，各 ≈ 23 M） | **≈ 1.4 G**（`reports/artifacts/` 全集 1.6 G） | 2026-11-06→11-11 UEFI 逐轮构建+上机取证（`build.log` 5 M + `SM8750_EFI.fd` 4 M + payload 若干，多数件是硬链接） | `.gitignore:182-206` 明确「artifacts 只入库可读证据（md/txt/清单/patch/diff/小图），日志与二进制一律不入库」⇒ 大头**本就不在 git 里**；先例 = `archive/artifacts/uefi-2026110X-*.tar.zst`（45 M）+ `backup/artifacts-bundle-20261105/uefi-dxe-20261104-binaries.tar.zst`（45.9 M）+ `RESOURCES/README.md §3.3 A8`（同法已执行过一轮） | 中。文本三件（`build.log`/`manifest.txt`/`SHA256SUMS`）与 `BootShim.bin` **必须留在原处**（A8 的既有口径）；UEFI 线已结项（`TASKS/README.md` 拓展行），但 `archive/artifacts/` 已有 12+ 个同类 zst，压缩后 ≈ 1/8 |
| B2 | `logs/` 余下 232 M（`device-s2` 65 M、`device-s1` 17 M、`uefi-esp-probe` 23 M、`android-v3-S2` 93 M…） | 232 M | 与 A4 同源，未列入 A4 的批次 | 同上 | 低 |
| B3 | `backup/bootslot-b-archive-20261129-zst`（1.2 G）+ `backup/bootslot-b-archive-20261129`（166 M） | **1.4 G** | 2026-11-29 lane F B 批把 15 件 boot_b 归档到 `-zst`，**同一批又留了一份未压的 `-20261129`（166 M）**；`-zst` 内是 1.2 G 的 zst 压缩体 | `archive/20261219-reports-old/repo-slim-exec-20261129.md` §B 只登记了 `-zst`；`versions/backup-manifest.tsv` **两个目录都没有行**（见 §5 偏差） | 中。删 `-zst` 前必须确认 `bootslot-b/` 保留的 5 件在（`ls bootslot-b/*.img`）；这是回滚链，**建议只裁 166 M 的未压重复体，`-zst` 留** |
| B4 | `SESSIONS/archive/` | 127 M | 旧会话归档（已 `.gz`） | `SESSIONS/ARCHIVE-INDEX.tsv` + 门 `scripts/doctor/41-session-archive.sh`；`RESOURCES/README.md §3.3 H1` = 「⏸ 挂起 = 用户统一操作（先上云盘再本地瘦身）」 | **不要动**。H1 是用户裁定挂起项；列在这里只为标注「已压过、无可再压」 |
| B5 | `assets/android-20261119/` | 319 M | 安卓线素材（11-19 安卓瘦身轮） | 无台账行（`assets/` 不在 `out-artifacts.tsv` 视野）；`versions/repo-boundaries.tsv` 若有行需先看 | 中。**先确认是哪条线的素材**（`reports/android-slim-v*` 系列引用），未核前不建议动 |
| B6 | `.pi/sessions/`（1.1 G，其中 `subagent-artifacts/` 279 M） | 1.1 G | harness 会话记录 | `.gitignore:106`；`RESOURCES/README.md §3.3 H1` 同款「挂起 = 用户统一操作」；`.pi/trash/` 受 harness 保护（当前只有 `2026-11-30-apk-gui-duplicate/`） | **不要动**（harness 管辖 + 用户裁定挂起）。列出仅为体积归因 |

**B 档合计**：**≈ 2.9 GB**（B1 1.4 G + B2 232 M + B3 166 M（保守口径，只裁未压重复体））+ 3 项标记「不动」。

---

## 3. C 档 · 必须留（**不得进删除候选**）

> 本节按「断掉会不会毁证据链 / 断掉某条在飞 lane」排，最要紧的在前。

| # | 路径 | 体积 | 语义 | 判据 |
|---|---|---|---|---|
| C1 | **`backup/out-history-20261105/`（**⚠ 盘上不存在，见 §4**）** | 台账记 **8.13 G** / 114 件 | vk 版本账的物理底座（`boot-elden-vk127…vk186`、`uefi-20261104*`、`linuxstop*`、`r20-stop*`） | `versions/backup-manifest.tsv` = **KEEP-CRITICAL**「vk 账闸：114 件均在 `versions/vk-kernel-identity.tsv` 有行；台架不可复跑」；`TASKS/G1.md:5` 把它写成 G1 的 ② 回滚物料；`RESOURCES/README.md:168` 用它做 f2fs 起根物料 |
| C2 | `backup/official-rom-15.10.259` | **16 G** | 官方全量线刷包（`super_4` 独占 12 G） | manifest KEEP-REF；它是 `backup/tb322fc-edl` 的 **hardlink 去重源**（删了另一份立刻实占）；联想官网可重下但 ~16 G + 检索成本 |
| C3 | `backup/git-slim-20261113` | 1.2 G | 全项目 git bundle（main/geekidos/m3v2 全 refs） | manifest KEEP-CRITICAL「**现役 git 备份唯一真源**（旧 kernel-g…）」；A2 的删除判定依赖它 |
| C4 | `backup/HA2EXB0E-16+512` | 1.2 G | U2 独有分区 dump / pre-unlock 基线 / gpt 手术档 | manifest KEEP-CRITICAL「唯一」 |
| C5 | `out/atl-20261204` | **3.2 G** | **本轮 lane C（T105 ATL P1）在飞造件** | 本轮 PLAN §2 lane C 的产物边界 `out/atl-p1-*/`；在飞期间删 = 断 lane |
| C6 | `out/min-restore-20261119` | 2.5 G | 在机恢复件（唯一含 `/init` 成品，EDL 写回 sha `abf96ec4…` 一致） | `out-artifacts.tsv:12` **verified**；`archive/20261219-reports-old/bigfile-verdict-20261120.md` B 档「不能删」 |
| C7 | `out/sysroot-{sid,trixie}-arm64` | 2.5 G + 1.8 G | 交叉编 sysroot（sid = 0.59 对齐实验环境；trixie = gmobile 用户态编译环境） | `out-artifacts.tsv:25` **active** / `:27` **pending（禁删）** |
| C8 | `out/*.img` × 38 | 2.6 G | 在役/回滚/取证件 | `scripts/out-archive.py` KEEP 表 ∪ vk197/198/199；`versions/out-images-sha256-20261105.tsv` |
| C9 | `out/evidence-20261126` | 328 M | ramoops/取证通道实验件（4 个 boot.img） | `out-artifacts.tsv:22` **pending（禁删）** |
| C10 | `backup/{fw 782 M, stock-259 247 M, stock-elden 262 M, avf 249 M}` + `backup/{gpt,gpt-20261031,lun4-gpt-20261101,misc,slot-probe,rawdump.img,sde-gpt-{head,tail}.bin,vbmeta_a-orig,vbmeta_b}` | ≈ 1.8 G | 原厂固件子集 / 双槽原厂件 / GPT 主备表 / EDL raw dump / vbmeta | manifest 全部为 **KEEP-CRITICAL / KEEP-REF**，逐行有 keep_reason |
| C11 | `wt/fastrpc-sensorspd-test` | **4.5 G** | **git worktree 本体**（搬树 = 破 worktree 登记） | `archive/20261219-reports-old/repo-slim-exec-20261129.md` §0-3：上轮已裁定「保留三棵树」，只归档过 `vmlinux*` 中间件（同类再用同法可回收 ~2.9 G） |
| C12 | `~/elden-cache/build/`（`build/` symlink 目标） | **62 G** | 各线内核构建树 | **硬约束**：删前必须有 bundle 结论（AGENTS.md + `RESOURCES/README.md §3.3 B1`）。`replay-20261129`（16 G）是 `patches/current-tree` 指向的现役树，`daily`（3.9 G）是在役日常线 |
| C13 | `~/elden-cache/src/geekidos-linux`（8.2 G）+ `external`（3.5 G） | 11.7 G | 内核源树 / 外部树 | §5d 的 15 行「源树暂不可核」就是靠它；`versions/layout.tsv` 登记 |

**C 档合计**（仓内可计部分，不含 C1 幻影与 C12/C13 仓外）：**≈ 28.6 G**；加仓外 73.7 G ⇒ 与项目总足迹 130 G 吻合。

---

## 4. ⚠ 最要紧的一条：`backup/out-history-20261105/` 台账在、盘上不在

| 项 | 读数 | 命令 |
|---|---|---|
| 台账声明 | `versions/backup-manifest.tsv` 第 26 行：`backup/out-history-20261105 | 8134336119 | KEEP-CRITICAL | vk账闸: 114件均在 versions/vk-kernel-identity.tsv 有行; 台架不可复跑` | `grep out-history versions/backup-manifest.tsv` |
| 盘上 | **不存在**：`ls -d backup/out-history*` 只回 `backup/out-history-20261121`（82 M，内含 1 个 `p2-minbase-20261118/`） | `ls -d backup/out-history*` |
| 全盘搜 | 深度 5 内 `/` 无命中；伴生 `ARCHIVE.tsv` / `ROLLBACK.sh` 在 `~/` 深度 4 内也无命中 | `find / -maxdepth 5 -name out-history-20261105 -not -path '/proc/*' -not -path '/sys/*'` |
| 门禁已判红 | `bash scripts/doctor/05-vk.sh` 出 **21 条 `[FAIL]`**，其中一条原文：「**身份表有行但镜像文件缺失且未登记退役（真丢件；若是按计划删除，先补 `versions/vk-kernel-identity-retired.tsv`）→** …」共 **109 个名字**，且 109/109 都在 `versions/out-images-sha256-20261105.tsv`（124 数据行）里有行 | `bash scripts/doctor/05-vk.sh 2>&1 \| grep 真丢件` |
| 为什么文档没发现 | `scripts/check-doctor.sh:21` 把 `05-vk.sh` 标成 **[全量]**（fast 档不跑）⇒ INDEX §0 反复书写的「`check-doctor --fast` FAIL=0」**不与它冲突，但也覆盖不了它** | `grep -n '05-vk' scripts/check-doctor.sh` |
| 时间线 | `reports/disk-cleanup-20261116.md §3.2` 实测 8.13 G / 114 件「无可删项」；`archive/20261219-reports-old/disk-audit-20261126.md:43` 仍点名列其中 2 个文件 ⇒ **至少存续到 2026-11-26**；之后无任何报告记录其删除 | — |

**这是本 lane 唯一 P0。需 L0 裁决三选一**：
(a) 该目录实际已被某轮删除（谁、什么时候、为何无记录）⇒ 应补 `versions/vk-kernel-identity-retired.tsv` 109 行 + 更正 manifest / `TASKS/G1.md:5` / `RESOURCES/README.md:168`；
(b) 它被移到了仓外/别的盘（本 lane 只搜到深度 5，`~/elden-cache` 与 `backup/` 全扫过，未见）⇒ 需给出新路径；
(c) 结论未定 ⇒ 至少把「全量档 `05-vk.sh` 的 21 条 `[FAIL]`（含本条『真丢件』）」与 §0 的「`--fast` FAIL=0」口径差异写清。

> 注：本 lane **未**跑 `scripts/vk-identity.py`（项目硬规则），因此**没有**重生成身份表；上表 109 个名字是 05-vk 现读的现状，不是本 lane 算的。

---

## 5. 顺带查：`.git` / tracked 大文件 / 台账 vs 磁盘差集

| 项 | 读数 | 命令 |
|---|---|---|
| `.git/` | 893 M（`size-pack 880.17 MiB`，6 packs，`in-pack 551888`，`count 641`，`garbage 0`） | `git count-objects -vH` |
| 是否部分克隆（决定能不能 repack） | **否**（`remote.origin.promisor` / `partialclonefilter` 均未设）⇒ `PITFALLS #649`「`blob:none` 部分克隆 repack 反向膨胀」不适用，但 repack 属独立立项，**本轮不动** | `git config --get remote.origin.promisor` |
| tracked 大文件 Top20 | 最大 = `reports/artifacts/droidloom-real-ime-20261126/org.fossify.keyboard_14.apk` **17 M**；次 = `reports/artifacts/uefi-retest2-…/grubaa64-arming-v7.efi` 9.1 M；其余 ≤ 5.9 M（`archive/artifacts/*.tar.zst` 一批 2.6–2.7 M）。**无 50 M+ 单件** | `git ls-files -z \| xargs -0 du -h \| sort -h \| tail -20` |
| tracked 各目录字节 | `reports/` 64.0 M · `archive/` 57.9 M · `assets/` 4.2 M · `.pi/` 2.2 M · `SESSIONS/` 0.38 M ⇒ **`reports/` 1.7 G 里只有 64 M 入库**，其余是 artifacts 二进制/日志（`.gitignore:182-206`） | `git ls-files -z -- <dir> \| xargs -0 du -cb \| tail -1` |
| `versions/out-artifacts.tsv` 覆盖率 | 台账 29 行 → 盘上存在 15 个；**`out/` 实际有 204 个目录 ⇒ 189 个无台账行，合计 5.42 G** | `comm -13 <台账> <ls -d out/*/>` |
| 台账行但磁盘缺（out/） | 8 个 superseded 目录已不在盘：`.work-rootfs-20261118`、`android-min-20261118`、`android-slim-v2b-20261119`、`android-slim-v3-20261119`、`modstage-vk163`、`modstage-vk172`、`p2-minbase-20261118`、`stage-debian`（= 上轮 B/A 批已归档或已删，台账未标） | 同上 |
| `versions/backup-manifest.tsv` 覆盖率 | 36 行 vs 盘上 40 项：**manifest 有、盘上无 5 项**（`boot_a-pre-uefi-20261108.img` 标 DELETE 属正常、`git-history-rewrite-20261103`/`git-repair-20261105` 空目录 DELETE、`f2fs-migrate-20261025-*` 通配已展开成 3 个实名目录、**`out-history-20261105` 见 §4**）；**盘上有、manifest 无 10 项**（`artifacts-slotattr-20261119`、`b9-20261113`、`bootslot-b-archive-20261129`、`bootslot-b-archive-20261129-zst`、`f2fs-migrate-20261025-2100{49,42,51}`、`migration-20261102`、`out-history-20261121`、`pre-esp-flash-20261124`、`wt-archive-20261129`） | `comm -23/-13`（LC_ALL=C sort 后） |
| `.pi/trash` | 48 K，仅 `2026-11-30-apk-gui-duplicate/`；**受 harness 保护，agent 删不动**（`RESOURCES/README.md §3.3 B4` = 用户裁定「不用清理」） | `ls -la .pi/trash` |

---

## 6. 汇总体积

| 档 | 真实可回收 | 构成 | 前置 |
|---|---|---|---|
| **A 可删** | **≈ 2.0 GB** | A1 sysroot-trixie.dirty 1.2 G + A2 git-history-rewrite-20261112 789 M + A4 logs 三批 404 M（A3 仅 ~18 M） | A2 需 bundle 覆盖证明；A4 建议先 zst |
| **B 可归档** | **≈ 2.9 GB**（压后 ≈ 0.4–0.5 G 实占） | B1 `reports/artifacts/uefi-*` 1.4 G + B2 logs 余 232 M + B3 bootslot-b 未压重复 166 M | B1 留文本三件 + `BootShim.bin`；B3 只裁未压重复体 |
| **A+B** | **≈ 4.9 GB footprint** | — | 全走「先证/先压」 |
| **C 必须留** | 仓内 ≈ 28.6 G + 仓外 73.7 G | 见 §3（C1 是幻影，不计） | — |
| **本轮判定不可回收** | `~/elden-cache/build` 62 G（需 bundle 立项）、`.pi/sessions` 1.1 G（用户挂起）、`SESSIONS/archive` 127 M（用户挂起）、`backup/official-rom` 16 G（KEEP-REF） | — | 见 §2/§3 |

> **一句话**：仓内真正能靠「删/压」拿回的只有 **≈ 5 GB（/ 的 0.8%）**。最大单块在仓外 `~/elden-cache/build`（62 G）与 `backup/official-rom`（16 G），两者都不属「删」而属「bundle 立项 / 外置」，本轮只登记不改。

---

## 7. 本 lane 未做/判不了

- **没跑** `scripts/out-archive.py`（连 dry-run 也没跑，避免任何写路径）；`out/*.img` 的归档口径直接引上一轮 dry-run（`archive/20261219-reports-old/repo-slim-candidates-20261125.md` §1④：24 件 → 归档 10 件 735.7 MiB，同盘 rename 净释放 0）。
- **没进 `build/` 任何树内部**做「哪棵可删」判定 —— 按硬约束只给体积。
- `reports/artifacts` 的 421 个目录**未逐目录判 SSOT 引用**（只按命名批次分类）；B1 若要执行，需先跑 `scripts/doc-assets-allowlist.txt` 口径的引用检查（`check-doc-assets`），否则会重演上轮 B 批「历史文档引用 → 门 FAIL」。
- `assets/android-20261119`（319 M）与 `packaging/debian`（509 M）**语义未核**，只列体积，不算候选。

---

## L0 裁决与执行（2026-12-04 13:4x，父代理）

| 档 | 项 | 裁决 | 执行读数 |
|---|---|---|---|
| A1 | `out/sysroot-trixie-arm64.dirty-20261129`（1.2 G，台账 superseded） | **删** | `rm -rf` 已执行；`versions/out-artifacts.tsv` 该行同步移除（`out-status.py --check` ⇒ `账本 23 条 … 禁删类失踪 0`，rc=0） |
| A4 | `logs/{a-slot-forensics,uefi-flashed}-20261121` + `logs/forensics-20261120-2210`（404 M，gitignored、不可再生） | **先归档再删** | `logs/archived-20261204/forensics-20261120-21.tar.zst` = **116,874,717 B**（38 条目 = 12+16+7 文件 + 3 目录，`zstd -t` 通过、`tar -t | wc -l` = 38）；原件已删 |
| A2 | `backup/git-history-rewrite-20261112`（789 M） | **暂不删** | 判据未成立：未做 `git bundle list-heads` 覆盖证明；`backup/git-slim-20261113` 是现役 git 备份唯一真源 ⇒ 证不了覆盖就不动 |
| A3 | `out/sysroot-sid-arm64.bak-20261203`（表观 2.6 G，真实 ≈18 M） | **不删** | 低收益、防误记账：它 32 639/32 873 文件与 live 侧同 inode，`du` 的 2.6 G 是共享块重复计数，**不得当空间来源** |
| B 档 | 已归档 2.9 G 候选（`wt/`、`build/` 下 tree 等） | **未动** | `build/` 需 bundle 结论；`wt/` 属上轮 `archive/20261219-reports-old/repo-slim-exec-20261129.md` §C 范围，另轮做 |

盘面：删除前后 `df -h /home` = 658 G→**656 G** 已用、232 G→**234 G** 可用（省 ≈1.6 G：1.2 G 直删 + 0.4 G 日志 − 0.11 G 归档）。
