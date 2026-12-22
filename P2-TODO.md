# P2-TODO — y700-elden（agent-extras P2 审计分支）

- 日期：2026-12-22
- 源仓：`/home/xuqianhui/y700-elden`（只读，本轮未改动）
- 我方 worktree：`/home/xuqianhui/worktrees/agent-extras/y700-elden`
- 分支：`agent-extras-p2/y700-elden`，基线 `f857721af4 feat(atl): 投出 WebView JS 对话框回调上游 MR !379`
- 源仓当时状态（不带走、不覆盖）：`main`，1 项未跟踪：`phosh/reports/pms-mr418-tyrylu-a11y-20261221.md`；脏项为对方在写报告，不属 P2。
- 规模提示：源 `.git` 2.7 GB（11407 个跟踪文件，含 kernel/；worktree 检出约 300 MB），已建独立 worktree；未复制 ignored 产物（`.pi/`、`atl/reports/artifacts/` 等）。
- 约束：不 push / 不 merge 到对方仓；不动源仓、不做设备动作。

## 审计得到的 P2 项

1. [x] **与 agent-extras 收集/占位、tablet-sync 的路径耦合（已复核 + README 落档）**
   - **vscreen**：`~/bin/vscreen` 已是 agent-extras 兼容软链 → `/home/xuqianhui/agent-extras/agent-generic/vscreen`；本仓 `atl/` 脚本/reports/门禁大量调用 `vscreen`（`command -v vscreen`、`vscreen exec lob-remake`、`vscreen status`，以及历史 gate 检查「唯一入口在机：/home/xuqianhui/bin/vscreen」）。软链保持兼容；若删/移 `~/bin/vscreen` 或 agent-extras 实体，会直接打红 ATL 门与脚本。vscreen 自身依赖 `~/limbus-auto/tools/headless/sway-headless.conf`（不在 agent-extras，仍在原处）。
   - **pi-sudo**：`device/docs/RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md` 引用 `pi-sudo probe` / `pi-sudo ip-addr ...`；`~/.local/bin/pi-sudo` 现为 agent-extras 兼容软链（外部依赖 `/usr/local/sbin/pi-root` 不变）。
   - **host-budget / slots**：`AGENTS.md` 硬规则 17 与 `device/scripts/env-build.sh`（`kbuild()`）调用 `build-slot take/drop`；`slots` 入口在 `~/cross-project-gate/bin/slots`，再调 host-budget 的 PATH 入口（`~/.local/bin/{build-slot,mem-slot,dev-lease,host-load}`）。改名/迁移 host-budget 时需同步检查本仓 `env-build.sh` 的 `command -v build-slot` 与文档。
   - **tablet-sync**：`~/.pi/agent/tablet-sync/sync-tablet-agent`（源码在 `~/.pi/agent` 仓）把配置/技能/记忆/插件/CLI 入口同步到平板 `xuqianhui1001`，README 的 tier B 触发点调用本仓 `device/scripts/deploy-tablet-devenv.sh`（旧根 `scripts/` 已随 2026-12-21 分仓移除）；其 manifest 同步 `bin/` 时跳过宿主专属软链（含外部 cross-project-gate 等）。本仓与它是「配置面 ↔ 设备部署面」交接，改任一侧需联测 `sync-tablet-agent --selftest` / `--check`。
   - **通知状态**（`agent-extras/placeholders/NOTIFY.md`）：`~/y700-elden` 已通知 session `42d9cf9f-c9fb-4796-99af-a36967e53696`（pid 1510778）；同目录另一在线会话 `b8c2bc7b-9a76-4513-bea-040935783804`（pid 339408）未单独通知（避免重复）；幂等键 `agent-extras-notice-y700-elden`。
2. [x] **源仓未跟踪文件（只记录）**：`phosh/reports/pms-mr418-tyrylu-a11y-20261221.md` 不带走；合并前由对方处理。
3. [x] **无额外重项**：本仓已有 3+ 远端（github `xiaquwan1001/lenovo-legion-y700-gen4-tb322fc-elden-linux`、origin/ustc `xqh/y700-elden` 等）；`AGENTS.md` 13 KB 超 docs-health 10 KB 阈值已在源仓报告中（不属本 P2，不在此改）。

## 本轮已做 / 未做

- 已做：建独立 worktree（约 300 MB，含跟踪源码/文档，不带 ignored 运行态与 `.pi/`）；新增 `P2-TODO.md` 并提交到 `agent-extras-p2/y700-elden`（不 push）。
- 未做：未改 vscreen/host-budget/pi-sudo/tablet-sync 相关路径或软链、未改 `AGENTS.md`/脚本、未动源仓未跟踪报告、未做设备动作、未 push。

## 合并前置条件 / 注意事项

1. 任何 agent-extras 路径调整（vscreen、pi-sudo 实体迁移或删除）都必须先确认本仓 `atl/scripts/*`、`device/scripts/*` 与历史 gate 仍兼容；兼容软链是当前唯一接口，不要只改实体路径。
2. 合并前对方收口脏报告并 rebase；本分支只新增 `P2-TODO.md`（进度文档，按规则 28 合入 `main` 前删除/改名归档，否则可能被 `docs-health --only progress-doc` 判红）。
3. tablet-sync 侧改动需与 `~/.pi/agent` 的 manifest/脚本同轮联测；本分支不执行同步/不改设备。

## 第二轮复核与落地（2026-12-22，agent-extras-p2/y700-elden）

- **README 增节**：新增「7. 外部运行环境与路径耦合（宿主/平板侧）」——vscreen、pi-sudo、slots/host-budget、tablet-sync、agent-extras 占位/通知五条耦合，以及硬编码宿主路径盘点（只写文档，不改脚本/软链）。
- **路径核实**：当前 `device/scripts/deploy-tablet-devenv.sh`、`device/scripts/device-ctl` 在盘且可执行；旧根 `scripts/` 已不存在（`y700-elden/scripts/...` 旧引用仅存于历史 patch README / PROGRESS，非当前脚本调用）。
- **跨仓发现**：`~/.pi/agent` worktree 的 `tablet-sync/README.md` 与 `tablet-sync/sync-tablet-agent` 仍写旧 `y700-elden/scripts/{deploy-tablet-devenv.sh,device-ctl}`，已在 pi-agent-config 分支同步修正（见其 P2-TODO）；本分支未改 tablet-sync。
- **验证与边界**：`git diff --check` 通过；未改 `AGENTS.md`、未改任何脚本/配置值、未动源仓未跟踪报告、未做设备动作、未 push。
