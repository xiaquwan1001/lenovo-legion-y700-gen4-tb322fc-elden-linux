# 机器人评审全扫 · 2026-12-05 第四轮（第二十四轮 lane e，只读常设全扫）

> **★文件名撞车（必须记）**：本路径 `reports/bot-review-sweep-20261205-c.md` 与**第十七轮 lane d** 的同名件重名 ——
> **父代理处置（2026-12-05 21:3x CST）**：已把本文件改名为 `reports/bot-review-sweep-20261205-r24-c.md`（gate e 已同步），旧路径不再占用 ⇒ trim2 回滚不再覆盖本件。下文提及旧路径处一律按此理解。
> 旧件已于 2026-12-05 精简出仓到 `~/elden-cache/trim2/20261205/reports/bot-review-sweep-20261205-c.md`
> （账 `versions/trim2-20261205.tsv:190`，4 849 B，sha256 `b1445dae…`，mtime `1796442043`）。
> 本文件是**新一轮的新内容**（标题已注明轮次），旧件一字未改；**风险** = 执行 trim2 回滚脚本会按账覆盖本文件，见 §8 残留。

本报告只记 bot 评审机检读数与逐条判读，**零外发、零改动**（除本文件与 `out/d10-r24-20261205/**`）。
取证时间 = `2026-12-05T12:20–12:43Z`（= `20:20–20:43 CST`）。窗口口径与零外发声明以姊妹件
`reports/d10-monitor-20261205-e.md`（窗 `08:56:32Z→12:43:31Z`，≈3 h 47 min）为准。
衔接的上一轮 = 第十六轮 lane b `reports/bot-review-sweep-20261205-b.md`（已出仓到 `trim2`，取证止 `02:51:40Z`）。

## 1. self-test

```bash
timeout -k 5 300 python3 scripts/bot-review-check.py --self-test
```
- 读数：**`[selftest] 64/64 PASS`，rc=0**（本 lane 现跑，stdout 末行原文；无 NEG 失败项）。
- **与上一轮逐字相同**（`64/64 PASS`），工具本体**未改**：`git log -1 -- scripts/bot-review-check.py` = `a3f8595d52 2026-12-05 06:02:44 +0800`（第十四轮收口那次）⇒ 跨轮可比。
- 门槛判据：`gate.sh --lane e` 用同一命令现跑并硬校验报告里出现同一读数。

## 2. 全扫（`patches/upstream`）

```bash
(timeout -k 5 2400 python3 scripts/bot-review-check.py --series-dir patches/upstream \
   > out/d10-r24-20261205/bot_scan.log 2>&1; echo "RC=$?" >> out/d10-r24-20261205/bot_scan.log)
```
- 命令与上两轮**逐字相同**（未加 `--cache` / `--offline` / `--patchwork-backfill`），单次前台跑完。
- 工具小结行原文：**`小结：68 个目标，未核 39，机器人结论 72 条（未处理 11：High 1 / Medium 2 / Low 7）`**
- 另有一行 `★ 扫描不完整：39 个目标未核（逐条见上，判据未成立 ≠ 没有机器人回复）`。
- 显式捕获的退出码：**`RC=1`**（log 末行）。
- 自证口径（等级行计数）：`[High]` 20 / `[Medium]` 26 / `[Low]` 25 / `[-]` 1 = **72**；其中 `状态: **未处理**` 恰 **11** 行
  （`grep -c '状态: \*\*未处理\*\*'` = 11），其余 **61** 行 `状态: 已处理`。
- 「目标」定义（沿用工具实现）：`--series-dir` 只把**含 `.patch` 的子目录**算目标。现查
  `ls -d patches/upstream/*/*.patch | sed 's|/[^/]*$||' | sort -u | wc -l` = **68**（总目录 **135**）⇒ 68 是上限而非全目录数。

## 3. 与上一轮（`bot-review-sweep-20261205-b.md`，`02:51:40Z`）逐项对照

| 读数 | 上轮 | 本轮（`12:4xZ`） | 差 | 定因（现查） |
|---|---|---|---|---|
| self-test | 64/64 PASS rc=0 | 64/64 PASS rc=0 | **0** | 工具未改（`a3f8595d52`） |
| 目标数 | 66 | **68** | **+2** | 新目录 `wcn7861-bt-v2-20261205`（mtime `13:01:01 CST` = `05:01:01Z`）与 `elden-dts-v10-delta-20261205`（`15:59:56 CST` = `07:59:56Z`），两者均在上轮扫描后出现 |
| 未核 | 38 | **39** | **+1** | 唯一新增未核行 = `elden-dts-v10-delta-20261205`（无 `logs/sent-*`、`.patch` 无 `Message-ID`）；上轮 38 条清单其余逐字不变 |
| 机器人结论 | 68 | **72** | **+4** | WCN7861 **v2** 的 sashiko 回帖 3 条（1 Medium + 2 Low）+ `bluez.test.bot` 1 条（`[-]`，key=None） |
| 未处理 High/Medium/Low/`[-]` | 1/1/5/0 | **1/2/7/1** | +0/+1/+2/+1 | 上一轮 7 条（v1 的 5L+1H+1M）**一条未处置**；新增 4 条全在 v2 与 v1 的 bot CI 上 |
| rc | 1 | **1** | 0 | `rc_for()`：存在未处理 `[High]` ⇒ 1（与上轮同因，非新增失败类型） |
| `--key-migration-audit` | 114 key / 61 / 0 / 0 | **114 key / 61 / 0 / 0** | **0** | 台账零写入（§5） |

**「未处理增量」的非零是如实读数，不是工具漂移**，三条排除法：
1. **不是网络失败**：39 条未核里 38 条是「取不到任何 MID」（判据未成立），1 条是 `m-gic-its-claim-20261024` 的 `empty body (curl rc=0, http=404)`；**无一条**是超时/5xx。
2. **不是台账 key 漂移**：`--key-migration-audit` 现跑 = `台账 key 114 个；新口径命中 61；仅旧口径兑住 0；无法映射 0`（与上轮逐字相同），61 = 72−11 已处理项全覆盖。
3. **是新提交真的带来了新结论**：v2 三枚补丁 `05:00:46–48Z` 投出，sashiko `05:13:28Z`、`05:19:29Z` 两封回帖；`bluez.test.bot` 的 CI 回执 `12:33:45Z` 到（**在窗内**，见姊妹件 §⑦）。三个 mid 都由 `logs/sent-*`/`SENT.md` 提供，均能取到。

## 4. 11 条未处理逐条（只判不改）

| # | 系列 | 等级 | key | 结论一句（工具原句截断） | 判读 |
|---|---|---|---|---|---|
| 1 | `wcn7861-bt-20261205`（v1） | High | `4089ef80c414b1e5` | `8 Mbps max-speed silently mapped to` | **上轮已判真**（源码级：`qca_get_baudrate_value()` 无 8 Mbps case） |
| 2 | 同上 | Medium | `e86698a3331bda42` | `falls back to WCN7850 firmware in` | 上轮判真（未复核，沿用上轮判读） |
| 3 | 同上 | Low | `22600e3ae1829c37` | `qcom,wcn7861-bt.yaml duplicates` | 上轮判真（措辞/重复定义级） |
| 4 | 同上 | Low | `a8f2d48119b787c9` | `redundant firmware-name definition in` | 同上 |
| 5 | 同上 | Low | `edc1ffddb120976c` | `redundant wording and capitalization in commit` | 同上 |
| 6 | 同上 | Low | `cfab5662737cc50d` | `top-level description states schema rationale not` | 同上 |
| 7 | 同上 | Low | `35020b99af372e93` | `example max-speed unsupported by` | 同上（与 #1 同源） |
| 8 | 同上 | **`[-]`** | **`None`** | `RE: Bluetooth: qca: add WCN7861 support`（`bluez.test.bot@gmail.com`） | **非评审**：是蓝牙 CI 结果回执（`CheckPatch`/`GitLint`/`SubjectPrefix` 三项 FAIL，其余 9 项 PASS）。**因 key=None 永远无法入台账**，见 §6 工具观察 |
| 9 | `wcn7861-bt-v2-20261205`（v2） | Medium | `a9b7c78c14946fc0` | `WCN7861 falls back to WCN7850 firmware in` | **与 #2 同文本**（v2 未改该处）⇒ 属「未修，重复出现」，不是新缺陷 |
| 10 | 同上 | Low | `5f004f82110ac3e7` | `commit subject repeats redundant word binding` | **新**（v2 标题措辞：`dt-bindings: bluetooth: …bt: add binding`） |
| 11 | 同上 | Low | `3b1f6487352e72de` | `required list order in qcom,wcn7861-bt.yaml` | **新**（binding `required:` 顺序） |

- **本 lane 不做 `--record`**：11 条按「只判不改」留给父代理收口；#9–#11 的判定只到「措辞/顺序级、与 D14 同类」这一层，未展开到源码行（不在本 lane 边界）。
- **#8 的处置口径**：`[-]` + `key=None` 的条目在工具里恒计入「未处理」，但台账键为 `None` ⇒ **无法登记、只能永久挂在未处理**（同类历史例：dwc3-v17 cover「found no issues」）。本轮不清它，只在 §6 记一条工具观察。

## 5. 台账动作

**零写入。** 未调用 `--record` / `--migrate-keys` / `--write`；`versions/bot-review-handled.tsv` 现查 `wc -l` = **116**（含 2 行注释头 = 114 数据行）、mtime 仍 `2026-12-04_16:19:30`、末行日期仍 `2026-12-04`（`b139208a0a19cd02`）；`git status --short versions/ patches/upstream` 空。
理由：未处理 11 条的判定若要入账，属收口动作；且 #1–#7 是「已知待修」，先修后记才不自欺。

## 6. 工具观察（本轮新增 1 条，未改代码）

- **`bluez.test.bot` 回执被当评审条目**：正文首行自述 "This is automated email and please do not reply"，且无 `key`（`key=None`），却被计入「机器人结论 72」与「未处理 11」。后果 = **未处理计数永久虚高 1**，且 `rc` 判据虽不受影响（High 才是 1 的成因），但「未处理是否归零」永远达不到。
  建议（不在本 lane 实施）：在 `bot-review-check.py` 里对 `from` 含 `bluez.test.bot` 的件按「非评审」归类（或给 `(series, bot-mid)` 派稳定 key），与 sashiko 的 "found no issues" 噪声同类处理。

## 7. 结论与门禁前提

**本轮 bot 面：未处理 11（真待办 = 10 条 + 1 条不可登记噪声），全部集中在 WCN7861 两代系列上；其它 66 个目标零新结论。**
- self-test `64/64 PASS`（rc=0）；全扫 **`rc=1`**：**68 目标 / 未核 39 / 结论 72 / 未处理 11（High 1 / Medium 2 / Low 7 / `[-]` 1）**。
- 与上一轮差：目标 +2 / 未核 +1 / 结论 +4 / 未处理 +4 / rc 0 ⇒ **增量非 0 已逐条定因（§3）**，不是漂移。
- 覆盖面残留（不变）：未核 39 = 覆盖债（判据 = 无 MID），不因本 lane 消解；消解路径 = 给备料目录补 `logs/sent-*`，或投递后 `.patch` 带 `Message-ID`。

## 8. 零外发声明与残留

**零外发、未回复、未发送**：无 SMTP；全 GET；未 `--record`/`--migrate-keys`/`--write`；未 `git commit`/`git push`；未碰设备。
本轮写入仅：本文件、`reports/d10-monitor-20261205-e.md`、`out/d10-r24-20261205/**`。

**残留风险 2 条**：
1. **文件名撞车**（见页首）：`reports/bot-review-sweep-20261205-c.md` 与 trim2 出仓件同名不同内容；若有人跑 `scripts/trim2-20261205-rollback.sh`，会按账把本文件覆盖成第十七轮旧件。建议后续轮次改用 `-d`/`-f` 等未占用后缀。
2. **未核 39 / `[-]` 1 条**由工具口径造成，非本 lane 可消解。
