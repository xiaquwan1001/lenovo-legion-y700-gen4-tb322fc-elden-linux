# 定期抽检：reviewer 批评反馈 → 本地风格校准（2026-12-01）

> 工具 = `scripts/style-calibration.py`（collect/classify/report/--selftest）；台账 = `versions/style-calibration.tsv`（8 行）；
> cadence 判据 = `.pi/skills/upstream-kernel-style/SKILL.md`「定期抽检 cadence」节。
> 本轮只读取证 + 上述三件落盘；**未改 `scripts/msg-style-check.py`**（建议见 §3）。

## 0. 数字结论

- 仓内已归档批评证据 **8 条**，全部落台账 `versions/style-calibration.tsv`（8 行，每行带 文件:行 或 MID）。
- 分类分布：claim-bogus **2**、style-verbose **2**、duplicate-post **1**、missing-tests **1**、
  no-consumer **1**、other **1**（guidog 协议路线否决，keysym 路线）。
  命令：`python3 scripts/style-calibration.py collect --from-local`（8 行输出，见 §2）。
- selftest：gold **13/13** 通过 + 阴性对照 **3/3**（删除 claim-bogus / style-verbose / duplicate-post
  规则均可被 gold 抓住 ⇒ rc=1）。命令：`python3 scripts/style-calibration.py --selftest`。
- lore 在线抽检：线程 t.mbox.gz 抓取链路已实现（复用 `~/.local/bin/lore-query.py` 过 Anubis +
  7 个列表名回退）；实测 0004 线程命中（4826 B，仅我方单封、无批评内容）、旧 m4 线程命中（16435 B），
  个别 MID 404 时降级不崩（`# degrade:` 记录到 stderr）。

## 1. 抽检结果（8 条明细）

| source | reviewer | category | 触发片段（逐字/近逐字） |
|---|---|---|---|
| `archive/20261219-reports-old/reject-handling-20261201.md:30`（MID `<DN9ES9WQ5M0A.14IHQ8U8RREL9@fairphone.com>`） | Luca Weiss | claim-bogus | "All of these three claims are completely bogus. Either your LLM is very badly hallucinating or you run this on a completely different source tree." |
| `archive/20261219-reports-old/reject-handling-20261201.md:10` | Konrad Dybcio | style-verbose | "slop"（§0 0001 判收关闭；完整判据 = Dybcio 五句，技能判据源头） |
| `archive/20261219-reports-old/reject-handling-20261201.md:47` | （撞车）Venkat Yadlapati | duplicate-post | 我方 0004 与 Venkat v2（MID `<20261123-vantage-dwc3-v2-1-2e741a834411@yahoo.com>`）同文件同属性，对方早 9 天 |
| `archive/20261219-reports-old/aw88461-sashiko-review-20261201.md:19`（patchwork comment 27420223） | sashiko-bot | missing-tests | [High] `aw88461_fault()` 永久锁死 + [Medium]×3，5 条意见 4 条成立，均为我方自测未覆盖分支 |
| `reports/comm-track-20261130-p.md:16`（MID `<aw0fW04wm8OO2-yG@quark2.heme.sigxcpu.org>`） | Guido Günther (agx) | other | 否掉 keysym 路线，主张 xdg-nav 型协议 |
| `reports/comms-track-20261129-b.md:145`（hexagonrpc PR #31） | flamingradian | no-consumer | "Can you maybe look at the existing file types instead?" |
| `archive/20261219-reports-old/phosh2005-review-reply-20261201.md:36`（phosh!2005 notes 2952581/2952582） | guidog | claim-bogus | "You don't know this for certain and can only assume it so it should be phrased as such." |
| `archive/20261219-reports-old/upstream-verbosity-targets-20261130.md:40` | phoc!820 maintainer | style-verbose | "less verbose (is it AI created?)" |

**勘误**：任务口径里的「stevia 别新建 file type」经查证实际发生面是 **hexagonrpc PR #31**（`flamingradian`，
`reports/comms-track-20261129-b.md:145`），stevia 线（issue #127/MR !344）无此批评；台账按实际出处登记。

## 2. Verify 命令原始输出

```
$ python3 scripts/style-calibration.py --selftest
selftest gold: 13/13 passed
selftest negative [remove claim-bogus]: caught (rule mutation detectable)
selftest negative [remove style-verbose]: caught (rule mutation detectable)
selftest negative [remove duplicate-post]: caught (rule mutation detectable)   # rc=0

$ python3 scripts/style-calibration.py collect --from-local | head -20
claim-bogus	local:archive/20261219-reports-old/reject-handling-20261201.md:30	Luca Weiss	All of these three claims are completely bogus...
style-verbose	local:archive/20261219-reports-old/reject-handling-20261201.md:10	Konrad Dybcio	slop
duplicate-post	local:archive/20261219-reports-old/reject-handling-20261201.md:47	(self) duplicate of Venkat Yadlapati	| 2 | 上游无人投同款 | ...
missing-tests	local:archive/20261219-reports-old/aw88461-sashiko-review-20261201.md:19	sashiko-bot	### 1.1 [High] aw88461_fault() ...
other	local:reports/comm-track-20261130-p.md:16	Guido Günther (agx)	| 2 | wayland-devel 邮件线程 ...
no-consumer	local:reports/comms-track-20261129-b.md:145	flamingradian	Can you maybe look at the existing file types instead?
claim-bogus	local:archive/20261219-reports-old/phosh2005-review-reply-20261201.md:36	guidog	You don't know this for certain ...
style-verbose	local:archive/20261219-reports-old/upstream-verbosity-targets-20261130.md:40	phoc!820 maintainer	less verbose (is it AI created?)

$ wc -l versions/style-calibration.tsv
9 versions/style-calibration.tsv   # 8 数据行 + 1 表头
```

## 3. 对 `scripts/msg-style-check.py` 的建议（只提建议，本轮未改）

1. **claim 可信度门（最高优先）**：Luca/guidog 两类 claim-bogus 占 2/8。现有红词表查「措辞」，
   查不了「论断与树不符」。建议新增 warn 级检查：commit message 里出现 `文件路径:行号` 引用时，
   若补丁上下文无法在树内对应该行号（或在 drivers/** 中引用本地才存在的属性名），给 WARN。
2. **「谁用它」门**：Dybcio 第 5 句（no-consumer）已可机检一半——新增
   `EXPORT_SYMBOL|module_param|debugfs|Kconfig` 出现在 diff 中而 commit message 无
   `used by|consumer|user` 语义行时判 WARN。
3. **撞车提示（弱机检）**：diff 新增 DT binding 属性名时，提示「投前跑 patchwork/lore 双查」
   （只能提示，不能自动判 duplicate）。
4. 现有 PRODUCT_NAMES / 红词表对本轮 8 条证据已覆盖 style-verbose 与 product-name-leak 两类，
   无需扩表；`slop`、`human consumable` 属 reviewer 判词而非我方文本特征，不宜进红词表。

## 4. 残留风险

1. 在线 lore 抽检对「回帖型 MID 的 t.mbox.gz」会 404（如我方 withdraw 回信），已降级不崩；
   抽检以本地证据为主、在线为增量。
2. sashiko 条目分类为 missing-tests 是 curated 人工归类（bot 原文不含测试字眼），
   分类器对该条 regex 命中 other 后回退 hint，已记 `category_source`。
