# PLAN: lane-kbd-settings — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §1 行 `D18`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

自研「键盘设置」GUI **v1 已上机**（`packaging/elden-userland/extra/usr/local/bin/elden-kbd-settings`，GTK4/Adw 851 行，
`--selftest` **15/15 PASS**，`deploy-desktop-shell.sh §23` 五条判据全过）；
四类控制面里 **词库引擎「能列不能改」**（`Completers default='pipe'`，可切换集合 `pipe|hunspell|''`，切走会断拼音）、
**自定义功能键「需上游」**（0.59 无运行期入口，grid 键在 gresource，改布局要重编，本版不做）；
震动/按键声音两个软件链缺口已于 2026-11-30 修通（上游 `feedbackd` 0.8.11 已覆盖 `aw86927-haptics`；`button-pressed.oga` 已装）。

## 2. 开放项清单

- ① 词库引擎切换面（能列不能改）：暴露/锁定可切换集合 `pipe|hunspell|''`，并保证「切走不断拼音」有明确提示或禁用项。
  源：`TASKS/dim/D18.md`「★2026-11-30 v1 上机」四类控制面表「词库引擎」行。
- ② 自定义功能键的**字符键**文档化（`G_RESOURCE_OVERLAYS` 本机可做）；**功能键**需上游，本版不做。源：同表「自定义功能键」行 +
  「★2026-11-30 上游化评估」④。
- ③ GUI 提权安全面：`elden-keyboard-apply` 会整体改写 `/etc/environment`，接 GUI 提权必须配窄 polkit action（限定可执行文件与参数）
  或只允许 wheel 组；v1 现状无 pkexec。源：`TASKS/dim/D18.md` L7 开放项⑦。
- ④ 部署门与自检维持：`deploy-desktop-shell.sh §16/§23` 判据、`--selftest 15/15`、`scripts/deploy-haptic-sound.sh --check`
  （含「上游已覆盖就 SKIP」分支）。源：同文件 §16/§23 段 +「★2026-11-30 落地（父代理）」段。
- ⑤ 待观察：`/etc/elden-keyboard.conf` 的 `ELDEN_OSK_HAPTIC_*` 在 0.59 二进制命中 0（已废）⇒ 键名文档要随栈更新，避免误导。
  源：「★2026-11-30 v1 上机」表「震动强度」行。
- **＋A 片（不在本 lane）**：新增引擎（注册/协议属上游 `pos-completer-manager.c:92/112`，`#28`/`#57` open）、
  自定义功能键的功能键入口（`#96`/`#62`/`#127` open）→ 是否立 A 类行**待用户裁决**（报告 §5-B1），本 lane 不建 A 行。

## 3. 判据

- 自检：`packaging/elden-userland/extra/usr/local/bin/elden-kbd-settings --selftest` → 15/15 PASS（含「终态 = 原值」断言）。
- 部署门：`bash scripts/deploy-desktop-shell.sh --check` → `§23` 五条判据全过且 MISS=0。
- 词库引擎现态读数：`gsettings get sm.puri.phosh.osk.Completers default`（实测 schema 是 `sm.puri.phosh.osk.Completers`，不是 `sm.puri.OSK0`）。
- 震动/声音链：`bash scripts/deploy-haptic-sound.sh --check`；`udevadm info /sys/class/input/event2` 含 `FEEDBACKD_TYPE=vibra`；`ffrumble` 阳性对照。
- ① 的判据（无现成自动判据，需按项立）：切换引擎后拼音仍可用（`Completers default=pipe` 可回退）为最低验收线。

## 4. 指针

- 源：`TASKS/dim/D18.md`（L7 +「★2026-11-30 v1 上机」/「两个缺口已修」/「上游化评估」/「落地（父代理）」四节）。
- 报告：`archive/20261219-reports-old/d18-kbd-settings-v1-20261130.md`、`archive/20261219-reports-old/d18-upstream-eval-20261130.md`、`archive/20261219-reports-old/haptic-sound-fix-20261130.md`、
  `archive/20261219-reports-old/feedbackd-0811-upgrade-20261130.md`；计划件 `.pi/plans/2026-11-25-keyboard-settings-gui.md`。
- 件：`packaging/elden-userland/files/{usr/local/bin/elden-keyboard-settings,usr/local/sbin/elden-keyboard-apply,usr/share/applications/elden-keyboard-settings.desktop,etc/elden-keyboard.conf}`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §1（D18 行）、§5-B1（＋A 片裁决）。

需人片 → `TASKS/HUMAN.md`（待裁决组）：GUI 目视一次 + 实际手感（震动强度是否合适、按键音是否吵，自动化判不了）。
