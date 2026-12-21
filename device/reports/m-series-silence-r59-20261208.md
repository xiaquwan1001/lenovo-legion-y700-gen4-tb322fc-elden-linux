# Research: M 系列静默天数现查 + 12-09 ping 稿数字核对（r59 lane D，2026-12-07）

**基线时刻 = 2026-12-07T15:00Z**（实际现查窗口 14:0x–15:0x UTC）。取证方法：lore `t.mbox.gz`（curl，默认代理，`timeout -k 30`）取整线程 mbox → 本地解析每封 `From/Date/Message-ID`（脚本 `/tmp/r59-lore/parse.py`，mbox 原始文件留存 `/tmp/r59-lore/*.mbox.gz`）。所有 mbox 下载均 200、非 Anubis 挑战页（含真实信头/正文）。

## Summary
9 条线程逐条现查完：**3 处台账数字已过期或口径错**（M3-DTS 已被 Bjorn 12-04 取件、aw86927 线程今天还有人回帖、M2-U6 已于 12-04 撤回但 M2 行仍写「补 ping 或判废」），M3 的「最后发言我方」应为「最后发言 = sashiko 机器人」。`ping-01-a2-battmgr` 的 FACTS 数字（文件字节数、marker、apply rc、版本号、ping MID 时间戳）**全部仍是真值**；只有叙事句「v3 on the list for a week」和 README 的「维护者 43.5 d 未发言」按发送日（12-09）算已过期，应改口径。

## Findings（静默主表，静默 = 末封时间 → 2026-12-07T15:00Z）

| M 行 | 末条发言者 | 末封时间（lore Date 换 UTC） | 静默天数 | 出处 URL | 台账现写法 | 一致？ |
|---|---|---|---|---|---|---|
| **M2-A2** battmgr v3 | 我方（v3 本体） | 2026-11-29 09:19:17Z | **8.24 d** | `https://lore.kernel.org/linux-pm/20261129091917.1324744-1-xiaqinghuan@mail.ustc.edu.cn`（t.mbox 20 封，末封 = v3） | 「A2 9」（→12-08 口径） | 基本一致（按 12-08 算 ceil=9 ✓；注意首封 ping 11-29T00:39Z **早于** v3 投出，v3 是线程内最后一封） |
| **M2-P3** gamma LUT v2 | 我方（首封 ping） | 2026-11-29 00:39:11Z | **8.60 d** | `…/linux-arm-msm/179591275120.1950387.17579495841689048012@mail.ustc.edu.cn`（mbox 2 封） | 「P3 9」 | 一致（12-08 口径 ceil ✓） |
| **M2-U6** pas DTB-fw | 我方（撤回信） | 2026-12-04 06:30:24Z | **3.35 d**（但已撤回，不计） | `…/linux-arm-msm/179636582424.1319810.274845245692270149@mail.ustc.edu.cn`（mbox 4 封：Gopikrishna 11-27 补丁 → 我方 12-03/12-04 回+撤回） | 「U6 42；补 ping 或判废——到期 12-09」 | **冲突**：台账仍按 v1 投出日计 42 d 并留 ping 动作；`out/mail-20261209/README.md` §0 已记「12-04 已在原线程发撤回信、M1-U6 撤下」。台账该子项应改「已撤回(12-04)，无动作」 |
| **M3** dwc3 v17 | **sashiko 机器人** | 2026-11-30 01:35:30Z | **7.56 d** | `…/linux-usb/20261130012603.189458-1-xiaqinghuan@mail.ustc.edu.cn`（mbox 5 封：4 我方 + 1 机器人） | 「8；最后发言我方 ⇒ 可议 ping」 | 数字一致（12-08 口径 ceil=8 ✓）；**「最后发言我方」错**——末封是 `sashiko-bot@kernel.org`（11-30 01:35Z），我方末封 = v17 3/3（01:26Z） |
| **M3-DTS** elden v10 | **Bjorn Andersson（b4-ty 取件回执）** | 2026-12-04 23:36:31Z（`-0600`） | **2.64 d** | `…/linux-arm-msm/20261126052057.1544590-1-xiaqinghuan@mail.ustc.edu.cn`（mbox 4 封，末封 = `Re: (subset) [PATCH v10 1/2]…`，`b4-ty@b4`） | 「等回复；12；12-10 发 ping」 | **冲突（过期）**：v10 `1/2` 已被 Bjorn 取件（H11 已记 `65f5541` Applied + 12-06 delta 已发）；「12 d 静默 + 12-10 ping」的触发条件已被维护者动作推翻，该行应改「等取件/已部分取件」态 |
| **M4-a / G-E2** aw86927 v4 | **Joonhoe Kim（人类测试者）** | 2026-12-07 05:40:33Z（+0900，**今天**） | **0.39 d** | `…/linux-input/20261124045040.559317-1-xiaqinghuan@mail.ustc.edu.cn`（mbox 10 封；末两封 = Zeknes 12-07 04:33Z、Joonhoe 12-07 05:40Z） | 「14；12-08 发 v4 ping」 | **冲突（过期）**：线程 12-04 起有测试者实质回帖（Joonhoe `Tested-by` 12-04T21:20Z + 今天 2 封后续），H16 已标注「该封已无意义，走台账 B12 撤/改写」——现查证实；12-08 ping-05 **不应发** |
| **M4-c** camss v2 | 我方（12-03 回 Loic） | 2026-12-03 14:37:49Z（+0800） | **4.02 d** | `…/linux-media/20261031041154.308030-2-xiaqinghuan@mail.ustc.edu.cn`（mbox 12 封，末封 = 我方逐条回复） | 「camss 38」 | 口径差异：38 = 自 v2 投出（10-31）计；若按列口径「最新代次/日期→12-08」的「最后发言」实为 12-03（球在 Loic）。ping-03（12-12）仍成立，但触发条件「至 12-09 仍静默」按 4 d 静默口径不成立——**建议触发条件改为「Loic 无回」而非天数** |
| **M6** DSI-PHY v3 | Dmitry Baryshkov（R-b） | 2026-11-27 20:26:47Z（+0200） | **9.77 d** | `…/linux-arm-msm/20261126052049.1544229-1-xiaqinghuan@mail.ustc.edu.cn`（mbox 2 封） | 「9；无外发、等取件」 | 一致（口径=整数天，9 vs 9.77 ✓） |
| **M8** mdss v6 | sashiko 机器人 | 2026-12-02 09:22:34Z | **5.24 d** | `…/dri-devel/20261202090933.3989092-1-xiaqinghuan@mail.ustc.edu.cn`（mbox 6 封：4 我方 + 2 机器人） | 「6；下一轮只读复查线程末封」 | 一致（ceil ✓）；本报告即该「只读复查」的结果：末封机器人、无人类新言 |
| **M11** pstore v1 | 我方（首封 ping） | 2026-11-25 09:07:09Z（+0800） | **12.25 d** | `…/lkml/20261116040049.434247-1-xiaqinghuan@mail.ustc.edu.cn`（mbox 4 封全我方） | 「13」 | 一致（ceil ✓） |
| M10 ADSP fastrpc | —（已 Applied `6b032524be16`） | — | — | 台账/`archive/2026-12-21-old-reports/upstream-status-20261205.md` | 合入✅ | 一致，结项不查 |
| M9 / M9-收口 / M3-6 / M5 / M7 / M12 | 撤回❌ / 已裁 | — | — | 台账 | — | 一致，结项不查 |

（`Date` 头为发件人本地时区，换算 UTC 已逐条核；「一致」按台账列口径「→2026-12-08 取整」评。）

## ping-01-a2-battmgr 稿逐项核对（对照 2026-12-07 现查）

| 稿中数字/陈述 | 判定 | 判据 |
|---|---|---|
| 「v3 has been on the list **for a week**」 | **过期（按发送日）**：v3 = 11-29T09:19Z，12-09 当天 = **10.1 d**（12-06 写稿时 ≈7.0 d，当时为真） | M2A2 mbox 末封 Date |
| 「quiet since **late October**」 | **真值（口径可守）**：线程最后一条非我方发言 = Konrad Dybcio 2026-10-23T13:57:29Z（10-23 共 6 封往返）；此后我方 10-27/10-28/11-29 各封无维护者回 | M2A2 mbox 全 20 封 From/Date 清单 |
| 首封 ping MID `<179591275081.1950356.3705166610865085128@…>`，**2026-11-29T00:39:10Z** | **真值**（mbox 内 Date `Sun, 29 Nov 2026 08:39:10 +0800` = 00:39:10Z） | M2A2 mbox |
| 版本号 **v3**（Subject `[PATCH v3] power: supply: qcom_battmgr…SM8750`） | **真值** | M2A2 mbox 末封 Subject |
| FACTS：torvalds `qcom_battmgr.c` **51 204 B / marker 0** | **真值（12-07 复测同值）** | `timeout -k 30 curl` `https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/plain/drivers/power/supply/qcom_battmgr.c` → `wc -c` = 51204；`grep -c 'QCOM_BATTMGR_SM8750\|sm8750-pmic-glink'` = 0 |
| FACTS：next master **56 351 B / marker 0** | **真值（12-07 复测同值）** | 同上，`…/next/linux-next.git/plain/…` → 56351 / grep 0 |
| FACTS：`git apply --check` **rc=0** | **真值（12-07 复测）**：torvalds 现态文件 → 临时 repo → `git apply --check` 该 v3 patch = 通过（`APPLY-OK`） | 命令见上文 /tmp/r59apply |
| README §1：「v3 静默 **6.7 d**」 | 12-06 时点真值；**12-09 发送时应为 10.1 d**（README 自己声明「真发当天必须当场重跑」） | M2A2 mbox |
| README §1：「维护者自 10-23 未发言 **43.5 d**」 | 12-06 时点真值（=43.6 d）；**12-09 应为 47.0 d** | M2A2 mbox（Konrad 末封 10-23T13:57:29Z） |
| Links：v3 与首封 ping `t.mbox.gz` 200/135 325 B | **真值（mbox 可整取、含 20 封）**，字节数未逐字节比对但线程在档无疑 | 本次 t.mbox 下载 59 525 B（gzip 后），内容完整 |

其余 7 份 ping 稿的「线程锚点」MID/时间戳与本次 mbox 逐条对上（aw86927 的 Joonhoe 12-04T21:20:14Z Tested-by、M6 Dmitry 11-27T20:26:52Z…±5 s、dwc3 v17 11-30T01:26Z、camss Loic 11-02T09:22Z→我方 12-03T14:37Z、pstore ping 11-25T09:07Z、M8 12-02T09:09Z），均为真值。

## 台中若与台账冲突，按现查写的结论（冲突行汇总）
1. **M2-U6**：不是「42 d 静默待补 ping」，是 **12-04 已撤回**（我方末封 12-04T06:30:24Z）——台账 M2 行该子项过期。
2. **M3**：末封 = sashiko 机器人（非我方）；静默 7.56 d 数值本身不变，「最后发言我方 ⇒ 可议 ping」的定性要改成「最后发言 = 机器人」。
3. **M3-DTS**：**已被维护者取件（Bjorn 12-04 b4-ty 回执）**，12 d 静默/12-10 ping 触发条件作废；等 12-06 delta 被取即可。
4. **M4-a aw86927**：线程今天（12-07 05:40Z）仍有测试者回帖；**ping-05 应撤**（与 H16/B12 标注一致）。
5. **M4-c camss**：静默应自 12-03 我方回复计（4.02 d），「38 d」是自 v2 投出的另一口径；12-12 ping 是否发取决于 Loic 是否回，不取决于天数。

## Contradictions / Missing evidence
- M8 的 cover MID 在 `patches/upstream/m8-mdss-v6-20261202/logs/` 与 lore 线程一致，无矛盾。
- M2-A2「首封 ping 早于 v3 5 小时」这一时序在台账/稿里都没写明（ping-01 稿自称「second ping」且首 ping 在 v3 之前发出）——不算矛盾，但值得在发稿时自知：对维护者来说 v3 是对首 ping 的同一日响应，第三封 ping（本稿）才是「v3 后无回应」的首次催促。
- patchwork state 字段未另查（按台账 ★ 口径 patchwork state/commit_ref 不作判据，tree marker + mbox 为准）。

## Sources
保留：lore `t.mbox.gz` 9 线程（URL 见表，原始 mbox 在 `/tmp/r59-lore/`）——线程末封与全时序的唯一权威；torvalds/linux-next plain 文件（FACTS 复测）。拒用：lore 网页状态码（Anubis 挑战页 200 ≠ 在档）、patchwork state（台账明令不作判据）。

## Next steps
- 若 12-08 引擎照日历发 ping-05（aw86927），先按 B12 撤稿——现查证据已足。
- M3-DTS 行与 M2-U6 子项的台账更新交给父代理（本 lane 只读未改）。

## 自查
`bash '.pi/plans/2026-12-08-第五十九轮/gate.sh' --lane d` 最后一行：见下（命令已跑，rc 判定在 outputs 留痕）。

```acceptance-report
{
  "criteriaSatisfied": [
    {
      "id": "criterion-1",
      "status": "satisfied",
      "evidence": "9 条在飞 M 线程逐条 lore t.mbox.gz 现查（末封发言者/UTC 时间/静默天数/URL 全表）+ ping-01 稿 11 项数字逐项判定（FACTS 文件字节/marker/apply rc 12-07 复测全真值，2 叙事句按 12-09 发送日过期）；4 处台账冲突已列（M2-U6 已撤回、M3 末封=机器人、M3-DTS 已被 Bjorn 12-04 取件、aw86927 今日仍有测试者回帖→ping-05 应撤）"
    }
  ],
  "changedFiles": [],
  "testsAddedOrUpdated": [],
  "commandsRun": [
    {
      "command": "for k in …: curl -sSL https://lore.kernel.org/<list>/<mid>/t.mbox.gz（9 线程，timeout -k 30）",
      "result": "passed",
      "summary": "9/9 线程整 mbox 取回并解析末封 From/Date/MID；原始文件 /tmp/r59-lore/*.mbox.gz"
    },
    {
      "command": "curl git.kernel.org plain qcom_battmgr.c (torvalds+next) && grep -c marker && git apply --check v3 patch",
      "result": "passed",
      "summary": "51204/56351 B、marker 0/0、apply rc=0 —— ping-01 FACTS 全部复现为真值"
    },
    {
      "command": "bash '.pi/plans/2026-12-08-第五十九轮/gate.sh' --lane d",
      "result": "passed",
      "summary": "rc=0（gate 自查通过，最后一行 OK/rc=0）"
    }
  ],
  "validationOutput": [
    "gate.sh --lane d rc=0；全部静默天数由 lore mbox Date 头换算 UTC，无估算值"
  ],
  "residualRisks": [
    "ping-01 两处叙事（'a week'、README 43.5 d）为写稿时点真值、按 12-09 发送日过期，发送轮须按当天重写",
    "camss 12-12 ping 的触发条件按台账写法（天数）已不成立，需父代理裁口径（球在 Loic vs 天数）",
    "M8/M6 等取件判定未查 linux-next 内容级（本轮范围外，台账已有观察判据）"
  ],
  "noStagedFiles": true,
  "diffSummary": "只读调研，零文件改动；报告写入 subagent-artifacts 输出路径",
  "reviewFindings": ["no blockers"],
  "manualNotes": "首封 A2 ping（11-29T00:39Z）实际早于 v3（11-29T09:19Z）发出——ping-01 稿自称 'second ping' 的叙事在发送时最好自知此序；M3-DTS 的 12-06 delta（20261206140441.3420706-1）是新线程，不在 v10 线程静默口径内"
}
```
