# pms !418 rework 待发目录（2026-12-26）

对象：`World/Phosh/phosh-mobile-settings!418`（Draft）+ issue `#26`。
本地源树：`/tmp/pms-418-rework`（分支 `pms-418-rework`），单提交
**`4e27a1b2eccd763f2748768c06dd80d1360ee6e8`**，parent 上游 `main` `b8f6fe5aa085e9ccea36349a66a4a5d1246217d8`。
**本目录全部未外发**（未 push、未改 MR/issue）。

## 文件

| 文件 | 作用 |
|---|---|
| `0001-applications-panel-rebased-b8f6fe5.patch` | 单提交补丁 `b8f6fe5..4e27a1b2`（22 files, +1128/−22；含 UI `content` 修复） |
| `option-b-generic-reset-wording.patch` | Option B（泛化 Reset 文案）备料，相对 Option A 2 files +3/−3；已构建/上机验证（未推送，见 `reports/pms-418-option-b-20261231.md`） |
| `mr-description.md` | MR !418 英文描述草稿（1197 字符，含 `Closes #26` / `Signed-off-by` / `Assisted-by`） |
| `mr418-comment.md` | MR !418 英文评论草稿（rebase/format-check/设备复测状态 + 三问 + A/B 数字） |
| `send-commands.md` | 放行后的完整外发命令（force-push、PUT 描述、POST 评论、回读、record） |
| `dedup.json` / `flood.json` / `probe.json` | 投前查重/频率/通道证据（2026-12-26 09:47–09:48） |
| `pms418-rework-mr-receipt.json` / `pms418-rework-comment-receipt.json` | `upstream-gate check` receipt（TTL 4h，发前重跑） |
| `pms418-rework-mr-preflight.log` / `pms418-rework-comment-preflight.log` | 2026-12-26 12:31 预检日志 |

## 当前状态

- rebase + format-check：`check-style.py -d --sha b8f6fe5` rc=0、g-style/check-meson/check-po rc=0、`git diff --check` rc=0。
- 构建/单测（chroot `pms-418-rework2`）：ninja 388/388；`meson test force-adaptive application-sections` 2/2（12 tests）PASS。
- 修复：`src/ui/ms-applications-panel.ui` 顶层 `<child>` → `<property name="content">`，修复 Reset 点击时
  `ms_panel_add_toast()` assertion CRITICAL（toast 不显示）。
- 设备复测（commit 4e27a1b2）：功能面 6/6 PASS，`Gtk-CRITICAL=0 / CRITICAL=0 / assertion=0`，toast 可见，
  stock 已恢复；证据 `phosh/pms/reports/artifacts/pms-418-rework-retest-20261226/`。
- 预检（12:31 重跑）：MR `rc=0 FAIL=0 WARN=2`；评论 `rc=0 FAIL=0 WARN=2 SKIP=1`；`--reviewed-by` 待用户补。
- Option B（本地分支 `pms-418-option-b` 提交 `74cf7c03`，未推送）：check-style/g-style rc=0；chroot 构建 389/389、2/2 suites（12 tests）PASS；
  上机验证 Defaults 组文案与 toast “Application settings reset to default” PASS，日志 CRITICAL=0/assertion=0，stock 已恢复。
- 报告：`phosh/pms/pms-418/reports/pms-418-rework-20261226.md`、`phosh/pms/pms-418/reports/pms-418-rework-device-20261226.md`、`phosh/pms/pms-418/reports/pms-418-option-b-20261231.md`。
