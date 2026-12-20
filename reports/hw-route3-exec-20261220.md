# 路线 3 设备侧执行记录（G1 → G2 → G4 → G5）— 2026-12-20

> 角色：worker（设备执行）。依据 = `reports/route-plan-20261220-hw.md` 的 G1→G2→G4→G5 门序。
> 用户 2026-12-20 放行：传感器恢复允许放行（不导致设备挂死的复位风险可接受）；iris 功能复跑与 GPU 只读核验按推荐继续。
> 边界：未改 peer 39 项脏改动；未改 SSOT/既有报告；未 commit；未 stop droidloomd/droidloom；未动分区/GPT/槽位/内核；所有设备访问经 `scripts/device-lock.sh`；未 `pkill -f`；未写 adb；未 `remoteproc stop`；未 `unmask hexagonrpcd*`。
> 设备：TB322FC/elden，`root@192.168.7.1`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（vk212），boot_id `90621bb8-2b9f-44b5-80f4-3e32fcecf0b3`（G1 时，uptime 14976 s）。
> 原始日志目录：`out/hw-route3-20261220/`（`logs/` `iris/`）。

## 0. 状态摘要（边做边写）

| 门 | 结论 | 关键数字 |
|---|---|---|
| G1 只读门 | **PASS**（`forensic-channel --check` 1 项假红，见 §1.4） | firmware-audit 120/120 rc=0；GPU 判据全绿；iris 节点/格式 4；sensorspd 安全态 |
| G2 iris framemd5 | **PASS** | A0=4；H.264 90/90 mismatch=0；HEVC 90/90 mismatch=0；6 反例串 0；rc=0 |
| G4 传感器单变量 attach | **PASS** | 无复位；active/running/success/NRestarts=0；etime 226 s；overlay 18628/6851/9/3；三属性 true×3；ssccli Z≈-9.45 |
| G5 enable + 软重启 | **PASS** | boot 10→11 行（+1）；sensorspd enabled/active/running NRestarts=0；三属性 true×3；overlay 18628/6851/3/9；failed=0；sync ready 4 s |

---

## 1. G1 只读门（2026-12-20 15:21–15:2x CST）

原始日志：`out/hw-route3-20261220/logs/01-who.log`、`g1-device.log`、`g1-firmware-audit.log`、`g1-forensic-check.log`、`g1b-gpu-dmesg.log`、`g1c-pstore-gpu.log`。

### 1.1 设备身份 / 内核 / 存储

- `scripts/device-ctl who` = 本机平板在线（Linux），内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，host=elden；adb 侧仅 P40pro（未触碰）。
- 设备侧 `uname -r` = 同上；`uptime_s=14976`；`boot_id=90621bb8-2b9f-44b5-80f4-3e32fcecf0b3`；设备时间 `2026-12-20T15:21:09+08:00`。
- `/tmp` 可用 7,203,200 KiB（tmpfs 7.0 GiB，已用 1%）⇒ 足够放 framemd5 素材。
- device-lock 起止：`scripts/device-lock.sh --status` = free；所有设备命令逐条经 device-lock。

### 1.2 固件审计（G1 门）

```
$ scripts/device-lock.sh env FW_SSH=root@192.168.7.1 bash scripts/firmware-audit.sh --check
[ok] ① 盘→表：设备 120 个文件，未记账 0，sha 不一致 0，坏行 0
[ok] ② 表→盘：台账 120 条，盘上缺失 0，sha 不一致 0，坏行 0
[info] ③ 台账按 replaceability 计数：upstream=101 unknown=1 selfmade=1 vendor-only=17
rc=0
```
- iris 固件：`/lib/firmware/qcom/vpu/vpu35_p4.mbn` sha256 `9f6352d526f39bc3f25b6d670ba9f4a18ebd9dea57e043683b70a301e22ee6c7`，2,392,776 B（与预期一致）。

### 1.3 iris 节点 / 驱动（G1 只读）

- `lsmod | grep -c '^qcom_iris'` = **1**；`/dev/video17` `crw-rw----+ root video`（uaccess ACL 在）、`/dev/video18` 同。
- `readlink /sys/bus/platform/devices/aa00000.video-codec/driver` = `qcom-iris`；`v4l2-ctl -d /dev/video17 --info` = `Driver name: iris_driver` / `Card type: Iris Decoder` / `Driver version: 7.4.0`。
- `v4l2-ctl -d /dev/video17 --list-formats`（capture） = **4 项**：`[0] NV12`、`[1] Q08C`、`[2] P010`、`[3] Q10C` ⇒ ubwc 分支（期望 4）。

### 1.4 取证通道（`forensic-channel.sh --check`）

```
$ bash scripts/forensic-channel.sh --check
  [ok]   serial: elden-serial-logger.service active
  [ok]   serial: 日志新鲜 /var/log/elden-serial/ttyACM0.log (986099 B, 11s 前)
  [ok]   serial: serial-fanout.sh 进程在
  [ok]   serial: 最近一次开流之后采到过内核启动头（跨过一次启动）
  [FAIL] pstore: mounted=1 blkdev=/dev/disk/by-partlabel/pstoreblk attached=0（pstore-catch.service 没跑成？）
  [ok]   kdump: kexec_crash_loaded=1 / crash_size=805306368 B
  [ok]   ramoops: DT status=disabled（按设计禁用）
VERDICT: FAIL（红项见上）  rc=1
```

**根因（假红，经父代理 2026-12-20 裁决 A 认定；本脚本不改，留后续修法）**：`attached=$(dmesg | grep -c "pstore_blk: attached")` 读的是 **dmesg 环**；本 boot（11:11 起）dmesg 环已回绕（2737 行、首条 ts=579 s、`grep pstore`=0），开机期 `pstore_blk: attached` 被 `msm_dsi … timing` 类日志冲掉。

**等价证据（通道实际健康，只读）**：
- `journalctl -k -b`：`pstore_zone: registered pstore_blk as backend for kmsg(Oops,panic_write) pmsg console`、`pstore: Registered pstore_blk as persistent store backend`、`printk: legacy console [pstore_blk-1] enabled`、`pstore_blk: attached /dev/disk/by-partlabel/pstoreblk (8388608)`（11:11:42）。
- `/sys/fs/pstore` 挂载 ok（`none /sys/fs/pstore pstore`）；`pstore-catch.service` 本 boot `backend blkdev=/dev/disk/by-partlabel/pstoreblk` → `archived console-pstore_blk-0` → Deactivated successfully。
- `/var/log/pstore` 已有本 boot 归档 `20261220-111142-console-pstore_blk-0`（98106 B；上一轮 10:39 那份 184580 B 也在）。
- 宿主串口 logger active + fanout 在 + 日志新鲜（986099 B，11 s 前）；kdump loaded=1 / crash_size=805306368。

### 1.5 传感器只读前置（安全态）

| 项 | 实测 | 预期 | 判定 |
|---|---|---|---|
| 安全态 units | `elden-sensorspd` disabled/inactive(dead) `NRestarts=0 ExecMainStatus=0 Type=simple`；`elden-sensorproxy-sync` enabled/inactive；`iio-sensor-proxy` static/inactive | 同 | ✅ |
| `hexagonrpcd*` | `hexagonrpcd.service -> /dev/null`；`hexagonrpcd-adsp-sensorspd.service -> /usr/lib/systemd/system/hexagonrpcd.service`（resolved masked） | masked | ✅ |
| wants 链接 | `/etc/systemd/system/*.wants/elden-sensorspd.service` 不存在 | 无 | ✅ |
| `/var/lib/hrpcd-root` | `sns_reg.conf` 271 B root:root sha `577bae86c5cc0521c41514459c0a6b81655c911f1225fdf32165ad145d96f2ee`；registry 顶层 **345** 文件、无 `registry/registry`；`DIR` 3 B、`sns_reg_version` 9 B（`version=1`）、`parsed_file_list.csv` 15719 B | 同 | ✅ |
| 备份 | `/var/lib/hrpcd-root.bak-20261219` 在 | 在 | ✅ |
| 二进制 | `/usr/local/bin/hexagonrpcd-patched` 68704 B root:root sha `55ac86a038f7fe326049deb7846cc9769536b3df22c1f95cf245d81c7a9c76f2`；`/usr/local/lib/libhexagonrpc.so*` 不存在；`-h` 出 usage；ldd 仅 libc/ld（静态件） | 同 | ✅ |
| overlay | `/var/lib/hexagonrpc` 非空：4 件 + 6 目录（`cam_registry_dump.txt`、`registry/fstempfile`、`registry/registry/DIR`、`registry/sns_reg_version`）+ `mnt/vendor/persist/sensors/{registry/registry}` 目录；`stat 755 fastrpc:fastrpc`；`fastrpc` uid=975 gid=994，目录可写、sns_reg.conf 可读 | G4 前须备份并清空 | ❌（待 G4 清） |
| 设备节点/rc | `/dev/fastrpc-adsp` `crw-rw---- fastrpc fastrpc 10,264`；`/dev/fastrpc-cdsp(-secure)` root 600；`remoteproc0`=running、`remoteproc1`=running；`qrtr-lookup` `400 Snapdragon Sensor Core service`；udev `IIO_SENSOR_PROXY_TYPE=ssc-light ssc-compass ssc-accel ssc-proximity …`、`ACCEL_MOUNT_MATRIX=-1, 0, 0; 0, 1, 0; 0, 0, -1` | 同 | ✅ |
| tmpfiles.d | ✅ 备注：`/etc/tmpfiles.d/hexagonrpc.conf` 与 `/usr/lib/tmpfiles.d/hexagonrpc.conf` **设备上不存在**（计划文档写有该规则） ⇒ G4 用 `install -d -o fastrpc -g fastrpc -m 0755` 建目录，不依赖 tmpfiles | — | 记录 |

### 1.6 GPU 只读核验（全绿）

| 判据 | 实测 | 预期 |
|---|---|---|
| `journalctl -b -t phoc` EGL/GL | `EGL driver name: msm`；`GL renderer: Adreno (TM) 830` | msm / Adreno 830 ✅ |
| `eglinfo -B` | vendor `freedreno`；renderer `Adreno (TM) 830` | ✅ |
| `vulkaninfo --summary` | `apiVersion=1.4.363`、`driverVersion=26.3.2`、`deviceName=Adreno (TM) 830`（第 2 个 device 为 llvmpipe，软件回退项） | ✅ |
| renderD128 打开数 | `ls /proc/$(pidof phoc)/fd` = **5** | ≥1 ✅ |
| `journalctl -b` unsupported GPU id | **0** | 0 ✅ |
| `journalctl -k -b` 反例串 | `gpu hw init failed` / `Timeout waiting for GMU OOB` / `Unknown GPU revision` / `version magic|request_firmware failed` = **0/0/0/0** | 0 ✅ |
| `Loaded GMU firmware v5.1.25` | **1**（journal -k -b；dmesg 环已回绕，故 boot 级计数用 journal） | ≥1 ✅ |
| `msm` 模块 | `/proc/modules` **无 msm 行**（内置进内核）；`/sys/module/drm` 在，`/dev/dri/card0` `renderD128` 在 | 注：判据「lsmod msm≥1」不适用（内置） |
| GPU DT compatible | `qcom,adreno-44050000`（0014/0017 临时迁就，未改） | 记录 |
| zap 固件 | `/lib/firmware/qcom/sm8750/gen80000_zap.mbn` 12088 B 在 | ✅ |
| `systemctl --failed` | **0** | 0 ✅ |

---

## 2. G2 iris 功能复跑（2026-12-20 15:23–15:25 CST）— **PASS**

原始日志：`out/hw-route3-20261220/iris/g2-framemd5-run.log`（完整 stdout）、`out/hw-route3-20261220/logs/g2-ffmpeg-probe.log`（编码器/解码器探针）、`out/hw-route3-20261220/logs/g2-ffmpeg-probe.log`、设备产物抄回 `out/hw-route3-20261220/iris/device-out/`（4 份 md5 + 4 份 ffmpeg log + v4l2 日志 + decoders.log；`md5-sha256.txt`）。

### 2.1 前置

- 设备 ffmpeg 编码器：`libx264`（libx264 H.264）/ `libx265`（H.265 HEVC）在位；解码器 `h264_v4l2m2m` / `hevc_v4l2m2m` 在位（`logs/g2-ffmpeg-probe.log`）。
- 脚本传输：`out/iris-r74/framemd5-procedure.sh` sha256 `64277409ae30abb8e87c23cd6d4561bcaa9c1ea5d391c6440197f9759a725166`（7916 B）→ `scripts/device-ctl put … /tmp/framemd5-procedure.sh --mode 755`，两侧 sha 一致。脚本只写 `/tmp`（`/tmp/iris-r74-src`、`/tmp/iris-r74-framemd5`）。

### 2.2 执行与判据（CODECS="h264 hevc"，FRAMES=90，/dev/video17）

```
$ device-lock: CODECS="h264 hevc" timeout -k 10 780 bash /tmp/framemd5-procedure.sh
---- 0 前置 ----
iris 模块 = 1  (期望 1)；ffmpeg 有 h264_v4l2m2m 解码器；capture 格式数 = 4 → PASS ubwc 分支
---- 1 生成测试片 ---- PASS h264-90.mp4 / PASS hevc-90.mp4
---- h264 ---- frames: hw=90 sw=90  ffmpeg 错误串=0  mismatch=0
  PASS 硬解帧数=90 / 软解帧数=90 / 无 decode error / framemd5 逐帧全等（90/90）
---- hevc ---- frames: hw=90 sw=90  ffmpeg 错误串=0  mismatch=0
  PASS 硬解帧数=90 / 软解帧数=90 / 无 decode error / framemd5 逐帧全等（90/90）
---- 4 dmesg（iris 面）6 个反例串各 0 次 ----
PASS/FAIL: FAIL=0；结论：READY（90/90 与软解一致）；SCRIPT_RC=0
```

| 判据 | 期望 | 实测 | 判定 |
|---|---|---|---|
| A0 capture 格式数 | 4 | **4**（NV12/Q08C/P010/Q10C） | ✅ |
| A1 硬/软帧数 H.264 | 90/90 | 90/90 | ✅ |
| A1 硬/软帧数 HEVC | 90/90 | 90/90 | ✅ |
| A2 ffmpeg `driver decode error`/`corrupt decoded frame` | 0 | 0/0（h264-hw.log/hevc-hw.log 均 0 B） | ✅ |
| A3 framemd5 mismatch | 0 | **0**（h264、hevc 各 0） | ✅ |
| A4 dmesg 6 反例串 | 各 0 | 各 0（dmesg-iris.log 0 B） | ✅ |
| 汇总 | FAIL=0 / rc=0 | FAIL=0 / rc=0 | ✅ |

主机侧复核（抄回文件）：`h264-hw.md5` 与 `h264-sw.md5` sha256 同为 `ec58c46c…8a`；`hevc-hw.md5` 与 `hevc-sw.md5` sha256 同为 `f8f464f9…c1`（字节级全等）；`grep -vc '^#'` 各 90 行；diff mismatch=0。

**G2 结论 = PASS**（vk212 + forky/sid 新根下首次 framemd5 复跑取证通过）。

---

## 3. G4 传感器单变量 attach（2026-12-20 15:25:32–15:31:33 CST 窗口，设备时钟 ~15:25–15:30）— **PASS**

原始日志：`out/hw-route3-20261220/logs/g4-preflight.log`、`g4-manifest-recheck.log`、`g4-arm.log`、`g4-start.log`、`g4-check-t10.log`、`g4-check-t190.log`、`g4-sync-start.log`、`g4-final-read.log`、`g4-serial-slice.log`、`g4-denial-sensors-verify.log`、`g4-deploy-ssc-check.log`；宿主 `out/forensics/sensorspd-r1.arm`。

### 3.1 前置（全部只读；唯一设备写 = overlay 备份/重建）

- **overlay 基线（备份前）**：4 文件 + 6 目录（10 项）：
  - `mnt/vendor/persist/sensors/cam_registry_dump.txt` 18628 B sha `277bc6f9…0ab`（12-19 21:54）
  - `mnt/vendor/persist/sensors/registry/fstempfile` 6851 B sha `f11ed3db…3dd`
  - `mnt/vendor/persist/sensors/registry/registry/DIR` 3 B sha `d313ad93…872`
  - `mnt/vendor/persist/sensors/registry/sns_reg_version` 9 B sha `e4f056fd…c8f`
- **备份 → 重建空目录**：`mv /var/lib/hexagonrpc /var/lib/hexagonrpc.bak-20261220`（4 文件保留）+ `install -d -o fastrpc -g fastrpc -m 0755 /var/lib/hexagonrpc`；结果 `overlay_after_entries=0`、`stat 755 fastrpc:fastrpc`、`fastrpc_writable=yes`、`sync` 已执行。
- **/var/lib/hrpcd-root 备份**：`/var/lib/hrpcd-root.bak-20261219` 已在（保留未删，未做新拷贝）。
- **manifest 140/140**：宿主 `out/denial-sensors-20261218/stage/hrpcd-config.manifest` sha `0b1b1a3f…5b`（140 行）→ `device-ctl put` `/tmp/hrpcd-config.manifest`；`cd /var/lib/hrpcd-root/sensors && LC_ALL=C sha256sum -c /tmp/hrpcd-config.manifest` = **140 OK / 0 FAILED**，rc=0（首次因设备 locale 输出中文「成功」导致 grep OK=0，已用 LC_ALL=C 重取，见 `g4-manifest-recheck.log`；未用 9 B 测试桩）。
- **served-root / 二进制**：`sns_reg.conf` 271 B `577bae86…f2ee`；registry 345 文件 / 无嵌套；`/usr/local/bin/hexagonrpcd-patched` 68704 B `55ac86a0…6f2`；`-h` 出 `Usage: … [options] -f DEVICE`；无 `libhexagonrpc.so*`。
- **安全态（start 前）**：`elden-sensorspd` disabled/inactive；`elden-sensorproxy-sync` enabled/inactive；`iio-sensor-proxy` static/inactive；`hexagonrpcd`/`hexagonrpcd-adsp-sensorspd` masked；无 `*.wants/elden-sensorspd.service`；`failed=0`；`journalctl -b -u elden-sensorspd` = `-- No entries --`（本 boot 未 attach 过）；`remoteproc0=running`；`qrtr 400` 命中；`/dev/fastrpc-adsp crw-rw---- fastrpc fastrpc 10,264`；`phoc_pid=1327`。
- **取证窗 `--arm`**：`bash scripts/forensic-channel.sh --arm sensorspd-r1` rc=0；token `elden-forensic-arm-sensorspd-r1-1797751656`，serial offset 986820，armed_at `2026-12-20T15:27:36+08:00`；宿主串口切片 token 命中 **1**（`g4-serial-slice.log` 376 B）。

### 3.2 单次 start（保持 disabled，不 unmask、不 enable、无第二次）

```
$ device-lock: ssh … 'systemctl reset-failed elden-sensorspd; systemctl start elden-sensorspd; …'
# 宿主 2026-12-20T15:27:46+08:00 → 设备 2026-12-20T15:25:54+08:00（设备钟慢 ~1m52s）
START_RC=0
ActiveState=active  SubState=running  Result=success  NRestarts=0  ExecMainStatus=0  ExecMainPID=390259
```
- **无复位**：boot_id 前后同为 `90621bb8-2b9f-44b5-80f4-3e32fcecf0b3`；宿主串口切片（arm offset 起）`serial closed`=0、`PDM:`=0、`crash detected`=0、`fatal error received`=0、`Kernel panic`=0、`Oops`=0、`qsh_process`=0、`recovering adsp`=0。

### 3.3 成功判据（全绿）

| 判据 | 期望 | 实测 | 判定 |
|---|---|---|---|
| 无 `serial closed` | 0 | journal -b 0 / 宿主串口切片 0 | ✅ |
| journal `Started elden-sensorspd` | ≥1 | **1**（15:25:54） | ✅ |
| 反例串 `libhexagonrpc`/`invalid ELF`/`status=127` | 0 | 0/0/0 | ✅ |
| 反例串 `sns_registry_4`/`DIR for writing`/`ENOSPC` | 0 | 0/0/0 | ✅ |
| 反例串 `Could not register ADSP default listener`/`crash detected`/`PDM:`/`fatal error received` | 0 | 0/0/0/0 | ✅ |
| `systemctl show` | active/running/success/NRestarts=0/ExecMainStatus=0 | 同；`UnitFileState=disabled` | ✅ |
| `ps -o etime`（`hexagonrpcd-pat`, pid 390259） | >180 s（#772） | t≈10s: 00:40 → t≈105s: 01:46 → **t=226s: 03:46**（`g4-check-t190.log`, read_at 15:29:40） | ✅ |
| overlay 字节（#744） | cam_registry_dump 18628 / fstempfile 6851 / sns_reg_version 9 / registry/DIR 3 | **18628 / 6851 / 9 / 3**（4 文件 + 6 目录 = 10 项，mtime 15:25:54–55，owner fastrpc:fastrpc） | ✅ |
| overlay sha（新写） | — | cam_registry_dump `277bc6f9…`（同基线）/ fstempfile `d01faa92…`（变化：新写）/ DIR `d313ad93…` / sns_reg_version `e4f056fd…` | 记录 |
| `systemctl start --wait --wait-timeout=180 elden-sensorproxy-sync.service` | rc 0 | rc=0；日志 `ready after 7s (HasAccelerometer=true)`；`iio-sensor-proxy` active/running（pid 392368）；sync inactive/dead success | ✅ |
| `busctl` 三属性 | true ×3 | `HasAccelerometer = b true` / `HasAmbientLight = b true` / `HasProximity = b true`（合并调用 = `b true`×3） | ✅ |
| `ssccli --sensor accelerometer` 连续出值 | 连续，Z≈±9.5–9.7 | 采样 12 行连续；Z = **-9.442732 … -9.457097 m/s²**（≈-9.45）；X≈-1.197~-1.202，Y≈0.929；`denial-sensors-verify` 记 samples=199 | ✅（数值记实） |
| `systemctl --failed` | 0 | **0** | ✅ |
| `remoteproc0` | running | running | ✅ |
| 安全约束 | hexagonrpcd* masked / sensorspd 仍 disabled | masked ×2（is-enabled）+ sensorspd `UnitFileState=disabled` | ✅ |
| `bash scripts/denial-sensors-verify.sh` | ALL-PASS | **ALL-PASS 11/11** (sensorspd active / iio active / 2 masked / 3 props true / ssccli samples=199 / registry 345 / overlay 4 / failed 0) | ✅ |
| `deploy-ssc-sensors.sh --check` | ALL-PASS（安全态预期项按报告判读） | **ALL-PASS 14/14**（3 包版本 3.9-1/0.4.4-2.1、libssc.so.2、qrtr 400、2 udev 规则、3 props true、apt-pin、apt-hold=3） | ✅ |

附：journal 里 `Could not open oemconfig.so / …/sns_reg_version / …/parsed_file_list.csv / /vendor/etc/sensors/config/*.json` 的 ENOENT 系静态基线件（`55ac86a0…`）已知形态（12-18/12-20 两次手工验证同签名），不是故障因；无写拒读类（`sns_registry_4` / `DIR for writing` = 0）。

**G4 结论 = PASS**（单变量 attach 成功，无复位，overlay 字节与三属性全对）。→ 进入 G5。

---

## 4. G5 传感器 enable + 软重启验证（2026-12-20 15:31:24–15:34:35 CST，设备钟 ~15:31–15:33）— **PASS**

原始日志：`out/hw-route3-20261220/logs/g5-pre-reboot-info.log`、`g5-enable.log`、`g5-arm.log`、`g5-reboot.log`、`g5-wait-ssh.log`、`g5-postreboot-read-t1.log`、`g5-postreboot-extra.log`、`g5-serial-slice.log`、`g5-denial-sensors-verify.log`；宿主 `out/forensics/sensorspd-boot.arm`。

### 4.1 重启前记录

- 旧 boot_id `90621bb8-2b9f-44b5-80f4-3e32fcecf0b3`；`journalctl --list-boots` 行数 **10**（boot 0 = 90621bb8…）。
- droidloom（信息）：`droidloomd` active；`droidloom` inactive（既有形态）；`droidloom-braun/droidloom-audio/droidloom-devic/droidloomd/droidloom-wayla` 进程在；`adb devices` = `10.177.0.2:5555 device`。

### 4.2 动作

1. `systemctl enable elden-sensorspd` → rc=0，建链接 `/etc/systemd/system/multi-user.target.wants/elden-sensorspd.service -> /etc/systemd/system/elden-sensorspd.service`；`is-enabled=enabled`。
2. `bash scripts/forensic-channel.sh --arm sensorspd-boot` → rc=0；token `elden-forensic-arm-sensorspd-boot-1797751998`，serial offset 987402，armed_at `2026-12-20T15:33:19+08:00`。
3. `systemctl reboot`（软重启；未用 fastboot/EDL）；宿主 15:33:34 发出；串口切片：`serial closed 15:33:41` → `serial open 15:34:05`；SSH 回来（wait_ssh_attempts=4，宿主 15:34:13）；**boot_id = `72adb789-f9a9-4f97-8bfa-12b0451916f0`**（已变）；`list-boots` 行数 **10 → 11（+1）**（boot 0 = 72adb789…，boot −1 结束 15:31:48）。

### 4.3 重启后只读复核（read_at 设备 15:32:40，uptime 69 s；随后 etime 01:26 复核）

| 判据 | 期望 | 实测 | 判定 |
|---|---|---|---|
| `elden-sensorspd` | enabled / active / running | **enabled / active / running**，Result=success NRestarts=0 ExecMainStatus=0 ExecMainPID=878 | ✅ |
| 开机自启 | 无人工 start | journal `Started elden-sensorspd.service` 15:31:41（boot 内）；`wants` 链接在 | ✅ |
| 反例串（journal -b） | `serial closed` / `ENOSPC` / `libhexagonrpc` / `invalid ELF` / `status=127` / `sns_registry_4` / `DIR for writing` / `ADSP default listener` / `crash detected` / `PDM:` / `fatal error received` | 全 **0** | ✅ |
| 宿主串口切片（arm offset 起） | 无 PDM/crash/fatal/Kernel panic/真 Oops | `PDM:`=0、`crash detected`=0、`fatal error received`=0、`recovering adsp`=0、`qsh_process`=0；`serial closed`=1（就是本次 reboot）、`serial open`=1；grep 到的 `Oops`=1 为 `pstore_zone: registered pstore_blk … kmsg(Oops,panic_write)` 字样（非异常） | ✅ |
| `iio-sensor-proxy` | active/running | active/running（pid 888）；`elden-sensorproxy-sync` 本 boot `ready after 4s (HasAccelerometer=true)` → Deactivated successfully（未阻塞） | ✅ |
| `busctl` 三属性 | true ×3 | HasAccelerometer / HasAmbientLight / HasProximity = **b true ×3** | ✅ |
| `ssccli --sensor accelerometer` | 连续出值 | 6 行连续；Z = **-9.481039 … -9.485827 m/s²**；X≈-1.216~-1.221，Y≈0.915~0.919 | ✅ |
| overlay 字节 | 18628 / 6851 / 9 / 3 | **cam_registry_dump.txt 18628 B**（sha `277bc6f9…`）/ **registry/fstempfile 6851 B**（sha `23ce92fc…`，新写）/ **registry/registry/DIR 3 B**（sha `d313ad93…`）/ **registry/sns_reg_version 9 B**（sha `e4f056fd…`，保留前 boot 写入值）；4 文件，mtime 15:31:42 / 15:31:41 / 15:25:54 | ✅ |
| `systemctl --failed` | 0 | **0**（failed_list 空） | ✅ |
| `remoteproc0` | running | running | ✅ |
| `hexagonrpcd*` | 仍 masked | `masked masked` | ✅ |
| droidloom / adb（信息，不作传感器判据） | 仍活 | `droidloomd=active`；droidloom-* 进程在（droidloom-braun/droidloomd/droidloom-wayla/droidloom-appli/droidloomctl/droidloom-lmkd-/droidloom-authe/droidloom-devic）；`adb devices` = `10.177.0.2:5555 device` | 记录 |
| iris / GPU / pstore（信息） | — | `/dev/video17` 在；`journal -k -b` GPU 反例串 0、`Loaded GMU firmware v5.1.25`=1；`pstore_blk: attached` dmesg=1/journal=1，最新归档 `20261220-153141-console-pstore_blk-0` | 记录 |
| `bash scripts/denial-sensors-verify.sh`（重启后） | ALL-PASS | **ALL-PASS 11/11**（sensorspd active / iio active / 2 masked / 3 props true / ssccli 199 / registry 345 / overlay 4 / failed 0） | ✅ |

**G5 结论 = PASS**（enable + 软重启后自动 attach，无复位，全判据绿）。

### 4.4 备注

- 设备钟与宿主钟在重启后仍差 ~2 min（设备无 hwclock；开机后由 time-baseline/chrony 校正）；所有时间戳已按各自时钟分别标出。
- `/etc/tmpfiles.d/hexagonrpc.conf` 设备上不存在（见 §1.5 备注）；本 G4 用 `install -d` 建目录，重启后 overlay 目录与文件由 sensorspd 自建（`mnt/vendor/persist/sensors/…` 自动重组），无需 tmpfiles。
- `/var/lib/hexagonrpc.bak-20261220`（G4 前 4 件基线）仍在设备上；`/var/lib/hrpcd-root.bak-20261219` 未动。

---

## 5. 最终状态 / 回滚命令

### 5.1 收尾现态（2026-12-20 15:35 CST）

- 设备：在线 Linux vk212；新 boot_id `72adb789-f9a9-4f97-8bfa-12b0451916f0`（重启后第 1 个 boot）。收尾 sanity（`g5-final-sanity.log`，设备 15:34:55，uptime 204 s）：sensorspd/iio = active active；enabled/masked/masked；failed=0；`ps etime` 03:14（>180 s）；remoteproc0=running；`/var/lib/hexagonrpc.bak-20261220` 在。
- 传感器：`elden-sensorspd` **enabled/active/running**(NRestarts=0)；`iio-sensor-proxy` active/running；三属性 true×3；`ssccli` Z≈-9.48；`hexagonrpcd*` **masked**；`denial-sensors-verify` ALL-PASS。
- 未动：分区/GPT/槽位/内核/固件/droidloom（droidloomd 仍 active）；peer 39 项脏改动未碰；未改 SSOT/既有报告；未 commit。
- 设备上新增/变动物：`/var/lib/hexagonrpc`（重写 4 件，旧件备份于 `/var/lib/hexagonrpc.bak-20261220`）、`/etc/systemd/system/multi-user.target.wants/elden-sensorspd.service` 链接（enable 产生）、`out/forensics/sensorspd-r1.arm`、`sensorspd-boot.arm`（宿主）；`/tmp` 下 G2/G4/G5 脚本与 framemd5 产物（tmpfs，重启已丢）。

### 5.2 回滚到安全态（如需）

```sh
# 待执行（本轮未做；命令供用户/后续轮使用）
systemctl disable --now elden-sensorspd      # 停 + 去 wants 链接（保持 disabled）
systemctl stop iio-sensor-proxy
# 保持 hexagonrpcd* masked（绝不 unmask）
# overlay：保留新文件或回滚到 G4 前备份（二选一）
#   保留：不动
#   回滚：rm -rf /var/lib/hexagonrpc && mv /var/lib/hexagonrpc.bak-20261220 /var/lib/hexagonrpc
# 若需纯空 overlay：rm -rf /var/lib/hexagonrpc/*  ; install -d -o fastrpc -g fastrpc -m 0755 /var/lib/hexagonrpc
systemctl reset-failed elden-sensorspd 2>/dev/null
systemctl --failed --no-legend | wc -l    # 期望 0
```

- 回滚后预期回到本轮 G1 的安全态（`sensorspd disabled/inactive`、`sync enabled/inactive`、`iio static/inactive`）；`hexagonrpcd*` 始终 masked，不需要/不得 unmask。

### 5.3 复现命令（关键几步）

```sh
# G1
scripts/device-lock.sh env FW_SSH=root@192.168.7.1 bash scripts/firmware-audit.sh --check
bash scripts/forensic-channel.sh --check    # 本轮 attached=0 为 dmesg 环回绕假红（详见 §1.4）
# G2
scripts/device-ctl put out/iris-r74/framemd5-procedure.sh /tmp/framemd5-procedure.sh --mode 755
scripts/device-lock.sh bash -c 'timeout -k 10 840 ssh root@192.168.7.1 "CODECS=\"h264 hevc\" bash /tmp/framemd5-procedure.sh"'
# G4
scripts/device-lock.sh bash -c 'ssh root@192.168.7.1 "sha256sum -c /tmp/hrpcd-config.manifest"'
bash scripts/forensic-channel.sh --arm sensorspd-r1
scripts/device-lock.sh bash -c 'ssh root@192.168.7.1 "systemctl reset-failed elden-sensorspd; systemctl start elden-sensorspd"'
scripts/device-lock.sh bash -c 'ssh root@192.168.7.1 "systemctl start --wait --wait-timeout=180 elden-sensorproxy-sync.service"'
scripts/device-lock.sh bash scripts/denial-sensors-verify.sh root@192.168.7.1
# G5
systemctl enable elden-sensorspd; bash scripts/forensic-channel.sh --arm sensorspd-boot; systemctl reboot
```

（`scripts/device-lock.sh bash -c 'ssh …'` 在各步均以 `timeout -k` 包裹；完整凭据/日志见 §1–§4 引用的 `out/hw-route3-20261220/` 文件。）

