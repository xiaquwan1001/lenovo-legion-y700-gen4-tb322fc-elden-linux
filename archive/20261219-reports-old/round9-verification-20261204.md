# 第九轮独立复核 lane H（reviewer，非产出方）— A / B / E / F / G

> 复核对象：本轮已收的 5 条 lane（A 通信+bot、B 上游件、E 精简+文档、F `:0` 泄漏门、G 云盘入账）。
> **lane C（T105 P1）仍在飞 → 不在本报告审查范围内**，其产物只作为「gate 红源归因」的旁证出现。
> 性质：**只复核、不改任何产物**。本文件是本 lane 唯一写入。

## ① 方法与环境

| 项 | 读数 |
|---|---|
| 时间 | 2026-12-04T14:07–14:13 CST（+08:00） |
| HEAD | `612d4ddd443b40d03c07d2c62c0926fc092dd201`（= 第八轮末，本批全部改动未提交） |
| gate | `bash .pi/plans/2026-12-04-第九轮-派发/gate.sh`（全跑，无 `--lane`） |
| 抽样 | 每 lane 独立重跑 2–4 条数字（不看报告，自己敲） |
| 硬约束遵守 | 零外发（无 send-email/push/glab/gh 写/`send-approval.sh`/`curl -X POST`）；零设备（无 ssh/adb/fastboot）；未改任何既有文件；未跑无参 `scripts/vk-identity.py`；**未用 `pkill -f`/`pgrep -f`**（阴性控制 = 记录 pid + `kill -TERM -- -<pgid>`，收尾 `ps -p` 现查已清零）；云盘未做任何调用（写入痕迹只从仓内产物 + lane 报告声明判，见 §3 caveat）。 |

gate 复跑命令与两种结果：首跑（14:07，lane C 报告尚未落盘）**rc=1**（MISS = TASKS + lane C 缺件）；二跑（14:10，lane C 报告已落盘）**rc=1**，全文件只剩 **1 条 MISS**（见 §3）。

## ② 逐 lane 抽样（命令 + 原始输出 + 与报告 claim 是否一致）

### lane A（通信 + bot 评审）

| # | 我跑的命令 | 原始输出 | 报告 claim | 一致？ |
|---|---|---|---|---|
| A-1 | `timeout -k 5 300 python3 scripts/bot-review-check.py --self-test` | `[selftest] 39/39 PASS`，rc=0 | `bot-review-sweep-20261204-d.md:17/113` = **39/39 rc=0** | ✅ |
| A-2 | `curl -sS --noproxy '*' https://patchwork.kernel.org/api/1.2/patches/15052888/` | `msgid= <20261204040332.175830-1-xiaqinghuan@mail.ustc.edu.cn>` / `state= new` / `name= [v3] drm/panel: skip enable after a failed prepare` | 报告 `:50` = patchwork **15052888**、MID `<20261204040332.175830-1-…>`、`state=new` | ✅ |
| A-3 | `wc -l versions/bot-review-handled.tsv` | `116` | 报告 `:43` 写「115 行」（append 前）、`:65` 写「第 116 行」已登记 | ✅ 数字自洽；但**台账树内 delta 实为 +2 行**（见 §4 P2-03） |

### lane B（上游件可发性 / T103）

| # | 我跑的命令 | 原始输出 | 报告 claim | 一致？ |
|---|---|---|---|---|
| B-1 | `timeout -k 5 300 bash scripts/send-preflight.sh --self-test` | `self-test 5/5 ok: BASELINE.tsv tree_ref=drm-misc@drm-misc-next …`，rc=0 | `preflight-tree-ref-accept-20261204.md:39` = **5/5 rc=0** | ✅ |
| B-2 | `ls -d ~/elden-cache/src/drm-misc-next` + `git -C … rev-parse --short=10 HEAD` | 目录存在；HEAD `a5646fb87c` | 报告 `:51` / `panel-v3-send-rereview:6` = HEAD `a5646fb87c1c70c9…` | ✅ |
| B-3 | `git diff --quiet -- patches/upstream/` | 无输出（diff 空 = 冻结） | gate `在飞补丁冻结` ok；`patches/**` 未动 | ✅ |

### lane E（精简 + 文档）

| # | 我跑的命令 | 原始输出 | 报告 claim | 一致？ |
|---|---|---|---|---|
| E-1 | `timeout -k 5 240 du -xsh .` | `54G .` | `LANE-E-slim.md` §0 = 仓内 **55 G**、`out/` 18 G | ⚠ 差 1 G：`out/` 现 17 G = L0 已按 lane E 的 A1 删除 1.2 G sysroot（该文件 §「L0 裁决与执行」已记 `rm -rf` 已执行）⇒ 数字为删除前口径，**不算漂**（见 §4 P2 备注，无 finding） |
| E-2 | `ls -d out/sysroot-trixie-arm64.dirty-20261129 logs/a-slot-forensics-20261121` | 两条均 `No such file or directory` | 同文件 A1/A4 = 已删；`versions/out-artifacts.tsv` 该行已同步移除 | ✅ |
| E-3 | `zstd -t logs/archived-20261204/forensics-20261120-21.tar.zst` + `tar -tf … | wc -l` | `…: 421406720 bytes`，rc=0；tar 条目 **38** | 同文件 = `116,874,717 B`、`zstd -t` 通过、`tar -t | wc -l` = **38** | ✅（我 `ls -l` 实测 116,874,717 B，与报告逐字节一致） |
| E-4 | `timeout -k 5 180 python3 scripts/out-status.py --check` | `[ok] 账本 23 条（active 1 / verified 5 / superseded 9 / pending 8）… 禁删类失踪 0`，rc=0 | 同上 | ✅ |

### lane F（`:0` 泄漏门）

| # | 我跑的命令 | 原始输出 | 报告 claim | 一致？ |
|---|---|---|---|---|
| F-1 | `timeout -k 5 120 python3 scripts/doctor/45-user-display-leak.py --self-test` | `反作弊自检通过（17/17）`，rc=0 | `gate-user-display-leak-20261204.md:12/93` = **17/17** | ✅ |
| F-2 | `setsid env WAYLAND_DISPLAY=wayland-0 DISPLAY=:0 ANDROID_DATA=/home/xuqianhui/y700-elden/out/atl-fake sleep 40 &` → 跑门 | 门 **rc=1**，首行 `[FAIL] A1 泄漏：pid=477827 exe=/usr/lib/cargo/bin/coreutils/sleep cwd=/home/xuqianhui/y700-elden env{WAYLAND_DISPLAY=wayland-0 DISPLAY=:0} provenance=②ANDROID_DATA=/home/xuqianhui/y700-elden/out/atl-fake（ATL harness 变量指向项目路径）` | 报告 §5 A1 阳性对照 `:105` 逐字同形（其 pid=4046491） | ✅ |
| F-3 | `kill -TERM -- -477827`（连同 setsid 组）→ 再跑门 | `ps -p 477827` 空；门 **rc=0**，无 FAIL | 报告 `:116` A1 会绿 | ✅（我的夹具进程已清零，未用 `pkill -f`） |
| F-4 | `grep -c '45-user-display-leak.py' scripts/check-doctor.sh` | `3`（L61 说明 / L78 `ALL` / L121 `FAST`） | 要求 ≥3（说明 + ALL + FAST） | ✅ |

### lane G（云盘入账）

| # | 我跑的命令 | 原始输出 | 报告 claim | 一致？ |
|---|---|---|---|---|
| G-1 | `timeout -k 5 300 bash scripts/doctor/05-vk.sh` | `grep -c '\[FAIL\]'` = **20**；L30 `[warn] 云盘归档 109 件（本地已删，可在 backup/out-history-20261105 ⇒ pan:backup/archive-20261203/y700-out-history-20261105.tar.zst 恢复；台账 versions/offsite-archives.tsv…）` | `offsite-ledger-20261204.md:5/49` = FAIL 21→**20**、新增该 WARN | ✅ |
| G-2 | `grep -c 'offsite:' versions/vk-kernel-identity-retired.tsv` | `110`（= 1 条注释 `:19` + **109 条数据行**；`grep … | grep -vc '^#'` = 109） | 报告 `:14` = 追加 **109 行** | ✅（「109/110」= 109 数据 + 1 注释，核对成立） |
| G-3 | `git diff --stat versions/vk-kernel-identity.tsv` | 空 | 报告 `:120` = 身份表**未重生成**（`git diff` 为空） | ✅ |
| G-4 | `timeout -k 5 180 python3 scripts/vk-identity.py --self-test` | rc=0（末行 `… skip` 清单） | 报告 §0 = selftest 6→12 用例、rc=0 | ✅ |

## ③ gate 全跑读数与红源归因

```
$ bash .pi/plans/2026-12-04-第九轮-派发/gate.sh
… lane A 段：need/has/self-test 全 ok …
MISS: TASKS 状态行被改（只许 L0）        ← 唯一 MISS（/tmp/gate9.log:8）
… lane B 段：3 报告 + `5/5` + `undeterminable` + `checkpatch` + `drm-misc-next` + `在飞补丁冻结` 全 ok …
… lane C 段：atl-run.sh 语法 + t105-atl-p1 三断言 全 ok（该 lane 不在审查范围）…
== gate all rc=1
```

**rc=1；唯一红 = lane A 段的 `git diff --quiet -- TASKS/NEXT.md TASKS/UPSTREAM.md TASKS/G1.md TASKS/G2.md`。** 该断言是对**四个文件的合并 diff**，按作者拆开（`git diff --name-only -- TASKS/` = `TASKS/G1.md`、`TASKS/NEXT.md`、`TASKS/dim/D10.md`；`UPSTREAM/G2` 无 diff ⇒ `git diff --quiet -- TASKS/UPSTREAM.md TASKS/G2.md` 通过）：

| 命中文件 | mtime | 作者归属 | 证据 | 判定 |
|---|---|---|---|---|
| `TASKS/NEXT.md`（1 行：T103 `🟡`→`✅ 结项（推导 + 三反例实测）`） | 13:30:49 | **L0 自己** | 状态行归 L0（PLAN §0）；内容 = lane B 报告（13:28:53 落盘）的 T103 建议改法，NEXT.md 写于其后 2 min；lane A/B 报告均声明未动 NEXT.md | **不是 lane 越界** |
| `TASKS/G1.md`（5 行：`② backup/out-history-20261105` → 「本地已删、在云盘」） | 13:55:32 | **lane G** | 其 `offsite-ledger-20261204.md` §4 表格自认（`TASKS/G1.md:5`）；§5「未碰」只列 `NEXT/UPSTREAM/G2`（**不含 G1**）；mtime 与 G 的 `backup-manifest`(13:55:28)/`retired.tsv`(13:54:02) 同窗口 | **越界（轻度/待 L0 裁定）→ P2-02** |
| `TASKS/dim/D10.md`（+1 行） | 13:44:59 | lane A | PLAN §2 明确 D10 是 A lane 台账、唯 N 例外 | **授权内** |

⇒ **红源 = L0 未提交编辑（NEXT.md）+ lane G 的 G1.md 文档指针（授权灰区）**；**lane A 不是红源**（它只动被授权的 D10.md）。lane B 段全绿。

**指令级「同一 gate 独立重跑」结果**：`gate.sh --lane b` 的 6 条断言我逐条手工复跑（§2 B-1..B-3 + 报告存在/含词）全绿；`--lane a` 除上述合并 TASKS 断言外全绿（self-test 39/39 我复跑一致）。

## ③b 越界核查（`git status --porcelain` 全量 + `git diff --stat` 逐件归属）

`git diff --stat` = 13 个既有文件 + 33 个未跟踪路径（3 份他人/本轮报告 + send-preflight 产物 + 计划目录）。逐件归属：

| 改动 | 归属 | 授权？ |
|---|---|---|
| `INDEX.md` §0 ⑨、`RESOURCES/README.md`(3 处)、`TASKS/G1.md`、`versions/backup-manifest.tsv`、`scripts/vk-identity.py`、`versions/vk-kernel-identity-retired.tsv`、`versions/offsite-archives.tsv`(新) | **lane G**（自报 §4 + §5） | 云盘入账的文档面；**G1.md 见 P2-02** |
| `scripts/check-doctor.sh`(+15：L61 说明 / ALL / FAST)、`scripts/doctor/45-user-display-leak.py`(新)、`scripts/tests/`(新)、`archive/20261219-reports-old/gate-user-display-leak-20261204.md`(新) | **lane F** | 是（门本体 + 接线三处） |
| `TASKS/dim/D10.md`、`reports/d10-monitor-20261204-d.md`、`reports/bot-review-sweep-20261204-d.md`、`versions/bot-review-handled.tsv` | **lane A** | 是（D10 唯 N 例外 + 自报台账） |
| `reports/preflight-tree-ref-accept-*`、`reports/upstream-rebase-gates-*`、`reports/panel-v3-send-rereview-*`、`reports/artifacts/send-preflight/*` | **lane B** | 是（3 报告 + preflight 产物） |
| `.pi/plans/2026-12-04-第九轮-派发/LANE-E-{slim,docs}.md` | **lane E** | 是（本 lane 产物） |
| `TASKS/NEXT.md`、`PITFALLS/README.md`(#833 索引行)、`reports/README.md`(生成器) | **L0 / 生成器**（非审查 lane） | 归 L0 |
| `versions/out-artifacts.tsv`（删 `out/sysroot-trixie-arm64.dirty-20261129` 行 + 加 `out/atl-20261204` 行） | **L0（删行，与 lane E §L0 裁决一致）+ lane C（加 atl 行）** | 不在审查 lane 范围 ⇒ 不计违规 |
| `archive/20261219-reports-old/t105-atl-p1-20261204.md`、`scripts/atl-run.sh`、`docs/…` | **lane C**（在飞，不审） | — |

**重点禁令逐条**：`patches/upstream/**` 既有文件 **0 改动**（`git diff --quiet -- patches/upstream/` 通过）✅；`versions/vk-kernel-identity.tsv` **未重生成**（diff 空）✅；`TASKS/NEXT.md`（L0）、`TASKS/UPSTREAM.md`、`TASKS/G2.md` **无 lane 改动** ✅；**云盘写入 0 痕迹** —— 全仓报告/脚本里 `rclone copy|sync|delete|move|purge` 只出现 1 处，且是**取回方法文档串**（`reports/offsite-ledger:100`，非执行）；lane G §0 自报云盘只做 `lsl`/`cat` 只读调用。
caveat：云盘远端状态本 lane **未独立核**（未做任何 rclone 调用，遵守只读/不外联口径）；「零写」结论建立在仓内无执行痕迹 + lane 自报之上。

## ④ 偏差清单

| 编号 | 严重度 | 一句话 | 证据 / 最小修法 |
|---|---|---|---|
| P2-01 | **P2** | `INDEX.md:89` 手抄的门行号错：写 `scripts/check-doctor.sh:77/110`，实际 `ALL=` 在 **L78**、`FAST=` 在 **L121** | `grep -n '^ALL=\|^FAST=' scripts/check-doctor.sh` = `78:`/`121:`。修法：`77/110`→`78/121`（这是「生成的数字不许手抄」口径的现成反例，且标了「现查」） |
| P2-02 | **P2** | lane G 改了 `TASKS/G1.md:5-8`：PLAN §0 原文是「改 `TASKS/*.md` 状态行（归 L0；`TASKS/dim/D10.md` 是本轮唯一例外）」——G1.md **不在例外清单**；不过内容是**非状态行的证据路径指针**，且本次复核任务书的禁改清单只点名 NEXT/UPSTREAM/G2（未列 G1） | 自认 + mtime 见 §3。修法（二选一，均 1 行级）：L0 认领该 hunk 并把它计入「L0 提交批次」，或把 PLAN §0 例外扩写为「D10.md + G1.md 的云盘指针行」 |
| P2-03 | **P2** | 台账 `versions/bot-review-handled.tsv` 树内 delta = **+2 行**（L115 `a03a53c6…`、L116 `b139208a…`），但 lane A 报告 §越界记「+1 行」、§④ 把 L116 说成「v3 投递侧 lane（=B）写入」；而 lane B 报告明写「`--record` 机器人台账」未做、读数 114 行 ⇒ **L116 作者无人认领**（时间戳 13:30:42 与 L0 改 NEXT.md 的 13:30:49 同秒，疑 L0 落笔） | `git diff -- versions/bot-review-handled.tsv` = 2 个 `+` 行；`nl -ba` 定位 L115/L116。修法：L0 认领 L116 并在报告里更正归属；台账内容本身合法（note 引 lane B 报告），**无需回滚** |
| P2-04 | **P2（纯排版）** | `RESOURCES/README.md:367` 本轮编辑多留一个右括号：`…A4 已删其 \`.img\`）)` | `grep -n 'A4 已删其 `\.img`）)'` 命中 L367。修法：删末尾多出的 `)` |

（无 P0、无 P1。）

## ⑤ 独立结论

**P0=0　P1=0　P2=4**

- 5 条已收 lane 的**抽样数字全部与报告 claim 一致**（A 39/39 + patchwork msgid/state、B 5/5 + `drm-misc-next@a5646fb87c` + 补丁冻结、E 38 条目/`zstd -t` ok/两目录已删/`out-status` rc=0、F 17/17 + 阴性控制 rc=1→kill→rc=0、G FAIL=20 + 109 件 WARN + 身份表未重生成 + selftest rc=0）。
- gate **rc=1 的红源是 L0 自己的 `TASKS/NEXT.md` 未提交编辑 + lane G 的 `TASKS/G1.md` 文档指针**（后者见 P2-02），**不是 lane A 越界**，也不是真缺陷。
- 真越界（未授权改动）= **0**（`patches/upstream/**`、`vk-kernel-identity.tsv`、`TASKS/UPSTREAM.md`、`TASKS/G2.md` 均零改动；云盘零写痕迹）。
- 合并 Verdict：**OK with notes**（必须先处置 P2-01..P2-04 的记账，才建议 L0 一次性提交）。

**建议 L0 处置（≤3 条）**

1. **认领 TASKS 面**：把 `TASKS/NEXT.md`（L0）+ `TASKS/G1.md`（lane G 的 5 行云盘指针）并入同一 L0 提交批次，并同步扩写 PLAN §0 例外（否则下轮 gate 的 `--lane a` 会再次因「TASKS 合并 diff」被非 A 的改动判红）。
2. **修 2 个手抄数字**：`INDEX.md:89` `77/110`→`78/121`；`versions/bot-review-handled.tsv` L116 的归属在 lane A 报告里更正（内容保留）。
3. **清排版**：`RESOURCES/README.md:367` 删多余右括号；随后 `check-doctor --fast` + `reports-index.py --check` 复跑确认仍 FAIL=0 / 0 孤儿。
