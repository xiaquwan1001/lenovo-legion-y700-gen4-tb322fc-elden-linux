# panel core `[PATCH v3]` 发前重核（B3，2026-12-04，第九轮 lane B）

> **性质**：只读重核 + 回信草稿（**不发送**）。**零外发**（无 `git send-email`/`git push`/`glab`·`gh` 写 API/
> `curl -X POST`，**未运行 `scripts/send-approval.sh`**——连 `--request` 也没跑）、**零设备**、
> **未改** `patches/upstream/**` 任何文件、**未改** `TASKS/*`、未跑 `vk-identity.py`。外部命令套 `timeout -k`。
> 基线树 = `~/elden-cache/src/drm-misc-next`（`drm-misc-next`，HEAD `a5646fb87c1c70c9da9f2f173029d5b6cd4773cf`，
> `7.4.0-rc2`；对账 `scripts/fetch-drm-misc-next.sh --check` ⇒ `CHECK_OK`，2/2 blob MATCH）。
> 试应用只在这棵既有树上做，**每次跑完 `reset --hard a5646fb8` + `clean -fdq` 复原**（前后各查
> `git status --porcelain | wc -l` = 0，见 §5）。

---

## Summary

**「四个 helper 全部在锁内」= 真落地**：在 `drm-misc-next` 当前树 `git apply` 后逐条 grep 行号可证
（`prepare`/`unprepare`/`enable`/`disable` 的 `mutex_lock` 分别在 **584 / 633 / 699 / 754** 行，
四个 helper 的**所有**状态检查（`prepared`/`enabled`/`prepare_failed`）与所有写都落在同一 helper 的
`lock … unlock` 区间之内；patch 前的锁外读（`:584`/`:686`）已被消除）。

**但有一条必须先呈用户的新事实**：**v3 已于 2026-12-04T04:03:32Z 实发**（MID
`<20261204040332.175830-1-xiaqinghuan@mail.ustc.edu.cn>`，批准指纹 `059fc87d…c3fc56`，
`out/mail-20261204/SENT.md` §3），且 sashiko **已在 04:19:24Z 回帖 1 条新 `[Low]`**
（MID `<sashiko-outbox-249081@kernel.org>`，key 未入台账）。所以「L0 之后拿去 `send-approval.sh --request`」
这个前提对**补丁本身**已过期——**现在要发的是回信（回信面不在补丁闸内），不是第二枚 v3**。

其余可机检门复跑全绿：`msg-style GREEN`、`checkpatch --strict 0E/0W/0C`、`patch-claim-check PASS`、
`send-preflight VERDICT: OK`（自动推导到 `drm-misc-next`）。
**补丁 sha256 = `73f065e66b306b05e1264cfa4d0b481592719dc630715b39ad742eafa9f5bca1`**（与已批准指纹一致，未漂）。

---

## 1. 基线与对象

| 项 | 值 | 命令 |
|---|---|---|
| 树 / ref | `~/elden-cache/src/drm-misc-next` @ `drm-misc-next`，HEAD `a5646fb8…`（`Thu Dec 3 20:24:56 2026 +0100`） | `git -C … log -1 --format='%H %cd'` |
| 基线 blob | `drm_panel.c = 26d9378563f5ceae851d953fe07052c2127f8f13`、`drm_panel.h = d9059a9606fcf818ca060d90ffa0f6679de048f2` | `git -C … rev-parse HEAD:<path>`；`fetch-drm-misc-next.sh --check` ⇒ `CHECK_OK` |
| 补丁 | `patches/upstream/drm-panel-failed-state-v6-20261204/0001-drm-panel-skip-enable-after-a-failed-prepare.patch`，`[PATCH v3]` 单枚（不带 N/M，`PITFALLS #812`），44+/13−，2 文件 | `git apply --stat` |
| 补丁 sha256 | **`73f065e66b306b05e1264cfa4d0b481592719dc630715b39ad742eafa9f5bca1`** | `sha256sum` |
| 配套件 sha256 | `BASELINE.tsv = fe8eae3114048933fc43dccaba206bed8fb58ba54eda1daac49b96a50579ad27`；`SEND.sh = db729f1400b0d0a3fdd143559e9d320e6a91594d5fc86ed56caeef2011ae5e43` | `sha256sum` |
| 件未动 | `git diff --quiet -- patches/upstream/drm-panel-failed-state-v6-20261204/` = rc=0；最后一次提交 = `5e2b0a864a`（实发报备） | `git diff` / `git log -1` |

## 2. 「四个 helper 全部在锁内」核验（patch 前 vs patch 后的真实行号）

### 2.1 patch 前的既有缺口（pristine `a5646fb8`）

```
$ grep -n 'if (panel->prepared)\|mutex_lock(&panel->follower_lock)' drivers/gpu/drm/drm_panel.c
584: if (panel->prepared)          ← drm_panel_prepare() 的锁外读
589: mutex_lock(&panel->follower_lock)
644: mutex_lock(…)   ← unprepare：检查在 639 行（锁外）
691: mutex_lock(…)   ← enable：检查在 686 行（锁外）
750: mutex_lock(…)   ← disable：检查在 745 行（锁外）
```
⇒ 四处**都是**先读状态再取锁（sashiko `[Medium]` 的 (a)(c) 与 v2 遗留的 (b) 的落点，
逐条见 `archive/20261219-reports-old/panel-v6-sashiko-medium-race-20261204.md` §2）。

### 2.2 `git apply` 之后（同一棵树，真应用后 grep 的行号）

```
$ git -C ~/elden-cache/src/drm-misc-next apply <v6 补丁>     # rc=0
```

| helper | 函数 | `mutex_lock` | 状态检查（全在锁内） | 状态写 | `mutex_unlock` |
|---|---|---|---|---|---|
| 1 | `drm_panel_prepare` | **584** | `prepared` **586** | `prepare_failed=false` **591** / `=true` **595** / `prepared=true` **599** | **612**（`exit:` 611） |
| 2 | `drm_panel_unprepare` | **633** | `prepare_failed` **640**（清 **641**）→ `!prepared` **654** | `prepared=false` **674** | **677**（`exit:` 676） |
| 3 | `drm_panel_enable` | **699** | `enabled` **701** → `prepare_failed` **706** | `enabled=true` **716** | **734**（`exit:` 733） |
| 4 | `drm_panel_disable` | **754** | `!enabled` **765**（内层 `!prepare_failed` **770** 只影响是否打 warn） | `enabled=false` **795** | **798**（`exit:` 797） |

**逐条判据（不是「看着像」）**：

1. 每个 helper 里 `mutex_lock` 的行号 **小于** 该 helper 内任意状态检查/写的行号，且后者 **小于** `mutex_unlock` ⇒ 全在临界区。
2. **唯一的函数体内 `return` 只剩 `if (!panel) return;`**（582 / 631 / 697 / 752）——
   patch 前的三处「取锁前 `return`」（`prepared`/`enabled`/`!prepared`/`!enabled` 早退）全部改成 `goto exit`，
   而 `exit:` 标签（611/676/733/797）都在锁**内**、`unlock` 之前 ⇒ **不存在绕过 unlock 的出口**。
3. `grep -n 'panel->(prepared|enabled) *=|prepare_failed' drivers/gpu/drm/drm_panel.c` 在 pristine 树上的
   **全部 7 处写**（591/595/599/641/674/716/795）都在上表的 `lock…unlock` 区间内 ⇒ 读/写同一把锁串行，
   **sashiko `[Medium]` 的「in all four helpers」= 已落地**。
4. `unprepare()` 的早退顺序也已修：`prepare_failed` 分支（640）现在只清标志并 `goto exit`，
   而 `!prepared` 的 warn 检查（654）在其后 ⇒ v2 引入的「先吃 `prepare_failed` 导致整链跳过、prepared 态泄漏」不再可达
   （`prepared && prepare_failed` 现在只可能由并发 prepare 造出，而两条 prepare 已被同一把锁串行）。

**结论：`[Medium]` race 的修法在该树上确实落地，行号可复核。复原：`reset --hard a5646fb8 + clean -fdq` ⇒ `git status --porcelain` = 0、
`HEAD:drm_panel.c` 回到 `26d9378…`（§5 有复跑读数）。**

## 3. 其余可机检门（本轮实跑）

| 门 | 命令 | 读数 |
|---|---|---|
| msg-style | `python3 scripts/msg-style-check.py <补丁>` | `正文 15 行(不含 2 行 trailer) / 最长行 73 列 / 3 段` → **`VERDICT: GREEN` rc=0** |
| checkpatch | `perl ~/elden-cache/src/drm-misc-next/scripts/checkpatch.pl --no-tree --strict - < <补丁>` | **`total: 0 errors, 0 warnings, 0 checks, 114 lines checked`**（rc=0，另印「no obvious style problems」） |
| claim 门 | `bash scripts/patch-claim-check.sh --patch <补丁> --tree ~/elden-cache/src/drm-misc-next` | **`RESULT: PASS (rc 0)`** |
| apply 门 | `send-preflight` G1（`--series`，不给 `--tree`） | `[ok] applies clean on drm-misc-next+a5646fb8…` |
| preflight 汇总 | `bash scripts/send-preflight.sh --series patches/upstream/drm-panel-failed-state-v6-20261204 --no-rcpt` | **rc=0 / `VERDICT: OK` / `PREFLIGHT_OK … 20261204T052610Z`**；receipt `reports/artifacts/send-preflight/drm-panel-failed-state-v6-20261204-20261204T052610Z.txt`（G1/G2/G3/G5 全 `[ok]`，G6 `[ok] 2/2 confirmed`：`dri-devel` hyperkitty since 2026-11-26、`linux-kernel` lore since 2026-11-27） |
| 收件面现算 | `cd <tree> && ./scripts/get_maintainer.pl --no-tree --no-git-fallback <补丁>` | 9 行 = To 2（Neil Armstrong / Jessica Zhang）+ Cc 7（Maarten / Maxime / Thomas / David / Simona / `dri-devel` / `linux-kernel`）⇒ **与已发 v3 的收件面逐字一致**（`out/mail-20261204/SENT.md` §3） |
| 批准指纹一致性 | `sha256sum <补丁> \| awk '{print $1}' \| sort \| sha256sum` | `059fc87d44eefc7e7009445bc3c52b9bc7bd077131b1bd2b92984ced43f3fc56` = `versions/send-approvals.tsv:14` 的 approved 指纹 ⇒ **件未漂、批准未 stale** |

**★一条必须如实登记的现场教训（影响复跑，L0 复核时若见 G1 FAIL 先看这条）**：我第一次复跑 preflight **rc=1 / G1 FAIL**，
原因是我自己在 §2.2 为取行号把补丁**真应用**进了 `drm-misc-next`，树不干净 ⇒ `git apply --check` 当然红。
`reset --hard a5646fb8 + clean -fdq` 后同一条命令 **rc=0 / `VERDICT: OK`**（两份 receipt 都在仓里，
`…T052603Z` = 脏树红、`…T052610Z` = 干净绿）。⇒ 结论：**动过基线树后必须复原再跑 preflight**；
`send-approval.sh` 取的是「同系列最新一份 `PREFLIGHT_OK`」，所以绿的那份在后即可（本轮已是）。

## 4. 发前状态重核：这枚补丁**已经发出去了**

| 面 | 读数（本轮现查，非引用） | 命令 |
|---|---|---|
| 批准台账 | `drm-panel-failed-state-v6-20261204 approved … xuqianhui 20261204T040330Z` | `grep -n v6 versions/send-approvals.tsv` |
| 报备 | `out/mail-20261204/SENT.md` §3：MID `<20261204040332.175830-1-…>`、`Result: 250 ×1`、To2/Cc7、Subject `[PATCH v3] …` | 读文件 |
| lore 线程 | `200 / 5 435 B`，`grep -c '^From mboxrd'` = **2**（我方 v3 + sashiko 1 条） | `curl -sS --noproxy '*' -o /tmp/lore-v3-rereview.mbox.gz -w '%{http_code} %{size_download}' https://lore.kernel.org/dri-devel/20261204040332.175830-1-…/t.mbox.gz` |
| **sashiko 新回帖** | `<sashiko-outbox-249081@kernel.org>`，`Date: Fri, 04 Dec 2026 04:19:24 +0000`，**1 条 `[Low]`**（见 §4.1） | 同上 `gunzip` |
| v2 线程对照 | 2 封（v2 + sashiko `<sashiko-outbox-248887@kernel.org>` = 已修的 `[Medium]` race） | 同法取 `20261204011210.2494057-1-…` |
| 机器人台账 | `versions/bot-review-handled.tsv` **114 行**，`grep 'a03a53c6bd7a6b3d\|stale follower_lock'` = **0 命中** ⇒ **两个 key 都未登记**（race 那条已随 v3 修掉但未 `--record`；新 `[Low]` 也未判） | `grep -c` / `grep -n` |

### 4.1 sashiko 对 v3 的新意见（原文要点 + 我的判读）

标题：`[Low] drm/panel: stale follower_lock doc and overly broad commit locking claim`，两点：

- **(L-1) commit message 的锁断言过宽**：`All reads and writes of prepared, enabled and the flag happen with
  follower_lock held` 应当限定到 **core helper**，因为 `drm_panel.c` 之外仍有驱动不持锁读这两个标志
  （机器人点名 `s6e8aa5x01_ams561ra01_update_status()`）。
  **判读 = 成立**，证据：pristine 树上 `grep -rE 'panel\.(prepared|enabled)' drivers/gpu/drm/ --include='*.c'` 命中
  **4 个驱动**（`panel-anapass-ana38407.c:228`、`panel-samsung-sofef00.c:179`、`panel-synaptics-tddi.c:59`、
  `panel-samsung-s6e8aa5x01-ams561ra01.c:768`，都是 backlight `update_status()` 里读 `ctx->panel.enabled/prepared`）
  ⇒ v3 只把 **core 的四个 helper** 收敛进锁，**没有**（也不打算）管驱动侧读。**属措辞过宽，不属代码缺陷。**
- **(L-2) kernel-doc 未同步**：`include/drm/drm_panel.h:253-257` 的 `@follower_lock` 仍只写
  `Lock for followers list.`，而 `prepared`/`enabled`/`prepare_failed` 的 doc 没提这把锁 ⇒ 建议更新注释，
  免得日后有人见「no followers registered」就绕过锁。**判读 = 成立**（`git show HEAD:include/drm/drm_panel.h`
  在 253-257 行可逐字复核；v3 的 `drm_panel.h` hunk 只加了 `@prepare_failed` 一段，未动 `@follower_lock`）。

⇒ **两条都是 Low、都可只靠措辞/注释解决**，但都意味着**要出 v4 才有载体**（措辞与 doc 都在补丁里）。
**是否值得为两条 Low 立刻 respin = 裁决**：v3 才发 0.3 小时，且 Krzysztof 12-02 刚因「一天五版」把我们的 DT 件从队列摘掉、
12-02 政策是「降低发送频率」⇒ **我的建议是先回信（回信不受补丁闸约束），把决定权交给维护者**，
等维护者或第二个 bot 意见再决定是否 v4；不要自己抢 respin。

### 4.2 「L0 之后拿去 `--request`」的正确落点

- **对这枚补丁**：闸已用掉（approved + 实发 + lore 归档）。**若再 `--request` 同一目录 = 会把同一枚已发件再申请一次**
  ⇒ 高风险重投，**不建议**。要做的是：① `send-approval.sh --status` 现在仍会返回 rc=0（件未漂）⇒ **千万别让
  任何 `SEND.sh --yes` 被顺手重跑**；② 回信走回信面（不受补丁闸约束），**不进 `send-approval` 闸**。
- **若用户判「出 v4」**：那才是新的 `--request` 对象（新目录，例如 `…-v7-<date>/`，v6 目录既有件不许动），
  内容改动 = `L-1` 措辞限定到 core helper + `L-2` 的 `@follower_lock` doc 一句；四道门重跑（apply/claim/checkpatch/msg-style）
  与 preflight 全部可复用本轮命令。

## 5. 回信要点草稿（≤10 行；逐条回应 sashiko 两条 Low + v2 线程那条 Medium 的落地确认；**本轮不发送**）

```
Thanks for the review.

- [Low] "overly broad locking claim": you are right, the claim should be scoped to the
  core helpers. Four panel drivers still read the flags without follower_lock
  (panel-anapass-ana38407.c:228, panel-samsung-sofef00.c:179,
  panel-synaptics-tddi.c:59, panel-samsung-s6e8aa5x01-ams561ra01.c:768, all in
  backlight ->update_status()), so I will not claim more than "the four drm_panel
  helpers" in the message.
- [Low] stale follower_lock doc: agreed, include/drm/drm_panel.h still says only
  "Lock for followers list." while prepared/enabled/prepare_failed are now
  documented against that lock. I will update that kernel-doc in the next revision.
- The earlier [Medium] race on v2 is addressed in this version: all four helpers now
  take follower_lock before looking at the state, so prepared && prepare_failed can
  no longer be left behind by a concurrent prepare.
Please tell me if you would rather see the two doc/wording fixes as a follow-up
instead of a v4 respin of this single patch.
```

（发送前置三件按 AGENTS.md：① 开头如实披露 AI 辅助；② 每条论断附可复现证据——上面的行号已给；
③ 逐条回应不遗漏。若维护者要求 v4，`L-1`/`L-2` 的改动面 = commit message 第三段 + `drm_panel.h` 的 doc 一处。）

## 6. L1 复核（独立重跑 + 越界核对）

| 复核项 | 独立重跑命令 | 期望 | 复核读数 |
|---|---|---|---|
| 基线未漂且干净 | `git -C ~/elden-cache/src/drm-misc-next rev-parse HEAD HEAD:drivers/gpu/drm/drm_panel.c HEAD:include/drm/drm_panel.h; git -C … status --porcelain \| wc -l` | `a5646fb8…` / `26d9378…` / `d9059a96…` / 0 | **逐字一致，0 项**（复原后终态） |
| 四 helper 持锁 | `git apply <补丁>` 后 `grep -nE 'void drm_panel_\|mutex_lock\|mutex_unlock\|if \(!?panel->\|prepare_failed\|prepared = \|enabled = ' drivers/gpu/drm/drm_panel.c` | 四段 lock < 检查/写 < unlock | 584/612、633/677、699/734、754/798；检查 586、640+654、701+706、765；写 591/595/599、641/674、716、795 ⇒ **全在区间内**（与 §2.2 表逐字一致） |
| 补丁 sha256 | `sha256sum <补丁>` | `73f065e6…9f5bca1` | `73f065e66b306b05e1264cfa4d0b481592719dc630715b39ad742eafa9f5bca1` |
| 指纹 = 批准值 | `sha256sum <补丁> \| awk '{print $1}' \| sort \| sha256sum` | `059fc87d…c3fc56` | 逐字相同（`versions/send-approvals.tsv:14`） |
| 三门复跑 | msg-style / checkpatch / claim-check | GREEN / 0E0W0C / PASS | 三条全中（checkpatch `114 lines checked`） |
| preflight 绿 | `--series <v6> --no-rcpt`（**复原树之后**） | rc=0 + `PREFLIGHT_OK` | rc=0，receipt `…T052610Z`（先前脏树那份 `…T052603Z` 一并留档，见 §3 星注） |
| 机器人面 | lore 线程 `^From mboxrd` 计数 + 台账 grep | 2 封 / key 未登记 | 200/5435 B、2 封、sashiko `249081` 于 04:19:24Z；台账 114 行 0 命中 |
| 抽样 1 个数回指命令 | `sed -n '253,258p' <(git show HEAD:include/drm/drm_panel.h)` | `Lock for followers list.` | 逐字命中（`L-2` 的证据） |

**越界核对**：`git diff --quiet -- patches/upstream/` = **rc=0**（gate 断言 `ok: 在飞补丁冻结`）；
`git diff --quiet -- scripts/ TASKS/` = rc=0；本任务在仓内的足迹 =
`archive/20261219-reports-old/panel-v3-send-rereview-20261204.md` + 两份 preflight receipt（`…T052603Z`、`…T052610Z`，工具产物）。
基线树 = 树外既有克隆，试应用已复原（0 项）；lore 取件落 `/tmp`。⇒ **越界 0**。
**未做**：`send-approval.sh --request`（硬约束禁 + §4.2 判定不该对已发件再申请）、任何回信/发送、`--record` 机器人台账
（登记属 lane/L0 决策）、上机复现（该修法是锁纪律，无设备面判据）。

## 7. 需 L0 或用户裁决（3 条）

1. **v3 已实发**，任务书里「L0 之后拿去 `send-approval.sh --request`」这一步**已被 04:03Z 的实发用掉**
   ⇒ 请确认改判为「**只回信**（回信面）」；若要 v4，需新开目录 + 新 `--request`。
2. **sashiko 对 v3 的新 `[Low]`（doc + 措辞过宽，两条均成立）**：回信问维护者「follow-up 还是 v4」，
   还是不等回复直接备 v4？（我建议前者，理由见 §4.1。）
3. **机器人台账两个 key 未登记**（v2 的 `a03a53c6bd7a6b3d` 已修未 `--record`；v3 的新 `[Low]` 未判）——
   登记动作属 lane/L0，本 lane 不越权写台账。

> 同上并发说明：终态 `git status --porcelain` 中的 `M PITFALLS/README.md`、`PITFALLS/sessions/833-…md`、
> `scripts/atl-run.sh`、`.pi/plans/2026-12-04-第九轮-派发/` 属 C lane / L0，非本任务触碰。
