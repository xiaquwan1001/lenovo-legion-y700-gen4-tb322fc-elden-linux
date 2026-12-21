# r109 lane D · CLEANUP-ARCHIVE 回执（2026-12-15）

## 结论（PASS）

- **PASS**：项目精简归档整理完成 —— 只读盘点 5 面 + `repo-slim.py` dry-run；删除 **13 项可重建/重复大件 1 942 090 939 B（1.81 GiB）**；
  每件在 `backup/cleanup-r109-20261215/` 有逐路径清单 + MANIFEST + SHA256SUMS（`sha256sum -c` 20/20 OK）+ `ROLLBACK.sh`（`--check` rc=0）；
  解包类 4 件与重复件 1 件实际重跑/直读验证一致，cargo 源码状态重建实核（7 M 集合 + `development.rs=536c1287…`）；
  `versions/out-artifacts.tsv` 改 6 行 + 新增 2 行（未碰 `versions/vk-*`）；`repo-slim ruling` 14 候选逐条登记保留理由（归档 0 件）；
  reports 孤儿 0（本 lane 报告已补 `TASKS/sessions/2026-12-15-r109-lane-D.md` 指针，父会话授权）。
- 门禁：`out-status.py --check` **rc=0**（账本 66 条 / >200MB 缺登记 0 / 禁删类失踪 0）· `repo-slim.py --check` **rc=0** ·
  `repo-slim.py --selftest` rc=0 · `out-status.py --selftest` rc=0 · `reports/README.md`(1578 篇)/`scripts/README.md`(603 入口) `--check` 绿 ·
  `check-doctor.sh` 末次 `FAIL=1 WARN=1`，唯一残留 FAIL = §33 并行 lane C 孤儿报告 `limbus-rootcap-kit-20261215.md`（父会话收口处理）；
  WARN = 存量 `HISTORY/days 落后`（开工基线即有，已登记）。**本 lane 引入 0 FAIL。**
- 边界遵守：零设备动作；`/tmp` 零删除（只出清单，仅清本轮自建 /tmp 校验临时目录）；未碰 `out/atl-*`、`out/kernel-r*/boot*`、`rollback`、
  `bundle`、`backup/<SN>-*`、`.git`、`.pi/sessions`、`versions/vk-*`、`build/replay-20261129`；未 git commit。

## 产物路径

- 主报告：`reports/cleanup-r109-20261215.md`
- 归档账：`backup/cleanup-r109-20261215/{MANIFEST.md,SHA256SUMS,ROLLBACK.sh,inventories/,pre-state/,post-state/}`
- 原始日志：`reports/artifacts/cleanup-r109-20261215/{run-cleanup.sh,apply.log,gates.log,inventory-readonly.log}`
- 账本：`versions/out-artifacts.tsv`（改 6 行：limbus-howto-20261205 / droidloom-supervisor-repro / limbus-bootimage-r30-20261206 /
  limbus-localversion-ab-20261206 / phoc-p2-trixie-r72 / sensors-r94；新增 2 行：out/limbus-t57-20261205 verified、out/phoc-stack-r65 pending）
- 指针：`TASKS/sessions/2026-12-15-r109-lane-D.md`（父会话授权）
- 派生索引重生成（父会话授权）：`reports/README.md`、`scripts/README.md`

## 关键数字

- 删除合计 **1 942 090 939 B（1.81 GiB）**：cargo target 4 个（289 461 739 + 287 387 111 + 280 867 476 + 299 232 690）·
  meson 构建目录 4 个（55 902 831 + 55 914 266 + 55 926 870 + 55 928 288）· 解包树 4 个（83 969 064 + 228 834 388 + 99 565 648 + 63 268 888）·
  `~/elden-cache/out` fastrpc1 重复 img 1 件（85 831 680）。
- `df -B1 /` avail：311 747 649 536 → **313 704 239 104**（删除窗 **+1 956 589 568 B**）；收尾 15:14 复测 313 955 012 608。
- `du -sb out`：44 902 166 631 → **43 045 907 372**（−1 856 259 259，含并行 lane 写入）；收尾 15:14 = 43 561 989 604（并行 lane A 新写入）。
- `du -sb ~/elden-cache`：57 672 581 780 → **57 586 750 100**（−85 831 680 = 本 lane 第 13 项）。
- 只读盘点：out 839 项 / 43.9–44.9 GB · `~/elden-cache` 57.7 GB（`trees/active` 12/12 活 worktree 登记，0 可删）·
  reports 1.16 GB / 1578 篇 md · `.pi` 504 MB（sessions 496 MB 冻结）· `/tmp` 51.6 GB / 6621 条（**零删除**）。
- `repo-slim.py` dry-run：out 14 ruling（0 零争议）+ backup 1 同 sha 组 ⇒ `--apply` 0 件（逐条保留理由见报告 §5）。

## 复现命令

```sh
cd /home/xuqianhui/y700-elden
( cd backup/cleanup-r109-20261215 && sha256sum -c SHA256SUMS )       # 20/20 OK
bash backup/cleanup-r109-20261215/ROLLBACK.sh --check              # 前置 11 项 ok，rc=0
cat backup/cleanup-r109-20261215/pre-state/readings.txt backup/cleanup-r109-20261215/post-state/readings.txt
python3 scripts/out-status.py --check                               # rc=0：账本 66 条，缺登记 0，禁删类失踪 0
python3 scripts/repo-slim.py --check                                # rc=0 PASS
bash scripts/check-doctor.sh | tail -3                              # FAIL=1（§33 并行 lane C 孤儿）+ WARN=1（HISTORY/days 存量）
python3 scripts/reports-orphan-check.py --check                     # 1 篇孤儿 = limbus-rootcap-kit-20261215.md（并行 lane C，非本 lane）
# 清理脚本（默认 dry-run；--apply 才删）= reports/artifacts/cleanup-r109-20261215/run-cleanup.sh
```
