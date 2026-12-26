# atl-open-mrs-rework-20261226 — ATL 8 个 open MR 本地整改备料

范围：`android_translation_layer/android_translation_layer`（upstream 23475119 / fork 89936235）
我方 8 个 open MR `!368 !369 !373 !374 !375 !376 !379 !383`，对应审计
`upstream/reports/inflight-mr-audit-20261226/lane-b-gitlab-other.md` §3.2–3.9。

授权边界：**只做本地整改**（`/tmp/atl-rework-20261226/` 分支 + 本目录草稿）；
**未执行任何外发**（未 push、未改 MR 描述、未评论、未 resolve 线程、未改 draft 状态、未删附件、未写设备）。
待放行外发命令见 `OUTBOUND-COMMANDS.md`，门禁 preflight 见 `GATE-PREFLIGHT.md`。

## 目录

| 目录 | 内容 |
|---|---|
| `evidence/` | 2026-12-26 只读 API 快照：`mr<iid>.json`（MR 本体）、`mr<iid>-commits.json`、`mr<iid>-discussions.json`、`mr<iid>-changes.json`、`mr379-commit-*-diff.json` |
| `mr368/` `mr369/` | 复核记录（无风险，0 改动建议） |
| `mr373/` | 3 条 resolvable 线程 resolve 命令 + 短回复草稿；描述去本机路径改稿 |
| `mr374/` | commit message 短文化建议稿 + 重写分支补丁 |
| `mr375/` | commit message 短文化建议稿 + 重写分支补丁 + 线程 resolve/回复草稿 |
| `mr376/` | 复核记录 + commit message 短文化建议稿（弱 R3 观察，无维护者意见） |
| `mr379/` | 两条 commit message 短文化建议稿 + 描述改稿（嵌套 main loop 显式提问 / `!377` 教训 / `!383` 已获 arm64 真机 dialog-path 证据但点击未证实 / 与 `!383` 互链） |
| `mr383/` | 删 `System.out.println` 后的干净补丁（+5/−0）+ commit message 建议稿 + 描述改稿（arm64 真机 dialog-path PASS / dismiss-listener 点击闭环未证实 + 与 `!379` 关系）+ 构建数字 + 真机读数 |

## 产物与判据（本机）

- 干净分支（`/tmp/atl-rework-20261226/base`，base = upstream master `2db81583224fa23503ef38ada9dcc25340a5652a`）：
  `mr383-20261226` `mr374` `mr375` `mr376` `mr379` `mr373`；每个补丁 `git am` 于 pristine `2db81583` rc=0。
- 构建：meson setup rc=0 + `ninja -C build` 各分支 rc=0 / 0 FAILED（日志 `/tmp/atl-rework-20261226/build-*.log`）。
- `!383` 产物检查：`javap -c -p android/app/AlertDialog$Builder.class` 的
  `setOnDismissListener` 只调 `dialog.setOnDismissListener`，无 `System.out.println`。
- `!383` 真机（2026-12-26，`device/reports/device-tests-atl-gtk-misc-20261226.md` §2）：本 +5/−0 rework jar
  `0312a976…` 在 arm64 设备 headless weston 下 **dialog-path PASS**（`showing the Dialog` / `Dialog.onCreate`，
  0 `NoSuchMethodError` / 0 `JNI DETECTED ERROR` / 0 SIGABRT / 0 SIGSEGV；dex vs 设备 stock 仅 builder 代码体 13→6 code units）；
  **dismiss-listener 点击回调闭环未证实**；设备已恢复 stock `f5f765df…`、无残留。
- `!379` 真机仍只到「弹窗出现、超时未点击」，点击→JS 回值闭环未上机；GTK !10837 / droid-juicer !46
  未上机（不属 ATL，指针见同一设备报告 §3/§4）。
- gate preflight 2026-12-26T04:25Z 重跑：`!383` PASS 21/WARN 0、`!379` PASS 21/WARN 0、`!373` PASS 20/WARN 1（U7），
  receipt TTL → `2026-12-26T08:25Z`。

## 重要口径（人工门）

- `!374` `!375` `!376` `!379` `!383` 的 commit message 建议稿由本 agent 起草，**必须由作者人工逐字复核/重写**
  （Mis012 12-18：`commit messages must be fully human-written`）。草稿仅供作者参考，不代表可直接 push。
- 任何 `git push` / `PUT merge_requests` / `POST notes` / `PUT discussions` / 转 ready 都**未执行**，均待放行。
