# droidloom cell 里「相机 / 传感器」可行性判词（r87 附属 lane，2026-12-12，**零设备写**）

> 任务口径：只读判词 —— 这两块为零时**能不能桥、桥在哪一层、最小可证伪判据是什么**，以及
> **Waydroid 那套件能不能原地复用**。禁改生产文件 / 禁装删包 / 禁 `droidloomctl` 写命令 / 禁外发。
> 本轮**实际动作**：`~/src/droidloom` 源码只读 + 设备 `ssh root@192.168.7.1` 只读 + cell `adb -s 10.177.0.2:5555` 只读
> （全部经 `scripts/device-lock.sh` 串行持锁，起手 `--status` = `free`），外部命令一律 `timeout -k`。
> 证据等级：**[实测-R87]** = 本轮原始输出；**[实测-历史]** = 仓内报告已落盘读数（引用到节）；**[解释]** = 我的机制推断；**[未验]** = 明确未取。
> 前置读数沿用 `reports/g2-func-r87-20261212.md` §1 行 11/12（不重做）。

## 0 结论（一页）

| 面 | 现状读数（R87 复现） | 桥在哪一层 | 判词 | 一句话 |
|---|---|---|---|---|
| **相机** | cell `dumpsys media.camera` → `Number of camera devices: 0`，但 provider **在线**：`Camera Provider HAL android.hardware.camera.provider.ICameraProvider/internal/0-0 (v2.0, remote) static info: 0 devices` | **宿主用户态（braun 层）** | **可做**（枚举判据 ~几十行的宿主侧桩即 0→1）；**真预览/拍照 = 立项级** | cell 侧整条链（HAL 二进制 / VINTF / init / broker / socket）**全在且都在跑**，唯一缺的是宿主 daemon `braun`（Phonewave 专属，未装、Debian 无包） |
| **传感器** | cell `dumpsys sensorservice` → `No Sensors on the device` / `devInitCheck : -19`；`/vendor/bin/hw` 无 sensors 件、`service list` 无 `android.hardware.sensors.*` | **droidloom 两侧（宿主 broker 端点 + supervisor 白名单）** + **cell 镜像新增 HAL 服务** | **立项级**（要动 droidloom 上游代码 + vendor 镜像；Waydroid 那套二进制不可复用） | 宿主**有** accel/light/proximity 真数据（libssc→iio-sensor-proxy，D-Bus 三属性 true），但 droidloom 源码里"传感器"一词零命中（`runtime/` 3 处全是 fprintd 指纹传感器） |
| **Waydroid 件复用** | `patches-userland/waydroid-sensord-udp/`（HIDL `android.hardware.sensors@1.0-service.waydroid` + UDP 52012）、`scripts/deploy-sensors-hal.sh`（`/var/lib/waydroid/overlay/vendor/*`）、C5 的 v4l2loopback 相机桥 | — | **不能原地复用**（3 条硬理由见 §2.3） | 接口面（HIDL 1.0 vs AIDL V3）、传输面（UDP vs SOCK_SEQPACKET broker）、注入面（overlay/vendor vs 预存在文件 bind）三处全不同，可复用的只有"知识" |

**两句话**：相机不是"没桥"，是**桥的宿主端没装**（cell 端已在役并被 `dumpsys` 看见）；传感器是**真没桥**，
但宿主数据面已经现成（这一点与 r87 只读 cell 的印象不同 —— 数据在宿主，缺的是"送进去"的那条通道）。

## 1 证据

### 1.1 上游 droidloom 源码（`~/src/droidloom` @ `v0.1.0-61-2-g4fd8fc3`）

**相机：完整宿主通道存在（三段）。**

| 段 | 证据 |
|---|---|
| cell 侧 AIDL provider（Rust，2714 行） | `android/camera/droidloom-camera-service/src/main.rs:81` `const SOCKET: &str = "/dev/socket/droidloom/camera";`；`:84-85` `RETRY_EVERY=2s` / `RETRIES=30`（"as braun finds cameras whose drivers load late"）；`:1095`、`:1155` `eprintln!("droidloom camera: {} cameras", cameras.len())` |
| cell 侧 HAL 的会话协议 = **braun 私有协议** | `android/camera/droidloom-camera/src/braun.rs:1-6` "braun's session protocol … `SOCK_SEQPACKET`, one message per packet, little-endian, the first byte the kind. Descriptors travel beside a message"；`Request` = Open/Close/Focus/Zoom/Shoot/Release，`Reply` = `Opened{width,height,lens,slots,slot_bytes}` / `Frame{slot,…,BGRA}` / `Captured` / `Saved` |
| 宿主 broker 段 | `runtime/droidloom-devices/src/main.rs:42-44` `BRAUN="org.braun"` / `/org/braun` / `org.braun.Camera1`；`:103-107` **system bus**（`Builder::system()`，3 s 超时）；`:261-283` `fn cameras()` = `Properties.Get(org.braun.Camera1,"Cameras")` → `Vec<HashMap<String,OwnedValue>>`，逐条字段 `id/name/facing/width/height/zoom/lens`（`:240-259`）；`:278` 取不到就 `eprintln!("droidloom-devices: no cameras from braun: …")` 并返回空；`:284-299` `Connect()` 返回一个 `OwnedFd` 作为会话 socket |
| 镜像内注册 | `android/device/droidloom_arm64/droidloom-camera.xml` = AIDL `android.hardware.camera.provider` **V4** `ICameraProvider/internal/0`；`droidloom-camera.rc`（`user cameraserver` / `group camera graphics`）；`droidloom_arm64.mk:50` 把 `android.hardware.camera.provider-service.droidloom` 装进镜像 |
| supervisor 绑 socket | `runtime/droidloom-supervisor/src/development.rs:2021-2047` 白名单数组 `["clipboard","notifications","media","audio","gpu","haptics","camera","fingerprint","location","volume","brightness"]`（`"camera"` 在 `:2027`），目标 `/dev/socket/droidloom/<name>` |
| 契约文档 | `docs/contracts/runtime-layout-v1.md:213-233`（DLDEV001 四端点 + 每端点认证的 Android uid：vibrator system 1000 / camera provider cameraserver **1047** / auth root 0 / GNSS gps 1021；"Without hapticd, braun or fprintd the broker reports no vibrator, no cameras and no reader"） |

**传感器：源码里**没有**任何传感器通道。**

| 判据 | 读数 |
|---|---|
| `runtime/` 全树 `sensor` 命中 | **3 行，全是指纹**：`fingerprint/denial.rs:3`、`fingerprint.rs:3`、`fprintd_relay.rs:108` |
| broker 端点枚举 | `runtime/droidloom-devices/src/main.rs:93-100` = `Haptics/Camera/Fingerprint/Credential/Location/Brightness` —— **无 Sensors**；`:359-364` socket→endpoint 映射同样只有 6 条 |
| supervisor 白名单 | `development.rs:2021-2036` 无 `"sensors"` |
| VINTF / 镜像 | `android/device/droidloom_arm64/` 目录里无 `*sensors*`；`droidloom_arm64.mk` 只有 vibrator(`:48`)/camera(`:50`) |
| 设计声明 | `android/hardware/README.md:7-8` "Dedicated sensor, vibrator and camera brokers are **not established preview features**."（注：相机后来另有 `android/camera/` 落地，该句已滞后；传感器仍准确） |
| 设备节点不透传（关键架构约束） | `runtime/droidloom-devices/src/main.rs:6-11` "**Neither D-Bus nor a device node enters Android.** Without hapticd, braun or fprintd, Android hears there is no vibrator, camera or fingerprint reader." |

**镜像文件注入面（对"能不能只改配置"是决定性的）**：`docs/contracts/runtime-layout-v1.md:195-198`
"Each `android_file_overrides` entry names a normalized absolute package-owned regular file or directory and a unique
normalized target below `/system`, `/system_ext`, `/product`, or `/vendor`. **Targets must already exist in the mounted
partition as the same kind**, and are bind-mounted read-only"；校验代码 `runtime/droidloom-supervisor/src/lib.rs:322-341` 同口径
（只查"目标是否在四棵树内 / 是否重复 / 是否 `/system/bin/init`"，**不创建新文件**）。
⇒ **只能"替换已有文件"，不能"新增 HAL 二进制 / 新增 init .rc / 新增 VINTF xml"**。这一条把传感器的最小代价从"改配置"推到"改镜像或改上游"。

### 1.2 cell 内证据（只读，`adb -s 10.177.0.2:5555`）

```
=== /vendor/bin/hw
android.hardware.camera.provider-service.droidloom      ← 相机 HAL 在
android.hardware.drm-service.clearkey
android.hardware.gnss-service.droidloom
android.hardware.graphics.allocator-service.minigbm
android.hardware.graphics.composer3-service.droidloom
android.hardware.health-service.example
android.hardware.power-service.droidloom
android.hardware.security.keymint-service.nonsecure
android.hardware.vibrator-service.droidloom
android.hardware.wifi.supplicant-service.droidloom
droidloom-authentication-service
                                                        ← 没有任何 sensors 件
=== ls /vendor/lib64/hw | grep -Ei 'camera|sensor|vibrator'   → (none)
=== /vendor/etc/vintf/manifest/
allocator.xml  android.hardware.drm-service.clearkey.xml  android.hardware.health-service.example.xml
android.hardware.security.{keymint,secureclock,sharedsecret}-service.xml
droidloom-authentication.xml  droidloom-camera.xml  droidloom-composer.xml  droidloom-haptics.xml
droidloom-location.xml  droidloom-power.xml  droidloom-supplicant.xml  mapper.minigbm.xml
                                                        ← 无 sensors xml；manifest.xml 只有 <sepolicy>
=== /vendor/etc/init                                   → allocator.rc … droidloom-camera.rc … droidloom-wifi.rc（12 个，无 sensors）
=== /dev/socket/droidloom        （srw-rw-rw- radio radio）
audio  camera  denial  fingerprint  gpu  haptics  location
=== getprop | grep -i sensor    → (zero lines)   [与 r87 一致]
=== ro.hardware = droidloom ; ro.hardware.egl = mesa ; ro.hardware.vulkan = freedreno
=== 服务面：service list | grep -iE 'sensor|camera'
13  android.frameworks.cameraservice.service.ICameraService/default
16  android.frameworks.sensorservice.ISensorManager/default          ← framework 侧有，HAL 侧无
23  android.hardware.camera.provider.ICameraProvider/internal/0      ← HAL 侧相机在
146 media.camera   147 media.camera.proxy
214 sensor_privacy  215 sensorservice
=== ps -A -o NAME | grep -E 'cameraserver|sensor'
249 android.hardware.camera.provider-service.droidloom
266 cameraserver                                                     ← sensorservice 在 system_server 线程里，无独立进程
=== dumpsys media.camera
Number of camera devices: 0
Number of normal camera devices: 0
Number of public camera devices visible to API1: 0
== Camera Provider HAL android.hardware.camera.provider.ICameraProvider/internal/0-0 (v2.0, remote) static info: 0 devices: ==
=== dumpsys sensorservice | head
No Sensors on the device
devInitCheck : -19
```

`devInitCheck : -19` 的语义 **[解释]**：Android `utils/Errors.h` 的 `NO_INIT` = `-ENODEV` = -19，即 sensorservice 打不开
`android.hardware.sensors.ISensors/default`（AIDL 无服务 / 无 `sensors.<ro.hardware>.so`）。本轮**未拉 AOSP 源码核对**，标 **[未验-源码]**。
另一条 cell 内**自相矛盾**（值得登记）：`/vendor/etc/permissions/android.hardware.droidloom_app_compatibility.xml:14`
自述 "apply: **no sensor is enumerated**, cameras are those the host's braun …"，但同文件 `:39-43` 却声明了 5 条
`android.hardware.sensor.{accelerometer,compass,gyroscope,light,proximity}` feature。上游源文件同名同位
（`android/device/droidloom_arm64/android.hardware.droidloom_app_compatibility.xml:39-43`）。

### 1.3 宿主侧证据（只读，`ssh root@192.168.7.1`）

**相机：硬件与驱动都在，甚至已出真帧。**

```
dmesg | grep -iE 'camss|csiphy|cci|s5kjns|gc08a8'
[    8.554828] [camera] loaded qcom-camss
[    8.506494] [camera] loaded i2c-qcom-cci
[    8.612619] [camera] loaded s5kjns          ← 后主摄
[    8.673990] [camera] loaded gc08a8          ← 前摄
[    8.560335] [camera] loaded gt9764          ← AF/VCM
[    8.678726] [camera] done: 1 media, 17 video nodes
[   13.476580] init: Found android.hardware.camera.provider.ICameraProvider/internal/0 in device VINTF manifest.
[   13.472575] droidloom camera:            ← provider 起来了并去问 broker

media-ctl -p -d /dev/media0  → driver qcom-camss / platform:ad27000.isp
  - entity 296: s5kjns 11-0056 ; - entity 302: gc08a8 12-0031 ; gt9764 11-000c
  - msm_csiphy0..5 / msm_csid0..4 / msm_vfe0..4_rdi0..2 + 17 video nodes

cam -l   （libcamera 0.7.2，pipeline handler = simple）
WARN … No static properties available for 's5kjns' / 'gc08a8'
WARN IPASoft: Failed to create camera sensor helper for s5kjns / gc08a8
Available cameras:
1: Internal back camera  (/base/soc@0/cci@ac7b000/i2c-bus@0/camera@56)
2: Internal front camera (/base/soc@0/cci@ac7c000/i2c-bus@0/camera@31)
```

出帧已有仓内成品判据（**不必重做**）：`reports/camera-frame-r76-20261211.md` §3 后摄 `s5kjns` `STREAM_RC 0` /
bytes **15,679,488**（`pgAA` 10-bit Bayer，`/dev/video0`）；`reports/camera-front-r78-20261211.md` §3 前摄 `gc08a8`
两轮各 **9,987,840 B**、`nonzero_ratio 0.9994`（`/dev/video3`）—— 复跑入口 `scripts/camera-frame-gate.sh --check --sensor {s5kjns,gc08a8}`。
[解释] 注意这是 **RAW Bayer**（RDI 直出），要变成 `braun.rs` 要求的 **BGRA 预览槽** 还得自做 debayer/缩放/JPEG。

**broker 在跑，但它拿不到相机：**

```
su xuqianhui1001 -c 'systemctl --user status droidloom-devices.socket droidloom-devices.service'
● droidloom-devices.socket … Listen: /run/user/1001/droidloom/{haptics,camera,fingerprint,credential,location,brightness}.sock
● droidloom-devices.service Active: active (running) since 15:01:30 ; Main PID: 4079 (/usr/bin/droidloom-devices)
busctl --system list | grep -i braun   → (no braun on system bus)
systemctl --user list-units | grep -i sensor   → (无 sensors.sock —— 与源码一致)
```
[解释] 于是 `cameras()` 走 `:278` 的错误分支返回空 ⇒ provider 打印 `0 cameras` ⇒ `dumpsys media.camera` 的 `0 devices`。
**这条因果链只缺一个宿主对端，cell 内零改动即可翻转**（§2.1 判据）。

**传感器：宿主数据面现成。**

```
busctl --system introspect net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy
  .ClaimAccelerometer/.ClaimLight/.ClaimProximity  .Release{Accelerometer,Light,Proximity}
  .AccelerometerOrientation  s "undefined"   .AccelerometerTilt  s "undefined"
  .HasAccelerometer  b true    .HasAmbientLight  b true    .HasProximity  b true
  .LightLevel d 0  .LightLevelUnit s "lux"   .ProximityNear b false
  （**没有** Gyroscope / Compass 任何属性）
dpkg -l | grep -E 'iio-sensor-proxy|libssc'  → iio-sensor-proxy 3.9-3elden / libssc2:arm64 0.4.4-2.1 / libssc-bin 0.4.4-2.1
ssccli --sensor 支持列表  → 'proximity', 'light', 'accelerometer', 'magnetometer', 'compass'   （**无 gyroscope**）
/sys/bus/iio/devices  → 只有 iio:device0 = spmi-adc5-gen3（PMIC ADC，不是运动传感器）
```
数据真在流的旁证（**历史实测**）：`reports/sensor-autorotate-r71-20261209.md` §E2 ③ —— 19:47:29 一次 12 s 的
`monitor-sensor` claim 后 accel 连续出数 `Accel sent by driver: 0,-1,9`、tilt=face-up、`ssccli` Z≈-9.5；
`Claim*` 是"要数据"的必要动作（读属性不会自动开流），本报告 §4 的判据也照此。

**Waydroid 侧历史成品（只作对照）**：`scripts/eldroid-sensord.c` 头注释 = 宿主值源 daemon，`--send <host> --port 52012`、
文本行协议 `acc/gyr/mag/light/prox`；`scripts/deploy-sensors-hal.sh` 头注释 = "用 Waydroid 的 overlay 机制：
`/var/lib/waydroid/overlay/vendor/*` 在容器启动时覆盖到 `/vendor`"，装的是
`overlay/vendor/bin/hw/android.hardware.sensors@**1.0**-service.waydroid` + `overlay/vendor/etc/init/elden-sensors.rc`，
prop `waydroid.sensors.enabled`。

## 2 两条独立判词（格式照 `reports/atl-gap-r86-20261212.md` §4）

### 2.1 相机

| 项 | 判词 |
|---|---|
| **缺口** | cell 内 `cameraserver` 枚举到 **0 台相机**；根因不在 cell —— cell 侧 AIDL V4 provider 二进制、VINTF 条目、init 服务、broker 端点、`/dev/socket/droidloom/camera` socket **全部在位且 service 在跑**（§1.2）；根因 = **宿主 `org.braun.Camera1` 不存在**（`busctl --system list` 无 braun，Debian 无 `braun`/`phonewave` 包，`apt-cache search` 只命中同名无关库） |
| **层归属** | **宿主用户态 braun 层**。不是 HAL 层、不是 broker 层（broker 在跑）、不是镜像层（三件都在）、不是内核/DT 层（`camss` + `s5kjns`/`gc08a8` 已 probe 并出真帧）。旁证：上游 `denialwm/droidloom` issue **#119**（2026-12-11 开）"[Feature Request] Support Host Camera Forwarding on Desktop Linux — camera integration appears to be available on Phonewave devices through `braun`, but there does not seem to be an equivalent solution for desktop Linux hosts" |
| **语义不可达部分** | 相机语义**基本可达**（真帧已取，见 r76/r78）。真正不可达的只有两条：① braun 的成品语义（JPEG 成片、对焦 `Focus`、变焦 `Zoom`、多相机会话互斥）需要自己实现；② droidloom 目前**只认 braun 私有协议**（`braun.rs:1-6`），**不支持 libcamera 直连** ⇒ "换一条更短的桥"必须先改 droidloom（上游无此能力） |
| **最小可实现（下一轮候选）** | **宿主侧 `org.braun.Camera1` 桩**：system bus 上一个只实现 `Properties.Get("org.braun.Camera1","Cameras")` 的进程，返回 `aa{sv}`，一条记录含 `id/name/facing="back"/width/height/zoom/lens`（字段名见 `main.rs:240-259`）；`Connect()` 可以返回 `org.freedesktop.DBus.Error.NotSupported`（会话失败不影响枚举，`list_cameras()` 只查 `CameraList`）。**零镜像改动、零内核改动、零 droidloom 改动**，只需一条 D-Bus 策略允许该进程占用 `org.braun` |
| **可证伪判据** | cell 内 `dumpsys media.camera`：`Number of camera devices:` **0 → 1**，且 provider 段由 `0 devices` 变 `1 devices`；provider 日志由 `droidloom camera: 0 cameras` 变 `1 cameras`（`main.rs:1155`）。**反向对照**：桩下线（进程退出 + 不重启 cell？注意 HAL 只在启动时枚举，`list_cameras` 有 30×2 s 重试 —— 桩必须在 cell 启动前就在）⇒ 回到 0。**关键时序约束**：`RETRY_EVERY=2s / RETRIES=30` ⇒ 桩要在 `droidloom.service` 启动前可用，否则本轮读数仍是 0 |
| **何时算立项** | 判据"0→1"= **可做**（宿主侧几十行 + 一条 policy，无镜像/无内核/无上游改动）；一旦要求"Android 相机应用看到真画面 / 拍照出 JPEG"⇒ **立项级**：等价于自写 braun（libcamera `simple` 管道 → debayer+缩放+BGRA → memfd 共享槽 → JPEG 编码 → `SOCK_SEQPACKET` 私有协议），或上游化"broker 支持 libcamera/pipewire 相机"（比 #119 的补丁面更大） |

### 2.2 传感器

| 项 | 判词 |
|---|---|
| **缺口** | 三段同时缺：① **cell 镜像无 sensors HAL**（无 `/vendor/bin/hw/*sensors*`、无 `sensors.<ro.hardware>.so`、无 `/vendor/etc/vintf/manifest/*sensors*.xml`、无对应 init rc、`getprop | grep -i sensor` 零行、`service list` 无 `android.hardware.sensors.*`）；② **宿主 broker 无 sensors 端点**（`main.rs:93-100` 六端点无 Sensors、`:359-364` 无 `sensors.sock`）；③ **supervisor 白名单无 `"sensors"`**（`development.rs:2021-2036`），`android_file_overrides` 又**只能替换已存在目标**（`runtime-layout-v1.md:195-198`）⇒ 不能靠 cell.json 加文件 |
| **层归属** | **droidloom 宿主侧（broker + supervisor）+ cell 镜像**（新 HAL 服务三件套）。**不在内核**：宿主数据面已经通（`iio-sensor-proxy 3.9-3elden` + `libssc2 0.4.4`）。**也不是"再来一个 patch 文件"的层**：droidloom 明确"Neither D-Bus nor a device node enters Android"（`main.rs:6-11`），所以 cell 侧必须是 broker 通道 + AIDL 服务，不能像 Waydroid 那样叠一个 `.so`/UDP |
| **语义不可达部分** | ① **gyroscope 不可达**：`ssccli --sensor` 支持列表无 gyro，`iio-sensor-proxy` introspect 里也无任何 Gyroscope 属性、`/sys/bus/iio/devices` 只有 PMIC ADC ⇒ 宿主没有任何陀螺数据源；② **compass 存疑**：`ssccli` 有 `magnetometer`/`compass`，但 `iio-sensor-proxy` 的 D-Bus 面只有 3 个传感器（accel/ALS/prox），要走 compass 得绕过代理直读 libssc（新代码）且**未验**真机是否有磁力计；③ 因此镜像里那 5 条 `android.hardware.sensor.*` feature（`..._app_compatibility.xml:39-43`）**最多兑现 3 条**，gyro/compass 属"声明了拿不到"，本身是个应在同一轮修掉的缺陷 |
| **最小可实现（下一轮候选）** | 分两步，**第一步不要 HAL**：（a）**上游/镜像侧**给 droidloom 加 `sensors` 端点（socket 单元 + `Endpoint::Sensors` + supervisor 数组 + `sensors.sock`），宿主侧实现"列 sensor / claim / 推样本"三项，数据取 `iio-sensor-proxy`（`ClaimAccelerometer` + 属性变化）；（b）**cell 侧**一个 AIDL `ISensors` V3 服务（`getSensorsList` 返回 1 条 accelerometer；`initialize`/`activate`/`poll` 走 broker），时间戳用 `CLOCK_BOOTTIME`（`boottime_ns()` 已有先例：`camera-service/src/main.rs:147`）—— cell 与宿主同内核，时钟天然对齐，这一块**不构成难点**。若只想先"让错误类消失"，可先只做 (b) 的空列版本（`getSensorsList` 返回空、`initialize` 成功） |
| **可证伪判据** | ① **链路判据（便宜）**：`dumpsys sensorservice` 由 `No Sensors on the device` / `devInitCheck : -19` 变为 `devInitCheck : 0`（空列版本即成立，证明 HAL 被 sensorservice 接受）；② **功能判据**：同一条 dumpsys 出现 ≥1 个 sensor 条目（名字含 vendor 串）+ `apps` 里 `activate(accelerometer, …)` 后 `dumpsys sensorservice` 的 active connection 计数 >0 且事件计数增长（对照 = 宿主 `busctl --system call … ClaimAccelerometer` 前后 + `journalctl` 里 `Accel sent by driver` 行数变化，法同 r71 §E2③）；③ **阴性对照**：把 broker 端点停掉后 ① 仍 0、② 归零 |
| **何时算立项** | **本就是立项级**（要改 droidloom 上游源码 + vendor.raw.img 内容；仓内现有升级链 `droidloom-6x-upgrade.sh` + `build/droidloom-*-src` 说明"编 droidloom userland crate"是既有能力，但 vendor 镜像目前只有"解包比对"没有"本地重打"链 ⇒ 要么吃上游 PR，要么开镜像 fork 维护面） |

### 2.3 「Waydroid 那套件能不能原地复用」——**不能**，三条硬理由

| # | 理由 | 证据 |
|---|---|---|
| 1 | **接口面不同**：Waydroid 件是 HIDL `android.hardware.sensors@**1.0**-service.waydroid`（`scripts/deploy-sensors-hal.sh` 头注释、`patches-userland/waydroid-sensord-udp/Sensors.cpp`），droidloom cell 是 SDK 37 / `target-level 202604`，与相机一样走 **AIDL**（对照：同镜像相机是 `android.hardware.camera.provider` **V4**）。HIDL 1.0 sensors 在新 framework 上只能经 AOSP 的 AIDL multihal shim 间接挂上，仍属镜像内改动，不是"套件即插即用" | `reports/g2-func-r87-20261212.md` §1 行 15（`ro.build.version.sdk=37`）；`/vendor/etc/vintf/compatibility_matrix.xml`（`<system-sdk><version>37</version>`，本轮实测） |
| 2 | **传输面不同**：Waydroid 版靠 **UDP 52012**（`eldroid-sensord --send <host> --port 52012`，容器与宿主经 `waydroid0` 网桥互通）。droidloom cell 在独立 netns（`/run/netns/droidloom-u1001`，本轮 `systemctl --user list-units` 实测）+ `scripts/cell-egress-proxy.sh` 出口；droidloom 的通道口径是 **SOCK_SEQPACKET + DLDEV001 记录 + 按 uid 认证的学生 socket**（`runtime-layout-v1.md:213-233`，camera provider=1047 等） | `scripts/eldroid-sensord.c` 头注释；`devices/main.rs:6-11` |
| 3 | **注入面不同**：Waydroid 靠 `/var/lib/waydroid/overlay/vendor/*` 覆盖 `/vendor`；droidloom 的 `android_file_overrides` **要求目标已在镜像里存在**且只 bind 只读（`runtime-layout-v1.md:195-198`、`lib.rs:322-341`），既没有 overlay 概念，也不能新增文件。相机同理：Waydroid C5 桥是 v4l2loopback + `/dev/video*` 透传（`scripts/waydroid-camera-bake.sh`/`cam-loopback.sh`），droidloom **不给 cell 任何 `/dev/video*`**，HAL 只读 braun 协议 | §1.1/§1.3 |

**可复用的部分**（诚实边界）：HAL 骨架思路、《Sensors.cpp》里 AIDL/HIDL 数据类型映射的写法、`eldroid-sensord` 的
数据归一化（m/s²、rad/s、µT、lux、cm）与 `ACCEL_MOUNT_MATRIX` 经验 —— 是**知识复用**，不是二进制复用。

## 3 判据与代价

| 项 | 判据（一条命令可翻） | 代价 / 风险 |
|---|---|---|
| 相机枚举 0→1 | `adb shell dumpsys media.camera \| grep 'Number of camera devices'` → `1` | 宿主侧桩 ~50–100 行 + 一条 `/etc/dbus-1/system.d` policy（允许用户 1001 占 `org.braun`）；**风险 = 时序**：桩必须在 `droidloom.service` 之前可用（provider 只 `RETRIES=30`×2 s 重试后定局） |
| 相机真画面 | Android 相机应用出预览 = `Frame` 回调持续（`braun.rs` `Reply::Frame`） | 立项级：libcamera `simple` + 软 IPA（现无 `s5kjns/gc08a8` tuning，`cam -l` 已 WARN "Failed to create camera sensor helper"）⇒ 颜色/曝光无校准，只能"能出图"级 |
| 传感器链路（空列） | `dumpsys sensorservice` → `devInitCheck : 0`（无 `No Sensors on the device` 的 -19） | 需 cell 镜像新增一个 HAL 服务（三件套）⇒ **必须动镜像或上游** |
| 传感器功能（accel 有数） | dumpsys 列出 ≥1 sensor + active connection 事件增长 | 立项级（上游 `sensors` 端点 + 镜像 HAL）；gyro/compass **无数据源**，feature 声明需同轮收窄 |
| 反面证据登记 | 镜像自述"no sensor is enumerated"却声明 5 条 sensor feature（`..._app_compatibility.xml:14` vs `:39-43`） | 这是 r87「features 有、dumpsys 无」的**根因**，不是"读数矛盾"；修它 = 改一行 xml（上游）或按 §2.2 补 HAL |

## 4 复现命令（全部只读；外部命令套 `timeout -k`）

```sh
# 0) 持锁 + 设备现态
scripts/device-lock.sh --status
scripts/device-ctl who

# 1) 上游源码（零设备）
cd ~/src/droidloom && git describe --tags            # v0.1.0-61-2-g4fd8fc3
grep -n 'const SOCKET' android/camera/droidloom-camera-service/src/main.rs        # :81
sed -n '1,8p' android/camera/droidloom-camera/src/braun.rs                        # braun 私有协议
sed -n '93,100p' runtime/droidloom-devices/src/main.rs                            # Endpoint 六项，无 Sensors
sed -n '2021,2047p' runtime/droidloom-supervisor/src/development.rs               # socket 白名单，无 sensors
grep -rn --ignore-case 'sensor' runtime/ --include='*.rs'                         # 3 行，全是指纹

# 2) cell 只读
cat > /tmp/rd.sh <<'EOS'
A () { timeout -k 3 30 adb -s 10.177.0.2:5555 "$@" 2>&1; }
A shell ls /vendor/bin/hw
A shell ls /vendor/etc/vintf/manifest
A shell 'getprop | grep -i sensor || echo "(zero lines)"'
A shell dumpsys media.camera | head -20
A shell 'dumpsys sensorservice | head -3'
A shell 'service list | grep -iE "sensor|camera"'
EOS
scripts/device-lock.sh bash -c 'scp -q /tmp/rd.sh root@192.168.7.1:/tmp/ && ssh root@192.168.7.1 "sh /tmp/rd.sh"'

# 3) 宿主只读
cat > /tmp/rh.sh <<'EOS'
systemctl --user list-units | grep -i droidloom        # 需 su xuqianhui1001 + XDG_RUNTIME_DIR=/run/user/1001
busctl --system list | grep -i braun || echo "(no braun)"
busctl --system introspect net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy
cam -l                                                  # libcamera 列出 2 台
media-ctl -p -d /dev/media0 | grep -E 's5kjns|gc08a8'
dmesg | grep -iE 'loaded qcom-camss|loaded s5kjns|loaded gc08a8|done: 1 media'
ssccli --help | grep sensor
EOS
scripts/device-lock.sh bash -c 'scp -q /tmp/rh.sh root@192.168.7.1:/tmp/ && ssh root@192.168.7.1 "sh /tmp/rh.sh"'

# 4) 出帧（写盘到 out/，本轮未跑，历史读数见 r76/r78）
timeout -k 60 3000 scripts/camera-frame-gate.sh --check --sensor gc08a8
```

## 5 未做 / 未验

| # | 未验项 | 为什么没做 / 下一步怎么打 |
|---|---|---|
| 1 | `devInitCheck : -19` = `NO_INIT`/`-ENODEV` 的**源码级**确认 | 本轮未拉 AOSP 源（只读报告不需要）；要硬证据就取 `frameworks/native/services/sensorservice/SensorDevice.cpp` 的 `initCheck` 与 `utils/Errors.h` |
| 2 | 相机"真出画面"能否经 libcamera `simple` 管道 | `cam -l` 只证明**枚举**；抓帧要 `cam -c1 --capture=1`（写盘），属设备动作，本轮不做。同时 `s5kjns/gc08a8` **无 tuning 文件**，软 IPA 走 `uncalibrated.yaml` |
| 3 | braun 是否有可获取的上游源码/包 | 只确认"Debian 无包"与上游 issue #119 的措辞（Phonewave 专属）；**未**查 Phonewave 仓库里 braun 是否开源，也未确认其依赖是 libcamera 还是 pipewire |
| 4 | compass / magnetometer 真机是否存在 | 需 `ssccli --sensor magnetometer --timeout 5`（会 claim，属于**要数据的动作**），本轮按只读边界不做；gyro 侧基本可判"无"（libssc/ssccli 都不支持） |
| 5 | 传感器 AIDL 版本门槛（SDK 37 是否强制 V3 / HIDL 是否彻底不可用） | 检索只拿到 AOSP 文档级口径（AIDL 13+；multihal shim 仍可转 HIDL），**未**在 SDK 37 树里核实 sensorservice 是否还带 HIDL 分支 |
| 6 | vendor.raw.img 能否本地重打 | 本轮只确认"镜像来自发布包 + 仓内只有解包比对链"（`archive/2026-12-21-old-reports/droidloom-61-base-diff-20261205.md`）；本地重打 vendor.raw.img 的可行性**未验**，这是传感器立项成本的主要不确定性 |
| 7 | 桩 `Connect()` 失败时 provider 是否仍报 1 台 | `list_cameras()` 只看 `CameraList`（`main.rs:134`）⇒ **[解释]** 应仍报 1；但"应用点开相机后崩/报 CAMERA_DISCONNECTED"是预期行为，未实测 |
| 8 | 本轮未跑 `scripts/device-regression.sh` | 只读 lane，且设备未做任何改动；无回归面可跑 |

## Sources

- 上游源码 `~/src/droidloom` @ `v0.1.0-61-2-g4fd8fc3`（`android/camera/*`、`runtime/droidloom-devices`、`runtime/droidloom-supervisor`、`android/device/droidloom_arm64/*`、`docs/contracts/runtime-layout-v1.md`、`docs/architecture.md`、`android/hardware/README.md`）— 唯一权威的"有没有这条通道"。
- `reports/g2-func-r87-20261212.md` §0/§1（行 11/12/15）— 现状读数基线，不重做。
- `reports/camera-frame-r76-20261211.md` §1/§3、`reports/camera-front-r78-20261211.md` §1/§3 — 宿主相机出真帧的既有硬证据。
- `reports/sensor-autorotate-r71-20261209.md` §E2、`archive/20261219-reports-old/sensors-t52-deploy-20261128.md` §0 — 宿主传感器链（libssc + iio-sensor-proxy）工作正常的既有证据。
- GitHub `denialwm/droidloom` issue #119（2026-12-11，open）— 上游自述 braun 只在 Phonewave、桌面 Linux 无等价物。
- `reports/atl-gap-r86-20261212.md` §4 — 判词表格式来源。
- 设备实时读数（本轮，经 `scripts/device-lock.sh`）：cell `adb 10.177.0.2:5555` + 宿主 `ssh root@192.168.7.1`，命令与输出见 §1.2/§1.3/§4。
- 弃用：`scripts/waydroid-camera-bake.sh` / `cam-loopback.sh` / `patches-userland/waydroid-sensord-udp/` 只作"历史成品对照"引用，不作为可行路径（§2.3 三理由）。

## Next steps

1. （最便宜、可立刻证伪）宿主侧 braun 桩 → `dumpsys media.camera` 0→1。**注意时序**：需在 `droidloom.service` 重启前生效，属"要重启 cell"的动作，得先拿放行。
2. 传感器先只做"feature 与实际一致"这一刀（`..._app_compatibility.xml:39-43` 收窄到 accel/light/proximity 或标注），把声明面的假阳性清掉；HAL 通道等 §7 上游立项。
3. 传感器立项票拆两步投稿上游：①`droidloom-devices` 加 `sensors` 端点（可复用 location/haptics 形状，`endpoint` 枚举 + socket 单元 + supervisor 数组三处）；②cell 侧 AIDL `ISensors` V3 服务；数据源取 `iio-sensor-proxy`，gyro 明确写"宿主无数据源"。
4. 相机若要"真出画面"，先测 `cam -c1 --capture=1`（libcamera simple + 软 IPA，无 tuning）是否出可看帧 —— 这决定自写 braun 是"工程活"还是"连数据都不对"。
