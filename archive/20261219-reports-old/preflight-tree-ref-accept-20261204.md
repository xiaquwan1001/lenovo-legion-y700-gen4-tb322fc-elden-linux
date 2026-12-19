# T103 收口验收：`send-preflight.sh` 的 `tree_ref` 基线推导（B1，2026-12-04，第九轮 lane B）

> **性质**：只读验收 + 反例自证。**零外发**（无 `git send-email`/`git push`/`glab`·`gh` 写 API/`curl -X POST`，
> **未运行 `scripts/send-approval.sh`**，连 `--request` 也没跑）、**零设备**（无 ssh/adb/fastboot）、
> **未改** `scripts/**`、**未改** `patches/upstream/**` 任何既有文件、**未改** `TASKS/*`、未跑 `scripts/vk-identity.py`、
> 无 `pkill -f`。反例夹具全部造在 `/tmp/laneB-neg/`，**未进仓**。所有外部命令套 `timeout -k`。
> **被验收的改动** = 第八轮 `archive/20261219-reports-old/upstream-preflight-tree-ref-20261204.md`，已随 `5cf5eebc96` 提交；
> 本轮开始前 `git diff --quiet -- scripts/send-preflight.sh` = rc=0（脚本 sha256 `77990742…6556fed0`，
> 与第八轮报告 §5 的 `script_sha256` 同一枚，未再改）。

---

## Summary

`scripts/send-preflight.sh` 的 G1 三级基线（**显式 `--tree` > 系列 `BASELINE.tsv` 的 `tree_ref` > mainline 默认**）
**验收通过**：`bash -n` rc=0、`--self-test` **5/5 rc=0**、正例（v6 系列自动推导到 `drm-misc-next`）
**`VERDICT: OK` / rc=0** 且 receipt 的 `baseline_source`/`baseline_tag` 都含 `drm-misc-next`，
三条反例（无 `BASELINE.tsv`／`tree_ref` 不一致／不存在的树别名）**全部 rc=2 且输出含 `undeterminable`**。
**T103 的三条判据逐条都有实测读数 ⇒ 判定：可以标 ✅**（按硬约束本轮**不改** `TASKS/NEXT.md`，见 §4）。

一处如实登记：**反例 (b) 的「不一致」必须由第二列本身不一致构成**；只在第二列相同、**第三列 blob** 不同时造反例，
工具按口径判为「tree_ref 一致」继续跑（不是缺陷，工具判据就是第二列；见 §3.4）。

---

## 1. 语法门与 self-test（5/5）

```sh
bash -n scripts/send-preflight.sh                                  # rc=0
timeout -k 5 1800 bash scripts/send-preflight.sh --self-test       # rc=0
```

| # | 读数（本轮原文） |
|---|---|
| 1/4 | ok：FAIL 系列 rc=1 且无 `PREFLIGHT_OK` |
| 2/4 | ok：伪造 `VERDICT: FAIL` receipt ⇒ SEND 模板 exit 1 |
| 3/4 | ok：msg-style 判红系列 ⇒ G5 记 `[FAIL]`、rc=1、无 `PREFLIGHT_OK` |
| 4/4 | ok：`--allow-verbose` 把 G5 RED 降 `[warn]` 并原样打理由（本例 rc=0） |
| **5/5** | **ok：`BASELINE.tsv tree_ref=drm-misc@drm-misc-next` ⇒ 解析到 `drm-misc-next` 树（rc=0）** |

→ **self-test 条数 = 5（第八轮由 4 增至 5），rc=0。** 夹具 `patches/upstream/drm-panel-failed-state-v5-20261204`
在飞、blob 未漂（`scripts/fetch-drm-misc-next.sh --check` ⇒ `CHECK_OK`，见 §2）⇒ 第 5 例走的是「本地树在」分支。
receipt：`reports/artifacts/send-preflight/selftest-{fail,g5-red,g5-allow,baseline-tree}-20261204T051{4,5}*.txt`。

## 2. 基线树前置对账（正例的前置条件）

```sh
timeout -k 5 600 bash scripts/fetch-drm-misc-next.sh --check   # rc=0
```

- `tree: /home/xuqianhui/elden-cache/src/drm-misc-next`，`head: a5646fb87c1c70c9da9f2f173029d5b6cd4773cf`
  （`Thu Dec 3 20:24:56 2026 +0100`；`Makefile` = `7.4.0-rc2`）。**树已在 ⇒ 未重新取树、未联网。**
- blob 对账 2/2 `MATCH`：`drivers/gpu/drm/drm_panel.c = 26d9378563f5…`、`include/drm/drm_panel.h = d9059a9606fc…`
  ⇒ `CHECK_OK blob 与 BASELINE.tsv 全部一致`。
- 树工作区干净（`git status --porcelain | wc -l` = 0，验收前后各查一次，见 §5）。

## 3. 正例与反例（rc 读数 = 验收主判据）

### 3.1 正例（`drm-panel-failed-state-v6-20261204`，**不给 `--tree`/`--base`**）

```sh
timeout -k 5 1200 bash scripts/send-preflight.sh \
  --series patches/upstream/drm-panel-failed-state-v6-20261204 --no-rcpt
# rc=0
```

| 判据 | 读数 |
|---|---|
| verdict | **`VERDICT: OK`（全部门绿，可进入 SEND 流程）** + `PREFLIGHT_OK … 20261204T051516Z` |
| `baseline_tag` | `drm-misc-next+a5646fb87c1c70c9da9f2f173029d5b6cd4773cf`（**含树名 + commit**） |
| `tree` | `/home/xuqianhui/elden-cache/src/drm-misc-next` |
| `baseline_source` | `BASELINE.tsv tree_ref=drm-misc@drm-misc-next（本地树 …/drm-misc-next，基线 = HEAD a5646fb8…）` |
| mainline 残留 | receipt 内**无** `baseline_tag: v7…` 行（self-test 第 5 例的同型断言） |
| 逐门 | G1 `[ok] applies clean on drm-misc-next+a5646fb8…`（单枚 ⇒ `--G1 mode: single`）· G2 `[ok] rc=0` · G3 `[ok] 无 ERROR` · G5 `[ok] 绿` · G6 `[ok] 订阅全 confirmed` |
| receipt | `reports/artifacts/send-preflight/drm-panel-failed-state-v6-20261204-20261204T051516Z.txt`（`script_sha256 7799074281b958c2…`） |

**假红消除对照**（同命令在改前 = G1 FAIL/rc=1，见第八轮报告 §3 与 `archive/20261219-reports-old/drm-misc-next-tree-20261204.md`）：
本轮**同一条不带 `--tree/--base` 的命令直接 rc=0** ⇒ 根因（恒 `v7.3.6` 基线 vs 两树 `drm_panel.c` 分叉）确已闭。

### 3.2 反例 (a) 无 `BASELINE.tsv` ⇒ rc=2

```sh
mkdir -p /tmp/laneB-neg/a-nobaseline && cp <v6 的 0001-*.patch> 进去   # 无 BASELINE.tsv
timeout -k 5 300 bash scripts/send-preflight.sh --series /tmp/laneB-neg/a-nobaseline --no-rcpt
```
`rc=2`；输出 = `baseline tree undeterminable: a-nobaseline 无 BASELINE.tsv，请给 --tree/--base 或补 BASELINE.tsv`
⇒ **含 `undeterminable`，且不静默回落 mainline。**

### 3.3 反例 (b)/(c)

| 反例 | 夹具（`/tmp`，不入仓） | rc | 输出关键串 |
|---|---|---|---|
| (b) `tree_ref` 不一致 | 两行第 2 列分别 `drm-misc@drm-misc-next` / `torvalds@master` | **2** | `… tree_ref 不一致（drm-misc@drm-misc-next torvalds@master）——不要猜 …` |
| (c) 不存在的树别名 | 单行 `not-a-tree@nope-branch` | **2** | `… tree_ref=not-a-tree@nope-branch 别名 not-a-tree 无本地克隆映射 …` |

三条反例都在**跑任何门之前**就退出（`reports/artifacts/send-preflight/` 下无对应 receipt，实测 `ls | grep` 0 命中）
⇒ 判据位置正确（基线不可判 = 环境问题 rc=2，不是补丁红 rc=1）。

### 3.4 反例自证的一处边界（如实登记，非缺陷）

首轮我把反例 (b) 造错：两行**第 2 列相同、只有第 3 列 blob 不同** ⇒ 工具跑到了门（rc=1），
理由行显示「一致」。查实现（`awk -F'\t' 'NF>=3 && $1 !~ /^#/ && $2 != ""' | sort -u` 后 `wc -l > 1`）确认：
**判据只看 `tree_ref` 列**，blob 不一致属 G7 漂移门（`--with-blob-drift` / `scripts/upstream-blob-drift.sh`）的职责，
不在 G1 树推导范围内。改造第 2 列真不一致后 rc=2。**结论：反例必须打在被测判据上；工具行为与注释口径一致。**

### 3.5 附带发现的既有行为（**不在本任务改动面，登记不修**）

`--series <目录在仓库之外>` 时 G1 恒红：脚本把 `--series` 拿到的路径按仓库相对路径拼接
（`reports/artifacts/send-preflight/ser-m8-…txt` 原文：`error: 无法打开补丁 '/home/xuqianhui/y700-elden//tmp/laneB-b2/ser-m8/…'`）。
⇒ 这是 `TREE=$APPLY_WT` 之外**唯一**用到 `$REPO/$p` 的 G1 段的既有拼接问题，
与 `tree_ref` 推导无关（第八轮之前就在，本轮因为要把反例夹具放在 `/tmp` 才撞到）。
绕过办法 = 在临时 git 沙盒里跑（本轮 B2 即如此，见 `archive/20261219-reports-old/upstream-rebase-gates-20261204.md` §3）。
**建议**（不落地）：写成台账行或把 `say "\$ git -C …"` 与实际拼接串统一为绝对路径。

## 4. T103 判定：**可以标 ✅**

`TASKS/NEXT.md:164` 的 T103 行原文：绕过已成立（`fetch-drm-misc-next.sh` + `--tree`）＋
**待做 = ① G1 基线自系列 `BASELINE.tsv.tree_ref` 推导 ② 映射缺失时 rc=2 而非静默退回 mainline ③ 给 `--self-test` 加反例**。

| 判据 | 本轮实测 | 判定 |
|---|---|---|
| ① 自 `BASELINE.tsv` 推导 | §3.1 正例：`baseline_source: BASELINE.tsv tree_ref=drm-misc@drm-misc-next` + `tree: …/drm-misc-next`，同命令 rc=0 | ✅ |
| ② 映射缺失 = rc=2（不静默回落 mainline） | §3.2 无文件 / §3.3 (c) 别名无本地克隆 ⇒ 均 rc=2 且输出含 `undeterminable`，无 receipt、无 `baseline_tag: v7…` | ✅ |
| ③ `--self-test` 加反例 | §1 第 5 例（本地树在 ⇒ rc=0 + receipt 含 `drm-misc-next` + 无 mainline 残留；树缺 ⇒ rc=2 + `undeterminable` 双分支）；**5/5 rc=0** | ✅ |

**⇒ 判定：T103 可标 ✅（收口）。** 按硬约束本轮**未改** `TASKS/NEXT.md`/`TASKS/*`；
状态行的落地归 L0（§6 已把要写的一行备好）。
**残留（不影响 ✅，属新待办候选）**：§3.5 的 `--series` 仓库外路径拼接问题；
`torvalds|mainline` 分支不校验 tag 是否等于 `tree_ref` 的 `@` 后分支（用 `BASE_TAGS` 回退）——
本轮 `ser-*` 夹具的 receipt 印 `baseline_tag: v7.3.6` 而 `--tree` 指 `007722b8`（`7.4.0-rc6`）就是这条的现场。

## 5. L1 复核（独立重跑 + 越界核对）

复核方式 = 不引用首轮中间产物，命令重跑一遍再对数（L0 只核 gate rc / 产物 sha256 / 抽样数字）。

| 复核项 | 独立重跑命令 | 期望 | 复核读数 |
|---|---|---|---|
| 语法 | `bash -n scripts/send-preflight.sh` | rc=0 | rc=0 |
| self-test | `timeout -k 5 1800 bash scripts/send-preflight.sh --self-test \| grep -c 'ok:'` | 5 行 ok、rc=0 | **5/5 ok rc=0**（计数 = **5**；5/5 行原文含 `drm-misc-next`；复核又独立跑一遍，receipt `selftest-*-20261204T0528*.txt`） |
| 反例 rc 二次独立跑 | 同 §3.2/§3.3 三条 | 全 rc=2 且含 `undeterminable` | `a-nobaseline rc=2`（命中 1）、`b-conflict rc=2`（1）、`c-badalias rc=2`（1） |
| 正例 | `timeout -k 5 1200 bash scripts/send-preflight.sh --series patches/upstream/drm-panel-failed-state-v6-20261204 --no-rcpt` | rc=0 + `VERDICT: OK` | rc=0；`grep -c 'drm-misc-next' receipt` = **5**；`grep -c 'baseline_tag: v7'` = **0** |
| 反例 ×3 | 同 §3.2/§3.3 | 全 rc=2 且含 `undeterminable` | rc=2 / 2 / 2，三行输出均含 `undeterminable` |
| 基线未漂 | `bash scripts/fetch-drm-misc-next.sh --check` | `CHECK_OK` | `CHECK_OK`（2/2 MATCH），树 HEAD 仍 `a5646fb8…` |
| 派生件 sha 一致 | `sha256sum scripts/send-preflight.sh` | = receipt 的 `script_sha256` | `7799074281b958c28c9b9b3c76db0123f18b0b07cd586501b0d07c366556fed0`（两处逐字相同） |
| 抽样 1 个数回指命令 | `git -C ~/elden-cache/src/drm-misc-next log -1 --format=%H` | `a5646fb8…` | `a5646fb87c1c70c9da9f2f173029d5b6cd4773cf`（= receipt `baseline_tag` 的 sha 段） |

**越界核对**（`git status --porcelain` 本轮 lane B/B1 足迹）：

```
?? reports/artifacts/send-preflight/drm-panel-failed-state-v6-20261204-20261204T051516Z.txt   ← B1 正例 receipt（脚本产物）
?? reports/artifacts/send-preflight/selftest-{fail,g5-red,g5-allow,baseline-tree}-20261204T051*.txt  ← self-test 产物
?? reports/artifacts/send-preflight/rebase-as-series-…txt ser-{m8,m11,m1u6,p3}-…txt           ← B2 首跑（见 B2 §3）
```
（另：`.pi/plans/2026-12-04-第九轮-派发/` = L0 派发件，非本 lane。）
`git diff --quiet -- patches/upstream/` = **rc=0**（在飞件冻结，gate 同断言 ok）；
`git diff --quiet -- scripts/ TASKS/` = **rc=0**；无 `M`/`D` 条目 ⇒ **越界 0**。

## 6. 交接给 L0（不自动执行）

- `TASKS/NEXT.md` T103 行建议改法：`🟡 …` → `✅ 已闭（2026-12-04）：G1 基线三级优先（显式 --tree > BASELINE.tsv tree_ref > mainline）
  + 不可判 rc=2（无文件/不一致/别名无映射，均含 `undeterminable`）+ self-test 5/5；
  正例 v6 系列不带 --tree 直接 VERDICT: OK`，证据列补 `archive/20261219-reports-old/preflight-tree-ref-accept-20261204.md`。
- 新待办候选两条：§3.5 的 `--series` 仓库外路径拼接；`torvalds|mainline` 分支的 tag/分支一致性未校验（§4 残留）。

> 同上并发说明：终态 `git status --porcelain` 中的 `M PITFALLS/README.md`、`PITFALLS/sessions/833-…md`、
> `scripts/atl-run.sh`、`.pi/plans/2026-12-04-第九轮-派发/` 属 C lane / L0，非本任务触碰（本任务未写任何 PITFALLS 或 scripts 文件）。
