# 第105轮 lane F · `~/elden-cache` 构建树清理（bundle 先行）· 2026-12-15

> 工单：`.pi/plans/2026-12-15-r105-cleanup.md` lane F；依据 `reports/repo-slim-r104-20261215.md` §6.1/§6.3、`reports/repo-slim4-b1-20261208.md`（B1 bundle+MANIFEST 先例）、`.pi/plans/2026-12-02-仓库精简清单.md` §1.4（build/* 删除前必须 bundle）。
> 结论：**净删除 14 423 743 187 B（13.43 GiB）**；归档证据 `backup/cache-r105-20261215/`（383 133 143 B）；`replay-20261129` 整树因是受保护活树的 git 主仓改为保留（见 §1）。

## 1. 前提核查与阻塞（replay-20261129 改判）

三棵目标树实况：

| 树 | 性质 | HEAD | 脏树 | 判定 |
|---|---|---|---|---|
| `build/g7-tree` (4 249 051 110 B) | `build/elden-tree` 的 git worktree（`.git` → `build/elden-tree/.git/worktrees/g7-tree`） | `aebb7274476403040d582c61478df8f4a7bf9cd3` | 9 M + 1 ?? | bundle/diff/untracked 归档后删 |
| `build/g7a-tree` (9 566 712 729 B) | `build/elden-tree` 的 git worktree | `aebb7274476403040d582c61478df8f4a7bf9cd3` | 10 M + 1 ??（多 `qcom_battmgr.c` +75） | bundle/diff/untracked 归档后删 |
| `build/replay-20261129` (4 903 502 140 B) | 根目录非 git，但内含 **`pristine-7.3.6/` 独立 git 仓（.git 527 M）** | `b479fc4471fdd8f2eff1122c75f8e29efa798a33`（分支 `daily-736-clean`） | 干净 | **整树保留**；只删可重取件 `downloads/` + `out-7.3.6/` |

**阻塞证据（父代理裁决 A，2026-12-15）**：`pristine-7.3.6/.git/worktrees/` 登记本仓禁动的活树：
`trees/active/ath12k-vht-r66`（3.2 G）、`trees/active/ath12k-vht-r67`（3.2 G）、`trees/active/send-preflight-apply-v7.4-base`（1.9 G）、`wt/lts-74`（4.1 G）
（它们的 `.git` 文件均指向 `pristine-7.3.6/.git/worktrees/<name>`）；另含 16 个 refs（`baseline-736`/`chipid-44050001`/`lts-74`/`test/aw88461-v2-board-20261212`/`tmp/wcn7861-bind`/`archive/tmp-20261209/*`、tags `v7.3.6-base`/`v7.3.8-base`/`v7.4-base`）与 12 条 worktree 登记；`DEVICE/README.md:48,51` 记其为「日常线」，`scripts/doctor/62-tree-lease.sh:31` 把 `replay-20261129/pristine-7.3.6` 列入 `TREE_GATE_BASES`。整树删除会使上述活树 gitdir 悬空 ⇒ 仅删可重取件，`pristine-7.3.6` 与根下 deb/配方保留。

g7-tree/g7a-tree 活引用核查：仓内提及仅台账/文档（`REPOS.md`、`versions/cache-ledger.tsv`、`versions/repo-boundaries.tsv`、`out/boot-elden-g7*.manifest`、`patches/local/psci-vendor-reset-20261123/README.md`），无运行脚本依赖；不在 `build/daily`/`build/elden-tree`/`trees/active/*` 名单，最后改动 2026-11-25/26。

## 2. 归档证据（`backup/cache-r105-20261215/`，383 133 143 B）

| 件 | 字节 | sha256 | 验证 |
|---|---|---|---|
| `g7-g7a-aebb72744764.bundle` | 360 500 814 | `eba9b68403c167545bf2ad96a910f00d0039084bcf7c7c7ba3eb9d1183370c83` | `git -C build/elden-tree bundle verify` → **没问题**（完整历史，1 ref `HEAD=aebb72744764`）；`sha256sum -c` OK；`list-heads` = HEAD |
| `g7-tree/{MANIFEST.md,dirty.diff,status.porcelain,HEAD.sha,untracked.list,untracked/...dts}` | diff 30 072 / dts 5 384 | diff `992cde354e5ccdaf0f41b5c0da997b9114de4063163252e606c103d4dbfb1b79`；dts `bfb536fb39309952b78bded72ded6758f67b70c1db11352fd661e054e8481fbf` | diff 9 files +635/−5；untracked `sm8750-lenovo-elden.dts` |
| `g7a-tree/{MANIFEST.md,dirty.diff,status.porcelain,HEAD.sha,untracked.list,untracked/...dts}` | diff 33 678 / dts 70 576 | diff `8a5c689342439d66135484d84b51d580222b518897f29481e1d0b43ff4c8f95b`；dts `eeb78f0be6a8cf0e24513123331f57e7309b995ad2bb9ef826869a614f245ca6` | diff 10 files +710/−5；untracked DTS 独有 |
| `replay-20261129/{MANIFEST.md,boot-elden-736-replay.img,manifest,ko-736.txt,ko-device.txt,linux_7.2.15-1_arm64.{changes,buildinfo},sha256sums.asc}` | img 22 319 104；asc 18 226 | img `71ff60c8d7bb3bc543404e47cb743aee2ed0ed084f809addd70f3b46825a16a0`；asc `1fb961c974ad3ba80cef174e0354a31716a25c2551e43bda7eaf055c5e4a67fb` | 见 MANIFEST |

归档件全部落盘并复算 sha（删后重验 `bundle verify` + `sha256sum -c` 均 OK）。

**还原/重建命令**（全文在各 MANIFEST）：
- g7-tree / g7a-tree：`git -C ~/elden-cache/build/elden-tree worktree add --detach ~/elden-cache/build/<tree> aebb72744764…` → `git -C <tree> apply backup/cache-r105-20261215/<tree>/dirty.diff` → `cp untracked/.../sm8750-lenovo-elden.dts`；或 `git clone --no-checkout …/g7-g7a-aebb72744764.bundle` + checkout 同 sha。HEAD `aebb72744764` 同时是 `build/elden-tree` 当前 HEAD（Linux 7.4-rc3）⇒ 主仓在则零成本复取。
- replay `downloads/`（323 092 730 B）：两件 kernel.org tarball 实测 sha 与 `sha256sums.asc` 逐字节一致 —— `linux-7.2.15.tar.xz` 160 461 468 B `d0f6b1d7…09ab`、`linux-7.3.6.tar.xz` 162 613 036 B `8183d475…d723`；重建 = `curl -LO https://mirrors.ustc.edu.cn/kernel.org/linux/kernel/v7.x/linux-7.{2.15,3.6}.tar.xz`。
- replay `out-7.3.6/`（284 886 618 B）：boot img（唯一副本，`out/` 下已无 img）+ 1505 `.ko` 模块树；从保留的 `pristine-7.3.6@563bea0f7`（`baseline-736`）`make Image.gz modules modules_install` + `scripts/build-boot.sh`（参数在已归档 manifest）。小件（img/manifest/ko 列表）已归档。

## 3. 删除与磁盘读数

| 删除项 | `du -sb` |
|---|---|
| `~/elden-cache/build/g7-tree` | 4 249 051 110 |
| `~/elden-cache/build/g7a-tree` | 9 566 712 729 |
| `~/elden-cache/build/replay-20261129/downloads` | 323 092 730 |
| `~/elden-cache/build/replay-20261129/out-7.3.6` | 284 886 618 |
| **合计** | **14 423 743 187（13.43 GiB）** |

- `df -B1 /`：开工前（10:31）≈ used `677 479 743 488` / avail `277 217 472 512`；删除前（10:33，已写入 bundle）used `678 012 444 672` / avail `276 684 771 328`；收尾（10:37）used **`638 223 085 568`** / avail **`316 474 130 432`**（`df -h`: 632G→595G used）。窗口 avail 增量 39.26 GB 含并行 lane（lane E 同时清 `out/kernel-r9*`），本 lane 独占可复算 = 14 423 743 187 − 383 133 143（归档写入）≈ 14.04 GB 净释放。
- `~/elden-cache/build` 现 11 773 850 305 B（12G）；`replay-20261129` 4 221 878 487 B（4.3G，其中 `pristine-7.3.6` 实占 4 171 622 935 B（du -sb）为保留 git 仓；r105 复核订正，原记 4 245 267 240 大于父目录）；`~/elden-cache` 59G。
- 未触：`build/daily`、`build/elden-tree`、`build/voice-20261129` 等其它 build 子目录；`src/`、`trees/active/`（含 `aw88461-v2`/`ath12k-vht-*`）、`wt/lts-74`、`sysroot/`、`models/`；`/tmp` 零删除。

## 4. worktree 登记（删除/清理前后）

**`build/elden-tree`**（删 g7/g7a 后 `worktree prune -v`，删除 `worktrees/g7-tree`、`worktrees/g7a-tree` 两条登记）：
```
前：elden-tree / aw88461-v2 / wifivht / build/g7-tree / build/g7a-tree
后：elden-tree (aebb7274) / aw88461-v2 (58c06e33) / wifivht (aebb7274)
```

**`src/geekidos-linux`**（按要求跑 `worktree prune -v`：只删 `worktrees/g7b-vk185` 一条 prunable 登记，不动盘）：
```
前：主仓 + 8 条 trees/active/*(send-preflight×5, elden-dts-v13, patch-claim-pristine, …) + build/daily + build/g7b-vk185(prunable)
后：主仓 + 7 条 trees/active/* + build/daily（g7b-vk185 登记消失；无新增意外）
```

**`replay-20261129/pristine-7.3.6`**（保留；`worktree list` 现 5 条）：主仓（`daily-736-clean`）、`ath12k-vht-r66`、`ath12k-vht-r67`、`send-preflight-apply-v7.4-base`、`wt/lts-74`（原 `out/kernel-r96..r99` 的 wt-* 登记随 lane E 删除已不在列表）。

## 5. `versions/repo-boundaries.tsv` 账本同步（父代理裁决 A 授权）

删 `build/g7-tree`/`build/g7a-tree` 后 `check-doctor` §38 报 `路径不存在` ×2，且反作弊探针取到第一条 worktree 行（正是 g7-tree）导致 3 条反作弊 FAIL。按裁决只删两行（改前原文）：

```
build/g7-tree	worktree	https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git	(detached)	aebb7274476403040d582c61478df8f4a7bf9cd3	no	git -C build/g7-tree rev-parse --git-dir	elden-tree 的 worktree
build/g7a-tree	worktree	https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git	(detached)	aebb7274476403040d582c61478df8f4a7bf9cd3	no	git -C build/g7a-tree rev-parse --git-dir	elden-tree 的 worktree
```

改后 `git diff versions/repo-boundaries.tsv` = 2 deletions；`python3 scripts/repo-boundary-check.py --check` → `checked 37 rows, 0 failures` rc=0。

## 6. 门禁

- `python3 scripts/repo-slim.py --check` → `PASS`（rc=0；「无 repo-slim-* 归档账（尚无 --apply 过）」）。
- `python3 scripts/repo-boundary-check.py --check` → `checked 37 rows, 0 failures`（rc=0）。
- `bash scripts/check-doctor.sh` → **`== 汇总: FAIL=0  WARN=1  墙钟=11.9s ==`** rc=0；唯一 WARN = `[warn] HISTORY/days 落后（未覆盖 HEAD c9b2b1b8e0 或 HEAD~1 40e4e33d98）→ 跑一次 scripts/gen-history.sh`（与本 lane 无关，属并行提交推进 HEAD 的既有记账项，如实记录）。

## 7. `/tmp` 只读清单（仅建议，零动作）

- `/tmp/muttest` **31 G**（另一项目 muttest 完整工作树）——最大可回收候选，非本仓产物，转 L0 裁定。
- `/tmp/up-probe` **3.6 G**（上游探针暂存）——待核是否仍需。
- 顶层 6 269 条；其余 >100 M 目录见 `reports/repo-slim-r104-20261215.md` §6.2（`fl196157` 657M、`lc-proton-copy-...` 382M、`l3-sessions-backup` 343M 等，建议 L0 按轮次归属裁定；`l3-sessions-backup` 属会话面不动）。

## 8. 转 L0 / 后续待裁清单

1. `build/replay-20261129/pristine-7.3.6`（4.25 G，git 主仓 + 12 条登记/16 refs）：牵动 `ath12k-vht-r66/r67`、`send-preflight-apply-v7.4-base`、`wt/lts-74` 与 `TREE_GATE_BASES`，**不可单方面删**；若将来要回收需先迁移 worktree 或归档后重建。
2. §6.1 其余候选仍未动：`trees/active/` 中不在活登记的 `ath12k-vht-r66/r67`、`wifivht`、`aw88461-v2`（~10 G，本轮明令禁动）、`wt/lts-74`（4.1 G）。
3. `/tmp/muttest` 31 G、`/tmp/up-probe` 3.6 G 等（上节）。
4. 本 lane 未更新 `REPOS.md`/`versions/cache-ledger.tsv` 中对 g7-tree/g7a-tree 的文字提及（非门禁；建议父会话收口时顺手在 `REPOS.md` 记一行已删）。

## 9. 复现命令

```sh
cd /home/xuqianhui/y700-elden
BK=backup/cache-r105-20261215
git -C ~/elden-cache/build/elden-tree bundle verify $PWD/$BK/g7-g7a-aebb72744764.bundle
( cd $BK && sha256sum -c g7-g7a-aebb72744764.bundle.sha256 )
sha256sum $BK/g7-tree/dirty.diff $BK/g7a-tree/dirty.diff \
          $BK/g7-tree/untracked/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts \
          $BK/g7a-tree/untracked/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts \
          $BK/replay-20261129/boot-elden-736-replay.img $BK/replay-20261129/sha256sums.asc
git -C ~/elden-cache/build/elden-tree worktree list
git -C ~/elden-cache/src/geekidos-linux worktree list
git -C ~/elden-cache/build/replay-20261129/pristine-7.3.6 worktree list
python3 scripts/repo-boundary-check.py --check
python3 scripts/repo-slim.py --check
bash scripts/check-doctor.sh
df -B1 / | tail -1
```
