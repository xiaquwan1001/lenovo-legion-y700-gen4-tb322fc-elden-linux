## #864 并行 workflow 子代理「写仓内文件」会撞 `Output path changed after it was claimed.` ⇒ status=failed 但产物其实已落盘

- **何时** 2026-12-08 仓库重整批次 1：三个只读 researcher 用 `subagent({workflow:"parallel"})` 并行，
  各自任务书写明「只写 `reports/<name>-20261208.{tsv,md}`」。
- **现象** 三个 child **全部** `exitCode=1`，错误同一句 `Output path changed after it was claimed.`；
  workflow 判定 `task-1/2/3 failed` 并整体 `Background task failed`。
  但盘上三对产物**完整**（`reports/reorg-{mgmt,gates,obsolete}-20261208.{tsv,md}`，行数 11/125/66、`gate.sh` 全绿）。
  另一例同一形态：D10 r47 lane 被要求写 `reports/d10-monitor-r47-20261207.md`，实际只写了 run artifact
  `…/outputs/<run>/research.md`，`reports/` 下**没有**该文件 —— 同一根因的两种表现。
- **判据（可复现）** `subagent({action:"status",id})` 里 child 记 `status=failed`；同时
  `ls -l reports/<预期产物>` 存在且 `wc -l` 与回执自述一致 ⇒ **失败的是「输出归属」，不是工作本身**。
- **处置**
  1. **先核盘后重派**：`status=failed` 时先 `ls`/`wc`/`grep` 回执里的产物路径与关键数字；产物齐就不要重跑（重跑只会再烧一遍 token）。
  2. 派单里**显式绑定输出**：要么 `output: false`（不要托管 artifact，由任务书指定落盘路径），
     要么 `output: "<绝对路径>"` 且任务书**不要**再让 child 自己写第二处；两者同时给就会撞 claim。
  3. 需要「child 只交回执、父会话落盘」时，任务书写「产物写到 run 交付物，父会话负责搬进 `reports/`」，
     父会话用 `cp` 落地（本例 r47 即这样补的）。
- **教训** 子代理成功/失败的自报**两个方向都不可信**：报绿要复跑门禁，报红要先看盘。
