# 机器人评审全扫 —— f 轮（2026-12-04，lane B）

> 触发 = `.pi/plans/2026-12-04-第七轮-派发/PLAN.md` §2 lane B / §4「B」。
> 上轮基线 = `reports/bot-review-sweep-20261204.md`（e 轮）与 `reports/bot-review-sweep-20261203-d.md`（d 轮）。
> 判据口径沿用 `PITFALLS #814`（判「有没有人回」只认 lore `t.mbox.gz`）+ `#817`（有「未核」永不报 0）。
> **窗口** = e 轮报告落盘 `2026-12-03T13:41Z`（= 文件 mtime `2026-12-03 21:41 CST`）→ 本轮收尾 `2026-12-04T00:57Z`（≈ 2.8 h）。
> 写面 = **仅本文件**（PLAN §2 lane B 文件边界）。原始输出留 `/tmp/botsw-f/`、缓存 `/tmp/botsw-cache-1Yyx`，**均不入仓**。
> **零外发**（未 `send-email`/未 push/未写 API）、**未碰设备**、**未改** `scripts/**` `patches/upstream/**` `TASKS/**` `versions/**`、**未 `--record`**。

---

## 0. 结论摘要（f 轮 vs e 轮）

| 项 | f 轮读数 | e 轮 |
|---|---|---|
| ① `--self-test` | **24/24 PASS，rc=0** | 24/24，rc=0 |
| ② 全扫 `--series-dir patches/upstream` | **59 目标 / 未核 34 / 结论 59（19 High / 23 Medium / 17 Low）/ 未处理 3（0H / 2M / 1L）/ `net=111` / rc=`3`**，2m19.7s | 58 / 35 / 56（19/21/16）/ 未处理 0 / net=109 / rc=2 |
| ③ **rc 为什么从 2 变 3** | 新系列 **15051099**（`drm-panel-failed-state-20261203`）本轮**首次被工具核到**，其 sashiko 3 条（2M+1L）**不在台账** ⇒ `rc_for()` 判 3 | 该目录当时落「未核」，故不吃评级 |
| ④ 3 条 finding 的真伪 | **3 条全部判真**（逐条带 `文件:行号`，§3/§4）；其中 3 条的**修法已在备料件里存在**（v2，`patches/upstream/drm-panel-failed-state-v5-20261204/`），本轮**不需要新写代码** | — |
| ⑤ 窗口内新机器人回信 | **0 条**（缓存里机器人信 `Date` 最大值 `2026-12-03T15:33:29Z`，早于窗口起点。也就是说 3 条 finding 是**旧信的可见性变化**，不是新回帖） | 0 条 |
| ⑥ 需动代码条数 | **0**（判据见 §5） | 0 |
| ⑦ 只读网络面 | lore GET 111 次 + patchwork GET 3 次（`/api/patches/15051099/`、`/comments/`、`/`） | lore ≈146 次 |

**一句话**：e 轮说的「rc=2 是诚实非绿」在 f 轮**不再成立** —— 全扫现在是 **rc=3（真红）**，红的原因是**一条已发系列（15051099）的 3 条 sashiko 意见没有进台账**，而不是新意见；3 条的代码判据全部成立，修法已作为 v2 备料件存在（`git apply --check` rc=0），剩下的是「登记台账」+「等用户批准外发」两件**出 lane B 边界**的事。

---

## 1. ① self-test（判据本身未退化）

```
$ python3 scripts/bot-review-check.py --self-test
[selftest] 24/24 PASS
rc=0
```

**脚本身份（本轮所有数字都归到这一版）**：运行时为 HEAD 的版本，`sha256 = 03f8ff10ff62cc0b6d8f82bc8cf084afeafa6d76bcf781ec008b5f73d862535e`、678 行：

```
$ git rev-parse --short HEAD          # fb4733f869
$ git show HEAD:scripts/bot-review-check.py > /tmp/botsw-f/script-HEAD.py
$ sha256sum /tmp/botsw-f/script-HEAD.py   # 03f8ff10…535e  （= 运行时的磁盘 sha256）
$ wc -l /tmp/botsw-f/script-HEAD.py       # 678
```
复跑自检用同一份 HEAD 副本，结果一致：`python3 /tmp/botsw-f/script-HEAD.py --self-test` ⇒ `24/24 PASS`，`rc=0`。

> ⚠ 并发事实（不影响本报告，但影响别人复跑）：本轮 lane D 正在**同一文件**上加 patchwork 反查模式，
> 运行期间文件从 678 行 → 961 行（`2026-12-04 08:55 CST` 落盘，`git status` 已 `M scripts/bot-review-check.py`）。
> 因此「第 2 节的 24/24 / rc=3 / 59 / 34」**只对上面那个 sha256 成立**；lane D 落地后要复跑一次（其报告负责）。
> 本报告里出现的脚本行号一律指 HEAD 副本（`/tmp/botsw-f/script-HEAD.py`）。

---

## 2. ② 全扫（`--series-dir patches/upstream`，空缓存）

```
$ C=$(mktemp -d /tmp/botsw-cache-XXXX)
$ time python3 scripts/bot-review-check.py --series-dir patches/upstream --cache "$C"
…（stdout 逐条结论，stderr 小结）
数据来源：net=111
小结：59 个目标，未核 34，机器人结论 59 条（未处理 3：High 0 / Medium 2 / Low 1）
rc=3       （real 2m19.693s）
```

### 2.1 rc=3 的含义（不是误报，不是假红）

`rc_for()`（HEAD 副本 `scripts/bot-review-check.py:287-299`，拼写位置随 lane D 改动会漂，函数名不变）：

| 优先级 | 条件 | 本轮 |
|---|---|---|
| 1 | 有未处理 `[High]` | 否（0 条） |
| **3** | **有未处理 `[Medium]`/`[Low]`** | **是（2M+1L）** ← 本轮命中 |
| 2 | 扫描不完整且无未处理评级 | 否（有未处理，被 3 抢先） |
| 0 | 全核到且无未处理 | 否 |

**排除法证明「rc=3 的唯一成因就是这 3 个 key」**（只读，写临时台账，不碰仓内台账）：

```
$ printf '%s\n' 50f60164743a4464 49ee5ce8ead06915 f58b4c67b1efb2b2 > /tmp/botsw-f/extra.tsv
$ cat versions/bot-review-handled.tsv /tmp/botsw-f/extra.tsv > /tmp/botsw-f/ledger-plus.tsv
$ python3 scripts/bot-review-check.py --series-dir patches/upstream \
    --cache /tmp/botsw-cache-1Yyx --cache-ttl 86400 --done-ledger /tmp/botsw-f/ledger-plus.tsv
数据来源：cache=111
小结：59 个目标，未核 34，机器人结论 59 条（未处理 0：High 0 / Medium 0 / Low 0）
rc=2
```
⇒ 登记这 3 个 key 后 rc 回到 **2**（= 34 个未核造成的诚实非绿，与 e 轮同性质）。**rc=3 是真红，不是工具抖动。**

### 2.2 与 e 轮逐项对账（口径 = 目标数 / 未核 / 结论 / 每系列条数）

| 项 | f 轮 | e 轮 | 差异来源（可核） |
|---|---|---|---|
| 目标数 | **59** | 58 | `+patches/upstream/drm-panel-failed-state-v5-20261204/`（commit `613a2fb963` 落件，`git log --oneline -1 -- …v5-20261204`）。枚举口径 = 目录内含 `*.patch`：`for d in patches/upstream/*/; do ls "$d"*.patch >/dev/null 2>&1 && n=$((n+1)); done` ⇒ **59** |
| 未核 | **34** | 35 | **−1**：`drm-panel-failed-state-20261203` 从「未核」变成「核到」（README 现在带 `<MID>`，见 §4.2）；新增的 v5 目录也核到（同一个 MID） |
| 结论数 | **59** | 56 | +3 = drm-panel 的 3 条（19H/23M/17L vs 19H/21M/16L，增量正好 2M+1L） |
| 未处理 | **3（0H/2M/1L）** | 0 | 3 个 key 不在 `versions/bot-review-handled.tsv`（111 行）里：`for k in 50f60164743a4464 49ee5ce8ead06915 f58b4c67b1efb2b2; do grep -c $k versions/bot-review-handled.tsv; done` ⇒ `0/0/0` |
| `net` | 111 | 109 | 目标 +1 |
| 发件人 | **sashiko 59/59** | 56/56 | 本轮缓存 110 个 `t.mbox.gz` / 850 封信里，机器人信唯一 `From` 只有 `sashiko-bot@kernel.org`（31 封唯一 Message-ID）；**lkp / 0day / syzbot 回信 = 0**（脚本 `is_bot()` 口径：`*bot@`、`sashiko*`、`lkp@*`、`syzbot`、`ci@`） |

**已处理 56 条「与 e 轮逐 key 同构」的证明**（不用重跑缓存，靠每系列条数正交核对，数字来自 `grep -oE '^\[(High|Medium|Low)\] …' scan.txt` 的计数）：

| 系列 | f 轮 结论 | e 轮 |
|---|---|---|
| `nt36536-ts-20261201` | 23（12H/8M/3L） | 23 |
| `m3-v4-20261026` | 12（6H/6M） | 12 |
| `m8-mdss-v5-20261114` | 6（2M/4L） | 6 |
| `board-dts-single-20261113-sent-20261117` | 4（3M/1L） | 4 |
| `sm8750-adsp-nonsecure-20261107` | 3（3L） | 3 |
| `haptics-v3-20261118` | 2（1H/1L） | 2 |
| `m8-mdss-v6-20261202` | 2（1M/1L） | 2 |
| `novatek-nt36536-panel-v2-20261201` | 2（2L） | 2 |
| `aw88461-20261201-v3` | 1（1M） | 1 |
| `sm8750-tnoc-periphid-20261127` | 1（1L） | 1 |
| **`drm-panel-failed-state-20261203`** | **3（2M/1L）** | 0（当时未核） |

11 个旧系列条数与 e 轮**逐系列相同** ⇒ 旧结论集没有漂。

### 2.3 34 个未核的构成

```
$ grep -c '取不到任何 MID' /tmp/botsw-f/scan.stderr   # 66 → 每条在 stderr 出现两次（明细 + ★ 汇总）
$ grep -c '取不到线程' /tmp/botsw-f/scan.stderr       # 2  → 1 条
```
⇒ **33 个「取不到任何 MID」（无 `logs/sent-*`、`.md` 无 `<MID>`、`.patch` 无 `Message-ID:`）+ 1 个「取到空 body」**：

- 1 个空 body = `patches/upstream/m-gic-its-claim-20261024`：stderr 原文 `取不到线程（README.md（20261024073343.795643-1-xiaqinghuan@mail.ustc.edu.cn）：fetch failed rc=0）` —— **文案仍误报**（教程见 `net_get()`，e 轮 P2 未修，本轮仍未修，见 §6 P2-2）。
- `drm-panel` 字样在 stderr 里 **0 次**（`grep -c 'drm-panel' /tmp/botsw-f/scan.stderr` ⇒ `0`）⇒ **两个 drm-panel 目录本轮都不是未核**。

---

## 3. ③ 未处理 `[High]`/`[Medium]` 逐条判真伪

**本轮未处理评级共 3 条：High 0 条、Medium 2 条、Low 1 条**，全部来自系列 15051099，全部是**同一封机器人信** `sashiko-outbox-248117@kernel.org`（`2026-12-03T15:33:29Z`）。判据 = 把已发补丁 v1 打到**基线树现态**（`drm-misc-next` `a5646fb87c1c70c9da9f2f173029d5b6cd4773cf`，现场 `git log -1`）上，再读被评审代码的真实行号：

```
$ git -C /tmp/dmn log --oneline -1          # a5646fb drm/panel: Add Ilitek ILI97680A DSC command mode panel driver
$ mkdir -p /tmp/botsw-f/v1tree/{drivers/gpu/drm,include/drm}
$ cp /tmp/dmn/drivers/gpu/drm/drm_panel.c /tmp/botsw-f/v1tree/drivers/gpu/drm/
$ cp /tmp/dmn/include/drm/drm_panel.h    /tmp/botsw-f/v1tree/include/drm/
$ git -C /tmp/botsw-f/v1tree apply -v patches/upstream/drm-panel-failed-state-20261203/0001-*.patch
成功应用补丁 drivers/gpu/drm/drm_panel.c。
成功应用补丁 include/drm/drm_panel.h。      # rc=0
$ grep -n prepare_failed /tmp/botsw-f/v1tree/drivers/gpu/drm/drm_panel.c
591:  panel->prepare_failed = false;
595:    panel->prepare_failed = true;
638:  if (panel->prepare_failed) {
639:    panel->prepare_failed = false;
699:  if (panel->prepare_failed) {
755:  if (panel->prepare_failed)
```
（下文 v1 行号 = 这个「基线 + v1」树；括号里另给**未打补丁的上游现态**行号，便于独立复核。）

### 3.1 `[Medium]` `key=50f60164743a4464` — `drm_panel_disable()` 在 `prepare_failed` 时跳过 disable ⇒ **真**

- bot 断言：`anx6345_bridge_enable()` 在 `anx6345_start()→anx6345_poweron()→drm_panel_prepare()` **之前**就 call `drm_panel_enable()`；若 prepare 失败，则 `enabled=true` 且 `prepare_failed=true` 并存，之后 `anx6345_bridge_disable()` 里的 `drm_panel_disable()` 被早退，`funcs->disable()` / `backlight_disable()` / followers 全被跳过，`enabled` 永久卡 true。
- 代码现态（**成立**）：
  - 早退点在**所有**关断动作之前、且**在 `!panel->enabled` 判定之前**：v1 `drivers/gpu/drm/drm_panel.c:755-756`（`if (panel->prepare_failed) return;`），而 `if (!panel->enabled)` 在 `:767`（上游现态 `:745`）、`mutex_lock(&follower_lock)` 在 `:772`（上游 `:750`）、`backlight_disable()` 在 `:784`、`panel->enabled = false` 在 `:794`。
  - 失败序是可达的：`/tmp/dmn/drivers/gpu/drm/bridge/analogix/analogix-anx6345.c:591` `drm_panel_enable(anx6345->panel);` → `:593` `err = anx6345_start(anx6345);` → `:355` `if (!anx6345->powered) anx6345_poweron()` → `:314` `drm_panel_prepare(anx6345->panel);`；`drm_panel_prepare()` 的失败分支只 `goto exit`（v1 `:595-596`），并**不**回滚已置的 `enabled`（v1 树 `panel->enabled = true` 在 `:716`，上游现态 `:698`）。`anx6345_bridge_disable()` 在 `:569`、其 `drm_panel_disable()` 在 `:578`。
- 最小修法（已在 v2 备料件里）：把 `prepare_failed` 只用于**抑制那句 warning**，`!panel->enabled` 的判定与关断路径保持 —— v2 `:765`（`if (!panel->enabled)`）→ `:770`（`if (!panel->prepare_failed) dev_warn(...)`）→ `:772` `goto exit`，`enabled` 路径不受影响。

### 3.2 `[Medium]` `key=49ee5ce8ead06915` — `prepare_failed` 的无锁读/写（TOCTOU + data race）⇒ **真**

- bot 断言：`drm_panel_enable()` 在 `follower_lock` **之外**读标志，之后才取锁；`drm_panel_unprepare()` 也在锁外读+清标志。
- 代码现态（**成立**）：
  - `enable()`：v1 `:699`（`if (panel->prepare_failed)`）在 `:709` 的 `mutex_lock(&panel->follower_lock)` **之前**（上游现态：状态判定区 `:686` 一带、锁在 `:691`）。
  - `unprepare()`：v1 `:638-639`（读+清）在 `:657` 的 `mutex_lock` **之前**（上游现态：锁在 `:644`）。
  - 写者 `prepare()` 在锁内（v1 `:589` 取锁 → `:591`/`:595` 写），读者在锁外 ⇒ 同一 bool 上跨上下文无同步读/写，**与具体驱动无关**（KCSAN 面成立）；bot 给的并发样例（`anx6345_get_modes()` 持 `anx6345->lock` 调 prepare vs atomic commit 调 enable，后者不持该锁）在代码里也对得上：`/tmp/dmn/…/analogix-anx6345.c:757`（get_modes 内 poweron）与 `:584-593`（bridge_enable，无 `anx6345->lock`）。
  - 已发版还有第二个后果：`enable()` 取锁后**不复查**标志，故「标志在取锁前为 false、prepare 在锁内失败」时会 enable 一个没 prepare 的 panel（bot 的时序图）。
- 最小修法（已在 v2）：标志的读/写全部进锁 —— v2 `unprepare()` 先 `:633` 取锁再 `:640` 判、`enable()` `:704` 取锁后 `:706` 判、`disable()` 先 `:754` 取锁再判状态。

### 3.3 `[Low]` `key=f58b4c67b1efb2b2` — commit 说明不准 + `@prepare_failed` kernel-doc 不全 ⇒ **真（两半都真）**

- 断言 A：「`prepared` 恒 false 所以与『没有 prepare 回调』不可区分」**不成立**：上游现态 `drivers/gpu/drm/drm_panel.c:591`（`if (panel->funcs && panel->funcs->prepare)`）为假时**跳过回调但仍** `:596` `panel->prepared = true;`。⇒ 有回调但失败（`prepared=false`）与无回调（`prepared=true`）**是可区分的**；真正的理由是有驱动不 prepare 就 enable：`/tmp/dmn/drivers/gpu/drm/sti/sti_dvo.c:236` `sti_dvo_pre_enable()` → `:268` `drm_panel_enable(dvo->panel);`，而该文件 `grep -c drm_panel_prepare` = **0**。
- 断言 B：v1 的 kernel-doc 只写「enable() will be skipped until prepare() succeeds」（`include/drm/drm_panel.h:286-289`，v1 树），**没写** `unprepare()` 也会清标志（v1 `drm_panel.c:638-639` 确实清）⇒ 文档与代码不符。
- 修法 = 纯文本（commit 正文 + kernel-doc），无代码语义变化；v2 正文已改成 `sti_dvo_pre_enable()` 理由、doc 改成「A later prepare() or unprepare() clears it」。

> **High 面**：本轮未处理 High = **0**。19 条已处理 High 属 e 轮已定性集合（`nt36536-ts` 12、`m3-v4` 6、`haptics-v3` 1），本轮**逐系列条数不变**（§2.2）+ 窗口内**无新机器人信**（§4.4），故不重判；e 轮对其中 2 条的代码判据（`nt36536-ts` 0007 先 `kmalloc`+`memcpy` 再 `spi_write`；`m8-mdss-v5` 5 条属「v5 被 v6 取代」）未被本轮任何新事实推翻。

---

## 4. ④ 新系列 15051099 专项核查（PLAN 要求的单独一节）

### 4.1 身份对账（lore 面 ↔ patchwork 面）

| 项 | 值 | 命令 |
|---|---|---|
| patchwork id | **15051099**，project `DRI Development`，state `new` | `curl -sS --noproxy '*' https://patchwork.kernel.org/api/patches/15051099/` |
| msgid | `<20261203150951.261099-1-xiaqinghuan@mail.ustc.edu.cn>` | 同上 |
| patchwork 评论 | **1 条**，id `27433259`，`2026-12-03T15:33:29`，`sashiko-bot@kernel.org`，msgid `<sashiko-outbox-248117@kernel.org>`，正文自报 3 条 finding（2 Medium + 1 Low） | `curl -sS --noproxy '*' https://patchwork.kernel.org/api/patches/15051099/comments/` |
| lore 面同一封信 | 线程 `20261203150951.261099-1-…@mail.ustc.edu.cn` 的 `t.mbox.gz` 里同一 `Message-ID` | 工具 `net` 面（缓存 `/tmp/botsw-cache-1Yyx`） |
| 本地目录 | **两处**：已发存档 `patches/upstream/drm-panel-failed-state-20261203/`（v1，README 明写「已发」）；备料 `patches/upstream/drm-panel-failed-state-v5-20261204/`（v2，README 明写「**未投递**，`SEND.sh` exit 99」） | `ls -d patches/upstream/drm-panel*` |

**两面 key 一致性（本轮实测，不是推断）**：把 patchwork 评论正文喂给 HEAD 脚本的 `RATE_RE` + `finding_key()`（`bot_mid = sashiko-outbox-248117@kernel.org`）：

```
Medium 50f60164743a4464  'drm/panel: drm_panel_disable() skips disable when'
Medium 49ee5ce8ead06915  'drm/panel: unlocked access and TOCTOU race on prepare_failed'
Low    f58b4c67b1efb2b2  'drm/panel: inaccurate commit rationale and incomplete'
```
⇒ **与 lore 面扫出的 3 个 key 逐字相同**。patchwork 面与 lore 面在这个系列上**不冲突、不重复计数**。

### 4.2 本轮是否覆盖？—— **覆盖了**，而且是 rc=2→3 的唯一原因

```
$ python3 scripts/bot-review-check.py --series patches/upstream/drm-panel-failed-state-20261203 --cache <fresh>
小结：1 个目标，未核 0，机器人结论 3 条（未处理 3：High 0 / Medium 2 / Low 1）
rc=3
$ python3 scripts/bot-review-check.py --series patches/upstream/drm-panel-failed-state-v5-20261204 --cache <fresh>
小结：1 个目标，未核 0，机器人结论 3 条（未处理 3：High 0 / Medium 2 / Low 1）
rc=3
```
两个目录**都能单独核到这 3 条**（58→59 目标里 v5 目录新增，未核 35→34 因为 20261203 转成核到）。机制 = `patch_mids()` 的第 2 类来源（`.md` 里 `<…>` 包裹的 MID）：

```
$ grep -noE '<[0-9]{14}\.[0-9]+-[0-9]+-xiaqinghuan@mail\.ustc\.edu\.cn>' \
    patches/upstream/drm-panel-failed-state-20261203/README.md \
    patches/upstream/drm-panel-failed-state-v5-20261204/README.md
…drm-panel-failed-state-20261203/README.md:13:<20261203150951.261099-1-xiaqinghuan@mail.ustc.edu.cn>
…drm-panel-failed-state-v5-20261204/README.md:3:<20261203150951.261099-1-xiaqinghuan@mail.ustc.edu.cn>
```
（`patch_mids()` 的三类来源见 HEAD 副本 `scripts/bot-review-check.py:142-176`：`logs/sent-*.txt` → `*.md` 的 `<mid>` → `.patch` 前 4000 B 的 `Message-ID:`。）

**e 轮为什么没核到**（对照 e 轮 §5 表格最后一行「`drm-panel-failed-state-20261203`：不发送，`SEND.sh` exit 99」）：当时该 README 写的是**备料期状态**（未投递、无 `<MID>`），且目录里没有 `logs/sent-*` ⇒ 落「取不到任何 MID」。`613a2fb963` 把「已发 / Message-Id / patchwork 15051099」补进 README（README §「投递事实（2026-12-04 台账纠偏）」自述「此前写『未投递』…实发后未同步，2026-12-04 纠正」），工具随即能核到。**不是工具改造，是台账纠偏的副作用。**

### 4.3 分类对不对？—— **对**：`未处理` 是「没进台账」，不是「没判」

- 3 个 key 在 `versions/bot-review-handled.tsv`（111 行）里 **0 命中**（命令见 §2.2），所以工具照 `未处理` 报，语义正确。
- 我们的**判读**是另存的（`reports/panel-core-v4-sashiko-20261204.md`：3 条全判真 + v2 修法 + 四道门），但**判读 ≠ 台账登记**，工具只认 `versions/bot-review-handled.tsv` 的 key 列 ⇒ 保持 rc=3 直至 `--record`。
- 结论：**不需要改工具分类逻辑**；需要的是**登记动作**（出 lane B 边界，见 §6 P1-1）。

### 4.4 窗口内新回信 = 0（3 条是旧信，不是新回帖）

```
（缓存 /tmp/botsw-cache-1Yyx 的 110 个 t.mbox.gz，850 封信，抽出 31 个唯一机器人 Message-ID）
newest bot Date = 2026-12-03 15:33:29+00:00   mid = sashiko-outbox-248117@kernel.org
窗口起点        = 2026-12-03T22:08Z（e 轮收尾 06:08 CST）
```
⇒ 最新机器人信比窗口起点早 **6.6 h**，**窗口内新机器人信 0 条**（机器人唯一 `From` = `sashiko-bot@kernel.org`，lkp/0day/syzbot 0 封）。

### 4.5 若仍落「未核」时的三类机制（供以后比对；本系列**已不适用**）

| 机制 | 触发条件 | 最小复现 | 本系列现状 |
|---|---|---|---|
| 缓存 key 干扰 | `--cache-ttl > 0` 命中旧 mbox，机器人后回帖被吞（假绿） | `--cache <用的是旧缓存> --cache-ttl 3600` 后重跑同系列 | **不适用**：本轮用空缓存 + 默认 `ttl=0`（`--cache $(mktemp -d)`） |
| 无 MID（`patch_mids()` 取不到） | 只有 draft 目录、`logs/` 无 `sent-*`、README 的 MID 没写 `<…>`、`.patch` 是裸 format-patch | `python3 scripts/bot-review-check.py --series <dir>` ⇒ stderr `取不到任何 MID` | **曾经的成因**（e 轮）；`613a2fb963` 补 README 后消失 |
| 不在 `patches/` 下 / 目录无 `*.patch` | 系列没用目录形式落盘，或补丁只在 `out/`、`archive/` | `for d in patches/upstream/*/; do ls "$d"*.patch …; done`（本轮 = 59） | **不适用**：两个目录都在 `patches/upstream/` 且各有 1 枚 `.patch` |

---

## 5. ⑤ 本轮需要动代码的条数 = **0**

**判据（三条同时成立才写 0）**：

1. **未处理 High = 0**（§2.1），没有「现在就必须改」的最高档。
2. **3 条未处理 finding 虽然是真问题，但修法已经作为成品存在**，且落在**基线现态**上可落树：
   ```
   $ git -C /tmp/botsw-f/v2tree apply -v patches/upstream/drm-panel-failed-state-v5-20261204/0001-*.patch
   成功应用补丁 drivers/gpu/drm/drm_panel.c。/ include/drm/drm_panel.h。     # rc=0（基线 = /tmp/dmn @ a5646fb）
   $ grep -n 'prepare_failed\|mutex_lock(&panel->follower_lock)\|if (!panel->enabled)' v2tree/drivers/gpu/drm/drm_panel.c
   591/595（prepare 写）  633（unprepare 先取锁）→ 640-642（清标志，锁内）
   704（enable 先取锁）→ 706-708（判标志，锁内）
   754（disable 先取锁）→ 765（!panel->enabled）→ 770（只在 !prepare_failed 时 warn）→ 772（goto exit）
   ```
   逐条对应：§3.1 → v2 `:765/770/772`（不再跳过已 enable 面板的关断）；§3.2 → v2 `:633/640`、`:704/706`、`:754`（读写全进锁）；§3.3 → v2 正文改 `sti_dvo_pre_enable()` 理由 + doc 加「A later prepare() or unprepare() clears it」（`include/drm/drm_panel.h:285-290`）。
   ⇒ **不需要新写/新改 C**；v2 是 `[PATCH v2]` 重发件，等 `scripts/send-approval.sh --request` → 用户 `--approve`（外发闸，归 L0）。
3. **56 条已处理项没有需要动手的**：逐系列条数与 e 轮相同（§2.2）+ 窗口内零新机器人信（§4.4）⇒ 无新增待办。

**唯一剩下的动作不是改代码，是登记**（3 行台账，出 lane B 边界）：

```
python3 scripts/bot-review-check.py --record 50f60164743a4464 --note "真问题；v2 已改为只在 !enabled 分支抑制警告（v2 drm_panel.c:765-772）"
python3 scripts/bot-review-check.py --record 49ee5ce8ead06915 --note "真问题；v2 把 prepare_failed 读写全移进 follower_lock（v2 :633/640、:704/706、:754）"
python3 scripts/bot-review-check.py --record f58b4c67b1efb2b2 --note "真问题（文本）；v2 正文改用 sti_dvo_pre_enable() 理由 + doc 补 unprepare 清标志"
```
登记后全扫应回到 `rc=2`（§2.1 已用临时台账实证）。

---

## 6. 待 L0 处置（含本轮发现）

| # | 级别 | 事项 | 证据（可直接复跑） | 最小动作 |
|---|---|---|---|---|
| P1-1 | **P1** | 全扫由 rc=2 翻 **rc=3**：15051099 的 3 条 sashiko 意见未进台账。**任何「rc=2 是常态」的旧口径在本轮之后会误读成假红** | §2.1 排除法（登记后 rc=2）；§2.2 key 命中 0 | 3 条 `--record`（§5 命令）——写入 `versions/bot-review-handled.tsv`，**出 lane B 边界**，归 L0 |
| P1-2 | **P1** | e 轮 §6「rc=2 = 诚实非绿」的结论已过期，若被后续轮次照抄会掩盖真红 | §2.1 | 在 `TASKS/NEXT.md` 或索引里更新口径：**先看「未处理」数，再看 rc**（rc 语义表见 §2.1） |
| P2-1 | P2 | **v5 备料目录「核到」是名义上的**：它的 MID 来自 README:3 引用的 **v1** MID（`20261203150951…`），v2 一旦真发会生成**新 MID**；届时若 README 不更新，v2 的机器人回帖会再次落「未核」（工具不会报错，只是少看一个线程） | `grep -n '<[0-9]\{14\}\..*@mail.ustc.edu.cn>' patches/upstream/drm-panel-failed-state-v5-20261204/README.md` ⇒ 只有 v1 MID | 在 v5 README「状态」段加一行：**v2 发出后必须把新 cover MID 写进本 README 再重扫**（或发送时把 `logs/sent-*.txt` 落进目录） |
| P2-2 | P2 | `net_get()` 把「空 body / curl rc=0」误报成 `fetch failed rc=0`（`m-gic-its-claim-20261024` 本轮仍命中，与 e 轮同一条未修） | `grep -n '取不到线程' /tmp/botsw-f/scan.stderr` | 一行改 `raise RuntimeError("empty body (curl rc=0)" …)`；**与 lane D 同文件，建议并入 D** |
| P2-3 | P2 | 34 个未核里 33 个是「取不到 MID」（含 20+ 个**从未投递**的 draft 目录）⇒ rc 结构性不可能到 0 | `grep -c '取不到任何 MID' …`（66/2=33） | 可选：显式读 `SEND.sh` 的 `exit 99` / README「未投递」做**标注式跳过**。不做也不算错（当前 rc 是诚实的） |
| P2-4 | P2 | v2 的一处残留状态（**不是本轮必须改**）：先 enable 成功、随后 prepare 失败的驱动（anx6345 序）在 `disable()` 后 `prepare_failed` 仍为 true（`enabled=false`）；下次 `enable()` 若不再 prepare 会被跳过一次 | v2 `drm_panel.c:754-772` 不清标志；`analogix-anx6345.c:578`（disable）随后 `:581` `poweroff()` → `:327` `drm_panel_unprepare()` **会**清 ⇒ 实际自愈 | 不改；若维护者问，答复口径 =「`unprepare()` 清，anx6345 的 disable 路径必经 unprepare」 |

**未处理/未核计数（本轮准数）**：目标 **59**、核到 **25**、未核 **34**、机器人结论 **59**（19H/23M/17L）、未处理 **3**（0H/2M/1L）、rc **3**。

---

## 7. 边界声明（复核用）

- 只读 + 单文件写：`reports/bot-review-sweep-20261204-b.md`（本文件）。
- **越界件 = 空**：`git status --porcelain` 里与本 lane 相关的只有本报告（`scripts/bot-review-check.py` 的 `M` 属 **lane D**，`versions/send-approvals.tsv` 与 `reports/artifacts/send-preflight/*` 属 **L0**，均非本 lane 产出）。
- 未改 `patches/upstream/**`（对 v1/v2 只做 `git apply` 到 `/tmp/botsw-f/{v1tree,v2tree}` 的**独立临时仓**，未触碰 `/tmp/dmn` 与仓内树）、未改 `TASKS/**`、未改 `versions/**`、未 `--record`/未 `--mark-done`。
- 网络面 = 只读 GET：lore `t.mbox.gz` 111 次 + patchwork `api/patches/15051099/{,/comments/}` 2 次（无任何 POST/PUT、无登录态）。
- 未连设备（无 `ssh root@192.168.7.1`、无 `adb`）、未跑 `scripts/vk-identity.py`。
- gate 复查：`bash .pi/plans/2026-12-04-第七轮-派发/gate.sh --lane b` ⇒ rc=0。
