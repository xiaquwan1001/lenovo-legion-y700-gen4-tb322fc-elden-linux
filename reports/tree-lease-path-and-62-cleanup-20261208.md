# tree-lease `--path` + §62 降数量（2026-12-08 第六十四轮）

**一句话**：`scripts/tree-lease.sh` 加**额外租约根**（`--path <根>` / `TREE_LEASE_EXTRA_ROOTS`，可重复），
`§62` 据此把 `rambuild` 的 `/dev/shm/elden` 一起扫（默认根看不见的那类租约）；同轮按 lane K 的同一套
准入判据收回 `/tmp` 6 棵树 **2 998 350 979 B（2.79 GiB）** ⇒ `df avail /` 277 784 117 248 → 280 783 761 408 B；
§62 的 ① 判据 **8 → 2**（剩余两棵在 B18 的 48 h 保留清单里）。

## 1. 改了什么（脚本）

| 件 | 改动 | 自测 |
|---|---|---|
| `scripts/tree-lease.sh` | ①「多租约根」：`leases_dir_of`/`active_dir_of`/`roots_list`/`add_extra_root`/`resolve_lease`；`list/brief/json/gc/renew/release` 都收 `--path <根>`（`json` 每项加 `leaseRoot`，顶层加 `roots[]`）②`gc` 按根逐个扫、日志落各自 `<根>/gc.log` ③`TREE_LEASE_DIR` 若不在 `TREE_LEASE_ROOT` 下则忽略并提示（只换 ROOT 忘了换 DIR 会把租约写进另一个根——自测 N5 首次就是这么红的） | `--selftest` **6/6**（1 正控 + 5 阴控；新增 N5 = 额外根「不给 --path 看不见 / 给了 gc 点名」） |
| `scripts/doctor/62-tree-lease.sh` | ② 判据委托 `gc --path <根>` 扫 `TREE_GATE_EXTRA_ROOTS`（默认 `/dev/shm/elden`，不存在即空）；白名单补 `<额外根>/active/` | `--selftest` **4/4**（新增 X4 = 额外根里的过期 lease 被点名；前 3 条阴控不变） |
| `scripts/README.md` | 生成件随 header 刷新（`tree-lease.sh` 描述加 `--path`；引用计数 16/28） | `gen-scripts-index.py --check` rc=0 |

为什么需要它（台账 `B18` 原注）：「`rambuild.sh` 的租约根随 tmpfs 树根（`LEASE_ROOT=$RAM_ROOT=/dev/shm/elden`），
`tree-lease list/gc` 看不到它，§62 也就看不见」。现在 `TREE_LEASE_EXTRA_ROOTS=/dev/shm/elden bash scripts/tree-lease.sh list`
或 `gc --path /dev/shm/elden` 直接可见，§62 默认就扫。

## 2. `/tmp` 回收（6 棵，2.79 GiB）

准入判据 = lane K 的三条（时间 / 非活引用 / 可重建或存档），并且**排除** `reports/tmp-cleanup-k-20261208.md`
§6.1 的 21 项保留清单（那批按台账 `B18` 排 **12-10 之后**）。逐棵判据与 `MANIFEST.md`：`backup/tmp-archive-20261208/<名>-k/`。

| 原路径 | 字节 | HEAD | dirty | 可重建依据 |
|---|---|---|---|---|
| `/tmp/laneghead` | 4 191 980 | `40d89e5` | 0 | HEAD 在 `~/Median` |
| `/tmp/median-r3-gateproof` | 32 537 552 | `ef216b1` | 25 | HEAD 在 `~/Median`；改动 = 门禁反例注入，已存 `dirty.diff`+`untracked.txt` |
| `/tmp/median-r4-proof` | 36 348 071 | `2a72412` | 10 | 同上 |
| `/tmp/pf-copy` | 10 254 703 | `c0f8357` | 0 | HEAD 在 `~/elden-cache/build/phosh-fork-1156439{-r59}` |
| `/tmp/pub-snap2` | 754 281 112 | `8d5d9ae` | 0 | HEAD 已在 `origin/main`（`merge-base --is-ancestor` 通过） |
| `/tmp/v2rc5chk` | 1 677 669 103 | 无（空 `git init`，0 对象） | 不可算 | `git -C ~/elden-cache/src/geekidos-linux archive fe6ff8d5d675c \| tar -x` 可复原（原始命令在 `.pi/sessions/2026-12-08T06-41*`） |

删除前后：`/tmp` 一级目录里仍有 64 个 git 树（大头在 B18 清单内）；进程 cwd 闸 = 6 棵全 0 占用；
删后逐棵 `[ -e ]` 复核 = 0 残留。

## 3. 读数（可复核）

```
$ bash scripts/doctor/62-tree-lease.sh --selftest        # 4/4
$ bash scripts/tree-lease.sh --selftest                  # 6/6
$ bash scripts/check-doctor.sh --only 62
  [warn] ① /tmp 下上线后新建的 git 树：/tmp/t86-r61、/tmp/t86-r61-am（共 2 个）   # 改前 8 个
  [ok]   ② 无过期/可回收的 lease
  [warn] ③ 未登记 worktree：19 条（B18 的 48h 窗口项 + 活引用项；12-10 后回收）
  == 62 汇总: FAIL=0 WARN ==
$ bash scripts/check-doctor.sh --fast                    # FAIL=0，WARN 仍只有 §62 两条
$ df -B1 --output=avail / | tail -1
  277784117248 → 280783761408
```

③ 的 19 条**故意没动**：逐条落在 lane K §6.1（48 h 窗口，B18 排 12-10 之后）、§6.2（活引用：
`patch-claim-check-pristine` / `phosh-up` / `up-pristine-736`）、§6.3（深度近写）三档里，
现在就删等于绕过 B18 的时间闸。

## 4. 裸 `worktree add` 复查（§62 降数量的第二半）

```
$ grep -rn 'worktree add' scripts/ tools/ | grep -v tree-lease
```

命中全部落在两处**显式兜底分支**（`gate-upstream-dtbs.sh:204`、`gate-board-dts-pure-upstream.sh:263`）与
`patch-claim-check.sh:135` 的「树根不在 `active/` ⇒ 不登记租约」兼容路：三条都在分支里 `say` 了
「不登记租约」，属于设计内；其余命中全是注释。⇒ 没有脚本在偷偷裸建树。

## 5. 余项

- `B18`（12-10 之后）：21 项 / 20.42 GiB + §6.4 的 11 棵四桶外内核树（判据加「HEAD 在本地对象库」）。
- 额外根的**树**（不是租约）仍只在 `/dev/shm` 下，随 tmpfs 消失；本轮的 `--path` 只解决「看得见租约」。
