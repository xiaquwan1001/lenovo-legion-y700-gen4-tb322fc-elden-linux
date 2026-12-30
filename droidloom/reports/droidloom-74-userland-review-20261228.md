# droidloom 0.1.0-74 升级后用户面复核（相机 camera-v1.json 开路径 + 音频 PCM smoke + 传感器服务读数 + 回滚读回）— 2026-12-28

> 任务单 = `t-20261228-9c2fc8`（`[device] droidloom 74 升级后用户面复核`）。
> 来源 = `droidloom/reports/droidloom-74-upgrade-preflight-20261228.md` R3/§5 与 `droidloom/reports/droidloom-74-upgrade-20261228.md` §5。
> 设备 = 本机平板 TB322FC（`root@192.168.7.1`，Linux active=`_b`，`device-ctl who` 现态）；设备侧脚本 POSIX sh 整文件 `device-ctl put /tmp` 再 `sh`；整窗持 `device/scripts/device-lock.sh`；写动作先记基线（备份）+ 写后读回 + 同轮回滚读回；不写删 `.sealing_reports`、不动 GPT/boot/槽/固件。
> 证据目录 = `droidloom/reports/artifacts/droidloom-74-userland-20261228/`（下称 `artifacts/`）；原文日志在 `artifacts/logs/`；设备侧/宿主侧脚本在 `artifacts/device-scripts/`；PCM 原始件 `artifacts/raw/*.raw.gz`（`raw/SHA256SUMS.txt` 记 gz 与解压后 sha）。
> 零外发、零 git commit/push、零子代理、零外网依赖。状态词只用「已实证 / 未证实 / 未上机 / 未解」。

## 0 结论（先数字）

| 项 | 本轮读数 [实测] | 判 |
|---|---|---|
| 设备现态 | `release=74`；cell `Android is ready`；`adb 10.177.0.2:5555 device` + `boot_completed=1`；`system_failed=0 / user_failed=0`；`droidloom 宿主件 10 件`；`boot_id=d7658960-3b5c-4985-b248-4c4c5b516419`（整窗 3 次 cell 重启 + 收尾均未变） | 基线成立 |
| 相机配置写入 | 基线 = **文件不存在**（`/home/xuqianhui1001/.config/droidloom/camera-v1.json`；`ls rc=2`，目录空）；`device-ctl put` 写 `{"webcams":true}`（17 B，`sha256=32e4a7ce…cf16`，`owner=xuqianhui1001:xuqianhui1001 mode=644`）读回一致 | PASS（写前备份=absent 基线记录） |
| 真重启 cell（开配置后） | `user_stop_rc=0 / sys_stop_rc=0`；`adb_gone=yes after=0s`；`sys_start_rc=0 / user_start_rc=0`；**双绿 at 5s**（primary=1 + ctl=1）；`boot_completed=1`；`failed=0/0` | PASS |
| 相机数变化 | 基线 **0** → 开配置并重启后 **0**（`dumpsys media.camera` → `Number of camera devices: 0`）→ 回滚后 **0** | 无变化；开路径**未证实**（见下） |
| 相机 portal Camera 后端（只读） | 前端 `org.freedesktop.portal.Camera` 在位；`IsCameraPresent` = **boolean true**；PipeWire `Video/Source` = **2**（libcamera 内置前/后摄像头）；`droidloom-devices` 日志：开配置后 `no webcams: camera access was not granted`（未开配置时无此报错） | 前端在位，权限后端缺口 |
| 相机权限链根因（只读 + dbus-monitor） | `xdg-desktop-portal` 调 `org.freedesktop.impl.portal.Access.AccessDialog`（文案「允许应用使用摄像头吗？」）→ `phosh`（`:1.23`，`mobi.phosh.Shell.Portal`）回 **`UnknownMethod: Method AccessDialog is not implemented on interface org.freedesktop.impl.portal.Access`**（每 3 s 重试）；`PermissionStore` `camera` 表无条目 | **未证实（环境缺口：phosh-shell Access 门户缺口）** |
| 相机回滚 | `rm -f` → `config_absent=yes` 读回；真重启 cell **双绿 at 10s**；`camera=0`；`failed=0/0`；配置仍 absent | PASS |
| 音频判据脚本自检 | `check-audio-output.sh --selftest` → **ok=8 bad=0** rc=0（含 tone→PASS、zero→FAIL、empty→FAIL、B2-like→FAIL、成对正/反控） | PASS |
| 音频实采（默认 cell 音量 5/15，宿主 sink 0.36） | 臂 B3/B4（静音对照）rms **115.11 / 103.01**（FAIL rc=1）；A3（media 170 `Ring_Synth_04.ogg`）rms **207.77**（FAIL rc=1）；**成对 A3/B3 = 1.81×**（< 5，FAIL）；A4（media 11 `Argon.ogg`）rms **172.37**（FAIL），A4/B5 = 1.27×（FAIL） | 默认档 **FAIL**（未过 300 LSB / 5× 门槛） |
| 音频实采（cell STREAM_MUSIC 15/15 → 宿主 sink 1.00） | 臂 B7/B8（阴性静音对照）rms **112.48 / 112.16**（FAIL rc=1）；A5（media 16 `Neon.ogg`）rms **1818.55**（−25.1 dBFS，peak 32767，**PASS rc=0**）；**成对 A5/B7 = 16.17× PASS**、**A5/B8 = 16.21× PASS**；B7/B8 = 1.00× FAIL | **已实证 PASS**（满档音量下） |
| 音频白盒 | broker 日志 `droidloom-audio: Playback 48000/2 PCM16, four shared buffers, generation ee87edddd9a13de4`；PipeWire `node 83 droidloom.playback.ee87edddd9a13de4` `state` = **idle → running(A) → idle(B)**，2 条 active link `83 -> 50 (Speaker sink)`；`node.latency=512/48000`；cell `mCurrentFocus=…AudioPreview`、`mutedState:none` | 链路已实证 |
| 音量镜像关系 | `cmd media_session --stream 3 --set 15` **未生效**（读回仍 5）；`KEYCODE_VOLUME_UP ×10`（播放中）→ cell vol **5→15**，宿主 sink **0.36→1.00**；`KEYCODE_VOLUME_DOWN ×10` → cell vol **回到 5**，宿主 sink **0.33** | 已实证（droidloom-audio 镜像 cell STREAM_MUSIC） |
| 传感器（只读） | `dumpsys sensorservice` → **`No Sensors on the device` / `devInitCheck : -19`**（服务已注册；与升级前 before/after 读数相同） | 未证实（与本代无关，维持原判） |
| framework 服务数（只读） | 3 次采样 278（开配置 cycle）→ 277（回滚 cycle）→ 275（收尾）；升级报告 67=275 / 74=277 | 只记读数，不作判据 |
| 干扰源处理 | `audio-share-client.service` 污染 sink monitor（`pw-cat` active）：3 组测试前临时 `systemctl --user stop`、测后 `start`；收尾 `active`、`pw-cat` 进程 **1** | 已复原 |
| 屏态收尾 | `fixture-screen-teardown.sh` → **`screen_teardown=PASS`**（`drm_dpms=Off` / `bl_power=4` / `fb_blank=4`） | PASS |
| 临时件清理 | 设备 `/tmp/droidloom-74-review`、`/tmp/fixture-screen-teardown.sh`、`/tmp/fixture-readback-restore.sh` 已删，读回「没有那个文件或目录」 | PASS |
| 零外发 / 零 commit | 无邮件/MR/issue/评论；无 `git commit`/`push` | 遵守 |

**一句话**：**相机开路径未证实**——`camera-v1.json {"webcams":true}` 被 `droidloom-devices` 读取后改走 Camera portal，但 `AccessCamera` 的权限对话框经 `phosh`（`mobi.phosh.Shell.Portal`）返回 `UnknownMethod`（`AccessDialog` 未实现），相机数 0→0，已按基线回滚；**音频链路已实证**——满档音量（cell STREAM_MUSIC 15/15，宿主 sink 1.00）下 A 臂 **rms 1818.55 PASS / 成对 16.2× PASS / 阴性静音对照 112 FAIL**，默认音量 5/15 下 A 臂 172–208 **FAIL**（衰减来自 cell 音量经 broker 镜像到宿主 sink，非链路断）；**传感器仍为 `No Sensors on the device / devInitCheck : -19`**（与本代升级无关，根因未证实）。

## 1 相机：camera-v1.json 开路径 + portal Camera 后端核查 + 回滚

### 1.1 开路径写入与真重启（证据 `logs/01-recon.txt`、`logs/10-camera-write.txt`、`logs/11-camera-on-restart.txt`）

- 设备侧 `droidloom-devices` 二进制字符串指认真实路径：`XDG_CONFIG_HOME` / `.config` / `droidloom/camera-v1.json` / `webcams`；并判 `/usr/share/dbus-1/system-services/org.braun.service` 是否存在（本轮该文件**不存在**，`/etc/dbus-1/system.d/org.braun.conf` 在位；桩 unit `droidloom-braun-camera-stub.service` = `active` + `enabled`，未动）。
- 进程属主：`droidloom-wayland` / `droidloom-devices` / 桌面会话均为 `xuqianhui1001`（uid 1001，`HOME=/home/xuqianhui1001`）⇒ `~/.config/droidloom/camera-v1.json` 落 `/home/xuqianhui1001/.config/droidloom/camera-v1.json`。
- **基线（备份口径）**：`ls -l` rc=2「没有那个文件或目录」；目录 `/home/xuqianhui1001/.config/droidloom/` 为空（只有 `.`/`..`）；基线标记 `state=absent` 落 `/tmp/droidloom-74-review/backup/baseline.txt`（`logs/10-camera-write.txt`）。
- **写入**：`device-ctl put artifacts/camera-v1.json /home/xuqianhui1001/.config/droidloom/camera-v1.json --mode 644 --owner xuqianhui1001:xuqianhui1001`；读回：`ls -l` = `-rw-r--r-- 1 xuqianhui1001 xuqianhui1001 17`、`sha256=32e4a7cec0334fb2a5dc35d72a3102a51d4e2fc259bf77160db9440f8db9cf16`、内容 `{"webcams":true}`。
- **真重启 cell**（同 `droidloom-74-upgrade.sh` `stop_all`/`start_all` 口径，脚本 `device-scripts/restart-cell.sh`）：
  - `t0=2026-12-28T10:12:36Z`；`usys stop droidloom.service` rc=0、`systemctl stop droidloomd.service` rc=0；`adb_gone=yes after=0s`（证明非陈旧态）；
  - `systemctl start droidloomd.service` rc=0、`usys reset-failed`、`usys start droidloom.service` rc=0；
  - **双绿 at 5 s**（primary = journal `--since T0` 的 `Android is ready` 或 adb `sys.boot_completed=1`；ctl = `droidloomctl status` 含 ready）；`ctl_status=cell u1001 is running …; Android is ready`；`boot_completed=1`；`failed=0/0`；`boot_id` 未变。
- **重启后读数**（`device-scripts/read-camera.sh`，10:12:43Z）：`Number of camera devices: 0`；配置仍在位（读回 `{"webcams":true}`）；`droidloom-devices` 日志新增：
  `droidloom-devices: no webcams: camera access was not granted` 与 `no webcams yet: camera access was not granted`
  （对比：未开配置的基线/回滚周期无该 camera 行）⇒ **配置确实被读到并改走了 portal 路径**。

### 1.2 portal Camera 后端只读核查（证据 `logs/02-recon2.txt`、`logs/04-recon4.txt`、`logs/13-access-backend.txt`、`logs/14-access-backend2.txt`、`logs/15-access-traffic.txt`、`logs/16-access-who.txt`）

- 前端与后端在位：`xdg-desktop-portal 1.22.1+ds-1`（user service active）；后端包 `xdg-desktop-portal-gtk 1.15.3-2+b1`、`-phosh 0.59.0-1`、`-wlr 0.9.0-1`（`xdg-desktop-portal-gnome` 未安装）。
- 前端对象探测：`busctl --user introspect org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop` 列出 `org.freedesktop.portal.Camera`（`AccessCamera` 方法 + `IsCameraPresent` 属性）；`dbus-send … Properties.Get … IsCameraPresent` → **`variant boolean true`**（两次，10:13 与 10:16）。
- PipeWire 设备面：`pw-dump` 有 **2** 个 `media.class=Video/Source`（`libcamera_input.…camera_56` 内置后摄像头 / `…camera_31` 内置前摄像头）。
- `phosh-portals.conf`：`[preferred] default=phrosh;phosh;gtk;` + **`org.freedesktop.impl.portal.Access=phosh-shell`**；`phosh-shell.portal` → `DBusName=mobi.phosh.Shell.Portal`。
- **实际调用链（dbus-monitor 实抓，`logs/15-access-traffic.txt`）**：
  - `sender=:1.73 (xdg-desktop-portal)` → `destination=:1.23`（`phosh` pid 1734，`mobi.phosh.Shell.Portal` 属主，`busctl status :1.23`）`path=/org/freedesktop/portal/desktop; interface=org.freedesktop.impl.portal.Access; member=AccessDialog`，参数含中文文案「允许应用使用摄像头吗？/ 有应用请求访问摄像头 / 您可随时在隐私设置中修改该权限」、`icon=camera-web-symbolic`；
  - 回复：`error_name=org.freedesktop.DBus.Error.UnknownMethod` / `Method AccessDialog is not implemented on interface org.freedesktop.impl.portal.Access`；
  - 同窗还有 `dbus-daemon` 报 `The name mobi.phosh.Shell.Portal was not provided by any .service files` 与 `PermissionStore: No entry for camera`（`PermissionStore.List camera` = 空数组）；
  - 每 3 s 重试（`droidloom-devices` 重连/重试），持续到回滚前。
- 文档/工具读数：`phosh 0.59.0-1+b1` / `phoc 0.59.0-1`；`strings /usr/libexec/xdg-desktop-portal-phosh` 在 `phosh` 侧无 `AccessDialog` 实现线索（`mobi.phosh.Shell.Portal` 的 introspection XML 虽列出 `AccessDialog` 方法签名，但分派返回 `UnknownMethod` ⇒ 运行态未实现）。
- 结论：**portal Camera 前端在位且 `IsCameraPresent=true`、libcamera 两路视频源可用；但首授/每次授权的 `AccessDialog` 后端（phosh-shell）在本机返回 `UnknownMethod`，`AccessCamera` 被拒 ⇒ `droidloom-devices` 得到 `camera access was not granted` ⇒ Android 相机数保持 0**。故「写 `camera-v1.json {"webcams":true}` 即可开相机」在本机 **未证实（环境缺口）**。

### 1.3 回滚读回基线（证据 `logs/17-camera-rollback.txt`）

- `rm -f /home/xuqianhui1001/.config/droidloom/camera-v1.json` rc=0 → 读回 `ls` rc=2「没有那个文件或目录」、`config_absent=yes`、目录恢复空。
- 真重启 cell（`t0=2026-12-28T10:16:13Z`）：`adb_gone=yes after=0s`、**双绿 at 10 s**、`boot_completed=1`、`failed=0/0`、`boot_id` 未变。
- 重启后读数：`Number of camera devices: 0`；配置 absent；`droidloom-devices` 日志不再有 camera 行；`IsCameraPresent=true`；`Video/Source=2`；`sensorservice` 同基线。
- 未动：相机桩 unit（仍 `active`/`enabled`）、`org.braun.conf`、portal 配置文件（未改 `phosh-portals.conf`）。

## 2 音频 PCM smoke（`check-audio-output.sh` 默认阈值 300 LSB / 成对 `--min-ratio 5`）

脚本 = `droidloom/audio/patches/droidloom-func-20261215/check-audio-output.sh`（未改判据脚本）；采集 = 宿主（平板 Linux）`pw-record --target=50 --format s16 --rate 48000 --channels 2 --latency 1024ms` 录 Speaker sink monitor（node 50 = `alsa_output.platform-sound.HiFi__Speaker__sink`）；cell 起播 = `am start … com.android.music/.AudioPreview`（`-n com.android.music/.AudioPreview`，media id 为 `content://media/internal/audio/media/<id>`），每臂后 `am force-stop com.android.music`。

### 2.1 自检（`logs/20-audio-test.txt` 头部）

`sh check-audio-output.sh --selftest` → `ok=8 bad=0`、rc=0（tone→PASS、zero→FAIL(1)、empty→FAIL(1)、tone@30000→FAIL、缺文件→rc=2、B2-like 113@300→FAIL(1)、成对 A3/B3-like→PASS、成对 B2/B3-like ratio<5→FAIL(1)）。

### 2.2 三组 B-A-B 臂表（`logs/20`/`21`/`23`/`24`/`25`/`26`，原始 PCM `raw/*.raw.gz`）

| 组 | 条件 | 臂 | 介质/条件 | frames | rms | dBFS | peak | 单文件判据 | 成对判据 |
|---|---|---|---|---|---|---|---|---|---|
| 1（默认音量） | cell STREAM_MUSIC=5/15，宿主 sink=0.36，屏亮，`audio-share-client` 已停 | B3 | 不起播（阴性对照） | 665600 | **115.11** | −49.1 | 1609 | FAIL(1) | — |
| 1 | 同上 | A3 | media 170 `Ring_Synth_04.ogg`（3.68 s 铃声，有停顿） | 768000 | **207.77** | −44.0 | 3337 | FAIL(1) | A3/B3 = **1.81×** FAIL(1) |
| 1 | 同上 | B4 | 起播后 force-stop | 671744 | **103.01** | −50.1 | 1565 | FAIL(1) | A3/B4 = 2.02× FAIL(1) |
| 2（默认音量，复测） | 同上；`cmd media_session volume --set 15` **未生效**（读回仍 5） | B5 | 不起播 | 665600 | **135.25** | −47.7 | 5254 | FAIL(1) | — |
| 2 | 同上 | A4 | media 11 `Argon.ogg`（7 s） | 768000 | **172.37** | −45.6 | 1793 | FAIL(1) | A4/B5 = **1.27×** FAIL(1) |
| 2 | 同上 | B6 | 起播后 force-stop | 669696 | **96.07** | −50.7 | 1905 | FAIL(1) | A4/B6 = 1.79× FAIL(1) |
| 3（满档音量） | 播放中 `KEYCODE_VOLUME_UP ×10` → cell vol **15/15**、宿主 sink **1.00** | B7 | 不起播（阴性对照） | 569344 | **112.48** | −49.3 | 1925 | FAIL(1) | — |
| 3 | 同上 | A5 | media 16 `Neon.ogg`（20.4 s） | 665600 | **1818.55** | −25.1 | **32767** | **PASS(0)** | A5/B7 = **16.17×** **PASS(0)** |
| 3 | 同上 | B8 | 起播后 force-stop（音量仍 15） | 575488 | **112.16** | −49.3 | 1025 | FAIL(1) | A5/B8 = **16.21×** **PASS(0)**；B7/B8 = 1.00× FAIL(1) |

- 每秒 RMS/peak 与白盒 node state 原文见 `logs/21-audio-analysis.txt`、`logs/24-audio-analysis2.txt`、`logs/26-audio-analysis3.txt`；A5 最响秒 `s4 rms=4445 peak=32767`，B 臂逐秒 79–156。
- **白盒（三组共 9 次 `pw-dump` 快照）**：`node 83 droidloom.playback.ee87edddd9a13de4` `state`：B 臂=**idle** → A 臂=**running** → B 后臂=**idle**；2 条 active link `83 -> 50`；`node.latency=512/48000`（74 的 PipeWire quantum 512 变化在图上可见）；broker journal `droidloom-audio: Playback 48000/2 PCM16, four shared buffers, generation ee87edddd9a13de4, burst_position=true`（`logs/22-audio-why.txt`）。
- cell 侧：`mCurrentFocus=…com.android.music/com.android.music.AudioPreview`；`AudioPlaybackConfiguration … state:started … mutedState:none … deviceIds:[2]`（三组 A 臂均同读数）。
- **音量镜像（已实证）**：`logs/25-audio-test3.txt`：`music_vol_before=5` → KEYCODE_VOLUME_UP ×10 → `music_vol_after_up=15`、`sink_vol_after_up=Volume: 1.00` → KEYCODE_VOLUME_DOWN ×10 → `music_vol_restored=5`、`sink_vol_restored=Volume: 0.33`。`cmd media_session volume --stream 3 --set 15` 打印 `will set volume to index=15` 但读回仍 5 ⇒ 不可用于改音量（已在组 2 记录）。
- **判读**：
  1. **74 音频链路已实证**：满档音量下 A 臂 rms 1818.55 / 峰值满刻度 32767，成对 16.2× 过判据，阴性对照 B7/B8 rms 112 必红，node state idle→running→idle。
  2. **默认 cell 音量 5/15（宿主 sink 0.33–0.36）下 A 臂 rms 172–208 < 300 ⇒ 判据 FAIL**：不是链路断（node running + mutedState:none + 时间局部性/峰值仍可见），而是 cell STREAM_MUSIC 经 droidloom-audio 镜像到宿主 sink 的总衰减（5/15≈−9.5 dB，叠加宿主 0.33≈−9.6 dB）。
  3. 67 期（12-20）同类 A 臂读数 rms 970/2416、峰值 32768；74 默认档仅 172–208。差异是否还含 74 侧因素（如 quantum 256→512）**未证实**——本窗只证明「音量档为主因，满档可过阈值」，不对 67→74 做回归判定。

### 2.3 干扰源与复原（`logs/20`/`23`/`25`/`30` 尾部）

- 起点：`audio-share-client.service`（`as-client 192.168.7.9 65530` → `pw-cat --playback … -`，常驻 `active`）正在向 Speaker sink 输出（本轮首探 B0 屏灭时 rms=174.97、peak=15162，`logs/06-probe-b0.txt`），会污染 monitor；按 67 期既有配方（`droidloom-67-redeploy-20261220.md` §15 追记）三组测试前临时 `systemctl --user stop audio-share-client.service`、测后 `start`。
- 收尾复核：`as_client=active`、`pw_cat_procs=1`、`music_procs=0`、`system_failed=0 / user_failed=0`、`ctl=Android is ready`（`logs/30-finalize.txt`）。
- 屏态：测试前 `ScreenSaver.SetActive(false)` 唤醒（`dpms=On`、`bl_power=0`），收尾 `fixture-screen-teardown.sh` 熄屏 PASS。

## 3 传感器服务与 failed units（只读）

| 采样时刻（UTC） | `dumpsys sensorservice` | `systemctl --failed`（sys/user） | 相机数 | 备注 |
|---|---|---|---|---|
| 10:02（recon） | `No Sensors on the device` / `devInitCheck : -19` | 0 / 0 | 0 | 基线，release=74 |
| 10:12（开配置 restart 后） | 同上 | 0 / 0 | 0 | service list=278 |
| 10:16（回滚 restart 后） | 同上 | 0 / 0 | 0 | service list=277 |
| 10:25（收尾快照） | 同上 | 0 / 0 | 0 | service list=275 |

- 与 `droidloom-74-upgrade-20261228.md` 的 before/after 读数逐字一致（升级前即如此）⇒ 判定「与本代升级无关，根因未证实」维持不变；本轮未改 sensors 面。
- `sensorservice` 服务已注册（`dumpsys` 能返回 `devInitCheck`），`iio-sensor-proxy` 状态未动。
- 框架服务数 278/277/275 在同一 74 版本内随 cell 重启波动 ⇒ 只记读数，不作为判据（红只认 `--failed`）。

## 4 设备写动作、回滚与终态

| 动作（设备侧） | 备份/基线 | 写后读回 | 回滚/复原 | 回滚读回 |
|---|---|---|---|---|
| 写 `~/.config/droidloom/camera-v1.json`（17 B，644，1001:1001） | 基线=文件不存在（`backup/baseline.txt` state=absent） | sha `32e4a7ce…`、内容 `{"webcams":true}`、属主/权限一致（`logs/10`） | `rm -f` | `config_absent=yes`、目录空、重启后 camera=0（`logs/17`） |
| 真重启 cell（2 次：开配置后 / 回滚后） | 基线 ctl=ready、adb device、boot_id | 双绿 5 s / 10 s、adb_gone=yes、boot_completed=1、failed=0/0 | 同法重启回基线态 | 双绿 10 s、ctl ready、camera=0、sensors 同基线 |
| 临时停/启 `audio-share-client.service`（3 次测×2） | 基线 `active`、`pw-cat` 进程 1 | 测试中 inactive、pw-cat=0 | `start` | `active`、`pw-cat=1`（`logs/25`、`logs/30`） |
| cell `AudioPreview` 起播 / `force-stop`（3 组） | 基线 music 进程 0 | 起播后 focus=AudioPreview、mutedState:none | `am force-stop com.android.music` | `music_procs=0` |
| cell STREAM_MUSIC 音量 5→15→5（KEYCODE ×10 上调/下调） | `music_vol_before=5`、宿主 sink 0.36 | 上调后 `music_vol=15`、sink 1.00；下调后 `music_vol=5` | 同轮回 5 | `music_vol_restored=5`、`sink_vol_restored=0.33`（`logs/25`） |
| 试探 `cmd media_session volume --set 15`（组 2） | 5 | 读回仍 5（未生效，无实际写入） | — | — |
| 唤醒屏（ScreenSaver.SetActive(false)） | dpms=Off / bl_power=4 / fb_blank=4 | dpms=On、bl_power=0（`logs/20`） | `fixture-screen-teardown.sh --out artifacts --name droidloom-74-userland` | `screen_teardown=PASS`：`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`（`restore/screen-teardown-droidloom-74-userland.txt`） |
| 设备 `/tmp` 临时件（`/tmp/droidloom-74-review`、`/tmp/fixture-*.sh`） | 无 | 创建 | `rm -rf` | `ls` rc=2「没有那个文件或目录」（`logs/30-finalize.txt`） |

- **终态快照**（`logs/30-finalize.txt`，10:25:46Z）：`release=74`；`ctl=…Android is ready`；`adb 10.177.0.2:5555 device`、`boot_completed=1`；`camera=0`；`camera-v1.json` absent；相机桩 `active/enabled`；`sensorservice` 同基线；`system_failed=0 / user_failed=0`；`music_vol=5`、`sink_vol=0.33`、`as_client=active`、`pw_cat_procs=1`、`music_procs=0`；`/usr/bin/droidloom*`=10 件；`boot_id=d7658960-3b5c-4985-b248-4c4c5b516419`（全程未变）。
- **副作用如实记**：宿主 Speaker sink 音量窗前 0.36，经 cell 音量 15→5 往返后由 broker 镜像为 0.33（5/15 对应值）；cell STREAM_MUSIC=5 与基线一致、无持久设置/单元/appops 改动、无新增文件（`camera-v1.json` 已删）。
- 设备 `/tmp` 条目数 20（收尾读回；无本单残留）。

## 5 未证实 / 未上机 / 边界

- **未证实（相机开路径）**：`camera-v1.json {"webcams":true}` 已被 `droidloom-devices` 采信（日志从无 camera 行变为 `camera access was not granted`），但 Camera portal 的权限对话框后端（`org.freedesktop.impl.portal.Access`=phosh-shell/`mobi.phosh.Shell.Portal`）在 `phosh 0.59.0-1+b1` + `xdg-desktop-portal 1.22.1+ds-1` 下返回 `UnknownMethod: Method AccessDialog is not implemented`，`AccessCamera` 失败 ⇒ 相机数 0→0。实际取流（`AccessCamera` / `OpenPipeWireRemote`）**未上机/未证实**；首次授权仍需 UI 交互。未改 portal 配置、未预置 PermissionStore（属范围外变更，待裁决）。
- **未证实（传感器）**：`No Sensors on the device` / `devInitCheck : -19` 同升级前，根因（HAL/适配器/运行态）本轮未查，维持「与本代升级无关、未证实」。
- **未证实（音频音量档差异）**：默认 5/15 下 74 A 臂 rms 172–208 < 300，满档 15/15 下 1818.55 过判据；默认档衰减主因是 cell STREAM_MUSIC 经 droidloom-audio 镜像到宿主 sink（5/15→0.33、15/15→1.00，已实证）；是否另有 74 相对 67 的幅度差异（67 期默认档 970/2416）**未证实**，本窗不对 67→74 做回归结论。
- **未做**：未取到本轮 cell `AudioTrack: stop … frames delivered` 干净读数（`logcat -t` 窗口只截到 `stop(6): called with 0 frames delivered` 一行；以 broker node state + Playback 日志 + PCM 为准）；未测 3.5 mm/USB 音频臂；未跑长稳；未改 `droidloom/audio` 判据脚本与 `droidloom/camera` 桩（retire 归 T110）。
- **零外发 / 零 commit/push / 零子代理 / 零外网依赖**。

## 6 证据清单（`droidloom/reports/artifacts/droidloom-74-userland-20261228/`）

| 路径 | 内容 |
|---|---|
| `logs/01-recon.txt` | 现态：release=74、failed=0、cell ready、进程属主 `xuqianhui1001`、config 目录空、camera=0、sensors、portal 包/进程、音频 sink/source 节点 |
| `logs/02-recon2.txt` | 相机配置路径字符串、portal `.portal`/`portals.conf`、portal 总线名与 Camera introspection、IsCameraPresent=true、视频源 2、audio sink/source 细节 |
| `logs/03-recon3.txt`、`logs/04-recon4.txt` | droidloomctl/droidloom-devices help、dbus-send IsCameraPresent=true、ppid 1803=as-client、audio-share-client 常驻 |
| `logs/05-audio-probe.txt`、`logs/06-probe-b0.txt`、`B0-probe.raw.gz` | 屏态（Off）+ Android Awake + media 列表；首探 B0 污染读数 rms=174.97 peak=15162 |
| `logs/10-camera-write.txt` | camera-v1.json 基线 absent、put 回显、读回 sha/owner/mode |
| `logs/11-camera-on-restart.txt` | 开配置后真重启 cell（双绿 5 s、adb_gone=yes）+ 相机 0 + droidloom-devices `camera access was not granted` + portal 读数 |
| `logs/13-access-backend.txt` … `logs/16-access-who.txt` | phosh-portals.conf access 路由、`mobi.phosh.Shell.Portal`/`:1.23` 属主、dbus-monitor 实抓 `AccessDialog` 调用与 `UnknownMethod` 回复、PermissionStore 无 camera 条目 |
| `logs/17-camera-rollback.txt` | rm 配置+读回 absent、回滚后真重启 cell（双绿 10 s）、camera 0、failed=0 |
| `logs/20-audio-test.txt`、`logs/21-audio-analysis.txt` | selftest 8/8；组 1 B3/A3/B4 采集与判据（rms/paired/每秒/pwdump node state） |
| `logs/22-audio-why.txt` | media 170/11 元数据、cell stream 音量 5/15、sink 0.36、broker `Playback … generation ee87edddd9a13de4`、host-output bus 读数 |
| `logs/23-audio-test2.txt`、`logs/24-audio-analysis2.txt` | 组 2（`cmd --set 15` 未生效）B5/A4/B6 与判据 |
| `logs/25-audio-test3.txt`、`logs/26-audio-analysis3.txt` | 组 3（KEYCODE 音量 5→15→5，sink 0.36→1.00→0.33）B7/A5/B8 与判据（A5 PASS 1818.55 / 16.17×） |
| `logs/30-finalize.txt` | 收尾快照（sensors/failed/相机/音频/音量/portal/屏态/10 件）+ teardown PASS + 清临时件读回 + post-cleanup 读数 |
| `restore/screen-teardown-droidloom-74-userland.txt` | 屏态收尾读回：`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`、`verdict=PASS` |
| `raw/*.raw.gz`、`raw/pwdump-*.json`、`raw/SHA256SUMS.txt` | 9 臂 PCM 原始件（解压 sha 与判据日志逐项一致）+ 9 次 `pw-dump` 快照 + manifest |
| `camera-v1.json` | 写入内容 `{"webcams":true}`（sha `32e4a7ce…`） |
| `device-scripts/` | 全部设备侧 POSIX sh 与宿主驱动脚本（可复跑） |

## 7 复现命令（节选）

```sh
# 相机开路径（整窗持 device-lock；put 走 device-ctl）
bash droidloom/reports/artifacts/droidloom-74-userland-20261228/device-scripts/drive-camera-on.sh
# 回滚 + 读回基线
bash droidloom/reports/artifacts/droidloom-74-userland-20261228/device-scripts/drive-camera-rollback.sh
# 音频三组（默认档 B3-A3-B4 / 复测 B5-A4-B6 / 满档 B7-A5-B8）+ 宿主分析
bash droidloom/reports/artifacts/droidloom-74-userland-20261228/device-scripts/drive-audio.sh
bash droidloom/reports/artifacts/droidloom-74-userland-20261228/device-scripts/analyze-audio.sh
bash droidloom/reports/artifacts/droidloom-74-userland-20261228/device-scripts/drive-audio2.sh
bash droidloom/reports/artifacts/droidloom-74-userland-20261228/device-scripts/analyze-audio2.sh
bash droidloom/reports/artifacts/droidloom-74-userland-20261228/device-scripts/drive-audio3.sh
bash droidloom/reports/artifacts/droidloom-74-userland-20261228/device-scripts/analyze-audio3.sh
# 收尾快照 + 屏态 teardown + 清临时件
bash droidloom/reports/artifacts/droidloom-74-userland-20261228/device-scripts/drive-finalize.sh
```
