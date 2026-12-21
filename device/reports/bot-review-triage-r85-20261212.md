# bot-review「未处理 36 条」三态判定（r85 lane G3，只读）

> **性质**：只读取证 + 判读。**零外发**（无补丁、无评论、无 MR）、**不改台账**（`versions/bot-review-handled.tsv`
> 与 `versions/bot-review-sent-mids.tsv` 全程只读）、**不改 SSOT**、**不 git commit**、零设备动作。
> **唯一写面** = 本文件 + `out/botreview-r85/**`（原始读数、逐条 bot 原文、生成脚本都在那里）。
> 时间锚：`date -u` = `2026-12-12T05:31Z`（= CST 13:31）；真扫 CST 13:31 开跑、13:42 前后结束（墙钟 `real 10m34.580s`）。
> `--record` 一条都**没有执行**（§6 只列命令，由父会话写入）。

---

## 0 结论先行

| 问 | 答 | 判据 |
|---|---|---|
| 36 条是不是缓存/离线假红 | **不是**。离线（缓存 age ≈ 2500 s）与真扫（`--cache-ttl 1800`，226 次 lore 请求）**两次读数逐项相同**：rc=1、未处理 36（High 7 / Medium 22 / Low 7）、173 条结论 | §1 |
| 三态分布 | **真 backlog 7 / 已处理未记账 26 / key 漂移 3** | §3、§4 |
| `[High]` 7 条 | **全部「已处理未记账」**：v2 0005 把 `devm_regulator_get_enable_optional()` 换成 `devm_regulator_get_enable()`，缺 `dvdd-supply` 时核心给 dummy 而不是 `-ENODEV` | §5 |
| 台账 key 迁移债 | **仅旧口径兑住 = 0**（`--key-migration-audit` 现跑；todo-sweep 记的「legacy-only 4」已不复现） | §1.3 |
| 派工前提对不对 | **不对**：本轮的 36 条**不在** `nt36536-ts-20261201`（该系列 12 条 High 全部 `handled`），也**不是** 6 个系列 ⇒ 实为 3 个系列，High 7 条集中在 `aw88461-followup-20261210` | §2 |
| 要不要「攒 High」告警 | **不要**。7 条 High 是同一句 bot 结论被 7 封信复述（`dvdd` 缺 supply），修法在 v2 已落地、只是没记账 | §5 |

三态一句话：**真 backlog 7 条（Medium 5 / Low 2，一条 High 都没有），已处理未记账 26 条（含全部 7 条 High），key 漂移 3 条。**

---

## 1 两次现跑读数

### 1.1 离线（lane gate 基线复现）

```
$ timeout -k 5 180 python3 scripts/bot-review-check.py --offline --series-dir patches/upstream
…
小结：84 个目标，未核 6，未投递 27（自述没投过，不计入未核），机器人结论 173 条
      （High 39 / Medium 84 / Low 46 / 无评级[-] 4；未处理 36：High 7 / Medium 22 / Low 7 / 无评级[-] 0）
rc=1
```

- 原始落盘：`out/botreview-r85/offline-scan.txt`（stdout）、`offline-scan.err`（stderr，含 255 行 `[缓存] age=…`）、
  `offline-scan.rc`（`rc=1`）、`offline-scan.json`（173 条结构化结论，逐条带 `key`/`mid`/`bot_mid`/`handled`）。
- 与 gate 基线一致（PLAN.md / todo-sweep §2 记 `rc=1 / 未处理 36`）⇒ **基线可复现**。
- 缓存 age 首行 2507 s（≈42 min）⇒ 这份离线读数本身已经过了一次 ≥30 min 的节流窗。

### 1.2 真扫（节流 ≥30 min，网络只读）

```
$ timeout -k 10 900 python3 scripts/bot-review-check.py --cache-ttl 1800 --series-dir patches/upstream
…
数据来源：cache=29 net=226 sent-record=82
小结：84 个目标，未核 6，未投递 27（自述没投过，不计入未核），机器人结论 173 条
      （High 39 / Medium 84 / Low 46 / 无评级[-] 4；未处理 36：High 7 / Medium 22 / Low 7 / 无评级[-] 0）
rc=1        # 墙钟 real 10m34.580s
```

- 原始落盘：`out/botreview-r85/realscan.txt` / `realscan.err` / `realscan.rc` / `realscan.time`。
- **226 次 lore 请求**、29 次复用 ttl 内缓存；`sent-record=82` 说明第 4 来源（`out/` 真发记录反查）在跑。
- 与离线读数**逐项相同**（173 / 36 / 7-22-7 / 未核 6）⇒ 36 条**不是缓存或离线路径造出来的**。
- 未核 6 条与离线同一批（`aw86927-v5-prep`、`aw88461-followup` 的 `SENT.md` 聚合 MID 404；4 个系列取不到
  MID）——**未核 ≠ 没有机器人回复**，本轮不把它们算进 36。

### 1.3 key 迁移审计（回答「key 漂移」到底占多少）

```
$ timeout -k 5 300 python3 scripts/bot-review-check.py --offline --series-dir patches/upstream --key-migration-audit
# 汇总：台账 key 192 个；新口径命中 137；仅旧口径兑住 0；无法映射（台账 key 本轮无结论兑到）2
```

- 落盘 `out/botreview-r85/key-migration-audit.txt`（177 行，逐条 `旧key→新key→系列→评级→状态`）。
- **仅旧口径兑住 0 行** ⇒ 工具自带的「旧 key 债」这一类现在是干净的；36 条的 key 都是各自 bot 信的合法新 key。
- 台账 194 行 − 2 行注释 = 192 个 key，与审计口径自洽。
- 「无法映射 2」= `4f916c5cae22eb2e`、`fd0adc4f7f40de2e`（本轮扫描没有结论能兑上，属历史行，与本 lane 无关）。

**所以本报告里的「key 漂移」是另一个含义**（§3）：同一句结论被机器人**换了一封信**复述 ⇒ 合法地产生新 key，
工具**按设计**不会去重（不同 `bot_mid`），台账里已有的是**兄弟 key**。这跟「旧口径 key 债」是两件事，别混。

---

## 2 与派工前提的差异（先纠正，否则判词会写错）

派工（PLAN.md lane G3 / todo-sweep §1）与本文的任务描述都写「重点 12×`[High]` `nt36536-ts-20261201`、
21×`[Medium]` 已合入的 `wl2868c-v12`、分布在 6 个系列」。**现跑两次都不是这个形状**：

| 说法 | 现查 | 证据（可复算） |
|---|---|---|
| 12×High 在 `nt36536-ts-20261201` 且未处理 | 该系列本轮 **23 条结论（含 12 条 High）全部 `handled=true`**；台账里该系列 **40 行**（2026-12-02 ×19、2026-12-03 ×21） | `--json` 里 `series=="nt36536-ts-20261201"` 23 条、`handled` 全真；`awk -F'\t' '$2=="nt36536-ts-20261201"' versions/bot-review-handled.tsv \| wc -l` = 40 |
| 21×Medium 在 `wl2868c-v12-20261117` | 该系列未处理 **11 条**（Medium 10 / Low 1）；且分属 **v5(11-02) / v6(11-04)** 两次真发线程，不是 v12 线程 | `out/botreview-r85/offline-scan.json` 按 `series` 计数 |
| 36 条分布在 6 个系列 | **3 个系列**：`aw88461-followup-20261210` 21、`wl2868c-v12-20261117` 11、`aw88461-20261201-v3` 4 | 同上 |
| High 共 12 条未处理 | **High 7 条**，全在 `aw88461-followup-20261210`，全部同一句 `dvdd-supply` 结论 | 同上 |

**判读**：todo-sweep §0 那一行「High 12 / Medium 21+ / Low 7，分布在 6 个系列」是把
**`nt36536-ts` 已有的 12 条 High（12-02/12-03 就登了）** 当成了未处理读数，系列数也是估的。
本轮离线 + 真扫两次独立读数都是「36 = 3 系列 = High 7」，**没有第二种快照**能复现 §0 的形状。
⇒ 这不是工具缺陷（工具两次读数一致且有 `--json`/审计面可查），是**手工汇总误差**；
建议在 todo-sweep 或下一轮 PLAN 里就地更正为「未处理 36 = aw88461 25 + wl2868c 11」，
不必为它写 `PITFALLS`（PITFALLS 优先级留给真门面缺陷，例如 §7 记的「`--record` 不写系列列」）。

---

## 3 三态判据（可复算口径，先定判据再落判词）

| 判词 | 成立条件（两条都要满足） | 机检面 |
|---|---|---|
| **真 backlog** | ①代码/补丁里**没有**对应实现；②台账**没有**对应行 | 判据①= 在 `patches/upstream/<系列>/` 与落地树里 grep 该 hunk/符号；②= `--json` 的 `handled=false`（工具已同时比 `key` 与 `mid_key`） |
| **已处理未记账** | ①代码/补丁里**有**对应实现（能指到 patch 行号）；②台账没有该实现的任何一行 | 同上；文中给的都是 `000X-….patch:行` 或 `v12-0002:行`，可 `grep -n` 复算 |
| **key 漂移** | 同一句结论**已在台账**（兄弟 key），两封 bot 信内容相同/等价，只因 `bot_mid` 不同而 key 不同 | 解 quoted-printable 后全文比对（`out/botreview-r85/extract_findings.py`，difflib ratio）；台账行 key 见「证据」列 |

> 为什么必须解 QP 再比：`bot-review-check.py` 的 `text` 是 `RATE_RE` 抓的**首行**，而 lore mbox 正文是
> quoted-printable，首行常在软换行处断掉（例：`…wl2868c_probe=` 后面真正的 `()` 在下一行）。
> 只比首行会把「同一句」判成两句、把「两句」判成一句。逐条解 QP 后的全文在
> `out/botreview-r85/findings/<系列>-<key>.txt`（169/173 条取到；剩下 4 条是无评级的 `[-]` 条目，本轮不在 36 里）。

---

## 4 36 条逐条判词

### 4.1 `aw88461-20261201-v3`（4 条；线程 `20261130152838.979263-3`，bot `sashiko-outbox-241519`，2026-11-30）

| # | 级别 | key | 结论（bot 原文，解 QP） | 判词 | 证据 |
|---|---|---|---|---|---|
| 1 | Medium | `3558d202f15bafd3` | ASoC: aw88461: TOCTOU race on amp->running in aw88461_start() poll loops | **真 backlog** | v2 全 11 枚无 hunk 触及 `amp->running`（`grep -c 'amp->running' patches/upstream/aw88461-v2-20261220/series/*.patch` 逐枚 = 0）；`aw88461_start()` 的两个 `regmap_read_poll_timeout()` 仍以 lockless 的 `aw88461_active(amp)` 作退出条件 |
| 2 | Medium | `726fd928616e9709` | ASoC: aw88461: broken V1 ACF profile match in aw88461_load_profile() | **真 backlog** | v2 0001–0011 无 hunk 触及 `aw88461_music_profile()` 的 V1 分支（树 `f8943fa8851` 该函数 `:302-324`；0008 只重写 `load_profile()` 的装载/释放路径，`grep -c music_profile 0008` = 2 处均不在函数体）。**bot 说法本身未核**（需按 aw88395 V1 布局判误报或改） |
| 3 | Medium | `c7885314b068a667` | ASoC: aw88461: uninitialized volume in aw88461_probe() mutes output by default | **已处理未记账** | v2 0006 在 probe 末尾按 ACF profile 播种音量：`amp->volume = AW88461_MUTE_VOL - amp->profile_volume;`（`0006:138`，替换原 `amp->volume = 1023` 静音默认） |
| 4 | Low | `94a7a9fd54d5875a` | ASoC: codecs: missing imply SND_SOC_AW88461 under SND_SOC_ALL_CODECS | **真 backlog** | v2 只改 2 个文件（cover letter 统计行 = `awinic,aw88395.yaml` + `aw88461.c`），无 Kconfig hunk ⇒ `imply SND_SOC_AW88461` 未加 |

### 4.2 `aw88461-followup-20261210`（21 条；线程 `20261211035836.2233433-1..11`，bot `sashiko-outbox-262548…262568`，2026-12-11）

> 这一批全部是**同一个 10 枚系列**的逐枚回帖，bot 把少量真问题分散在 10 封信里重复表述：
> 21 条只对应 **6 个实质问题**（dvdd / shutdown 无 RSTN / I2SEN / FW_LOADER / Fixes / 延迟宏）。
> 没有任何一条在这轮之前进过台账（`grep -c followup versions/bot-review-handled.tsv` = 1，且那 1 行是 v3 的 High）。
> 修法全部已在 **`patches/upstream/aw88461-v2-20261220/series/`（11 枚，未投递，最早 2026-12-20）** 里落地。

| # | 级别 | key | 结论（bot 原文，解 QP） | 判词 | 证据 |
|---|---|---|---|---|---|
| 1 | High | `093ddc8f8923f7dc` | ASoC: aw88461: aw88461_probe() fails with -ENODEV when dvdd-supply is absent | **已处理未记账** | v2 `0005:39` `devm_regulator_get_enable(&client->dev, "dvdd")`（非 optional ⇒ 缺 supply 给 dummy） |
| 2 | High | `10a959f73f046d9c` | ASoC: aw88461: aw88461_probe() fails on absent optional dvdd-supply | **已处理未记账** | 同上 `0005:39` |
| 3 | High | `10e24240f3e51195` | ASoC: codecs: aw88461: aw88461_probe() fails when optional dvdd is absent | **已处理未记账** | 同上 `0005:39` |
| 4 | High | `36175f14e024e250` | ASoC: codecs: aw88461: probe fails with -ENODEV without optional dvdd supply | **已处理未记账** | 同上 `0005:39` |
| 5 | High | `4e018ca8d4f762a5` | ASoC: aw88461_probe() fails with -ENODEV when dvdd-supply is absent | **已处理未记账** | 同上 `0005:39`；cover letter「dvdd: devm_regulator_get_enable(), not the optional variant」 |
| 6 | High | `761ee96eaefbd524` | ASoC: aw88461: fail probe with -ENODEV when optional dvdd supply is absent | **已处理未记账** | 同上 `0005:39` |
| 7 | High | `c407dc294e82f466` | ASoC: codecs: aw88461: aw88461_probe() fails when dvdd-supply is omitted | **已处理未记账** | 同上 `0005:39` |
| 8 | Medium | `00835cc4d3182d6c` | ASoC: aw88461: aw88461_start() enables I2SEN only after PLL lock poll | **已处理未记账** | v2 0002 删全部 I2SEN 动作（`0002:38` 删 `#define AW88461_I2SEN`、`0002:63` 删 `\| AW88461_I2SEN`）⇒ 不存在「PLL 锁后才置 I2SEN」的时序 |
| 9 | Medium | `04edf63c2c011e50` | ASoC: aw88461: aw88461_shutdown() skips power-down without reset GPIO | **已处理未记账** | v2 `0003:72` `if (amp->reset) aw88461_reset(amp); else aw88461_stop(amp);`（stop = HMUTE→TXEN off→AMPPD/PWDN 全序列） |
| 10 | Medium | `5beba0212bc04c4e` | ASoC: codecs: aw88461: aw88461_shutdown() skips power-down without reset GPIO | **已处理未记账** | 同上 `0003:72` |
| 11 | Medium | `71870599961db34b` | ASoC: aw88461: aw88461_shutdown() leaves active amp powered without reset GPIO | **已处理未记账** | 同上 `0003:72` |
| 12 | Medium | `845b7bfa5ee40103` | ASoC: aw88461: dropping select FW_LOADER breaks probe via stub | **已处理未记账** | v2 不动 Kconfig（cover「The FW_LOADER change is gone」）⇒ `select FW_LOADER` 保留，`FW_LOADER=m` 的 stub `-EINVAL` 不再触发 |
| 13 | Medium | `8fa43e8840870825` | ASoC: aw88461: aw88461_shutdown() skips I2C stop and leaves amp->powered stale | **已处理未记账** | 同上 `0003:72`：`aw88461_stop()` 经 `aw88461_down()` 落 `amp->powered = false` |
| 14 | Medium | `a84471dde07123d9` | ASoC: codecs: aw88461: aw88461_apply_seq() leaves AW88461_I2SEN set | **已处理未记账** | v2 `0002:38/63`（I2SEN 定义与唯一写入点都删了） |
| 15 | Medium | `ae0d31cce0e1438e` | ASoC: aw88461: skip power-down in aw88461_shutdown() without reset GPIO | **已处理未记账** | v2 `0003:60` `devm_gpiod_get_optional()` + `0003:72` 无 RSTN 走 stop |
| 16 | Medium | `ecc029b1db574b2f` | ASoC: aw88461_shutdown() leaves amp powered and unmuted without RSTN | **已处理未记账** | v2 `0003:72`；cover「shutdown: boards without an RSTN line now go through stop()」 |
| 17 | Low | `28d3d09862ec5252` | ASoC: aw88461: aw88461_apply_seq() leaves AW88461_I2SEN set in SYSCTRL | **已处理未记账** | v2 `0002:38/63` |
| 18 | Low | `8594e999b7458c24` | ASoC: dt-bindings: missing Fixes trailer for AW88461 schema constraints | **已处理未记账** | v2 `0001:14` `Fixes: 2f1e8c7f7cd3 ("ASoC: dt-bindings: awinic,aw88395: add the AW88461 variant")` |
| 19 | Low | `a1c17cc6cc4cd474` | ASoC: codecs: aw88461: missing Fixes trailer for volume control fix | **真 backlog** | 音量那枚（0006）`grep -c '^Fixes:'` = 0，而它改的是**已入树**的音量控件 ⇒ 按 `aw88461-v2-20261220/PLAN.md` §3 第 4 条仍需判「要不要 Fixes」再补 |
| 20 | Low | `c96a9cbf9fc2aa26` | ASoC: codecs: aw88461: missing Fixes trailer for commit e316e097ee60 | **已处理未记账** | v2 0002 / 0003 / 0004 各 1 行 `Fixes: e316e097ee60 ("ASoC: codecs: aw88461: add the Awinic AW88461 speaker amplifier driver")` |
| 21 | Low | `cbc04d1ed34820a1` | ASoC: aw88461: aw88461_start() reuses TXEN delay macro for AMPPD settle | **已处理未记账** | 落点随 followup 系列撤回：v2 `0007:41-49` 改用 `enum aw88461_delay_us`，落地树里没有 TXEN 延迟宏（`grep -c DELAY` = 0）⇒ bot 指的「复用宏」不存在。**语义是否仍有混用未逐条复验**（Low，风险低） |

### 4.3 `wl2868c-v12-20261117`（11 条；分属 v5 `20261102060458` 与 v6 `20261104032648` 两次真发线程）

> 系列目录 `wl2868c-v12-20261117/` 只含 cover + **2 枚**（binding `0001`、driver `0002`）：
> 2026-11-13 起 board DTS / SoC dtsi / qcom.yaml 已拆进 `elden-dts` 系列（台账 `17fc56f36366ec51`、
> `f54b16fc2b879045` 已登记该拆分）⇒ 7 条 DTS 侧结论**在本系列里已无落点**，其中 3 条与台账已有行重复、4 条要看
> `elden-dts`/上游 SoC dtsi 面（下表的「真 backlog」那 3 条即此）。

| # | 级别 | key | 结论（bot 原文，解 QP） | 判词 | 证据 |
|---|---|---|---|---|---|
| 1 | Medium | `01c9f609f93e283e` | arm64: dts: qcom: sm8750: omission of cci2 controller and pinctrl states | **真 backlog** | 落点已迁出本系列，但内容按现树仍成立：`~/elden-cache/wt/lts-74/…/sm8750.dtsi` 只有 `cci1:`（`:3396`），无 cci2 控制器/引脚状态 |
| 2 | Medium | `2262f90e1d30ec2e` | regulator: wl2868c: uninitialized chip->enabled in wl2868c_probe() | **已处理未记账** | v12-0002 `:384-385` `if (value & WL2868C_SYS_ENABLE) chip->enabled = value & WL2868C_LDO_ENABLE_MASK;`，`chip` 由 devm 清零分配 ⇒ 不再是「未初始化」。台账已有**同 hunk** 的行 `e96bd28045553020`（v7 线程，12-06） |
| 3 | Medium | `571f968ae7353f00` | regulator: wl2868c: wl2868c_enable() activates other LDOs with preset bits | **已处理未记账** | v12-0002 `:160` 起注释「The enable register is written as a whole on purpose…」，`ldos = (chip->enabled \| bits) & WL2868C_LDO_ENABLE_MASK` 后整写，`:176` 提交状态 |
| 4 | Medium | `68d8fceb756c2219` | arm64: dts: qcom: sm8750: CCI sleep pinctrl states mux pins to gpio | **真 backlog** | 拆系列后落点在外，且**本轮无法复验**（该封 bot 信只有一行 bullet、无 `[Severity:]` 详情段；现树 `sm8750.dtsi` 里没有 `cci*_sleep` 节点可对照）⇒ 按「不猜」记 true-open 待核 |
| 5 | Medium | `78bd02d0207d48d3` | arm64: dts: qcom: new sm8750-lenovo-elden board DT lacks boot infrastructure | **key 漂移** | 与台账已登记 `ca1f8a81a279f37f`（191792 线程）**解 QP 后全文逐字相同**（difflib ratio 1.0）；只是 bot 换了一封信（`192949` vs `191792`） |
| 6 | Medium | `8bf1414f6c0cff8f` | regulator: wl2868c: premature state update in wl2868c_disable() | **已处理未记账** | v12-0002 `:198` 起注释「The tracked state is committed only once the register write went through」，`chip->enabled = ldos;` 在 `:208`、位于 `regmap_write()` 成功之后（唯一一处） |
| 7 | Medium | `b054414e0b6b4846` | arm64: dts: qcom: undocumented camera/lens compatibles and unlinked endpoint | **key 漂移** | 与台账已登记 `85e4f65ca7c766d0`（191792 线程）解 QP 后全文**逐字相同**（ratio 1.0） |
| 8 | Medium | `c320e94c7df98ce3` | arm64: dts: qcom: sm8750-lenovo-elden: incomplete WL2868C supplies on stub DT | **真 backlog** | 拆系列后落点在 `elden-dts`，但内容按现树仍成立：在树板 DTS `sm8750-lenovo-elden.dts` 的 wl2868c 节点里 `vsys-supply` / `vin7-supply` 命中数 = **0** |
| 9 | Medium | `c8452071bb9be615` | regulator: wl2868c: missing vsys-supply enable in wl2868c_probe() | **已处理未记账** | v12-0002 `:291` `devm_regulator_get_enable_optional(dev, "vsys")`（另有 `:295` vin7），probe 在释放 reset 之前调 control supply；台账同组已有 `5f9ea72354469be6`/`35a2790560daad18`（v7/v8 线程） |
| 10 | Medium | `e07a23f8164e13bd` | arm64: dts: qcom: sm8750-lenovo-elden: unvalidated skeleton board DTS | **已处理未记账** | v11/v12 只含 binding + driver（`ls wl2868c-v12-20261117/*.patch` = cover/0001/0002，**无 DTS**）⇒ bot 指的「骨架板 DTS」已不在本系列；台账 `17fc56f36366ec51`/`f54b16fc2b879045` 已登记拆分。内容在 `elden-dts` 面是否仍成立**未复验** |
| 11 | Low | `90156b3e61d89bcf` | arm64: dts: qcom: mix of DT binding schema change and board DTS in one commit | **key 漂移** | 与台账已登记 `17fc56f36366ec51`（191739 线程，12-06 记「系列已拆开——binding+driver 留本系列，DTS 进 elden-dts」）同结论（ratio 0.74，措辞不同：`binding schema, SoC dtsi, and board dts mixed in one patch`） |

### 4.4 计数自检

| 判词 | 条数 | 其中 High |
|---|---|---|
| 真 backlog | 7 | 0 |
| 已处理未记账 | 26 | 7 |
| key 漂移 | 3 | 0 |
| **合计** | **36** | **7** |

级别自检：High 7 / Medium 22 / Low 7 = 与两次扫描的「未处理 36」逐项相等。
系列自检：`aw88461-followup` 21 + `wl2868c-v12` 11 + `aw88461-20261201-v3` 4 = 36。

---

## 5 `[High]` 7 条：结论与证据（逐条）

**7 条 High 是同一句结论被 7 封信复述**（同一次 10 枚系列的逐枚回帖，`bot_mid` 262552/262553/262555/262557/262564/262567/262568），
文本差异只在措辞与换行（`probe fails with -ENODEV…` / `fails on absent optional dvdd-supply` / `fails when dvdd-supply is omitted`）。
**结论：全部「已处理未记账」，无一条真 backlog，无需为本批 High 开修件。**

证据链（三层，都可复算）：

1. **bot 说的机制成立**：`drivers/regulator/devres.c` 的 `devm_regulator_get_enable_optional()` = `OPTIONAL_GET`，
   出错即 `PTR_ERR(r)` 原样上抛 ⇒ 缺 `dvdd-supply` 的板 probe 拿到 `-ENODEV`。
   本仓已取证两处：`reports/aw88461-thread-triage-20261212.md` §4 T1（树 `f8943fa8851`，`devres.c:86-88`/`:110-114`）、
   `reports/aw88461-followup-review-r72-20261210.md`。
2. **修法已落地在 v2 系列**（未投递，最早 2026-12-20）：

```
$ grep -n "devm_regulator_get_enable" patches/upstream/aw88461-v2-20261220/series/0005-*.patch
39:+	ret = devm_regulator_get_enable(&client->dev, "dvdd");
41:+		return dev_err_probe(&client->dev, ret, "failed to enable the DVDD supply\n");
```
   非 optional ⇒ 缺 supply 时 regulator 核心给 dummy regulator，不再 `-ENODEV`。
3. **上机已验**：`patches/upstream/aw88461-v2-20261220/PLAN.md` §5 记 2026-12-12 板测
   「`dvdd` 走 dummy regulator（0005 的目标行为）」，与 cover letter 首段同源。

| key | 级别 | 判词 | 一句话 |
|---|---|---|---|
| `4e018ca8d4f762a5` | High | 已处理未记账 | v2 0005:39 非 optional 取 dvdd |
| `36175f14e024e250` | High | 已处理未记账 | 同上 |
| `c407dc294e82f466` | High | 已处理未记账 | 同上 |
| `761ee96eaefbd524` | High | 已处理未记账 | 同上 |
| `10a959f73f046d9c` | High | 已处理未记账 | 同上 |
| `093ddc8f8923f7dc` | High | 已处理未记账 | 同上 |
| `10e24240f3e51195` | High | 已处理未记账 | 同上 |

**为什么这 7 条一直红**：v2 系列是**已备料未投递**，而台账纪律是「登记的是判读结果、不是投递动作」。
`reports/aw86927-v5-bot-triage-r72-20261210.md` 那种做法（true-open 也登记）才是既有口径 ——
本批属于「已判未登」，所以记录即可，不需要等 v2 投出。

---

## 6 需父会话执行的 `--record` 清单（36 条；本 lane **未执行任何一条**）

> 每条都是 `python3 scripts/bot-review-check.py --record <key> --note "…"`，写 `versions/bot-review-handled.tsv`
> 的 5 列（`key  -  -  note  日期`）。不给 `--done-ledger` 时脚本会自动认仓内 `versions/bot-review-handled.tsv`
> （`scripts/bot-review-check.py:2103-2110`），所以下面的命令不用带它；**别**指向别的文件，否则 192 行已登记结论会全部变未处理。
> 建议一次跑完再 `--offline` 复扫，期望 **未处理 36 → 0**（rc 仍可能因「未核 6」= 2；那条是既有口径，不在本 lane 范围）。
> note 已按「判词（r85 triage）：证据」写，与 §4 一致；未使用 tab。

```sh
# --- aw88461-20261201-v3（4）
python3 scripts/bot-review-check.py --record 726fd928616e9709 --note "true-open（r85 triage）：v2 0001-0011 无 hunk 触及 aw88461_music_profile() V1 分支（树 f8943fa8851:302-324）⇒ v2 需补判（改或证伪）"
python3 scripts/bot-review-check.py --record c7885314b068a667 --note "fixed-in-v2（r85 triage）：0006:138 amp->volume = AW88461_MUTE_VOL - amp->profile_volume"
python3 scripts/bot-review-check.py --record 3558d202f15bafd3 --note "true-open（r85 triage）：v2 series/ 无 running hunk；start() 两个 poll_timeout 仍以 lockless aw88461_active() 退出"
python3 scripts/bot-review-check.py --record 94a7a9fd54d5875a --note "true-open（r85 triage）：v2 只改 yaml+aw88461.c（cover 统计行），无 Kconfig hunk ⇒ imply 未加"

# --- aw88461-followup-20261210（21）High 7
python3 scripts/bot-review-check.py --record 4e018ca8d4f762a5 --note "fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd)，缺 supply 给 dummy 不报 -ENODEV"
python3 scripts/bot-review-check.py --record 36175f14e024e250 --note "fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd)"
python3 scripts/bot-review-check.py --record c407dc294e82f466 --note "fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd)"
python3 scripts/bot-review-check.py --record 761ee96eaefbd524 --note "fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd)"
python3 scripts/bot-review-check.py --record 10a959f73f046d9c --note "fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd)"
python3 scripts/bot-review-check.py --record 093ddc8f8923f7dc --note "fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd)"
python3 scripts/bot-review-check.py --record 10e24240f3e51195 --note "fixed-in-v2（r85 triage）：0005:39 devm_regulator_get_enable(dvdd)"

# --- aw88461-followup-20261210（21）Medium 9 / Low 5
python3 scripts/bot-review-check.py --record 00835cc4d3182d6c --note "fixed-in-v2（r85 triage）：0002 删全部 I2SEN 动作（cover: the driver no longer writes it）"
python3 scripts/bot-review-check.py --record 04edf63c2c011e50 --note "fixed-in-v2（r85 triage）：0003:72 shutdown 无 RSTN 走 stop() 全序列"
python3 scripts/bot-review-check.py --record 5beba0212bc04c4e --note "fixed-in-v2（r85 triage）：0003:72 shutdown 无 RSTN 走 stop()"
python3 scripts/bot-review-check.py --record 71870599961db34b --note "fixed-in-v2（r85 triage）：0003:72 shutdown 无 RSTN 走 stop() 不断功放"
python3 scripts/bot-review-check.py --record 8fa43e8840870825 --note "fixed-in-v2（r85 triage）：0003:72 stop() 经 aw88461_down() 落 powered=false，不再 stale"
python3 scripts/bot-review-check.py --record a84471dde07123d9 --note "fixed-in-v2（r85 triage）：0002:38/63 删 AW88461_I2SEN 定义与唯一写入点"
python3 scripts/bot-review-check.py --record ae0d31cce0e1438e --note "fixed-in-v2（r85 triage）：0003:60/72 devm_gpiod_get_optional + 无 RSTN 走 stop()"
python3 scripts/bot-review-check.py --record ecc029b1db574b2f --note "fixed-in-v2（r85 triage）：0003:60/72 无 RSTN 走 aw88461_stop()"
python3 scripts/bot-review-check.py --record 845b7bfa5ee40103 --note "fixed-in-v2（r85 triage）：v2 不动 Kconfig（cover: The FW_LOADER change is gone）⇒ select FW_LOADER 保留"
python3 scripts/bot-review-check.py --record 28d3d09862ec5252 --note "fixed-in-v2（r85 triage）：0002:38/63 删 AW88461_I2SEN 定义与唯一写入点"
python3 scripts/bot-review-check.py --record 8594e999b7458c24 --note "fixed-in-v2（r85 triage）：0001:14 Fixes: 2f1e8c7f7cd3（binding）"
python3 scripts/bot-review-check.py --record a1c17cc6cc4cd474 --note "true-open（r85 triage）：0006 无 ^Fixes:（grep=0）而它改已入树音量控件 ⇒ 按 PLAN.md §3-4 仍需判后补"
python3 scripts/bot-review-check.py --record c96a9cbf9fc2aa26 --note "fixed-in-v2（r85 triage）：0002/0003/0004 各带 Fixes: e316e097ee60"
python3 scripts/bot-review-check.py --record cbc04d1ed34820a1 --note "fixed-in-v2（r85 triage）：落点随 followup 撤回，0007 enum aw88461_delay_us 取代；树内无 TXEN 延迟宏"

# --- wl2868c-v12-20261117（11）
python3 scripts/bot-review-check.py --record 2262f90e1d30ec2e --note "fixed-in-v2（r85 triage）：v12-0002:384-385 按 SYS_EN 播种 chip->enabled；同 hunk 已有台账行 e96bd28045553020"
python3 scripts/bot-review-check.py --record c8452071bb9be615 --note "fixed-in-v2（r85 triage）：v12-0002:291 devm_regulator_get_enable_optional(dev,vsys)，reset 释放前调 control supply"
python3 scripts/bot-review-check.py --record 8bf1414f6c0cff8f --note "fixed-in-v2（r85 triage）：v12-0002:198-208 先 regmap_write 成功再提交 chip->enabled"
python3 scripts/bot-review-check.py --record 571f968ae7353f00 --note "fixed-in-v2（r85 triage）：v12-0002:160-176 enable() 整写 0x0e 且只带消费者位"
python3 scripts/bot-review-check.py --record e07a23f8164e13bd --note "fixed-in-v2（r85 triage）：v11/v12 只含 binding+driver，骨架板 DTS 已拆进 elden-dts（台账 17fc56f3/f54b16f 已记）；elden-dts 面未复验"
python3 scripts/bot-review-check.py --record b054414e0b6b4846 --note "dup-of 85e4f65ca7c766d0（r85 triage）：同系列 191792 线程已登记，解 QP 后全文逐字相同（ratio 1.0），仅 bot_mid 不同"
python3 scripts/bot-review-check.py --record 78bd02d0207d48d3 --note "dup-of ca1f8a81a279f37f（r85 triage）：191792 线程已登记，解 QP 后全文逐字相同（ratio 1.0）"
python3 scripts/bot-review-check.py --record 90156b3e61d89bcf --note "dup-of 17fc56f36366ec51（r85 triage）：同结论已登记（12-06 系列已拆开），措辞不同（ratio 0.74）"
python3 scripts/bot-review-check.py --record c320e94c7df98ce3 --note "true-open（r85 triage）：落点已迁 elden-dts，但现树板 DTS wl2868c 无 vsys/vin7-supply（grep=0）⇒ 未消"
python3 scripts/bot-review-check.py --record 01c9f609f93e283e --note "true-open（r85 triage）：现树 sm8750.dtsi 仅 cci1（:3396）无 cci2 ⇒ omission 未消，落点在 SoC dtsi/elden-dts 面"
python3 scripts/bot-review-check.py --record 68d8fceb756c2219 --note "true-open（r85 triage）：落点已迁出本系列，CCI sleep pinctrl 是否仍 mux 到 gpio 未复验（bot 无详情段）"
```

**执行后自检**（父会话跑）：`python3 scripts/bot-review-check.py --offline --series-dir patches/upstream` ⇒
未处理应为 **0**（36 条全部有 `key` 命中；`--json` 里每条 `handled=true`），rc 由「未核 6」决定 = **2**。
若仍见未处理，先查是否 `--done-ledger` 指错文件（默认 `versions/bot-review-handled.tsv`）。

---

## 7 残留风险 / 未证实 / 建议

| # | 项 | 状态词 | 说明 |
|---|---|---|---|
| 1 | `726fd928616e9709`（V1 ACF profile match）**bot 说法对不对** | **未核实** | 本轮只证「v2 没动那段」，没证「bot 的 V1 布局论断成立或不成立」。要真判需读 `aw88395` 的 V1/V2 hdr 布局与 `prof_name_list` 填充路径。 |
| 2 | `68d8fceb756c2219`（CCI sleep pinctrl mux 到 gpio） | **未复验** | 该封 bot 信只有一行 bullet、无详情段；现树 `sm8750.dtsi` 无 `cci*_sleep` 节点可对照 ⇒ 记为 true-open，不猜。 |
| 3 | `wl2868c` 的 3 条「真 backlog」实际落点 | **未证实** | 内容在**现树**仍成立，但落点已迁 `elden-dts` / 上游 `sm8750.dtsi`（不属 wl2868c 系列）。真处置应挂到 `elden-dts` 面，本 lane 无写面权，只登记不改件。 |
| 4 | `--record` 只写 `key/-/-/note/日期` | **已确认** | 脚本固定写 5 列、第 2 列恒 `-`（`scripts/bot-review-check.py:2123` 的 `"%s\t-\t-\t%s\t%s\n"`），所以本轮 36 条登记后**系列列会是空的**（台账 192 行里已有 93 行同形，属既有口径）。想在系列面聚合的人只能靠 note 前缀，故 note 里都带了 `v2 000X` / `v12-000X` 指针。 |
| 5 | 未核 6 条 | **既有口径** | `aw86927-v5-prep`、`aw88461-followup` 的 `SENT.md` 聚合 MID 在 lore 是 404（不是没有回帖）；4 个系列取不到 MID。与 36 条无关，本轮不动。 |
| 6 | todo-sweep §0 的读数 | **已证不符** | 见 §2；建议就地在 todo-sweep 改数字，不必开 `PITFALLS`（不是门面缺陷）。 |
| 7 | 本文件暂时是 reports 孤儿 | **待父会话补指针** | `python3 scripts/reports-orphan-check.py --check` 现报 `[all] ORPHAN=1 bot-review-triage-r85-20261212.md`（此前 0 孤儿）。`reports/README.md` 不在本 lane 写面 ⇒ 没改；修见下方一行。 |

**补指针 No.7 的具体一行**（`reports/README.md` 年表，照 `iio-rate-and-phoc-inputbloat-20261212.md` 的格式，见该文件 `:2076`）：

```
- bot-review-triage-r85-20261212.md — bot-review「未处理 36」三态判定（真 backlog 7 / 已处理未记账 26 / key 漂移 3） — 20261212（lane G3）
```

加完 `python3 scripts/reports-orphan-check.py --check` 应回到 `[all] ORPHAN=0`。

**建议下一步**（父会话裁）：

1. 先执行 §6 的 36 条 `--record`，复扫确认「未处理 36 → 0」；这是把 round-6.2 那条「读数冲突」收口的唯一机械动作。
2. 真 backlog 7 条分流：**aw88461 4 条**（TOCTOU / V1 ACF / imply / 0006 的 Fixes）进 `aw88461-v2-20261220/PLAN.md` §3 的销账表（v2 12-20 才发，来得及）；
   **wl2868c/elden-dts 3 条**（cci2 omission / supplies 不全 / CCI sleep pinctrl）单独挂 `elden-dts` 面，别混进 wl2868c 系列（它已经没有 DTS 了）。
3. 若要把「已备料未投递 ⇒ 相关 High 不登记」当门面缺陷，应改的是 `bot-review-check.py` 的 note 口径（或给台账加一列「落点系列」），
   不是本轮 36 条本身 —— 本轮已证明它们**全部**可以在不投递的前提下判死。

---

## 附：本 lane 产物清单（`out/botreview-r85/`）

| 文件 | 内容 |
|---|---|
| `offline-scan.txt` / `.err` / `.rc` / `.json` | 离线复现读数（stdout 全文 / stderr 255 行 `[缓存] age=…` / `rc=1` / 173 条结构化结论） |
| `realscan.txt` / `.err` / `.rc` / `.time` | 真扫读数（`cache=29 net=226 sent-record=82`、`rc=1`、墙钟 10 m 34 s） |
| `key-migration-audit.txt` / `.err` | `--key-migration-audit` 全量（177 行）与「仅旧口径兑住 0」汇总行 |
| `findings/<系列>-<key>.txt` | 36 条（+ 已处理条目）**解 QP 后**的 bot 原文与详情段，169 个文件 |
| `findings-all.txt` | 上述的合集（按系列/key 分段，676 行） |
| `extract_findings.py` | 从 `~/.cache/bot-review-check/*.mbox.gz` 还原未截断原文的只读脚本（可重跑） |

---

## 附：父会话执行结果（第八十六轮，2026-12-12 14:0x CST）

> 写面 = `versions/bot-review-handled.tsv`（唯一 SSOT 写入）+ 本节；原始读数 `out/botreview-r86-realscan.txt`。

| 步 | 读数 | 说明 |
|---|---|---|
| 执行 §6 的 36 条 `--record` | 台账 **194 → 266 行**（+72） | **发现重复**：前一会话已按同一清单补记过 36 行（未提交），本轮再跑一次 ⇒ 36 个 key 各出现两次 |
| 去重 | **266 → 230 行**（194 + 36），`uniq -d` 现查 **0** | 按「首列 key 保留首次出现」`awk '!seen[$1]++'`；备份 `/tmp/bot-handled-before-dedupe.tsv` |
| 离线复扫 | **未处理 0（High 0 / Medium 0 / Low 0 / [-] 0）**、未核 6、`rc=2` | `python3 scripts/bot-review-check.py --offline --series-dir patches/upstream` |
| 在线真扫（`--cache-ttl 1800`，间隔 ≥30 min） | **未处理 0**、未核 6、未投递 27、结论 173 条（High 39 / Medium 84 / Low 46 / [-] 4）、`rc=2` | `out/botreview-r86-realscan.txt`；84 个目标 |

**未核 6 条的口径（不是「有机器人回复没处理」）**：`aw88461-followup-20261210` 与 `wayland-navigation-intent-20261129` 的 SENT/issue 稿 MID 在 lore `http=404`/empty body（未进归档或归档路径不同）；`board-dts-pending-20261202` / `elden-dts-v13-20261209` / `m8-mdss-v6-20261220` / `nt36536-reset-optional-20261208` 系列目录**没有 MID 也没发过**（v13 未投、M8 12-12 事故后以 v7 已投但目录无 logs/sent-*）。⇒ 未核归因是「台账/MID 缺失」而非扫描失败，处置留给下一轮补 `SENT.md`/`logs/sent-*`。

**结论**：bot-review 这条待办（todo-sweep §1 lane G3 的机械动作）已收口 —— 未处理 36 → 0（离线与在线同读数），`rc=2` 只剩上述 6 条 MID 缺失口径。
