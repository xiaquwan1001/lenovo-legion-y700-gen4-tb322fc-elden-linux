# 第四十五轮（2026-12-07）PLAN —— 键盘设置网格去重落设备 / ATL P0 链补 step 5（OpenSLES）

> 承接第四十四轮 idle 轮。本轮需求：可以上机、不发邮件；父会话做设备 lane，唯一子代理做 host lane。

## lane 表

| lane | 目标 | 执行者 | 写面（互斥） | gate | 资源 |
|---|---|---|---|---|---|
| **a** 网格去重落设备 | 第四十四轮收尾时发现 `T77` 留项「应用网格两份『键盘设置』」**未真正落到设备**：仓内 `packaging/elden-userland/files/usr/share/applications/elden-keyboard-settings.desktop` 已 `NoDisplay=true`，但设备 `/usr/share/applications/` 那份仍是 `NoDisplay=false`（deploy 未重跑）⇒ 用 `device-ctl put` 对齐 + 用 §23⑤ 的 `KBD_GRID_PROG` 现判「可见恰好 1 个且 Name 不撞」+ `deploy-desktop-shell.sh --check` 的 §23 读数；结 T77 该留项 | L0（设备单写者） | `reports/kbd-grid-dedup-r45-20261207.md`、`TASKS/next/T77.md`、`TASKS/NEXT.md`（T77 行） | `bash gate.sh --lane a` | 设备（device-lock 串行） |
| **b** ATL P0 补 step 5 | `scripts/atl-p0-build.sh` 增加 `--step 5` = 编上游 `src/libopensles-standalone`（源树已在 `out/atl-20261204/src/`，无网也能跑）→ 装进 P0 前缀（走 `scripts/atl-opensles-install.sh`）→ `--check` 判据；默认链改 1→5；加 `ATL_P0_DRYRUN=1` 离线印命令（不建窗不编）；不改其他脚本 | worker 子代理 | `scripts/atl-p0-build.sh`、`reports/atl-p0-step5-r45-20261207.md` | `bash gate.sh --lane b` | 纯本地（build-slot 只在本轮真编时用；子代理默认只跑 dry-run + 若耗时 <10 min 可真编） |

**顺序**：b 与 a 可并行（写面不相交：`scripts/atl-p0-build.sh` vs 设备 + T77 文档）。

**禁止**：任何 lane 不得 SMTP / 不得 issue·MR 评论 / 不得 push；设备只做本 lane 声明的 put 与只读查询。

## 判据

- **a**：① 设备 `elden-keyboard-settings.desktop` 的 `NoDisplay=true`（`device-ctl ssh` 现查）；
  ② `KBD_GRID_PROG` 输出 `VISIBLE` 行数 = 1 且 `Name=` 无重复（`kbd_grid_verdict` rc=0）；
  ③ 两份 `.desktop` 的 sha256 与仓内一致（`device-ctl get` 比对）；④ 报告含 put 前后读数与阴性对照
  （把 v1 复制成第二个同名件 ⇒ 判据必须变红，判完删掉）。
- **b**：① `bash -n scripts/atl-p0-build.sh` rc=0；② `ATL_P0_DRYRUN=1 bash scripts/atl-p0-build.sh --step 5` rc=0 且打印
  「build / install / check」三条命令；③ `--step 6` rc=90（用法错不静默通过）；④ 真跑 `--step 5` 时
  `scripts/atl-opensles-install.sh --prefix ~/.local/atl-20261204 --check` rc=0（= P0 前缀里有真库）；
  ⑤ 报告含命令 + 原始输出；⑥ 不改 `scripts/atl-opensles-install.sh`、不碰设备。

## 收尾（L0）

`bash gate.sh --all`、`~/.pi/agent/bin/docs-health --brief`、`scripts/check-doctor.sh` ⇒ FAIL=0；
`python3 scripts/reports-index.py --write` 后 `reports-orphan-check.py --check` rc=0；`git commit`。
