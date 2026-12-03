# 机器人评审全扫（2026-12-03）—— `scripts/bot-review-check.py` 全系列读数 + 判真伪

> 触发 = 用户 2026-12-02 起「每轮必做」项（`TASKS/UPSTREAM.md` D10 常设 lane）。
> 本轮**只读**：未改 `patches/**`、未 `--record`/`--mark-done`、未回任何机器人、未 commit/push、未上机。
> 判定口径 = `reports/mdss-v6-bot-triage-20261203.md`（逐条断言要在 pristine 上游树取证）。
> 取证环境：`patches/upstream` 现态；lore `t.mbox.gz`（`PITFALLS #814`）；工具源码 `scripts/bot-review-check.py`。

---

## 0. 结论摘要

| 项 | 读数 |
|---|---|
| 工具自测 `--selftest` | **22/22 PASS**（rc=0） |
| 官方全扫 `--series-dir patches/upstream` | **rc=3**，`数据来源：net=109`，57 个目标，34 未核，57 条机器人结论（未处理 **1**：High 0 / Medium 0 / Low 0） |
| 那 1 条「未处理」 | `[-] dwc3-v17-20261130` = sashiko「**found no issues**」回帖（无评级行）⇒ **工具假红**（已知缺陷，见 §3），**非真缺陷** |
| 真正未处理 [High]/[Medium]（官方扫描内） | **0 条** |
| 覆盖缺口里手工补核出的旧条目 | `wl2868c` 线程 11 条（2H/5M/4L）+ `m3-dwc3-v7` v8 线程 3 Medium + 2 无评级 ⇒ 全部是 **10–11 月旧稿、被后续版本取代**，判「已过期」（见 §4） |
| 净结论 | **本轮无新增、需立即改代码的机器人缺陷**；rc=3 全由 dwc3-v17 的 no-issues 假红造成 |

---

## 1. 工具可信度自测（`--selftest`）

```
$ python3 scripts/bot-review-check.py --selftest
[selftest] 22/22 PASS
rc=0
```

覆盖到的变异点（源码 `selftest()`，行 340–500）：mbox 切分、`is_bot`（含人类阴性）、评级正则、
Anubis 挑战页（非 gzip ⇒ 报「取不到」而非「没有回复」）、**变异1 短路**（首系列无 MID 不吞后续）、
**变异2 缓存不失效**（默认 `cache_ttl=0` 必重取 + `--cache-ttl` 复用时打 age）、
**变异3 去重/评级解析改坏即红**、**变异4 同一封机器人信在多线程共 1 个 key、登记即全清 + 旧口径 key 兼容**、
**变异5 跨版本同措辞不互相吞**（2026-12-03 `--series-dir` 漏 mdss-v6 的直接成因修复已锁死）。
⇒ 工具本身**可信**，§3/§4 的问题都是「覆盖规则」而非「解析正确性」。

---

## 2. 全扫读数（官方 `--series-dir` 原始输出）

```
$ python3 scripts/bot-review-check.py --series-dir patches/upstream \
    --done-ledger versions/bot-review-handled.tsv --cache /tmp/brsweep-cache
数据来源：net=109
小结：57 个目标，未核 34，机器人结论 57 条（未处理 1：High 0 / Medium 0 / Low 0）
rc=3
```
（耗时 ~2 min；cache 命中 0，全走网络。）

> 说明：工具**不输出逐系列 rc**，只有整趟一个 rc。下表「rc」列按 `rc_for()` 语义给出该系列若单跑会得到的码
> （有未处理 High=1 / 有未处理 Med·Low=3 / 全 handled=0 / 未核=2）。

### 2.1 扫出机器人结论的 11 个系列

| 系列 | 条数 | 级别分布 | 未处理 | 等效 rc | 判定 |
|---|---|---|---|---|---|
| `nt36536-ts-20261201` | 23 | 12H / 8M / 3L | 0 | 0 | 全部台账已处理（v2–v5 修，见台账） |
| `m3-v4-20261026` | 12 | 6H / 6M | 0 | 0 | 历史清账（`bot-review-backlog-triage-20261202.md`） |
| `m8-mdss-v5-20261114` | 6 | 2M / 4L | 0 | 0 | 已过期/修（同上 §1.4） |
| `board-dts-single-20261113-sent-20261117` | 4 | 3M / 1L | 0 | 0 | 3M=已修/已过期（同上 §1.3）；1L=**成立**、drop-in 备料已出（`board-dts-pending-20261202`），台账已登记 |
| `sm8750-adsp-nonsecure-20261107` | 3 | 3L | 0 | 0 | 历史清账 |
| `haptics-v3-20261118` | 2 | 1H / 1L | 0 | 0 | 已修（v4 实投） |
| `m8-mdss-v6-20261202` | 2 | 1M / 1L | 0 | 0 | 已登记（`mdss-v6-bot-triage-20261203.md`） |
| `novatek-nt36536-panel-v2-20261201` | 2 | 2L | 0 | 0 | 已修（v3 40Hz 前移 + `Fixes`） |
| `aw88461-20261201-v3` | 1 | 1M | 0 | 0 | 已修（v3 `aw88461_down()`） |
| `sm8750-tnoc-periphid-20261127` | 1 | 1L | 0 | 0 | 已过期（台账旧口径 key 命中） |
| **`dwc3-v17-20261130`** | **1** | **`-`（无评级）** | **1** | **3** | **假红：sashiko no-issues 回帖（§3）** |

### 2.2 扫过但机器人 0 回复的近期在飞系列（46 个中的关键项，全 handled 面=0）

`battmgr-sdp-20261129-v17`、`coresight-moduletable-20261127`、`nt36536-ts-20261201-v5-20261202`、
`novatek-nt36536-panel-v3-20261202`、`m6-dsi-phy-v3-20261126`、`sm8250-widgets-20261202`、
`dpu-gamma-lut-v2-20261113-sent-20261117`、`m6-dsi-pll-v2-20261113-sent-20261117`、`m1-2026-10-14`、
`aw86927-v4-prep-20261124`、`v4l2-compliance-iris-20261127` 等 —— 线程取到、无机器人回帖。

### 2.3 未核 34 个（`scan()` 逐条已在 stderr 点名，不报 0）

- **A. 从未投出 / 无 MID 可核（预期内）**：`m3-3/m3-4/m3-6-2026-10-13`、`m3v5-fix-20261030`、`m6-b5-v2-20261102`、
  `m4-camss-series-20261029-v3`、`m4-camss-v2-20261031`、`m2-2026-10-13`、`m3-1-v5-dt-resend-20261102`、
  `phoc-im-keyboard-grab-2026-10-18`、`wayland-navigation-intent-20261129`（phoc/GitLab 面）、`elden-dts-v12-20261201`（README 首行「未投递」）、
  `kbuild-dtbinst-20261129`（SENT.md「未投」）、`board-dts-conformance-20261201`（draft）、
  `charger-icl-20261125`、`dispcc-reset-v2-20261113`、`kaanapali-tnoc-periphid-20261127`（撤回重复件）、
  `camss-csiphy-24-v2-20261117`、`camss-drop-contiguous-20261113`、`camss-icc-20261031`、`ath12k-bdf-20261201`、
  `board-dts-pending-20261202`（drop-in 备料）、`iris-rc5-20261130`（README 明「未真发」）、
  `sm8750-battmgr-silent-success-20261202`、`sm8750-eas-capacity-20261202`（draft）。
- **B. ⚠ 真投过但工具取不到 MID（覆盖缺口 → 手工补核，§4）**：`dsi-phy-muxes-v2-20261116`、`pstore-ram-initrd-overlap-20261116`、
  `m1-pas-dtbfw-20261027`、`m2-a2-linuxnext-20261027`、`m4-camss-fixes-20261029`、`q28-dispcc-v2-20261029`、
  `m-gic-its-claim-20261024`、`m3-dwc3-v7-20261106`、`wl2868c-driver-20261028`。

---

## 3. 唯一「未处理」项 → **误报（工具假红）**：`[-] dwc3-v17-20261130`

**原文取证**（lore 线程 `20261130012603.189458-1-…` 的 `t.mbox.gz`，机器人信 `sashiko-outbox-240210@kernel.org`）：

```
$ zcat <cache>/<sha>.mbox.gz | tail -25
From: sashiko-bot@kernel.org
Message-ID: <sashiko-outbox-240210@kernel.org>
Date: Mon, 30 Nov 2026 01:35:30 +0000          # v17 投出（11-30T01:26Z）后 ~9 min
...
Sashiko has reviewed this 3-patch series and found no issues.
```

- 该信**无** `- [High]/[Medium]/[Low]` 行 ⇒ `analyse()` 记为 `level="-"`、`key=None`、`handled=False`（行 205–216），
  于是 `rc_for()` 把它当未处理 ⇒ **rc=3**。
- 这正是 `mdss-v6-bot-triage-20261203.md` §6 已登记的「相邻缺陷（未修）」：sashiko 的 no-issues 回帖一律记未处理，
  全扫**永远 rc=3**。**判定：误报，非缺陷**；dwc3-v17 实为 sashiko 判「无问题」。
- 反向证据：同一 sm8750/dwc3 家族在 v14–v16 的 sashiko 评级均已修（台账 `m3-v4` 组），v17 内容与 v16 diff 逐字节同（`TASKS/UPSTREAM.md` §7 M3 行），无新面可被指出。

---

## 4. 覆盖缺口：工具看不到的已投系列（手工 `--mid` 补核）

`patch_mids()` 只认三处（行 143–170）：① `logs/sent-*.txt`；② `*.md` 里 `<14位.…-N-xiaqinghuan@…>`（带尖括号）；③ `.patch` 前 4000 字节的 `Message-ID:` 头。下列**真投过**的系列因文件名/格式不合规则被判「无 MID」：

| 系列 | 工具为何漏 | 真实 MID | 手工补核结果 |
|---|---|---|---|
| `dsi-phy-muxes-v2-20261116` | log 名 `40-sent.txt`（非 `sent-*`） | `20261116145020.54586-1`、`20261116150334.78710-1` | **0 机器人回帖** ✅ |
| `pstore-ram-initrd-overlap-20261116` | `logs/40-sent.txt` | `20261116040049.434247-1` | **0 机器人回帖** ✅ |
| `m1-pas-dtbfw-20261027` | SENT.md MID 无 `<>` | `20261027132944.242550-1` | **0** ✅ |
| `m2-a2-linuxnext-20261027` | SENT.md MID 无 `<>` | `20261027132949.242685-1` | **0** ✅ |
| `m4-camss-fixes-20261029` | SENT.md MID 无 `<>` | `20261029123107.28705-1` | **0** ✅ |
| `q28-dispcc-v2-20261029` | SENT.md MID 无 `<>` | `20261029123238.29877-1` | **0** ✅ |
| `m-gic-its-claim-20261024` | README 引了**错的** MID（404） | 真 `20261024075856.835932-1` | **0** ✅（404 的是 `…073343.795643-1`，非发信 MID） |
| **`m3-dwc3-v7-20261106`** | 用 404 的旧 MID | v8 真 `20261106114208/114252.988…` | **2 无评级 + 3 [Medium]（wl2868c）** ⚠ |
| **`wl2868c-driver-20261028`** | 目录无 SENT/logs，cover 正文引 MID 无 `Message-ID:` 头 | 引用线程 `20261028120442.99375-1`（= wl2868c binding-only v2） | **11 条：2 High / 5 Medium / 4 Low** ⚠ |

### 4.1 `20261028120442.99375-1` 线程（2 High / 5 Medium / 4 Low）—— 判「已过期/被取代」

- 该 MID = **wl2868c binding-only v2**（`[PATCH v2] regulator: dt-bindings: willsemi,wl2868c`，2026-10-28）。
  其 `t.mbox.gz` 同线程还包含随后 `[PATCH v3 0/3]`（2026-10-31）的板 DTS + CCI 段，故抓出 11 条。
- 条目主题 = **board-DTS-v2 草稿**（`sm8750.dtsi` 加 CCI 节点 `b3f712e6`、`[High] wrong GPIOs in cci1_1_default/sleep`、
  `[High] i2c10 enabled with qupv3_2 disabled`、camera compatible/endpoint 未文档化等）。
- **反向证据（为何不是当前待办）**：现役在飞的 elden 板文件 = `elden-dts-v10` 的 **136 行骨架**，
  `archive/topics/patches-upstream/elden-dts-v10-20261126/v10-0002-…` 与 `board-dts-single-20261113-sent-20261117/0001-…`
  里 **`grep` 不到 `cci@ac7b000` / `cci1_1_default`**（`grep -rln 'cci1_1_default\|cci@ac7b000' …` 0 命中）⇒
  该 CCI-dtsi 补丁**已被后续代次删除**，11 条对应的代码面在在飞系列中不存在。
- 台账 `bot-review-backlog-triage-20261202.md` §C 已把 `wl2868c-driver-20261028`（「被 v2…v12 取代」）登记为「无 MID 可核」，
  但**该判定不严**：其引用线程确在 lore 且带 11 条机器人评审。⇒ 建议父代理把这 11 条按「已过期」补入台账（见 §5）。

### 4.2 `m3-dwc3-v7` v8 线程（3 Medium）—— 判「已过期（wl2868c 驱动已进树）」

- 3 条 = `regulator: wl2868c: preset LDOs enabled by wl2868c_probe()`、`reset released before enabling vsys`、
  `vin7-supply not enabled for I2C`（`sashiko-outbox-205554@kernel.org`，2026-11-06）。
- **反向证据**：wl2868c 驱动/binding **已在 linux-next**（`bot-review-backlog-triage-20261202.md` 第 64 行：
  binding `84e67d2ee13f` 在 `regulator.git for-7.5`、驱动在树）⇒ 该 v?-驱动稿已被上游取件，3 条 moot。

### 4.3 另外：66 个「无 `.patch`」目录被 `--series-dir` **静默跳过**（既不算目标也不算未核）

工具枚举（行 579–581）只收「含 `.patch` 的目录」。123 个目录里 57 个含 `.patch`，**66 个被静默略过**，
其中多为 README-only 历史指针（`dwc3-v9…v16`、`elden-dts-v8/v9/v10/v11`、`wl2868c-v2/v4/v5/v7/v9/v10/v11`、
`aw86927`*、`m3-v2/v3`、`m4-camss-series-20261027/28` 等）。
这些系列的**在飞最新代次另有含 `.patch` 的目录覆盖**（如 `dwc3-v17`），故不构成漏报；但 `wl2868c-v10/v11` 等
只留 README 指针、其 send 记录不在本树 ⇒ 若上游对其有回帖，本工具完全看不到（本轮已用 §4 的 `wl2868c-driver` 线程代偿）。

---

## 5. 待父代理处置清单（本 agent 未改动、未登记、未回复）

| # | 事项 | 证据锚点 | 建议（小改动） |
|---|---|---|---|
| **P1** | 修工具 `analyse()`：sashiko「found no issues」回帖（无评级行）应记 `handled=True`（或 `level="none"`），否则全扫永远 rc=3 假红 | §3；对应 `mdss-v6-bot-triage-20261203.md` §6 已知未修 | 在 `analyse()` 行 205「if not rates」分支里，若正文含 `found no issues` ⇒ 不 append（或 append 后 `handled=True`）；补一条 selftest |
| **P2** | `patch_mids()` 扩取值面：① `logs/*sent*`（不只 `sent-` 前缀，兼容 `40-sent.txt`）；② `*.md` 放宽 MID 正则允许无尖括号；③ 覆盖 `SENT.md` 实际发信 MID；④ `*.patch` 扫 cover-letter 全文而非仅前 4000 字节 | §4 表 9 个系列全部因此漏扫 | 只改 `patch_mids()` 三个分支，保留"无 MID ⇒ 未核"语义；selftest 加 `40-sent.txt` / 无尖括号夹具 |
| **P2** | `m-gic-its-claim` 的 README 引用 MID 是错的（404），应改记真发信 MID `20261024075856.835932-1` | §4 表 | 改 README 一行（不改 patches 内容） |
| **P2** | 台账补登：§4.1 的 11 条 + §4.2 的 3 条（若父代理认同「已过期」判定）→ 按 5 列写 `versions/bot-review-handled.tsv`，key 用本报告给出的 `bot-mid` 口径 | §4.1/§4.2 各 key | 仅登记，不动代码；本轮按指令**留待父代理裁定** |
| **P3** | `lambda` 若日后重投 CCI-dtsi 补丁，§4.1 的 2 条 [High]（`cci1_1_default/sleep` GPIO 编号、`i2c10/qupv3_2` 使能矛盾）需按 vendor DTS 重新取证 | §4.1 | 潜在备忘，当前在飞系列无该面 |

---

## 6. 复现命令（父代理可直接跑）

```
# 自测
python3 scripts/bot-review-check.py --selftest

# 官方全扫（约 2 min）
python3 scripts/bot-review-check.py --series-dir patches/upstream \
    --done-ledger versions/bot-review-handled.tsv --cache /tmp/brsweep-cache

# 覆盖缺口补核（示例：wl2868c 线程 11 条）
python3 scripts/bot-review-check.py --mid 20261028120442.99375-1-xiaqinghuan@mail.ustc.edu.cn --cache /tmp/brsweep-cache

# 取证：dwc3-v17 no-issues（假红）
f=$(python3 -c "import hashlib;print(hashlib.sha256(b'20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn').hexdigest()[:24])")
zcat /tmp/brsweep-cache/$f.mbox.gz | grep -n "found no issues"
```

---

## 7. 本轮边界（如实）

- 未改 `patches/**`、未 `--record`/`--mark-done`、未回机器人、未 commit/push、未上机/写设备。
- §4 的覆盖缺口判定基于 `patch_mids()` 源码 + 手工 `--mid` 补核，非工具本身输出。
- 两个 404 MID（`20261024073343.795643-1`、`20261106112802.963762-1`）在 lore 确为 404（`curl -w http=%{http_code}`=404），
  已改用真发信 MID 复核，无「取不到就当没有」的假绿。
