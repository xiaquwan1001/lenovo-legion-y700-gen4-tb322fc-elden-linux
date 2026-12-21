# `patches/upstream/rebase-20261204/` 7 枚 rebase 件：四道门逐枚读数 + 可发判定（B2，2026-12-04，第九轮 lane B）

> **性质**：**只出判定与清单**。**零外发**（无 `git send-email`/`git push`/`glab`·`gh` 写 API/`curl -X POST`，
> **未运行 `scripts/send-approval.sh`**）、**零设备**、**未编译内核**（无 build-slot take，故无 `dtbs_check`）、
> **未落地新系列目录**、**未改** `patches/upstream/**` 任何既有文件（含 `rebase-20261204/` 自身）、**未改** `TASKS/*`。
> 所有试跑夹具在 `/tmp`（`/tmp/laneB-b2/`、临时 git 沙盒 `/tmp/laneB-repo`、一次性 worktree `/tmp/laneB-mainline-wt`
> —— 后者验收完已 `git worktree remove`，见 §5）。外部命令套 `timeout -k`。
> **输入** = `archive/20261219-reports-old/upstream-rebase-prep-20261204.md`（8 枚→7 枚件、四件裁决全 keep）+
> `archive/20261219-reports-old/upstream-status-refresh-20261204.md`（12-03T22:30Z 的 patchwork/blob 漂移面）。

---

## Summary

7 枚件在**当前 mainline `007722b8`（7.4.0-rc6）**上：**`git apply --check` 7/7 rc=0**（按系列累积重放亦 rc=0）、
**checkpatch `--strict` 0 ERROR / 7/7**（2 条 WARNING 均为**继承性**，对源件跑同命令输出逐字一致）、
**msg-style 4 GREEN / 3 RED**（3 条 RED 逐条与源件同判，非 rebase 引入）、
**`send-preflight --series` 6/7 不可发**。

**判定：0 枚可发（按「现在就投」的口径），1 枚（`m1u6-0001`）门禁全绿可发但被政策/裁决挡；
6 枚需先补东西。** 且按 `archive/20261219-reports-old/upstream-status-refresh-20261204.md` §3/§4：**7 枚里没有任何一件的触发条件今天到期**
（最近一簇 12-09），**M8 三枚其实是「已在飞的 v6 的重放件」而不是新版本 ⇒ 不该在旧线程再动**；
真正需要动作的是 **3 封 ping（P3 / M1-U6 首封 / A2 与本目录无关）**，其中 **P3 与 M1-U6 属「ping 不重投代码」**。

| 件 | apply | checkpatch | msg-style | preflight | 判定 |
|---|---|---|---|---|---|
| `m8-0001` | rc=0 | 0E/0W/0C | GREEN | **FAIL**（无 `BASELINE.tsv` ⇒ rc=2；补后 G1–G3/G5 绿） | **不可发**（等维护者要 rebase；v6 已在飞 1.6 d） |
| `m8-0002` | rc=0 | 0E/0W/0C | GREEN | 同上（累积第 2 枚 ok） | 同上 |
| `m8-0003` | rc=0 | 0E/0W/0C | **RED**（段落 4>3，源件同判） | 同上（G5 判红） | **不可发** + 需先改正文（若真出 v7） |
| `p3-0001` | rc=0 | 0E/**1W**/0C | **RED**（1 行 89 列 + 段落 4>3） | **FAIL**（G5） | **不可发**；12-09 只发 ping，不重投 |
| `m11-0001` | rc=0（源件 rc=1，本件 `-C1` 已解） | 0E/0W/**1C** | GREEN | **FAIL**（无 BASELINE；补后 G1 累积 ok、G5 绿） | **不可发**；12-14 再评，出 v2 才用 |
| `m11-0002` | rc=0 | 0E/**1W**/1C | **RED**（段落 4>3） | **FAIL**（G5） | 同上 + 需补 `linux-fsdevel`/VFS 收件面 |
| `m1u6-0001` | rc=0 | 0E/0W/0C | GREEN | **`VERDICT: OK` rc=0** | **门禁可发**；被 12-02 政策 + Gopikrishna 撞车裁决挡住 |

**可发 n 枚 = 0（现在）/ 1（`m1u6-0001`，门禁全绿，待发的是「政策解除 + 撞车裁决」两个非门禁条件）。**

---

## 1. 基线树与取数口径（先声明）

| 树 | commit | 版本 | 怎么来的 | 覆盖范围 |
|---|---|---|---|---|
| mainline（一次性 worktree） | `007722b8211f7b34fdf21b1e6a9c32497633ea29`（`Thu Dec 3 09:04:50 2026 -0800`） | `7.4.0-rc6`（`git describe`） | 本仓 `.git` 里**已有**该 commit（`git cat-file -t` = commit，`.git` 871 M，**未新起克隆、未 fetch 任何远端**），`git worktree add --detach /tmp/laneB-mainline-wt 007722b8`（1.9 G，用完 `worktree remove`） | **全树** ⇒ 7 枚全部可核（第八轮报告里「`Documentation/` `arch/` `init/` `fs/` `drivers/remoteproc/` 不可核」的限制本轮消除） |
| `drm-misc-next`（既有树） | `a5646fb8…`（`7.4.0-rc2`） | sparse = `drivers/gpu/drm` `include/drm` `scripts` | 只读 | 只有 `m8-0002`/`p3-0001` 可核（其余 5 枚目标路径不在工作树） |

**与第八轮基线的差异（如实）**：第八轮用 `/tmp/rebase-20261204/mainline`（`--depth=1 --filter=blob:none --sparse` 一次性浅克隆，
只 sparse 7 个受影响路径）；本轮用同 commit 的**本仓 worktree**（全树）⇒ `git apply --check` 的 pre-image 是真 blob，
且 checkpatch/get_maintainer 都有完整 `scripts/`。commit 逐字相同 ⇒ 读数可与第八轮 §2.2 直接对账。

**版本前缀事实核对**（判「是不是新版本」要用）：7 枚件的 `Subject` 与 `From <sha>`/`Date` **全部与源件逐字相同**
（`m8-*` = `[PATCH v6 1/3..3/3]`、`p3-0001` = `[PATCH v2]`、`m11-*` = `[PATCH 1/2]`/`[PATCH 2/2]`、`m1u6-0001` = `[PATCH]`），
且**无 `0000-cover-letter.patch`**（`ls *.patch | wc -l` = 7）。逐件
`diff <(sed -n '/^diff --git/,$p' 源件 | grep -v '^index ') <(同法取本件)` 的结论：
**只有两类差异** —— ① 尾部 `-- \n2.53.0` 未复制（7/7）；② hunk 头行号随基线移动
（`m8-0002` 310→325/327→342、`m8-0003` 3071→3359、`m11-0001` 19→21 与 768→778、`m1u6-0001` 94→115 与 242→270）；
③ 仅 `m11-0001` 的 `initrd.h` hunk 含上游新增的 `extern unsigned long initrd_mem_end;` 上下文（两侧都留、我方声明后移一行）。
**⇒ 语义内容与已发版本相同**，这一点直接决定 §4 的判定（rebase 件 = 「维护者要 rebase 时才用的重放件」）。

## 2. 门 1：`git apply --check`（按各件 BASELINE 口径对**当前**树）

```sh
git worktree add --detach /tmp/laneB-mainline-wt 007722b8211f7b34fdf21b1e6a9c32497633ea29
for f in patches/upstream/rebase-20261204/*.patch; do
  git -C /tmp/laneB-mainline-wt apply --check -p1 -v "$PWD/$f"; done   # 逐枚，pristine
```

| 件 | mainline `007722b8` 逐枚 | 按系列累积重放 | `drm-misc-next a5646fb` | 与第八轮对账 |
|---|---|---|---|---|
| `m8-0001` | **rc=0**（2 文件，零偏移） | 序 1/3 rc=0 | 不可核（sparse 无 `Documentation/`） | 一致 |
| `m8-0002` | **rc=0**（偏移 +15/+15） | 序 2/3 rc=0 | rc=0 | 一致 |
| `m8-0003` | **rc=0**（偏移 +288） | 序 3/3 rc=0 | 不可核（无 `arch/`） | 一致 |
| `p3-0001` | **rc=0**（零偏移） | 单枚 rc=0 | rc=0 | 一致 |
| `m11-0001` | **rc=0**（本件；**源件同树 rc=1**） | 序 1/2 rc=0 | 不可核（无 `init/` `include/`） | 一致（冲突已解） |
| `m11-0002` | **rc=0**（零偏移） | 序 2/2 rc=0 | 不可核（无 `fs/`） | 一致 |
| `m1u6-0001` | **rc=0**（偏移 +21/+28） | 单枚 rc=0 | 不可核（无 `drivers/remoteproc/`） | 一致 |

**⇒ 7/7 rc=0**；累积重放 rc=0，且每跑完一轮把 worktree `reset --hard 007722b8 + clean -fdq` 回 pristine
（每轮前后 `git status --porcelain | wc -l` = 0，实测）。
**G1 的树选择提醒**：`--series` 模式下若给了 `--tree`，显式 `--tree` 优先于 `BASELINE.tsv`（三级优先，见
`archive/20261219-reports-old/preflight-tree-ref-accept-20261204.md`），receipt 的 `baseline_tag` 仍会印 `v7.3.6`（既有标签行为，第八轮 §5 也记过同型现象）
—— 本目录件的**真实**基线是 `007722b8`，落字时别照抄 receipt 标签。

## 3. 门 2/3/4：checkpatch、msg-style、preflight

### 3.1 门 2 — `checkpatch.pl --strict --no-tree`（stdin 喂，`PITFALLS #725`）

```sh
perl ~/elden-cache/src/drm-misc-next/scripts/checkpatch.pl --strict --no-tree - < <件>
```

| 件 | `total:` 行 | 定性 |
|---|---|---|
| `m8-0001` | `0 errors, 0 warnings, 0 checks, 20 lines` | 绿 |
| `m8-0002` | `0 errors, 0 warnings, 0 checks, 17 lines` | 绿 |
| `m8-0003` | `0 errors, 0 warnings, 0 checks, 9 lines` | 绿 |
| `p3-0001` | `0 errors, 1 warnings, 0 checks, 21 lines` | **1W = 取数限制**：`WARNING: Unknown commit id '39a750ff5fc9', maybe rebased or not pulled?`（`#23` = `Fixes: 39a750ff5fc9 ("drm/msm/dpu: Add DSPP GC driver …")`）。`--no-tree` 无历史 ⇒ 假阳性；同判见第八轮 §6 |
| `m11-0001` | `0 errors, 0 warnings, 1 checks, 56 lines` | 绿；1C = `CHECK: extern prototypes should be avoided in .h files`（`include/linux/initrd.h` 的 helper 声明风格，与上游该头文件既有写法一致；不判红） |
| `m11-0002` | `0 errors, 1 warnings, 1 checks, 149 lines` | **1W 继承性**：`LINUX_VERSION_CODE should be avoided` @ `fs/pstore/ram.c:866`（`#150`）命中的是**上游既有**调用行 `&cxt->max_ftrace_cnt, LINUX_VERSION_CODE,` 的启发式；1C = `Alignment should match open parenthesis` |
| `m1u6-0001` | `0 errors, 0 warnings, 0 checks, 30 lines` | 绿 |

**⇒ 0 ERROR / 7/7**（`0E0W` = 5 枚；2 枚各 1W）。**两条 W 都是继承性、不是本轮引入**，证明 = 对**源件**跑同一条命令输出逐字相同：

```sh
perl …/checkpatch.pl --strict --no-tree - < patches/upstream/pstore-ram-initrd-overlap-20261116/0002-*.patch
  → 0 errors, 1 warnings, 1 checks, 149 lines   （同一 LINUX_VERSION_CODE W）
perl …/checkpatch.pl --strict --no-tree - < patches/upstream/dpu-gamma-lut-v2-20261113-sent-20261117/0001-*.patch
  → 0 errors, 1 warnings, 0 checks, 21 lines    （同一 Unknown commit id W）
```

（附带：本轮**不写**「`39a750ff5fc9` 是上游真实提交」这句——本仓 `git cat-file -t 39a750ff5fc9` = `fatal: Not a valid object name`，
`git ls-remote gregkh/linux 39a750ff5fc9` 空（sha 不是 ref）⇒ 本机不可核，只能判「`--no-tree` 取数限制 + 源件同判」。）

### 3.2 门 3 — `scripts/msg-style-check.py`

| 件 | VERDICT | 判红项 / 与源件对照 |
|---|---|---|
| `m8-0001` | **GREEN** | 正文 12 行 / 最长 71 / 3 段 |
| `m8-0002` | **GREEN** | — |
| `m8-0003` | **RED** | `段落 4 > 3`；源件 `m8-mdss-v6-20261202/0003` 同判（正文 19 行 / 72 列 / 4 段逐字相同）⇒ **继承性红** |
| `p3-0001` | **RED** | `1 行超过 75 列（最长 89）` + `段落 4 > 3`；源件同判 ⇒ 继承性红 |
| `m11-0001` | **GREEN** | 正文 9 行 / 73 列 / 2 段 |
| `m11-0002` | **RED** | `段落 4 > 3`；源件同判 ⇒ 继承性红 |
| `m1u6-0001` | **GREEN** | — |

**⇒ 4 GREEN / 3 RED，3 条 RED 全部逐字与源件同判 ⇒ rebase 未改坏 message，也说明这三枚若要真发得先动正文。**
判据出处：`.pi/skills/upstream-kernel-style/SKILL.md:34`「行长 ≤ 75；段落 ≤ 3」。**注意**：这三枚的内容已在飞且带
`Reviewed-by`（`m8-0003` 带 Abel/Dmitry/Konrad 三个 R-b），为过自家门去重排已获 R-b 的正文属 respin —— 与
`PITFALLS #813/#814` 之后 Krzysztof「Five versions sent within one day. Slow down」和 12-02「降低发送频率」政策直接冲突。
**⇒ 本轮只登记，不改字**；真要发时由 L0 选「`--allow-verbose=<理由>` 留痕降级」或「重排正文出新版本」，这是裁决不是实现。

### 3.3 门 4 — `scripts/send-preflight.sh --series <目录>`

**直接对 `patches/upstream/rebase-20261204/` 跑（原样，无 `BASELINE.tsv`）= 预期 rc=2**：

```
$ timeout -k 5 900 bash scripts/send-preflight.sh --series patches/upstream/rebase-20261204 --no-rcpt
rc=2
baseline tree undeterminable: rebase-20261204 无 BASELINE.tsv，请给 --tree/--base 或补 BASELINE.tsv
```
receipt：`reports/artifacts/send-preflight/rebase-as-series-20261204T051704Z.txt`（首跑用 `/tmp` 目录，
撞到 B1 §3.5 的路径拼接问题 ⇒ 在 `/tmp/laneB-repo` 临时 git 沙盒里重跑，**未动本仓任何件**）。
⇒ 该目录是**聚合备料目录**（4 件不相关的源混在一目录），本就不是可投系列；rc=2 属预期，如实记。

**为拿到「补 `BASELINE.tsv` 之后」的真实读数**，在 `/tmp` 沙盒按四个件各建一个临时系列目录
（`BASELINE.tsv` 的 `tree_ref` 写 `torvalds@master` + 当前 blob，取数 = 第八轮报告 §2.1 的 mainline 当前 blob 表），
`--tree` 指 `007722b8` worktree：

| 临时系列（= 真实四件） | rc | 逐门 |
|---|---|---|
| `rebase-m8`（3 枚） | 1 | G1 累积 3/3 `[ok]` · G2 3/3 `[ok]` · G3 3/3 无 ERROR · **G5 1 枚判红**（`m8-0003`）⇒ `VERDICT: FAIL` |
| `rebase-p3` | 1 | G1 `[ok]` · G2 `[ok]` · G3 无 ERROR · **G5 判红** ⇒ FAIL |
| `rebase-m11`（2 枚） | 1 | G1 累积 2/2 `[ok]` · G2 `[ok]` · G3 无 ERROR · **G5 1 枚判红**（`m11-0002`）⇒ FAIL |
| `rebase-m1u6` | **0** | G1 `[ok]` · G2 `[ok]` · G3 无 ERROR · G5 绿 · G6 `[warn] rc=2`（无 `SEND.sh` ⇒ 订阅未判定，不计入 verdict）⇒ **`VERDICT: OK`** |

**⇒ preflight 面：`m1u6-0001` 一枚全绿；其余 6 枚的红点 = `m8-0003`/`p3-0001`/`m11-0002` 的 G5（继承性），
以及「目录里没有 `BASELINE.tsv` ⇒ 连门都进不去」这条结构性问题。** G7 漂移门本轮未跑（默认 off；
要跑得联网，第八轮 §2 与 12-03/12-04 状态刷新已给 blob 漂移读数）。

## 4. 判定表：可发 / 不可发 / 需先补什么 / 是不是「其实是新版本」

「需先补」列只列**门禁与形态**缺口；「动作」列对照 `archive/20261219-reports-old/upstream-status-refresh-20261204.md` §3/§4。

| 件 | 可发？ | 需先补什么 | 对照状态刷新：**是不是新版本 / 该不该在旧线程 ping** |
|---|---|---|---|
| `m8-0001/0002/0003` | **不可发** | ① `BASELINE.tsv`（目录级缺，G1 判据 rc=2）② 若真要重投：`m8-0003` 的 G5 正文 4 段 ③ `SEND.sh`（G6 才判得动）④ `0000-cover-letter`（v6 的 cover 未复制 ⇒ 重投会缺 0/3）⑤ `Cc:` 收件面（目录内无从解析）⑥ M8 1/3 的 Rob `Acked-by` 口径（`TASKS/UPSTREAM.md` §指针 已登记「补 A-b 后的重投 = 不发」） | **不是新版本**：Subject 仍是 `[PATCH v6 1/3..3/3]`，v6 已 12-02 实发（`15045565/66/67`，`new`×3，仅 sashiko 1 条 `[Low]`，静默 1.6 d）。**⇒ 绝不在旧线程再动**：既不能再 ping（1.6 天），也不能原样重投（同版本重投 = Krzysztof 点名的行为）。旧 12-09 口径已被 12-02 重投覆盖（状态刷新 §3 #8） |
| `p3-0001` | **不可发**（门禁：G5 两处） | ① 若出 v3：正文 89 列那行 + 段落 4→3 ② `BASELINE.tsv`（`dpu_crtc.c` 当前 blob `77a2d1f6…`）③ `SEND.sh`/收件面 ④ `In-Reply-To` 与 `--strict` 的 W 说明 | **是「同一版本的重放件」**（Subject 仍 `[PATCH v2]`，v2 = `14991578`，静默 16.7 d）。**12-09 = 第二封 ping 触发日，而 ping 不重投代码**（`pending B4` 与 `archive/20261219-reports-old/upstream-rebase-prep-20261204.md` §5 同口径）⇒ 本件只在维护者明确要求 rebase 时用；`Fixes:` 的 `dpu_crtc.c` 已**真漂** ⇒ 真发必须先 rebase（本件就是 rebase 好的） |
| `m11-0001` | **不可发** | ① `BASELINE.tsv` ② `SEND.sh` + **补 `linux-fsdevel`/VFS 收件面**（状态刷新 §4 B 行明确要求）③ 与源件的唯一实质差异在 `initrd.h` hunk ⇒ 若做 v2 需在 changelog 说明（当前无 v2 changelog）④ cover（v1 有 `0000`，本目录未复制） | **不是新版本**（`[PATCH 1/2]`，v1 = `14986696`/`14986697`，state `handled-elsewhere`）。**12-14 才再评**（pending E）⇒ 12-09 那簇**没有 M11**，不该现在在旧线程 ping（11-25 已 ping 过） |
| `m11-0002` | **不可发** | 同 `m11-0001` + **G5**（正文 4 段）；若出 v2 还要处理继承性 `LINUX_VERSION_CODE` W（上游既有行 ⇒ 建议回信里说明，不改码） | 同上 |
| `m1u6-0001` | **门禁全绿、可发**（唯一一枚 `VERDICT: OK`） | ① `BASELINE.tsv`（`qcom_q6v5_pas.c` 当前 blob `e7dfad27…`）② `SEND.sh` + 收件面（G6 现在 `[warn]` 未判定）③ 12-09 首封 ping 的正文（现只有 WITHHELD 件，需重写）④ **用户裁决：与 Gopikrishna Garmidi 11-27 同 hunk 撞车 = 合流 or 撤回**（状态刷新 §4 D）⑤ `send-approval.sh --request` → `--approve` | **不是新版本**（Subject 无版本号，v1 = `14918444`，静默 **37.4 d、从未 ping**）。**12-09 = 首封 ping 触发日**；本轮（12-04）**未到期**。内容级仍未被做掉：`qcom_q6v5_pas.c` 成功路径无 `release_firmware(pas->dtb_firmware)`（状态刷新 §1 与本目录第八轮 §5 双向印证）⇒ **该 ping，且只 ping**；重投 v2 要等撞车裁决 |

### 4.1 三个横切结论

1. **没有任何一件「现在就投」是对的**：`rebase-20261204/` 的定位是「维护者要求 rebase 时才用」（其 README §4 原话），
   四件的已发版本都还在飞（`new` 或 `handled-elsewhere`，`commit_ref` 全空）。
2. **不该在旧线程 ping 的 = `m8-*` 三枚**（v6 才 1.6 天，且旧 12-09 口径已过期）；
   **该在 12-09 ping 的 = P3 第二封 + M1-U6 首封**（两封都是 ping，**不含代码**）；M11 挂 12-14。
   ⇒ 与状态刷新 §3 的「0 条已到期 / 7 条未到期」完全一致，本轮不新增触发。
3. **真正的门禁债只有两类**：① 形态债（`BASELINE.tsv` / `SEND.sh` / cover / 收件面）—— 补了才谈得上投；
   ② 正文债（`m8-0003`、`p3-0001`、`m11-0002` 的 G5）—— 补了就是新版本，属 respin 决策，归 L0/用户。

## 5. L1 复核（独立重跑 + 越界核对）

| 复核项 | 独立重跑命令 | 期望 | 复核读数 |
|---|---|---|---|
| 7/7 apply rc=0 | `for f in patches/upstream/rebase-20261204/*.patch; do git -C /tmp/laneB-mainline-wt apply --check -p1 "$PWD/$f"; done` | 全 rc=0 | 7 行全 rc=0（逐枚，pristine）；**L1 复核另起一枚全新 worktree `/tmp/laneB-verify-wt` 重跑 ⇒ 7/7 rc=0（用完 `worktree remove`，`git worktree list` 只剩主仓）** |
| checkpatch 汇总 | `… checkpatch.pl --strict --no-tree - < 件 \| grep '^total:'` | 0 ERROR；2 枚各 1W | 5×`0 errors, 0 warnings`；`m11-0002`=`0e,1w,1c`；`p3-0001`=`0e,1w,0c` |
| 继承性 W 的证 | 对源件跑同命令 | 与 rebase 件逐字相同 | `149 lines`/`21 lines` 两行 `total:` 与判据行逐字一致 |
| msg-style 计数 | `for f in …; do python3 scripts/msg-style-check.py $f; done \| grep -c '^VERDICT: GREEN'` | 4 | **4**（RED = 3） |
| 3 条 RED 的证 | 对 3 个源件跑 msg-style | 同判 RED | `段落 4 > 3`（m8-0003/m11-0002）与 `89 列 + 段落 4>3`（p3）逐字相同 |
| 直接 preflight rc=2 | `bash scripts/send-preflight.sh --series patches/upstream/rebase-20261204 --no-rcpt` | rc=2 + `undeterminable` | rc=2，输出含 `undeterminable`（首跑于 `/tmp` 沙盒重跑，同读） |
| `m1u6` 绿 | 沙盒 `--series …/rebase-m1u6 --tree /tmp/laneB-mainline-wt` | rc=0 + `PREFLIGHT_OK` | rc=0；receipt `/tmp/laneB-repo/reports/artifacts/send-preflight/ser-m1u6-20261204T052111Z.txt` 末行 `PREFLIGHT_OK ser-m1u6 …` |
| 件 sha 未变 | `sha256sum patches/upstream/rebase-20261204/*.patch` | = 第八轮报告 §4 的 7 枚 | 7/7 逐字一致（`afcb44ce…`/`659217ac…`/`84059890…`/`bb968e3d…`/`29b03df5…`/`cf42abf4…`/`cd6f2d41…`）；7 枚聚合指纹 = `2551ce2f04396fe8b0943941e62ce8a4a373fcc10e06299e874d330f729e937e` |
| 基线未被我动过 | `git worktree list` / `git -C …/drm-misc-next status --porcelain \| wc -l` | 一次性树已清、既有树干净 | `git worktree list` 只剩主仓（`worktree remove` 已生效）；`drm-misc-next` = 0 项、HEAD 仍 `a5646fb8…` |

**越界核对**：`git diff --quiet -- patches/upstream/` = **rc=0**（gate 同断言 `ok: 在飞补丁冻结`）；
`git diff --quiet -- scripts/ TASKS/` = rc=0；`git status --porcelain` 本任务足迹 =
`reports/artifacts/send-preflight/rebase-as-series-20261204T051704Z.txt` +
`ser-{m8,m11,m1u6,p3}-20261204T05175xZ.txt`（**首跑用 `--series /tmp/…` 时脚本按 cwd 写进的 receipt，工具产物**）
+ 本报告。临时件全在 `/tmp`（`/tmp/laneB-b2`、`/tmp/laneB-repo`、`/tmp/laneB-mainline-wt`〔已 remove〕），**未进仓**。
⇒ **越界 0**。

**未做（划界，避免被当成已做）**：`dtbs_check` / `dt_binding_check`（未编译内核，无 build-slot take）；
G7 漂移门（未联网跑）；`get_maintainer.pl` 收件面现算（留给真要投的那轮，`send-approval.sh --request` 会自动补）；
`send-approval.sh --request`（硬约束禁）。

## 6. 交接给 L0（三句）

1. **12-09 只做两件事**：P3 第二封 ping、M1-U6 首封 ping（都不带代码）；M8 三枚**不动**，M11 挂 12-14。
2. **要给 rebase 件补形态债**才谈得上「维护者一说就能发」：`rebase-20261204/` 缺 `BASELINE.tsv`/`SEND.sh`/cover/收件面
   （本轮按禁令不落地）。
3. **`m1u6-0001` 的门禁已全绿**（唯一一枚 `VERDICT: OK`），卡点是**Gopikrishna 撞车裁决**，不是工具。

> **工作区并发说明（终态核对，2026-12-04T05:30Z）**：本 lane 收工时 `git status --porcelain` 里另有
> `M PITFALLS/README.md`、`?? PITFALLS/sessions/833-…md`、`?? scripts/atl-run.sh`、`?? .pi/plans/2026-12-04-第九轮-派发/`
> 四项 —— **均非本 lane 产物**（前两项 = C lane 的 #833 台账、`scripts/atl-run.sh` = C lane 的 ATL 夹具、
> `.pi/plans/…` = L0 派发件）。本 lane 足迹只有：3 份本报告级 `reports/*.md` + `reports/artifacts/send-preflight/` 下的
> 工具 receipt（self-test ×N、v6 正例、`rebase-as-series`、`ser-*` 首跑）。
> `git diff --quiet -- patches/upstream/ scripts/ TASKS/` 对本 lane = rc=0（gate `ok: 在飞补丁冻结`）。
