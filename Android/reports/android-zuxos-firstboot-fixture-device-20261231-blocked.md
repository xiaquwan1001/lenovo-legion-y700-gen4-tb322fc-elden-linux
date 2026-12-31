# Android ZUXOS 首启夹具上机结果（2026-12-31，t-20261226-81570a）：BLOCKED

## 结论（数字先行）

- `pre` rc=0；`collect` rc=0（2 次只读采样）；`run` rc=6（`lock_busy`，设备被并发任务占用/切回 b）；`post` rc=1（`restore=diff`）。
- **未达 L0 PASS**：设备已处于完成开机向导后的状态，不存在首启向导屏；场景锚点无法按首启流程回填。
- 设备已收尾：Linux `_b` 在线、active `_b`、`boot_b` sha `d7265948…e46b41` 未变、屏幕已熄（`drm_dpms=Off`/`bl_power=4`）。
- 证据目录：`Android/reports/artifacts/android-zuxos-firstboot-fixture-20261231T111400Z/`

## 实测读数

| 项 | 实测 | 判据 | 结果 |
|---|---|---|---|
| `sys.boot_completed` | 1 | 1 | PASS |
| `ro.boot.slot_suffix`（run 时） | `_a` | `_a` | PASS |
| `ro.build.fingerprint` | `Lenovo/TB322FC_PRC/…/ZUXOS_1.5.10.259_260611_PRC:user/release-keys` | 同 | PASS |
| `ro.debuggable` / `ro.force.debuggable` / `ro.adb.secure` / `ro.boot.veritymode` / `getenforce` / `id -u` | 0 / 0 / 1 / disabled / Enforcing / 2000 | 组 A | PASS |
| `settings get global device_provisioned` | 1 | 首启需 0 | **已过首启** |
| `settings get secure user_setup_complete` | 1 | 首启需 0 | **已过首启** |
| `--collect` 采样（锁屏 + 解锁后桌面） | 控件树为 `com.android.systemui` 锁屏 / `com.zui.launcher` 桌面，无任何欢迎/语言/Wi-Fi/协议/登录/完成向导锚点 | S1–S5 | **FAIL/缺前提** |
| `am start -n com.zui.setupwizard/.SetupWizardActivity` | `Error: Activity class … does not exist`（`dumpsys package` 仍有组件声明，设备已 provisioned） | 仅探测 | 无首启向导可采集 |

## `post` restore=diff 的三项原因（均非本夹具写入）

1. `uname_r` 实测 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；场景 `R2` 硬断言含 `vk212`（旧基线，当前设备内核为 vk189，见 `device-ctl who`）。
2. `misc_head4k_sha` 实测 `8ac9baa0…`，头 4K 含 ASCII `bootonce-bootloader`；场景硬断言基线 `ad7facb2…`（全 0）。`pre` 采样本就已是 `8ac9baa0…`，`pre==post` 相等，但基线不匹配。
3. `linux17_head_sha`：`pre=dae94e5a…`，`post=cf4e2743…` 不等。期间有并发任务在设备锁间期内执行了 `slot-switch.sh b --reboot`（现象：本会话在 Android a 期间设备自动回到 Linux `_b`；19:22 捕获到其他 pi 进程持有设备锁执行 `slot-switch.sh b --reboot`），无法判定是否由并发写入或正常挂载元数据变化导致，`未解`。

## 并发/归因说明

- 同一时刻宿主有 4 个同批启动的 `pi` 进程在操作设备；`run` 因 `device-lock.sh` 报 `BUSY`（holder 为 `slot-switch.sh b --reboot`）返回 rc=6。
- 本会话未改任何脚本/场景文件，未做 factory reset / settings put / 写分区；只执行了只读 `--collect`、一次唤醒+上滑解锁、一次失败的 `am start` 探测、以及既有 `slot-switch.sh a --reboot` 与收尾熄屏。

## 需要人/派发方决定

1. 是否授权将设备置回首启态（factory reset 或等价清除 provisioned/setup 状态），否则首启向导锚点无法采样、S1–S5 无法执行。
2. 修正夹具 `R2` 的过期硬编码基线（`vk212`、`misc ad7facb2`、`linux17` 可比口径）后再重跑。
3. 多任务并发使用同一设备时，需整段设备会话互斥（当前夹具按相位取锁，相位间隙会被其他任务切槽打断）。
