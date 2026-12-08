# 内核树 lease/地契落地（lane J）——实现与验收

日期：2026-12-08 · 依据：`reports/tmp-tree-policy-20261208.md` §4（形态 + 9 条最小改动清单）、§6（门禁判据）
性质：**落地实现**。本轮只写新件 + 4 处接线；§4.2 里 6 处调用面（rambuild 等）**单独一轮**，本轮只给改法（见 §5）。

---

## 1. 形态与状态文件（照 §4.1）

```
~/elden-cache/trees/
├── .leases/<id>.lease     # 状态根，**不在 /tmp**
├── active/<tag>/          # 在用树（git worktree add --detach）
├── pi/                    # pi-subagents 的 worktreeBaseDir（本轮已接）
└── gc.log                 # gc --apply 的流水
```

lease 文件 = **一行 TSV，9 列固定**：

```
id  tag  owner  round  created  ttl  pid  path  base
```

- `id = tag`（tag 自带唯一性，`ls .leases` 一眼可读；tag 限定 `[A-Za-z0-9._-]`，因为要当目录名）；
- `created/ttl` = epoch 秒，**ttl=0 ⇒ 永不自动回收**（给 §4.2 #4 的长期单例）；
- `pid` 非 0 时探活（`kill -0`），死后 90 s（`GRACE_SEC`，同 `build-slot`）判可回收；
- 默认 TTL = **7 天**（§5.2：磁盘量级 ≠ CPU 槽位的 2 h）。

`.leases/` 与 `active/` 都在 `~/elden-cache` ⇒ `/tmp` 变 tmpfs 时不会「有树无租」（§5.3）。

## 2. `scripts/tree-lease.sh` 接口

| 动作 | 行为 |
|---|---|
| `take <owner> <tag> --base <repo> [--sha <c>] [--ttl S] [--pid P] [--round R]` | 对 `<repo>` 的 worktree registry 持锁（`flock` 于 `git rev-parse --git-common-dir` 下的 `tree-lease.lock`）→ `worktree prune`（清幽灵注册）→ `worktree add --detach active/<tag>` → 写 lease |
| `list` | 人读表（state/id/owner/年龄/ttl/path）+ `active/` 下**没有 lease 的目录只报不删** |
| `brief` / `json` | 一行结论 / 机读（含 `state=fresh\|expired\|pid-gone`） |
| `renew <id> [--ttl S]` | 刷新 `created`（心跳），ttl 缺省沿用 |
| `release <id>` | `worktree remove --force` + 删 lease；目录已失踪 ⇒ `worktree prune` + 删 lease |
| `gc [--apply]` | **默认 dry-run**；可回收 = `expired` / `pid-gone` / `dir-gone`；**含未提交改动（`git status --porcelain` 非空）一律 `SKIP` 并点名**；`--apply` 才删，并记 `gc.log` |
| `--selftest` | 1 正控 + 4 阴控（见 §3） |

`set -uo pipefail`；`bash -n` 过。测试用时钟覆盖 `TREE_LEASE_NOW=<epoch>`（只给 selftest/门夹具造「已过期」，避免 `sleep`）。

**相对 §4 的偏离（3 条，均为实现细节，不改语义）**：① `id=tag` 而不用随机 id（可读性 + `release <tag>` 好记）；
② `gc` 额外**只报** `active/` 下无 lease 的目录（不删，交人工裁决）；③ 无 `adopt --scan /tmp` 子命令——§4.3 的迁移扫描与 lane H 的清理撞车，且 §6 判据 ① 已由 §62 门点名覆盖。

## 3. 读数（原始输出见 §7）

`scripts/tree-lease.sh --selftest` → **5/5，rc=0**：

- P1 正控：`take→release` 全链（树与 lease 各自消失）；
- N1 阴控：过期未释放 ⇒ `gc` dry-run 点名 `exp` **且不删**（默认只读）；
- N2 阴控：无 owner ⇒ **rc=2** 判非法、无残留；
- N3 阴控：目录失踪但 lease 在 ⇒ `gc --apply` 清 lease 并点名；
- N4 阴控：含未提交改动 ⇒ `gc --apply` **跳过并点名**，树与 lease 都在。

夹具 = 临时 `git init --bare` + 一次 commit（`commit-tree` + `update-ref HEAD`；bare 仓不能 `git commit`），
全程 `TREE_LEASE_ROOT`/`TREE_LEASE_DIR` 指到 `mktemp -d`，**不碰真仓、不碰 `/tmp`**。

## 4. `scripts/doctor/62-tree-lease.sh`（§6 判据）

三条判据，**首版全 WARN**（存量会让 FAIL 恒红）：

| # | 判据 | 真值读数（2026-12-08） |
|---|---|---|
| ① | `/tmp` 一级目录里 mtime 晚于 2026-12-08 且是 git 树 ⇒ WARN 点名 | **7 棵**（`/tmp/laneghead`、`median-r3-gateproof`、`pf-copy`、`pub-snap2`、`r481-base` …） |
| ② | `tree-lease gc`（dry-run）判可回收的 lease ⇒ WARN 点名 | **0 条**（`.leases/` 尚未建立） |
| ③ | 五个 base 仓 `worktree list` 中不在 `active/` 也不在白名单的路径 ⇒ WARN 点名数量 | **34 条**（几乎全是 `/tmp/*`） |

- 反作弊 `--selftest`：临时夹具造三类坏件各 1 条（新树 / 过期 lease / base 外 worktree）并断言检测函数抓到；
  另两条干净对照（mtime 2020 的旧树、`active/` 内 worktree）必须**不误报** ⇒ **3/3，rc=0**。
- 裸跑顺序照 `25-out-status.sh`：**先反作弊、再真值**；反作弊失败 ⇒ `[FAIL]`（判据可信度问题），三条判据本身只 `[warn]`。
- 白名单（前缀匹配）= `~/elden-cache/trees/active/`、`~/elden-cache/trees/pi/`、`<repo>/build/`；
  base 仓自身（`worktree list` 第一条）跳过。base 清单 = §1.4 的 5 个，可用 `TREE_GATE_BASES` 覆盖。
- 分档：只读，实测 **0.16–0.28 s** ⇒ 进 fast。

## 5. 接线（本轮做了 4 处）

1. `.pi/AGENT-OPS.md` §3 加**一行**硬线：树一律 `tree-lease take`，树根 `~/elden-cache/trees/active/`，
   `/tmp` 只放可随时删的中间产物，文档里的 `/tmp/<name>` 是历史复现路径（不改 `AGENTS.md`，理由同 §4.2）。
2. `.pi/settings.json` `subagents.worktreeBaseDir = "~/elden-cache/trees/pi"`（方案 D，0 新代码；**保留**已有键）。
3. `scripts/check-doctor.sh`：`ALL` + `FAST` 登记 `62-tree-lease.sh`，并在头注释补档位行 + 立节理由（照其它门形状）。
4. `scripts/README.md` 由 `scripts/gen-scripts-index.py` 重新生成（538 入口，§24 门 `--check-struct` 绿）。

### 6 处待接面（本轮**故意不碰**，避免与并行 lane 撞车）——下一步改法

| 面 | 现状 | 下一步 |
|---|---|---|
| `scripts/rambuild.sh:78,90,106` | 三条裸 `worktree add`，**trap 计数 0** | 每次 `ID=$(tree-lease take ... --base <repo> --ttl 7200)` 后 `trap 'tree-lease release "$ID"' EXIT INT TERM`；`worktree add` 改为读 lease 打印的 path |
| `scripts/check-series-selfcontained.sh:39` | `mktemp -d /tmp/cssc-XXXXXX`，trap 0，泄漏后连归属都看不出 | `tree-lease take "y700-elden:cssc" cssc-$$ --base <repo> --ttl 1800` + `trap 'release' EXIT` |
| `scripts/patch-claim-check.sh:49` | `DEFAULT_TREE=/tmp/patch-claim-check-pristine`，永久驻留 | 改 `active/patch-claim-check-pristine`，`take ... --ttl 0`（长期单例）并登记进 §62 白名单（或保留在 active/ 即免白名单） |
| `scripts/send-preflight.sh:261` | `/tmp/send-preflight-apply-<tag>`，每个 base tag 一棵、线性增长 | `active/send-preflight-apply-<tag>` + `--ttl 0`（跨轮复用同一棵）或每轮 `release`；§62 ③ 会自动覆盖 |
| `scripts/gate-upstream-dtbs.sh:50` | `WT_ROOT=/tmp/gate-dtbs`，**唯一做对的样板**（有 trap+remove） | 只改默认根为 `active/gate-dtbs`，cleanup 逻辑不动 |
| `scripts/gate-board-dts-pure-upstream.sh:81` | `${GATE_PURE_WT_ROOT:-/tmp/gtboard}`，已有 env 覆盖点 | 只改默认值 `${GATE_PURE_WT_ROOT:-$HOME/elden-cache/trees/active/gtboard}`，补一个 `trap remove` |

（`scripts/doctor/37-board-dts-pure-upstream.sh` 委托上一条，默认值一变自动跟走。）

## 7. 回退方式

无守护进程、无系统配置改动，回退 = 删除新件 + 反向改 4 处接线：

1. `rm scripts/tree-lease.sh scripts/doctor/62-tree-lease.sh`；
2. `scripts/check-doctor.sh` 去掉 `ALL`/`FAST` 里的 `62-tree-lease.sh` 与两段注释；
3. `.pi/settings.json` 删 `subagents.worktreeBaseDir`；`.pi/AGENT-OPS.md` §3 删那一行；
4. `python3 scripts/gen-scripts-index.py` 重生 `scripts/README.md`；
5. 状态目录 `~/elden-cache/trees/` 可整删——它**只是登记簿**，删了不影响任何 git worktree 注册；
   已有 lease 想保留树就 `git worktree list` 看 path 后手工接手。

**风险**：TTL 误删在用的树——已按 §5.2 三重防线：`gc` 默认 dry-run、未提交改动硬跳过、`--ttl 0` 逃生门；
且 `gc --apply` 只对 `expired/pid-gone` 生效，`fresh` 永不动（selftest N1 实证 dry-run 不删）。

## 8. 验收原始输出（摘）

```
$ bash -n scripts/tree-lease.sh   → rc=0
$ scripts/tree-lease.sh --selftest
selftest: [ok]   P1 正控 take→release 全链（树与 lease 各自消失）
selftest: [ok]   N1 阴控：过期未释放 ⇒ gc dry-run 点名 exp，且未删树
selftest: [ok]   N2 阴控：无 owner ⇒ rc=2 判非法（无残留）
selftest: [ok]   N3 阴控：目录失踪但 lease 在 ⇒ gc --apply 清 lease 并点名
selftest: [ok]   N4 阴控：含未提交改动 ⇒ gc 跳过并点名，树与 lease 都还在
selftest: 5/5 通过（1 正控 + 4 阴控）   rc=0

$ bash scripts/doctor/62-tree-lease.sh --selftest
selftest: [ok]   X1 /tmp 新树判据：上线后新建的 git 树抓到 1 棵，旧树/非 git 目录不误报
selftest: [ok]   X2 过期 lease 判据：gc dry-run 点名 exp
selftest: [ok]   X3 未登记 worktree 判据：base 外的 outtree 抓到 1 条，active/ 内的 registered 不误报
selftest: 3/3 通过   rc=0

$ bash scripts/doctor/62-tree-lease.sh    → FAIL=0；① 7 棵 ② 0 条 ③ 34 条
$ bash scripts/check-doctor.sh --fast     → 汇总: FAIL=0  WARN=3  墙钟=4.223s（62 自身 0.276s）
        WARN = ① 7 棵 + ③ 34 条（本门 WARN）+ HISTORY/days 落后（存量，非本轮）
```
