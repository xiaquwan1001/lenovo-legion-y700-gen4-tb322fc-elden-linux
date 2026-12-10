## #891 两个会话同时写同一棵临时内核树：lane 的 rebase 会改写另一方刚建的提交，两边还会各导出一份补丁目录

**症状（2026-12-10 第七十二轮，aw88461 实测）**

- 父代理与另一会话派出的 `mail-io` lane **同时**在 `/tmp/aw88461-r72/tree` 上工作：
  父代理刚 `git commit` 完 5 枚，`git log` 里的 commit id 突然**全变了**（`git reflog` 显示
  `rebase (pick)` 时间戳 = 对方动作时间），因为 lane 在做 `git rebase`。
- 双方各自把 5 枚补丁导出到 `patches/upstream/aw88461-v4-20261210/` 与 `.../aw88461-followup-20261210/`
  ⇒ 仓库里出现**两份口径不同但都自称真件**的产物；lane 的 README 甚至要写「需 L0 选一」。
- 除净进程外**没有任何报错**：两边都 rc=0、都过了 checkpatch，只有 `git status` 反复变化这一个信号。

**判据（怎么在 30 s 内认出来）**

- `git reflog -5 --date=iso` 出现**不是你这次执行**的 `rebase/commit`，且时间戳落在你工作的时间窗内 ⇒ 有第二 writer。
- `git log --oneline -3` 的 id 与你上一轮看到的不同，但 `git diff` 内容没变 ⇒ 被 rebase 重写了。
- 同一交付面出现两个目录/两个 README 各自声明「唯一真源」⇒ 立即停手，先合并再收口。

**处置（本轮照此做完）**

- 以**内容超集**那份为真源（10 枚 ⊃ 5 枚），把另一份**唯一独有**的东西并入：`claims.tsv`（逐条论断→证据）、
  回信头（To/Cc/In-Reply-To/References，含原信真 MID）、门禁原始日志；旧目录降为一行 redirect README。
- 合并后在**报告里写清**「两份都跑过什么门、哪份被选、为什么」，别只留结果（否则下一轮无法复算）。
- 补丁本身用 `git apply --check` 在**干净基线**上重放一遍（不信任一方的工作树）。

**预防**

- 每个 writer 自己 `scripts/tree-lease take` 一棵树（全局规则 18「同仓多 writer 用 worktree」的落地形态）；
  **不要**把 `/tmp` 里现成的树当成「没人用」。
- 接手别人的 `PLAN.md`/lane 目录时，先 `ls -l --time-style=+%H:%M:%S` 看最近 5 分钟有没有新写入；
  有就等它落定（或直接 `subagent status` 确认那个 lane 已结束）。
- 并行改动同一文件面时，先约定**目录名**（本轮两个目录名就是冲突没提前约定的直接后果）。
