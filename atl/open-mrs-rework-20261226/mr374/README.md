# !374 — `api-impl: add ViewGroup.setTransitionGroup and WindowInsets.inset stubs`

状态（2026-12-26 只读快照 `evidence/mr374.json`）：opened / 非 Draft / sha `df703178` / `mergeable` /
2 files +6/−0（`ViewGroup.java:633`、`WindowInsets.java:28-31`）/ 分支 `fix/compose-missing-stubs`。
fork CI `3221265018` success。

审计命中 **R3（口径未闭环）**：Mis012 `4521406221`（12-18）「overly verbose commit message just for adding
two stubs」；我方 `4526598856`（12-19）「Reworded…」；重写后 `df703178` 仍 **10 行 / 2 段**（含
`Closes #130.`），无维护者回执。同批 `!375` 上 Mis012 把口径升级为
`commit messages must be fully human-written`。R2 观察：两 API 桩同 MR。

## 本地整改（已做，仅 `/tmp` + 本目录）

- commit message 短文化建议稿：`COMMIT-MESSAGE.txt`（subject + 1 短段 2 行 + `Closes #130.`；最长 71 列）。
  **由 agent 起草 —— 须作者人工逐字复核/重写后才可 push（Mis012 口径）。**
- 重写分支补丁：`0001-compose-missing-stubs.patch`（`mr374` = `2db81583` + 同一份 diff，仅换 message）。
- 可选回帖草稿：`thread-reply.md`（note `4521406221` 非 resolvable，直接 `POST notes`；**未执行**）。
- 代码 diff 与 live **逐字节相同**（`evidence/mr374-changes.json` 2 files +6/−0）。

## 验证（本机 2026-12-26）

| 检查 | 命令 | 结果 |
|---|---|---|
| patch apply | pristine `2db81583` 上 `git am 0001-compose-missing-stubs.patch` | rc=0，2 files +6 |
| 构建 | `meson setup build-mr374` + `ninja -C build-mr374` | setup rc=0；**ninja rc=0，144/144，0 FAILED** |
| clang-format | `clang-format 22.1.0-rc3 -Werror --dry-run` 对 `ViewGroup.java`、`WindowInsets.java` | rc=0 |

日志：`/tmp/atl-rework-20261226/full-mr374-{setup,ninja}.log`。

## 待放行（**未执行**）

`../OUTBOUND-COMMANDS.md` §3：人工确认 message → 重建分支 → `--force-with-lease` push →（可选）回帖。

## 未证实 / 上机风险

- 维护者是否接受新文案 **未证实**（无回执；上一轮 reword 后也没有回执）。
- `!374` 描述未列 `Signed-off-by:`（live 描述只有 `Assisted-by:`）；若按 gate U10 统一下次更新描述时再补，本轮不动描述。
- 两个桩是否应拆两个 MR：**未证实**（等维护者口径）。
