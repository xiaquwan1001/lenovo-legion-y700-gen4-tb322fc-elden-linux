# Lane B：危险原语与历史先例审计（16:13 abrupt 复位，只读）

## 1. 危险原语清单 + 16:13 路径可达性

路径 = `scripts/droidloom-61-upgrade.sh`（apply/rollback/check_all/stop_all/start_all）、`droidloom-61-stage.sh`、`droidloom-cell-override.sh`、`device-ctl`、`out/droidloom-r35-20261206/window.sh`。

| 原语 | file:line | 用途 | 可达性 |
|---|---|---|---|
| `rm -rf $LIB/runtime`（及 bin/framework/lib64 分件） | droidloom-61-upgrade.sh:323/328/333/338/349/395 | 清旧 runtime 后布 61 | **可达**（apply 主路）；只删 droidloom 目录，不动系统件 |
| `usys stop/start droidloom.service`（systemctl --user） | 61-upgrade.sh:136,247-259,768,773 | 停/起 cell | **可达**；#859 判定复位落在「停 cell 后 ~1 s」时序窗 |
| `systemctl stop/start $SYS_SVC`（droidloomd） | 61-upgrade.sh:247-259 | 停/起 supervisor | **可达**（stop_all 内） |
| `rm -rf` 临时目录 | 61-upgrade.sh:627/644/677；61-stage.sh:185；cell-override.sh:369 | mktemp 清理（trap） | 可达但无害（/tmp 临时件） |
| `kill-by-name`（kill -TERM 单 pid） | device-ctl:231-246 | 精确名杀进程（#821） | 仅显式调用；16:13 链路未用 |
| `boot-bootloader`（ssh `sync; systemctl reboot --reboot-argument=bootloader`） | device-ctl:924-945（soft_to_bootloader = lib-soft-bootloader.sh:43-77） | Linux→fastboot | device-ctl 有此子命令但 **apply 链路不调用** |
| `wait-fastboot` | device-ctl:904-920 | 轮询 fastboot 上线 | 只读；apply 链路不用 |
| `fastboot reboot/reboot-bootloader` | to-fastboot.sh:75-77、slot-switch.sh:94-95,179、android-ksu-flash.sh:138 | 进/出 BL | **不可达**（apply 链路无 fastboot） |
| `systemctl reboot`（含 `--reboot-argument=bootloader`） | elden-to-bootloader.sh:87-132、lib-soft-bootloader.sh:52-57 | 软进 BL | **不可达**于 16:13 链路 |
| `reboot2` | G1-24/TASKS 历史（已停用） | — | 不在现役脚本 |
| SysRq / `/proc/sysrq-trigger` | `archive/20261219-reports-old/script-redundancy-audit-20261112.md`（eldroid-bootctl 6 s sysrq-b 看门狗，历史） | 卡死兜底 | 现役 droidloom 链路无 |
| `qbootctl -m` | slot-switch.sh:139 | 写槽属性 | **不可达** |
| remoteproc stop（`echo stop > .../remoteproc0/state`） | 见 PITFALLS #773（非脚本内，历史操作） | — | **不可达**但已知会**整机复位** |
| `dd` 到块设备（misc/BCB） | elden-to-bootloader.sh:95-127 | 写 BCB | **不可达** |
| dpms/DRM 写 | g1-22-dpms-test.sh:26-61、driver-snapshot.sh:92（只读 cat） | DPMS 测试 | **不可达** |
| `pkill -f`/`killall`/`kill -9` | osk-flows.sh:632/659（pkill -f）、atl-opensles-shim.sh:950 等 | 清测试进程 | **不可达**于 apply 链路 |
| window.sh `boot_id` 守卫 | out/droidloom-r35-20261206/window.sh:193 | 检测主机重启 | 只读观测 |

**结论**：16:13 链路上唯一的「重副作用」原语 = `rm -rf $LIB/runtime*` + cell/supervisor 的 stop/start；**无任何 reboot/sysrq/fastboot/qbootctl/remoteproc/dd 原语可达**。脚本层不存在能直接发复位复位的命令。

## 2. 历史同型先例表

| 条目 | 根因 | 修法 | 与 16:13 相符？ |
|---|---|---|---|
| PITFALLS #859（sessions/859-…md，本事件本体） | 停 cell 后色带→整机复位，串口/journal 零 panic/shutdown；同日判别实验 6 组 0 复位（含完整 apply 重跑 14/14） | 不可复现，按间歇性/硬件面挂账；61 上机带 boot_id 守卫+串口切片 | 同事件；**判「非脚本直接缺陷」** |
| PITFALLS #855（855-…md） | 14:0x 那次 abrupt 复位：串口尾巴 = surfaceflinger 退出循环，shutdown/panic 标记 0；pstore 不可用（ramoops record_size=0） | 用在役 `elden-serial-logger` 取证 | **同型**（同为 cell teardown 伴随的 abrupt、零标记）；未定位根因 |
| PITFALLS #773（609-…md） | `echo stop > remoteproc0/state` **整机复位** | 禁用该操作，恢复手段 = reboot | 不符：apply 链路不写 remoteproc |
| PITFALLS #804（804-…md） | 设备侧守护进程只靠 trap 收尾，SSH 超时 SIGKILL ⇒ 孤儿 lisgd | setsid+timeout 双层 + 按进程组杀 + cleanup=failed 判 FAIL | 不符：孤儿不会引发整机复位；且 apply 不起测试守护 |
| PITFALLS #772（609-…md） | oneshot unit 每 190 s 杀健康 rpcd ⇒ DSP PD 泄漏 ENOSPC，传感器死 33 h | Type=simple + RestartPreventExitStatus=4 + [Unit] 限速 | 不符（是 systemd 误杀，非复位） |
| PITFALLS #712 / lib-soft-bootloader.sh:4-11 | `reboot bootloader` 软路径在 systemd 257 需 `--reboot-argument=` | 探测后选形态 | 不符：16:13 无 reboot 调用 |
| PITFALLS #368/#483/#484/#650 | reboot2/UEFI/暖复位后进 BL 卡死类 | 各自修复 | 不符：均为显式 reboot 路径，16:13 链路无 |

**判断**：仓库内不存在与 16:13 同型的「脚本直接命令导致复位」先例；最接近的同型是 #855（同为 cell teardown 伴随 abrupt、零标记、根因未定）。#859 的判别实验（只停 cell ×3、停 cell+停 droidloomd、tmpfs 压载全部 0 复位，完整 apply 重跑 0 复位）已把「stop_all 序列必然触发复位」证伪 ⇒ 更像间歇性/硬件面（证据已交 `~/hw-stability/evidence/inbox/20261206-y700-elden-abrupt-reset-color-bands/`）。

## 3. 最值得先补的防线（≤3）

1. **apply 链路单实例锁 + boot_id 守卫前置**：`droidloom-61-upgrade.sh --apply` 开头取 `/run/lock/droidloom-apply.lock`（flock），并在 stop_all 前记录 boot_id、每阶段复查；验收 = 并发/二次 apply 直接 rc=4 退出、复位后日志能指出「死在第几阶段」。
2. **stop_all 改「先观测后动作」且不许吞错**：`usys stop || true`（:249、:251）抹掉了 stop 的失败信号；改成失败落日志并计入判据，teardown 前串口切片自动落盘；验收 = 人为制造 stop 失败时窗口产物里能看到非零 rc 与串口文件。
3. **设备侧孤儿防线推广**（#804 模板）：apply 起的任何设备侧后台件一律 `setsid + timeout` 双层、按进程组杀、cleanup=failed 视为 FAIL；验收 = apply 中途 `kill -9` 外层后 60 s 内设备侧无 ppid=1 的残留进程。

## 残余不确定性
- 未读 out/ 下窗口完整产物与 hw-stability 证据包（纪律：只读仓内）。
- 色带→复位仅两条样本（12-05 20:48 与 12-06 16:13），硬件面假说（显示/PMIC）仓内无直接证据。
