# phosh !2018 夹具 P0 — host-only 验收证据（2026-12-26 UTC）

边界：**未接触设备**（无 ssh/adb/fastboot/device-ctl 真连）、未 git add/commit/push。
真跑项（P0-2 真跑 / P0-4 设备上 enum-vals / P0-6..P0-8）仍需设备窗口，本目录只覆盖 host-only 可判部分。

| 件 | 日志 | host 判定 |
|---|---|---|
| P0-1 `sensors-userspace/scripts/sensorproxy-mock.py` | `p0-1-selftest.log` | `py_compile` rc=0；`dbus-run-session -- … --selftest` → `SELFTEST=PASS`，30/30 检查，rc=0 |
| P0-2 `sensors-userspace/scripts/sensorproxy-mock.sh` | `p0-2-mock.log` | `sh -n` rc=0；`--dry-run` up/emit/down/status 计划 rc=0、非法 orient rc=2、无参数 rc=2；**真跑未做（需设备）** |
| P0-3 `phosh/scripts/tools/uinput-power.c` + `uinput-power-build.sh` | `p0-3-uinput-power.log` | `--host` 编译 rc=0；`--list` 打印只广告 `KEY_POWER(116)`；`--dry-run` 事件序正确；aarch64 `-static` 编译 rc=0（`file` = ARM aarch64 statically linked） |
| P0-4 `phosh/shell/phosh-2018/scripts/phosh-2018-state-ctl.sh` | `p0-4-state-ctl.log` | `sh -n` rc=0；本机无 phosh → `state` rc=1（明确报错）；非法 transform / 未知子命令 rc=2；**`enum-vals` 真值需设备** |
| P0-5 `phosh/shell/phosh-2018/scripts/phosh-2018-fixture.sh` | `p0-5-fixture-dryrun.log` + `fixture-dryrun-out/{summary.txt,plan.txt}` | `bash -n` rc=0；缺 `BIN_SHA` → rc=2（dry-run 也 rc=2）；未实现 case（F2…）→ rc=2；`--dry-run` 全套 rc=0 并落 plan |

## 需设备窗口（未上机）项

1. `sensorproxy-mock.sh up/emit/down` 真跑：系统总线 own `net.hadess.SensorProxy` 需 root（policy 只放行 root/iio-sensor-proxy）；
   `busctl`/`systemctl` 文本口径（`busctl list` PID 列、`comm` 截断 `iio-sensor-pro`）需上机现查一次再写死。
2. `uinput-power` 是否触发 logind/phosh 的 `HandlePowerKey`（草案 §7 未解 5）、journal 精确锁屏行。
3. `state-ctl enum-vals` / `button-anchor` 需带调试符号的 phosh 才能解析枚举与结构体返回。
4. F1 部署/置档、F7、F8 读回的真实读数（本骨架只到 `--dry-run`）。
