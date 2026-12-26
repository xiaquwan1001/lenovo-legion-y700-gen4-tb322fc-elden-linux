# !375 — `libandroid: fail cleanly when no OpenXR runtime is present`

状态（2026-12-26 只读快照 `evidence/mr375.json`）：opened / 非 Draft / sha `e3c7efba` / `mergeable` /
1 file +14/−0（`src/libandroid/native_window.c`）/ 分支 `fix/openxr-null-guards`。fork CI `3221265735` success。

审计命中 **R3（硬人工门）**：Mis012 `4521436271`（12-18）「again, overly verbose commit message, also
**commit messages must be fully human-written**」——`resolvable=true, resolved=false`；
我方 `4521535982` ack + `4526599062` reworded；重写后 `e3c7efba` 仍 **10 行 / 2 段**；线程**未 resolve**。

## 本地整改（已做，仅 `/tmp` + 本目录）

- commit message 短文化建议稿：`COMMIT-MESSAGE.txt`（subject + 1 短段 3 行 + `Closes #129.`；最长 71 列）。
  **agent 起草 → 必须作者人工逐字复核/重写。**
- 重写分支补丁：`0001-openxr-fail-cleanly.patch`（`mr375` = `2db81583` + 同一份 diff，仅换 message）。
- 回帖草稿 `thread-reply.md`（同时问 `XR_ERROR_FUNCTION_UNSUPPORTED` 是否合口味）；
  resolve 命令 `resolve-thread.md`（discussion `77d57c9d…`）。**均未执行**。
- 代码 diff 与 live 逐字节相同（`evidence/mr375-changes.json` 1 file +14/−0）。

## 验证（本机 2026-12-26）

| 检查 | 命令 | 结果 |
|---|---|---|
| patch apply | pristine `2db81583` 上 `git am 0001-openxr-fail-cleanly.patch` | rc=0，1 file +14 |
| 构建 | `meson setup build-mr375` + `ninja -C build-mr375` | setup rc=0；**ninja rc=0，144/144，0 FAILED** |
| clang-format | `clang-format 22.1.0-rc3 -Werror --dry-run src/libandroid/native_window.c` | rc=0 |

日志：`/tmp/atl-rework-20261226/full-mr375-{setup,ninja}.log`。

## 待放行（**未执行**）

`../OUTBOUND-COMMANDS.md` §4：**人工逐字重写 message** → 重建分支 → `--force-with-lease` push →
回帖（`thread-reply.md`）→ resolve 线程（`resolve-thread.md`）。

## 未证实 / 上机风险

- 维护者是否接受新文案 **未证实**（无回执）；「fully human-written」意味着**不可**直接照抄本 agent 文案。
- 宿主无 OpenXR runtime 的读数（SIGSEGV before / clean `XR_ERROR_RUNTIME_UNAVAILABLE` after）来自 12-12 本地记录，
  本轮未重跑；**未上机**真 runtime 路径。
- 回帖里的问句（`XR_ERROR_FUNCTION_UNSUPPORTED` 是否合适）是开放问题，**未证实**。
