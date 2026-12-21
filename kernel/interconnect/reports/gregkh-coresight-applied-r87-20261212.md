# Greg KH「patch applied」四封通知 —— coresight CTCU/TPDA `MODULE_DEVICE_TABLE` 合入核对（r87，2026-12-12）

> 性质 = **台账登记 + 一致性核对**，**零外发**（无 SMTP、无回帖；本报告也不代发）。
> 窗口：通知到件 `2026-12-12T07:05Z` 前后；所有现查读数取自 `2026-12-12T08:2xZ`–`08:4xZ`（CST 16:2x–16:4x）。
> 我方件 = `patches/upstream/coresight-moduletable-20261127/`（v1/v2 + `SENT.md` + `README.md`）。

---

## §0 结论表

| # | 项 | 结论 | 判据（命令 / 原始行见 §2） |
|---|---|---|---|
| 1 | 四封通知的对象 | **2 枚 patch × 2 棵树**（`char-misc-testing` 与 `char-misc-next` 各收下两枚） | 13309/13310 = testing，13311/13312 = next（`mailctl.py show <id>` 正文） |
| 2 | **合入的是 v1 还是 v2** | **v2** | 通知内 `Link:` = `https://lore.kernel.org/r/20261127133017.1606830-{2,3}-…`（**v2 系列 MID**；v1 = `20261127113137.931578-*`）；且 commit message 含 `Fixes:` + `Reviewed-by: James Clark`，两者**只存在于 v2 件** |
| 3 | v1 vs v2 的差别 | **零代码改动**，只多两行 trailer（`Fixes:` + `Reviewed-by:`）+ subject 加 `v2` | `diff -u v1-000{1,2}-*.patch v2-000{1,2}-*.patch`（§2-⑤） |
| 4 | 两棵树是否都合入 | **是**，两个分支都含两枚 | `char-misc-{testing,next}` 的 `/log/?h=<branch>` 首页都能 grep 到两个 sha；`char-misc-linus` 首页（200 条，最新 = 2026-12-02）grep = 0 |
| 5 | 合入提交 | ctcu `27ac8d26ec3d637bc72da0127d4823e5ea13ba95`；tpda `c6ce787f576b493595a65dfd80e74955fbb0d118`（committer **Suzuki K Poulose**，2026-12-11 17:37:56 +0000） | cgit `/commit/?id=<sha>`（§2-②） |
| 6 | 是否已进 mainline / linux-next | **否**：`torvalds/linux` 与 `next/linux-next` 的 `/commit/?id=<sha>` 均 **404** | §2-③ |
| 7 | 上游链路 | Suzuki 的 `[GIT PULL] coresight: updates for Linux v7.5`（`<20261211174545.932808-1-…>`，2026-12-11T17:46Z）列出 `Qianhui Xu (2)`，`fetch … up to c6ce787f576b`；Greg 把该 pull 并入 char-misc 后由通知脚本发信 | §2-④ |
| 8 | patchwork | **不可信（又一次应验）**：`15029441`/`15029442` 仍 `state=new`、`commit_ref=None` | §2-⑥ |
| 9 | 台账动作 | `SENT.md` 加「applied」节；`TASKS/UPSTREAM.md` §7 **只改 ping 两处**（12-13 coresight ping 撤销 = NO-PING，用户裁决 A，不新增表格行）；`.pi/pending/ledger.jsonl` **无该系列行**（无需同步） | §3 |
| 10 | 是否需回信 | **不需要**（一句理由 + 草稿见 §4-A） | — |
| 11 | 本机 `/etc/modules-load.d/elden-coresight.conf` | **早已在 2026-11-27 移走**（`/root/elden-coresight.conf.retired-20261127`，238 B，11-27 19:07）⇒ 「上游合入后可删」这条**已经落实在先**，无可再做 | §2-⑦（设备只读 `ls`） |

**一句话**：v2 两枚经 Suzuki 的 v7.5 coresight pull 进了 Greg 的 char-misc（testing + next 两分支，committer 2026-12-11 17:37:56 UTC，通知 2026-12-12）；未进 mainline/linux-next；台账按 A 案落盘；不需回信。

---

## §1 逐封解析

统一读法：`timeout -k 5 60 python3 scripts/mailctl.py show <id>`（`mailctl` 走 `BODY.PEEK`，**不置已读**，已核实实现口径见 `scripts/mailctl.py` 头注）。

### 1.1 id 13309 —— ctcu / char-misc-testing

| 字段 | 值 |
|---|---|
| Subject | `patch "coresight: ctcu: add missing MODULE_DEVICE_TABLE()" added to char-misc-testing` |
| From / Date | `<gregkh@linuxfoundation.org>` / **Sat, 12 Dec 2026 07:42:25 +0100** |
| MID | `<2026121225-batch-uncoated-5cb6@gregkh>` |
| To | `xiaqinghuan@mail.ustc.edu.cn, james.clark@linaro.org, suzuki.poulose@arm.com` |
| 树 | `git://git.kernel.org/pub/scm/linux/kernel/git/gregkh/char-misc.git`，**char-misc-testing** |
| 树内 commit | `From 27ac8d26ec3d637bc72da0127d4823e5ea13ba95 Mon Sep 17 00:00:00 2001` |
| 作者日期 | `Fri, 27 Nov 2026 21:30:16 +0800`（= **v2 发信时刻** 21:30 CST；v1 是 19:31） |
| `Fixes:` | `f78d206f3d73 ("Coresight: Add Coresight TMC Control Unit driver")` |
| `Link:` | `https://lore.kernel.org/r/20261127133017.1606830-2-xiaqinghuan@mail.ustc.edu.cn` |
| SoB 链 | `Signed-off-by: Qianhui Xu` → `Signed-off-by: Suzuki K Poulose`（维护者追加） |
| 上游说明原文 | 「The patch will be merged to the char-misc-next branch sometime soon, after it passes testing, and the merge window is open.」 |

### 1.2 id 13310 —— tpda / char-misc-testing

同 1.1 形状：MID `<2026121226-litigate-slit-bb30@gregkh>`，Date `07:42:26 +0100`，树 = char-misc-**testing**，
commit `From c6ce787f576b493595a65dfd80e74955fbb0d118`，作者日期 `21:30:17 +0800`，
`Fixes: 5b7916625c01 ("Coresight: Add TPDA link driver")`，
`Link: …/20261127133017.1606830-3-…`，SoB 链同上。

### 1.3 id 13311 —— tpda / char-misc-next

MID `<2026121254-dipped-arrival-1b99@gregkh>`，Date `07:42:54 +0100`；树 = char-misc-**next**；
commit / 作者日期 / Fixes / Link 与 1.2 **逐字相同**（同一提交被两分支同时指向）；
上游说明改成「The patch will also be merged in the next major kernel release during the merge window.」

### 1.4 id 13312 —— ctcu / char-misc-next

MID `<2026121254-animal-conflict-65e4@gregkh>`，Date `07:42:54 +0100`；树 = char-misc-**next**；
commit / 作者日期 / Fixes / Link 与 1.1 逐字相同；说明同 1.3。

### 1.5 v1 / v2 判定（逐行比）

- **判定 = v2**。三条独立线索同向：① `Link:` 指向 `20261127133017.1606830-{2,3}-…`（v2 系列 MID；v1 = `20261127113137.931578-{2,3}-…`）；
  ② commit message 带 `Fixes:` 与 `Reviewed-by: James Clark` —— `SENT.md` 记明这两项是 v2 相对 v1 的**唯一**改动；
  ③ 作者日期 `21:30:16/17 +0800` = v2 发信时刻（v1 为 `19:31:35–37 +0800`）。
- **v1/v2 差异（原文）**：只有 `Subject: [PATCH v2 N/2]` 与两行 trailer；diff hunk **逐字节相同**（§2-⑤ 的 diff 只显示这两处）。
  ⇒ 「微小差异」= 纯 trailer，无任何代码/说明文字变化。
- 任务书前提更正：任务书写「邮件正文里 Link 指向 `20261127133017.1606830-*`（v1 系列）」，把 v2 MID 当成了 v1；实测 v1 是 `20261127113137.931578-*`。

---

## §2 lore / cgit / patchwork 核对原始行

### ② cgit 合入提交（`git.kernel.org`，cgit 1.3.1-korg，直连 200）

```sh
timeout -k 5 45 curl -sS "https://git.kernel.org/pub/scm/linux/kernel/git/gregkh/char-misc.git/commit/?id=<sha>"
```
```
author    Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>   2026-11-27 21:30:16 +0800
committer Suzuki K Poulose <suzuki.poulose@arm.com>   2026-12-11 17:37:56 +0000
commit    27ac8d26ec3d637bc72da0127d4823e5ea13ba95 (patch)
parent    b7d7462c7f973b65de511db6bebb99fb29946ed8
```
（tpda：`commit c6ce787f576b493595a65dfd80e74955fbb0d118`，committer / 日期同上。）

`/patch/?id=<sha>` 与仓内件比对（`diff -u <(cgit patch) v2-000N-*.patch`）**只剩**：
`From:` 行 sha、`Date:`、`Subject:` 去掉 `[PATCH v2 N/2]`、维护者加的两行（`Signed-off-by: Suzuki…` / `Link:`）、
以及 `index`/hunk 头偏移（ctcu `e0e33e3ca5bf8..de00543a835ec` → `9043cad42f01e..a7caa5b00b6d1`、`@@ -303` → `@@ -295`；
tpda `63a9793124630..ab94a1a220351` → `89c8f71f0aff0..5d622d7b88f8a`、`@@ -628` → `@@ -622`）——
base 树偏移可解释 = 同一个 pull 里他人也改过这两个文件（pull 的 diffstat 记 `coresight-ctcu-core.c | 9 ++++`，我方只 +1 行）。
**代码改动逐字相同**（`+MODULE_DEVICE_TABLE(of, ctcu_match);` / `+MODULE_DEVICE_TABLE(amba, tpda_ids);`）。

### ④ 分支归属（`/log/?h=<branch>` 首页 grep）

```sh
for b in char-misc-testing char-misc-next char-misc-linus; do
  timeout -k 5 45 curl -sS "https://git.kernel.org/pub/scm/linux/kernel/git/gregkh/char-misc.git/log/?h=$b" -o l-$b.html
  grep -o "27ac8d26ec3d\|c6ce787f576b" l-$b.html | sort -u
done
```
```
===== char-misc-testing   → 27ac8d26ec3d, c6ce787f576b
===== char-misc-next      → 27ac8d26ec3d, c6ce787f576b
===== char-misc-linus     → （0 命中；该页 200 条，最新一条 = 2026-12-02 10:55:42 +0100）
```
逐行原文（`char-misc-next`，age 列 title = committer 时间）：
```
2026-12-11 17:37:56 +0000 | c6ce787f576b493595a65dfd80e74955fbb0d118 | coresight: tpda: add missing MODULE_DEVICE_TABLE() | Qianhui Xu
2026-12-11 17:37:56 +0000 | 27ac8d26ec3d637bc72da0127d4823e5ea13ba95 | coresight: ctcu: add missing MODULE_DEVICE_TABLE() | Qianhui Xu
```
（`char-misc-testing` 同两行同日期。）

### ③ 未进 mainline / linux-next

> 判据说明：`char-misc.git` 自己的 `/commit/?id=<sha>` 对**任何分支**都回 200（对象已在仓内，实测 `?id=<sha>&h=char-misc-linus` = **200**）
> ⇒ 它**不能**用来判分支归属；`char-misc-linus` 只能用 `/log/?h=char-misc-linus` 首页 grep。
> torvalds / linux-next 是**独立仓库**，`/commit/?id=` 的 404 = 对象不在该仓，可作判据。

```sh
for s in 27ac8d26… c6ce787f…; do
  curl -sS -o /dev/null -w '%{http_code}\n' "https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/commit/?id=$s"
  curl -sS -o /dev/null -w '%{http_code}\n' "https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/commit/?id=$s"
done
```
```
27ac8d26… torvalds: 404    27ac8d26… next: 404
c6ce787f… torvalds: 404    c6ce787f… next: 404
```
（linux-next 的 `/log/?h=master` 端点回 **301**，未跟随重定向，故 next 侧只用 `/commit/?id=` 的 404 作判据：该 sha 尚不在 next 仓的对象面。）

### ④′ lore：上游链路（Suzuki 的 v7.5 pull）

```sh
timeout -k 5 120 python3 scripts/mailctl.py lore-search "coresight ctcu MODULE_DEVICE_TABLE"
timeout -k 5 120 python3 scripts/mailctl.py lore all 20261211174545.932808-1-suzuki.poulose@arm.com -o /tmp/lore-pull
```
搜索首两条（时间倒序）：
```
· [RESEND] [GIT PULL] coresight: updates for Linux v7.5
    2026-12-11T17:48:33Z | https://lore.kernel.org/all/20261211174814.932880-1-suzuki.poulose@arm.com/
· [GIT PULL] coresight: updates for Linux v7.5
    2026-12-11T17:46:32Z | https://lore.kernel.org/all/20261211174545.932808-1-suzuki.poulose@arm.com/
```
pull 正文原文（`/tmp/lore-pull/1.raw`，8486 B）：
```
for you to fetch changes up to c6ce787f576b493595a65dfd80e74955fbb0d118:
  coresight: tpda: add missing MODULE_DEVICE_TABLE() (2026-12-11 17:37:56 +0000)
...
Qianhui Xu (2):
      coresight: ctcu: add missing MODULE_DEVICE_TABLE()
      coresight: tpda: add missing MODULE_DEVICE_TABLE()
```
tag = `coresight-next-v7.5`（repo `ssh://git@…/coresight/linux.git`），base = `6628e7d4c6b2 Linux 7.4-rc1`。

### ④″ 我方 v2 线程本身**无新回复**

```sh
python3 scripts/mailctl.py lore all 20261127133017.1606830-1-xiaqinghuan@mail.ustc.edu.cn -o /tmp/lore-v2-series
```
→ `1  6920 B  Subject: [PATCH v2 0/2] …`（**只有 1 封 = cover 自身**，thread 内无「Applied」回帖）
⇒ 合入事实**不来自**线程回信，只能由维护者树取证（本报告 §2-②/④）。

### ⑤ v1 vs v2 逐行 diff（仓内件）

```sh
diff -u v1-0001-*-MODULE_DEVICE_TABLE.patch v2-0001-*-MODULE_DEVICE_TABLE.patch
diff -u v1-0002-*-MODULE_DEVICE_TABLE.patch v2-0002-*-MODULE_DEVICE_TABLE.patch
```
两处 diff 均只有：
```
-Subject: [PATCH 1/2] coresight: ctcu: add missing MODULE_DEVICE_TABLE()
+Subject: [PATCH v2 1/2] coresight: ctcu: add missing MODULE_DEVICE_TABLE()
+Fixes: f78d206f3d73 ("Coresight: Add Coresight TMC Control Unit driver")
+Reviewed-by: James Clark <james.clark@linaro.org>
```
（tpda 同理，`Fixes: 5b7916625c01 ("Coresight: Add TPDA link driver")`）⇒ **代码零差异**。

### ⑥ patchwork（反例留档）

```sh
python3 - <<'EOF'   # GET /api/1.2/patches/<id>/
EOF
```
```
15029441 new None 2026-11-27T11:31:36 | [1/2] coresight: ctcu: add missing MODULE_DEVICE_TABLE()
15029442 new None 2026-11-27T11:31:37 | [2/2] coresight: tpda: add missing MODULE_DEVICE_TABLE()
```
⇒ `state=new` / `commit_ref=None` 而实际已进维护者树，与 `TASKS/UPSTREAM.md` §7「patchwork 不可信」旧口径一致。

### ⑦ 设备侧只读核对（`/etc/modules-load.d`，未做任何写操作）

```sh
timeout -k 5 60 scripts/device-ctl who        # ⇒ 在线（Linux），内核 7.4.0-rc6-debug-vk189-suspend-rustbinder-g06781135fc2d
timeout -k 5 30 ssh -o BatchMode=yes -o ConnectTimeout=8 elden-root 'ls -l /etc/modules-load.d/; ls -l /root/elden-coresight.conf.retired-20261127; uname -r'
```
```
总计 4
-rw-r--r-- 1 root root 217 11月21日 22:58 elden-dma-heap.conf
lrwxrwxrwx 1 root root  10 11月 5日 23:40 modules.conf -> ../modules
-rw-r--r-- 1 root root 238 11月27日 19:07 /root/elden-coresight.conf.retired-20261127
7.4.0-rc6-debug-vk189-suspend-rustbinder-g06781135fc2d
```
⇒ `elden-coresight.conf` **不在** `modules-load.d`，退役副本在位（与 `archive/20261219-reports-old/upstream-coresight-fixes-20261127.md` §4 记述一致）。
`archive/20261219-reports-old/upstream-coresight-fixes-20261127.md` 的「上游合入后可删」条目因此**没有遗留动作**：本机在 2026-11-27 就按「补宏后 alias 自足」把它移走了。

---

## §3 台账改动清单（本任务唯一落盘）

| 文件 | 改动 | 行/节 |
|---|---|---|
| `patches/upstream/coresight-moduletable-20261127/SENT.md` | 新增 **`## applied`** 节：结论「合入 = v2」+ 四封通知表（树/patch/日期/MID）+ 合入 commit 两条 + 上游 pull 链路 + 内容级比对 + patchwork 反例 + 报告指针 | 追加在「列表投递」段之后 |
| `TASKS/UPSTREAM.md` §7 | **只改 ping 两处**（用户 2026-12-12 裁决 A，不新增表格行）：①「12-13 coresight v2 ping（条件件…）」行内加「⚠已作废 … ⇒ ping 撤销（NO-PING）」+ sha/日期 + 报告指针；②「**12-13 coresight ping 改 Cc 列表**」加「⚠已作废 … ⇒ ping 撤销，见上条」 | §7 ping 排期叙述的第 168、170 行 |
| `.pi/pending/ledger.jsonl` | **无改动** —— 该文件 53 行里**没有** coresight MODULE_DEVICE_TABLE 系列的行（唯一 coresight 相关 = `D4`，内容为 `coresight@lists.linaro.org` 订阅状态，已 `done`，与本件无关） | — |
| `reports/gregkh-coresight-applied-r87-20261212.md` | 本报告（新建） | — |

未改动：`versions/**`、设备、任何 `SENT`/git 历史（未 commit、未 push）。

---

## §4 未做 / 未验

**A. 是否需要回信 —— 不需要。**
理由：四封是 `gregkh` 的**自动通知**（`patch added to <tree>` 模板，`From <gregkh@linuxfoundation.org>`、无个人收件语），
入口是「作者收悉」而非「请回答」；我方没有待澄清项，回信只会在维护者收件箱里加噪音（口径同 `TASKS/UPSTREAM.md` §7「applied ⇒ NO-PING」）。
若**将来**确实要回（例如询问 7.5 合并窗口排期），草稿一句话即可、**未发**：
> To: gregkh@linuxfoundation.org / Subject: `Re: patch "coresight: ctcu: add missing MODULE_DEVICE_TABLE()" added to char-misc-testing`
> Thanks — noted, I see both patches in char-misc-next. No questions from my side.

**B. 下一步该等什么。**
1. **linux-next**：pull 正文承诺「next release of linux-next」（通常 ≤24 h 工作日）。本报告时刻 `next/linux-next` `/commit/?id=` 仍 404
   ⇒ 复核方式（下一轮一条命令）：`curl -sS -o /dev/null -w '%{http_code}\n' https://git.kernel.org/pub/scm/linux/kernel/git/next/linux-next.git/commit/?id=27ac8d26ec3d637bc72da0127d4823e5ea13ba95`，出 **200** 即结点。
2. **合并窗口**：`char-misc-next` → `char-misc-linus` → torvalds（此处即 7.5 主线）。判据仍是同一 404→200 探测（`char-misc-linus` 的 `/log/?h=` grep、`torvalds/linux` 的 `/commit/?id=`）。
3. **抬基线**：进主线后本机可把 `patches/upstream/coresight-moduletable-20261127/` 从本地树摘掉（`build/daily` 工作区），并在 `versions/kernel-local-ledger.tsv` 记一行「上游已含」；本轮不动作。

**C. 是否从此不再跟这条系列 —— 是（列为「结项待终态」）。**
- 系列目标（把两行 `MODULE_DEVICE_TABLE` 送上上游）**已达成**：内容级进维护者树，维护者加了 SoB + Link，无 review 欠项（James 的 R-b 已带上）。
- 因此：**不再 ping、不再 rebase、不再出 v3**；剩余只等两件「自动事件」（linux-next 出 200、mainline 出 200），
  用上面的 404→200 探测即可，不需要每轮人读邮件。

### 未做 / 未验（诚实边界）

1. **linux-next 侧没有内容级取证**（只有 404 = 对象不在该仓；`/log/?h=master` 端点 301 未跟随）。⇒ 「未进 linux-next」是**较强但非终结**的判据；下一轮用 `/commit/?id=` 200 反证实证即可闭合。
2. **主线合并时间不可预言**（取决于 7.5 合并窗口实际开启日）；本报告不写预测日期。
3. **`char-misc-linus` 的「0 命中」只来自 `/log/` 首页窗口**（200 条，最新一条 = 2026-12-02 10:55:42 +0100 < 我方 12-11 提交 ⇒ 该分支 tip 早于本提交），不是全历史 grep；已用「tip 早于提交时间」补强。另：`char-misc.git` 的 `/commit/?id=` 判不了分支（共有对象仍回 200，本轮已实测）。
4. **设备侧只做了 `ls` 与 `uname`**（只读，未 reload/未改配置）。`/root/elden-coresight.conf.retired-20261127` 的**内容**未读（238 B，未 `cat`），只在 §2-⑦ 引 `archive/20261219-reports-old/upstream-coresight-fixes-20261127.md` §4 的记述。
5. **`out/mail-20261209/CALENDAR.tsv` 仍把该系列排成 `2026-12-18` 的 ping-07**（`grep -n coresight` 命中第 9 行），
   且草稿 `out/mail-20261209/ping-07-coresight.txt` 仍 `STATUS: DRAFT`。本任务授权面 = `SENT.md` + `TASKS/UPSTREAM.md` §7，
   **未改**这两处 ⇒ 交 L0 决定是否同轮把 CALENDAR 该行改 `cancelled`、草稿改名 `-NOT-TO-SEND`（不属本报告授权范围）。
6. 未核实 patchwork 侧是否会有延迟的 `accepted` 状态翻转（`15029441/42` 现仍 `new`）；不再追（patchwork 已判定不可信）。
