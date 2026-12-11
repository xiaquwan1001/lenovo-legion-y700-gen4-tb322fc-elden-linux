# 第七十五轮（2026-12-11）一页读数 — 两封来信的后续处置 + 一封新闭口 + 一条门禁缺陷

> 派单 = `.pi/plans/2026-12-11-第七十五轮/{PLAN.md,gate.sh}`，`gate.sh --all` = **PASS=28 / FAIL=0 / SKIP=1**。
> 起点：用户贴入 Dmitry（12-10T12:17Z）与 Marco（12-10T16:40Z）两封，追加 Gopikrishna（12-10T05:30Z）。
> 前两封**已在 r74 于 2026-12-11T02:11 各回一封**（`out/mail-r74/SENT.md`），本轮不重复回。

## 0 数字结论

| 项 | 读数 | 判据 |
|---|---|---|
| 窗口内待回 | **0**（762 封扫描 / 46 封在窗口） | `reports/mail-triage-20261211-b.md` §「待回=0」 |
| 本轮实发 | **2 封**（Gopikrishna 闭口 02:45:27Z；Marco 回归结果 02:53:44Z） | `out/mail-r75/SENT-gopikrishna.md`、`out/mail-r75/SENT-marco-regression.md` |
| TPLG PR 备料 | 重建 **18236 B / sha256 `c6fffdbc…73eb42`** 与在跑件逐字节相等 | `out/audioreach-topology-pr-20261211/BUILD-LOG.txt` |
| trigger 对表 | 八项**等价**、本板播放回归 rc=0、整 boot dmesg **0** 条错误 | `reports/aw88461-trigger-r75-20261211.md` |
| 门禁缺陷 | `send-rate` 日限层把 reply 行算进 series 额度 ⇒ 已修，自测 **45/0** | `reports/send-rate-reply-semantics-20261211.md` |

## 1 lane M（mail-io）
- 窗口 `2026-12-11T00:00Z→02:41Z`：762 封扫描、46 封在窗，命中我方/我方 MID 的只有 r74 两封回环 + 两封 Sent ⇒ **待回=0**；退信 0、hold 0。
- r74 两枚 MID 在 lore 逐字节复核：`179695510556…` → alsa-devel 9 485 B；`179695511008…` → linux-firmware 6 081 B（arm-msm 5 531 B）。
- **Gopikrishna**（`q6v5_pas` DTB firmware）：他这封是对我方 12-03 问句的迟到回复；我方 12-04 撤回在档（linux-remoteproc 5 665 B）、他方系列未合入（patchwork `state=new`）⇒ 发一行闭口 `Ours is withdrawn (…) ; your series stands.`，lore 双列表回读在档。

## 2 lane U（worker）— audioreach-topology PR
- 全量 clone，基点 `993a17d`（r65 复现点）天然可达；分支 `sm8750-lenovo-y700-gen4`：`sm8750/SM8750-Lenovo-Y700-Gen4.m4` + `CMakeLists.txt` TPLGS **净增 1 行**。
- 用仓内 CMake 目标 `topology_Lenovo-Y700-Gen4` 重建 ⇒ 18236 B / `c6fffdbc…73eb42`；阴性自检 = m4 改一枚 token（SD1→SD0）后 **同字节数但 sha 变** ⇒ 只判字节不够。
- 件齐：`PR-BODY.md`（英文 30 行、含撤回说明 + 证据 + AI 披露）、`README.md`、`SHA256SUMS`、`0001-*.patch`、`BUILD-LOG.txt`、生成件 `Lenovo-Y700-Gen4-tplg.bin`。**未 push、未开 PR**（= HUMAN H37）。

## 3 lane T（physical-exec）— Marco 的 aw88261 线索
- 八项对表（PWDN / I2S / PLL 配置 / lock / AMPPD / SYSST / feedback / unmute）：上游切在 lock 轮询处、我们整段进 work item，`running` 只由 `.trigger` 置位 ⇒ **lock 轮询同样不早于 trigger**。
- 实机（7.4-rc6，aw88461 builtin）：`aplay`/`pw-play` rc=0；冷启动采样到 **PREPARED On**（DAPM 上电、trigger 未到）窗口，窗口内放大器全断电（PWDN 保持）；RUNNING 阶段 293 次采样全 On；整 boot dmesg 0 条 `start failure / PLL lock failed / amplifier ready failed`。
- **结论：等价**，不出增量补丁；结果已回给 Marco（见 §0）。

## 4 自己动手的一处（L0）
- `scripts/send-rate.py:check()` 日限层未按 `event_kind` 过滤 ⇒ r74 两封回信把 aw88461 系列 7 个键全占满，与 `.pi/AGENT-OPS.md` §7 ③「答复不受 ①② 限」矛盾。修 = 一行过滤 + 3 条自测（1 正 2 负）；`--check` 从 7 键 BLOCKED → 8 键 clear（**投前** rc=0；2026-12-11T03:58Z 实发后同日重发复跑 rc=1 = 设计内拦截，复核已造阴性对照确认未放宽）。

## 5 人工门（本轮新增 / 仍开）
- **H37（新）**：放行 `audioreach-topology` PR 的 push + 开 PR（件齐，只差点按钮；Dmitry 已要求，我们回信已声明会提）。
- **H35（仍开）**：aw88461 followup 11 枚系列 —— 频门已被上面的修复解开（今日 rc=0）、`BASELINE.tsv`/`SEND.sh`/preflight 收据在，**等一句批准**；家族间隔与目标列表节奏均 clear。

## 6 复现
```sh
bash .pi/plans/2026-12-11-第七十五轮/gate.sh --all          # PASS=28 FAIL=0 SKIP=1
python3 scripts/send-rate.py --self-test                     # PASS=45 FAIL=0
python3 scripts/send-rate.py --check --from-send-sh patches/upstream/aw88461-followup-20261210/SEND.sh   # rc=0
git -C out/audioreach-topology-pr-20261211/repo status --short   # M CMakeLists.txt / ?? sm8750/
```

## 7 未做 / 遗留
- ~~lore 复核 Marco 回归信~~ ⇒ **已补（11:17–11:18Z）**：alsa-devel 8 948 B / linux-sound 6 296 B，`Message-ID` 逐字一致；发后 ~25 min 内的 403 是站点 Anubis 挡（对已知在档 MID 同样失败），不是投递问题。读数 = `out/mail-r75/SENT-marco-regression.md` §3。
- `gate.sh` lane U 的「净增 1 行」用 `git diff` 判，改动一旦 commit 就判 FAIL（lane U 因此把树停在未提交态）⇒ 下轮若继续用该门，需改为「commit 或工作区二者取一」。

## 8 续（同日 12:0x CST，用户「h37、h35可发」）
- **H37 ⇒ PR #99**：`https://github.com/linux-msm/audioreach-topology/pull/99`（OPEN；`head=sm8750-lenovo-y700-gen4`、commit `9f4c0a4`，差 2 文件；正文 `gh pr view --json body` 回读与 `PR-BODY.md` 逐字相等 1359 B）。读数 = `reports/audioreach-tplg-pr99-20261211.md`。
- **H35 ⇒ 11/11 实发**：`2026-12-11T03:58:26Z`、`Result: 250` 11/11、MID `<20261211035836.2233433-1..11…>`；投前 `send-approval --approve`（指纹一致）+ `send-preflight` OK（receipt `20261211T035727Z`）+ `send-rate --check` 8 键 clear；账 = `patches/upstream/aw88461-followup-20261210/SENT.md` §6–§9，台账 +1 行。
- lore 回读：发后 ~10 min 仍未取到（站点 Anubis 间歇挡）⇒ 定时器重试后回填。
