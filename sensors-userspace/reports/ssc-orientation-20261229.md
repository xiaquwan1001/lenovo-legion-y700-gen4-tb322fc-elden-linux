# Y700 原厂 android.sensor.device_orientation(27) 能否从 SSC 独立获得（2026-12-29）

- 日期：2026-12-29（CST）
- 边界：**只读**。设备侧只做 SUID 发现 + GET_ATTRIBUTES（`ssc_sensor_new`），不 open、不发 513/514、不 enable、
  不改服务/配置/包、不重启、不唤屏；设备临时目录 `/tmp/ssc-orient-20261229.XXXXXXXX`（tmpfs，mode 0700）已删并复查。
- 产物：
  - 工具：`sensors-userspace/scripts/ssc-orientation-20261229/`（`probe-orient.c`、`suid-attr-dump.patch`、`prepare.sh`、
    `device-run.sh`、`run-locked.sh`、`analyze_orient.py`）
  - 证据：`sensors-userspace/reports/artifacts/ssc-orientation-20261229/`（`qemu-full-chain.log`、`device/`、`bundle/`）

## 0. 结论（数字先行）

1. **已证实（真机，只读）**：Y700 固件 SSC registry **存在独立传感器 `device_orient`**
   （SUID 响应 `data_type=device_orient n_uid=1`，UID high/low = `3746546065547073961` /
   `16650122606157002411`；属性 `id=0 name="Device Orientation"`、`id=1 vendor="QTI"`、
   `id=2 type="device_orient"`、`id=5 proto="sns_device_orient.proto"`、`id=4 version=1`、
   `id=16 stream_type=1`（**on-change**）、`id=6 sample_rate=[20, 20] Hz`、`id=3 available=1`）。
   ⇒ **可以从 SSC 独立获得**：任意 libssc 0.4.4+ 客户端用公开 API `ssc_sensor_new("device_orient")` 即可发现并读属性，
   不需要 Android HAL 参与，也不需要 enable。
2. **Android 侧对应关系（原厂 pre-unlock 备份，只读解析，未复制原件）**：`sensorservice-locked.txt` 列出
   `0x0000010f Device Orientation Non-wakeup` / `0x00000110 Device Orientation Wakeup`，vendor `QTI`、`ver: 1`、
   `type: android.sensor.device_orientation(27)`、`on-change`、`maxDelay=0us`；`Recent Sensor events` 有
   `Device Orientation Wakeup` 10 条（值 1.00/2.00/3.00），`WindowOrientationListener$OrientationSensorJudge`
   以 `samplingPeriod=66667us` 注册 `0x110`。Android 类型名/流类型/ver 与 SSC `device_orient` 逐项吻合
   （ver 1、on-change、QTI）。
3. **阳性对照（复现 12-27 基线）**：`accel` 发现成功，`id=6` = `25/50/100/200/400 Hz`、`id=16=0`（continuous）、
   `id=4=514`、`name=icm4x6xa`/`vendor=TDK-Invensense`、`available=1`，与 `libssc-attr-rate-list-20261227.md` 一致。
4. **阴性对照**：不存在的 `no_such_data_type_zz` → `SUIDRESP n_uid=0`、`No ... sensor available`、`rc=2`；
   候选名 `device_orientation`/`dev_orient`/`orientation`/`device_rotation`/`rotation` 均 `n_uid=0`（命名是 `device_orient`）。
5. **只读性**：整轮日志 `grep -c "Enabling sensor" = 0`；前后快照 diff 空（`iio-sensor-proxy.service=active`、
   `ssc-udp-relay.service=active`、`dpms=Off`、`probe-orient=0`、boot_id 不变）；远端 `TMP_CLEAN=1`。
6. **QEMU 对照（先于真机）**：`BOOT_WAIT=90 bash device/scripts/qemu-full-chain-smoke.sh device/out/Image-m8v5
   device/out/initramfs-slim.cpio.gz` → `FULL-CHAIN PASS (4/4)`、`QEMU_RC=0`、用时 12 s。
   之后 `device-ctl who` 确认「在线（Linux）host=elden」+ active 槽 `_b`，经 `device-lock.sh -w 120` 持锁执行。

## 1. 四层区分（避免把「Android 名」当「SSC 类型」）

| 层 | device_orientation(27) | accel（阳性对照） |
|---|---|---|
| Android 类型名（原厂 sensorservice） | `android.sensor.device_orientation(27)`，handle `0x10f`/`0x110` | `android.sensor.accelerometer(1)`，`0x0b`/`0x0c` |
| SSC data_type（属性 id=2） | `device_orient` | `accel` |
| 固件可见性（SUID） | 可见，`n_uid=1` | 可见，`n_uid=1` |
| 是否出事件（Android 原厂） | 有，Wakeup 最近 10 条（1/2/3） | 有，Non-wakeup 最近 50 条（3 轴） |
| 经 libssc 独立出事件 | **未证实**（本轮只读，未 enable/open） | 已在 12-24/12-28 其它报告证实 |

- `device_orient` 属性仅 10 项（id 0/1/2/3/4/5/6/9/16/19），无 rate 列表（`id=6` 为 `[20, 20]` 两值）；
  on-change 传感器不需要 rate 枚举，与 Android 侧 `maxDelay=0us|minDelay=0us` 一致。
- **未解**：空 data_type 全量枚举在本机返回 `SUIDRESP data_type= n_uid=1 uids=abababababababab:abababababababab`
  （疑似 hexagonrpcd/firmware 合成占位 UID，无逐类型列表）⇒ 全量枚举通道不可用；本轮改为 6 个候选名逐项查。
  因此「其它未知命名传感器是否存在」仍未解，但不影响 `device_orient` 已证实的结论。
- **未证实**：① libssc 直连 enable `device_orient` 后的事件内容/频率/wakeup 选择（本单禁止 enable，未测）；
  ② 原厂 HAL 是否由同一 `device_orient` 生成 `0x10f`/`0x110` 两个 wakeup 变体（SSC 默认只返回 1 个 UID，
   accel 同样如此，推测 wakeup 由 HAL/SEE 配置区分，未证实）。
- 更正（不改旧报告）：`libssc-attr-rate-list-20261227.md` 把 `id=4` 标为 `ON_CHANGE_MSG_ID(=514)`；按
  `libssc-common-private.h:54-80`，`id=4 = SSC_ATTRIBUTE_VERSION`（514 与 Android accel `ver: 514` 吻合；
  本单 `device_orient id=4=1` 与 Android `ver: 1` 吻合），无 `ON_CHANGE_MSG_ID` 属性常量。

## 2. 工具与复现

```
# 离线解析/自测（正反例 + 真实备份只读回归）
python3 sensors-userspace/scripts/ssc-orientation-20261229/analyze_orient.py selftest   # SELFTEST_PASS=6
python3 .../analyze_orient.py report \
  --android device/backup/HA2EXB0E-16+512/pre-unlock/sensorservice-locked.txt \
  --probe sensors-userspace/reports/artifacts/ssc-orientation-20261229/device/device-run.log
# 交叉编译（host；sysroot 需含 glib+qmi+qrtr+protobuf-c，如 /tmp/libssc2-0004b-20261229/work/sysroot）
QEMU_SYSROOT=<arm64 sysroot> bash .../prepare.sh <新输出目录>
# 持锁真机只读
device/scripts/device-lock.sh -w 120 bash .../run-locked.sh <bundle> <新证据目录>
```

- `suid-attr-dump.patch` 在 libssc `src/libssc-sensor.c` 加两段只读 `g_debug`：`SUIDRESP data_type=... n_uid=... uids=...`
  与 `ATTRPROBE id=... n=... f:/i:/s:/b:...`（不改控制流，唯一控制流改动是空 data_type 时不完成 task 以便外部 timeout 收集）。
- `probe-orient.c` 用公开 API `ssc_sensor_new(data_type)`（只 SUID + GET_ATTRIBUTES）；`PROBE` 行中
  `stream-type/sample-rate/available` 因 libssc 属性 GValue 类型不匹配显示 `(null)`
  （日志有 `g_value_set_uint/float/boolean` CRITICAL，与 12-27 报告 §4.2 同源）⇒ **以 libssc `g_debug` 行与
  `ATTRPROBE id=16/6/3` 为准**（`stream-type: on-change`、`sample-rate: 20.000000 Hz`、`available: yes`）。
- `analyze_orient.py selftest` 覆盖：Android 夹具正例（accel+device_orientation/on-change+事件）、
  SSC 探针正例（SUIDRESP+ATTRPROBE on-change）、阴性例（无 orientation 类型时保持「不证明固件/硬件缺失」措辞并
  标记 `readonly_ok=False` 当出现 `Enabling sensor`）、畸形输入容错、真实备份只读回归（sha 不变）。
  注：`verdict.ssc.orientation_candidates` 为「请求/看到的名字中匹配 orientation 的集合」，
  真正固件存在的是 `discovered_with_attrs` 的交集 = **`device_orient`**。

## 3. 真机读数（`device/device-run.log`，2026-12-29T09:11 CST）

- 上传件 sha256：`libssc.so.2 c5676a43…e32`、`probe-orient df74f658…84f`、`device-run.sh 1a491074…82b`（读回一致 3/3）。
- `accel`：`rc=0`，ATTRPROBE 25 条同 12-27。
- `wildcard-all`（data_type=""）：`rc=124`（外部 timeout，预期）；`SUIDRESP data_type= n_uid=1 uids=abab…`（占位）。
- `no_such_data_type_zz`：`rc=2`，`n_uid=0`。
- `device_orient`：`rc=0`，`ATTRPROBE`：`id=0 Device Orientation`、`id=1 QTI`、`id=2 device_orient`、
  `id=3 b:1`、`id=4 i:1`、`id=5 sns_device_orient.proto`、`id=6 f:20 f:20`、`id=9 i:25`、`id=16 i:1`、`id=19 i:0`；
  libssc 解析：`stream-type: on-change`、`sample-rate: 20.000000 Hz`、`available: yes`。
- 其余候选名：`device_orientation`/`dev_orient`/`orientation`/`device_rotation`/`rotation` 均 `rc=2`、`n_uid=0`。
- 前后快照：`pre.txt`/`post.txt` 逐字节一致（diff 0 行）；`pre.txt` 见 `device/pre.txt`。

## 4. 残余风险与限制

1. 只查了属性与 SUID；**未 enable**，故 libssc 独立出事件、20 Hz 实际报告、wakeup/非 wakeup 变体均未证实（需后续单独授权）。
2. 全量枚举通道失效（占位 UID abab…），若固件另有别名，本轮候选名列表可能遗漏（不证明不存在）。
3. `prepare.sh` 依赖宿主机 arm64 sysroot（glib/qmi/qrtr/protobuf-c）；仓内旧 `/tmp/b34-fix/sysroot` 已随 `kernel/cache`
   裁剪失效，本轮改用 `/tmp/libssc2-0004b-20261229/work/sysroot`（只读复用），复现时需显式传 `QEMU_SYSROOT`。
4. `libssc` 属性 GValue 类型不匹配导致 `PROBE` 行部分字段 `(null)`；以 `g_debug`/`ATTRPROBE` 为准，未改库行为。
5. 未部署、未安装、未提交；未改任何共享入口/任务板/既有报告。
