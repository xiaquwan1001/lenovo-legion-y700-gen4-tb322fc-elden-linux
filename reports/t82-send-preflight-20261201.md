# T82 send-preflight 落地报告（2026-12-01）

对应 `TASKS/UPSTREAM.md` §7 投递暂停令的恢复条件 ①②。本轮不 commit、不发任何邮件。

## 产出

- **`scripts/send-preflight.sh`**（新）：投递前组合预检。
  - 用法：`--series <目录>` 或 `--patch <f>` 多次；`--tree <pristine>`、`--base <tag>`（默认回退链 `v7.3.6-base`→`v7.3.6`，本仓现只有 `v7.3.6` tag，自动回退并记录在 receipt）、`--send-sh <SEND.sh>`（启用 G4 收件人预检）、`--no-rcpt`、`--name`（--patch 模式必给）。
  - 门：G1 `git apply --check`（pristine worktree `/tmp/send-preflight-apply-<tag>`，缓存复用）；G2 `scripts/patch-claim-check.sh --patch`（**任何 rc=1 ⇒ 整体拒发**）；G3 `checkpatch.pl --no-tree --strict`（stdin 喂，PITFALLS #725；只 ERROR 判红）；G4 `scripts/mail-rcpt-check.py --from-send-sh`（可选，UNKNOWN 不计入 verdict）。
  - receipt：`reports/artifacts/send-preflight/<系列名>-<UTC>.txt`，含每门完整命令、原始输出尾 20 行、verdict、脚本 sha256，末行恒为 `PREFLIGHT_OK <系列名> <receipt> <UTC> <sha256>`；退出码三态 0/1/2。
- **`patches/upstream/SEND-TEMPLATE.sh`**（新，可执行）：投递脚本模板。开头强制 preflight 门（receipt 缺失 / 含 `[FAIL]`/`VERDICT: FAIL` / 超 24 h ⇒ exit 1 打印「先跑 preflight」）；其余照 `out/mail-20261202/SEND.sh` 体例（凭据预检 #803、dry-run、逐封发送、Result 捕获、Subject N/M 断言 #812）。占位符 `@@SERIES@@`/`@@NNNN@@`，头注释写明「新建投递目录时 copy 本模板」；未填 send 段时 `--yes` 必被拒。
- **`TASKS/UPSTREAM.md` §7 头**：暂停令原文保留，恢复条件逐条标注——✅①、✅②、☐③（`--consumers` 扩展 lane，待人工）；明写「①② 已就绪，待 ③。暂停令不撤销」。

## 修正轮（同日父代理复核后）

- **放行洞修复**：FAIL 时 preflight 原本仍印 `PREFLIGHT_OK`，而 SEND 模板正是 grep 该行放行 ⇒ 红门能过。现在：绿→`PREFLIGHT_OK`，红→`PREFLIGHT_FAIL`（stdout+receipt 都无 OK 字样）；模板门②改为 receipt 全文不含 `VERDICT: FAIL`（双保险）。`--self-test` 两例钉住（实测两例 ok，rc=0）。
- **G3 定位性修复**：checkpatch 判红时现在把 `ERROR:` 行（≤20 行）原样打进 stdout 与 receipt；0005 真错 = `ERROR: Missing Signed-off-by: line(s)`（门本身没错，是补丁真缺 S-o-b）。
- **旧 receipt 处理**：三份「红 verdict 但含 PREFLIGHT_OK」的历史 receipt（T132039Z/T133450Z/T133503Z）不改内容、改后缀为 `.txt.invalid-ok-marker` 留证（模板 glob `$SERIES-*.txt` 不再匹配）；T132054Z 绿色单枚 receipt 判定仍有效，保留。修复后的全系列 receipt = T133652Z（PREFLIGHT_FAIL），单 0003 = T133654Z（PREFLIGHT_OK）。

## 验证实录（修正轮重跑，原始输出）

- 全系列：exit 1；`grep -c PREFLIGHT_OK` = **0**；判红行：
  `[FAIL] G2 patch-claim-check rc=1 ⇒ 拒发（PITFALLS #813）`（0002）、
  `[FAIL] G1 git apply --check` + `[FAIL] G3 checkpatch ERROR（WARNING 不判红）；ERROR 原文：` + `ERROR: Missing Signed-off-by: line(s)`（0005）、
  `PREFLIGHT_FAIL board-dts-conformance-20261201 …133652Z…`。
- 单枚 0003：exit 0；`PREFLIGHT_OK single-0003 …/single-0003-20261201T133654Z.txt …`。
- `--self-test`：`self-test 1/2 ok: FAIL 系列 rc=1 且无 PREFLIGHT_OK` / `self-test 2/2 ok: 伪造 VERDICT: FAIL receipt ⇒ 模板 exit 1`，rc=0。

## 验证实录（首轮，存档）

1. 全系列 `--series patches/upstream/board-dts-conformance-20261201/`（5 枚）：
   rc=**1**。判红：0002 `[FAIL] G2 patch-claim-check rc=1 ⇒ 拒发（PITFALLS #813）`；
   0005 G1 apply 失败 + G2 rc=1 + G3 checkpatch ERROR。
   receipt = `reports/artifacts/send-preflight/board-dts-conformance-20261201-20261201T132039Z.txt`。
   （0001/0003/0004 三门全绿；0005 在 v7.3.6 上本就 apply 不过——与既有判罚一致。）
2. 单枚 0003：`--name single-0003 --patch .../0003-*.patch` ⇒ rc=**0**，`VERDICT: OK`。
   receipt = `reports/artifacts/send-preflight/single-0003-20261201T132054Z.txt`。
3. 模板：`bash -n` 过；沙盒实测三态——缺 receipt / receipt 含 FAIL / receipt 超 24 h 均 exit 1 且打印「先跑 preflight」；绿+新鲜的 receipt 通过门 0 后停在「未填 send 段」守卫（模板不真发）。
4. `scripts/check-doctor.sh --fast` FAIL=0（含 §24 索引门：`scripts/README.md` 已由 `gen-scripts-index.py` 重新生成登记新脚本）。
5. `git status --porcelain` 仅本轮授权文件。

## 边界与残留

- `patch-claim-check.sh` 判不了语义（行号/属性该不该声明），send-preflight 同样只做证据存在性；③ 的人工门仍必要。
- checkpatch 用 pristine 树内脚本跑，`--strict` 下 WARNING 不判红（按任务口径）。
- receipt 时间戳取 UTC；SEND 模板 24 h 判据基于同一时钟。
