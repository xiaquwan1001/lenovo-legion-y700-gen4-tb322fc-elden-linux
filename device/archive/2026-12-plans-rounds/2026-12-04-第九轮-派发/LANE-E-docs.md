# LANE E · 文档核实偏差表（**只报偏差，不改文件**，2026-12-04 第九轮 L1）

> 性质：**只读核实**。本 lane 未改 `INDEX.md` / `TASKS/*` / `reports/README.md` / `PITFALLS/README.md` 任何一行。
> 判据口径 = 技能 `ssot-doc-drift-gates` 七条（banner/最后核实、单入口双向收录、时间权重可裁决、
> 生成的数字不许手抄、手工镜像各配 `--check`、白名单必填理由、**诚实 SKIP 绝不冒充 PASS**）。
> 每条给「文档说 X / 实测 Y / 判据命令 / 读数」。外部命令一律 `timeout -k 5`。

---

## 0. 偏差汇总

| 级别 | 条数 | 编号 |
|---|---|---|
| **P0**（台账与磁盘实物矛盾，会让复现/回滚断链） | **2** | D-01、D-02 |
| **P1**（门已红 / 单入口被破 / 本轮产物未入索引） | **4** | D-03、D-04、D-05、D-06 |
| **P2**（编号/台账覆盖/工具口径本地不一致，不阻塞） | **4** | D-07、D-08、D-09、D-10 |
| **无偏差**（核过，数字对） | 1 | N-01 |

**§0 数字是否漂**：**未漂**（见 N-01）。

---

## N-01（无偏差）`TASKS/README.md` §0 数字 ↔ 三个机检出口

| 面 | 文档说 X | 实测 Y | 判据命令 | 读数 |
|---|---|---|---|---|
| G1 | **36 / 在范围 38**（进度总览表 + 现状行两处） | 36/38（`ID 总数 40，取消 2；未完成 2`，`[✅33 🟢3 🟡2 ❌2]`） | `timeout -k 5 300 bash scripts/check-progress-counts.sh` | rc=0 |
| G2 | **10 / 13**（「未开始 0」） | 10/13（`ID 总数 13，取消 0；未完成 3`，`[✅7 🟢2 🎯1 🟡3]`） | 同上 | rc=0 |
| 口径断言 | 脚本头注「漂了就 rc=1」 | `exp = (("G1",36,38),("G2",10,13))` 全中 | `timeout -k 5 300 bash scripts/check-progress-counts.sh --selftest` | rc=**0** |
| 门禁层 | 门应绿 | 4 项全 `[ok]`（可执行/两处手写数字可抓/§0 G1 与现算一致/§0 G2 与现算一致） | `timeout -k 5 300 python3 scripts/doctor/s16-tasks-counts.py` | rc=0 |

**结论**：三处出口一致，**§0 无漂移**。注：`--selftest` 与无参运行的**标准输出逐字相同**（断言结果只体现在 rc），
别把「输出没变化」当成「selftest 没跑」——脚本 `scripts/check-progress-counts.sh:95` 的 `if mode == '--selftest'` 分支只改退出码。

---

## D-01（P0）`backup/out-history-20261105/`：三处文档说它在，盘上不存在

| 面 | 内容 |
|---|---|
| **文档说 X** | ① `versions/backup-manifest.tsv:26` = `KEEP-CRITICAL`，「vk 账闸：114 件均在 `versions/vk-kernel-identity.tsv` 有行；台架不可复跑」；② `TASKS/G1.md:5` 把它写成 G1 的 ② 回滚物料路径；③ `RESOURCES/README.md:168` 用它做 f2fs 起根物料（`boot-elden-f2fs-root.img`）；④ `RESOURCES/README.md` §3.3 B3 记为「✅ 2026-11-05 已执行：114 件 mv 到该目录」 |
| **实测 Y** | 目录**不存在**；伴生 `ARCHIVE.tsv`/`ROLLBACK.sh` 也不存在；全盘（`/` 深度 5）无同名目录。`ls -d backup/out-history*` 只回 `backup/out-history-20261121`（82 M） |
| **判据命令** | `ls -d backup/out-history*`；`find / -maxdepth 5 -name out-history-20261105 -not -path '/proc/*' -not -path '/sys/*'`；`grep out-history versions/backup-manifest.tsv` |
| **旁证（门已判红）** | `timeout -k 5 200 bash scripts/doctor/05-vk.sh` → **21 条 `[FAIL]`**，其中「身份表有行但镜像文件缺失且未登记退役（**真丢件**）」点出 **109 个镜像名**；109/109 都在 `versions/out-images-sha256-20261105.tsv`（124 数据行）里有行，即正是该归档批 |
| **为什么 §0 的「FAIL=0」没拦住** | `scripts/check-doctor.sh:21` 把 `05-vk.sh` 标为 **[全量]**（fast 档不跑）；INDEX §0 各轮写的都是 `check-doctor --fast`，**两者不矛盾但口径必须写清** |
| **时间线** | `reports/disk-cleanup-20261116.md §3.2` 实测 8.13 G / 114 件、判为「无可删项」；`archive/20261219-reports-old/disk-audit-20261126.md:43` 仍点名列其中 2 个文件（0.09 G）⇒ 至少存续到 2026-11-26；此后**无任何报告记录其删除或迁移** |
| **需 L0 裁定** | (a) 已删 ⇒ 补 `versions/vk-kernel-identity-retired.tsv` 109 行 + 同步改 manifest / `TASKS/G1.md:5` / `RESOURCES/README.md:168,§3.3 B3`；(b) 已迁移 ⇒ 给出新路径；(c) 未定 ⇒ 至少把「fast 档绿 ≠ 全量档绿」的口径写进 §0 |

---

## D-02（P0）全量门 `05-vk.sh` 现红 21 条，任何文档都没记

| 面 | 内容 |
|---|---|
| **文档说 X** | INDEX §0 各轮结尾反复写「`check-doctor --fast` FAIL=0 WARN=N」「门 `gate.sh` 全跑 rc=0」；`TASKS/README.md` §0 运维行亦未提 §5d 现红 |
| **实测 Y** | `05-vk.sh` 单跑输出 **21 × `[FAIL]`**：`uts_dup*` 命名硬错 7 条（`lts72-panel-dbg-20261203`/`lts72-panel2`/`m3v5-onboard{,-b}`/`t82-0003-0004`/`t82-dtsfix{,-rd}`/`t82-dtsfix12`/`t82-fixdts-0001{,-rd}`/`t82-preserve-mask`/`vk183-fastrpc`）；「源树缺失且未在 `kernel-src-archive.tsv` 逐行登记」7 条；**「真丢件」1 条 109 个镜像**（= D-01）；「内核身份表已过期」1 条 |
| **判据命令** | `timeout -k 5 200 bash scripts/doctor/05-vk.sh 2>&1 \| grep -c '\[FAIL\]'` → `21`（同时 `grep -c '\[ok\]'` → 4） |
| **口径事实** | 该子门**不设退出码**（脚本内无 `exit`），`check-doctor.sh:17` 明写「判定契约没变：判据只看子门输出的 `  [ok]/[FAIL]/[warn]` 行，退出码不参与」⇒ 不能据 rc=0 判绿；`check-doctor.sh:234` 用 `grep -c '^  \[FAIL\]'` 汇总 |
| **风险** | 若 L0 收尾只跑 `--fast`，「FAIL=0」会继续成立而全量档红着；下一次跑全量档的 lane 会把它当成自己引入的新红 |
| **需 L0 裁定** | 是否把「全量档 §5 现况」作为固定一行写进 INDEX §0（与 `--fast` 并列），或先决定 D-01 再定口径 |

---

## D-03（P1）`INDEX.md` 有 **两个 `## 0.` 标题**（单入口被破）

| 面 | 内容 |
|---|---|
| **文档说 X** | `INDEX.md:3` 「唯一入口 = 本文件」；`INDEX.md` 多处「§0 现在一页（**唯一的状态入口**）」；`ssot-doc-drift-gates` 判据 2「单入口 + 双向收录」 |
| **实测 Y** | `## 0.` 出现 **2 次**：`:77` 现役（核对日期 2026-12-04 11:3x，第八轮块）与 `:132` 一个 **2026-12-02 20:2x 的遗留巨型块**（单行 5 KB+，内含 11-30/12-01/12-02 各轮叙事）。两处都自称「唯一的状态入口」 |
| **判据命令** | `grep -n '^## 0\.' INDEX.md` → `77:`、`132:` |
| **放大风险** | 门 `scripts/doctor/15-timeline.sh` 只读**第一个** `## 0.`，第二个块里的旧结论（如「在机 vk199」「T88 已切 forky」）永远不会被判过期，却仍会被 grep 到并被当作现状引用 |
| **需 L0 裁定** | 第二个块按 W5「就地改写权威文档、历史进归档」下沉到 `SESSIONS/` 或 `HISTORY/`（本 lane 只报不改） |

---

## D-04（P1）`reports/README.md` 过期（门 rc=1）

| 面 | 内容 |
|---|---|
| **文档说 X** | INDEX §0 第八轮 ⑧「`reports-orphan-check --check` **0 孤儿**（1182 篇）」；`reports/README.md` 应覆盖 `reports/*.md` 全域 |
| **实测 Y** | `reports-index.py --check` **rc=1**，原文 `reports/README.md 过期：重新跑 scripts/reports-index.py`。逐名核对：**3 篇新报告不在 README**（`grep -c` 全为 0） |
| **判据命令** | `timeout -k 5 300 python3 scripts/reports-index.py --check` → rc=1；`for f in reports/*.md; do grep -qF $(basename $f) reports/README.md \|\| echo MISSING $f; done` → 3 条 |
| **当前规模** | `reports/*.md` = **1189 篇**（README 之外） | `ls reports/*.md \| wc -l` = 1190（含 README） |
| **说明** | 这是**本轮产物尚未落索引**的直接后果（见 D-05），属 L0 收尾项，不是历史欠账 |

---

## D-05（P1）本轮 4 个新落文件：3 个报告未入 `reports/README.md` + 2 个成孤儿；833 **已入** PITFALLS

| 文件 | `reports/README.md` 收录 | 孤儿判据（`reports-orphan-check.py`） | 备注 |
|---|---|---|---|
| `archive/20261219-reports-old/preflight-tree-ref-accept-20261204.md` | **未收**（`grep -c` = 0） | 不计孤儿 | 因 `TASKS/NEXT.md` 有指针（顶层 md 也算语料） |
| `archive/20261219-reports-old/upstream-rebase-gates-20261204.md` | **未收**（= 0） | **孤儿** | — |
| `archive/20261219-reports-old/panel-v3-send-rereview-20261204.md` | **未收**（= 0） | **孤儿** | — |
| `PITFALLS/sessions/833-子代理探针继承WAYLAND_DISPLAY弹到用户桌面.md` | **已收** | — | `PITFALLS/README.md:504`，表行 463，条目 **#833**；`<!-- created=2026-12-04, last=2026-12-04 -->` |

| 面 | 读数 | 判据命令 |
|---|---|---|
| 孤儿门 | **rc=1**，`all` 刻度 TOTAL=1189 / REFERENCED=1187 / **ORPHAN=2**（99.8%）；明细读音 `[readme] 62 (5.2%)`、`[top] 298 (25.1%)` | `timeout -k 5 300 python3 scripts/reports-orphan-check.py --check` |
| 死链（报告层） | `reports/README.md` 指向的 session/md 无死链（本轮未新开死链） | 见 D-06 |
| PITFALLS 层反向收录 | **369 个 sessions 文件 100% 被 `PITFALLS/README.md` 引用**（`missing=0`）；463 个表行指向 364 个唯一文件，**死链 0** | `for f in PITFALLS/sessions/*.md; do grep -qF $(basename "$f") PITFALLS/README.md \|\| echo MISS $f; done` |

---

## D-06（P1）`INDEX.md` §0 落后 HEAD 约 1 h 35 m，且**第 8 轮之后 5 个提交的实质内容一条未记**

| 面 | 内容 |
|---|---|
| **文档说 X** | `INDEX.md:77` 「核对日期：**2026-12-04 11:3x CST**（第八轮…）」 |
| **实测 Y** | HEAD = `612d4ddd44`，提交时间 **2026-12-04 13:08:35 +0800** ⇒ 落后 **≈ 1 h 35 m**（**同一日历日**，所以不是「整份文档停更」）。更关键是**内容**：11:3x 之后 5 个提交里可进 §0 的事实一条没记 |
| 具体缺项 | `5e2b0a864a`(12:05) **panel `[PATCH v3]` 实发**（MID `20261204040332.175830`、250×1、lore 已归档）——`grep -c '20261204040332' INDEX.md` = **0**；`6909649e6a`(12:07) **Mobian packaging-tools issue !3 外发**——`grep -c packaging-tools` = 0；`b917a57c79`(12:26)/`a8edea6fc8`(12:36)/`612d4ddd44`(13:08) **droidloom 59/57 三轮定因 + 上游 #67 评论**——`grep -c 'droidloom 59'` = 0 |
| **第九轮块** | **不存在**：`grep -c 第九轮 INDEX.md` = **0**（第八轮块在 `:77` 起，①–⑪ 齐） |
| **门为什么绿** | `15-timeline.sh` 三条全 `[ok]`：① §0 存在、核对日期 = 2026-12-04；② 「**未落后**于最新会话证据（最新 = 2026-12-04）」；③ 跨文档一致（§0 与 `DEVICE/README.md §1.1` 首条都指 vk199）⇒ **该门按「日」判，小时级与提交级滞后结构上看不见** |
| 判据命令 | `git log -1 --format='%ci %h'`；`grep -n '核对日期' INDEX.md`；`timeout -k 5 120 bash scripts/doctor/15-timeline.sh`（rc=0） |
| 口径建议 | 按 PLAN §4，§0 追块是 **L0 收尾职责**，本 lane 不代笔；但建议§0 追块时把这 5 条与「panel v3 实发 MID / Mobian !3 / droidloom 59-57 边界」一并落字（都是**已实发/已定因**的事实，不是待办） |

---

## D-07（P2）`docs-health`：0 FAIL / 1 WARN —— WARN 是技能索引，不是本项目文档

| 面 | 内容 |
|---|---|
| **文档说 X** | INDEX §0 曾记「`docs-health` 0/0/0（170 文档）」 |
| **实测 Y** | **0 FAIL / 1 WARN / 0 NOTE · 182 个文档 · 14 个项目**；WARN 原文：`[index] SKILL-INDEX.md: 索引与磁盘不一致（缺 ['memory', 'pi-web-notes', 'pi-web-schedule']，多 []）→ docs-health --fix-index` |
| 判据命令 | `timeout -k 5 300 python3 ~/.pi/agent/bin/docs-health --brief`（rc=0） |
| **调用方式坑（必记）** | 该文件首行是 `#!/usr/bin/env python3`；用 **`bash ~/.pi/agent/bin/docs-health --brief`** 会打出 18 行 `未找到命令 / 未预期的记号` 的**假故障**（shell 在解释 Python）。本 lane 第一遍就踩了。**判死链一律 `python3` 调** |
| 归属 | WARN 在 `~/.pi/agent`（本机技能索引），**不在本仓文档**；且 `--fix-index` 是写操作，本 lane 不跑 |

---

## D-08（P2）`PITFALLS` 编号唯一性：给定命令命中 3 个 token，**真问题只有 1 条**

| token | 命中 | 定性 |
|---|---|---|
| `# 100` | `100-oneshot-sleep阻塞default-runlevel-与codec读风暴.md:1` = `# 100 · …` + `285-部分克隆仓repack会反向膨胀.md:1` = `# 100 — 对 blob:none 部分克隆跑 git repack -a -d 会反向膨胀并挂死` | **真撞号** |
| `# 2026` | 10 处，全是**日期式 H1**（`# 2026-11-06 …`、`# 2026-11-12 …`） | 正则误捕（`^# ?#?[0-9]{2,4}` 把年份当编号） |
| `# #410` | `94-迁移门禁三坑-…md:1` = `# #410–#412 · …` + 同文件 `:66` = bash 代码块内注释 `# #410 正/反两版` | 同文件内代码注释，非两套条目 |

**判据命令**：`grep -rhoE '^# ?#?[0-9]{2,4}' PITFALLS/sessions/*.md | sort | uniq -d`（原样给 3 个）；
收敛版 `grep -rhoE '^# #?[0-9]{2,4}( |·|–|—|:)' PITFALLS/sessions/*.md | sed -E 's/^# #?//; s/[ ·–—:]//' | sort -n | uniq -d` → `100`、`410`（该形式共 218 处）。

**真问题的准确描述（不是「重复条目」，是「两套命名空间混用」）**：
- `PITFALLS/README.md` 的行号列与条目号列**不是一回事**：行 145 = `| 100 | **#420** OpenRC oneshot… |`，行 329 = `| 287 | **#649** 对 blob:none … |`。
- 而 H1 的首数字**有的文件取行号**（`100-*.md` → `# 100`），**有的取条目号**（多数 `# #NNN`）。
- 后果：`285-部分克隆仓repack会反向膨胀.md` 的 H1 写成 `# 100`，与真条目 `#420`/行 100 的语义完全无关；正文与索引指针本身正确（README 行 329 → 该文件），所以**只是 H1 首数字错**，不影响检索。
- **反向覆盖是干净的**：369 个 sessions 文件 100% 有索引行（`missing=0`），README 364 个唯一文件引用 **死链 0**，最大条目号 #833（行 463）。

**建议（L0 裁决）**：要么统一「H1 只写 `# <条目号>`」，要么把 `285-*.md` 的 H1 首数字改成 `# 649`；本 lane 不改。

---

## D-09（P2）`versions/backup-manifest.tsv` 覆盖差集：manifest 有盘上无 5 项、盘上有 manifest 无 10 项

| 方向 | 条目 | 定性 |
|---|---|---|
| manifest 有、盘上无（5） | `boot_a-pre-uefi-20261108.img`、`git-history-rewrite-20261103`、`git-repair-20261105` | 台账内已标 `DELETE`（前两项是空目录），属正常 |
| 同上 | `f2fs-migrate-20261025-*` | 通配行，盘上已展开成 3 个实名目录 ⇒ 台账写法过时 |
| 同上 | **`out-history-20261105`** | **= D-01（P0）** |
| 盘上有、manifest 无（10） | `artifacts-slotattr-20261119`、`b9-20261113`、`bootslot-b-archive-20261129`、`bootslot-b-archive-20261129-zst`、`f2fs-migrate-20261025-2100{49,42,51}`、`migration-20261102`、`out-history-20261121`、`pre-esp-flash-20261124`、`wt-archive-20261129` | 全部是 **2026-11-19 之后新产生的 backup 项**，台账停在 2026-11-18 triage ⇒ `backup/` 现有 **40 项中 10 项（含 1.4 G 的 bootslot-b 双份）无 KEEP 等级**，无法据台账判「必须留/可删」 |

**判据命令**：`LC_ALL=C sort` 后 `comm -23 <manifest 的顶层名> <ls backup/>` 与 `comm -13`（见 `LANE-E-slim.md` §5 的完整读数）。

---

## D-10（P2）`versions/out-artifacts.tsv` 只覆盖 15/204 个 `out/` 目录

| 面 | 读数 | 判据命令 |
|---|---|---|
| 台账行 | 29 行（其中 **8 行指向的目录已不在盘**：`.work-rootfs-20261118`、`android-min-20261118`、`android-slim-v2b-20261119`、`android-slim-v3-20261119`、`modstage-vk163`、`modstage-vk172`、`p2-minbase-20261118`、`stage-debian` —— 上轮 A/B 批已归档或删，台账未标） | `awk -F'\t' '!/^#/&&NF>1{print $1}' versions/out-artifacts.tsv` |
| 盘上 | `out/` 有 **204 个目录**，**189 个无台账行，合计 5.42 G** | `ls -d out/*/ \| wc -l`；`comm -13` 后 `du -sc` |
| 后果 | 台账是 `scripts/out-status.py --check` 的真源；无行的目录等于「生命周期未知」，**不能据台账进删除候选** | — |

---

## 附：本 lane 的诚实 SKIP / 判不了

- **未跑** `scripts/vk-identity.py`（项目硬规则禁跑）⇒ D-01/D-02 里的身份表读数全部是 `05-vk.sh` 现读现状，**不是**本 lane 重算；也因此**无法**判断「109 件真丢件」是删掉还是从未在新机上（`MIGRATION-LOST` 例外口径见 `05-vk.sh` 尾注，当前不适用）。
- **未跑** `check-doc-assets.sh`、`check-doctor.sh` 全量（后者会跑设备只读段/耗时），只跑了任务书点名的三条只读命令 + `05-vk.sh`/`15-timeline.sh`/`s16` 三个廉价子门。
- **未核实** `docs-health` 的 182 文档 / 14 项目口径是否含本仓（它默认扫 `~/.pi/agent` + 各项目 AGENTS.md，本仓 `AGENTS.md` 10 211 B 在「>8 KB 可豁免」名单里，本 lane 未查豁免表）。
- **未核实** `reports/README.md` 的收录粒度（它按日期分卷/分组，`--check` 只判「是否过期」不判「是否覆盖全部 1189 篇」）——`reports/README.md` 表行数与 1189 篇的关系本 lane 未逐行核；已核的只有「3 篇新报告逐名不在里面」。
- `PITFALLS/README.md` 的 **463 行**是条目表行数（最大条目号 #833），与 `reports/` 的 1189 篇是两回事，勿混。
