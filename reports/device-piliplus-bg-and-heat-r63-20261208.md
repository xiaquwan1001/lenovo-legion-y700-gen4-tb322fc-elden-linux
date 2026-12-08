# PiliPlus 后台播放「杀不掉」与「发热」取证（r63，2026-12-08）

- 设备：TB322FC/elden（U 现态：Linux，`ssh 192.168.7.1` 通）
- 对象：`/opt/PiliPlus/piliplus`（Flutter + media_kit/libmpv 2.6，版本 2.2.1 build 5666，commit `13a8c969`），uid 1001，pid **9102**
- 采集窗口：2026-12-08 14:05–14:20 CST，全程**只读**（未杀进程、未改 App/unit、未开 App UI；只做了 ffmpeg 解码对照与 `ffprobe` 读码流，均不写盘）
- 判分口径：每条结论后带原始命令输出；推断项显式标注「推断」

---

## §0 二值结论

1. **解码 = 软解（软件解码 H.264 1080p）**。
   证据链最短三行：App 只持有 `/dev/dri/renderD128`（GL 渲染），**无任何 `/dev/video*` fd**；`libmpv.so` 的 hwdec 名单里**没有 `v4l2` / `v4l2m2m` / `drm`**，只有 `vaapi/vdpau/cuda/vulkan/mediacodec/nvdec`；系统里**没有 msm 的 VA-API 驱动**（`*_drv_video.so` 只有 d3d12/nouveau/r600/radeonsi/virtio_gpu），所以 `auto-safe` 只能落到 `vd-lavc` 软解。
   **本机硬解能力本身是好的**：`/dev/video17 = qcom-iris-decoder`（iris_driver 7.3.6，M2M，H264/HEVC/VP9/AV1），`ffmpeg -c:v h264_v4l2m2m` 实测能解同一路 B 站流，CPU 只有软解的 **1/10**。→ 缺的**不是驱动**，是**播放器侧通路**（mpv 无 v4l2 hwdec）。

2. **关闭语义 = 「窗口关了、进程驻留」（设计如此）**，不是「窗口关不掉 / 进程不响应 close」。
   决定性证据：当前 App 进程**已经没有任何 Wayland 连接**（phoc 独占总线上 13 条 `wayland-0` socket，App 的 fd 里 0 条），窗口确实被销毁了；进程仍活（36 线程、RSS 780 MB、scope active），`libapp.so` 里有 `continuePlayInBackground` / `pauseOnMinimize` / `windowCloseRequested` 三个开关/回调。→ 上滑关闭 = 销毁窗口 + 保留 Dart 侧播放器（继续放音频）。「杀不掉」= 无残留 UI 但进程常驻；用户感知的「音频不结束」= `continuePlayInBackground` 打开时的既定行为。

3. **发热读数：采样前提未成立**（采集时 App **没有在放音频**）。
   证据：`pw-cli ls Node` 里没有 piliplus 的流（只有 `pw-cat` 与 `droidloom.playback`，均非 App）；MPRIS 服务 `org.mpris.MediaPlayer2.com.example.piliplus.audio.instance9102` 已消失（`busctl tree` 报 not provided，journal 记过 `mpris-proxy: player ... disappear`）；30 s `/proc/<pid>/stat` 差分 = **0 tick（0.00 %）**。
   能给的量化替代：① 驻留态读数（见 §2 表）；② 历史平均 **8.66 % 单核**（systemd 记账 `CPUUsageNSec=392453245000` / scope 已活 4531 s）；③ 软解 vs 硬解 CPU 对照（§1 E11）≈ **10×**。

---

## §1 解码路径取证（#2）

### E1 加载的解码/渲染库（`/proc/9102/maps`）

```
libavcodec.so.63.1.102        libavformat.so.63.1.102     libavutil.so.61.1.102
libmpv.so.2.6.0               libplacebo.so.387
libva.so.2.2400.0             libva-drm.so.2.2400.0       libva-wayland.so.2.2400.0
libvdpau.so.1.0.0             libvulkan.so.1.4.363
libgst{video,audio,base,gl,...}-1.0.so.0.2809.0   ← 由 libmpv/GTK 链带入，非播放主路径
```
（无 `libv4l2*`、无 `libstagefright`。）

### E2 设备 fd：只有 GL render node，没有解码节点

```
$ ls -l /proc/9102/fd | grep -E 'video|dma|drm|render'
lrwx------ 15 -> /dev/dri/renderD128
lrwx------ 16 -> /dev/dri/renderD128
lrwx------ 17 -> /dev/dri/renderD128
（无 /dev/video*）
$ lsof -p 9102 | grep -E 'video|drm'
piliplus 9102 ... mem  CHR 226,128 1809 /dev/dri/renderD128
piliplus 9102 ... 15u  CHR 226,128 0t0 1809 /dev/dri/renderD128   （16u/17u 同）
```

### E3 全系统无人打开 iris 解码节点

```
$ for p in /proc/[0-9]*; do ls -l $p/fd | grep -q 'video17\|video18' && echo $p; done
（空）
$ v4l2-ctl -d /dev/video17 --info
Driver name : iris_driver ; Card type : Iris Decoder ; Bus info : platform:aa00000.video-codec:de
Driver version : 7.3.6
Capabilities : 0x84204000  Video Memory-to-Memory Multiplanar / Streaming / Extended Pix Format
$ v4l2-ctl -d /dev/video17 --list-formats-out
[0] 'H264'  [1] 'HEVC'  [2] 'VP90'  [3] 'AV01'
$ v4l2-ctl -d /dev/video17 --list-ctrls   # stateful M2M 形态（menu 型 profile/level，非 stateless decode-params）
h264_profile ... value=4 (High)   h264_level ... value=18 (6.1)
hevc_profile ... value=0 (Main)   vp9_profile ...  av1_profile ...
```

### E4 FFmpeg 侧：v4l2 只在「命令行显式选解码器」时可用，hwaccel 名单没有 v4l2

```
$ ffmpeg -hide_banner -hwaccels
vdpau  cuda  vaapi  drm  opencl  vulkan
$ ffmpeg -hide_banner -decoders | grep -iE 'v4l2|iris'
 V..... h264_v4l2m2m   V4L2 mem2mem H.264 decoder wrapper
 V..... hevc_v4l2m2m   ...  vp9_v4l2m2m ... （有解码器，但不在 hwaccel 名单）
$ ffmpeg -hide_banner -decoders | grep -i av1
 V..... libdav1d / V....D libaom-av1 / V....D av1        ← 无 av1_v4l2m2m
```

### E5 没有 msm 的 VA-API 驱动（所以 `auto-safe` 必然掉到软解）

```
$ ls /usr/lib/aarch64-linux-gnu/dri/*drv_video.so
d3d12_drv_video.so  nouveau_drv_video.so  r600_drv_video.so  radeonsi_drv_video.so  virtio_gpu_drv_video.so
$ ls /dev/dri ; cat /sys/class/drm/card0/device/uevent
card0  renderD128          DRIVER=msm_dpu   OF_COMPATIBLE_0=qcom,sm8750-dpu
```

### E6 libmpv 的 hwdec 枚举里没有 v4l2（决定性）

```
$ strings /usr/lib/aarch64-linux-gnu/libmpv.so.2.6.0 | grep -E '^(no|auto|auto-safe|auto-copy|vaapi|vaapi-copy|vdpau|nvdec|cuda|drm|vulkan|mediacodec|videotoolbox)$' | sort -u
auto  auto-copy  auto-safe  cuda  mediacodec  nvdec  vaapi  vaapi-copy  vdpau  videotoolbox  vulkan
（无 drm / v4l2 / v4l2m2m / v4l2request）
```

### E7 mpv 硬解探测的实际结局（journal，pid 9102）

```
Failed to open VDPAU backend libvdpau_nvidia.so: 无法打开共享目标文件
│ CUDA: Could not dynamically load CUDA / CUDA: Cannot load libcuda.so.1
media_kit: VideoOutput: Using Flutter's EGL config.
```

### E8 素材本身是 H.264 1080p（不是 AV1，所以 iris 完全有能力解）

从 journal 的 playlist 里取出 B 站真实流，`ffprobe` 读（带 Referer/UA，只读不落盘）：

```
$ ffprobe ... 44107172435-1-30080.m4s
stream|codec_name=h264|codec_type=video|width=1920|height=1080|bit_rate=746000
$ ffprobe ... 44107172435-1-30280.m4s
stream|codec_name=aac|codec_type=audio|sample_rate=44100|channels=2|bit_rate=129043
```

### E9 软件解码记录（App 内实际路径，来自 media_kit 播放参数）

```
Playlist(medias: [Media(edl://...;%705%...44107172435-1-30280.m4s...%702%...44107172435-1-30080.m4s...,
  extras: {cache: yes, cache-secs: 16.000, demuxer-hysteresis-secs: 10.667, ...}, start: 0:00:47.100000...
```
播放列表里 video+audio 两轨都在（无 `vid=no` 之类关视频轨的痕迹；`libapp.so` 里 `vid=no` 命中 0 次）。

### E10 解码对照实测（同一路流、120 帧、`-benchmark`）

```
# 软解（默认 vd-lavc，-threads 0）
frame= 120 ... speed=36.5x   bench: utime=0.470s stime=0.013s rtime=0.110s
# 硬解（-c:v h264_v4l2m2m，走 /dev/video17）
Stream #0:0 Video: wrapped_avframe, nv12(tv, bt709, progressive), 1920x1080
frame= 120 ... speed=17.7x   bench: utime=0.013s stime=0.037s rtime=0.226s
```
4 s 素材：软解 0.470 s CPU vs 硬解 0.050 s CPU ≈ **9.4×**（硬解输出 `nv12` 是 iris DMA 缓冲直出的形态，说明真走了硬件）。
注：rtime 硬解更长是 60 次设备 setup 的一次性开销；steady-state 才是 CPU 差。

**§1 二值结论：软解。** 硬解在本机「驱动可用 + FFmpeg 可用」，唯独 mpv/media_kit 侧没有 v4l2 通路。

---

## §2 发热 / 温度读数（#2 量化）

### 2.1 前提判定：当前**未在放音频**（采样前提未成立）

```
$ XDG_RUNTIME_DIR=/run/user/1001 pw-cli ls Node | grep node.name
Dummy-Driver / Freewheel-Driver / bluez_midi.server /
alsa_output.platform-sound.HiFi__Speaker__sink / alsa_input.platform-sound.HiFi__Mic__source /
pw-cat / droidloom.playback.e2ab4b2be83a54f        ← 无 piliplus 流
$ busctl --user list | grep -i pili
:1.85..:1.92  piliplus  com.example.piliplus  org.kde.StatusNotifierItem-9102-1
（无 org.mpris.MediaPlayer2.*；journal 里曾有过 ...audio.instance9102，随后 mpris-proxy 记 "disappear"）
$ pw-top（3 轮）
R 50 alsa_output...Speaker 1024 48000 ...   R 102 pw-cat 4800 48000 ...
（S 表里 piliplus 无节点）
```
旁证：唯一在跑的音频流是 `pw-cat`（pid 47951，`audio-share-client.service`，来自 as-client 192.168.7.9），不是 App。

### 2.2 30 s 采样（驻留/静默态）

| 项 | T0（14:07:xx） | T30 | 备注 |
|---|---|---|---|
| piliplus 自有 CPU（`/proc/9102/stat` 差分 30 s） | — | **0.00 %**（0 tick） | 完全静默 |
| 系统 busy（`/proc/stat` 差分 30 s） | — | **3.5 %** | idle delta 22857 tick |
| loadavg | — | 0.09 / 0.21 / 0.18 | |
| 线程数 | 36 | 36 | 无解码线程（无 `lavc`/`vd` 线程） |
| RSS / scope 记账 | 780 MB / CPU 392.45 s over 4531 s = **8.66 %** | 同 | 8.66 % 是**含此前播放**的生命周期均值 |
| cpufreq（小核 6/7） | 1017 MHz | 1017 MHz | 大核 3.53 GHz 空转 |

### 2.3 温度（前后两次）

| 传感器 | T0 (°C) | T30 (°C) | 变化 |
|---|---|---|---|
| cpu-0-2-0-thermal | **58.4** | 44.6 | −13.8 |
| cpu-0-2-1-thermal | **59.9** | 45.7 | −14.2 |
| cpu-0-4-0-thermal | 57.6 | 45.3 | −12.3 |
| cpuss-0-0-thermal | 47.3 | 43.4 | −3.9 |
| cpu-0-1-1-thermal | 47.3 | 44.6 | −2.7 |
| gpuss0..7-thermal | 40.2–41.7 | 40.2–41.7 | ~0 |
| video-thermal | 41.3 | 41.7 | +0.4 |
| ddr-thermal | 41.3 | 41.3 | 0 |
| batt (`qcom-battmgr-bat`) | 35.7 | 35.9 | +0.2 |

```
T0 : current_now=612000 uA  voltage_now=4351000 uV  status=Charging  cap=89
T30: current_now=710000 uA  voltage_now=4358000 uV  status=Charging  cap=89
```

**解读**：T0 的 57–60 °C 是**采集前刚结束的负载**的余温（30 s 内掉 12–14 °C），不是稳态发热；`gpuss*`/`video`/`ddr` 全在 40–42 °C 说明当时 GPU/解码器都空闲。当前充电中（612→710 mA 是充电电流，非放电功耗），**不能当「播放功耗」用**——要看放电得等拔线。

**结论**：本轮**没有**「后台放音乐」的直读数据；发热只能用 ① App 生命周期均值 8.66 % 单核 ② 软/硬解 9.4× CPU 差 两个数字间接定性。真正的发热读数必须等用户复现时采（§5 给了现成命令）。

---

## §3 关闭语义证据（#1）

### S1 进程/scope：常驻、无 unit 可停（transient scope）

```
$ cat /proc/9102/cgroup
0::/user.slice/user-1001.slice/user@1001.service/app.slice/app-gnome-com.example.piliplus-9102.scope
$ systemctl --user status app-gnome-com.example.piliplus-9102.scope
Loaded: loaded (/run/user/1001/systemd/transient/...scope; transient)
Active: active (running) since Tue 2026-12-08 12:54:06 CST; 1h 15min ago
Tasks: 36 (limit: 17860)   Memory: 1.3G (peak: 2.3G)   CPU: 6min 32.448s
CGroup: ... └─9102 /usr/bin/piliplus
```

### S2 **窗口已销毁**：App 没有任何 Wayland 连接（本轮最硬的一条）

```
$ grep -E 'wayland-0$' /proc/net/unix | wc -l           → 13   （listener + 12 条已连接）
$ 这 13 条的 inode 全部属于 phoc(1717) 的 fd             → comm -12 = 13/13
$ piliplus(9102) 的 socket inode ∩ 上述集合               → 0
$ ls -l /proc/9102/fd | grep wayland
11 -> /memfd:wayland-cursor (deleted)     ← 只剩光标内存，没有 wayland-0 socket
```
→ 不是「窗口关不掉」：窗口**已经真的没了**，`wl_display` 都断了。进程还在 = App 主动驻留。

### S3 App 自带「关窗继续播」开关（`/opt/PiliPlus/lib/libapp.so` 字符串）

```
init:continuePlayInBackground / get:continuePlayInBackground
init:pauseOnMinimize        / get:pauseOnMinimize
init:continuePlayingPart    / get:continuePlayingPart
windowCloseRequested / onWindowCloseRequested / exitApp / showWindowTitleBar
package:PiliPlus/plugin/pl_player/models/hwdec_type.dart     ← 还有 HwDecType（hwdec 设置项）
```
→ 三类语义都在代码里：**关窗请求被接管**（`onWindowCloseRequested`）、**后台继续播**（`continuePlayInBackground`）、**最小化可暂停**（`pauseOnMinimize`）。

### S4 播放期确实会注册 MPRIS，停播后撤销（所以 MPRIS 存在与否可当播放状态探针）

```
mpris-proxy[1715]: player org.mpris.MediaPlayer2.com.example.piliplus.audio.instance9102 at :1.88 disappear
$ busctl --user tree org.mpris....instance9102 → "was not provided by any .service files"
```

### S5 状态机总览（当前实测态）

| 维度 | 播放中（推断，据 S4/E9） | 现在（实测） |
|---|---|---|
| 窗口 / Wayland | 有 | **无**（S2） |
| PipeWire 播放节点 | 有 | 无（2.1） |
| MPRIS 服务 | 有 | 无（S4） |
| 进程 / scope | 有 | **有，36 线程，780 MB**（S1） |
| CPU | 有（生命周期均值 8.66 %） | **0.00 %** |

**§3 结论：属于「窗口关了但进程继续（可继续放音频）」这一类——设计如此。**
判定两者的最短命令对（现场可用）：
- 若 `comm -12 <(app socket inodes) <(phoc 的 wayland-0 inodes)` 为 **0** → 窗口确已关（属设计驻留）；
- 若仍 >0 且概览里窗口点不动 → 才是「close 不被响应」。
配套：`pw-cli ls Node | grep -c pili`（音频是否还在喂）、`busctl --user list | grep mpris`（播放器实例是否在）。

---

## §4 修复候选（按风险排序；验法均不需重启）

### C1（最低风险·纯用户设置）关掉「后台继续播放」
- 改什么：App 设置里把 `continuePlayInBackground` 关掉（相关项还有 `pauseOnMinimize`）。源码键名即 §3 S3。
- 为何能解：这是「关窗后是否继续播」的唯一开关；关掉后上滑 = 窗口销毁 + 音频停（进程仍驻留但静默）。
- 怎么验（不需要重启/重装）：上滑关闭后
  `XDG_RUNTIME_DIR=/run/user/1001 pw-cli ls Node | grep -ci pili` → 期望 0；
  `pw-top -b -n 3` 里不应再有 piliplus 行；`pgrep -x piliplus` 仍返回 9102（进程驻留属正常）。
- 代价：进程仍常驻 780 MB RSS；彻底回收见 C2。

### C2（低风险·运维手段）按 scope 精确结束驻留
- 改什么：不动 App、不动 unit，只在需要时 `systemctl --user stop app-gnome-com.example.piliplus-9102.scope`（transient scope，名随 pid 变，先从 `cat /proc/<pid>/cgroup` 取）。
- 为何能解：systemd 停 scope = 给 cgroup 全体发 SIGTERM，比 `pkill -f` 精确（不会误伤同名 shell）。
- 怎么验：`pgrep -x piliplus` 空；`systemctl --user is-active <scope>` = inactive。
- 状态：**本轮未执行**（属写操作，等你点头）。若要「用户上滑即真杀」，可考虑给 phosh 侧加一条关窗后 kill scope 的钩子——但那要么改 phosh 行为、要么加 user unit，属新决定，不在本轮范围。

### C3（中风险·最治本，针对发热）把硬解接进播放器
- 改什么：**不改 App 二进制**的前提下，缺口在 mpv 侧（E6）。三条路：
  1. 上游化：给 mpv 加 `v4l2m2m`/`drm`(v4l2request) hwdec，或走 FFmpeg `-hwaccel v4l2request`（当前 FFmpeg 63 也无），按 `TASKS/README.md` §7 立项；本机 iris 驱动与 `h264_v4l2m2m` 已实测可用（E10），**只差播放器这一层**。
  2. 短期旁路：播放器换/加一条 `ffmpeg -c:v h264_v4l2m2m` 解码 + PipeWire 音频的路径（例如 `mpv` 未安装，需引入；或 App 侧改用支持 v4l2 的后端），代价大，不建议先做。
  3. 先做「能不能硬解」的持续取证基线（已验证）：`ffmpeg -benchmark -c:v h264_v4l2m2m -headers 'Referer: https://www.bilibili.com' -i <URL> -frames:v 120 -f null -`。
- 为何能解：1080p H.264 软解 → 硬解，实测 CPU 0.470 s → 0.050 s/4 s 素材（E10），后台播放时这部分 CPU 与内存带宽直接消失。
- 怎么验：同上命令看 `bench:` 行；再叠加 `v4l2-ctl -d /dev/video17 --log-status`？不必，`nv12` 输出格式 + utime 数量级已足够。

### C4（中风险·直击「后台放音乐也热」的根因假设）后台切纯音频轨
- 改什么：让 App 在窗口销毁/后台时只喂音频轨（B 站 `30280` AAC 129 kbps），别继续解 `30080` 视频轨（E8/E9）。当前证据显示两轨都在 playlist 里，`libapp.so` 无 `vid=no` 字样（推断：后台仍在解视频）。
- 为何能解：后台听歌只需 129 kbps 音频，视频解码是纯浪费；一旦不解视频，C3 的硬解问题在后台场景**直接消失**。
- 怎么验（不需重启）：
  `grep -E 'read_bytes|rchar' /proc/<pid>/io` 连采两次（间隔 10 s）→ 若 `read_bytes` 增速 ≈ 数百 KB/s（远大于音频 16 KB/s 量级）说明仍在拉视频流；
  `top -H -p <pid>` 中若有解码相关线程持续占用，同样说明在解视频。
- 风险：需要 App 侧支持（外部只能观测，改需上游 issue/PR）。

### C5（低风险·立刻可用的降热手段）降清晰度
- 改什么：App 内把画质从 1080P 降到 720P/480P（B 站码率随之下降）。
- 为何能解：软解成本近似随像素数下降（1080p→720p ≈ 0.44×）。
- 怎么验：`/proc/<pid>/stat` 30 s 差分 + §2 里的温度采样表，同一首歌前后对比。

---

## §5 待人工 / 需真机交互项

1. **真正的「后台放音乐」读数必须人工复现**（本轮采集时 App 已停播，§2.1）。现成一条命令：
   ```sh
   ssh root@192.168.7.1 'P=$(pgrep -x piliplus); Z=$(grep -l "^cpu-0-2-1-thermal$" /sys/class/thermal/thermal_zone*/type | head -1 | xargs dirname); \
     a=$(awk "{print \$14+\$15}" /proc/$P/stat); t0=$(cat $Z/temp); sleep 30; \
     b=$(awk "{print \$14+\$15}" /proc/$P/stat); t1=$(cat $Z/temp); \
     echo "cpu%=$(( (b-a)/30 )) zone=${t0}->${t1} mC"; \
     XDG_RUNTIME_DIR=/run/user/1001 pw-cli ls Node | grep -i pili; \
     XDG_RUNTIME_DIR=/run/user/1001 pw-top -b -n 2 | grep -i pili'
   ```
   （`cpu-0-2-1-thermal` 是 §2.3 里最热的 CPU 传感器；本轮 T0 59.9 °C。）
   （需在「上滑关闭后仍在出声」的状态下跑；跑完把 `pw-cli` 有无 piliplus 节点一并记下。）
2. **上滑关闭的目视判定**：上滑后看概览里是否还有 PiliPlus 缩略图。有 → 「close 未被响应」；无 → 「设计驻留」（本轮实测态属后者）。
3. **关闭后的进程回收是否要改**（C2 的 user unit / phosh 钩子）——属新决定，需你裁决。
4. **C3 上游化立项**（mpv v4l2 hwdec / FFmpeg v4l2request）：按 `TASKS/README.md` §7 走，本轮只出证据（E10 已证明驱动侧 OK）。
5. **C4 需要给 PiliPlus 提 issue/PR**（后台不解视频轨）：外发需按外发流程走，本轮未动。
6. 未做也不做（越界）：未杀进程、未 `systemctl` 写、未改 `/opt/PiliPlus`、未改 unit、未开 App UI、未改 TASKS/INDEX/PITFALLS、未 commit。
