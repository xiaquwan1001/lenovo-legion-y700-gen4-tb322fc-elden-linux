# Droidloom 74：PipeWire 相机枚举、前后摄与拍照（2026-12-28）

**测试应用适配窗口变化后，12/12 次 Camera2 预览和 JPEG 解码通过，前后摄各 6 次。** 最后 4 次还核对了实际取流节点，4/4 与 Android 请求的朝向一致。实际帧率、画质、预览旋转和整机冷启动未证实。

## 同一授权下的枚举对照

[隔离窗口 2–4](../../phosh/reports/artifacts/portal-camera-e2e-20261228/isolated-table.txt)都打开 Webcams，使用相同的授权策略，抓到 `AccessCamera` 的 Response=0 和同一请求者的 `OpenPipeWireRemote`。各版本间重启 Android 容器；不能拿下文关闭开关后得到的 0 台作原版对照。

| broker | Android 相机数 | `dumpsys media.camera` 的 Facing |
|---|---:|---|
| 0.1.0-74 原版 | 0 | — |
| 仅 0001（缺省帧率） | 2 | Front / Front |
| 0001 + 0002（补读节点位置） | 2 | Back / Front |

[宿主格式复查](artifacts/camera-capture-20261228/pw-dump-counts.txt)：后摄 192、前摄 172，**364/364 有尺寸，0/364 有 framerate**；均为 raw，像素格式 RGBA、RGBx、BGRA 或 BGRx，无 modifier。上游 [parse_format()](https://github.com/denialwm/droidloom/blob/268b2283bc575a732fab3a76ed8c04ce3167b0fd/runtime/droidloom-devices/src/webcam/pipewire.c#L166-L180) 因此全部跳过。仅补速率时，Android 显示的 Front / Front 不等于 broker 直接把未知朝向设为 Front：[facing()](https://github.com/denialwm/droidloom/blob/268b2283bc575a732fab3a76ed8c04ce3167b0fd/runtime/droidloom-devices/src/webcam.rs#L284-L290) 对缺失值返回 External。

## 预览和拍照（TB322FC，Android API 37）

[测试应用](../camera/scripts/capture/Check.java) 按 Camera2 `LENS_FACING` 选相机，不按枚举顺序选。每次重新打开，向 TextureView 连续预览，收到 10 次时间戳递增的纹理更新后发出一次 `TEMPLATE_STILL_CAPTURE`。仅当 ImageReader 的 JPEG 能完整解码成 640×480 Bitmap 才计入。图像只在设备内存中处理，不存相册、不截屏、不回传。宿主面板熄灭，未做肉眼画质验证。

| UTC | 预览更新数（后、前、后、前） | JPEG | 宿主链路 |
|---|---|---:|---|
| [15:06](artifacts/camera-capture-20261228/camera2.txt) | 16、15、16、15 | 4/4 | 未采样 |
| [15:13](artifacts/camera-capture-20261228/camera2-repeat.txt) | 15、15、15、15 | 4/4 | 未采样 |
| [15:15](artifacts/camera-capture-20261228/camera2-links.txt) | 15、15、15、15 | 4/4 | Back、Front、Back、Front |

[设备脚本](../camera/scripts/capture/device.sh)最后一轮在取流期间按 PipeWire 活跃 Link 的 input/output node ID 查到 `libcamera → droidloom-camera`，逐次对照源的 `api.libcamera.location`。这也排除了旧枚举桩提供画面的解释：桩服务虽在，74 选择 braun 所查的[服务文件](https://github.com/denialwm/droidloom/blob/268b2283bc575a732fab3a76ed8c04ce3167b0fd/runtime/droidloom-devices/src/webcam.rs#L80-L87)不存在。三轮前后 broker PID 均为 3154740、哈希相同；每轮临时 APK 均已卸载，检查 Android Home、相机客户端 0、DPMS Off 和暂存目录清理。

[首次试跑](artifacts/camera-capture-20261228/first-window.txt)后摄 3 次预览更新时窗口配置变化，Activity 被重建、触发 paused，没有取到 JPEG。此轮不计入上表。仅在[测试应用清单](../camera/scripts/capture/AndroidManifest.xml)中接收尺寸、方向等配置变化，不屏蔽真正的暂停。此后连续三轮未再中断。

复跑需 JDK、Android SDK 35、build-tools 35.0.0、zip 和 openssl；SDK 可用 `ANDROID_HOME` 指定。[QEMU 输入](artifacts/camera-capture-20261228/qemu-input.txt)为 vk213 对照内核和 slim initramfs，[J1–J4](artifacts/camera-capture-20261228/qemu-serial-assert.txt)只验证引导；实体机仍是 vk212，Camera2、桌面授权和源节点匹配需上机。运行前确认允许使用两路相机、兼容版已启用、Android 在 Home 且无相机客户端、宿主面板 Off。上机入口持锁，仅临时安装并授予测试包 CAMERA；不改桌面授权，不重启容器。

```sh
droidloom/camera/scripts/capture/run.sh  # 默认只在主机构建并验签
qmp=$(mktemp -d "$PWD/device/out/webcam-qmp.XXXXXXXX")
bash device/scripts/qemu-full-chain-smoke.sh --menu-qmp --arm positive \
  --artifacts "$qmp" "$IMAGE" "$INITRD" &&
QEMU_ASSERT="$qmp/serial-assert.txt" droidloom/camera/scripts/capture/run.sh --device
```

## 当前用户的开关与撤销

**3/3 次带相机启动：Android 2 台、Back/Front 各 1、宿主授权弹框 0。** 撤销后 0 台，重新启用再独立重启 Droidloom 后仍为 2。平板最终保留启用；[最后读回](artifacts/camera-rate-20261228/final/baseline.txt)与[全过程](artifacts/camera-rate-20261228/deploy-table.txt)可核对。

在主机仓库根目录运行[命令行入口](../scripts/droidloom-camera.sh)。平时无需再跑；变更前保存工作、关闭相机客户端、让 Android 返回 Droidloom Home。启停会重启整个 Android 容器，并按设备夹具规则熄屏。已有同状态时不重启。设备有其他使用者时不等锁、不抢占。

```sh
droidloom/scripts/droidloom-camera.sh status          # 查当前用户、授权、实际 broker 和相机数
droidloom/scripts/droidloom-camera.sh disable         # 撤销本工具的用户文件，恢复原版
droidloom/scripts/droidloom-camera.sh enable          # 重新启用；无需每次启动都运行
droidloom/scripts/droidloom-camera.sh verify-restart  # 可选：不重写用户文件，重启并核对
```

- **权限边界**：当前桌面已有 `devices/camera`、空应用 ID 的 `yes`。它不是 Droidloom 专属；本工具不会为其他用户或新机器自动写入共享授权。没有匹配授权时拒绝启用。`disable` 只撤销 Droidloom 接入，不撤销其他桌面程序共用的条目。Android 内应用仍遵守自身相机权限。
- **用户文件**：`~/.config/droidloom/camera-v1.json` 内容为 `{"webcams":true}`；`~/.config/systemd/user/droidloom-devices.service.d/70-elden-camera.conf` 仅改用户服务 ExecStart；`~/.local/elden-camera-74/{run,broker}` 为启动器和兼容版。首次操作前均不存在，见[基线](artifacts/camera-rate-20261228/preflight/baseline.txt)。系统 `/usr/bin/droidloom-devices` SHA-256 始终为 `8030d9aa…`，授权库为 `726bed23…`。
- **升级**：只适用本机 74。启动器发现系统或本地 broker 哈希变化就执行系统原件，不会把旧 broker 强加给新版；开关文件仍会保留。升级前建议先 `disable`，再用新版独立验证。此回退分支未在升级后的真机上验证。
- **异常**：[设备脚本](../scripts/droidloom-camera-device.sh)在切换前记录基线，文件冲突拒绝覆盖；变更后若检查失败会尝试恢复原状态，核对文件与枚举。未能确认回滚时主机保留并打印本次独占暂存目录；不要删除该目录或盲目重试。实测为主动撤销后重装，未注入断电故障。

### 启用与撤销读回

| 步骤 | 运行 broker PID | Android 相机数 | 读回 |
|---|---:|---:|---|
| 初始 → 启用 | 3115690 → 3139187 | 0 → 2 | 重复 enable 不重启 |
| 撤销 | 3139187 → 3144048 | 2 → 0 | 4 个文件消失、系统原件运行；重复 disable 不重启 |
| 再部署 | 3144048 → 3151186 | 0 → 2 | Back、Front |
| 单独重启 | 3151186 → 3154740 | 2 → 2 | `files_unchanged=yes`，14:43:09 UTC 再查同 PID、NRestarts=0 |

每次启用及单独重启，在真实会话总线上限时统计 18 秒方法头；只接受一次 AccessCamera、同一发送者一次 OpenPipeWireRemote、零 AccessDialog，校验两台公开相机及方向并过滤启动期错误。成功样本均为 `portal_errors=0`。[门户原理及临时隔离实验](../../phosh/reports/portal-camera-e2e-20261228.md)中另有 Response=0 原始信号。只重启 Droidloom，不重启 Linux。

## 兼容改动与复跑

[上游复查](artifacts/camera-capture-20261228/upstream.txt)：2026-12-28 15:17 UTC，[main](https://github.com/denialwm/droidloom/commit/268b2283bc575a732fab3a76ed8c04ce3167b0fd) 与 74 的 `pipewire.c`、`webcam.rs` 逐字节一致。检查 Droidloom、Phonewave 和 Denial 全时段开放及关闭的 Issue/PR 标题、正文，未见同题。[#119](https://github.com/denialwm/droidloom/issues/119#issuecomment-7918771603) 是 68 引入的宿主相机支持；[#201](https://github.com/denialwm/droidloom/issues/201) 是取流后的转换开销。上游关闭了 PR 功能。2026-12-28 15:21 UTC 发布 [Issue #206](https://github.com/denialwm/droidloom/issues/206)，[回读](../camera/drafts/droidloom-74-optional-rate-20261228/SENT.md)标题、正文均与草稿一致。15:25 UTC 在[同题评论](https://github.com/denialwm/droidloom/issues/206#issuecomment-8155106451)附两枚独立补丁及[固定版本 ZIP](https://gist.github.com/xiaquwan1001/0751d25825fe1ef996780dffeb896086/archive/5b21b7f66e4b69abe5458c6a2b8d00e259dcae17.zip)，均可匿名下载，包内补丁与本地[校验值](artifacts/camera-capture-20261228/attachments.sha256)一致。[跟踪表](../../upstream/versions/upstream-watch.tsv)的 `droidloom-webcam-libcamera` 已登记 #206。

1. **P1** [0001](../camera/patches/droidloom-74-optional-rate-20261228/0001-webcam-allow-missing-raw-framerate.patch)：仅在 raw 模式**缺少**帧率时采用 30/1。不改变显式 0、缺尺寸、modifier 或 MJPEG 的判定。30/1 同时进入 [choose() 排序](https://github.com/denialwm/droidloom/blob/268b2283bc575a732fab3a76ed8c04ce3167b0fd/runtime/droidloom-devices/src/webcam.rs#L257-L281)和[流协商](https://github.com/denialwm/droidloom/blob/268b2283bc575a732fab3a76ed8c04ce3167b0fd/runtime/droidloom-devices/src/webcam/pipewire.c#L594-L612)（0–30 的偏好与上限）。同一格式、尺寸的重复条目按最高速率合并，缺省值可能压过已知低速率；是否单独表示未知速率留给维护者讨论。
2. **P2** [0002](../camera/patches/droidloom-74-optional-rate-20261228/0002-webcam-read-location-from-node-info.patch)：registry 没有 location 时从绑定节点的 info 补读 `api.libcamera.location`，不猜顺序，不覆盖已有值。

用[上游清单](artifacts/droidloom-74-preflight-20261228/packages-74-assets.tsv)中 `droidloom-source-0.1.0-74.tar.gz` 的干净解包根目录作为参数。主机需 PipeWire 开发头、pkg-config、C 编译器；交叉构建另需已缓存的 Rust 1.93.0/aarch64 依赖、交叉 GCC、arm64 sysroot 和 qemu-aarch64。命令不触碰平板：

```sh
droidloom/camera/scripts/webcam-74.sh "$PRISTINE_74"          # 原版、两枚各自单用、组合
droidloom/camera/scripts/webcam-74.sh "$PRISTINE_74" --build  # 另做离线交叉构建、哈希与 QEMU --help
```

[测试代码](../camera/scripts/webcam-74-test.c)直接包含各阶段真实适配器，用 `node_events` 回调检查 4 种 raw 缺速率格式、9 个对照及 location 拷贝和优先级；[结果](artifacts/camera-capture-20261228/spa.txt)为原版和仅 0002 各 0/4，仅 0001 和组合各 4/4。仅 0002 未上机。两枚补丁已在同一个上游基点[分别及顺序 git am](artifacts/camera-capture-20261228/git-am.txt)，[消息检查](artifacts/camera-capture-20261228/style.txt)通过；应用两枚后 `cargo +1.93.0 test --offline --locked -j 3 -p droidloom-devices` [29 通过、4 个上游集成测试默认忽略](artifacts/camera-capture-20261228/cargo-test.txt)。

[独立干净重建](artifacts/camera-capture-20261228/rebuild.txt)与实机版逐字节一致：6,591,784 B、最高 GLIBC_2.39，`4676f1cbc2a8b49daedae102c47833b4765cc4a8d99eacbe54d6991c6b95523e`。本机候选缓存 `device/out/droidloom-camera-74/droidloom-devices` 不入库。不同工具链、构建路径等可能改变产物哈希，不能把未验证的构建直接当作在役版；[负例](artifacts/camera-rate-20261228/static.txt)确认只含 0001 的产物在连接设备前被拒绝。
