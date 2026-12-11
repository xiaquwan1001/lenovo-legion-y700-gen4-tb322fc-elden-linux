# LANE-c — aw88461 followup 系列：发前三道门 + 批准申请（**零外发**）

角色：worker。父会话 = 第七十四轮 L0。立 2026-12-11。
来源件：`patches/upstream/aw88461-followup-20261210/`（`SEND.sh`、`BASELINE.tsv`、11 枚 `0*.patch`、`README.md`、`SENT.md`）。
背景：v3 已合入；三封回信已于 2026-12-10 实发；**本系列 11 封（cover + 10 枚）未发**，
批准台账现为 `no-approval` ⇒ 今日只做到「申请单 + 摘要」，**不得实发**（`SEND.sh --yes` 禁用）。

## 边界（只碰这些路径）

- 写：`out/mail-r74/**`；以及由 `scripts/send-approval.sh --request` **脚本自己**追加的 `versions/send-approvals.tsv`。
- **禁**：`versions/` 其它文件、`reports/`、`TASKS/`、`INDEX.md`、`patches/upstream/aw88461-followup-20261210/`（只读）、
  任何 `send-mail-ustc.py … --send`、`git send-email`（非 dry-run）、`SEND.sh --yes`。

## 要做的（按序，逐条留原始输出）

1. 建目录 `out/mail-r74/`，所有输出 tee 到 `out/mail-r74/gates-<时间戳>.txt`（**必须含 G1–G8 逐条字样**）。
2. 频门：`python3 scripts/send-rate.py --check --date 2026-12-11 --from-send-sh patches/upstream/aw88461-followup-20261210/SEND.sh`
3. 干跑：`bash patches/upstream/aw88461-followup-20261210/SEND.sh`（不带 `--yes`；11 封编号/披露/线程头静态检查 + `git send-email --dry-run`）
4. preflight（**三件必须显式给**）：
   `bash scripts/send-preflight.sh --series patches/upstream/aw88461-followup-20261210 --send-sh patches/upstream/aw88461-followup-20261210/SEND.sh --tree ~/elden-cache/src/sound-for-7.5 --base f8943fa8851c`
5. 申请单：`bash scripts/send-approval.sh --request --series patches/upstream/aw88461-followup-20261210 --send-sh patches/upstream/aw88461-followup-20261210/SEND.sh`
6. 写摘要 `out/mail-r74/approval-summary.md`：**11 行逐枚 Subject 逐字**、To/Cc 面（含已删死地址 `wangweidong.a@awinic.com` 一事）、
   三道门的 verdict 一行、内容指纹（`send-approval --status` 的 `current:` 值）、回滚/撤销方式（不发即无副作用）、
   「等用户一句批准；批准后 `send-approval --approve --series … --by <user>` 才能发」。
7. 收尾：确认 `git status --short` 只多出 `out/mail-r74/` 与 `versions/send-approvals.tsv` 两处。

## 判据（自检，父会话会独立复跑）

- `gate.sh --lane c` 全绿（`PASS≥5 / FAIL=0`）。
- `versions/send-approvals.tsv` 出现 `aw88461-followup-20261210	pending` 行。
- 零外发：无 `SENT-series*`、`versions/send-log.tsv` 无 aw88461-followup 行。

## 汇报格式（≤20 行）

数字结论 → 三道门逐条 verdict（G1–G8）→ 指纹 → 一句「等批准」。原始日志路径给全。任何一步 rc≠0 就停，原样贴输出，不自行绕过。
