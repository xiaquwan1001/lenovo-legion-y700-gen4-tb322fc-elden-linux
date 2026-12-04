# drm-misc-next 基线树取用 + preflight 重跑（lane F，2026-12-04）

本轮目标：给 DRM 系系列一棵**可复现的 `drm-misc-next` 树**，让 `send-preflight.sh` 的 G1 在正确基线上判，
而不是恒在 mainline `v7.3.6` 上假红。**只取树 + 复核，零外发、零设备访问、零改动 preflight/补丁。**

产物：

| 件 | 路径 |
|---|---|
| 取树脚本（新建） | `scripts/fetch-drm-misc-next.sh`（sha256 `172038f8450b582feed0237d3b7418982c450e463c483c2a6119297ef217f813`） |
| 树（不入仓） | `~/elden-cache/src/drm-misc-next`（HEAD `a5646fb87c1c70c9da9f2f173029d5b6cd4773cf`，分支 `drm-misc-next`） |
| 绿 receipt | `reports/artifacts/send-preflight/drm-panel-failed-state-v5-20261204-20261204T005541Z.txt` |
| 对照红 receipt（mainline 基线） | `reports/artifacts/send-preflight/drm-panel-failed-state-v5-20261204-20261204T005544Z.txt` |

## 1. 为什么需要这棵树（两树已分叉的实测证据）

被测系列 `patches/upstream/drm-panel-failed-state-v5-20261204` 的 `BASELINE.tsv` 写的是
`tree_ref = drm-misc@drm-misc-next`（DRM 补丁合进的是 `drm-misc-next`，`git apply` 的上下文取自它）。
而 `send-preflight.sh` 的 `BASE_TAGS` 恒 `v7.3.6-base v7.3.6`（mainline）。两条实测读数：

| 面 | mainline `v7.3.6`（`85d16ac9…`，worktree `/tmp/send-preflight-apply-v7.3.6`，HEAD `1a038884…`） | `drm-misc-next`（`a5646fb8…`） |
|---|---|---|
| `drivers/gpu/drm/drm_panel.c` 行数 | 730 | **1234** |
| `drivers/gpu/drm/drm_panel.c` blob | `f8f6082e637fd8495f3bbfb8a405ff74ad2e19c9` | `26d9378563f5ceae851d953fe07052c2127f8f13` |
| `include/drm/drm_panel.h` blob | （与 next 不同，见下） | `d9059a9606fcf818ca060d90ffa0f6679de048f2` |
| `drm_panel_bridge_add_typed()` / `devm_drm_panel_bridge_add_typed()` | **在**：`drivers/gpu/drm/bridge/panel.c:283`、`:396`（`EXPORT_SYMBOL` 在 `:308`） | **没了**：全树 `grep -rn` 零命中；API 收敛成不带的 `drm_panel_bridge_add()`（`include/drm/drm_panel.h:387`） |
| `struct drm_panel` 布局 | `int connector_type;` + `void *container;` + `struct kref refcount;`（panel 单独分配、bridge 另建） | `struct drm_bridge bridge;` + `struct drm_connector connector;` **内嵌**，无 container/kref ⇒ 字段顺序与语义都不同 |

证据命令（可复跑）：

```
grep -c '' /tmp/send-preflight-apply-v7.3.6/drivers/gpu/drm/drm_panel.c          # 730
grep -c '' ~/elden-cache/src/drm-misc-next/drivers/gpu/drm/drm_panel.c          # 1234
grep -n 'drm_panel_bridge_add_typed' /tmp/send-preflight-apply-v7.3.6/drivers/gpu/drm/bridge/panel.c
grep -rn 'drm_panel_bridge_add_typed' --include=*.c --include=*.h ~/elden-cache/src/drm-misc-next   # 0 命中
```

mainline 基线上的 G1 红原文（红 receipt `…T005544Z.txt`，与 L0 08:5x 的观测一致）：

```
$ git -C /tmp/send-preflight-apply-v7.3.6 apply --check patches/upstream/.../0001-...patch
[FAIL] G1 git apply --check
error: 打补丁失败：include/drm/drm_panel.h:280
error: include/drm/drm_panel.h：补丁未应用
```

⇒ 该 FAIL **与补丁质量无关**：hunk 的上下文 `struct drm_panel` 布局本身就不同。同一枚补丁在
`drm-misc-next` 上 `git apply --check` 干净（见 §4）。这就是「DRM 系系列结构性假红」的机理。

## 2. 取树命令与遥测

脚本口径：`--depth 1 -b drm-misc-next --filter=blob:none`（promisor 部分克隆）+ `sparse-checkout set --cone
drivers/gpu/drm include/drm scripts`；cone 模式自动保留这三个目录**父目录里的文件**，所以仓根
`Makefile`/`Kbuild`/`Kconfig`/`MAINTAINERS`/`COPYING` 等 apply/checkpatch 必需件都在（实测 `ls` 可见）。
每条 `git` 网络/取 blob 命令都套 `timeout -k 15 900`；可重复执行（已有树 = `fetch --depth 1` + `checkout -B` +
`reset --hard FETCH_HEAD`，不重建）；`set -uo pipefail`；`--check` 模式不联网、只对账 blob。

```
bash scripts/fetch-drm-misc-next.sh                 # 取树（幂等）
bash scripts/fetch-drm-misc-next.sh --check         # 只校验 blob vs BASELINE.tsv
bash scripts/fetch-drm-misc-next.sh --baseline <tsv> --dest <dir> --branch <b> --timeout <sec>
```

实跑遥测（本机，默认代理 env）：

| 项 | 读数 |
|---|---|
| 冷取（空目录 → 可用树） | **24 s**（`20261204T005406Z` 起，`real 0m23.610s`） |
| 热重跑（已存在 → reset + 对账） | **4 s**（`real 0m4.101s`，HEAD 不变） |
| 树体积 `du -sh` | **710 M**（其中 `.git` 63 M，工作区 ~647 M） |
| 磁盘余量 | `/` 937 G，已用 650 G，可用 240 G ⇒ 远低于 8 GB 停止线 |
| 树状态 | `git status --porcelain` 空（干净 ⇒ G1 可用于累积模式） |
| 网络路径 | 默认代理 env（`http_proxy=127.0.0.1:7890`）：`git ls-remote` rc=0；**去代理直连**（`-c http.proxy=` + 清 `*_proxy`）：同样 rc=0、同 sha ⇒ 两条路径都通，结论不依赖代理 |

复现性：树的身份 = `a5646fb87c1c70c9da9f2f173029d5b6cd4773cf`（`git -C <tree> rev-parse HEAD`）。
脚本每次跑完都打印 `head` / `size` / `elapsed` 与 `FETCH_OK <sha> <branch>`，`--check` 成功行是 `CHECK_OK`。

## 3. blob 对账表（与 `BASELINE.tsv` 逐字比对）

`bash scripts/fetch-drm-misc-next.sh --check` 输出（rc=0）：

| path | tree_ref | expected（BASELINE.tsv） | got（`git rev-parse HEAD:<path>`） | verdict |
|---|---|---|---|---|
| `drivers/gpu/drm/drm_panel.c` | drm-misc-next | `26d9378563f5ceae851d953fe07052c2127f8f13` | `26d9378563f5ceae851d953fe07052c2127f8f13` | MATCH |
| `include/drm/drm_panel.h` | drm-misc-next | `d9059a9606fcf818ca060d90ffa0f6679de048f2` | `d9059a9606fcf818ca060d90ffa0f6679de048f2` | MATCH |

负例自测（证明 `--check` 不空转）：

| 用例 | 命令 | rc | 输出要点 |
|---|---|---|---|
| 基线被篡改 | `--check --baseline /tmp/lane-f/bad-baseline.tsv`（把首行 sha 换成 `deadbeef…`） | **1** | 该行 `MISMATCH`，并打印 `!! blob 与 BASELINE.tsv 不一致…` |
| 树不存在 | `--check --dest /tmp/lane-f/nonexistent` | **1** | `!! 树不存在：…（先不带 --check 跑一次取树）` |

（取树模式下若 `--check` 同款比对不过，脚本同样 rc=1 并提示「该系列基线已不是当前 branch 的 HEAD，
G1 仍可能假红；需按 BASELINE 记录的 commit 取，或先 rebase」——本次未触发，当前 HEAD 恰是记录基线。）

## 4. preflight 重跑（逐门读数）

命令（**未改** `scripts/send-preflight.sh`、**未改**任何补丁）：

```
bash scripts/send-preflight.sh \
  --series patches/upstream/drm-panel-failed-state-v5-20261204 \
  --tree /home/xuqianhui/elden-cache/src/drm-misc-next \
  --base a5646fb87c1c70c9da9f2f173029d5b6cd4773cf
```

`--base` 的语义（读脚本实现）：`--base` 只是一个**在 `$PRISTINE_SRC`（`~/elden-cache/src/geekidos-linux`）里
解析得到的 ref**，用于 (a) receipt 的 `baseline_tag` 标签、(b) 自建 worktree 路径名；G1/G2/G3 实际作用的树由
`--tree` 决定。因此这里直接给 `drm-misc-next` 的 commit sha（已核实该 commit 对象**已存在**于 `PRISTINE_SRC`：
`git cat-file -t a5646fb… ⇒ commit`），**没有建 tag、没有往该仓写任何东西**，标签也如实指向真实基线。

| 门 | 读数 | receipt 原文 |
|---|---|---|
| G1 `git apply --check` | **[ok]**（单枚模式，直接对本树查） | `[ok]   G1 applies clean on a5646fb87c1c70c9da9f2f173029d5b6cd4773cf` |
| G2 `patch-claim-check` | **[ok]** rc=0（`--tree` 也是本树） | `[ok]   G2 claim check rc=0`（脚本内 `RESULT: PASS (rc 0)`） |
| G3 `checkpatch.pl --no-tree --strict` | **[ok]** 无 ERROR（WARNING 不判红） | `[ok]   G3 checkpatch 无 ERROR` |
| G5 `msg-style-check.py` | **[ok]** GREEN | `[ok]   G5 msg-style 绿` |
| G6 `mail-sub-check.py` | **[ok]** 列表订阅全 confirmed/not-needed | `[ok]   G6 列表订阅状态全 confirmed/not-needed` |
| G4 rcpt | 未跑（未给 `--send-sh`；本轮零外发，不需要 SMTP 面） | — |
| G7 blob drift | 未跑（opt-in，本轮不判漂移） | — |
| **verdict** | **OK**，rc=0 | `VERDICT: OK（全部门绿，可进入 SEND 流程）` |

同一命令在 mainline 基线（不带 `--tree/--base`，默认 `v7.3.6`）上的对照：**G1 FAIL ⇒ `VERDICT: FAIL`，rc=1**，
其余门（G2/G3/G5/G6）同样全绿 —— 差异**只在 G1**，正是树选错造成的。两次 receipt 的 `script_sha256` 相同
（`1b231f28…`），即 preflight 本体未动。

**结论：能不能绿 = 绿。** DRM 系系列在正确基线上 G1 是干净的；此前 `PREFLIGHT_FAIL` 是基线错配的假红。
（诚实边界：这只证明该系列在**当前** `drm-misc-next` HEAD 上可干净应用；上游若继续改这两个文件，仍会漂，
`--check` / G7 才是抓漂移的工具，本报告不宣称「可长期免检」。）

## 5. 待立项建议（本轮不改脚本）

**建议：`send-preflight.sh` 的 G1 基线应从系列 `BASELINE.tsv` 的 `tree_ref` 推导，而不是恒 `v7.3.6`。**

现状痛点（本轮亲历）：同一枚补丁在两个基线上一个 OK 一个 FAIL，而脚本没有任何自动路径去选对树；
`--tree`/`--base` 靠调用者记得手动给，且 `--base` 只在 `PRISTINE_SRC` 里解析 ⇒ 用 `drm-misc-next` 时得
先有一棵可解析的 ref，容易回到「用错标签」或「假红」两个坑之一。

建议的最小形态（待批准后立项，不在本轮实施）：

1. `--series` 模式下读 `$SERIES/BASELINE.tsv` 的 `tree_ref`（形如 `drm-misc@drm-misc-next`）；无该列/无该文件
   时保持现状（`v7.3.6-base`/`v7.3.6`），默认行为不变。
2. `tree_ref` 命中已知缓存映射表（如 `drm-misc → ~/elden-cache/src/drm-misc-next`）时，自动用该树 + 该树 HEAD
   作为 G1 基线，并在 receipt 里写明「baseline 来源 = BASELINE.tsv.tree_ref」；映射缺失 ⇒ rc=2（环境不满足），
   **不许静默退回 mainline**（退回 mainline 正是本次假红的成因）。
3. 配 `scripts/fetch-drm-misc-next.sh --check` 作为「树是否还等于系列记录的 blob」的前置校验（本报告 §3 的负例
   已证明它会红），以便把「树漂了」和「补丁坏了」在 G1 之前就分开。
4. 立此项时顺手补 `--self-test` 一例：`BASELINE.tsv` 指向的树不可用时必须 rc=2 而不是绿/红。

## 6. 边界与越界自查

- 零外发：未 `git send-email`、未 `git push`、未改任何远端、未跑 `glab`/`gh`/`curl -X POST`。
- 零设备：未 ssh 平板、未 adb、未跑 `scripts/vk-identity.py`。
- 未改：`scripts/send-preflight.sh`、`patches/upstream/**` 全部既有补丁（`git diff --quiet` 通过，见 gate）、
  `TASKS/UPSTREAM.md`/`TASKS/G1.md`/`TASKS/G2.md`。
- 仓内新增：`scripts/fetch-drm-misc-next.sh`、本报告；另外 preflight 自身按设计新写了 2 个 receipt
  （`…T005541Z.txt` 绿、`…T005544Z.txt` 对照红），属任务要求的产物，非手工编辑。
- 仓外新增：`~/elden-cache/src/drm-misc-next`（710 M，可按需 `rm -rf`）；`/tmp/lane-f/`（本次日志）。
  未向 `~/elden-cache/src/geekidos-linux` 写入任何对象/tag（只读 `cat-file`/`rev-parse`）。

---

PREFLIGHT_OK drm-panel-failed-state-v5-20261204 /home/xuqianhui/y700-elden/reports/artifacts/send-preflight/drm-panel-failed-state-v5-20261204-20261204T005541Z.txt 20261204T005541Z 1b231f28f37e93450d3c9a838cd6a7f062eee5b87b0a4018d8e24b3859a7f679
