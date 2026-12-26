# !373 — `media: honour the (offset, size) payload of queueInputBuffer`

状态（2026-12-26 只读快照 `evidence/mr373.json`）：opened / 非 Draft / sha `c123b762` / `mergeable` /
1 file +10/−1 / 分支 `fix/queueinput-offset-size`。fork CI `3221264655` success。

审计命中 **R3**：3 条 `resolvable=true, resolved=false` 的线程（`4522377895`、`4521411055`、`4522386684`），
代码已按 julianwi 简化（`c123b762`），我方 `4526598676` 已回；描述最后一段是上游不可见的本机路径
`out/atl-offset-size-20261214/`，且含 markdown 表格（描述 2463 字符 / 38 行）。

## 本地整改（已做）

1. 线程 resolve 命令 + 可选短回帖：`thread-replies.md`（**未执行**）。
2. 描述改稿 `MR-DESCRIPTION.reworked.md`：去本机路径、去表格，改「Problem / Fix / Verification」，
   1314 字符（strip）/ 1315（含尾换行）/ 12 行，含 `Assisted-by:` + `Signed-off-by:`（**未执行 PUT**）。
3. 代码无需改动（live `c123b762` 已是简化后版本）。

## 验证（本机 2026-12-26）

| 检查 | 命令 | 结果 |
|---|---|---|
| 干净分支 | `mr373` = `2db81583` + `mr373` diff | 1 file +10/−1，与 live `c123b762` 一致（`evidence/mr373-changes.json`） |
| 构建 | `meson setup build-mr373` + `ninja -C build-mr373` | setup rc=0；**ninja rc=0，144/144，0 FAILED** |
| clang-format | `clang-format 22.1.0-rc3 -Werror --dry-run src/api-impl/android/media/MediaCodec.java` | rc=0 |
| gate preflight（描述改稿） | `upstream-gate check --channel gitlab --kind mr …`（receipt `gate-receipt.json`） | **rc=0，FAIL=0，WARN=1**（WARN=U7：1314 字符 > 软线 1200，同仓常态很短，可选再压缩） |

日志：`/tmp/atl-rework-20261226/full-mr373-{setup,ninja}.log`。

## 待放行（**未执行**）

`../OUTBOUND-COMMANDS.md` §2 + `thread-replies.md`：resolve 两条 discussion（`5757f6e9…`、`c77471c4…`），
可选替换描述。回读判据：`resolved=true`、`blocking_discussions_resolved=true`、描述 sha 变化。

## 未证实 / 上机风险

- 纯 Java 侧解码行为未在本轮重跑探针（3030 色读数是 12-19 的本地记录）；**未上机** arm64 验证。
- 维护者（julianwi/Mis012）是否接受简化后的实现——**未证实**（无新回执）。
- 描述改稿后 U7 WARN（1314 字符）仍在软线之上；如要零 WARN 需再压缩。
