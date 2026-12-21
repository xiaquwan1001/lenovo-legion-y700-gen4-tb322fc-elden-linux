# 多项目进度跟踪 · r80 lane D（2026-12-11，零设备、零外发、只读 GET）

> 现查通道：GitHub = `gh api`；GNOME/fd.o GitLab = `curl -6 --noproxy '*'` + token（`PITFALLS #866` 口径）；gitlab.com/salsa = 直连 + token。全部 `timeout -k 5 30`。原始 JSON 全量落 `out/projects-r80/api/`（`fetch-log.txt` 记逐条 HTTP 码，除「该仓无该端点」外全 200/ok）。机器读数表 = `out/projects-r80/status.tsv`（13 行 × 11 列）。静默天数基线 = 2026-12-11。

## 0. 一页读数（数字先行）

- **droidloom**：release **v0.1.0-64（12-10T01:23Z，★新代次）**/ HEAD `67eff7a8` 12-10；open issues 38（PR API 恒 404 不可读）。#79 closed(12-04)/#48 closed(12-03)/#58 closed(12-04)/#106 open 仅我方 1 评。我方末动作 12-06 ⇒ **静默 5 d**。
- **ATL**：ATL HEAD `b87f0455`（=pin，11-24 未动）74i/33MR；bionic `764bd6c8` 12-04（5i/5MR）；art `381138f5`（=pin，11-25，4i/2MR）。**!368 opened：Mis012 12-07 评论、我方 12-08 已回**；!369 opened 零人类评论。我方末动作 12-08 ⇒ **静默 3 d**。
- **limbus**（外证仓 Appsealing-Reversal）：无 release，HEAD `fc5d7732` **2024-09-29（停更 803 d）**，0 issue。T57 已收口（r69 = R-d 放弃）⇒ 无动作项，**未排期**。
- **phosh**：v0.59.0（11-15）/ HEAD `ce5350ce` 12-09；289i/40MR。!2013 **closed**（11-30）；!2018 opened，我方 12-09 重推 `aed8d787`（sha 已非 r69 记的 ba689419），pipeline manual/Blocked；#1165 末 note 我方 12-08。⇒ **静默 2 d**。
- **phoc**：v0.59.0（11-15）/ HEAD `51808950` 11-27；134i/13MR。#125 open（静默 13 d）；**#436：我方 12-10 开 ⇒ guidog「I seriously believe this is AI slop」+「always verify on stock Phosh」⇒ 12-11 我方认账关闭**；!829 Draft open（13 d）；!830 closed（guidog 12-10）。末动作 12-11 ⇒ **静默 0 d**。
- **stevia**：0.59.0（11-14）/ HEAD `22f8c670` 12-04；47i/11MR。**!348 merged 12-04T07:46Z（marge）**；#127 closed（12-02）；#120/#28/#57/#96 全 open 且上游侧无人动（#28 上游静默 339 d、#57 360 d、#96 175 d）。⇒ 我方侧 **静默 7 d**。
- **pms**：0.59.0（11-15）/ HEAD `e8974c2e` 12-11；41i/8MR。本轮无我方在飞件（#143 未列派工单 ⇒ 待确认）。
- **gmobile**：0.7.5（11-05）/ HEAD `1ef79d06` 11-30 = **!131 的合并提交**（lenovo-elden-panel 已在 HEAD）。⇒ **静默 11 d**（等 0.7.6 带入发行）。
- **wayland-protocols**：1.50（10-29）/ HEAD `18c75ca1` 12-10。#343 **活跃**：12-08 FredFunk（kwin MR 外证）、12-09 agx×2、我方末 note 12-09T13:18。⇒ **静默 2 d**；下一步 = 收敛后提 interface XML RFC MR。
- **Mobian qcom-linux**：tag `mobian/sdm845-6.18.67-1`（12-08）/ 默认分支 HEAD `f595e264`（11-15）；21i/4MR。#61 open：我方 12-03 改描述 + **12-07 追问 base 版本**，维护者 0 回复。⇒ **静默 4 d**。
- **droid-juicer**：0.4.3 = HEAD `a160267c`（10-12）；7i/6MR。!46 open（11-23 TB322FC + 12-03 VPU 固件），维护者 0 回复。⇒ **静默 8 d**（追加提交 = H4 待放行）。

## 1. 本轮发现的漂移（台账 vs 上游现态）

| 严重度 | file:line | 现状 | 证据 | 建议精确改法（由有写权者执行，本 lane 未改 TASKS/） |
|---|---|---|---|---|
| **P1** | `TASKS/UPSTREAM.md` §7 droidloom 对照行 + #79 行 | 行写「最新 v0.1.0-63 / 静默 2 / 触发 = release > v0.1.0-63」；**上游已发 v0.1.0-64（12-10T01:23Z）⇒ 触发条件已成立**，#79 行「在飞/静默 4」而 #79 实已 closed（12-04） | `api/gh-release-latest.json`、`api/gh-issue-79.json` | 对照行改「触发已成立 ⇒ 评 64（T110 #8/#9 判据重跑 + #112 base 复核）」；#79 行阶段改「合入✅/closed 留档」 |
| **P1** | `TASKS/UPSTREAM.md` §7「phosh: app-grid …!2013…在飞、等 review、静默 8」 | !2013 **closed 11-30**（guidog 判转 p-m-s），r69 已记但 §7 行未同步 | `api/gnome-phosh-mr2013.json`（state=closed） | 阶段改「撤回❌/已裁」，下一动作 = p-m-s 新提案（未排期） |
| **P1** | `TASKS/UPSTREAM.md` §7「gmobile !131 评审跟进…在飞、等 review、静默 8」 | **merged 11-30**，merge 提交即 gmobile HEAD `1ef79d06` | `api/gnome-gmobile-mr131.json`、`gnome-World_Phosh_gmobile-head.json` | 阶段改「合入✅（随 0.7.6 发行）」 |
| **P1** | `TASKS/UPSTREAM.md` §7「stevia!348 / phosh#1329 等回复…在飞」 | **!348 已 merged 12-04T07:46Z**（marge-bot）；#127 亦 closed（12-02）⇒ 同文件 D18 两行里「投 layout/0006 修 #127」的落点已消失 | `api/gnome-stevia-mr348.json`、`gnome-stevia-iss127.json` | 该行拆判：!348 合入✅；#1329 维持等回复；D18「修 #127」措辞作废 |
| **P1** | `TASKS/UPSTREAM.md` §7「ATL 回流台账…零外发 / 第 1 轮发 #1+#2 待复核」 | !368/!369 **已实发（12-06）且 !368 已进入评审往返（Mis012 12-07 ↔ 我方 12-08）**；同文件 T109 已记，§7 行是旧文 ⇒ §7 内 SSOT 漂移 | `api/com-atl-mr368.json`+`-notes.json`；`TASKS/next/T109.md` 状态节 | §7 行改「在飞(等回复)：!368 已答 12-08，末动作我方 12-08」 |
| P2 | §7 无 phoc **#436/!830** 行 | 12-10~12-11 新事件：guidog「AI slop」判词 + 「verify on stock Phosh」要求，我方已认账关闭 ⇒ 对未来所有 phosh 系投递是**新前门禁**，但无任何台账承载 | `api/gnome-phoc-iss436-notes.json` | 建议新增一行或并入 T28 行：「投 phosh 系前必须 stock 复现」+ #436 结案留档 |
| P2 | §7 Mobian #61 行「fork 已推 11-30 / 静默 8」 | 我方 **12-03 改描述、12-07 已追问**，静默实为 4；droidloom #79 行静默同批过期 | `api/salsa-ql-iss61-notes2.json` | 行「最新代次/日期」改 12-07，静默重算 |

## 2. 下一步（≤3 条）

1. **droidloom v0.1.0-64 评审**（触发已成立）：T110 #8 `held`/#9 `key_target` 判据在 64 树重跑 + #112（aarch64 base）复核 ⇒ 判「升/不升」。
2. **wp #343**：答 agx 12-09 追问后提交 interface XML RFC MR（草案在手，`archive/20261219-reports-old/t85-xdg-nav-rfc-20261201.md`）。
3. **!2018 pipeline** 手动 job 待网页点 run（需人，归 HUMAN 类）；其余全部「等对方」，无外发欠账。

> 基线复核：`scripts/check-doctor.sh` 本轮开始时 FAIL=1 WARN=17（既有红门，非本轮引入）；结束时对比见回执。写权仅 `reports/project-track-r80-20261211.md` + `out/projects-r80/**`；TASKS/INDEX 零改动。
