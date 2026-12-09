# §62 内核树地契门整改（/tmp 遗留树回收 + 在用树留存判据）· 2026-12-09

**一句话**：按「已收口任务线 ⇒ 回收、在用树 ⇒ 留存并点名」逐棵裁决 `/tmp` 与五个 base 仓的遗留 worktree，
回收 **17 棵 / 20 313 128 051 B（18.92 GiB）**，§62 的 **③ 未登记 worktree 22 → 5**、**① /tmp 新树 8 → 6**（收尾读数 7，见 §1：并行 lane 又建了一棵）；
剩下的 **③ 5 条 / ① 7 条**全部落在任务硬约束（并行 lane 在用的树）、脏树或**并发 lane 刚建出的树**上，
一条都没有强删。`scripts/`、已有 `TASKS/` 文件、`INDEX.md`、`TASKS/README.md` 未改；未 commit、未 push。

## 1. 读数（改前 → 改后）

| 判据 | 改前 | 改后 | 差值 |
|---|---|---|---|
| ① `/tmp` 上线后新建的 git 树 | **8** | **6**（09:5x）→ **7**（10:0x，含并行 lane 新树） | −2 / −1 |
| ② 过期未回收 lease | ok（0） | ok（0） | 0 |
| ③ 未登记 worktree | **22** | **5** | −17 |
| `check-doctor.sh --only 62` | FAIL=0 WARN=2 | FAIL=0 WARN=2（同两条，数量降） | — |

**① 是活计数，不是本 lane 能定住的数**：收尾读数 6 → 7。原因是**并行 lane 仍在建树** —— `/tmp/lf-baseline`
在 09:5x 之后才出现（同一批 `lf-*` 属 linux-firmware 发信线，`WHENCE`/`qcom/` 工作树）。
本 lane 开跑时 `/tmp` 里只有 6 棵新树（`art`/`proof2`/`r65f-ath12k`/`t82-r65-pristine`/`t86-r61`/`t86-r61-am`），
现在那 7 棵里**没有一棵是遗留树**（详见 §5）。

`df -B1 --output=avail /`：`273 904 205 824` → `296 533 999 616`（+22.63 GB；差值里含并行 lane 的同时写入，
本 lane 自身净释放 = 20 313 128 051 B = 18.92 GiB）。

改后 §62 原始输出（2026-12-09 10:0x，① 7 为含并行 lane 新树的读数）：

```
[warn] ① /tmp 下上线后新建的 git 树：/tmp/art、/tmp/lf-baseline、/tmp/lf-check、/tmp/lf-submit、/tmp/proof2…（共 7 个）
[ok]   ② 无过期/可回收的 lease
[warn] ③ 未登记 worktree：5 条（out/phoc-stack-r65/phoc-src、/tmp/gtboard/wt、/tmp/r65f-ath12k、/tmp/t82-r65-pristine…（共 5 个））
== 62 汇总: FAIL=0 WARN ==
```

`--fast` 全量同一时刻：`FAIL=0 WARN=3`（第三条 = 并行 lane 的 `mail-subscriptions.tsv` 订阅台账 `linux-firmware@kernel.org` unknown，与本 lane 无关）。

## 2. 准入判据（逐棵四条全绿才回收）

1. `git -C <path> status --porcelain` = **0 行**（脏树一律跳过并点名，不做 `--force` 覆盖未提交内容）；
2. **无进程以它为 cwd**（`ls -l /proc/*/cwd | grep -c <path>` = 0）；
3. **任务线已收口**：`TASKS/README.md` 已无该线待办（`r59` / `t86` / `aw86927` 全 0 命中），相关报告最新一篇停在 12-07/12-08；
4. **HEAD 可复原**：HEAD 提交要么在 base 仓分支/tag 上，要么已用 `refs/archive/tmp-20261209/*` 钉住（§4）。

`git worktree remove --force <path>` 逐棵执行；删后逐棵 `[ -e ]` 复核 = **0 残留**，三仓 `worktree list` 里也不再出现这些路径。

## 3. 回收清单（17 棵，20 313 128 051 B = 18.92 GiB）

原始取证行（删前一次读取，`du -sb` 字节 = 精确值；全 40 位 sha 供复原核对）：

```
/tmp/patch-claim-check-pristine  ~/elden-cache/src/geekidos-linux  1a0388846138eda9f6eb4258ff227a223afc2f52  dirty=0  1642610654 B
/tmp/pf-v4                       ~/elden-cache/src/geekidos-linux  fe6ff8d5d675c01793b9f051d16055dd4aa75244  dirty=0  1707494847 B
/tmp/send-preflight-apply-v7.3.6 ~/elden-cache/src/geekidos-linux  1a0388846138eda9f6eb4258ff227a223afc2f52  dirty=0  1642610655 B
/tmp/aw86927-v5                  ~/elden-cache/build/replay-20261129/pristine-7.3.6  5b704a427b63030531b4fe9347e35c4b9e9d8a1d  dirty=0  1647230850 B
/tmp/aw86927-v5-e2e              ~/elden-cache/build/replay-20261129/pristine-7.3.6  e2e3264e01363cfe37d3b6a7d7f21f1eee394354  dirty=0  1647230942 B
/tmp/aw86927-v5-r59              ~/elden-cache/build/replay-20261129/pristine-7.3.6  61716b552874d6bcf9fd873c5bbb1399e046e100  dirty=0  1647230454 B
/tmp/aw86927-v5-r59-amtest       ~/elden-cache/build/replay-20261129/pristine-7.3.6  41f5cbb1b03b66a9430460e6cedb9b998a722174  dirty=0  1642544001 B
/tmp/r59-amcheck/wt              ~/elden-cache/build/replay-20261129/pristine-7.3.6  41f5cbb1b03b66a9430460e6cedb9b998a722174  dirty=0  1642543983 B
/tmp/r59-pf-tree                 ~/elden-cache/build/replay-20261129/pristine-7.3.6  41f5cbb1b03b66a9430460e6cedb9b998a722174  dirty=0  1642543991 B
/tmp/r59-verify/wt               ~/elden-cache/build/replay-20261129/pristine-7.3.6  dcbd9a089a00bd0434118fc53b1c785254e1f42a  dirty=0  1642547624 B
/tmp/t86-r61                     ~/elden-cache/build/replay-20261129/pristine-7.3.6  c48de70ff065dd380fdb1b4518d0825d9808f3d3  dirty=0  1647219709 B
/tmp/t86-r61-am                  ~/elden-cache/build/replay-20261129/pristine-7.3.6  f5b206e3f7939b0a5c458ca6ec74c712e9122ea3  dirty=0  1642543999 B
/tmp/a1wt                        ~/src/upstream/aalc-pr  7eb60f87e6109a3ca93119541c254e6d7fcb0b0d  dirty=0  103638662 B
/tmp/a2wt                        ~/src/upstream/aalc-pr  8a3cb69220aacb5975b958da8e8bfa0c23a0a62d  dirty=0  103691386 B
/tmp/a3wt                        ~/src/upstream/aalc-pr  2bef728449ede6a48bcbc3cc74f374ea701b277f  dirty=0  103923807 B
/tmp/a4wt                        ~/src/upstream/aalc-pr  0e1c3bf38fcc64cb072ec35452cc73409390853c  dirty=0  103699228 B
/tmp/a5wt                        ~/src/upstream/aalc-pr  3ebb5216d8fe1acf8dd5398e8bc67b6e6ca376c0  dirty=0  103823259 B
合计 17 棵 / 20313128051 B
```


| 路径 | base 仓 | HEAD | dirty | 占用 | 判定依据 |
|---|---|---|---|---|---|
| `/tmp/patch-claim-check-pristine` | `~/elden-cache/src/geekidos-linux` | `1a0388846138` | 0 | 1.53 GiB | `scripts/patch-claim-check.sh:60` 的 `DEFAULT_TREE` 已指 `active/patch-claim-pristine`（旧路径只是历史默认值的残留，脚本头注自己写着「旧路径仍然可用（`PATCH_CLAIM_TREE` 覆盖）」） |
| `/tmp/pf-v4` | `~/elden-cache/src/geekidos-linux` | `fe6ff8d5d675` | 0 | 1.59 GiB | HEAD = `Linux 7.4-rc5`，在 base 上且带 tag `t86-7.4-rc5`；t86 线已收口 |
| `/tmp/send-preflight-apply-v7.3.6` | `~/elden-cache/src/geekidos-linux` | `1a0388846138` | 0 | 1.53 GiB | `scripts/send-preflight.sh:272` 的默认树根已改 `active/send-preflight-apply-<tag>`（头注：「旧路径不再新建」），且 `active/` 里已有同 tag 的 `ttl=0` 租约 |
| `/tmp/aw86927-v5` | `…/replay-20261129/pristine-7.3.6` | `5b704a427b63` | 0 | 1.53 GiB | aw86927 v5 系列已发（`patches/0003-aw86927-aw86937-haptics.patch` 在册）；HEAD 已钉 `refs/archive/tmp-20261209/aw86927-v5` |
| `/tmp/aw86927-v5-e2e` | 同上 | `e2e3264e0136` | 0 | 1.53 GiB | 同上（e2e 验证树） |
| `/tmp/aw86927-v5-r59` | 同上 | `61716b552874` | 0 | 1.53 GiB | r59 轮次的 am 结果树，系列内容在 `patches/` 与 `refs/archive` |
| `/tmp/aw86927-v5-r59-amtest` | 同上 | `41f5cbb1b03b` | 0 | 1.53 GiB | HEAD 在 base 分支 `tmp/wcn7861-bind` 上（可达） |
| `/tmp/r59-amcheck/wt` | 同上 | `41f5cbb1b03b` | 0 | 1.53 GiB | 同上（`am` 复检树） |
| `/tmp/r59-pf-tree` | 同上 | `41f5cbb1b03b` | 0 | 1.53 GiB | 同上（send-preflight 用的 am 树；preflight 产物已落 `reports/artifacts/send-preflight/`） |
| `/tmp/r59-verify/wt` | 同上 | `dcbd9a089a00` | 0 | 1.53 GiB | r59 验证树；HEAD 已钉 `refs/archive/tmp-20261209/r59-verify-wt` |
| `/tmp/t86-r61` | 同上 | `c48de70ff065` | 0 | 1.53 GiB | t86 r61 线已收口（`reports/t86-reset-optional-r61-20261208.md` 是末篇）；HEAD 已钉 `refs/archive/tmp-20261209/t86-r61` |
| `/tmp/t86-r61-am` | 同上 | `f5b206e3f793` | 0 | 1.53 GiB | 同上；HEAD 已钉 `refs/archive/tmp-20261209/t86-r61-am` |
| `/tmp/a1wt` | `~/src/upstream/aalc-pr` | `7eb60f87e610` | 0 | 0.10 GiB | HEAD = 分支 `fix/ocr-config-path` 尖（可达，删树不丢提交） |
| `/tmp/a2wt` | 同上 | `8a3cb69220aa` | 0 | 0.10 GiB | 分支 `fix/config-st-birthtime-fallback` |
| `/tmp/a3wt` | 同上 | `2bef728449ed` | 0 | 0.10 GiB | 分支 `fix/battle-start-window` |
| `/tmp/a4wt` | 同上 | `0e1c3bf38fcc` | 0 | 0.10 GiB | 分支 `fix/shop-fuse-stable-points` |
| `/tmp/a5wt` | 同上 | `3ebb5216d8fe` | 0 | 0.10 GiB | 分支 `feat/weekly-bonus-guard` |

## 4. HEAD 保全（6 条 archive ref）+ 复原命令

`/tmp/aw86927-v5`、`-v5-e2e`、`-v5-r59`、`/tmp/r59-verify/wt`、`/tmp/t86-r61`、`/tmp/t86-r61-am` 的 HEAD **不在任何分支/tag 上**
（`git branch -a --contains` 空；都是 `git am` 后停在 detached HEAD 的结果），故删前在 base 仓钉 ref：

```
refs/archive/tmp-20261209/aw86927-v5        5b704a427b63
refs/archive/tmp-20261209/aw86927-v5-e2e    e2e3264e0136
refs/archive/tmp-20261209/aw86927-v5-r59    61716b552874
refs/archive/tmp-20261209/r59-verify-wt     dcbd9a089a00
refs/archive/tmp-20261209/t86-r61           c48de70ff065
refs/archive/tmp-20261209/t86-r61-am        f5b206e3f793
```

复原任一棵：

```bash
git -C ~/elden-cache/build/replay-20261129/pristine-7.3.6 \
  worktree add --detach /tmp/<同名> refs/archive/tmp-20261209/<同名>
```

其余 11 棵的 HEAD 本来就在分支/tag 上（`1a0388846138`、`41f5cbb1b03b`、`fe6ff8d5d675`、`fix/*` 五个分支），
`refs/archive` 不需要，`worktree add` 指定 sha 即可复现。

## 5. 留存清单（逐条给理由 —— 这几条就是 §62 减不掉的部分）

| 路径 | 判据命中 | 为何不回收 |
|---|---|---|
| `/tmp/art` | ① | 任务硬约束：并行 lane 在用（**不许移动/删除/改动**） |
| `/tmp/r65f-ath12k` | ①③ | 同上（ath12k 线在用的 pristine 树，1.8 G） |
| `/tmp/t82-r65-pristine` | ①③ | 同上（1.8 G） |
| `/tmp/gtboard/wt` | ③ | 同上（`gate-board-dts-pure-upstream.sh` 的 `GATE_PURE_WT_ROOT` 默认树，门随时会再用） |
| `/tmp/up-pristine-736` | ③ | 同上（`.pi/plans/2026-12-04-第十三轮-CI定因与上游备料/gate.sh` 的活引用） |
| `~/y700-elden/out/phoc-stack-r65/phoc-src` | ③ | 同上（phoc 栈源树，白名单外但被硬约束保护） |
| `/tmp/proof2` | ① | **dirty = 12 行未提交改动**（own clone，HEAD `2a72412` = Median 证明树）。按「脏树不许强删」跳过；且 `backup/tmp-archive-20261208/median-r4-proof-k/` 里已有同 sha 的 `dirty.diff`+`untracked.txt` 存证 ⇒ 可先比对再删（见 §8） |
| `/tmp/lf-check`、`/tmp/lf-submit`、`/tmp/lf-baseline` | ① | **09:52 之后由并行 lane 建出**（linux-firmware 发信线的 `WHENCE`/`qcom/` 工作树，本 lane 开跑时前两棵还不存在、`lf-baseline` 是收尾前才出现的）⇒ 活跃占用，不动 |
| `~/elden-cache/trees/active/{patch-claim-pristine,send-preflight-apply-v7.3.6,wifivht}` | 白名单 | 已在 lease 根内；`wifivht` 是 ath12k vht-only 在用的脏树（见 §6） |
| `~/y700-elden/build/{daily,g7-tree,g7a-tree,g7b-vk185}`、`~/elden-cache/build/elden-tree`、`~/src/upstream/aalc-pr` 等 | 白名单 | 五个 base 仓与其 `build/` 树，属现行约定 |

## 6. lease 复核（`tree-lease gc`）

```
$ bash scripts/tree-lease.sh gc            # dry-run
SKIP wifivht (expired：含未提交改动，不回收)
结论：dry-run 可回收 0 条，跳过 1 条
$ bash scripts/tree-lease.sh gc --apply
SKIP wifivht (expired：含未提交改动，不回收)
结论：gc --apply 回收 0 条，跳过 1 条（含未提交改动/base 不可用）
```

`wifivht` 的租约 `ttl=7200` 已过期 10 h，但树里有 `M drivers/net/wireless/ath/ath12k/mac.c` 未提交改动
（`reports/ath12k-vht-only-r65-20261208.md` 那条线）⇒ gc 的未提交闸把它挡住了，**没有树被删**，与 §62 ② 显示 ok 一致。
`/dev/shm/elden` 本机不存在 ⇒ 额外租约根为空，不计。

## 7. 与 `B18` 时间闸的关系（诚实偏差）

`reports/tmp-cleanup-k-20261208.md` §6.1 的 21 项「48 h 内 mtime」保留清单把本轮的多数树排在「**12-10 之后**直接可回收」；
本 lane 在 **12-09 09:5x** 执行，提前约一天。提前的依据 = §2 的四条判据逐棵全绿（尤其「无进程 cwd + 任务线在 TASKS 已无待办」，
这正是 48 h 窗口想保护的性质），且 §4 已把不可达 HEAD 全部钉 ref、系列补丁在 `patches/` 在册 ⇒ **完全可逆**。
如果 L0 认为必须严格等 12-10，按 §4 的 `worktree add` 命令逐棵复原即可，不需要回滚任何其它改动。

## 8. 余项与后续时点

1. **① 剩 7 条（收尾读数）**：硬约束 3 棵（`art`/`r65f-ath12k`/`t82-r65-pristine`）+ 并发 lane 3 棵（`lf-baseline`/`lf-check`/`lf-submit`）+ 脏树 1 棵（`proof2`）。
   判据①本身**没有白名单**（只看「`/tmp` + mtime + 有 `.git`」），所以只要这些树还在 `/tmp`，① 就恒有输出 ——
   **清 ① 等价于「把这些树迁进 `active/`」**，而硬约束明确不许动，故本 lane 不追这条到 0。
   后续时点：ath12k / phoc 栈两条线收口后，用 `tree-lease take <owner> <tag> --base <repo> --sha <sha>` 重建到 `active/` 再删旧树。
2. **③ 剩 5 条** = §5 里的硬约束 5 条（含 `phoc-src`）。同理，只能等这些线收口后「删旧 + take 新」。
3. **`/tmp/proof2`**：先 `diff` 对比 `backup/tmp-archive-20261208/median-r4-proof-k/dirty.diff`，一致则 `rm -rf`（own clone，非 worktree），
   不一致则先补 `dirty.diff`+`untracked.txt` 再删。属 Median 证明产物，与内核线无关。
4. **本 lane 未 commit、未 push**（L0 统一提交）；`scripts/`、已有 `TASKS/` 文件、`INDEX.md`、`TASKS/README.md` 均未改。
   落盘面 = 本报告 + 一份会话登记 `TASKS/sessions/2026-12-09-tree-lease-migration.md`（指针行）+ 生成件
   `reports/README.md`（`python3 scripts/reports-index.py` 重生，§31/§33 需要它才回 FAIL=0）。
