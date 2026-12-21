## #883 复核取数三坑：跨层引号折叠 ⇒ 假「找不到」；`grep -c` 空输入恒 0 ⇒ 假「计数 0」；状态件当版本源

**日期**：2026-12-09（第七十轮，T113 独立复核当场抓出两条 P1，其中一条是这三坑造成的假红）
**类别**：判据可信度（与 `criterion-self-proof` 同族）

## 事实（三个都可复现，且都曾产出错误结论）

- **跨层引号折叠**：把 `grep -o "\"release\": [0-9]*"` 放进 `ssh host "…"` / `adb shell "…"` 的双层引号里，
   `\"` 被外层 shell 先吃掉 ⇒ 远端实际执行 `grep -o "" release": [0-9]*"`，输出空、`rc=1`。
   本轮后果：复核员据此判「全盘无 `release 61`」并给出 `REJECT`，而真值就在 `package.json` 里。
- **`grep -c` 在空输入上恒 0**：`logs/35` 里 `adb … pm list packages | grep -c gms` 跑在 adb 掉线之后，
   输入为空 ⇒ 打出 `gms-count=0`，看起来像「GApps 已卸干净」的正面证据。
- **状态件当版本源**：`/usr/share/droidloom/package.json`（70 B，`"release": 61`）才是版本源；
   `/etc/droidloom/package-state.json` 是 12-02 的陈旧状态件（`"release": 54`）。取错文件 ⇒「回滚没回」。

## 判据（可复用）

- 跨层命令里的模式**落文件再传**，或用 `grep -F` 并把模式写成单引号（`ssh host "grep -F 'release: 61' f"`）；
  跨层取数后**把远端原始输出整段带回**，不要只带 `rc`。
- 任何「计数=0」的判据先断输入非空：`n=$(…); [ -n "$n" ] || echo EMPTY; printf '%s\n' "$n" | grep -c x`。
- 版本/状态类读数先问「谁是源」：`ls -l` 看 mtime、看是否被 systemd/服务写入；命名带 `state` 的默认怀疑是快照。
- 复核结论要能指回**一条命令 + 一段原文**；「grep 找不到」永远不构成「目标为 54」的证据。
