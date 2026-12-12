# LANE T · 已封账 T##/D## 正文下沉（只写 TASKS/next、TASKS/dim、sessions 新件、本计划目录）

- 父计划：`.pi/plans/2026-12-08-仓库重整/PLAN.md` §5；验收门 = `gate-b3.sh`（C4 段）。
- 对象（现查 40 件）：`grep -l '已封账' TASKS/next/T*.md` = 31 件；`grep -l '已封账' TASKS/dim/D*.md` = 9 件。
  **不含** `TASKS/next/README.md` / `TASKS/dim/README.md` 状态表（只迁正文，不动表行）。
- 基线 commit = `d39465c4c6`（每件原文 `git show d39465c4c6:<path>`，逐字不改）。
- 写面：上述 40 个文件、新建 `TASKS/sessions/2026-12-08-已封账T-D文下沉.md`、
  `.pi/plans/2026-12-08-仓库重整/c4-manifest.tsv`、可选 `tools/c4-sink.py`（一次性脚本，便于复核）。
- 变换（逐件）：
  1. 保留原 H1（`# ...`）与封账横幅行（`> 🔒 ...`）；
  2. 其余正文行**逐字**追加到 sink 的 `## <path>` 小节下（空行也保留；只在文件间加一个空行分隔）；
  3. 原位文件 = H1 + 横幅 + 1 行指针 `> 正文逐字下沉：\`TASKS/sessions/2026-12-08-已封账T-D文下沉.md#<anchor>\`（2026-12-08）`，总行数 ≤6。
- 判据（每条都要跑，结果写回执）：
  - 每件 `python3 scripts/doc-sink-verify.py --baseline-rev d39465c4c6:<path> --current <path> --sink TASKS/sessions/2026-12-08-已封账T-D文下沉.md` ⇒ rc=0 / missing=0；
  - `python3 scripts/doctor/30-tasks-routing.py` rc=0；`scripts/check-doc-assets.sh` rc=0；
  - `c4-manifest.tsv` 表头 `path<TAB>sink<TAB>baseline_rev<TAB>orig_lines` + 40 数据行；
  - `bash .pi/plans/2026-12-08-仓库重整/gate-b3.sh` C4 段全 `[ok]`（P1–P3 已绿，应只剩 C4 段相关）。
- 禁：不改 `TASKS/NEXT.md`、两个 README 状态表、`.pi/pending/`、其他 `TASKS/*.md`；不改 H1/横幅文本；不用编辑器手抄（用脚本做逐字搬运）。
