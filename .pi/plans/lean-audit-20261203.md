# lean-audit 20261203 — y700-elden（只读审计，零改动）

口径：`du -sh` / `wc -l` / `find` / `grep` 全部可复现，仓根执行。基线（不含 `backup/`、符号链接目标 `out/` 14 GB、`logs/` 635 MB）：`.pi/sessions` **998 MB**、`reports/artifacts` **1.6 GB**、`SESSIONS/archive` **127 MB**、`runs/` **493 MB**、主干 md ≈ 16.1 MB / 1119 篇（`reports/`）。
风险列 = 该动作最坏打断的门禁或链接（本仓有 `scripts/doctor/*` 文档门，动 md 前先确认门覆盖）。

## A. 体量异常件（>2000 行 md 全仓仅 1 件；实际长文靠「超长单行」藏起来）

| 路径 | 体量 | 判据命令 | 建议（拆分点） | 风险 |
|---|---|---|---|---|
| `reports/README.md` | **2313 行**（机器生成，1113 篇全量表） | `wc -l reports/README.md` | **下沉**：只留组表（~60 行），逐篇清单按组分卷到 `reports/.index/`；生成器已有 `--check` | 中：`scripts/reports-index.py` 是生成物，改形态要改生成器口径，勿手改 |
| `INDEX.md` | 448 行 / **98.7 KB**，其中 **60 行 >300 B = 31.5 KB**；第 82 行单行 **5166 B** | `awk 'length($0)>300{n++;s+=length($0)}END{print n,s}' INDEX.md`；`awk 'NR==82{print length($0)}' INDEX.md` | **拆分点 = 行 82 的日期边界**：该行是 2026-11-30 → 12-02 十余个「（父代理）」块串在一行；按 `\|2026-` 切开后整块下沉 `archive/topics/INDEX-§0-沿革-*`（同法已有两次先例） | 中：INDEX §0 自称「唯一状态入口」，且行 15 要求报告计数现查 —— 只搬叙事块，不动数字行 |
| `PITFALLS/README.md` | 500 行 / 176 KB，**158 行 >300 B = 61.4 KB** | `awk 'length($0)>300{n++;s+=length($0)}END{print n,s}' PITFALLS/README.md` | **下沉**：索引行的「一句话」列把正文整段抄了（正文已在 `PITFALLS/sessions/`，如 `#819` 两边都在）；索引只留 `#号 + 标题 + 链接` | 中：`grep -c '^| [0-9]' PITFALLS/README.md` = 459 行是台账，删句不删行 |

## B. 死重台账（按日期分卷后仍留主干的历史块）

| 路径 | 体量 | 判据命令 | 建议 | 风险 |
|---|---|---|---|---|
| `SESSIONS/`（整目录） | README 76 KB + `sessions/` 171 件 704 KB + `archive/` **127 MB** | `du -sh SESSIONS SESSIONS/archive` | **冻结**：`SESSIONS/README.md:3-14` 自述「已冻结历史快照，新会话不进入」，且 §1/§2/§3「永久停在快照值」。整目录出仓，仅留 README 顶部冻结声明 | 中：README 声明它是 `scripts/check-sessions.sh` 的逐字节校验基准（对 `git show d8ae437:RESOURCES.md`）—— 退役前先确认该脚本仍在跑 |
| `SESSIONS/README.md` §3「全量索引」 | **60.6 KB / 178 行**（占该文件 80%） | `awk 'NR>=112 && NR<=290' SESSIONS/README.md \| wc -c` | **下沉/删**：逐字搬自 `git show d8ae437:RESOURCES.md` §4.2，权威已改 `.pi/sessions/*.jsonl`（README §0 自述） | 低：git 里可还原，逐字节基准见上行 |
| `SESSIONS/archive/`（jsonl.gz 分月卷） | **127 MB / 2026-09 + 2026-10 两卷** | `du -sh SESSIONS/archive/*` | **出仓**：`SESSIONS/ARCHIVE-INDEX.tsv`（239 行，含 path+bytes+summary）就是它的名录；名录留仓、载荷出仓 | 低：已压缩、零 md 引用正文 |
| `TASKS/sessions/` | 373 件 / 2.6 MB，其中 **350 件 1.46 MB 未被任何索引引用** | 对 `INDEX.md`+`TASKS/README.md`+`NEXT.md`+`dim/`+`next/`+`PROGRESS.md` 反查基名，命中 0 即孤儿（本仓 Top：`2026-11-02-T1-T22-收口台账.md` 31 KB、`2026-11-02-UEFI历史块归档.md` 24 KB） | **冻结 + 下沉**：沿革下沉本就是一贯动作（`TASKS/README.md` 末行「历史叙事继续下沉 `TASKS/sessions/`」），补一份目录内 `README` 索引即可停止增长 | 低：无入站链接 → 移走不断链 |
| `reports/` 同主题日更序列（8 组 ≥4 篇） | **1.55 MB**（`mail-triage` 19 篇、`comm-track` 18、`comms-track` 10、`comm-triage` 12、`doc-audit` 10、`d10-monitor` 9） | `ls reports/*.md \| xargs -n1 basename \| sed 's/-[0-9]\{8\}.*//' \| sort \| uniq -c \| sort -rn \| head` | **合并**：每组只留最新一篇 + 一行「前序 N 篇见 git」，其余出仓 | 中：`reports/README.md` 是生成表，出仓后要重跑生成器 |
| `runs/laneBootAnalyze` + `runs/laneDeviceV3` | **266 MB + 226 MB**（`runs/` 493 MB 的 99.7%） | `du -sh runs/* \| sort -rh \| head` | **出仓**：同目录 `autotest-*` 全为 ≤24 KB 短日志，两 lane 独占全部体量 | 低：`.gitignore` 已排除大体量产物 |

## C. 重复段落 / 同源副本

| 路径 | 体量 | 判据命令 | 建议 | 风险 |
|---|---|---|---|---|
| `INDEX.md` §0 与 `archive/topics/INDEX-§0-沿革-*.md` | 归档件 124.8 KB（12 万 B 两块）+ INDEX 内残留 31.5 KB 同族叙事 | `grep -c 'INDEX-§0-沿革' INDEX.md` → 2；`wc -c archive/topics/INDEX-§0-沿革-*` | **冻结**：下沉已做过两轮，剩行 82 一块未下沉（见 A 表行 2）；不要再往 §0 追加日期块 | 中：同 A |
| `PROGRESS.md`（公开时间线）与 INDEX §0 / TASKS 数字 | 58.2 KB / 211 行 | `wc -lc PROGRESS.md` | **冻结**：文件头已声明「当前状态只在 INDEX §0，冲突以它为准」；保持只读、不再复制结论 | 低 |
| `TASKS/next/T*.md`(50) + `TASKS/dim/D*.md`(26) 与 `TASKS/NEXT.md` 短表 | 396 KB + 196 KB + NEXT 48 KB | `ls TASKS/next/*.md \| wc -l`；`wc -c TASKS/NEXT.md` | **接受现状**（已是「短表 + 原行逐字分件」的正确形态），但 50 个 T 件里已收口项应照 `TASKS/sessions/2026-11-29-§4.0a收口项下沉-b.md` 同法下沉 | 低 |
| `PITFALLS/README.md` 索引行正文 vs `PITFALLS/sessions/*.md` | 61.4 KB 重复（A 表行 3 同源） | `grep -m1 '#819' PITFALLS/sessions/819-*.md` 与 README 第 490 行同段 | **合并**：正文单一真源 = `sessions/`；README 只留指针 | 中：459 行台账行数不可减（有 doctor 门） |

## D. 孤儿产物

| 路径 | 体量 | 判据命令 | 建议 | 风险 |
|---|---|---|---|---|
| `.pi/plans/` 无任何文档引用的件 | **40 / 86 件，308 KB**（Top：`2026-11-28-doc-drift.md` 28 KB、`2026-12-01-待办漂移清单.md` 26 KB、`2026-11-24-ime-双路径文档漂移清单.md` 22 KB） | 对 `INDEX.md`+`PROGRESS.md`+`AGENTS.md`+`TASKS`+`reports`(不含 artifacts)+`SESSIONS`+`PITFALLS`+`REPOS.md` 反查基名，命中 0 即孤儿 | **冻结**：一次性漂移清单整体出仓；本仓 `.pi/plans` **没有** README/入口文件 → 顺手补一行清单不如把孤儿清掉（不加工具） | 低：零入站引用 |
| `reports/*.md` 未进 `reports/README.md` | **5 件 / 60 KB**（`t86-…-20261203.md`、`t82-sound-iommu-analysis-20261203.md`、`t101-payload-kconfig-gate-20261203.md`、`t67-lts72-device-20261203.md`、`t80-atspi-pilot-20261203.md`） | 对 `reports/README.md` 反查基名，命中 0（均为当日新件，生成器未重跑） | 重跑生成器即可归位；**不需要**新建索引 | 无 |
| `PITFALLS/README.md` 索引行的死链 | **1 条**：`sessions/632-device-ctl%20ssh不转发stdin-cat写空文件.md`（URL 编码 `%20` 未解码 → 文件不存在） | `grep -o '(sessions/[^)]*)' PITFALLS/README.md \| tr -d '()' \| while read p; do [ -e "PITFALLS/$p" ] \|\| echo "$p"; done` | 改链为真实文件名（`ls PITFALLS/sessions \| grep 632` 取真名），或去掉 `%20` | 无 |

## E. 索引漂移（本仓很干净，别过度处理）

| 路径 | 体量 | 判据命令 | 建议 | 风险 |
|---|---|---|---|---|
| `INDEX.md` / `reports/README.md` / `TASKS/README.md` / `SESSIONS/README.md` / `PITFALLS/README.md` / `PROGRESS.md` / `REPOS.md` 反引号路径死链 | 182/20/29/26/27/120/1 条引用中，死链分别 **4/1/2/2/4/4/0**，绝大多数是 `…`/`##`/`file:line` 书写形式，非真死链 | 逐文件反引号路径存在性检查（A/D 表命令同族） | 只修真死链：D 表 `%20` 1 条 + `PITFALLS` 的 `out/boot-elden-vk158.img`、`patches/uefi/20261106R31`、`tools/uinput-touch` 与 `PROGRESS.md` 4 个 `out/*.img`（生成物，已在 `.gitignore` 第 51 行）→ 标「历史件，已清理」即可，不删段 | 无 |
| `TASKS/README.md` 章节路由表 7 行目标 | 全部存在（`G1/G2/NEXT/GAPS/ANDROID-COMPAT/UPSTREAM`） | `grep -o 'TASKS/[A-Z-]*\.md' TASKS/README.md` 后逐个 `[ -e ]` | 无需动作 | — |

## 收尾顺序（只做删/合并/下沉/冻结）
1. B 表：`runs/` 两 lane（492 MB）+ `SESSIONS/archive`（127 MB）出仓 ≈ **619 MB**，零 md 断链。
2. A 表：`INDEX.md` 行 82 按日期切块下沉（-31 KB）+ `PITFALLS/README.md` 索引去正文（-61 KB）+ `reports/README.md` 逐篇表分卷（-约 2000 行）。
3. B 表 `TASKS/sessions` 350 件孤儿沿革 + C 表 `SESSIONS/README` §3 下沉 = 主干 md 再减 ~1.5 MB。
4. D 表：`.pi/plans` 40 孤儿冻结 + 1 条 `%20` 死链改名（纯改字）。
