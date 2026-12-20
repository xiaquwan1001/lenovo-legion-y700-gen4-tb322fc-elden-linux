# AI 维护压力统计与过时内容删除（2026-12-21）

> 范围：本仓库活跃树（宿主侧、零设备写）。用户指示「开始删除过时重复的脚本，以及踩坑经验。统计哪些东西对 ai 的维护带来压力，删除它们」。
> 性质：统计 + 本轮已执行删除（归档可回滚），未外发、未碰设备。

## §0 一句话结论

**本轮删除 47 个退役脚本（原始 260,373 B / 4,860 行，git mv 到 `archive/2026-12-21-retired-scripts/`，归档目录 274,245 B）＋ 51 处 PITFALLS 重复「索引回填」正文（sessions 1,746,386→1,733,501 B，−12,885 B），scripts 顶层常规文件 517→470、全树 765→718、入口索引 631→584，PITFALLS sessions 仍 486 文件；doctor §4/§24/§8 与 `check-doc-assets` 全绿。**
其余压力最大的是 `reports/`（7,280 文件 / 1.30 GB）、`.pi/sessions/`（1,701 文件 / 707 MB）、`SESSIONS/`（416 文件 / 132.6 MB）、`out/`（68 GB）与 48 个 HIST-ONLY 脚本——它们是下一批候选，本轮未动。

## §1 维护压力统计（现查命令附后）

| 面 | 数量 | 体量 | 压力点 |
|---|---:|---:|---|
| `scripts/` 全树 | 718 文件（顶层常规 470；git 跟踪 761；入口索引 584） | 11.20 MB | 47 个 RETIRED 仍混在活跃目录（本轮已移出）；48 个 HIST-ONLY 只在历史记录出现 |
| `scripts/README.md` + `versions/scripts-inventory.tsv` | 2 生成件 | 85 KB / 41 KB | 每次脚本增删要重生；本轮已重生（584 入口） |
| `docs/decisions/pitfalls/sessions/`（`PITFALLS` 软链） | 486 文件 | 1.73 MB（去重前 1.75 MB） | 79 处「索引回填」重复正文（本轮压 51 处）；约 8 条 superseded 指针、27 行 archived 索引 |
| `PITFALLS/README.md` | 763 行 / 693 索引行 | 155,156 B | 索引体量大、grep 后易整篇读（D9，未动） |
| `reports/` | 7,280 文件（顶层 625 md） | 1.30 GB（顶层 md 8.56 MB） | 全量目录 + 旧报告可被命中（12-19 事故诱因） |
| `SESSIONS/` | 416 文件 | 132.59 MB | 会话叙述与附件合在角度层 |
| `.pi/sessions/` | 1,701 文件 | 707.45 MB（本机，不入 git） | 会话日志体量最大 |
| `.pi/plans/` | 154 文件 | 1.09 MB | 旧轮次计划仍在活跃面 |
| `.pi/memory/` | 34 文件 | 499,519 B | 项目记忆；已有去重但无自动查重门 |
| `archive/` | ~2,403 文件 | ~390 MB | 归档只增；本轮新增 274 KB |
| `out/` / `backup/` / `wt/` | — | 68 GB / 30 GB / 4.0 GB | 构建产物与备份（仓库外重件） |

统计口径/复现：
```bash
python3 scripts/static-scan.py --inventory   # 638 LIVE / 48 HIST-ONLY / 0 UNREFERENCED
find scripts -type f | wc -l; python3 scripts/gen-scripts-index.py --tsv | wc -l
wc -c PITFALLS/README.md; find PITFALLS/sessions -name '*.md' | wc -l
du -sb reports SESSIONS .pi/plans .pi/memory .pi/sessions out backup wt
```

## §2 已执行删除 / 归档

### 2.1 47 个退役脚本 → `archive/2026-12-21-retired-scripts/`
- 来源：`versions/retired-scripts.tsv` 47 条台账行（均带 `# RETIRED` 头；12-19 已归档 15 件之外的全部剩余退役件）。
- 判据：本轮复核除生成物 `scripts/README.md` 外零活引用；doctor §4 R1/R2 绿、§24 绿。
- 证据：`archive/2026-12-21-retired-scripts/MANIFEST.tsv`（逐件 sha256/字节/行数/原路径/退役日/取代者/evidence）与 `README.md`；台账新增第 5 列 `archived_to`。
- 规模：47 件原始 260,373 B / 4,860 行（MANIFEST 合计）；归档目录 274,245 B；scripts 顶层常规文件 517→470。
- 回滚：`git mv archive/2026-12-21-retired-scripts/<名> <orig_path>` + 重跑生成器（指令在归档 README）。
- 同步：`scripts/doctor/04-retired.sh` 口径注释更新；`PITFALLS/sessions/15-过时废弃功能缺陷登记.md` §15.1 新增归档行；3 处活面路径指针改指 archive（`kernel/patches/upstream/pstore-ram-initrd-overlap-20261116/README.md`、`.pi/plans/progress-trim-mail-20261220/expected-paths.txt`、`TASKS/sessions/2026-12-08-已封账T-D文下沉.md`），`check-doc-assets` PASS。

### 2.2 PITFALLS 重复「索引回填」压成指针（51 处）
- 现状：79 个 `## 索引回填（编号 OLD）：NEW ...` 块共 35,820 B，同一判据在旧号/新号下各写一遍。
- 动作：对「OLD≠NEW 且 NEW 正文确在其它条目存在」的 51 块，保留标题 + `**#OLD** 同 **#NEW**` 一行指针，删除重复正文；剩余 28 块保留（6 块旧号=新号且是唯一正文，另 22 块 NEW 无独立正文，删了会丢锚点）。
- 证据：`archive/2026-12-21-pitfalls-dedup-map.tsv`（51 条，file/old_num/new_num/old_bytes/new_bytes）；实测 sessions 净减 12,885 B；doctor §8 ORPHAN/DUPNUM/DANGLING/STALE 全 `-`。
- 回滚：`git revert <commit>` 或按 map 对照 git 历史。

## §3 未删除（下一批候选，按压力排序）

1. **48 个 HIST-ONLY 脚本**：只在 reports/sessions/archive 被提及。高置信过时子集 = `scripts/lib-dump-verdict.sh`、`scripts/lib-gate-report.sh`（零 source 消费者）、`scripts/trim2-20261205-rollback.sh`（12-05 一次性回滚，仅 allowlist 引用）、`rootfs/debian/{import-waydroid,install-overlay}.sh`、`rootfs/fix-image-adsp.sh`；其余多为探针/Denial 线/可复现构建器，需按 `reports/doc-script-audit-20261220.md` B 类逐条裁。
2. **`.pi/plans/` 154 件**：旧轮次计划（部分仍被 reports/TASKS 引用，归档需同步指针）。
3. **`reports/` 7,280 文件 / 1.30 GB、`SESSIONS/` 416 文件 / 132.6 MB**：按 `reports/management-layer-simplification-draft-20261220.md` §2.5 陈旧物标记 + 旧线归档（Denial 线等）推进。
4. **`.pi/sessions/` 707 MB（非 git）**：本机日志，建议 `repo-slim`/会话归档策略处理。

## §4 门禁与残余

- `scripts/doctor/04-retired.sh` / `24-scripts-index.sh` / `s07-08-docs.py` / `check-doc-assets.sh` / `reports-orphan-check.py --check`：全绿（本轮实测）。
- 全量 `scripts/close-txn.sh --fix`：gens/counts 绿；**doctor FAIL=1 为既有宿主态 §43**「自编 phosh 未 hold（phosh 未安装/hold 列表为空）」，与本次脚本/PITFALLS 改动无关，修它需宿主 `sudo apt-mark hold phosh phosh-common`（权限门，未绕过）。
- 未跑设备侧回归（--device 未启用；本批零设备写）。
