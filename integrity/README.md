# integrity/ — 完整性与反作弊验证面（Play Integrity / AppSealing 风控）

主题：**Limbus 游戏存活（在 ARM Linux 上启动）的 AppSealing 反作弊探测面** 与 **Google Play Integrity** 的只读取证、复析与对照判据。
2026-12-25 从 `gaming/` 拆出（原属 `gaming/evidence|patches|reports|scripts` 下的 limbus 风控/Play Integrity 线）。

## 目录索引

| 目录 | 放什么 |
|---|---|
| `evidence/` | 设备侧只读采集原始件与派生分析：`zuxos-risk-20261225/`（ZUXOS a 槽 29 项风控面、SPIC 请求、Limbus 25 s 基线、ftrace 复析 `probe-20261225{a,b}/`）、`play-integrity-20261225/`（装真 Play Store 前后对照、`pi-after-store*/` 原始回包、`limbus-baseline-after-store/`） |
| `patches/` | `limbus-risk-droidloom-20261225/`（droidloom cell 只读对照探针 + README）、`droidloom-appsealing-identity-20261205/`（已 `RETIRED.md`，只留证据） |
| `reports/` | `limbus-risk-control-zuxos-20261225.md`：本轮唯一汇总报告（探测面表、风控实证、droidloom 落地清单） |
| `scripts/` | `zuxos-risk-probe.sh`（`collect` / `pi [--install]` / `limbus-baseline` / `list`）、`limbus-probe-analyze.py`（ftrace → 路径/属性/风险命中 TSV + summary，带 `--self-test`） |
| `archive/` | 归档位（`.ignore` 全忽略：默认检索跳过本目录全部内容；归档件按需落盘，不入库） |

报告入口：`integrity/reports/limbus-risk-control-zuxos-20261225.md`（结论数字在 §0）。

## 分工边界

- **`integrity/`**：只读的「反作弊在看什么 + 我们设备上实际暴露了什么」——ftrace 探测面复析、Play Integrity 实测、
  ZUXOS ↔ droidloom 逐项对照探针与判据。**不写设备**（不写 props/mounts/分区、不读不删 `.sealing_reports`、
  不用 ptrace/Frida）；设备动作一律由调用方在 `device/scripts/device-lock.sh` 持锁窗内执行，本目录脚本只做只读采集。
- **`Android/`**：原生 Android 槽的固件/AVB/KSU 恢复与刷写流程。AVB 免签 + KSU 的实测与刷写方案仍在
  `Android/docs/restore-259-AVB-KSU-2026-09-29.md`（留原位，本目录只引用不改）；`integrity/` 不承接其恢复流程，
  也不重复其报告。
- **`gaming/`**：x86/Steam/Proton 通用路线，以及 Limbus 游戏存活主线与历史 rootcap 捕获套件（`gaming/limbus/patches/limbus-rootcap-*`、
  `gaming/limbus/scripts/limbus-rootcap/` 的 ftrace kprobe/uprobe 采集器与 selftest 夹具）。本目录的
  `limbus-probe-analyze.py` 消费该套件产出的 ftrace dump；内存 strings 依据仍在
  `gaming/limbus/reports/limbus-rootcap-complete-20261225.md`（本轮未迁移，报告按原路径引用）。
- **`droidloom/`**：容器运行时主体、补丁与验收报告归 `droidloom/`。本目录只提供「droidloom cell 只读对照探针 +
  ZUXOS 基线」作为输入判据，不改 droidloom 运行时、不写其部署脚本。

## 使用入口

```sh
SERIAL=<serial> integrity/scripts/zuxos-risk-probe.sh collect OUTDIR
SERIAL=<serial> integrity/scripts/zuxos-risk-probe.sh pi --install OUTDIR
SERIAL=<serial> integrity/scripts/zuxos-risk-probe.sh limbus-baseline 25 OUTDIR
python3 integrity/scripts/limbus-probe-analyze.py TRACE --out-dir OUTDIR
python3 integrity/scripts/limbus-probe-analyze.py --self-test
```

脚本按 `$(dirname "$0")` 派生仓根（`ROOT`），不写死家目录；设备序列号走 `SERIAL` 环境变量，内置禁用名单
（vivo/P40）直接退出 2。设备侧探针 `device-droidloom-surface-probe.sh` 为 POSIX sh、只读、无需 root：
整文件 `scp`/`adb push` 到 `/tmp` 再跑。

## 来源

2026-12-25 拆分自 `gaming/`（来源路径与历史用 `git log --follow` 复核）：

- `gaming/steam-x86/evidence/play-integrity-20261225/` → `integrity/evidence/play-integrity-20261225/`
- `gaming/steam-x86/evidence/zuxos-risk-20261225/` → `integrity/evidence/zuxos-risk-20261225/`
- `gaming/patches/limbus-risk-droidloom-20261225/` → `integrity/patches/limbus-risk-droidloom-20261225/`
- `gaming/patches/droidloom-appsealing-identity-20261205/` → `integrity/patches/droidloom-appsealing-identity-20261205/`
- `gaming/limbus/reports/limbus-risk-control-zuxos-20261225.md` → `integrity/reports/limbus-risk-control-zuxos-20261225.md`
- `gaming/scripts/zuxos-risk-probe.sh`、`gaming/scripts/limbus-probe-analyze.py` → `integrity/scripts/`

## 红线

- 只读：不得因本目录脚本写分区/GPT/props/mounts，不删 `.sealing_reports`。
- 设备动作走 `device/scripts/device-lock.sh` 持锁；序列号用 `SERIAL` 覆盖，禁用 vivo/P40。
- 不把「去掉某条 root 路径」当唯一修补点（ZUXOS 实证：root 可见仍 `Kill Process=0`）。

## 收尾屏态终态口径（2026-12-27 增补）

- 根因：2026-12-26 夜夹具收尾后 Linux 显示器留在亮屏过夜 ⇒ 掉电 boot-loop。
- `scripts/zuxos-risk-probe.sh` 仅走 adb 目标（Android a 槽，无 Linux 面板）：
  - `collect` 只读 → 输出 `screen_teardown=N/A` + 原因（不改屏态）；
  - `pi` / `limbus-baseline` 会拉起 Android UI → 退出后尽力 `input keyevent KEYCODE_POWER/SLEEP`
    并记录 `android_screen=`，同时显式 `screen_teardown=N/A` + 原因（Linux dpms 不适用）；
  - `list` host-only → N/A。
- `patches/limbus-risk-droidloom-20261225/device-droidloom-surface-probe.sh` 为只读 TSV 探针
  → 末尾输出 `screen_teardown INFO N/A: ...` 行。
- 状态：syntax/本地只读运行验证；真机未上机。
