# PLAN —— 2026-12-06 上游发信轮（频率门上线后第一轮）：4 份 ping 只备稿

> 触发 = pi-auto 预约 `2026-12-06T08:10`（晚到，once）。用户在场追加一条格式指示（见 §4）。
> 轮账 = `reports/mail-round-20261206.md`；产物 = `out/mail-20261209/`（4 稿 + README + 8 件 logs）+ 本目录 `gate.sh`。
> **零外发**：本目录不含 SENT/审批件，也不得产生（门禁 D3 硬拦）。

## 1. lane 表

| lane | 边界（写什么/不写什么） | `gate` 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|
| 父代理（兼 L0+L1） | 写 `out/mail-20261209/**`、`reports/mail-round-20261206.md`、`INDEX.md` §0 一段、`patches/upstream/README.md` §3/§3.1、delta cover 的 `base-commit:`；**不**发信、不调 `send-approval --request` | `gate.sh` | — | 无 |
| worker 子代理（1 个，`custom.ustc-pool/ustc-dsf`） | **拆分门禁**：写 `gate.sh` + 自测，只读仓内文件；**不**改草稿/报告/台账/`patches/**` | 自跑 `gate.sh` 与 `--self-test` | 父代理先出 4 稿 + `logs/rate-stats-*.txt` 快照 | 无 |

无设备窗、无内核构建 ⇒ 不占 build-slot / mem-slot。

## 2. 验收（父代理独立复跑，不采信自报）

```
bash .pi/plans/2026-12-06-上游发信轮-ping备料/gate.sh              # 期望 rc=0，8/8 ok
bash .pi/plans/2026-12-06-上游发信轮-ping备料/gate.sh --self-test  # 期望 self-test PASS（3 条坏样本全红 + 好样本全绿）
~/.pi/agent/bin/docs-health --brief                                # 期望 0 FAIL
scripts/check-doctor.sh --staged-fast                              # 期望 FAIL=0
```

复核记录：worker 交付后父代理亲跑 gate `rc=0`（8/8）与 `--self-test` PASS，并在同一轮修掉它两处缺陷
（① 自测里 `grep -qxF "-- 近…"` 把模式当选项 → 加 `-e`；② D4 `| tail -1` 取到的是 tail 的退出码 → 改为整段取后取末行）。
另把 `REPO` 判定改成「向上找 `versions/send-log.tsv`」+ `MAILDIR` 可用环境变量覆盖，使本脚本从 `.pi/plans/` 或 `out/mail-*/` 都能跑。

## 3. 门禁判据（D1–D8，逐条可复算）

D1 四稿齐全 / ≥2000 B / 首行 `STATUS: DRAFT（未投）` · D2 每稿带 `send-rate.py --check` + `rc=0` 预读且计划日互异 ·
D3 `out/mail-20261209/` 无 SENT.md / sent-*.log / APPROVAL-REQUEST*.md · D4 现读 `--stats --days 7` 末行与快照逐字相同（抓偷写台账）·
D5 四稿按其计划日重跑 `--check`（To/Cc/系列从正文抓）全 rc=0 · D6 冻结件 `wcn7861-bt-v3` 未被改动 ·
D7 负控：`/tmp` 台账副本记 12-09 一条后，P3 收件面判同日 ⇒ rc=1，无关收件人 ⇒ rc=0 · D8 稿内每个 MID 在仓内有出处。

## 4. 本轮裁决记录

1. **12-09 四件**：A2 / P3 / camss / ~~M1-U6~~ → **dwc3 v17 补位**（M1-U6 已于 12-04 撤回，12-05 落点审计判「已被做掉」）。
2. **必须错日**：四稿 Cc 均含 `@kernel.org` + `linux-arm-msm` + `linux-kernel`，而频率键含收件人域 ⇒ 同一 UTC 日只出一封。
   排期 = 12-09 A2 / 12-10 DTS delta / 12-11 P3 / 12-12 camss / 12-14 dwc3（v17 设 14 d 静默门）。
3. **WCN7861 v3 仍冻结**：`--check` 变绿是 UTC 日界的结果，不等于解冻（36 h 间隔 + 实质 review 两条未满足）。
4. **格式（用户 2026-12-06 指示）**：参考 msm 系 cover ⇒ cover 尾加 `base-commit:`、changelog 每版 `Link:`、`To/Cc` 一行一项、链接只用 `t.mbox.gz` 验
   （页面状态码不可用：Anubis 挑战页对不存在的 MID 也 200）。落地口径写进 `patches/upstream/README.md` §3.1。
5. **台账补记**：`send-mail-ustc.py` 通道不写日志 ⇒ 12-03/12-04 三次真实外发不在 `versions/send-log.tsv`，已用 `--record` 补记（37→40 条，幂等）。
