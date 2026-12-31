# Android ZUXOS 首启夹具上机（a2，2026-12-31）：BLOCKED（首启态缺失）

## 数字结论

- `pre` rc=0、`collect` rc=0（外观：锁屏/桌面，`device_provisioned=1`、`user_setup_complete=1`）、`slot-switch.sh a --reboot` rc=0（adb ~21 s 上线）。
- `run` 未启动（无首启向导，`com.zui.setupwizard/.SetupWizardActivity` 处于 `disabledComponents`，adb shell 无权 enable/default-state）。
- `slot-switch.sh b --reboot` rc=1（切槽+回 Linux 成功，仅 `boot_b 未确认 BOOT_SUCCESSFUL` 复读失败）；Linux `_b` 在线、active `_b`、屏幕 `drm_dpms=Off`。
- 夹具修复后 `fixture-selftest.sh` 68/0 PASS；本轮未达 L0 PASS（首启前提仍缺，需恢复首启态授权）。
- 证据目录：`Android/reports/artifacts/android-zuxos-firstboot-fixture-20261231T124147Z/`（含 collect/pre/post/screens/logs；末次 pre/post 因他任务持锁 rc=6 覆盖了 summary）。

## 实测读数

| 项 | 实测 | 判据 | 结果 |
|---|---|---|---|
| `who` pre | Linux 在线 / active `_b` / 内核 vk189 | Linux + `_b` | PASS |
| `pre` snapshot | uname `7.4.0-rc6-debug-vk189-…`；qbootctl `Active slot: _b`；boot_b `d7265948…e46b41`；misc `8ac9baa0…46881`；linux17_head `d2ffe8ec…`；drm_dpms `Off` / bl_power `4` / idle `uint32 0` | 只读基线 | PASS |
| slot-switch a | rc=0，`current-slot=a`，adb `HA2EXB0E` ~21 s 上线 | 外部既有入口 + 读回 | PASS |
| assert 组 A（collect） | `sys.boot_completed=1`、`_a`、指纹 `ZUXOS_1.5.10.259_260611_PRC:user/release-keys`、debuggable 0/0、adb_secure 1、verity disabled、Enforcing、uid 2000 | 组 A | PASS |
| 当前前台 | `com.zui.launcher/.drawer.NormalLauncher`（解锁后桌面；锁屏为 `com.android.systemui`） | 首启向导 S1–S5 | **已过首启** |
| `settings` | `global/device_provisioned=1`、`secure/user_setup_complete=1` | 首启需 0 | **FAIL/缺前提** |
| SetupWizardActivity | `pm list packages` 有 `com.zui.setupwizard`；`disabledComponents` 列 `com.zui.setupwizard.SetupWizardActivity`；`pm enable`/`default-state` 组件均 `SecurityException: Shell cannot change component state` | 仅探测 | 无首启向导可跑 |

## 本轮夹具修复（已落盘，selftest 68/0）

1. `lib-android-adb.sh` 多机白名单加入已登记他机 vivo V2454A `10AF5J0FHQ0039G`（此前未登记导致 `who` 门禁误报 rc=5；仍只打印不触碰、所有 adb 强制 `-s HA2EXB0E`）。
2. `post` 恢复比对不再硬编码过期基线（`vk212`/`misc ad7facb2`）：改用当前实测基线 `vk189`/`8ac9baa0…` + 增加 `uname pre==post`。
3. `linux17` 判据更正：该分区是 ext4 **rw 根文件系统**（`/dev/sda17`，挂载 `/`），头 16 MiB sha 每次 Linux 启动都会变（实测 `d2ffe8ec…` → `78fd43f8…`），不能作为「未写」相等判据；改为比对 `blkid UUID + 分区字节数`（`linux17_fs_id`），头 sha 只留作信息行。
4. `drm_dpms` 改为信息行，不再要求 pre==post（post 熄屏由 `fixture-screen-teardown.sh` 单独 PASS 断言覆盖）。

## 未解 / 需决定

1. **恢复首启态授权（阻塞）**：设备已是完成开机向导后的桌面态；`SetupWizardActivity` 被系统禁用且 shell 无权启用。需人工/派发方授权恢复首启态（Android 设置/recovery 的 factory reset，需人按键；或明确授权其他等价写操作），之后才能 `--collect` 采样首启锚点并跑 S1–S9。
2. **并发窗口**：本轮仍遇其他任务持设备锁（stevia-353）导致末次 pre/post `lock_busy` rc=6；夹具按相位取锁，完整 pre→a→run→b→post 需设备独占窗口。
3. `slot-switch.sh b --reboot` rc=1 的 `boot_b 未确认 BOOT_SUCCESSFUL` 读回复核（Linux 已起、active `_b`、boot_b sha 未变），非本夹具写入，建议槽工具侧跟进。
