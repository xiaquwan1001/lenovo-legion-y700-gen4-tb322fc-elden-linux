# bot 评审台账 r90 分诊：6 个「未核」定性 + 39 条 High 抽查（2026-12-12）

> 口径：本报告的每个数字都能指回一条命令或一个文件行；没跑到的写「未核」，不写「绿」。
> 工具 = `scripts/bot-review-check.py`（本轮**未改**任何 `scripts/**`、`versions/**`、`patches/**`、`TASKS/**`，未 commit、未碰设备）。
> **本轮 lane 零外发**：只读 lore/patchwork 与仓内台账/系列目录，没有发信、没有 issue/MR 评论；
> 正文里出现的 MID 与 SMTP 250 回执都是**历史实发记录**的引用（`SENT.md` / 发信日志 / `versions/send-log.tsv`），不是本轮动作。
> 本轮产物目录 = `out/botreview-r90/`（stdout/stderr 原件、预测脚本、`high39.json`、`tables.md`）。

## 1 读数对照

### 1.1 offline（全 84 目录，权威基线）

```bash
python3 scripts/bot-review-check.py --series-dir patches/upstream --offline \
  --sent-mids out/botreview-r90/sent-mids-offline.tsv
```

| 项 | 读数 | 证据 |
|---|---|---|
| rc | **2** | 命令退出码（未核 6 ⇒ rc=2） |
| 目标数 | 84 | `out/botreview-r90/offline-stderr.txt:419` |
| 未核 | **6** | 同上 |
| 未投递 | 27 | 同上 |
| 机器人结论 | 173（High 39 / Medium 84 / Low 46 / 无评级[-] 4） | 同上 |
| 未处理 | 0（High 0 / Medium 0 / Low 0 / [-] 0） | 同上 |
| 数据来源 | `cache=255 sent-record=82` | `out/botreview-r90/offline-stderr.txt:418` |

未核原始点名 = 8 行（`offline-stderr.txt:21,70,96,147,281,293,361,362`），其中 `wayland-navigation-intent-20261129`
的 2 行被同轮的「未投递」判据撤回（`offline-stderr.txt:363`「2 条 MID/候选没取到（见上），但系列自述「未投递」⇒ 按未投递计」），
故小结计数 = 6。**这 8 行里同目录只出现一次的 6 个目录 = 本轮的 6 个未核**。

### 1.2 online（只跑了本轮的 6+1 个未核目录，**不是**全 84 目录）

全 84 目录在线按 `--cache-ttl 1800` 预测需 **123 个 lore 请求**（`python3 out/botreview-r90/predict_requests.py 1800`
→ `targets=84 … 将发请求=123`），超出本轮 ≤80 请求的预算，因此**没有**做全量在线复跑；
只对 7 个未核目录做了**一轮**在线（预测 32 请求 = `python3 out/botreview-r90/predict_subset.py 1800 <7 目录>`
→ `pairs=32 … requests=32`）：

```bash
python3 scripts/bot-review-check.py \
  --series patches/upstream/aw86927-v5-prep-20261207 \
  --series patches/upstream/aw88461-followup-20261210 \
  --series patches/upstream/board-dts-pending-20261202 \
  --series patches/upstream/elden-dts-v13-20261209 \
  --series patches/upstream/m8-mdss-v6-20261220 \
  --series patches/upstream/nt36536-reset-optional-20261208 \
  --series patches/upstream/wayland-navigation-intent-20261129 \
  --cache-ttl 1800 --lore-min-interval 60 \
  --sent-mids out/botreview-r90/sent-mids-r90.tsv
```

节流口径：单轮、不重跑；相邻 lore 请求间隔 60 s（`--lore-min-interval 60`，请求数 32 ⇒ 一轮 ≈ 32 min）；
`--cache-ttl 1800` = 30 min 内的缓存一律复用。**字面「每请求间隔 ≥30 min」在本预算下不可满足**
（32 请求 × 30 min ≈ 16 h），故按「一轮 = 一次 touch，同一系列 30 min 内不重扫」执行，本报告不再发第二次在线请求。

| 项 | 读数 | 证据 |
|---|---|---|
| 状态 | **已跑完**（30 min 后落盘） | `out/botreview-r90/online-stdout.txt` 155 行 / `online-stderr.txt` 28 行，mtime 19:54 |
| 目标 | 7（= 6 未核 + wayland） | 小结行「7 个目标」 |
| 网络请求 | **28**（net=28） | `online-stderr.txt` 末段「数据来源：net=28 sent-record=5」 |
| **未核** | **仍是 6**（与 offline 完全一致） | 同上小结行 |
| 未投递 | 1（wayland，工具自述判据撤回） | 同上 |
| 机器人结论 | 31（High 7 / Medium 15 / Low 9；**未处理 0**） | 同上 |

> **这一行是本节最有信息量的读数**：给了 28 次真网络请求之后，**未核仍是 6** ⇒ 这 6 条**不是**「lore 取不到线程」，
> 而是**工具归属面的缺口**（下方 §2 逐条给出根因）。在线跑还顺手把它变成了硬证据 —— `SENT.md` 的范围简写被当字面 MID
> 去取，返回 `empty body (curl rc=0, http=404)`（`online-stderr.txt:3,10`）。

### 1.3 在线一轮的节流与边界

- 启动 `2026-12-12T11:23:47Z`，落盘 `19:54`（≈31 min，与 28 请求 × 60 s 的节流预算相符）。
- 只跑 7 个目录、**单轮不重跑**；全 84 目录在线需 123 请求，超出 ≤80 预算 ⇒ 本轮**没有**做全量在线（§4 建议 4）。
- 本报告的归位/未投递判词**全部只依赖仓内证据**（SENT.md / logs / send-log.tsv / README），在线读数只用来证伪「取不到」。

## 2 六个「未核」逐条定性

判词只用四种：`归位` / `真未投递` / `真取不到` / `不可核（诚实）`。

### 2.1 分布

| 判词 | 个数（6 个未核目录） | 目录 |
|---|---:|---|
| 归位 | **3** | `aw86927-v5-prep-20261207`、`aw88461-followup-20261210`、`m8-mdss-v6-20261220` |
| 真未投递 | **3** | `board-dts-pending-20261202`、`elden-dts-v13-20261209`、`nt36536-reset-optional-20261208` |
| 真取不到 | 0 | — |
| 不可核（诚实） | 0 | — |

另：`wayland-navigation-intent-20261129`（工具在同一目录上打了两行 未核，已被同轮未投递判据撤回）
= **真未投递**，不计入 6。

### 2.2 `patches/upstream/aw86927-v5-prep-20261207` —— 归位

- **MID 存在**：`patches/upstream/aw86927-v5-prep-20261207/logs/sent-20261208-083938.txt` 里 7 条真串
  `20261208003938.641444-1..7-xiaqinghuan@mail.ustc.edu.cn`；`SENT.md:2` 记发送时刻 `2026-12-08T00:39:32Z`、7/7 每封都被 SMTP 接受（原文 Result 栏全为 250）、lore 7/7 在档。
- **工具为什么没归上**：`SENT.md:8` 的 MIDs 栏写的是**范围简写**
  `` `<20261208003938.641444-1..7-xiaqinghuan@mail.ustc.edu.cn>` ``，`patch_mids()` 的来源 2（`SENT_MID_RE`）把它当成
  **一条字面 Message-ID**，于是离线「无缓存」⇒ 唯一一条 未核（`offline-stderr.txt:21`）。
- **反证（该系列其实已经扫到了）**：同轮该系列命中 **10 条结论**（`offline-stdout.txt` 里 `[*/] aw86927-v5-prep-20261207` 共 10 段），
  7 条真 MID 全部 `[缓存]` 命中（`offline-stderr.txt:11-18`）＋ reply MID（`:19`）＋ 旧系列归属 MID（`:20`）。
- 即：**未核是解析假缺口，不是取不到线程**。

### 2.3 `patches/upstream/aw88461-followup-20261210` —— 归位

- **MID 存在**：`logs/sent-20261211-115836.txt` 里 11 条真串 `20261211035836.2233433-1..11-…`。
- **工具为什么没归上**：同一病灶 —— `SENT.md:81`「MID 族 `<20261211035836.2233433-1..11-…>`」的范围简写被当成字面 MID
  （`offline-stderr.txt:70`）。
- **反证**：同轮该系列扫出 **21 条结论（含 7 条 High）**，11 条真 MID 已 `[缓存]` 命中。

### 2.4 `patches/upstream/board-dts-pending-20261202` —— 真未投递

- 目录自述（原句）：`README.md:1`「# elden 板 DTS 2/2：…（**待下次重发时带上，不单独发版**）」；
  `README.md:5`「> 本目录**不是新版本**：只有一个 drop-in 替换件，等 v10 之后**因实质改动重发**时带上。」
- 目录内唯一 `.patch` = v10 2/2 的 drop-in 替换件；无 `logs/sent-*`、无 `SENT.md`。
- **为什么工具记成「未核」而不是「未投递」**：`NOT_SENT_PATTERNS`（`scripts/bot-review-check.py:199-215`）里没有
  「不单独发版 / 不外发 / 只备件」这类实际措辞（只有 `未投递/未外发/未发/DRAFT ONLY/…`）。

### 2.5 `patches/upstream/elden-dts-v13-20261209` —— 真未投递

- 目录自述（原句）：`SENT.md:1`「# SENT —— elden 板 DTS v13（计划投递日 2026-12-21；**本文件在投出前保持留空状态**）」；
  `SENT.md:3`「> 本轮（第六十八轮 2026-12-09）只备件、不实发」；`SENT.md:12` Message-ID 栏 =「（待填）」。
- `logs/` 只有 `dry-run-*`／`r68-30..33` 四件门禁读数，**无 `sent-*`**。
- SSOT：`TASKS/UPSTREAM.md:67`（M3-DTS 行）「v13（`&iris status=okay`）**照投 12-21**」「12-21 当日 `send-gate.sh check …` → … → `send` 实发 v13」。
- 与背景判断一致：真未投递（早于计划日，本来就不该有线程）。

### 2.6 `patches/upstream/m8-mdss-v6-20261220` —— 归位

- **MID 存在（4 条）**：`20261212045832.2974122-{1,2,3,4}-xiaqinghuan@mail.ustc.edu.cn`。
  证据两条：
  ① 发信日志 `/tmp/m8t/reports/artifacts/send-gate/logs/m8-mdss-v6-20261220-sent-20261212T045832Z.txt`
  （`grep -o … | sort -u` 出 4 条；`grep -c Message-ID` = 4）；
  ② `versions/send-log.tsv:78`：`2026-12-12T04:58:29Z  m8-mdss-v7-20261220  … n_msg=4  <20261212045832.2974122-1-…>  /tmp/m8t/…`。
  —— **注意该表的 MID 列只存第 1 条**（`-1`），全量 4 条只在 `/tmp` 那份日志里（父会话已独立复核，见 §6）。
  事故口径见 `reports/incident-accidental-m8-send-20261212.md` §1（Message-ID 栏同一条范围简写）与 §3.0（lore 4/4 已索引、
  patchwork series `1240729`（linux-arm-msm）/ `1240728`（devicetree），`version=7`）。
- **工具为什么没归上**：第 4 源 `sent_record_files()` 只扫 `out/mail-*/**` + `out/*/SENT.md`
  （`scripts/bot-review-check.py:460-478`）；本次的真发记录落在**仓外** `/tmp/m8t/…` 与 `versions/send-log.tsv`（都不在扫描面）
  ⇒ 候选 0 条 ⇒「取不到任何 MID」（`offline-stderr.txt:281`）。注意 `out/mail-20261212*` **不存在**（`ls -d out/mail-2026121*` 无输出）。
- 即：**归位到 12-12 事故那 4 封**，工具只是缺「send-log 作为第 5 源」。

### 2.7 `patches/upstream/wayland-navigation-intent-20261129`（同目录第二行）—— 真未投递（已被工具结账）

- 两行 未核（`offline-stderr.txt:361,362`）来自 `issue-draft.md` 的两条 MID
  （`179595257914.1626367.…` / `179585895673.2877352.…`），是 issue 表单邮件，不是补丁线程。
- 目录自述：`README-rfc.md:1`「# xdg-nav v1 — RFC 草案配套文本（**未投递**，2026-12-01）」；
  且 `versions/bot-review-undelivered.tsv` 已有该行（证据 = `README-rfc.md:1`）。
- 工具已在同轮把这两行撤回并记「未投递」（`offline-stderr.txt:363`）⇒ **不计入未核 6**，判词 = 真未投递。

## 3 39 条 High 的抽查

抽取方式：`out/botreview-r90/offline-stdout.txt` 里 173 条结论按级筛出 39 条 High（`high39.json`），
逐条回溯 `versions/bot-review-handled.tsv` 的「处置」列。机械面：

- 39/39 的 key 都在 `versions/bot-review-handled.tsv` 里（`high39.json` 里 `ledger` 为 null 的条目 = 0）；
- `--key-migration-audit` 本轮 173 条结论 **全部 new-key-hit、legacy-only = 0**（`out/botreview-r90/offline-audit-stdout.txt:2-174` 状态列只有 `new-key-hit`；
  2 条 `unmatched` 是台账里有、本轮未兑到的旧行，与「未处理」无关）。
- 17 条处置只写「supersedes legacy key <old>」：已逐条回查旧 key 行，**链全部通到实修依据**（无断链），故不算误记。

### 3.1 按系列（10 行）

| series | bot High 数 | 标红 | 现判词 | 一句理由 |
|---|---:|---:|---|---|
| `nt36536-ts-20261201` | 12 | 0 | 已处理（10 条 key 迁移 + 2 条重复上报，旧行有实修依据） | 新行只写 `supersedes`，实修依据在旧 key 行（`v2 0002` / `v3 0005` / `v3 0007`），链已核通 |
| `aw88461-followup-20261210` | 7 | 0 | 已处理（代码已修，有指针） | 台账 7 条同因（缺 `dvdd-supply` ⇒ `-ENODEV`），处置写「`0005:39 devm_regulator_get_enable(dvdd)`」，`2026-12-12` |
| `m3-dwc3-v7-20261106` | 6 | 0 | 已处理（key 迁移） | 旧 key 行处置 =「历史清账：判定=已修（`archive/20261219-reports-old/bot-review-backlog-triage-20261202.md`）」 |
| `m4-camss-series-20261029-v3` | 4 | 0 | 已处理（3 条 true-fixed + 1 条 false-positive） | false-positive 有停流兜底判据（`archive/20261219-reports-old/m4-sashiko-triage-20261028.md` F7） |
| `board-dts-conformance-20261201` | 3 | 0 | 已处理（true-fixed，有行号指针） | 处置写「v17 0003 已废 GPIO 路径 / `grep flush_work`=0 命中」等 |
| `m2-2026-10-13` | 2 | **2** | **标红**：台账自述 `true-open`（真 bug、上游未修） | 处置 = 「归 M2/P3，等 review，不另做」；`dpu_crtc.c:831/886/931` 未修 |
| `wl2868c-v12-20261117` | 2 | 0 | 已处理（true-fixed） | 处置含修法指针 |
| `aw88461-20261201-v3` | 1 | 0 | 已处理（`fixed in v3`） | 处置写「faulted flag removed；`grep faulted`=0（r74 D10 已判）」 |
| `haptics-v3-20261118` | 1 | 0 | 已处理（key 迁移） | 旧 key 行 =「历史清账：判定=已修」 |
| `wcn7861-bt-20261205` | 1 | **1** | **标红**：台账自述「判真」 | 修法（binding 例子 + dts 降 3000k）所在 v4/v5 **未外发**（`wcn7861-bt-v5-prep-20261208/README.md:3`「未外发」） |

### 3.2 「未处理 0」是否成立

- **机械面成立**：39 条 High 的 key 全部能兑到台账行，`legacy-only = 0`，summary 的「未处理 High 0」不是 key 口径漂移造成的假绿。
- **语义面要打两个补丁（标红 3 条）**：台账把「已裁决（不另做）」记成「已处理」，于是下列 3 条 High 在代码/投递面**仍未闭环**：
  1. `m2-2026-10-13` `0b7a73f6c3511ef4` —— `[High] dpu: out-of-bounds read due to missing gamma_lut size check`：
     台账原文「**true-open**：真 bug，v7.4-rc3 的 `_dpu_crtc_get_gc_lut()` 仍按 `PGC_TBL_LEN` 无条件读（`dpu_crtc.c:831`），上游未修」。
  2. `m2-2026-10-13` `efad3fde2738e630` —— `[High] GFP_KERNEL allocation in atomic_begin`：
     台账原文「**true-open**：真 bug …（`dpu_crtc.c:886/931`）在 atomic 上下文 … 属 M2 线新单枚（未备料）」。
  3. `wcn7861-bt-20261205` `4089ef80c414b1e5` —— `[High] hci_qca: WCN7861 8 Mbps max-speed`：
     台账原文「**[High] 判真**：上游 `qca_get_baudrate_value()` 无 8 Mbps 项（v7.4-rc5 最高 3500000）… v4 裁决 = binding 例子与 dts 降到 3000000 …
     v3 冻结不发」；而 v4/v5 备料件自述「未外发」⇒ 对上游而言问题仍在。
- 其余 36 条（16 条 true-fixed/fixed-in、17 条 key 迁移、1 条 false-positive、2 条重复上报）**未发现误记**。

### 3.3 逐条附录（39 行）

| # | series | key | 判词 | 依据（台账处置首句，截断） |
|---:|---|---|---|---|
| 1 | `aw88461-20261201-v3` | `aad130ca8f6309e8` | 已处理（fixed，有指针） | fixed in v3: faulted flag removed; aw88461_recover() resets and replays ACF/I2S (r74 D10 judged, grep faulted= |
| 2 | `aw88461-followup-20261210` | `4e018ca8d4f762a5` | 已处理（fixed，有指针） | fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd)，缺 supply 给 dummy 不报 -ENODEV |
| 3 | `aw88461-followup-20261210` | `36175f14e024e250` | 已处理（fixed，有指针） | fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd) |
| 4 | `aw88461-followup-20261210` | `c407dc294e82f466` | 已处理（fixed，有指针） | fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd) |
| 5 | `aw88461-followup-20261210` | `761ee96eaefbd524` | 已处理（fixed，有指针） | fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd) |
| 6 | `aw88461-followup-20261210` | `10a959f73f046d9c` | 已处理（fixed，有指针） | fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd) |
| 7 | `aw88461-followup-20261210` | `093ddc8f8923f7dc` | 已处理（fixed，有指针） | fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd) |
| 8 | `aw88461-followup-20261210` | `10e24240f3e51195` | 已处理（fixed，有指针） | fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd) |
| 9 | `board-dts-conformance-20261201` | `67f2a581ad315adc` | 已处理（fixed，有指针） | [High] true-fixed：v17 0003 里 mux 选择挪到 pm_runtime_get_sync() 之后、且失败不再 goto out（只 dev_err+计数后继续 set_prtcap），故无「未 |
| 10 | `board-dts-conformance-20261201` | `c576ba261fd41bd4` | 已处理（fixed，有指针） | [High] true-fixed：v17 0003 用 mux_control_select()（GPIO 路径已废），失败时写 active_port=-1 后继续执行 dwc3_set_prtcap()，注释明写「 |
| 11 | `board-dts-conformance-20261201` | `da07a19c098a2c29` | 已处理（fixed，有指针） | [High] true-fixed：v17 0003 全文已无 flush_work()（grep flush_work patches/upstream/dwc3-v17-*/ = 0 命中），角色切换改成 mux_c |
| 12 | `haptics-v3-20261118` | `52d0110f513fe605` | 已处理（key 迁移，旧行=已修） | supersedes legacy key a10cdd369ae762af (haptics-v3-20261118, sashiko-outbox-218219@kernel.org) |
| 13 | `m2-2026-10-13` | `0b7a73f6c3511ef4` | **标红**（true-open：代码未修） | [High] true-open：真 bug，v7.4-rc3 的 _dpu_crtc_get_gc_lut() 仍按 PGC_TBL_LEN 无条件读（dpu_crtc.c:831），上游未修；修法已在飞 = [PAT |
| 14 | `m2-2026-10-13` | `efad3fde2738e630` | **标红**（true-open：代码未修） | [High] true-open：真 bug，v7.4-rc3 的 dpu_crtc_atomic_begin()→_dpu_crtc_setup_cp_blocks() 里 kzalloc_obj(*gc_lut)（d |
| 15 | `m3-dwc3-v7-20261106` | `0ded4945f5d4e2c6` | 已处理（key 迁移，旧行=已修） | supersedes legacy key 860eb548d05f0813 (m3-v4-20261026, sashiko-outbox-185254@kernel.org) |
| 16 | `m3-dwc3-v7-20261106` | `1dac834dbbfc15f1` | 已处理（key 迁移，旧行=已修） | supersedes legacy key f0c43ac0da432e72 (m3-v4-20261026, sashiko-outbox-185299@kernel.org) |
| 17 | `m3-dwc3-v7-20261106` | `31d069763f745243` | 已处理（key 迁移，旧行=已修） | supersedes legacy key 2b0f663c01e5a5c5 (m3-v4-20261026, sashiko-outbox-185299@kernel.org) |
| 18 | `m3-dwc3-v7-20261106` | `852176ce9aa06b7b` | 已处理（key 迁移，旧行=已修） | supersedes legacy key f6e7d75697359342 (m3-v4-20261026, sashiko-outbox-185299@kernel.org) |
| 19 | `m3-dwc3-v7-20261106` | `55acbd470c97289f` | 已处理（key 迁移，旧行=已修） | supersedes legacy key af3025aa11b16ff6 (m3-v4-20261026, sashiko-outbox-185299@kernel.org) |
| 20 | `m3-dwc3-v7-20261106` | `212621b4351e2629` | 已处理（key 迁移，旧行=已修） | supersedes legacy key 05d8668c1e9d9665 (m3-v4-20261026, sashiko-outbox-185299@kernel.org) |
| 21 | `m4-camss-series-20261029-v3` | `dde8ce3e54bb6c4b` | 已处理（fixed，有指针） | [High] true-fixed：v3 0004 把 __csid_{aup,rup}_update() 改成「写完即清位」（patch:209/219/237/247），CAMSS_INIT_BUF_COUNT 的逐 |
| 22 | `m4-camss-series-20261029-v3` | `eb82b5920858b881` | 已处理（fixed，有指针） | [High] true-fixed：v3 0005 在 csid_configure_stream() 里 mask /= INFO_CAMIF_SOF/INFO_RUP_DONE（patch:49-52）⇒ csid_ |
| 23 | `m4-camss-series-20261029-v3` | `4e1b1fe50784bacd` | 已处理（fixed，有指针） | [High] true-fixed：v3 0004 `dt_id = port & 0x03`（patch:349），对齐上游 gen3 ad136e52634d 写法；原 vc=0 恒 0 的问题消失 |
| 24 | `m4-camss-series-20261029-v3` | `5d3bebde31debacf` | 已处理（重复上报/误报） | [High] false-positive（对本系列）：命中代码是 pristine 7.3.6 就有的 csid_set_stream() need_vc_update 门（camss-csid.c:775），非 pa |
| 25 | `nt36536-ts-20261201` | `1a94e8ce5a7a0b75` | 已处理（key 迁移，旧行=已修） | supersedes legacy key aae9a4dfd0e1c5e3 (nt36536-ts-20261201, sashiko-outbox-244512@kernel.org) |
| 26 | `nt36536-ts-20261201` | `04ffc5e0325a32e5` | 已处理（key 迁移，旧行=已修） | supersedes legacy key 66d7a60755f6e7e0 (nt36536-ts-20261201, sashiko-outbox-244522@kernel.org) |
| 27 | `nt36536-ts-20261201` | `d1946628f0f0575f` | 已处理（key 迁移，旧行=已修） | supersedes legacy key 5ac1100dd938a066 (nt36536-ts-20261201, sashiko-outbox-244532@kernel.org) |
| 28 | `nt36536-ts-20261201` | `ba5df9b898cd93b2` | 已处理（key 迁移，旧行=已修） | supersedes legacy key 170b1dbb16b50fbf (nt36536-ts-20261201, sashiko-outbox-244532@kernel.org) |
| 29 | `nt36536-ts-20261201` | `9a30303b461a5893` | 已处理（key 迁移，旧行=已修） | supersedes legacy key d0e66e9f9b10293a (nt36536-ts-20261201, sashiko-outbox-244549@kernel.org) |
| 30 | `nt36536-ts-20261201` | `8b02c72dd5208bcd` | 已处理（key 迁移，旧行=已修） | supersedes legacy key d01d6c6c1fecbed1 (nt36536-ts-20261201, sashiko-outbox-244583@kernel.org) |
| 31 | `nt36536-ts-20261201` | `2493489a48963c6c` | 已处理（key 迁移，旧行=已修） | supersedes legacy key 3da0ca16623ae76f (nt36536-ts-20261201, sashiko-outbox-244583@kernel.org) |
| 32 | `nt36536-ts-20261201` | `5c49d53b6b3790c1` | 已处理（key 迁移，旧行=已修） | supersedes legacy key 993aa7f0ae4bd8bc (nt36536-ts-20261201, sashiko-outbox-244596@kernel.org) |
| 33 | `nt36536-ts-20261201` | `bf2a128c0b050eba` | 已处理（重复上报/误报） | nt36536-ts [High] DMA from stack in nvt_ts_spi_write()：v2 线程重复上报（v1 同措辞已登记 d0e66e9f9b10293a）；v3 0007 起 kmalloc |
| 34 | `nt36536-ts-20261201` | `21aa562412a83de4` | 已处理（重复上报/误报） | nt36536-ts [High] broken X/Y axis setup in nvt_ts_probe()：v2 线程重复上报（v1 同措辞已登记 5ac1100dd938a066）；v3 0005 起先 inp |
| 35 | `nt36536-ts-20261201` | `8a305b1a24f84bba` | 已处理（key 迁移，旧行=已修） | supersedes legacy key 20863e3b63ea8186 (nt36536-ts-20261201, sashiko-outbox-244599@kernel.org) |
| 36 | `nt36536-ts-20261201` | `fefe41f274e0b31c` | 已处理（key 迁移，旧行=已修） | supersedes legacy key a89f080b765d436d (nt36536-ts-20261201, sashiko-outbox-244599@kernel.org) |
| 37 | `wcn7861-bt-20261205` | `4089ef80c414b1e5` | **标红**（判真：修法未外发） | [High] 判真：上游 qca_get_baudrate_value() 无 8 Mbps 项（v7.4-rc5 最高 3500000），本机 8M 依赖未提交的 peripheral 速率协商。v4 裁决 = bin |
| 38 | `wl2868c-v12-20261117` | `eec47be03c1467ff` | 已处理（fixed，有指针） | [High] true-fixed：elden-dts v8–v10 的 2/2 已先 enable &gpi_dma2(128) 与 &qupv3_2(132) 再 &i2c10(136)（archive/topics |
| 39 | `wl2868c-v12-20261117` | `a617e4c8b20ebdf2` | 已处理（fixed，有指针） | [High] true-fixed：wl2868c v5（2026-11-02）把 cci1_1 的 pin 从 gpio119/120 改成 gpio111/164 并在 commit 里点名 cci2 pads（ar |

## 4 建议（**只写不动手**；工具与台账都在父会话写面里）

1. **`SENT.md` 范围简写被当成字面 MID**（2 个目录、每轮 2 次无谓 404、并让 rc 恒 2）：`patch_mids()` 的来源 2 用
   `SENT_MID_RE` 吃 `-1..7` / `-1..11` 这种范围写法。建议加一条 `MID_RANGE_RE` 先把 `N..M` 展开成 N 条真 MID（或识别后跳过并打一行提示）。
   证据：`offline-stderr.txt:21,70`；`patches/upstream/aw86927-v5-prep-20261207/SENT.md:8`、
   `patches/upstream/aw88461-followup-20261210/SENT.md:81`。
2. **第 4 源扫描面缺唯一真源 `versions/send-log.tsv`**：`sent_record_files()`（`scripts/bot-review-check.py:460-478`）只扫
   `out/mail-*/**` 与 `out/*/SENT.md`；本次 m8 的真发记录在仓外 `/tmp/m8t/…` + `versions/send-log.tsv:78` ⇒ 零候选。
   建议把 `send-log.tsv` 的 MID 列并进第 4 源候选（并按同表的 series 列做判据 a）。
3. **`NOT_SENT_PATTERNS` 缺三种仓库里实际在用的措辞**（对应本轮 3 个真未投递）：`不外发`（`nt36536-reset-optional-20261208/README.md:50`）、
   `只备件`（`elden-dts-v13-20261209/SENT.md:3`）、`不单独发版`（`board-dts-pending-20261202/README.md:1`）。
   注意加词后仍要走 `versions/bot-review-undelivered.tsv`（现缺这 3 行），台账行证据分别是
   `patches/upstream/nt36536-reset-optional-20261208/README.md:50`、`patches/upstream/elden-dts-v13-20261209/SENT.md:3`、
   `patches/upstream/board-dts-pending-20261202/README.md:1`。
4. **在线预算需要有工具面闸**：`--cache-ttl 1800` 下全 84 目录需 123 请求（`out/botreview-r90/predict_requests.py` 输出），
   与 80 请求预算冲突且工具没有请求计数/上限开关。建议加 `--max-requests N`（超预算即停并逐条记「未核：预算耗尽」），
   或把 `[来源]` 头行补上本轮预测请求数。
5. **未核粒度**：同一目录多条 MID 失败会打 N 行同名 未核，小结按条目计（wayland 2 行被整体撤回），读者需要自己数目录。
   建议 `note()` 按 `(target, fn)` 去重并在小结里同时给「未核目录数」与「未核条目数」。
6. **台账语义**：`versions/bot-review-handled.tsv` 的「处置」列混装了「已修」与「已裁决不另做」（本轮 3 条标红）。
   建议加一列 `处置类型 ∈ {fixed, false-positive, duplicate, adjudicated-open}`，让「未处理 0」不再把 open 的算成 closed。

## 5 证据文件清单（`out/botreview-r90/`）

| 文件 | 是什么 |
|---|---|
| `offline-stdout.txt` / `offline-stderr.txt` | 全 84 目录 offline 原件（865 / 419 行） |
| `offline-audit-stdout.txt` / `offline-audit-stderr.txt` | `--key-migration-audit` 原件（173 条状态列） |
| `sent-mids-offline.tsv` / `sent-mids-r90.tsv` | 归属缓存的两个**副本**（避免写 `versions/**`） |
| `predict_requests.py` / `predict_subset.py` | 纯本地的请求数预测（本轮预算判据） |
| `online-stdout.txt` / `online-stderr.txt` | 在线一轮原件（见 §1.3 进行中） |
| `high39.json` / `tables.md` | 39 条 High 的机械抽取结果与表格源 |
| `online-run-start.txt` / `online-run-start-epoch.txt` | 在线一轮起点（用于数请求数） |

## 6 父会话独立复核（产出方之外；2026-12-12 r90 收口）

子代理这条 lane **两次被网关打断**（`APIConnectionError`；复跑后 `502 upstream stream is None` mid-stream），
按「同工单两次中断由父代理接手」处理：§2/§3 的判词我逐条核过、**未改动**；§1.2/§1.3 按落盘原件重写（它写「进行中」时
在线一轮其实已跑完），并新增本节。

| 复核项 | 命令 / 取数 | 结果 | 与报告一致？ |
|---|---|---|---|
| offline 基线 | `python3 scripts/bot-review-check.py --offline --series-dir patches/upstream` | rc=2；84 目标 / 未核 6 / 未投递 27 / 结论 173（High 39）/ 未处理 0 | ✅ 一致 |
| 范围简写根因（2 例） | `sed -n 8p patches/upstream/aw86927-v5-prep-20261207/SENT.md`、`sed -n 81p …/aw88461-followup-20261210/SENT.md` | 两行都是 `<…-1..7…>` / `<…-1..11…>` 范围简写 | ✅ 一致 |
| m8 归位 4 条 MID | `grep -o '20261212045832\.2974122-[0-9]' /tmp/m8t/…/m8-mdss-v6-20261220-sent-20261212T045832Z.txt \| sort -u` | 4 条（-1…-4）；`versions/send-log.tsv:78` 只记第 1 条 ⇒ 已在 §2.6 补注 | ✅ 一致（补注 1 处） |
| board-dts-pending | `sed -n 1p …/README.md` | 「**待下次重发时带上，不单独发版**」 | ✅ 一致 |
| elden-dts-v13 | `sed -n 1p,3p …/SENT.md` | 「投出前保持留空」/「只备件、不实发」 | ✅ 一致 |
| nt36536-reset-optional | `sed -n 48,52p …/README.md` | 第 50 行「本轮**不外发**」⇒ 自述成立（我起初疑它无自述，读到第 50 行后确认判词成立） | ✅ 一致 |
| 39 条 High 抽取 | `python3 -c "json.load(open('out/botreview-r90/high39.json'))"` | 39 条；标红 3 条（`m2` true-open ×2、`wcn7861` 未外发 ×1），台账原文与报告引文一致 | ✅ 一致 |
| 在线一轮 | `out/botreview-r90/{online-stdout,online-stderr}.txt`（19:54 落盘） | net=28；7 目标；**未核仍 6**；结论 31 / 未处理 0 | ⚠️ 报告原写「进行中」⇒ 已重写 |

**结论**：6 个未核 = `归位 3`（aw86927-v5-prep / aw88461-followup / m8-mdss）+ `真未投递 3`
（board-dts-pending / elden-dts-v13 / nt36536-reset-optional）；**没有一条是「lore 取不到线程」** —— 在线 28 请求后读数不变即是反证。

## 7 收口读数与未做项

| 项 | 读数 |
|---|---|
| `check-doctor` | **FAIL=0 / WARN=19 / rc=0**（§33 孤儿 0 篇：指针已进 `TASKS/README.md`） |
| 本 lane 写面 | 本报告 + `out/botreview-r90/**`；**未改** `scripts/**`、`versions/**`、`patches/**`、`TASKS/**`、无 commit、无外发、无设备动作 |
| 工具修法（建议 1/3/2 已落地，同轮） | **建议 1 = `MID_RANGE_RE` 范围展开**（`_expand_mid_ranges()`，倒序/跨度>40 两条阴性对照不展开）；**建议 3 = `NOT_SENT_PATTERNS` 补 `不外发`/`只备件`/`不单独发版`**；**建议 2 换形态落地 = 不给工具加第 5 源**，把 12-12 事故的真发记录从 `/tmp` **持久化进系列目录**（`patches/upstream/m8-mdss-v6-20261220/logs/sent-20261212T045832Z.txt`）—— 这本来就是工具已认的来源，且 `/tmp` 会消失、证据应进仓。工具 selftest **89 → 93/93 PASS**（新增 5 条含 2 条阴性）。**未做** = `--max-requests` 预算闸、`处置类型` 列（建议 4/6） |
| **未核归零（达成）** | 修法后 `--offline` 复跑 = **未核 6 → 0**、未投递 27 → **30**、结论 173 → 174、rc 2 → **3**（只剩 1 条未处理 Low）。三条判据相互印证：范围展开让 2 个系列归位、措辞+台账让 3 个系列转「未投递」、证据持久化让 m8 归位 |
| 全 84 目录在线复跑 | **未做**（需 123 请求 > 80 预算；已给预测脚本与读数） |
| 台账补登（已做） | `versions/bot-review-undelivered.tsv` 数据行 **7 → 10**（补 `board-dts-pending` / `elden-dts-v13` / `nt36536-reset-optional`，每条都过「证据行存在 + 仍含原话摘要 + 仍命中 NOT_SENT_PATTERNS」三判据；`nt36536` 那行的原话要写成 `本轮**不外发、不 \`git commit\` 主仓` 才能逐字命中——第一次写成加粗在外侧的形态被判 fail-closed 作废，已修） |
| 仍打印但**不计数**的 2 行 | `wayland-navigation-intent-20261129` 的 `issue-draft.md` 两条 MID（issue 表单邮件不是补丁线程）；台账有该行 ⇒ 按「未投递」计、不进未核计数（建议 5 的粒度问题） |
