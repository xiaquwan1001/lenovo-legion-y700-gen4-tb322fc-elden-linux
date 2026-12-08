# 内核树 lease 接线（lane L）：6 处旧调用面接进 `scripts/tree-lease.sh`

日期：2026-12-08 · 依据：`reports/tree-lease-impl-20261208.md` §5（逐条改法）+ `scripts/tree-lease.sh` 头注
性质：**接线**（不改判据语义；只改默认树根 + 接 `take/release` + 补 trap）。§62 的判据一行未动。

---

## 0. 结论

6 处**全部接上**，每处都跑过：`bash -n` + 自带 selftest（或 `--help` + 最小真实调用）+ **pre-commit hook 环境**
（`GIT_INDEX_FILE=.git/index`）下再跑一次。收尾读数：`check-doctor --fast` **FAIL=0**，§62 ③ **19 → 19（持平）**。

两个「顺手必须做，否则接线根本不通」的发现，均已在本轮修掉并写进代码注释：

1. **hook 环境会掐死 `worktree add`**（PITFALLS #874 同族）：`.githooks/pre-commit` 导出
   `GIT_DIR`/`GIT_INDEX_FILE`，`tree-lease take` 的 `git worktree add` 会拿**外层仓的 index**，
   实测 `fatal: .git/index：打开索引文件失败: 不是目录` ⇒ 建不出树、且报错点离真因很远。
   6 个脚本一律在入口 `unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
   GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX GIT_QUARANTINE_PATH`。
2. **`take` 被打断会留一棵「有树无租」**：`git worktree add` 内核树要几秒~几十秒，timeout/SIGTERM 正好落在
   中间时租约还没写出来。四处带 trap 的脚本因此在收尾里补一手：**租约不存在但目录在 ⇒ `worktree remove --force`**。
   （实测见 §1.1 用例 D：SIGTERM 打断 `rambuild new`，树 / 租约 / worktree 注册三样都归零。）

---

## 1. 逐处

### 1.1 `scripts/rambuild.sh`（3 处裸 `worktree add` → `take`；改前 trap 计数 0）

| 面 | 改前 | 改后 |
|---|---|---|
| `cmd_ensure`（重建缺失树） | `git -C $KREPO worktree add --detach "$p" "$b"` | `lease_take "t-$n" "$b"`；manifest 里的旧路径列跟着租约路径改写 |
| `cmd_new` | `path=$RAM_ROOT/t-$name` + `worktree add` | `lease_take "t-$name" "$base"`（tag=`t-<name>`，树 = `$LEASE_ROOT/active/t-<name>`） |
| `cmd_mirror` | `worktree add` 后 `rsync` | 同上；`rsync` 失败 ⇒ 树被收尾回收 |
| `cmd_evict` | `/bin/rm -rf` + `worktree prune` | 有租约 ⇒ `tree-lease release`（仍先 snapshot）；无租约才走老路 |

- **树根留在 `RAM_ROOT`（默认 `/dev/shm/elden`）**，不搬去 `~/elden-cache/trees/active/`：
  本脚本的**全部意义**就是 tmpfs 内核树（`measure` 记的 fs、`evict` 的分类、`MIN_AVAIL_GIB` 守卫都按 RAM 树算）。
  搬走 = 改产品语义，超出「只改默认路径与清理」；因此租约根随树根（`RAMBUILD_LEASE_ROOT`，默认 `= RAM_ROOT`）。
  **代价（已登记为残留风险 R1）**：登记簿在 tmpfs ⇒ 与树同生灭，`tree-lease list`/`gc` 看不到 rambuild 树。
- **trap 位置**：脚本级 `trap lease_free EXIT INT TERM`（lease 助手块内）。
  `lease_free` **只在「树还没接进 manifest」时回收** —— `new`/`mirror`/`ensure` 正常跑完后树是**产物**
  （删它只有 `evict` 一个入口），无条件 `release` 会把刚建好的树立刻删掉，等于把 rambuild 变成空转。
  「接进 manifest ⇔ `lease_keep`」也是失败路径的判据：`rsync`/`cp` 中途死 ⇒ 未 keep ⇒ 收尾回收。
- **`--ttl 7200`**（同 CPU 槽位量级；本 root 下 TTL 只作记录，因为 gc 看不到 tmpfs 登记簿）。
- 兼容变量：`RAMBUILD_LEASE_ROOT`、`RAMBUILD_LEASE_TTL`、`RAMBUILD_TREE_LEASE`（新增，均有默认值）。
  `RAM_ROOT`/`KREPO`/`SNAP_ROOT` 等旧变量一个没动。
- 自测（无 `--self-test`，按约定跑 `--help` + 最小真实调用，夹具 = `mktemp -d` 里的小仓）：

```
bash scripts/rambuild.sh --help                                        rc=0（头注释仍是 2..33 行）
A) mirror 中途 rsync 失败（opendir EACCES ⇒ rc=23）⇒ 树/租约/注册 三清零  rc=23
B) new 正常完成 ⇒ 租约在（ttl=7200）、树在                                    rc=0
C) evict ⇒ 租约与树都消失                                                     rc=0
D) SIGTERM 打断 new（真内核仓，worktree add 途中）⇒ 树/租约/注册 三清零      kill -TERM
E) ensure 按 manifest 重建缺失树（新根 path 与旧 manifest 行同步改写）⇒ 租约在 rc=0；再 evict ⇒ 租约 0
hook 环境（GIT_DIR=.git GIT_INDEX_FILE=.git/index）new / evict             rc=0 / rc=0
```

> 注：`evict` 在 hook 环境下**改前**会在 `cmd_snapshot` 的 `git -C "$path" rev-parse HEAD` 上翻车
> （`rc=128`，`GIT_INDEX_FILE` 解析失败）——入口 `unset` 之后 rc=0；这条属 PITFALLS #874 同族，顺手修掉。

### 1.2 `scripts/check-series-selfcontained.sh`（`mktemp -d /tmp/cssc-XXXXXX`，trap 0）

- **选 take，不选「mktemp + trap remove」**。量化：
  - trap-only 能覆盖的 = 正常退出 + INT/TERM；覆盖不了的 = `timeout -k` 的 **KILL 段**、
    宿主 OOM、机器掉电 —— 这几种都留下一棵**看不出归属**的树（旧写法连 owner 都没处写）。
  - take 多给的 = ① owner 标签（`y700-elden:cssc`）② TTL 1800 ⇒ `gc` 可收 ③ 路径落在 `active/`
    ⇒ §62 ③ 不会再把 cssc 的树点名 ④ 唯一 tag（`cssc-<pid>-<RANDOM>`）保留并发互不撞。
  - 代价：多一次 `flock` + `mkdir`（毫秒级），无额外编译成本。
- **trap 位置**：脚本级 `trap 'release_lease; [ -n "$SELFTEST_TMP" ] && rm -rf "$SELFTEST_TMP"' EXIT INT TERM`。
  `run_gate` 的两条正常/异常出口仍调 `cleanup_worktree`（现在它优先走 `release_lease`）。
  `LEASE_ID` 在调 `take` **之前**就占上，所以 take 被打断也能清半成品树。
- `--self-test` 把租约根指到夹具目录（`CSSC_TREE_LEASE_ROOT`），**不碰**真登记簿。
- 兼容变量：`CSSC_TREE_LEASE`、`CSSC_LEASE_TTL`、`CSSC_TREE_LEASE_ROOT`（新增）；`CSSC_REPO` 保留。
- 自测：`--self-test` → `SELF-TEST: PASS` rc=0（正例 2 枚 PASS / 负例停在 0002）；
  hook 环境同命令 rc=0。真调用（`patches/upstream/arm-smmu-qcom-smr-mask-20261204 --repo geekidos-linux`）
  rc=0，收尾 `active/` 下无 cssc 残留。

### 1.3 `scripts/patch-claim-check.sh`（`DEFAULT_TREE=/tmp/patch-claim-check-pristine`）

- 默认树 = `~/elden-cache/trees/active/patch-claim-pristine`，登记为**长期单例**（`--ttl 0`，`patch-claim-pristine`）。
  树已在 ⇒ `renew` 心跳；树没有 ⇒ `take`（`--sha <v7.3.6-base|v7.3.6>`）。
- **旧路径兼容**：`PATCH_CLAIM_TREE=/tmp/patch-claim-check-pristine` 仍走老路（树路径不在 `active/` 下 ⇒
  不登记、`worktree add` 建树），语义与改前一致。`/tmp` 里那棵既有树**没删没动**。
- 树在但没租约（例如手工删过 `.leases/`）⇒ 只打一行提示（`tree-lease` 没有 `adopt`，不凭空造登记）。
- §62 白名单：**不需要新增** —— 新路径就在 `$ACTIVE_DIR/` 前缀下（`scripts/doctor/62-tree-lease.sh` 一字未改）。
- 兼容变量：`PATCH_CLAIM_TREE`（旧的行为复位键）、`PATCH_CLAIM_LEASE`、`PATCH_CLAIM_TREES_ROOT`、
  `PATCH_CLAIM_TREE_TTL`（新增）。
- 自测：`--self-test` rc=0（12 例）；hook 环境 rc=0。真调用：首次建树 5.7 s、`RESULT: PASS`，
  `tree-lease list` 显示 `fresh patch-claim-pristine ... ttl=0`；第二次起直接复用。

### 1.4 `scripts/send-preflight.sh`（`APPLY_WT=/tmp/send-preflight-apply-$BASE_TAG`）

- 默认 = `~/elden-cache/trees/active/send-preflight-apply-<base-tag>`，长期单例（`--ttl 0`，跨重复用同一棵）。
- **`:421` 的相等比较同步改**：新增 `APPLY_WT_DEFAULT` 并在建树前赋值，比较对象从
  `"/tmp/send-preflight-apply-$BASE_TAG"` 换成 `"$APPLY_WT_DEFAULT"`（等价性保持：`--tree` 分支与
  `TREE_FROM_BASELINE=1` 分支的判定条件逐字不变，只是路径常量不再写死 `/tmp`）。
- 回退/边界：`SEND_PREFLIGHT_APPLY_ROOT=/tmp` ⇒ 完全回到旧行为；base tag 里带 `/`（分支名）⇒
  该条不登记、走老路 `worktree add`（不会因为 tag 非法而拒跑）。
- 兼容变量：`SEND_PREFLIGHT_APPLY_ROOT`、`SEND_PREFLIGHT_TREE_LEASE`（新增）；`TREE_LEASE_ROOT` 沿用。
- 自测：`--self-test` → **5/5 ok**，rc=0（32.5 s）；hook 环境 rc=0（5/5）。
  真调用（arm-smmu 系列 `--base v7.3.6`）`PREFLIGHT_OK`，`tree:` 打印新路径，receipt 已删（不留未跟踪产物）。

### 1.5 `scripts/gate-upstream-dtbs.sh`（`WT_ROOT=/tmp/gate-dtbs`）

- `WT_ROOT` 默认 = `~/elden-cache/trees/active`；obj/日志拆出到 `~/elden-cache/trees/gate-dtbs/`
  （`GATE_DTBS_WORK_ROOT`）：obj 不是 worktree，放 `active/` 下会被 `tree-lease list` 误报成
  `[unregistered]`。新增覆盖点 `GATE_DTBS_WT_ROOT`。
- 建树前 `take`（tag = 系列目录名）、复用时 `renew`、收尾 `release`；`--keep` 时**保留树与租约**
  （本来就是跨轮缓存，TTL 0）。树根被覆盖到 `active/` 之外 ⇒ 不登记、走老路（保留 `--self-test` 与本机实验能力）。
- trap：文件原本已有 `trap cleanup EXIT`，`cleanup` 改成「有租约 ⇒ `lease_release`，否则老逻辑」；
  `lease_release` 带半成品兜底（见 §0-2）。
- 兼容变量：`GATE_DTBS_WT_ROOT`、`GATE_DTBS_WORK_ROOT`、`GATE_DTBS_TREE_LEASE`、`GATE_DTBS_LEASE_TTL`
  （新增）；`GATE_DTBS_REPO` 保留。
- 自测：`--self-test` → `SELF-TEST PASS`（正样本 rc=0 / 反样本 rc=1），**rc=0，14m34s**；
  hook 环境同命令 **rc=0，12m25s**。真调用（arm-smmu 系列，8.6 s）：`tree-lease take` → 汇总 → 收尾释放，
  `active/` 无残留。`--keep` 复跑验证 `复用 + renew`（日志里 lease 年龄刷新）。

### 1.6 `scripts/gate-board-dts-pure-upstream.sh`（`${GATE_PURE_WT_ROOT:-/tmp/gtboard}`）

- `WT_ROOT` 默认 = `~/elden-cache/trees/active`，树名 `gate-pure-wt`（tag 同名）；obj/日志到
  `~/elden-cache/trees/gate-pure/`（`GATE_PURE_WORK_ROOT`，新增覆盖点）。`GATE_PURE_WT_ROOT` 保留。
- 同 §1.5 的 take/renew/release + 半成品兜底。**`--self-test` 的四个例子仍指到夹具根**
  （`~/elden-cache/trees/gate-pure-selftest/…`）⇒ 自检不碰真登记簿、不产生真 lease（实测收尾 `active/` 干净）。
- 连带：`scripts/doctor/37-board-dts-pure-upstream.sh` 的**一行日志路径**（门红时打的
  `日志 /tmp/gtboard/logs/run-{a,c}.log`）跟着改成新默认 —— 只是打印串，判据未动。
- 自测：`--self-test` → `SELF-TEST PASS`（44 / 45=44+1 / 35+9=44 / 删一条 35→36 且 rc=1），
  **rc=0，6m45s**；hook 环境 **rc=0，7m20s**。真调用（`--jobs 6`，1m47s）`tree-lease take gate-pure-wt`
  → run A=1 / run C=44 → 释放；`~/elden-cache/trees/gate-pure/logs` 按设计恒留。

---

## 2. 自测读数汇总

| 面 | `bash -n` | 自带 selftest（裸跑） | selftest（`GIT_INDEX_FILE=.git/index`） | 最小真实调用 |
|---|---|---|---|---|
| rambuild.sh | rc=0 | 无（`--help` rc=0） | `new`+`evict` rc=0 / rc=0 | 见 §1.1 A–E，全绿 |
| check-series-selfcontained.sh | rc=0 | PASS rc=0 | PASS rc=0 | arm-smmu 系列 rc=0，无残留 |
| patch-claim-check.sh | rc=0 | PASS rc=0（12 例） | PASS rc=0 | 首次建树 5.7 s，`RESULT: PASS` |
| send-preflight.sh | rc=0 | 5/5 rc=0（32.5 s） | 5/5 rc=0 | `PREFLIGHT_OK`（arm-smmu） |
| gate-upstream-dtbs.sh | rc=0 | SELF-TEST PASS rc=0（14m34s） | SELF-TEST PASS rc=0（12m25s） | 8.6 s，take→release |
| gate-board-dts-pure-upstream.sh | rc=0 | SELF-TEST PASS rc=0（6m45s） | SELF-TEST PASS rc=0（7m20s） | 1m47s，run A=1 / run C=44 |

---

## 3. 自验收

```
$ bash scripts/doctor/62-tree-lease.sh
  ③ 未登记 worktree：19 条（**改前 19 条 → 改后 19 条，持平**）
  ① 6 棵（本轮开工时）→ 7 棵（收尾）：多出那 1 棵是并行 lane 在 /tmp 新造的；本轮 6 处接线一棵没进 /tmp
  ② 0 条（两棵 `--ttl 0` 单例都判 fresh，`gc` dry-run 可回收 0 条）
  == 62 汇总: FAIL=0

$ timeout -k 10 600 bash scripts/check-doctor.sh --fast
  == 汇总: FAIL=0  WARN=3  墙钟=4.060s
  WARN 分类（全部存量，非本轮）：
    ① 62 ①：/tmp 下上线后新建的 git 树 7 棵（别的 lane 在 /tmp 上继续造树；本轮的 6 处接线一棵没进 /tmp）
    ② 62 ③：未登记 worktree 19 条（几乎全在 /tmp，含改前就在的 /tmp/patch-claim-check-pristine、
       /tmp/send-preflight-apply-v7.3.6 —— 按约束「不删 /tmp 任何东西」保留）
    ③ HISTORY/days 落后（HEAD 往前走，与本轮无关）

$ git status --short     # 只有边界内文件
 M PITFALLS/README.md                                ← #874 那行的「已修 =」补上这 6 处（编号/正文不动）
 M TASKS/sessions/2026-12-08-仓库重整批次4.md          ← 一篇指针行（否则 §33 reports 孤儿门红，实测 0 孤儿）
 M scripts/check-series-selfcontained.sh
 M scripts/doctor/37-board-dts-pure-upstream.sh      ← 仅一行日志路径串
 M scripts/gate-board-dts-pure-upstream.sh
 M scripts/gate-upstream-dtbs.sh
 M scripts/patch-claim-check.sh
 M scripts/rambuild.sh
 M scripts/send-preflight.sh
 ?? reports/tree-lease-wiring-20261208.md            ← 本报告
```

（连带核过的门：`scripts/doctor/33-reports-orphan.sh` 0 孤儿、`24-scripts-index.sh` 未变（没加新脚本）、
`37-board-dts-pure-upstream.sh` 账本命中 rc=0。）

**③ 为什么只「持平」不「下降」**：改前那 19 条里，属于这 6 处的只有
`/tmp/patch-claim-check-pristine` 与 `/tmp/send-preflight-apply-v7.3.6` 两条，而它们是**既有树**，
本轮约束是「不删 /tmp 任何东西」。新默认路径都在 `active/` 下（免白名单），所以**以后**这两个脚本
每跑一次都不会再增加 ③ 的分子；要把这 2 条从分母里去掉 = 单独一轮的 `/tmp` 清理裁决。

---

## 4. 兼容变量一览（全部**新增**，旧变量一个没删）

| 变量 | 默认 | 作用 |
|---|---|---|
| `RAMBUILD_LEASE_ROOT` | `$RAM_ROOT`（`/dev/shm/elden`） | rambuild 的租约根（树与租约同根） |
| `RAMBUILD_LEASE_TTL` | `7200` | rambuild 租约 TTL |
| `RAMBUILD_TREE_LEASE` | `<repo>/scripts/tree-lease.sh` | 换 tree-lease 实现 |
| `CSSC_TREE_LEASE_ROOT` | 空（= tree-lease 默认根） | `--self-test` 隔离用 |
| `CSSC_LEASE_TTL` / `CSSC_TREE_LEASE` | `1800` / 默认实现 | 同 §1.2 |
| `PATCH_CLAIM_TREE` | **已有**（原 `/tmp/...`，现为空即用新默认） | 指到 `active/` 外 ⇒ 老路建树、不登记 |
| `PATCH_CLAIM_TREES_ROOT` / `PATCH_CLAIM_TREE_TTL` / `PATCH_CLAIM_LEASE` | 默认根 / `0` / 默认实现 | 同 §1.3 |
| `SEND_PREFLIGHT_APPLY_ROOT` | `$ACTIVE_DIR`（设 `/tmp` = 完全回旧行为） | apply worktree 根 |
| `SEND_PREFLIGHT_TREE_LEASE` | 默认实现 | — |
| `GATE_DTBS_WT_ROOT` / `GATE_DTBS_WORK_ROOT` | `$ACTIVE_DIR` / `$TREES_ROOT/gate-dtbs` | 树根 / obj+日志根 |
| `GATE_DTBS_TREE_LEASE` / `GATE_DTBS_LEASE_TTL` | 默认实现 / `0` | — |
| `GATE_PURE_WT_ROOT` / `GATE_PURE_WORK_ROOT` | `$ACTIVE_DIR` / `$TREES_ROOT/gate-pure` | 树根 / obj+日志根 |
| `GATE_PURE_TREE_LEASE` / `GATE_PURE_LEASE_TTL` | 默认实现 / `0` | — |

回退 = 反向改这 7 个文件；树与租约可直接 `tree-lease release <tag>`（`--ttl 0` 的两棵不会自己消失）。
`/tmp` 既有树一律没动，要回收是另一轮的事。

---

## 5. 残留风险

- **R1（唯一实质风险，rambuild）**：`rambuild` 的租约根跟着树根留在 tmpfs（`/dev/shm/elden`）⇒
  登记簿与树同生共灭：① `tree-lease list` / `gc` 看不到 rambuild 树，TTL 实际不生效；
  ② 机器重启后 `.leases/*` 与树一起消失，`geekidos-linux` 的 worktree 注册表会留「幽灵条目」——
  由 `rambuild ensure` / `evict` 里既有的 `git worktree prune` 清掉（行为同改前）。
  本轮拿到的收益是确定的：**owner 标签 + EXIT/INT/TERM 下的树回收**（§1.1 A/D 实测）。
  要更进一步的正解是给 `tree-lease` 加 `--path`（树路径与登记簿分离），那是 tree-lease 自身的改动，不在本轮。
- R2（小）：`send-preflight` 的单例树若在 `worktree add` 中途被打断，会留半成品目录且**没有**租约；
  下一轮看到目录存在就直接复用（与改前 `/tmp` 下的行为一致）。`patch-claim-check` 同样情形会打提示。
- R3（小）：`gate-board-dts-pure` 的 `--self-test` 夹具根在 `~/elden-cache/trees/gate-pure-selftest/`，
  跑的过程中那棵夹具树会**短暂**计进 §62 ③（不在 `active/` 也不在白名单），跑完即清（本次实测收尾干净）。
