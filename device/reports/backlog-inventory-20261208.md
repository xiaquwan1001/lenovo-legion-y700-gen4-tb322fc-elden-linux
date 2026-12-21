# 现役待办盘点（lane D · 2026-12-08）

> 只读盘点，未改任何台账/SSOT，未发信，未碰设备（全程零上机）。
> 配套机读表 = `reports/backlog-inventory-20261208.tsv`（7 列 `id,item,status,blocker,autonomous,next_command,pointer`，**61 行**）。
> 所有计数都由本文件「二、」里的命令当场跑出，不是记忆值。指针列每行都做过「文件存在 + 行号在界内 + 行非空」机检（61/61 pass）。

## 一、三个计数（+ 三个补充源）

| 源 | 计数 | 命令 |
|---|---|---|
| `TASKS/NEXT.md` §4.0a 状态**非 ✅** 的行 | **20** | `awk -F'\|' 'NR>=106 && /^\| \*\*T/ {if ($4 !~ /✅/) c++} END{print c}' TASKS/NEXT.md`（表内共 56 行；非 ✅ 的 20 行 = 🟡 18 + ⏸ 1 + 🟢 1） |
| `TASKS/HUMAN.md` A/B/C 三段**未标 ✅** 的行 | **13** | `grep '^| \*\*H' TASKS/HUMAN.md \| grep -vc '✅'` ⇒ **12**（H1/H17/H18/H20/H9 已带 ✅ 被扣掉）；**+1 = H13**（子步骤有 ✅「linux-fsdevel 订阅已完成」但整行未完成：末封 ping 仍等 H16 放行）⇒ **13** |
| `.pi/pending/ledger.jsonl` **`state != done`** 的条目 | **19** | `python3 -c "import json;print(sum(1 for l in open('.pi/pending/ledger.jsonl') if l.strip() and json.loads(l)['state']!='done'))"` ⇒ 19（open 13 / blocked 4 / cancelled 2） |
| （补充）`TASKS/UPSTREAM.md` §7 阶段 ∈ {在飞,等回复,备料,缺口} | **34** | `python3`：切 `^\| \*\*` 行取第 2 格，Counter ⇒ 在飞 16 / 备料 9 / 等回复 5 / 缺口 4（其余 已裁 7 / 撤回 2 / 合入 2） |
| （补充）`out/mail-20261209/CALENDAR.tsv` 日期 ≥ 2026-12-08 | **9**（其中 1 行 `CANCELLED` = ping-05，有效 **8**） | `awk -F'\t' '$2>="2026-12-08"' out/mail-20261209/CALENDAR.tsv \| wc -l` |
| （补充）`TASKS/next/T*.md` 带 ★ 未收口块 | **7 命中 / 5 份仍开放** | `grep -l '🟡\|⏸\|❌' TASKS/next/T*.md` ⇒ T105/T37/T51/T69/T79/T88/T95；逐份看最后一块：T37/T51/T69/T79/T88 仍带未收口待办，T95/T105 的命中是过程行/矩阵行 |

**并集（去重前 → 去重后）**：主源线索 `20 + 13 + 19 + 9 = 61` 条 → 按 id 合并（同一件事多来源只留一行，**12 条线索被并入已有行**，例：日历 4 封 ping→B1/B2/M11/coresight-P、H13→M11、H9→T41、H5→T86、H7→T80、H3/H4→T88、B10→B17）⇒ 四源并集 **49 行**；再并入 §7 里**不在四源中**的 12 个上游对象（M3 / M4 / M6 / M8 / G-E2 / N2 / N3 / N4 / APSS-WDT / phosh!2013 / stevia#28·57 / stevia layout）⇒ **tsv 61 行**（49 + 12 = 61）。`TASKS/next/T*.md` 那 5 份开放件是 §4.0a 行的原文载体，不新增行。去重是「按 id」做的，不是按文件行；**61 这个数字与线索数 61 雷同纯属巧合**，勿当等式用。

**注意两处 id 撞车（源文档自身问题，非本次合并引入）**：`UPSTREAM.md:112` 与 `:118` 都叫 **G-E3**（前者 GTK3 text-input-v3，后者 Novatek NT36536 触屏）；tsv 里分别记为 `G-E3a` 与 `T86`（后者已与 §4.0a 的 T86 合并）。

## 二、blocker 分布（tsv 61 行）

| blocker | 条数 | 前 3 条 id |
|---|---|---|
| `external`（等维护者/上游发版/频门） | **25** | M3-DTS、M3、M4 |
| `human`（等放行/裁定/真手指/登录） | **19** | B1、B2、M11 |
| `none`（主机侧即可推，无外部前置） | **10** | T69、T74、T89 |
| `device`（需设备窗/上机） | **7** | H8、H14、T76 |

`autonomous=yes`（拿了就能开工、不需人点头也不需上机）= **24 / 61**；`no` = 37。
数据来源：`awk -F'\t' 'NR>1{print $4}' reports/backlog-inventory-20261208.tsv | sort | uniq -c`。

**盘点撞出的口径矛盾（5 处，Lane C 可复用；本 lane 只记不改）**

1. `UPSTREAM.md:63`（M3 dwc3 v17）写「未排期 ping」，而 `CALENDAR.tsv` 已排 ping-04 = 12-16。
2. `UPSTREAM.md:68`（M6 DSI-PHY）写「无排期外发」，而 `CALENDAR.tsv` 已排 ping-06 = 12-12。
3. `UPSTREAM.md:111`（G-E2 aw86937）写「12-08 发 v4 ping」，而 ledger `B12` 判 ping-05 **撤销**、`CALENDAR.tsv:4` 该行 `CANCELLED` ⇒ 该行口径已死。
4. `UPSTREAM.md:62`（M2）与 `HUMAN.md:42`（H13/M11）仍写 **12-09 / 12-15**，而 `CALENDAR.tsv` 尾注（12-08 第六十二轮）已整体 +2 天 ⇒ A2=12-11、P3=12-13、pstore=12-17。
5. `NEXT.md:147`（T86）写「余 = 真手指 evtest」，`HUMAN.md:29`（H6）自标「⚠ 2026-12-08 盘点标记过期：G1-38 正文已否定该动作，处置待裁决」⇒ H6 是「待裁决」不是「待执行」。

## 三、下一轮可自主推进 top 5（无外发、无上机、无放行）

| # | id | 一句话 | 首条命令 | 验收判据 | 预计 |
|---|---|---|---|---|---|
| 1 | **T82 / D07** | 自造唯一「无上游承载」的缺 schema（`wcn7861-bt` binding），把 pure-upstream 诊断往下推 1 条 | `bash scripts/gate-board-dts-pure-upstream.sh` | run C 诊断 40 → **39**，run A 无回归（仍 1）；`--selftest` rc=0；台账 `versions/dt-conformance-ledger.tsv` 该行状态更新 | 1.5–2 h |
| 2 | **T74** | 把 `wp_navigation_intent_v1` interface XML RFC 定稿（草案已在树，缺的是规范自检 + 提交稿） | `wayland-scanner client-header patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v1.xml /tmp/t.h` | scanner 三连（client-header / server-header / private-code）全 rc=0；`README-rfc.md` 补齐 7 组查重结论；产出可直接投的 RFC 文本（**投递仍需 §7 呈批**） | 1–2 h |
| 3 | **T107** | ATL OpenSLES 面「shim 转正」：把默认链 1→5 的 step 5 判据跑成常态门 | `bash scripts/atl-p0-build.sh --step 5` | `--check` 缺项=0 / rc=0；默认链 1→5 全绿；阴性对照（撤掉 libopensles）必红 | 0.5–1 d |
| 4 | **B13** | 把 U1 a 槽 SUSFS root 内核的**唯一现存源**（GitHub artifact，有保留期）下载归档 + 记 sha256 | `gh api repos/xuqianhui/tb322fc-r2-kernel-public-build/actions/artifacts --jq '.artifacts[]|{name,size_in_bytes,expired}'` | `out/`（或 `~/elden-cache`）落 65 490 924 B 件 + `sha256` 记账行；台账 B13 转 done；随后可 disable workflow | 30 min |
| 5 | **T69** | GPU/内核差量落地：3 枚已 `git apply --check` 通过的草案真编一次（此前「未编译、未上机」） | `git -C /tmp/w740 log --oneline -1 && ls archive/20261219-reports-old/t69-gpu-rc4-replay-20261203.md` | 草案对基树 `git apply` rc=0 + 单对象编译 0 warning；`a8xx_catalog.c` 删除行数与台账 A 类一致（~330 行的对应子集） | 3–4 h |

备选（同样可自主，排在 top 5 之后）：**G-E3a**（查上游 GTK GitLab 是否已有 `show_input_panel()` issue，30–45 min，只读）、**stevia layout/0006**（投前草稿 + 自检，1–2 h）。

## 四、需人 / 需设备的合并清单（26 行 = human 19 + device 7）

### A. 需人（放行 / 裁定 / 登录 / 真手指）——tsv 里 human 共 19 行，H16 一条覆盖 4 行 ⇒ 下面 15 条

1. **H16** 一次性放行四封 ping（同一条放行覆盖 4 行：**B1** 12-11 A2、**B2** 12-13 P3、**M11** 12-17 pstore、**coresight-P** 12-18 coresight）— `TASKS/HUMAN.md:19`。
2. **B17** wcn7861-bt v5：`send-approval --request` → `--approve`（#1 走现案、12-15 已拍）— `.pi/pending/ledger.jsonl:41`、`TASKS/HUMAN.md:21`（H19）。
3. **H3** 放行 salsa 外部写修 Mobian CI（`--host-arch`）— `TASKS/HUMAN.md:17`。
4. **H2** D9 arm-smmu：已判 HOLD 不投，**要不要重启此线**要一句裁决（重启前须先有 reproducer）— `TASKS/HUMAN.md:16`。
5. **H6** OSK 四类真人样本：该行自标「⚠ 盘点标记过期（G1-38 正文已否定该动作），处置待裁决」⇒ 先裁「做/不做」— `TASKS/HUMAN.md:29`。
6. **G-E2** aw86937：UPSTREAM 写「12-08 发 v4 ping」与 ledger B12「已撤」冲突 ⇒ 先裁该行要不要关 — `TASKS/UPSTREAM.md:111`。
7. **T37** phoc `!829` 归档复核 + `#125` 搬运两处待裁 — `TASKS/NEXT.md:132`。
8. **T79** `phoc#125` 搬运/关 MR + `stevia#127` 回帖草稿放行 — `TASKS/NEXT.md:134`。
9. **T80** 撕屏取证 + 音色听感（= H7）— `TASKS/NEXT.md:135`、`TASKS/HUMAN.md:30`。
10. **T85** fd.o #343 notes 匿名 401 ⇒ 需登录复核 — `TASKS/NEXT.md:146`。
11. **T88** P5 resend 13 件 + droid-juicer `!46` 追加（= H4）/ 与 H3 同源 — `TASKS/NEXT.md:149`、`TASKS/HUMAN.md:18`。
12. **T105** ATL 8 条先决决策余 6 条 + 上游 issue/MR 需批准 — `TASKS/NEXT.md:39`。
13. **T107** 上游缺口 issue/MR 需批准（与 top5 的 shim 转正解耦）— `TASKS/NEXT.md:167`。
14. **T41** Mobian #61：等维护者选 7.2/7.3；投 MR 时的形状需人点头 — `TASKS/NEXT.md:119`、`TASKS/HUMAN.md:39`（H9）。
15. **N4** tplg 投 linux-firmware **前需裁许可证**（备料可自主）— `TASKS/UPSTREAM.md:115`。

### B. 需设备（建议一次设备窗按此序清 7 条）

1. **H14** 计划内重启验 `mtu 1400` + NM dispatcher 持久化（~2 min）— `TASKS/HUMAN.md:32`。
2. **H8** 物理重启许可（常设）— `TASKS/HUMAN.md:31`。
3. **T86 / H5** nt36536 触屏真手指 `evtest`（~5 min）— `TASKS/HUMAN.md:28`、`TASKS/NEXT.md:147`。
4. **T76** 真手指触摸链 / OSK layer（设置交互余项）— `TASKS/NEXT.md:140`。
5. **T83** BDF 判定需先改内核再重做容器，改完必须上机复验 — `TASKS/NEXT.md:144`。
6. **D7** droidloom 58 复测（#74/#79 + resize 修法），需 base > 0.1.0-49 — `.pi/pending/ledger.jsonl:25`。
7. **APSS-WDT** 备料需上机只读 devmem 守门后才按 §7 投 — `TASKS/UPSTREAM.md:76`。

### C. 只等外部（agent 每轮现查，不需你动手；25 行里的其余 24 行）

`M3-DTS`（等 Bjorn 取件，12-15 复查）· `M3`/`M4`/`M6`/`M8` · `G-E2`（口径见 A-6）· `T41`/`T67`（等 #61 与 MR 落点）· `T73`（等 #79 作者）· `T95`/`T109`/`T110`/`M-phosh-2013`/`T84`（等评审）· `N2`（等 dri-devel）· `N3`（随板 DTS）· `B8`（等 panel core v4/follow-up 答复）· `B16`（等 elden-dts v13 落地）· `C1`/`B5`（等上游 base 代次）· `D4`（H17 已裁「无需订阅」⇒ 改表关账）· `H10`（等 droidloom 新 base）· `B15`/`B14`（等频率门）。
逐条首条命令都是 `python3 scripts/comm-monitor.py --since <该行最新代次日期>Z`（六面只读巡检：不发信、不碰设备）。

## 五、诚实标注

- 本文件**没有**为任何行背书「已完成」；`B3` / `B7` 两条 ledger 行保留在 tsv 里但标「已撤·不动作」，因为它们 `state=cancelled ≠ done`，保留才让计数可复核。
- `T56` 在 §4.0a 里是 🟢「已结项（事实消解）」，按「状态非 ✅」被计入 20 行——它是**结项后余「等维护者」**，不是新增待办。
- `T108` / `T57` / `droidloom 61 转正` / `WCN7861 v3 退役` 等已在源文档标收口，未进 tsv。
- **门读数（本 lane 实测，命令照抄可复跑）**
  - `~/.pi/agent/bin/docs-health --brief` ⇒ `0 FAIL / 0 WARN / 0 NOTE · 184 个文档 · 16 个项目`（**与开工基线一致，本 lane 未引入新 FAIL**）。
  - `bash .pi/plans/2026-12-08-仓库重整批次4/gate.sh` 的 D 段 ⇒ `[ok] reports/backlog-inventory-20261208.tsv 数据行 61 ≥ 10`、`[ok] reports/backlog-inventory-20261208.md 12319 B`；同一段里 `doc-drift4*` / `repo-slim4*` 报「不存在」= lane B/C 尚未落盘，不属本 lane。
  - `python3 scripts/reports-index.py --check` 与 `scripts/reports-orphan-check.py --check` 当前**都 rc=1**，原因只有一个：本轮新增报告还没进生成式索引（孤儿清单里就 1 篇 = 本文件的 md）。**收口动作 = L0 跑一次 `python3 scripts/reports-index.py`（会重写 `reports/README.md`），两项同时转绿**；两个报告都属同一批，勿单为某一 lane 单独改索引。
  - `scripts/check-doctor.sh --fast` 开工时 = `FAIL=1 WARN=1`（唯一 FAIL = 计划目录 `gate.sh` 缺 `+x`，非本 lane 产物）；盘点进行中再测 = `FAIL=10 WARN=1`，新增 FAIL 全部来自 **lane B 并行动作**（`wt/*` 5 个 worktree 已移除 ⇒ 旧登记行判「路径不存在」；`backup/official-rom-15.10.259` 的 `lenovocust_1.img`/`super_3.img` 已按 B 的计划压缩/移走）⇒ **不是 lane D 引入，读数时须写明是并行窗口**。
