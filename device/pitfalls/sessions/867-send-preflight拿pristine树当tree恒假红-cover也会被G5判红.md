## #867 `send-preflight` 拿本仓 `build/replay-*/pristine-*` 当 `--tree` ⇒ G1 恒**假红**（那棵树 HEAD 已不是 base tag）；且 **cover letter 也会被 G5 判红**、cover 不绿则整个 preflight FAIL

- **何时** 2026-12-08 第五十九轮 H18（aw86927 v5）实发前的预检。同一系列头一天 `git am` 落 pristine 树 rc=0、`GATES-v5.md` 也写着 am 绿。
- **现象 A（假红）** `scripts/send-preflight.sh --series … --tree build/replay-20261129/pristine-7.3.6` 给出
  `[FAIL] G1 git apply --check（累积）` + `error: 打补丁失败：drivers/input/misc/aw86927.c:47`，**6 枚全红**，
  连 `v5-0001`（`已应用 0 枚`）都红 —— 而同一批补丁在 `v3.6-base` 的新 worktree 里 `git am` rc=0。
- **根因** 那棵「pristine」树 `rev-parse HEAD` = `eafc1e5b4`（`v7.3.6-base-6-g…`，被后续测量提交推进过），
  `HEAD:drivers/input/misc/aw86927.c` = `1ac99ec`，而 `v7.3.6-base:` 同名文件 = `f53b8f0` ⇒ apply 的 pre-image 根本不在。
  preflight 只按 `--tree` 的**当前 worktree 内容**做 `git apply --check`，`--base <tag>` 不会把树切回 tag。
- **判据（两条）**
  1. `git -C <tree> describe --tags --always` ⇒ 不是 `v7.3.6-base` 而是 `-N-g…`；
  2. `git -C <tree> rev-parse HEAD:<被改文件>` ≠ `git -C <tree> rev-parse v7.3.6-base:<同名文件>`。
- **处置** 预检的 `--tree` 必须是一个**从目标 tag 新建的干净 worktree**：
  `git -C <原树> worktree add --detach /tmp/pf-tree v7.3.6-base`，再 `--tree /tmp/pf-tree`。改后同一系列 6 枚 G1 全 `[ok]`。
- **现象 B（cover 也判红）** `v5-0000-cover-letter.patch` 被 G5 判 `RED: 正文非空行 47 > 30 / 段落 11 > 3`
  ⇒ 整个 preflight `VERDICT: FAIL`。r57/r58 只跑过 `0001–0006`，于是「全系列绿」的口径漏了 cover。
- **处置** cover 必须压到 ≤30 非空行、≤3 段、≤75 列（本例压到 22 行 / 3 段 / 73 列 ⇒ GREEN）；
  bullet 列表逐项算段是检查器的正常行为，别指望它放过 cover。
- **教训** ①「am 绿」只对**从 tag 起的干净树**成立，`--tree` 的 HEAD 不在 tag 上时 preflight G1 会撒谎；
  ② 投递单元的判据是 **7 封全绿（含 cover）**，只测 0001..0006 会把 cover 的 RED 带进发送门；
  ③ 遇到 G1 全红先核 `describe --tags --always`，别去改补丁。
