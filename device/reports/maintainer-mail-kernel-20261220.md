# 内核上游「维护者/邮件列表新回复」现查报告（2026-12-20 04:1x–04:3x UTC）

> **性质**：只读侦查。本子代理未发起任何外发动作（未发信、未回帖、未改 `versions/`、未改共享文档、未碰设备）；文中出现的 `Result: 250` 均为前序已发件（aw88461 v2 等）的既有记录引用，不是本子代理动作。
> **时间盒**：2026-12-20 04:18Z 起 ~20 min。快照时刻 = **2026-12-20T04:36Z**（INBOX 最新一封到达 = 03:16:11Z，其后 04:36Z 复扫无新件）。
> **数据面**：UESTC IMAP（`scripts/mailctl.py --account ustc`，BODY.PEEK 只读）+ patchwork REST API + `scripts/comm-monitor.py --since 2026-12-17T00:00:00Z` + lore（`mailctl lore-search`，Anubis PoW 通道；裸 GET lore 仍 403）。
> **口径提醒**：`TASKS/UPSTREAM.md` §7 的「是否已合并」三条限定仍生效（patchwork `commit_ref` 空不构成未合入证据）；本报告只报「邮箱/lore/patchwork 现查读数」。

---

## §0 结论数字

| 读数 | 值 | 复现 |
|---|---|---|
| 窗口内 INBOX 邮件（到达 ≥ 2026-12-17T00:00Z） | **1209** 封（机器人 85 / 非机器人 1124） | `python3 scripts/mailctl.py --account ustc --json inbox --days 5 --limit 3000` → 本地按 INTERNALDATE 过滤 |
| 窗口内 Junk 邮件（≥12-17） | **87** 封（**0 封**命中我方任一对象关键词；无维护者回信落垃圾箱） | `mailctl ... --mailbox "Junk E-mail"` |
| **直接发给我方**（To/Cc 含 `xiaqinghuan`，非本人）且 ≥12-17 | **14** 封 = **真人维护者/评审 2 封** + 自动件 12 封（sashiko 7、bluez.test.bot 2、Patchwork 1、校内教务 2） | `comm-monitor.py` mail 面 `self_in_to_cc=true` 行过滤 |
| **新的维护者/评审真人回复** | **2 封**：**Thinh Nguyen**（2026-12-18T00:22:31Z，dwc3 v17 线程）＋ **Bryan O'Donoghue**（2026-12-18T11:23:40Z，camss csid v3 线程） | `out/.../bodies/15212.eml`、`15381.eml` |
| **对方线程内有实质新进展** | Bryan 那封 = 报 `camss-next` 合并冲突并指 `e7c03fedf123a` 已覆盖 ⇒ 我方 12-18T15:14:17Z 已回「drop、不出 v4」（**已结项，无新动作**）；Thinh 那封 = 要求 **v18 投列表 + Cc 新驱动/binding 维护者 + host/device 两 role 均实测**，并点名「回复别用 agent 输出」（**阻塞在物理 OTG 实测**） | `out/.../bodies/15212.eml`、`15381.eml`；§1 M3 行 |
| **新到的机器人评审（需 triage）** | **3 封 sashiko，全部打在 aw88461 v2（12-20T03:12/03:14/03:16Z）**：03/11 `Medium`（无 RSTN 时跳过软复位）＋`Low`（probe 仍睡 3ms）；06/11 `Low`（缺 `Fixes:`）；07/11 `Low`（延迟枚举命名未表意）。**02:5x 的 `reports/pending-upstream-mail-20261220.md` 之后才到，尚未 triage** | `out/.../bodies/15916.eml`、`15917.eml`、`15918.eml` |
| 其余在飞对象 | **无新真人回复**（Marco Giunta / Mark Brown / Luiz / Marcel / Konrad / Krzysztof / Bjorn / Dmitry / Kees 在 12-17→12-20 窗口内**没有**任何针对我方对象的回信） | §1 逐行；`out/.../our-objects-since-1217.txt` |
| aw88461 v2 lore 归档 | **已确认 12/12 封在档**（此前 `SENT.md` 写「待确认」）＋3 封 sashiko 回复在档；patchwork series **1249172**（11 枚，`state=new`，`commit_ref=None`） | `out/.../lore-search-aw88461v2.txt`、`out/.../pw-series-aw88461.json` |

**最紧急动作（按急迫序，全部为「只读结论 → 交父代理裁决」，本报告未执行任何动作）**：
1. **aw88461 v2 的 3 封 sashiko 尚未 triage**：其中 1 条 `Medium`（`aw88461_recover()` 在 `amp->reset == NULL` 时连 `AW88461_SOFT_RESET` 软复位也跳过 ⇒ 粘滞 SYSST 位不清、后续 `start()` 一直 `-EIO`）需判「成立/可拒」，并按 §7 口径在下一封回信/馆藏件前定夺（**是否要发 v3 由父代理/用户裁；12-20/12-21 已有排期冲突**）。
2. **dwc3 v18 仍卡在物理 OTG 双口 host-role 实测**（Thinh 12-18 原话要求在投 v18 前「tested in both host and device roles」）；此外其「please review your replies yourself / agent output wastes reviewers' time」是对回复文风的点名，后续回信措辞需人工过一遍。
3. **wcn7861 v6 无维护者回复**（Luiz/Marcel 静默，sashiko 1 条 Medium 已在 SENT.md 逐条反驳、不判新动作）；且 **`TASKS/UPSTREAM.md` §7 WCN7861 行仍写 v5 为最新代次，实际 v6 已于 12-17T00:45:29Z 实发**（文档漂移，本轮未改共享文档）。

---

## §1 逐对象表

（UTC 时刻；MID 均为我方发送件/对方回复件的 `Message-ID`；「无新回复」= 窗口 12-17T00:00Z→12-20T04:36Z 内该线程无真人维护者/评审来信，且 patchwork 无新人类 comment）

| 对象 | 最新我方投递（UTC + MID） | 维护者最新回复（谁/日期/要点/MID 或 URL） | 状态判定 | 建议下一步（只读建议） |
|---|---|---|---|---|
| **aw88461 v2**（M4-a′，11 枚） | **2026-12-20T03:05:50Z**，cover `<20261220030550.1032198-1-xiaqinghuan@mail.ustc.edu.cn>`（12/12 `Result: 250`，`versions/send-log.tsv` 末行；series 1249172） | **无真人回复**（Marco Giunta 0 封、Mark Brown 0 封；broonie 窗口内唯一一封是无关的 rt721-sdca）。**机器人 3 封 sashiko**（12-20T03:12/03:14/03:16Z，MID `sashiko-outbox-280069/280074/280078@kernel.org`，已存 `bodies/1591{6,7,8}.eml`）：③`Medium` recover() 跳软复位；③`Low` probe 无 GPIO 仍睡 3ms；⑥`Low` 缺 `Fixes: e316e097ee60`；⑦`Low` `AW88461_1000_US` 之类名字只表数值不表用途 | **等评审 + 新机器人需 triage**；lore 12/12 在档（已纠正「待确认」） | 先「只读 triage 3 封」：判 Medium 是否成立（若成立 → 记录为 v3 候选，不抢 12-21/12-22 日位）；其余两条 `Low` 多为口径题。**P02（promise-ledger）可结清**（有 SENT+sent-log 证据） |
| **wcn7861-bt v6**（单枚；v5 之上再改） | **2026-12-17T00:45:29Z**，`<20261217004529.1011194-1-xiaqinghuan@mail.ustc.edu.cn>`（1/1 250，`SENT.md`；series 1246107） | **无真人回复**（Luiz 83 封全是自家 btintel/BlueZ 帖，无 WCN7861；Marcel 0 封）。机器人：sashiko `2026-12-17T00:55:07Z` `<sashiko-outbox-274290@kernel.org>`（1 Medium 同 v5 论题，SENT.md 已逐条反驳）＋ bluez.test.bot `2026-12-17T03:29Z` 全 PASS | **等评审（无新回复）**；patchwork 395 `state=new` / 429 `needs-ack` / 92 `handled-elsewhere`，`commit_ref=None`；lore 1+1 在档 | 不动；**`TASKS/UPSTREAM.md` §7 该行需更新为 v6**（文档漂移，待父代理处理） |
| **dwc3 v17（M3）** | v17 **2026-11-30T01:26:03Z**（series 1226128，cover `<20261130012601.189458-1-...>` 见 `pw-series`；v18 未发、cover 带 `@@HOST_ROLE_TEST@@` 占位） | **Thinh Nguyen 2026-12-18T00:22:31Z**（到达 00:23Z）`<ayR69kwk7o5kTlHi@vbox>`（`bodies/15212.eml`）：①「I can't review commits in your local tree. Post v18 to the list, Cc the appropriate maintainers for the new driver and binding, and make sure it's tested in both host and device roles.」②「Also, please review your replies yourself. Responding to review with agent output wastes reviewers' time.」 | **已回复需 action（阻塞）**：v18 投递前必须完成 host+device 两 role 实测；v17 patchwork comment 0 | 按 `reports/dwc3-v18-host-role-test-plan-20261218.md` 等物理 OTG 实测窗口；填 cover 占位 → send-gate check/request；不单独回信（Thinh 已明示「Post v18 to the list」） |
| **camss csid v3（M4-c）** | **2026-12-16T04:23:10Z** `<20261216042310.3583631-1-xiaqinghuan@mail.ustc.edu.cn>`（2/2 250；series 1244927，patch 15095589） | **Bryan O'Donoghue 2026-12-18T11:23:40Z** `<7b8b55ab-2e62-40fb-b838-47783a91ce26@linaro.org>`（`bodies/15381.eml`）：贴 `camss-next` 合并冲突，并 `git show e7c03fedf123a`（Robert Ijtsma, 11-24，`Reviewed-by: Loic Poulain / Bryan O'Donoghue`）证同题已入树；patchwork comments 3 条（12-16 Bryan、12-18 Bryan、12-18 我方确认 drop） | **已闭合（撤回件，无新动作）**：我方 12-18T15:14:17Z 已回 `<179760685730.2015804.7178522551124367482@mail.ustc.edu.cn>`「v3 is a duplicate … Please drop it, no v4 is needed」 | 无（不投 v4）；结论已与 `TASKS/UPSTREAM.md` §7 M4-c 行一致 |
| **m8-mdss v8**（4 枚） | **2026-12-18T04:32:40Z** `<20261218043240.1908744-1-xiaqinghuan@mail.ustc.edu.cn>`（4/4 250） | **无真人回复**（Rob Clark/Konrad/Krzysztof/Dmitry 窗口内均无针对该线程的回信）。sashiko 3 封 `2026-12-18T04:42/04:46Z`（`sashiko-outbox-276707/276709/276733`）**已在 12-18 triage**（`reports/m8-v8-sashiko-triage-20261218.md`）；patchwork 15105554 → `state=new`，`commit_ref=None`；lore 4+3 在档 | **等评审（无新回复）**；v9 备料未外发（最早 12-25+，受 12-20..24 日位占用） | 保持 v9 备料；不要因「无回复」再 ping（v8 才投 2 天） |
| **elden-dts v13**（M3-DTS，`&iris{okay}`） | 未投（排 2026-12-21 日位；上一版 v10 2026-11-26T05:20:57Z，series 1222902；v7 patch 14991580 `in-next` `commit_ref=ca0eb21c2777`） | **无新回复**（窗口内 Konrad/Krzysztof/Bjorn 均无针对 elden 线程的来信；`comm-monitor` actionable 里无） | **无新回复**；板 DTS+binding 已在 Bjorn `qcom-arm64-for-7.5-2`（12-11 内容级复核） | 按 §7 排期 12-21 当日 `send-gate.sh check --series ... --base ca0eb21c2777`；T140 reply-konrad 仍待排（12-25+） |
| **aw86927 / aw86937 v5**（G-E2，6+1 枚） | **2026-12-08T00:39:38Z** `<20261208003938.641444-1-xiaqinghuan@mail.ustc.edu.cn>`（7/7 250；series 1235111，patch 15065049/15065044/15065048/15065045 `state=new` proj 17） | **无新回复**（Dmitry Torokhov 122 封窗口内全是自家 `v16 70/70` CPR3 系列与回复，无 aw86927；sashiko 仅 12-08 一条已 triage） | **无新回复**；台账 `B15` 测试者回信排期到期日 = 2026-12-20（**今日**，`TASKS/UPSTREAM.md` §7 G-E2） | 父代理核：B15 到期日今日是否要动作（本报告不代判；v5 静默 12 天） |
| **camss series v2（M4，Loic 面）** | 2026-10-31T04:11:54Z（series 1197609；ping-03 2026-12-14T00:44:42Z，`send-log`） | **无新回复**（Loic Poulain 窗口内 1 封在 Junk，主题为他人补丁；无 camss 回复） | **无新回复**（等 Loic） | 不动；按 r59 口径等 Loic 触发 |
| **pstore/ram v1（M11）** | **2026-11-16T04:00:49Z** `<20261116040049.434247-1-xiaqinghuan@mail.ustc.edu.cn>`（2/2；`patches/upstream/pstore-ram-initrd-overlap-20261116/logs/40-sent.txt`） | **无新回复**（Kees Cook 窗口内 9 封，主题为 binfmt_elf / userns / exec / mmap / MDWE / usercopy，**无 pstore**；linux-fsdevel 无） | **无新回复**；patchwork 状态**未证实**（见 §3） | 12-23 日位是 ping-08 第二封 ping（末封），按 CALENDAR 走 |
| **battmgr v3（M2 A2）** | **2026-11-29T09:19:17Z** `<20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn>`（series 1225626，patch 15033869；`commit_ref=None`） | **无新回复**（linux-pm 无；sre/konrad 无） | **无新回复** | 12-24 日位 ping-01 第二封 ping（末封） |
| **q6apm qdsp6 检查返回值** | 未投（排 2026-12-22 独占日；`patches/upstream/r80-q6apm-check-20261211/`） | 无（未投） | **备料（无新回复）** | 12-22 当日 check/request/approve/send |
| **board-dts-conformance（T82）** | 3 枚 binding 2026-12-02（2 被拒：Luca Weiss 判 bogus / Konrad 判 slop）；examples 备料未投 | **无新回复**（窗口内 Luca 6 封在 Junk 全是他人帖，无针对该系列） | **无新回复（余件未投）** | 无排期 |
| **nt36536 / novatek（T86 / N2 / G-E3）** | v5 2026-12-02T09:10Z / panel v3 2026-12-02T09:09Z | **无新回复**（Dmitry/linux-input 无） | **无新回复** | 无排期（等 H5 evtest） |

> 注：`aw88461` 前代（v1 10 枚，12-11T03:58Z）在 patchwork 全 `superseded`，已被 v2 取代。

---

## §2 邮件箱扫描（窗口、分类、关键件）

**窗口**：到达时间（INTERNALDATE）≥ **2026-12-17T00:00:00Z** → 快照 **2026-12-20T04:36Z**。
**命令**（全部只读 BODY.PEEK）：
```
python3 scripts/mailctl.py --account ustc --json inbox --days 5 --limit 3000 > out/maintainer-mail-20261220/kernel/inbox-ustc-3000.json
python3 scripts/mailctl.py --account ustc --json inbox --days 5 --limit 2000 --mailbox "Junk E-mail" > out/maintainer-mail-20261220/kernel/junk-ustc.json
python3 scripts/comm-monitor.py --since 2026-12-17T00:00:00Z --json > out/maintainer-mail-20261220/kernel/comm-monitor-20261220.json
```

- **INBOX**：窗口内 **1209** 封（机器 85 / 非机器 1124），到达范围 12-15T00:04+0800 → **12-20T11:16:11+0800（= 03:16:11Z）**。注意：`--limit 300` 会截断 **最新**（IMAP 检索按 UID 升序），本轮已用 `--limit 3000` 重拉（`inbox-ustc.json` 是首次被截断的对照样本，**不用于结论**）。
- **Junk E-mail**：窗口内 **87** 封；命中我方对象关键词 = **0**；发送人 top = Dmitry Baryshkov（54，v16 系列）/ GitHub / Luca Weiss（6）/ Nabige Aala（5）… → **无我方线程回信落垃圾箱**。
- **Sent Items**：`comm-monitor` 读数 26 封（12-16 起），含我方 `reply-camss-dup`（12-18T15:14:17Z）与 aw88461 v2（12-20T03:05Z）。
- **直接发给我的非本人邮件（To/Cc 含 xiaqinghuan）≥12-17 = 14 封**，完整清单：

| 到达(UTC) | 发件人 | 主题/对象 | MID | 类别 |
|---|---|---|---|---|
| 12-17 00:55 | sashiko-bot@kernel.org | Re: [PATCH v6] wcn7850-bt WCN7861 fallback | `<sashiko-outbox-274290@kernel.org>` | 机器人（AI 评审，1 Medium） |
| 12-17 03:29 ×2 | bluez.test.bot@gmail.com | RE: [v6] wcn7850-bt WCN7861 fallback | `<6b23572b.ea38d9df.1aaab.adeb@mx.google.com>` | 机器人（全 PASS） |
| 12-17 09:39 | 教务系统 jw@ustc.edu.cn | 大研答辩通知 | `<6B23ADB5.5FEF86.49362@ustc.edu.cn>` | 校内（非上游） |
| **12-18 00:22** | **Thinh Nguyen** | **Re: [PATCH v17 0/3] dwc3 two connectors** | **`<ayR69kwk7o5kTlHi@vbox>`** | **真人·维护者** |
| 12-18 04:42 ×2 / 04:46 | sashiko-bot@kernel.org | Re: m8-mdss v8 2/3、3/3、1/3 | `sashiko-outbox-276707/276709/276733@kernel.org` | 机器人（已 triage） |
| 12-18 07:31 | 教务系统 | 大研答辩安排 | `<6B24E13D.616ED7.49362@ustc.edu.cn>` | 校内 |
| **12-18 11:23** | **Bryan O'Donoghue** | **Re: [PATCH v3 1/1] camss csid unwind** | **`<7b8b55ab-2e62-40fb-b838-47783a91ce26@linaro.org>`** | **真人·评审** |
| 12-18 11:46 | Patchwork patchwork@linuxtv.org | [linux-media] Patch notification: 1 patch updated | `<179759438463.559...@1ecd77d1ffd2>` | 通知（camss v3 冲突） |
| 12-20 03:12 / 03:14 / 03:16 | sashiko-bot@kernel.org | Re: aw88461 v2 07/11、06/11、03/11 | `sashiko-outbox-280069/280074/280078@kernel.org` | 机器人（**未 triage**） |

**关键件要点（原文摘录已存 `out/maintainer-mail-20261220/kernel/bodies/`）**
1. **Thinh 12-18**（`15212.eml`）：「Post v18 to the list, Cc the appropriate maintainers for the new driver and binding, and make sure it's tested in both host and device roles.」+「Also, please review your replies yourself. Responding to review with agent output wastes reviewers' time.」
2. **Bryan 12-18**（`15381.eml`）：冲突 diff（`<<<<<<< HEAD … csid_index(csid) …`）＋ `git show e7c03fedf123a`（Robert Ijtsma, 「media: qcom: camss: csid: release parent device on power-on failure」，`Reviewed-by: Loic Poulain / Bryan O'Donoghue`，`Signed-off-by: Bryan O'Donoghue`）。→ 与此前 12-18 的重复判定一致。
3. **sashiko 12-20 三封 aw88461 v2**（`15916/15917/15918.eml`）：
   - `03/11`：`[Medium]` `aw88461_recover()` 在 `!amp->reset` 时直接 `aw88461_down(-EIO)`，但 `aw88461_apply_seq()` 里本已有 `AW88461_SOFT_RESET (0x55aa)`，应保留软复位恢复路径；`[Low]` probe 里 `devm_add_action_or_reset()` + `usleep_range()` 在无 GPIO 时白睡 3.0–3.7 ms。
   - `06/11`：`[Low]` 建议加 `Fixes: e316e097ee60 ("ASoC: codecs: aw88461: add the Awinic AW88461 speaker amplifier driver")`。
   - `07/11`：`[Low]` `enum aw88461_delay_us` 的 `AW88461_1000_US` 等只重复数值、不表用途（`usleep_range` 仍留 `+200/+500` 字面量）。
4. **sashiko wcn7861 v6**（`14822.eml`）：`[Medium]` `qcom,wcn7861-bt` 以 `qcom,wcn7850-bt` 作 fallback + 强制 `firmware-name` 双项 —— `SENT.md` 记为 v5 复评同题、已逐条反驳，无需 v7。
5. **bluez.test.bot wcn7861 v6**（`14842.eml`）：CheckPatch/VerifyFixes/GitLint/Build 等全 PASS（PW series 1246107）。

---

## §3 无法确认项与复现命令

| 项 | 状态 | 原因/证据 |
|---|---|---|
| lore 裸 GET（线程页/`/raw`） | **403 Forbidden**（本轮 3 条 URL 均 403，nginx 页） | `curl -s -o /dev/null -w '%{http_code}' https://lore.kernel.org/all/<mid>/` → 403（12-20T04:33Z）。**替代通道 = `mailctl.py lore-search`**（Anubis PoW，`/tmp/lore-cookies.txt`），本轮 rc=0 且拿到时间戳，故 aw88461 v2 / wcn7861 v6 / m8 v8 / camss v3 / dwc3 v17 的归档结论是**直接证据**；但 lore 上「新回复」的完整性只能靠 `lore-search` 与邮箱互证，**不能**宣称穷尽全站。 |
| pstore v1 的 patchwork 状态 | **未证实** | `project=201&q=...`（`skip+zones` / `pstore%2Fram` / `initrd_phys_range`）均无 `xiaqinghuan` 命中；`q=xiaqinghuan` 在该 API 上返回空（`q` 只搜 subject 类字段，不搜 submitter）。`TASKS/UPSTREAM.md` §7 M11 行照旧。 |
| patchwork 的 `state`/`tags`/`commit_ref` | **按 §7 三条限定只作弱证据** | 例：wcn7861 v6 在 395 `new`、429 `needs-ack`、92 `handled-elsewhere`（同 patch 三 project 三状态）；aw88461 v2 12 枚 `new`、`commit_ref=None`，但 `TASKS/UPSTREAM.md` 已记 v3 两枚 `accepted`+可取件 —— 与既有口径一致。 |
| 「已合入 mainline/linux-next」 | **未查**（超时盒内未做） | 本轮只做邮箱/patchwork/lore；如需「新合入」结论，需另跑 mainline + linux-next 内容级复核（按 §7 三条限定）。 |
| 更晚于 03:16:11Z 的 sashiko 复评 | **未知** | 04:36Z 复扫（`inbox-ustc-dec20-recheck.json`）INBOX 最新到达仍是 03:16:11Z；aw88461 v2 共 11 枚，sashiko 通常逐枚打分，**后续可能继续来**（aw88461 之前的 triage 口径即每枚 1–2 封）。 |
| Outlook 账号 | **未扫** | 本轮只扫 USTC（我方内核上游投递全部走 USTC）；`--account outlook` 走 himalaya，时间盒内未用。 |

**复现命令（只读，逐条可直接跑）**
```bash
cd /home/xuqianhui/y700-elden
# 1) 邮箱（注意 --limit 必须大于窗口邮件数，否则截掉最新）
python3 scripts/mailctl.py --account ustc --json inbox --days 5 --limit 3000 > /tmp/inbox.json
python3 scripts/mailctl.py --account ustc --json inbox --days 5 --limit 2000 --mailbox "Junk E-mail" > /tmp/junk.json
# 2) 逐对象/维护者筛选（本轮脚本，可复核）
python3 out/maintainer-mail-20261220/kernel/triage.py | head -60
# 3) 7 面巡检（含 mail 面 self_in_to_cc / lore 面）
timeout -k 5 200 python3 scripts/comm-monitor.py --since 2026-12-17T00:00:00Z --json > /tmp/comm.json
# 4) patchwork API（q 必须带 project 或 series）
curl -s 'https://patchwork.kernel.org/api/1.2/series/?project=121&q=aw88461&per_page=30'
curl -s 'https://patchwork.kernel.org/api/1.2/patches/15105554/comments/'   # m8 v8 3/3
curl -s 'https://patchwork.kernel.org/api/1.2/patches/15095589/comments/'   # camss v3
# 5) lore 归档（裸 GET 403 → 走 PoW 封装）
python3 scripts/mailctl.py lore-search "20261220030550.1032198"   # rc=0，12 命中 + 3 sashiko
```

---

## §4 证据文件清单（全部位于 `out/maintainer-mail-20261220/kernel/`）

| 文件 | 内容 |
|---|---|
| `inbox-ustc-3000.json`（+ `.err`） | **主证据**：INBOX 窗口全量（days=5，limit=3000，2364 行，含 12-17 以后 1209 行） |
| `inbox-ustc-dec20-recheck.json` | 04:36Z 复扫（days=1，limit=500；确认最新到达 = 03:16:11Z） |
| `inbox-ustc.json`、`inbox-ustc-all.json` | 首次 `--limit 300` 的截断样本（**偏差样本，仅对照**） |
| `junk-ustc.json`（+ `.err`） | Junk E-mail 窗口（174 行，≥12-17 87 行；0 命中我方对象） |
| `since-1217-utc.tsv` | 窗口内 INBOX 全量的 `arrival_utc / from / subject / msgid` 机查表（1209 行） |
| `our-objects-since-1217.txt` | 按对象关键词筛出的 34 行（OURS/OTHER 标注） |
| `triage.py`、`triage.txt` | 维护者/机器人分类脚本与全量输出 |
| `bodies/15212.eml` | Thinh Nguyen 12-18 回信原文（dwc3 v17） |
| `bodies/15381.eml` | Bryan O'Donoghue 12-18 回信原文（camss v3 冲突+重复） |
| `bodies/15916.eml`、`15917.eml`、`15918.eml` | sashiko 12-20 三封（aw88461 v2 07/06/03）原文 |
| `bodies/14822.eml`、`14842.eml` | sashiko + bluez.test.bot（wcn7861 v6）原文 |
| `comm-monitor-20261220.json`（+ `.err`） | comm-monitor 7 面 JSON（`generated_at 2026-12-20T04:34:38Z`；mail 面 window 1831 行；lore 面 status ok、thread_count 7） |
| `pw-probe.txt`、`pw_probe.py`、`pw_<proj>_<q>.json`、`pw-proj*.json`、`pw-projects*.json` | patchwork 查询原始响应与汇总（148 条我方 2026-11-01 后 patch，去重后按日期排序） |
| `pw-series-aw88461.json` | aw88461 series 列表（含 **1249172** v2 11 枚 + cover URL） |
| `lore-search-aw88461v2.txt` / `-wcn7861v6` / `-m8v8` / `-camssv3` / `-dwc3v17` | lore PoW 检索输出（归档 + 回复时间戳/URL） |

**本轮新增文件**：`reports/maintainer-mail-kernel-20261220.md` + `out/maintainer-mail-20261220/kernel/**`。未改 `versions/`、未改 `TASKS/`、未发信、未回帖、未碰设备。
