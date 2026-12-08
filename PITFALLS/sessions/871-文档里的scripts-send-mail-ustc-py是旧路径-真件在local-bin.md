## #871 文档里的 `scripts/send-mail-ustc.py` 是**旧路径**：真件在 `~/.local/bin/send-mail-ustc.py`

- **何时** 2026-12-08 第六十二轮：按 brief 与 `TASKS/HUMAN.md` H13 写「实走 `scripts/send-mail-ustc.py`」准备回复投递时。
- **现象** `ls scripts/send-mail-ustc.py` 不存在；`git log --all -- scripts/send-mail-ustc.py` **全史无此路径**（不是被删，是从来没进过本仓）。
  真件 = `/home/xuqianhui/.local/bin/send-mail-ustc.py`（全局工具，带 USTC SMTP/keyring 凭据路径）。
- **判据** ①`ls scripts/send-mail-ustc.py` → No such file；②`git log --all --diff-filter=D -- scripts/send-mail-ustc.py` 空；
  ③`python3 ~/.local/bin/send-mail-ustc.py <file>`（默认 dry-run）能打印 To/Cc/Subject/Message-ID。
- **处置** 一律用 `~/.local/bin/send-mail-ustc.py`；技能 `upstream-mail-ustc` 第 63/64 行本来就是正确路径，
  只有仓内文档（H13、多份 HISTORY/TASKS 行）还带 `scripts/` 前缀 —— 它们是**历史叙事**，不改写，遇事以本表为准。
- **教训** 「文档写的入口」要先 `ls` 再照做；仓内文档引用了**全局工具**时，路径前缀最容易漂。
