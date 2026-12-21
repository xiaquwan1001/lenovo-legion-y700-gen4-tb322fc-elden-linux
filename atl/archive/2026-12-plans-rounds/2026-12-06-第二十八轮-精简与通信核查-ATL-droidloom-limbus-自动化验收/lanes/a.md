# lane a — 仓库精简（实测回收 ≥400 MB）

判据：`bash <本轮>/gate.sh --lane a` rc=0（实测 rc=0，a1–a7 全 ok）。

## 命令（按执行顺序，均仓根）
```
df -h . ; df -B1 .                              # df-before.txt（10:35:16）
python3 out/repo-slim-r28-20261206/dedupe-out-dups.py            # dry-run：50 groups / 383 files / 1548.4 MiB
python3 out/repo-slim-r28-20261206/dedupe-out-dups.py --apply    # 硬链接去重（link+rename 原子替换）
# 发现误并进 lane d 活动树 out/atl-r28-20261206/ → 22 件逐件 rm+cp 回退（86.6 MiB），并从 reclaim.tsv 扣除
df -B1 .                                        # df-after.txt（10:37:31）
git status --porcelain ; git diff --stat
python3 scripts/reports-index.py --check ; python3 scripts/reports-orphan-check.py --check ; docs-health --brief
```

## 原始读数
- `reclaim.tsv` 合计：**1 532 806 964 B = 1461.8 MiB**（361 行 / 50 组）；`action` 全 = `hardlink-dedupe`。
- df 实测：used 761 664 860 160 → 760 283 525 120 = **−1 381 335 040 B（−1317.3 MiB / −1381.3 MB）**。
  差额 144.5 MiB = 同窗口 lane d 在写 `out/atl-r28-20261206/` 新产物抵掉（回收动作本身只减）。
  10 秒内前后读数（`df-pre/post-dedupe.txt`）= 1487.2 MiB。
- 幂等复核：`--apply` 后重跑 dry-run = `groups=0 files=0`。
- `git status --porcelain`：` M reports/README.md`（生成器重跑，+1 篇）、`?? reports/repo-slim-r28-20261206.md`、
  `?? TASKS/sessions/2026-12-06-第二十八轮-lane-a-仓库精简.md`、`?? .pi/plans/2026-12-06-…/`；**无已跟踪文件被删**。
  `git diff --stat` 仅 reports/README.md 与 lane b 的 versions/send-log.tsv（非本 lane）。
- `reports-index --check` rc=0；`reports-orphan-check --check` rc=0（1183/1183，孤儿 0）；`docs-health --brief` 0 FAIL。

## 判据 / 回滚
- 去重对象 = `out/` 下 ≥1 MiB 未跟踪件，排除 `sysroot-* min-restore-* evidence-* rootfs-* ramdisk-* boot-elden* atl-20261204/ atl-r28-* mail-audit-*`。
  内容不变（组内替换前逐件 sha256 相同），路径不变 ⇒ **零文档断链、`versions/out-artifacts.tsv` 行继续有效**。
- 回滚（`reclaim.tsv` 第 4 列可直接执行）：先 `rm '<path>'`，再 `cp --reflink=auto '<master>' '<path>'`。
- 风险：共享 inode 若被原地写会两边同改（所选件 = ART 缓存/APK 载荷副本/截图与一次性镜像副本，生成后只读；重跑走 temp+rename 换新 inode）。
- 未做：reports/artifacts zstd（改路径、收益/风险不划算）、SESSIONS/archive 出仓（同盘不回收 df）、`.pi/sessions`（父代理更正禁动）、
  PITFALLS `%20`（开工即为真名，`grep %20` = 0）、TASKS/sessions 孤儿（44 件全有引用，名单落盘、孤儿=0）、C 类一律未碰。
