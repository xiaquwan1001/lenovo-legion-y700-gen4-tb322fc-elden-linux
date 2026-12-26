# !383 — `Draft: api-impl: add AlertDialog.Builder.setOnDismissListener`

状态（2026-12-26 只读快照 `evidence/mr383.json`）：opened / **draft=true** / sha `2bde3cc0` /
`detailed_merge_status=draft_status` / 分支 `feat/alertdialog-builder-setondismiss` / 0 评论。
fork CI `3232906153` success（审计 lane-b §3.9）。

审计命中：R3（commit 14 行 3 段 + 描述不像描述 + 与 `!379` 未互链）、R4（Draft 与就绪度不符）、
R5（验证证据「setOnDismissListener called」来自补丁自带 println）、R2 观察（夹带调试打印）。

## 本地整改（已做，仅在 `/tmp/atl-rework-20261226/` + 本目录）

| 项 | 前（live `2bde3cc0`） | 后（本地 `2b4346b` branch `mr383-20261226`） |
|---|---|---|
| 代码 | `AlertDialog.java` +6/−0，含 155 行 `System.out.println("AlertDialog.Builder setOnDismissListener called")` | **删掉 println**，+5/−0（`dialog.setOnDismissListener(...)` + `return this`） |
| 补丁 | `atl/api-impl/patches/atl-alertdialog-dismiss-20261222/upstream/0001-...patch`（含 println） | `mr383/0001-alertdialog-builder-setondismiss.patch`（`git am` 于 pristine `2db81583` rc=0） |
| commit message | 14 行 / 3 段 / 75 列 | `mr383/COMMIT-MESSAGE.txt`：subject + 1 短段 3 行（≤71 列）**建议稿，需作者人工逐字确认** |
| MR 描述 | 裸句开头、无「现象/修法/验证」、无 `!379` 关系、把 println 输出当证据 | `mr383/MR-DESCRIPTION.reworked.md`：`Problem / Fix / Verification / Related (!379)`；1198 字符 / 12 行；含 `Assisted-by:` + `Signed-off-by:`；Verification 已写 arm64 真机 dialog-path PASS，并明写 listener 点击回调未在真机证实 |

`git diff 2db81583 mr383-20261226`：1 file, +5/−0。

## 验证（本机 2026-12-26）

| 检查 | 命令 | 结果 |
|---|---|---|
| patch apply | pristine `2db81583` 上 `git am mr383/0001-...patch` | rc=0，1 file +5 |
| 构建 | `meson setup build-mr383-20261226 …`（依赖前缀取 `atl/external/projects/armlinux-atl/out/atl-webview-dialogs-20261221/prefix`，`pc` 改写为新路径） | setup rc=0 |
| 构建 | `ninja -C build-mr383-20261226` | **rc=0，144/144，0 FAILED** |
| 产物方法 | `javap -p android/app/AlertDialog$Builder.class` | 含 `public android.app.AlertDialog$Builder setOnDismissListener(android.content.DialogInterface$OnDismissListener)` |
| 产物字节码 | `javap -c -p` 的 `setOnDismissListener` | 只有 `getfield dialog` → `invokevirtual AlertDialog.setOnDismissListener` → `areturn`；**无 `System.out.println`** |
| clang-format | `clang-format 22.1.0-rc3 -Werror --dry-run src/api-impl/android/app/AlertDialog.java` | rc=0 |
| gate preflight（2026-12-26T04:25Z 重跑，TTL→08:25Z） | `upstream-gate check --channel gitlab --kind mr …`（receipt `mr383/gate-receipt.json`） | **rc=0，PASS 21 / WARN 0 / FAIL 0**（U7 1198 字符 ≤1200；U8 命中 `real-device`） |

日志：`/tmp/atl-rework-20261226/full-mr383-20261226-{setup,ninja}.log`。

## 真机测试（2026-12-26，见 `device/reports/device-tests-atl-gtk-misc-20261226.md` §2）

设备 TB322FC/elden（Linux 槽 `_b`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，Debian forky），
headless weston、Accelerrace 0.12（APK sha `fe705a15…`）。证据目录 `device/reports/artifacts/device-tests-atl-gtk-misc-20261226/`：
`02b-rework-vs-stock-dex-equivalence.txt`、`05-atl-run-rework-mr383.txt`、`07-atl-rework-mr383-atl.log`、
`07b-marker-counts-both-runs.txt`、`09-atl-run-stock-control.txt`、`09b-atl-stock-control-atl.log`、`14-final-verification.txt`。

| 项 | 读数 |
|---|---|
| 上机件 | rework jar sha256 `0312a9769f2e5406fb001e441776d195d999152e3a5201a98b27d746fc8ea503`（= 本 +5/−0 树）；运行窗口 03:55:05–03:56:56Z |
| 弹窗路径 | `onJsConfirm`×1 → `AlertDialog.Builder setMessage`×1 → `setPositiveButton 'OK'`×1 → `setNegativeButton 'Cancel'`×1 → **`showing the Dialog`×1** → `Dialog.onCreate`×1 → `timed out waiting for the JsResult`×1；140 行 log，`atl_rc=124`（110 s timeout 收尾） |
| 异常计数 | `NoSuchMethodError`=0、`JNI DETECTED ERROR`=0、`Fatal signal`=0、`SIGABRT`=0、`SIGSEGV`=0；`setOnDismissListener` 字样=0（rework 已删 println） |
| dex 等价性（vs 设备 stock `f5f765df…`） | 类 1704/1704；方法签名 41523/41523（差集 0/0）；代码体 13010 个仅 1 处差异 = `AlertDialog$Builder.setOnDismissListener` **13 → 6 code units** |
| stock 对照臂 | 同机同脚本换回 stock jar（`f5f765df…`，03:58:45–04:00:36Z）：同路径 + `AlertDialog.Builder setOnDismissListener called`×1 → 证 App 确在 `setNegativeButton` 与 `show()` 之间调用 `Builder.setOnDismissListener` |
| 设备恢复 | 已恢复 stock `f5f765df9c46a773ca70b9cdc6253c6f2540b6b0724ab040d45bc965b6ad8057` 并读回；`weston_n=0 atl_n=0`，`/tmp` 无残留，备份目录已删（`14-final-verification.txt` 04:03:26Z） |

**判定：arm64 device dialog-path PASS**（本 +5/−0 树；删 println 后弹窗路径到达 `Dialog.show()`/`Dialog.onCreate` 且 0 异常/0 abort）。

## 待放行（**未执行**）

命令见 `../OUTBOUND-COMMANDS.md` §1：重建分支 → `--force-with-lease` push → `PUT description`；
**是否转 non-Draft 的建议**：可转 ready（+5/−0 功能、构建 144/144、arm64 真机 dialog-path PASS），
前提是作者接受「dismiss-listener 点击回调闭环未在真机证实」的边界（描述已写明）；
转 ready 命令也已列在 §1（**不执行**）。**commit message 仍须作者人工逐字确认**（见 ../README.md 人工门）。

## 未证实 / 上机风险

- **未证实（点击闭环）**：`Builder.setOnDismissListener` 注册的 listener 在用户点 OK/Cancel（dismiss）后是否被回调，
  未在真机证实 —— headless weston 无输入注入（12-22 报告同结论；x86 点击闭环不能当 arm64 真机读数）。
- **未证实（内部赋值）**：`Dialog` 内部 `mDismissListener` 字段是否被正确赋值，只能按代码路径 + 无异常到达 `Dialog.show()`
  推断，无独立运行时读数。
- **未证实（合入/CI）**：维护者是否接受这个接口/是否愿意合入；Draft→ready 后 CI 对新 sha 的 `lint` 结果（本地 clang-format 已 rc=0）。
- 删 println 前的旧读数（`setOnDismissListener called` 来自补丁自带 println）**作废**；上表为删 println 后新树真机读数。
