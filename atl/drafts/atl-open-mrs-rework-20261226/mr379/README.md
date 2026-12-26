# !379 — `Draft: api-impl: implement WebChromeClient JavaScript dialog callbacks`

状态（2026-12-26 只读快照 `evidence/mr379.json`）：opened / **draft=true** / sha `6f34527d` /
`detailed_merge_status=draft_status` / 分支 `feat/webview-js-dialogs` / 6 files +306/−1 /
**2 commits**（`07439a33` → `6f34527d`）/ 0 条人类评论（只有我方 system note）。fork CI `3233083422` success。
描述最后更新 `2026-12-22T11:18Z`。

审计命中 **R3 + R5**（lane-b §3.8）：
- R3：两条 message 12/14 行、2 段，提交日 2026-12-22 **晚于** Mis012 12-18「overly verbose / commit messages
  must be fully human-written」；
- R5：主线程**嵌套 `GMainLoop` 30 s** 等待设计未获维护者口径（同类 `!377` 被 Mis012 以「危险」否掉、我方自关）；
  arm64 真机只证到「弹窗出现、超时未点击」（**点击闭环未证实**）；x86 的点击确认靠本地 `!383` 补丁拼出；
  与 `!383` **未互链**。

## 本地整改（已做，仅 `/tmp` + 本目录）

1. 两条 commit message 短文化建议稿：`COMMIT-MESSAGE-1.txt`（subject + 1 短段 4 行）、
   `COMMIT-MESSAGE-2.txt`（subject + 1 短段 3 行）——**agent 起草，须作者人工逐字复核/重写**。
2. 重写分支补丁：`0001-webchrome-js-dialog-callbacks.patch`、`0002-wait-for-async-jsresult.patch`
   （`mr379` = `2db81583` + 同两份 diff；`git diff --stat` = **6 files +306/−1**，与 live 一致）。
3. MR 描述改稿 `MR-DESCRIPTION.reworked.md`（1195 字符 / 14 行，含 `Assisted-by:` + `Signed-off-by:`）：
   - **显式提问**：「is a main-thread nested GMainLoop acceptable here?」并点明 `!377` 被否的教训；
   - **标真机点击闭环未证实**：「With !383 applied, arm64 headless runs reach Dialog.show/Dialog.onCreate
     without abort, then time out unclicked; !383 now has arm64 device evidence for it, but click-to-JS-reply
     is NOT verified on device」；
   - **补与 `!383` 互链**：`aborts on the missing AlertDialog.Builder.setOnDismissListener (!383)` +
     `With !383 applied ...`；
   - 去掉了原描述里的 `old x86 prefix no fix` 含混句与本机路径色彩。
4. 可选短评论（把 nested-loop 问题顶到时间线）：见 `../OUTBOUND-COMMANDS.md` §6。

## 验证（本机 2026-12-26）

| 检查 | 命令 | 结果 |
|---|---|---|
| 两补丁 apply | pristine `2db81583` 上 `git am 0001... 0002...` | rc=0，两枚 commit；`git diff --stat` = 6 files +306/−1（与 live 一致） |
| 构建 | `meson setup build-mr379` + `ninja -C build-mr379` | setup rc=0；**ninja rc=0，144/144，0 FAILED** |
| clang-format | `clang-format 22.1.0-rc3 -Werror --dry-run` 对 6 个改文件 | rc=0 |
| gate preflight（描述改稿；2026-12-26T04:25Z 重跑，TTL→08:25Z） | `upstream-gate check --channel gitlab --kind mr …`（receipt `gate-receipt.json`） | **rc=0，PASS 21 / FAIL 0 / WARN 0**（1195 字符 / 14 行；首次带 `--new-semantics` 时 U18 FAIL，去掉后过） |

日志：`/tmp/atl-rework-20261226/full-mr379-{setup,ninja}.log`。

## 待放行（**未执行**）

`../OUTBOUND-COMMANDS.md` §6：人工逐字确认两条 message → 重建两枚 commit → `--force-with-lease` push →
`PUT description` →（可选）POST 一条短评论。**Draft 状态保持不动**，等维护者对嵌套 loop 的答复再决定是否转 ready。

## 未证实 / 上机风险

- **未证实（设计）**：维护者是否接受「Java 侧同步等 `JsResult`」整体模型与主线程嵌套 `GMainLoop` + 30 s 超时；
  `!377` 已因同类模式被否，故本轮先在描述里显式提问，未得到答复前不宜转 ready。
- **未证实（真机）**：arm64 真机**未完成一次「弹窗 → 点击 → JS 回值」闭环**（只到超时未点击）。
  !383 已获 arm64 真机 dialog-path 证据（`device/reports/device-tests-atl-gtk-misc-20261226.md` §2：
  `showing the Dialog` / `Dialog.onCreate`，0 异常；见 `../mr383/README.md`），但这不等于本 MR 的点击闭环已证。
- **未证实（配置）**：`ATL_UGLY_ENABLE_WEBVIEW` 未设时走 WebKit 自带 dialog（代码 `if (!getenv("ATL_UGLY_ENABLE_WEBVIEW")) return FALSE;`）
  是否合维护者预期；描述里已只写「Dialogs the client returns false for are dismissed」。
- `!383` 是 x86 点击闭环的前提补丁；`!383` 删 println 后的 arm64 真机 dialog-path 已 PASS（见 `../mr383/README.md`），
  但本 MR 的 arm64 点击→JS 回值仍未上机。
