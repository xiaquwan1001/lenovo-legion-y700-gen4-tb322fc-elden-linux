# Cell APK 与 ZUXOS 实机系统库核对（2026-12-30）

**2/2 个 APK 的字节数和 SHA-256 符合预期，3/3 个宿主副本与 cell 实测一致，ZUXOS `_a` 的 2/2 个系统库命中指定摘要。** Cell 与 ZUXOS 的两对同名库均不同；仅据文件差异，运行时行为和应用退出原因仍**未证实**。回到 Linux `_b`，熄屏读回 `Off/4/4`；补清理后本窗临时文件 **0** 个，锁复核 `free`。

任务 `t-20261230-bee2c1`。主窗 12:36:09–12:43:08 UTC，12:44:17 UTC 另持锁补清理。续测只在宿主复核，不重切槽。见[终态](../evidence/device-readonly-apk-lib-20261230/final-state.txt)和[离线复算](../evidence/device-readonly-apk-lib-20261230/logs/13-host-verification.log)。

## 文件与身份

| 来源 | 文件 | 字节数 | 实测 SHA-256 |
|---|---|---:|---|
| cell | `base.apk` | 34,559,864 | `27ebaf490ddf2a7f3b68744afbdbc957ae698d208d12a170787b1947d6a439df` |
| cell | `split_config.arm64_v8a.apk` | 70,592,496 | `a37db6006e3055071b39c6ae8f503bca43651d4d8fbc4f2f838b6662837d4c18` |
| cell | `libandroid_runtime.so` | 3,049,352 | `d1813f941610e745fed17043c58ceb9948dceeaa5c7a4adb7766bc0d6cbaac5f` |
| cell | APEX `libc.so` | 1,362,528 | `ca50882f8f3dd01821378d529740096f177f272f68bcb701759c727d50bcdae6` |
| ZUXOS `_a` | `libandroid_runtime.so` | 3,105,472 | `0bc74694edb1e6beeaf83a5fcef702056a169894185ba472c83534b7685389cf` |
| ZUXOS `_a` | APEX `libc.so` | 1,226,152 | `62aaee6b74567fcb6c9e604bc3ef5f8b287f15b91fde33a3cbd8a1060a47c970` |

- [Cell 采集](../evidence/device-readonly-apk-lib-20261230/logs/01-cell-capture.log)：SDK 37，`getenforce=Disabled`。平板 SSH 内限定 `adb -s 10.177.0.2:5555`，用 `pm path com.ProjectMoon.LimbusCompany` 定位、`exec-out cat` 流到宿主。仅表中前三项保存在 `device/out/limbus-apk-20261230/`（Git 忽略）；第三项名为 `cell-libandroid_runtime.so`，`readelf -n` 得 Build ID `c03dc1794674efb0b54099259ed8bfa4`。未拷 Unity split。见 [APK](../evidence/device-readonly-apk-lib-20261230/raw/apk-verify.txt) 和 [ELF](../evidence/device-readonly-apk-lib-20261230/raw/cell-lib-info.txt)。
- [ZUXOS 身份](../evidence/device-readonly-apk-lib-20261230/raw/zuxos-identity.txt)：从 `adb devices -l` 选 TB322FC，以 `adb -s "$SER" shell` 读取 `getprop`、`getenforce`、boot ID。`_a`、`sys.boot_completed=1`、SDK 36、`ZUXOS_1.5.10.259_260611_PRC`、`Enforcing`。
- 两侧用 `stat -c %s`、`readlink`、`sha256sum` 核对。`/system/lib64/libandroid_runtime.so` 是普通文件，`readlink` 空不是拒绝；`/system/lib64/libc.so` 均指向 `/apex/com.android.runtime/lib64/bionic/libc.so`。ZUXOS 数值来自[实机记录](../evidence/device-readonly-apk-lib-20261230/raw/zuxos-lib-info.txt)，不是宿主 ROM 替代值。目标文件读取 `denied=0`。

## 两次切槽返回 1，按实测判读

1. [去程](../evidence/device-readonly-apk-lib-20261230/logs/05-slot-switch-a.log) `slot-switch.sh a --reboot` 读回 `current-slot=a`，但等待器序列号为空，300 秒超时。随后[枚举](../evidence/device-readonly-apk-lib-20261230/logs/06-detect-serial.log)和上述 `_a` 身份确认 Android 已启动。
2. [回程](../evidence/device-readonly-apk-lib-20261230/logs/07-slot-switch-b.log) `SER="$SER" slot-switch.sh b --reboot` 读回 `current-slot=b`，成功标记检查没有得到脚本要求的 `boot_b … succ=1` 文本。[独立读回](../evidence/device-readonly-apk-lib-20261230/logs/08-linux-post.log) `device-ctl who` 在线 Linux `_b`，`qbootctl -c` 为 `_b`，`-n b`、`-n a` 均为 `is marked successful`。三个 boot ID 依次为 `dda35772-6c70-4930-b2bf-7624f6572377` → `f139d4f8-9a2c-4622-9e2e-0512f76e1947` → `f1dac1ba-affa-4795-8455-b629a3ac3d41`。

## 收尾与边界

- [锁内记录](../evidence/device-readonly-apk-lib-20261230/logs/00-preflight.log) `DEVICE_LOCK_HELD=1`，主窗前后 `free`。`fixture-screen-teardown.sh --mode blank` [读回](../evidence/device-readonly-apk-lib-20261230/restore/screen-teardown-device-readonly-apk-lib.txt)与回程 Linux boot ID 一致，`drm_dpms=Off bl_power=4 fb_blank=4`，[夹具判定](../evidence/device-readonly-apk-lib-20261230/logs/09-screen-teardown.log) `PASS`。
- [初版汇总](../evidence/device-readonly-apk-lib-20261230/logs/00-final-state.initial.txt) 中的 **6 不是文件数**：[原始差集](../evidence/device-readonly-apk-lib-20261230/raw/tablet-tmp-new-residue.txt)混入 3 行排序错误、2 项基线已有的 `.font-unix` 和 `.ICE-unix`，只剩 `fixture-screen-teardown.sh`。按回到 `_b` 后的[同次启动基线](../evidence/device-readonly-apk-lib-20261230/raw/tablet-tmp-post-return.txt)比较文件名集合：20 → 上传后 22 → 首清后 21。[另持锁补清理](../evidence/device-readonly-apk-lib-20261230/logs/11-tmp-cleanup-fix.log)前后 20 → 19，只移除剩余脚本。相对基线多 1 个 `power-profiles-daemon` 私有目录，少 `chrony`、`systemd-localed` 各 1 个私有目录，**不是整个 `/tmp` 零变化**。本窗两份夹具均无残留；[cell 清单](../evidence/device-readonly-apk-lib-20261230/raw/cell-tmp-post.txt)前后相同，均 2 项。[14:51:25 UTC 宿主锁复核](../evidence/device-readonly-apk-lib-20261230/logs/12-lock-recheck.log) `free`。
- 只读指 APK、系统库与应用数据采集。切槽会更新活动槽及启动标记，另有重启、熄屏与夹具临时文件写删，不称整机零写入。未读、写、删 `.sealing_reports`，未向 P40/vivo 下发设备命令；未暂存、提交、推送。

## 宿主复核

在仓库根运行（需保留上述 3 个忽略文件、Python ≥ 3.11 和 `readelf`）：

```sh
python3 integrity/evidence/device-readonly-apk-lib-20261230/scripts/verify-host.py
```

预期退出 0，末行 `recorded_lock=free offline_check=PASS`。检查的是留存记录，不代表此刻设备现态。采集入口已加防重放检查，不用它重验。
