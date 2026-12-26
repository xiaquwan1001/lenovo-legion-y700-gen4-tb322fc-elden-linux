# !376 — `FragmentTransaction: defer onActivityCreated to Activity.onPostCreate`

状态（2026-12-26 只读快照 `evidence/mr376.json`）：opened / 非 Draft / sha `184d2a7a` / `mergeable` /
2 files +5/−1（`Activity.java` +5、`FragmentTransaction.java` −1）/ 分支 `fix/fragment-activity-created`。
fork CI `3221266269` success；**0 评论**。

审计结论（lane-b §3.7）：**无风险**（R1..R5 无命中）；仅有一条**弱 R3 观察**——message 9 行 / 2 段
（12-19 主动重写），若按 `!375` 的「must be fully human-written」口径同样需人工确认。

## 本地整改（可选，已备料）

- commit message 短文化建议稿：`COMMIT-MESSAGE.txt`（subject + 1 短段 3 行；最长 70 列）——**需作者人工逐字确认**；
  若作者认为现文案已人工写过，可**不推**。
- 重写分支补丁：`0001-fragment-activity-created.patch`（`mr376` = `2db81583` + 同一份 diff）。
- 代码 diff 与 live 逐字节相同（`evidence/mr376-changes.json`）。
- 无维护者评论 ⇒ **不建议**发帖/评论；除非推新 message，否则零外发动作。

## 验证（本机 2026-12-26）

| 检查 | 命令 | 结果 |
|---|---|---|
| patch apply | pristine `2db81583` 上 `git am 0001-fragment-activity-created.patch` | rc=0，2 files +5/−1 |
| 构建 | `meson setup build-mr376` + `ninja -C build-mr376` | setup rc=0；**ninja rc=0，144/144，0 FAILED** |
| clang-format | `clang-format 22.1.0-rc3 -Werror --dry-run` 对 `Activity.java`、`FragmentTransaction.java` | rc=0 |

日志：`/tmp/atl-rework-20261226/full-mr376-{setup,ninja}.log`。

## 待放行（**未执行**）

`../OUTBOUND-COMMANDS.md` §5（仅在作者决定改 message 时执行）。

## 未证实 / 上机风险

- 维护者是否接受/是否合入 **未证实**（0 评论）。
- 行为改动（`onActivityCreated` 时机）本轮只做编译验证，**未上机**；原有「Restarter must be created only
  during owner's initialization stage」读数来自 12-16 本地记录，未重跑。
