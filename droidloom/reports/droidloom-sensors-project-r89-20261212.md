# droidloom 传感器面立项件（r89，2026-12-12，**零设备写**）

> 任务口径：用户已裁「**传感器面可以立项**」。本轮 = **写立项件**（`TASKS/next/T131.md` + 本报告 +
> issue 草稿），**不开工、不改设备、不 commit**（L0 做）。主机侧只读。
> **判词底座 = `reports/droidloom-cam-sensor-feasibility-r87-20261212.md`**（下称 r87），本报告**不重做判词**，
> 只做三件事：把缺口现查回指到文件:行、把两级判据写成可执行命令、把分步计划与上游化动作落到可投递的形状。
> 证据等级：**[实测-源码]** = 本轮 `~/src/droidloom` 只读现查（逐条给 :行）；**[实测-仓内]** = 仓内已落盘报告读数（引到节）；
> **[实测-gh]** = 本轮 `gh` 现查；**[解释]** = 机制推断；**[未验]** = 明确未取。
> 文件名说明：`r89` 已被 `reports/droidloom-119-comment-r89-20261212.md` 用过（同日不同 lane），本文件名按任务指定，不改。

## 0 结论（一页）

| 项 | 内容 |
|---|---|
| **立项范围（三层，缺一不可）** | (a) droidloom 上游侧新增 `sensors` 端点（协议 kind 块 112–127 + `Endpoint::Sensors` + `endpoint_of` + `sensors.sock` + supervisor 白名单 + 契约文档）；(b) cell 侧 AIDL `ISensors` HAL（`getSensorsList`/`initialize`/`activate`/`poll`，VINTF xml + init rc + `PRODUCT_PACKAGES`）；(c) **vendor 镜像怎么落** |
| **前置决策点（P1，先裁后动工）** | `android_file_overrides` **只能替换已存在文件**（`docs/contracts/runtime-layout-v1.md:195-198` + `runtime/droidloom-supervisor/src/lib.rs:322-341`），而 `/vendor/bin/hw/` 下没有同名 sensors 件 ⇒ **三件必须进镜像**。仓内 vendor 链**只有解包比对**（r87 §2.2 末 / §5 #6）⇒ 二选一：**P1-a 吃上游 release**，或 **P1-b 开 vendor 镜像 fork 维护面**（本地重打，可行性 [未验]）。"只改配置"（P1-c）**已排除** |
| **最小第一步（可证伪，半天级）** | **Step 0 = P1 可行性实验**：宿主上对现役 `vendor.raw.img` 做「解开 → 加 1 个探针文件 → 重打包 → cell 冷启后该文件可见、其余树 sha 不变」；判据 = `adb shell ls -l /vendor/bin/hw/./droidloom-probe` 有输出 + 其余件核对全等 + 回滚后恢复原 sha。**这一步绿了才算立项可执行；红了整个立项被阻断在镜像面** |
| **两级判据** | ① **链路（便宜）**：`dumpsys sensorservice` 的 `devInitCheck : 0`（空列版本即成立）；② **功能**：≥1 sensor 条目 + `activate` 后 active connection 与事件计数增长；③ **阴性对照**：broker 端点停掉 + 重启 cell ⇒ ① 回 `-19`、② 归零 |
| **上游是否已有同题 issue** | **没有**（[实测-gh] `denialwm/droidloom` 全量 118 条 issue 中，标题含 sensor/gyro/accel 者 **0** 条；`gh search issues -R denialwm/droidloom 'sensor'` = **0 结果**）⇒ 出草稿 `patches-userland/droidloom-sensors-20261212/UPSTREAM-NOTE.md`（**DRAFT 未发**） |
| **诚实边界** | gyro **无数据源**；compass **未验**；镜像 5 条 `android.hardware.sensor.*` feature **最多兑现 3 条**（`:39-43`）；另本轮新登记：`iio-sensor-proxy` 的 D-Bus 面**只有朝向级语义，无原始三轴**（B4） |

## 1 缺口三段现查回指（带 文件:行）

源码版本 **`v0.1.0-61-2-g4fd8fc3`**（`git describe --tags`，本轮现查）。三段缺口与 r87 §2.2 一致，本节只补"现查行号"与两处**r87 未写到的细节**。

### 1.1 缺口 ①：cell 镜像无 sensors HAL（[实测-仓内] r87 §1.2，不重做）

关键读数（r87 §1.2 原文）：`/vendor/bin/hw` 无 sensors 件；`/vendor/etc/vintf/manifest/` 无 `*sensors*.xml`；
`/vendor/etc/init` 12 个 rc 无 sensors；`getprop | grep -i sensor` **零行**；`service list` 无 `android.hardware.sensors.*`
（但 `android.frameworks.sensorservice.ISensorManager/default` 在 = framework 侧有、HAL 侧无）。

**镜像构建面现查（r87 未写）**：`android/device/droidloom_arm64/droidloom_arm64.mk` 的 `PRODUCT_PACKAGES` 列表
（`:40-60` 起）只有 vibrator/camera/gnss/authentication/wifi/composer/power 等，**无 sensors**；且该镜像的 HAL 不是"仓内独立 bp"，
而是**根 `Android.bp` 里的 `rust_binary`**（相机 = `Android.bp:236-256`）。⇒ 补丁面 = `Android.bp` 新 `rust_binary` +
`android/device/droidloom_arm64/{droidloom-sensors.xml,droidloom-sensors.rc}` 两个新件 + `droidloom_arm64.mk` 一行。

### 1.2 缺口 ②：宿主 broker 无 `sensors` 端点（[实测-源码] 本轮逐行复核）

| 位置 | 现查读数 |
|---|---|
| `runtime/droidloom-devices/src/main.rs:93-100` | `enum Endpoint { Haptics, Camera, Fingerprint, Credential, Location, Brightness }` —— **六项，无 Sensors**（与 r87 一致） |
| `runtime/droidloom-devices/src/main.rs:357-369` | `fn endpoint_of()` 六条 `"…sock"` 映射（haptics/camera/fingerprint/credential/location/brightness），**无 `sensors.sock`**（r87 写 `:359-364`，现查函数体 357–369，**行号以此为准备注**） |
| `runtime/droidloom-devices/src/main.rs:1-14` | 模块文档自述"Neither D-Bus nor a device node enters Android" —— 架构约束，决定 cell 侧不能像 Waydroid 那样叠 `.so`/UDP |
| 全树 `grep -rn -i sensor runtime/ --include=*.rs` | **3 行，全是指纹**（`fingerprint/denial.rs:3`、`fingerprint.rs:3`、`fprintd_relay.rs:108`）—— 传感器通道确实不存在，不是改名藏起来了 |
| `~/src/droidloom/packaging/systemd/user/droidloom-devices.socket` | `ListenSequentialPacket` 六条，无 `sensors.sock`；`Description=` 也把六类写死 |
| `report`-级补充 | 协议 crate `runtime/droidloom-device-protocol/src/lib.rs:56-79` 的 kind **按 16 分块**（haptics 1–15 / camera 16–20 / fingerprint 32–36 / credential 48–53 / location 64–68 / volume 80–82 / brightness 96–99）⇒ 传感器取 **112–127**，无冲突 |

### 1.3 缺口 ③：supervisor 白名单无 `"sensors"`（[实测-源码]）

`runtime/droidloom-supervisor/src/development.rs:2021-2036` 白名单 11 项
`["clipboard","notifications","media","audio","gpu","haptics","camera","fingerprint","location","volume","brightness"]`，
**无 `"sensors"`**（r87 引用一致）。

**r87 未写到的两条现查细节（对工作量有影响）**：

1. **契约文档已滞后**：`docs/contracts/runtime-layout-v1.md:212-233` 的传感器相关段落标题是
   "Private haptics, camera, fingerprint and location endpoints"，正文只列 **4** 个端点 + 4 个 uid
   （vibrator 1000 / camera 1047 / auth 0 / gps 1021），**brightness 与 credential 根本没进正文**。
   ⇒ 加 sensors 时这一节要顺手补齐到 7 个（否则新端点没有契约位置）[实测-源码]。
2. **`android_file_overrides` 的排除性**（r87 §1.1 已给，此处只补代码位置以证明"不是文档口径太严"）：
   `runtime/droidloom-supervisor/src/lib.rs:322-341` 的校验只查"目标在四棵树内 / 不重复 / 不是 `/system/bin/init`"，
   **不创建新文件**；文档 `:195-198` "Targets must already exist in the mounted partition as the same kind" [实测-源码]。

### 1.4 宿主数据面（[实测-仓内]，r87 §1.3 + r71 §E2③）

`busctl --system introspect net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy` 全量属性 =
`ClaimAccelerometer`/`ClaimLight`/`ClaimProximity` + `Release*`、`AccelerometerOrientation`(s)、`AccelerometerTilt`(s)、
`HasAccelerometer`(b true)、`HasAmbientLight`(b true)、`HasProximity`(b true)、`LightLevel`(d)、`LightLevelUnit`(s "lux")、
`ProximityNear`(b) —— **没有任何原始三轴、没有任何 Gyroscope/Compass 属性**。
出数旁证：`reports/sensor-autorotate-r71-20261209.md` §E2③ —— 19:47:29 一次 12 s claim 后 accel 连续出数 `0,-1,9`、`tilt=face-up`、`ssccli` Z≈-9.52。
包：`iio-sensor-proxy 3.9-3elden` / `libssc2 0.4.4-2.1` / `libssc-bin 0.4.4-2.1`。

## 2 两级判据与命令（每条写全；设备侧一律经 `scripts/device-lock.sh` 串行持锁）

前置（每轮开工，零成本）：`scripts/device-lock.sh --status` ⇒ `free`；`scripts/device-ctl who` ⇒ 平板在 Linux；

```sh
# 0) 持锁 + 设备现态
scripts/device-lock.sh --status
scripts/device-ctl who
```

### ① 链路判据（便宜；空列版本即成立）

```sh
scripts/device-lock.sh bash -c '
timeout -k 3 30 ssh root@192.168.7.1 "timeout -k 3 30 adb -s 10.177.0.2:5555 shell dumpsys sensorservice | head -3"
'
```
- **绿** = 输出里 `devInitCheck : 0`，且**无** `No Sensors on the device`。
- **红** = 仍是 `No Sensors on the device` / `devInitCheck : -19`。
- 旁证（L2，区分"注册了"与"进程在"）：
```sh
scripts/device-lock.sh bash -c '
timeout -k 3 30 ssh root@192.168.7.1 "timeout -k 3 30 adb -s 10.177.0.2:5555 shell \x27service list | grep -i android.hardware.sensors\x27; timeout -k 3 30 adb -s 10.177.0.2:5555 shell \x27ps -A -o NAME | grep -c sensors\x27"
'
```

### ② 功能判据（立项主体）

```sh
# ②-a 列表：≥1 条 sensor，名字含 vendor 串
scripts/device-lock.sh bash -c '
timeout -k 3 30 ssh root@192.168.7.1 "timeout -k 3 30 adb -s 10.177.0.2:5555 shell dumpsys sensorservice | sed -n \x27/Sensor List:/,/^\$/p\x27"
'

# ②-b 触发 activate（候选 1：让 system_server 自己的旋转监听去 claim；候选 2 见下）
scripts/device-lock.sh bash -c '
timeout -k 3 30 ssh root@192.168.7.1 "timeout -k 3 30 adb -s 10.177.0.2:5555 shell settings put system accelerometer_rotation 1"
'
# ②-c 连接计数与事件计数：两次取样必须增长
for i in 1 2; do
  scripts/device-lock.sh bash -c '
  timeout -k 3 30 ssh root@192.168.7.1 "timeout -k 3 30 adb -s 10.177.0.2:5555 shell dumpsys sensorservice | grep -cE \x27active connection|Recent Sensor events\x27"
  '
  sleep 20
done
# ②-d 宿主侧对照：broker 的 sample 推送计数（实现时加一条计数日志行）
scripts/device-lock.sh bash -c '
timeout -k 3 60 ssh root@192.168.7.1 "su xuqianhui1001 -c \x27XDG_RUNTIME_DIR=/run/user/1001 journalctl --user-unit droidloom-devices -b --no-pager | grep -c sensors-sample\x27"
'
```
- **绿** = ②-a ≥1 行；②-c 第二次 > 第一次；②-d >0。
- 触发候选 2（②-b 不生效时）：cell 内一个 ~20 行 AIDL 客户端（`ISensorManager` → `activate(handle,true)`），
  随 HAL 一起进镜像或走 `adb push /data/local/tmp` 临时跑（**临时跑不改变"镜像必须改"的结论**，见 §3）。
- [解释] 为什么 ②-b 可能不够：`accelerometer_rotation=1` 只让 `WindowOrientationListener` 在**有屏且非静止**时才 activate，
  cell 无真实显示器时可能不触发；因此 ②-b 只是"便宜的一次尝试"，不算判据本身。

### ③ 阴性对照（必须成立，否则"功能判据"是假的）

```sh
# N1：停 broker 两 unit，重启 cell ⇒ ① 回 -19
scripts/device-lock.sh bash -c '
timeout -k 3 60 ssh root@192.168.7.1 "su xuqianhui1001 -c \x27XDG_RUNTIME_DIR=/run/user/1001 systemctl --user stop droidloom-devices.socket droidloom-devices.service\x27"
timeout -k 10 120 ssh root@192.168.7.1 "timeout -k 10 120 droidloomctl restart"
timeout -k 3 30 ssh root@192.168.7.1 "timeout -k 3 30 adb -s 10.177.0.2:5555 shell dumpsys sensorservice | head -3"
'
# N2：恢复两 unit，重启 cell ⇒ 回 L1=0 / ②-a ≥1；再跑一次 N1 ⇒ 归零
scripts/device-lock.sh bash -c '
timeout -k 3 60 ssh root@192.168.7.1 "su xuqianhui1001 -c \x27XDG_RUNTIME_DIR=/run/user/1001 systemctl --user start droidloom-devices.socket droidloom-devices.service\x27"
timeout -k 10 120 ssh root@192.168.7.1 "timeout -k 10 120 droidloomctl restart"
'
```

> **N1 成立的硬设计约束（写进契约，不许实现时改）**：cell 侧 HAL **必须先拿到 broker 的 sensor 列表才 `addService`**。
> 先例形状 = 相机 provider 的 `RETRY_EVERY=2s / RETRIES=30`（`android/camera/droidloom-camera-service/src/main.rs:84-85`）。
> 否则 HAL 会以"空列表"注册成功，N1 得到的是"列表空"而不是 `-19`，阴性对照失效 [解释，但机制上必然]。
> 另注：**没有 per-endpoint 的 systemd 单元**（`droidloom-devices.socket` 一个单元 7 条 `ListenSequentialPacket`），
> 所以 N1 只能停整个 broker + 重启 cell —— 这会同时断 camera/haptics/fingerprint，**只在试验 cell 的窗口里做**，做完立刻恢复。

## 3 分步计划

### Step 0（半天～1 天）**前置决策点 P1 的可行性实验** —— 这一步先做，别先写 HAL

判据：`vendor.raw.img` 能不能在**宿主本地**改一个文件而不破坏 cell。

| 小步 | 动作 | 判据 |
|---|---|---|
| 0.1 | 取现役镜像与 sha 记账：设备上 `sha256sum` + `stat -c%s` 记录 `vendor.raw.img`（1 073 741 824 B 的历史读数见 r87 §5 #6；**本轮未复取**） | 记账文件落在 `out/` |
| 0.2 | 宿主上 `file` 判 sparse/raw、`debugfs -R 'ls -l /bin/hw'` 只读列一次（确认 fs 类型与可写路径） | 输出落盘 |
| 0.3 | **写入试验**：`debugfs -w`（或 `mount -o loop,rw`）在 `/bin/hw/` 放一个 1 字节探针文件 `droidloom-probe`，重打包回同名 img | 重打包 rc=0、size 不变或按设计变化并记账 |
| 0.4 | 装到设备并冷启 cell，验"改动生效且别的没坏" | `adb shell ls -l /vendor/bin/hw/./droidloom-probe` 有输出；`dumpsys media.camera` 仍 `1 devices` 或 `0`（与改前**同**）；`systemctl --failed` = 0；`/vendor/bin/hw` 其余件 sha 与改前一致 |
| 0.5 | 回滚 | 回写备份 img，cell 冷启后探针**消失**、`dumpsys` 读数回到 0.4 之前 |

**红的分支**：0.3 打不开 ⇒ P1-b 不可行 ⇒ 只剩 **P1-a（吃上游 release）**，立项转为"上游 gated"，
本轮之后的工作只有 §4 的 issue/PR 投递 + B3 的 feature 收窄，**不排 HAL 实现期**。

### Step 1（1～2 天）**空列版本** = 第一份能翻绿的判据

目标：`devInitCheck : 0`（判据 ① 绿），**不要求任何 sensor 条目**。

上游 patch 面（[实测-源码]，全部给位置）：
1. `runtime/droidloom-device-protocol/src/lib.rs`：kind 块 **112–127** + `Message::{SensorsList,SensorEntry,SensorsClaim,SensorsSample,SensorsUnavailable}` + `MAX_SENSORS`（照 `:56-79` 的既有块与 `MAX_CAMERAS` 的形状）。
2. `runtime/droidloom-devices/src/main.rs`：`enum Endpoint`(`:93-100`) + `endpoint_of`(`:357-369`) + `mod sensors;` + 派发；模块文档 `:1-14` 加一句。
3. `~/src/droidloom/packaging/systemd/user/droidloom-devices.socket`：`ListenSequentialPacket=%t/droidloom/sensors.sock` + `Description`。
4. `runtime/droidloom-supervisor/src/development.rs:2021-2036`：加 `"sensors"`。
5. `docs/contracts/runtime-layout-v1.md:212-233`：sensors 行 + uid（**以 init rc 的 `user` 为准现查**，[解释] 通常 `system` 1000）。
6. 新件 `runtime/droidloom-devices/src/sensors.rs`：**空列版本只需"连上即回一个空列表 + 保持连接"**（claim/样本留 Step 2）。

镜像面（依赖 Step 0 的 P1 结论）：
7. `Android.bp` 新 `rust_binary`（照 `:236-256`）+ `android/device/droidloom_arm64/droidloom-sensors.{xml,rc}` 两个新件 +
   `droidloom_arm64.mk` 的 `PRODUCT_PACKAGES` 一行。
8. 空列 HAL 逻辑：`getSensorsList` → 空 vector；`initialize` → 成功后 `addService`；`activate`/`poll` → 返回 `NOT_ENABLED`/空。
9. **P1-a 路径**：以上 7–8 走 PR，拿到含 sensors 的 release 整包升级；**P1-b 路径**：Step 0 的链把二进制与 xml/rc 打进 `vendor.raw.img`。

判据 = §2① 绿 + N1/N2 成立（此时 ②-a 应回到 0 条，属预期）。

### Step 2（2～4 天）**功能版本**：accel/light/prox 三属性真出数

- 宿主 `sensors.rs`：`Bus`（`main.rs:103-118` 的 3 s 超时 + 断线重连形状）→ `ClaimAccelerometer/ClaimLight/ClaimProximity`；
  订阅 `PropertiesChanged` → `SENSORS_SAMPLE`；`Has*` 现查 ⇒ 列表内容（Step 1 的"空列"升级为"按 Has 列"）。
- cell HAL：`poll` 用 `CLOCK_BOOTTIME` 打时间戳（`boottime_ns()` 先例 `android/camera/droidloom-camera-service/src/main.rs:147`）。
- 判据 = §2② 全绿（含 ②-c 两次增长、②-d 计数增长）。

### Step 3（半天，**独立于 Step 1/2 并行**）**收窄假阳性声明**

`android/device/droidloom_arm64/android.hardware.droidloom_app_compatibility.xml:39-43` 的 5 条
`android.hardware.sensor.*` 收到 **accel/light/prox 三条**（gyro 无源、compass 未验），`:14` 的 "no sensor is enumerated"
说明句同轮改。**这一刀不依赖镜像/HAL，先做也不亏**（判据 = cell 内
`adb shell dumpsys package | grep -c 'android.hardware.sensor.gyroscope'` 归零 / `pm list features` 不再报 gyro）。

## 4 上游化动作

### 4.1 是否已有同题 issue —— **没有**（[实测-gh] 本轮）

```
$ timeout -k 5 90 gh issue list -R denialwm/droidloom --state all --limit 200 --json number,title \
  | python3 -c "..."
118                                                      # 全量 118 条
[]                                                       # 标题含 sensor/gyro/accel 的：0
$ timeout -k 5 90 gh search issues -R denialwm/droidloom 'sensor' --limit 20
（无结果，RC=0）
```
最近邻是 **#119**（`[Feature Request] Support Host Camera Forwarding on Desktop Linux`，2026-12-11，open）——
只谈相机/braun，**不是**传感器同题；但它证明了上游对"桌面 Linux 宿主缺现场设备的桥"是收这类请求的。

### 4.2 可直接投的 issue 草稿（**DRAFT，未发**）

文件：`patches-userland/droidloom-sensors-20261212/UPSTREAM-NOTE.md`（英文、短、无机型名、AI 披露、只写与我们直接相关的事实）。
要点顺序 = ① cell 无 sensors HAL（`No Sensors on the device` / `devInitCheck : -19` 的可复现读数）；
② broker 六端点无 sensors、supervisor 白名单无 `"sensors"`、`android_file_overrides` 不能新增文件 ⇒ HAL 必须进镜像；
③ 宿主有 `net.hadess.SensorProxy`（accel/light/prox，无 gyro）可用作数据源；④ 问一句"是否在上游规划内 / 我们可否提 PR"。
**发之前**：核 #119 与本议题不重复 + 链接不含本机私有路径 + AI 披露行在位（`.pi/AGENT-OPS.md` §7 口径：外发默认允许、发完立刻报备）。

### 4.3 后续投递形状（按 `TASKS/next/T110.md` 台账登记）

- 优先 **PR 而非 issue**：Step 1 的 (a) 五处改动是**自洽可测的小 PR**（协议块 + 端点 + socket + 白名单 + 契约），
  能单独合入；Step 1 的 (b) 也可与 (a) 同 PR（上游 `Android.bp` 与本仓同树）。
- 若上游不愿收 cell 侧 HAL（涉及镜像构建），退到"只合 (a) 端点 + 我们 fork 镜像面维护 (b)"的拆分。

## 5 未验 / 风险

| # | 未验项 | 影响 | 下一步怎么打 |
|---|---|---|---|
| 1 | **vendor.raw.img 本地重打可行性**（P1-b） | **阻断级**：不行则只剩 P1-a，立项转 upstream-gated | §3 Step 0（半天） |
| 2 | AIDL `ISensors` 在 SDK 37 树的**最高版本号**（V3？更高？） | 决定 `rustlibs` 里 `android.hardware.sensors-V?-rust` 与 VINTF 片段 | 实现轮在 SDK 37 树 `hardware/interfaces/sensors/aidl/` 现查；本轮**未**取 |
| 3 | `iio-sensor-proxy` D-Bus 面**是否有原始三轴**（B4） | 决定 accel 是"朝向级"还是"真三轴" | 实现轮首日重跑 `busctl introspect`（r87 全量读数已含：**无**） |
| 4 | compass/磁力计真机是否存在（B2） | 决定 5 条 feature 兑现 2 还是 3 条 | `ssccli --sensor magnetometer --timeout 5`（**claim = 要数据动作**，需放行） |
| 5 | ②-b 触发方式（`accelerometer_rotation` 是否足够 activate） | 只影响判据可执行性，不影响立项 | 实现轮先试 ②-b，再退 AIDL 客户端 |
| 6 | sensors HAL 进程 uid（契约里要写） | 只影响契约文档一行 | 以我们自己的 init rc `user` 为准；[解释] 通常 `system` 1000 |
| 7 | `devInitCheck : -19` 的 AOSP 源码级确认 | r87 §5 #1 已登记，不影响判据（判据只看数值） | 需要时取 `frameworks/native/services/sensorservice/SensorDevice.cpp` |
| 8 | 阴性对照的副作用：N1 会同时断 camera/haptics/fingerprint | 只在试验窗口 | 做完立刻恢复 + 一条 `systemctl --user status` 回读留档 |

**风险与回滚**（同 `TASKS/next/T131.md`「风险与回滚」）：镜像改动前备份现役 `vendor.raw.img`（sha+size 记账），判据红即回写；
上游改动走 `patches-userland/droidloom-sensors-20261212/` 的 fork/branch；**不阻塞 G1**（纯 userland + 镜像，与内核/binder 线无交集）。

## 指针

`TASKS/next/T131.md`（立项卡）· `reports/droidloom-cam-sensor-feasibility-r87-20261212.md`（判词底座）·
`patches-userland/droidloom-sensors-20261212/UPSTREAM-NOTE.md`（issue 草稿，DRAFT）·
`reports/sensor-autorotate-r71-20261209.md` §E2 · `archive/2026-12-21-old-reports/droidloom-61-base-diff-20261205.md` §2（vendor 比对链现状）·
`scripts/droidloom-64-upgrade.sh`（整包升级链，非重打链）· `TASKS/next/T110.md`（droidloom 下游补丁台账）
