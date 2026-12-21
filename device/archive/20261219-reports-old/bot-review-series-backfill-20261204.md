# 机器人评审 G4：按 patchwork 全量 series 反查（lane D，2026-12-04）

> 触发 = `.pi/plans/2026-12-04-第七轮-派发/PLAN.md` §2 lane D / §4「D」；立项来源 = `archive/20261219-reports-old/pending-approvals-20261203.md` §G4。
> 写面 = **仅两件**：`scripts/bot-review-check.py`（加开关模式，默认行为不变）、本文件。
> **本轮零外发**（无 `git send-email` / push / MR / POST）、**未碰设备**、未改 `patches/upstream/**`、未改 `TASKS/**`、
> 未跑 `scripts/vk-identity.py`、**未写台账**（`versions/bot-review-handled.tsv` 保持 111 行）。
> 网络面 = 只读 GET：patchwork `api/1.2`（series / patch / comments）+ 一次 lore `t.mbox.gz`（复核用）。

---

## 0. 结论摘要

| 项 | 读数 | 命令 |
|---|---|---|
| 新模式 | `--patchwork-backfill` + `--patchwork-series <ID>`（可重复）/ `--patchwork-submitter <EMAIL>`；**不开开关 = 零 patchwork 请求** | `scripts/bot-review-check.py --help` |
| `--self-test` 改前 → 改后 | **24/24 PASS rc=0 → 34/34 PASS rc=0**（新增 10 条，全在「变异测试 7」） | 见 §4 |
| 默认行为 | 59 目标全扫，改前/改后 **stdout 逐行相同**；stderr 仅 `age=<N>s` 差 1 秒（时钟，不是输出变化） | 见 §3 |
| 15051099 实跑 | patch id → series `1230767`，**3 条**（Medium 2 / Low 1），rc=3 | 见 §5 |
| 与 lane B 独立读数 | **一致**：同 1 条评论 id `27433259`、同 3 个台账 key、同 2M+1L | 见 §5.3 |
| 反例（真实数据） | 把 v1 目录 README 的 `<MID>` 抹掉（复现今早状态）⇒ 旧路径 **rc=2 / 0 条结论**；开开关后 **rc=3 / 3 条 + `[缓存外]` 点名** | 见 §6 |
| 改动量 | `292 insertions(+), 8 deletions(-)`（`git diff --numstat`） | 见 §8 |

---

## 1. 现有发现机制（先写清「为什么新系列恒未核」）

读 `scripts/bot-review-check.py`（改后行号；函数名不变，行号会随本轮插入而移动）：

### 1.1 MID 从哪来 —— `patch_mids()`（`scripts/bot-review-check.py:142`）

三个来源，按可靠性排序：

1. `logs/sent-*.txt` —— `git send-email` 真发记录里的 `Message-ID:`；
2. 目录内 `*.md` 里 `<14位时间戳.N-序号-xiaqinghuan@mail.ustc.edu.cn>` 形状的 MID（`SENT.md`/`README.md` 手记）；
3. `.patch` 前 4000 B 里的行首 `Message-ID:`（format-patch 裸件通常没有）。

⇒ **一个刚发、还没回写 README/SENT、也没 `logs/sent-*` 的系列，`patch_mids()` 返回 `[]`**，
`scan()` 就只写一行「未核 …取不到任何 MID」，`rc_for()` 因 `unverified` 非空返回 2（`rc_for()`，`scripts/bot-review-check.py:466`）。
这就是 G4 立项的问题面：**结论为「未核」，而不是「有没有机器人回复」**。

### 1.2 线程怎么取 —— lore `t.mbox.gz`

`LORE = https://lore.kernel.org/all/%s/t.mbox.gz`；`net_get()` 拿 gzip，失败一律抛 `RuntimeError` ⇒ 记「未核」（PITFALLS #814/#817）。

### 1.3 缓存目录与缓存 key

* 默认目录 `~/.cache/bot-review-check`（`--cache`）。
* 缓存文件名 = `sha256(mid)[:24] + ".mbox.gz"` —— `cache_path()`，`scripts/bot-review-check.py:109`。
  它只是**磁盘缓存**的键，与台账无关。
* 默认 `--cache-ttl 0` = **只写不读**，每次重取（2026-12-02 假绿教训：lore 不回 ETag）。

### 1.4 台账 key 与去重身份（两个不同的东西）

| 概念 | 构造 | 代码 |
|---|---|---|
| 台账 key（`finding_key`） | `sha256(bot_mid + level + text)[:16]`，`bot_mid` = **机器人那封信自己的** Message-ID（去掉尖括号） | `scripts/bot-review-check.py:181` |
| 旧口径 key（兼容） | `sha256(入口 mid + level + text)[:16]`，仅用于认 2026-12-02 及更早的台账行 | 同上，`mid_key` |
| 去重身份（`dedupe`） | 台账 key；无 key（level="-" 的普通回帖）时用 `("-", level, text, from)` 四元组 | `scripts/bot-review-check.py:421` |

评级解析 = `RATE_RE`（`^\s*[-*]\s*\[(High|Medium|Low)\]\s*(.+)$`，`re.M`）+ `NOISSUE_RE`（「found no issues」）；
本轮把它抽成 `comment_entries()`（`scripts/bot-review-check.py:191`），**lore 面与 patchwork 面共用同一份**，
否则两面会把同一封机器人信算成两个 key。

---

## 2. 新模式（显式开关）

```
scripts/bot-review-check.py --patchwork-backfill --patchwork-series 15051099
scripts/bot-review-check.py --patchwork-backfill --series-dir patches/upstream \
                                   --patchwork-submitter xiaqinghuan@mail.ustc.edu.cn   # 全量反查
```

* `--patchwork-backfill` = 总开关。**不开它，`patchwork_scan()` 根本不会被调用**（`main()` 里只有一个 `if a.patchwork_backfill:` 分支），
  因此默认路径 **零 patchwork 请求、输出与改前逐行相同**（§3 实测）。
* `--patchwork-series <ID>`（可重复）——可给 **series id**（web 系列页，如 `1230767`），也可给 **patch id**
  （人从单枚补丁页抄的，如 `15051099`）；`pw_resolve()`（`scripts/bot-review-check.py:224`）先试 `/series/<id>/`，
  取不到再 `/patches/<id>/` 顺着 `series[]` 反查。
* `--patchwork-submitter <EMAIL>` —— 用 `/api/1.2/series/?submitter=…` 列全量 series（`pw_series_list()`，`scripts/bot-review-check.py:270`），
  逐个系列拉 comments；配 `--series-dir` 时对本地目录里查不到 MID 的系列打 `[缓存外]` 点名。
* 评论取数 `pw_comments()`（`scripts/bot-review-check.py:256`）= `/api/1.2/patches/<pid>/comments/?per_page=100&page=N`，
  按 `len(page) < per_page` 停止（不依赖 `Link:` 头）。
* 过滤与分类：`is_bot()` 只留机器人（sashiko-bot / `lkp@` / `*syzbot*` / `*-bot@` / `*-ci@`），人类评论一律丢；
  评级行与「found no issues」走 `comment_entries()`；台账命中判据与 lore 面一致（新口径 key 或旧口径 key）。
* 取不到（series/patch/comments 任一 404 或非 JSON）⇒ 一律记「未核」并点名，**绝不**当成「没有机器人回复」。
* 守卫：给了 `--patchwork-series`/`--patchwork-submitter` 但没开开关 ⇒ rc=2 并提示；开了开关却没给 id/submitter ⇒ rc=2。

```
$ python3 scripts/bot-review-check.py --patchwork-series 15051099      # 没开开关
--patchwork-series/--patchwork-submitter 需配 --patchwork-backfill（默认关闭，避免每轮联网批量拉取）
rc=2
$ python3 scripts/bot-review-check.py --patchwork-backfill            # 开了但没 id
--patchwork-backfill 需要至少一个 --patchwork-series <ID> 或 --patchwork-submitter <EMAIL>
rc=2
```

---

## 3. 默认行为不变：改前副本 diff 对照（实测）

做法：开工时先 `cp scripts/bot-review-check.py /tmp/brc-before.py`（改前副本）；
用同一批输入分别跑改前/改后，逐行 diff。为排除网络抖动，用**同一份已填满的 lore 缓存 + `--offline`**（两跑输入完全相同）：

```sh
L=versions/bot-review-handled.tsv
python3 /tmp/brc-before.py         --series-dir patches/upstream --offline --cache /tmp/laned/cache-before --done-ledger $L
python3 scripts/bot-review-check.py --series-dir patches/upstream --offline --cache /tmp/laned/cache-before --done-ledger $L
diff <before.out> <after.out>                                            # → 无差异
diff <(sed -E 's/age=[0-9]+s/age=Ns/g' before.err) <(sed -E 's/age=[0-9]+s/age=Ns/g' after.err)   # → 无差异
```

读数：

| 项 | 改前 | 改后 |
|---|---|---|
| stdout 行数 | 295 | 295（`diff` 空 ⇒ 逐行相同） |
| stderr（`age=N` 归一化后） | 182 行 | 182 行（`diff` 空） |
| 小结行 | `59 个目标，未核 34，机器人结论 59 条（未处理 3：High 0 / Medium 2 / Low 1）` | 同 |
| 数据来源 | `cache=111` | `cache=111`（**无 `patchwork=` 项 ⇒ 默认路径没发 patchwork 请求**） |
| rc | 3 | 3 |

stderr 唯一的字面差异是缓存年龄秒数（`age=146s` vs `age=147s`，两次运行相隔 1 秒的时钟，不是输出变化）；
归一化后 diff 为空 —— 这条对照就是「默认行为逐行相同」的证据。
（未归一的原始 diff 只有 12 行 `[缓存] … age=` 行，逐行仅差 1 秒。）

---

## 4. 自测：改前 / 改后用例数与 rc

```sh
python3 /tmp/brc-before.py --self-test          # 改前
[selftest] 24/24 PASS      rc=0
python3 scripts/bot-review-check.py --self-test # 改后
[selftest] 34/34 PASS      rc=0
```

新增 10 条都在「变异测试 7」（`selftest()`，`scripts/bot-review-check.py` 内），核心是**反例**：

1. 反例前置：本地目录零 MID ⇒ 旧路径只能记「未核」（`unv==1`、`rc_for==2`）；
2. 反例：`patchwork_scan(["999"])` 必须**点名**该系列（`series=="patchwork:999"`、`unv` 空）；
3. 只收机器人作者（同一批 comments 里人类 reviewer 的 `[High]` 不进结论）；
4. key 与 lore 面同口径（patchwork 的 `msgid` 带尖括号，必须去掉后算 key）；
5. 未处理 Medium ⇒ rc=3（不被洗成 2/0）；
6. 登记同 key 后算已处理（台账可比）；
7. 给 **patch id**（15051099 形状）也能顺 `series[]` 反查到系列并点名；
8. 反例：series 与 patch 端点都取不到 ⇒ 记「未核」并点名 id（不许静默当成没有回复）；
9. `local_mids` 里没有该系列 ⇒ 打 `[缓存外]`；
10. `local_mids` 里已有该 MID ⇒ 不误报 `[缓存外]`。

既有用例全部保留、无退化（24 → 34 只增不减，PASS 率 100%）。

---

## 5. 15051099 实跑（patchwork 面）与 lane B 交叉比对

### 5.1 实跑

```sh
python3 scripts/bot-review-check.py --patchwork-backfill --patchwork-series 15051099 \
        --done-ledger versions/bot-review-handled.tsv --cache /tmp/laned/pwcache
rc=3
[Medium] patchwork:1230767  key=50f60164743a4464  drm/panel: drm_panel_disable() skips disable when
[Medium] patchwork:1230767  key=49ee5ce8ead06915  drm/panel: unlocked access and TOCTOU race on prepare_failed
[Low]    patchwork:1230767  key=f58b4c67b1efb2b2  drm/panel: inaccurate commit rationale and incomplete
小结：0 个目标，未核 0，机器人结论 3 条（未处理 3：High 0 / Medium 2 / Low 1）
数据来源：patchwork=1
```

* patch id `15051099` ⇒ `pw_resolve()` 顺 `/patches/15051099/` 的 `series[]` 反查到 **series `1230767`**（`drm/panel: skip enable after a failed prepare`）。
* 1 条评论（id `27433259`，`sashiko-bot@kernel.org`，msgid `<sashiko-outbox-248117@kernel.org>`，`2026-12-03T15:33:29Z`），正文 3 条评级行。
* 3 个 key 与 lore 面（`t.mbox.gz` 同一封信）**逐字相同**；这 3 个 key 在 `versions/bot-review-handled.tsv`（111 行）里 0 命中 ⇒ 报「未处理」正确（本轮按边界**未登记**）。

### 5.2 两面同时开：不重复计数

```sh
python3 scripts/bot-review-check.py --series patches/upstream/drm-panel-failed-state-20261203 \
        --patchwork-backfill --patchwork-series 15051099 --offline \
        --cache /tmp/laned/cache-before --done-ledger versions/bot-review-handled.tsv
小结：1 个目标，未核 0，机器人结论 3 条（未处理 3：High 0 / Medium 2 / Low 1）   # lore 3 + patchwork 3 → 去重后仍是 3
数据来源：cache=1 patchwork=1
rc=3
```

### 5.3 与 lane B 的独立读数比对 —— 一致

lane B（`reports/bot-review-sweep-20261204-b.md` §4.1/§4.3）独立用 curl 读 `/api/patches/15051099/{,/comments/}`，读数：

| 项 | lane B 独立读数 | 本 lane（工具化） | 判定 |
|---|---|---|---|
| 评论数 / comment id | 1 条 / `27433259` | 1 条 / `27433259` | **一致** |
| 发件人 / 时间 / msgid | `sashiko-bot@kernel.org` / `2026-12-03T15:33:29` / `<sashiko-outbox-248117@kernel.org>` | 同 | **一致** |
| 分类计数 | `2 Medium + 1 Low`，High 0 | `2 Medium + 1 Low`，High 0 | **一致** |
| 3 个台账 key | `50f60164743a4464` / `49ee5ce8ead06915` / `f58b4c67b1efb2b2` | 同三个 | **一致** |
| 台账命中 | 0 命中（3 条未登记 ⇒ rc=3） | 0 命中 ⇒ rc=3 | **一致** |
| 为什么 e 轮没核到 | README 当时写「未投递」、无 `<MID>`、无 `logs/sent-*` ⇒ 「取不到任何 MID」 | 同一原因；本轮模式正是补这个缺口 | **一致** |

结论：两面读数**无不一致项**。差异只在「谁自动化」：lane B 是人工 curl + 手算 key，本 lane 把它做成开关模式。

---

## 6. 反例（真实数据，不只是单测）

**问题**：15051099 在**今早**的真实状态 = `patches/upstream/drm-panel-failed-state-20261203/README.md` 写「未投递」、
目录无 `logs/sent-*`、README 无 `<MID>` ⇒ `patch_mids()` 返回 `[]` ⇒ 恒「未核」。
为可复现，把当前目录复制到 `/tmp`（**不动仓内**）并抹掉 README 里的 `<MID>`：

```sh
cp -a patches/upstream/drm-panel-failed-state-20261203/. /tmp/laned/nomid/drm-panel-v1-nomid/
find /tmp/laned/nomid -name '*.md' -o -name '*.txt' \
  | xargs sed -i 's/<20261203150951\.261099-1-xiaqinghuan@mail\.ustc\.edu\.cn>/<REDACTED>/g'
```

| 跑法 | 输出 | rc |
|---|---|---|
| 改前脚本（`/tmp/brc-before.py --series /tmp/laned/nomid/drm-panel-v1-nomid`） | `未核 …：取不到任何 MID`；`没有机器人回复（1 个目标；未核 1 个）`；**结论 0 条** | **2** |
| 改后脚本 + `--patchwork-backfill --patchwork-series 15051099` | `[缓存外] patchwork:1230767 drm/panel: skip enable after a failed prepare：本地系列目录里没有这些 MID ⇒ 只靠 patch_mids() 会恒「未核」`；**结论 3 条（2M+1L）** | **3** |

⇒ 这就是 PLAN 要的反例：**不在缓存/本地目录的 series 必须被点名，而不是恒「未核」**；
本地那行「未核」仍照实保留（诚实），但不再是「无人知晓」——patchwork 面的 3 条结论已经带上台账 key 出现在输出里。

---

## 7. patchwork API 实测坑（都踩到了才写下来）

| 坑 | 现象 | 处理 |
|---|---|---|
| **patch id ≠ series id** | `/api/1.2/series/15051099/` 返回 200 但 `patches: []`（空壳），真正的 series 是 `1230767` | `pw_resolve()` 先 series 再 patch→`series[]` 反查 |
| **msgid 带尖括号** | `comments[].msgid` = `"<sashiko-outbox-248117@kernel.org>"`；直接进 `finding_key()` 得 `e277c13537664181`（3 条全错） | 统一 `strip().strip("<>")`；改正后得 `50f60164743a4464` 与 lore 面逐字相同 |
| **`comments/` 返回裸 JSON 数组** | `api/1.2` 的 comments 端点是 list，不是 `{count,results}` | `pw_comments()`/`pw_series_list()` 两种形状都吃 |
| **分页只在 `Link:` 头** | `-D` 才看得到 `link: <…?page=2>; rel="next"` | 改用 `per_page=100&page=N` + `len(page)<per_page` 停止，注入 http 也好测 |
| **列表回帖可见性与 PITFALLS #814 的关系** | #814 说「ML 回帖不进 patchwork comments」；本轮实测 15051099 的 sashiko 回帖**在** comments 里，而 m2 那条链（series `1184249`，patch `14883309`）的 15 条 comments 全是人类、**没有** sashiko | 不把 comments 面当唯一真源：取不到就记「未核」，lore 面仍为主 |

---

## 8. 改动量

```sh
$ git diff --stat -- scripts/bot-review-check.py
 scripts/bot-review-check.py | 300 ++++++++++++++++++++++++++++++++++++++++++--
 1 file changed, 292 insertions(+), 8 deletions(-)
$ git diff --numstat -- scripts/bot-review-check.py
292	8	scripts/bot-review-check.py
$ python3 -m py_compile scripts/bot-review-check.py   # 语法门（gate 也跑）
# 无输出 ⇒ rc=0
```

新增函数（改后行号）：`comment_entries():191`、`pw_http():207`、`pw_get():216`、`pw_resolve():224`、`pw_comments():256`、
`pw_series_list():270`、`patchwork_scan():284`；`main()` 增加 3 个参数 + 2 条守卫 + 1 个 `if a.patchwork_backfill:` 分支；
`analyse()` 里原地的评级分支改成调用 `comment_entries()`（行为等价，见 §3 对照）。

---

## 9. 边界声明与未做事项（复核用）

* 只写两件：`scripts/bot-review-check.py`、`archive/20261219-reports-old/bot-review-series-backfill-20261204.md`。
  `git status` 里其它改动（`scripts/send-approval.sh`、`versions/send-approvals.tsv`、`reports/bot-review-sweep-20261204-b.md`、
  `archive/20261219-reports-old/t100-osk-draggable-20261204.md`、`archive/20261219-reports-old/drm-misc-next-tree-20261204.md`、`scripts/fetch-drm-misc-next.sh`、`reports/artifacts/send-preflight/`）
  分别是 L0 与 lane B/C/E 的产物，**不是本 lane 的**。
* **未写台账**（3 个未处理 key 仍待 L0 决定是否 `--record`）；**未改** `versions/bot-review-handled.tsv`；**未改**在飞系列 `.patch`。
* `--patchwork-submitter` 的**全量反查**本轮只做了：单测（10 条变异测试覆盖）+ 一次真实 listing 读（`/api/1.2/series/?submitter=xiaqinghuan@mail.ustc.edu.cn&per_page=100&page=1|2` ⇒ 195 个 series）。
  **没有**对 195 个 series 逐个拉 comments（≈200 次只读 GET，代价与本轮价值不匹配；留待下一轮或 L0 需要时再跑）。
* 临时件（`/tmp/brc-before.py`、`/tmp/laned/**`）不入仓。
