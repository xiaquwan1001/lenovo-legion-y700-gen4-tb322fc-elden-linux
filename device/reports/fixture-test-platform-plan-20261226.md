# 夹具测试平台方案：把 Linux 侧人工设备批次转成等效输入 + 机判（2026-12-26）

> 性质：**host-only 方案稿**。本轮未碰设备（无 ssh/adb/fastboot/device-ctl）、未改既有脚本、未 git commit/push。
> 状态口径：**已具备 / 需补件 / 需 HIL / 仅人工残余**。凡是“未上机”的结论都不冒充已验证。
> 目标：用统一的夹具平台（fixture runner）把 `device/reports/human-device-batches-20261226.md` 的 7 个人工批次
> 中**功能/逻辑/可量测部分**下沉为可重复的机械验收；只把真正物理层与主观项留作 HIL 或人工抽检。

## 0. 结论（数字先行）

- **能等效替代的动作面约 70–85%**：7 个批次里 5 个（触摸/旋转/录屏抖动/首启向导/音频路由）的**软件链路**可用
  设备侧软件注入或 QEMU/虚拟后端完全机判；2 个（UEFI 真机菜单、多输出真热插拔）需要“软件预演 + HIL 真机夹具”双轨。
- **“等效输入”的核心判据**：注入必须走与真实硬件**同一条下游路径**（例如触摸走 `/dev/uinput` → libinput → phoc → GTK；
  旋转走传感器 D-Bus/IIO 边界 → iio-sensor-proxy/phosh；音频走 ALSA/PipeWire → codec mixer）。
  只改应用内部状态（gdb 直改字段）不算等效输入，只能算白盒单测。
- **已有碎片很多但缺统一入口**：`device-ctl`（tap/swipe/grab/a11y/assert）、`phosh/ux/scripts/ux-capture.sh`
  （场景→帧→diff）、`phosh/scripts/tools/uinput-touch.c`、`phosh/ux/scripts/atspi-probe.*`、
  `device/scripts/qemu-full-chain-smoke.sh`、`device/scripts/device-lock.sh`、`kernel/audio/.../audio-metrics.py`。
  缺口不是“从零造”，而是**补 5 个适配器 + 统一 runner + 断言/阴性对照/恢复基线规范**。
- **必须保留的物理残余**：Mu UEFI/ABL/BDS 真机显示与真机按键、触摸控制器/真实压力、SSC 加速度计硬件通路、
  3.5 mm 插入的模拟检测与真 codec HPH 通路、USB-C DP 真热插拔、观感/手感/主观听感。它们用 HIL 夹具（继电器/舵机/USB HID/
  USB 声卡/相机 OCR）可进一步压缩，但不应谎称纯软件等效。

## 1. 分层模型：什么算“等效输入”

| 层 | 名称 | 做法 | 能证明 | 不能证明 |
|---|---|---|---|---|
| L0 | 协议/语义注入 | ADB/UIAutomator、QMP、D-Bus/AT-SPI、wlrctl/wtype、PipeWire/ALSA loopback | 应用/合成器/框架逻辑 | 内核驱动、硬件时序、物理通路 |
| L1 | 设备软件注入 | uinput 多点触控、uhid 键盘、wlroots virtual pointer/keyboard、IIO 假传感器、D-Bus SensorProxy 替身、Android adb input/uiautomator | 内核→用户态→应用下游全链（旁路物理设备） | 物理控制器/模拟电路/固件 |
| L2 | 全链虚拟化 | QEMU+AAVMF+GRUB+真 ESP/内核/initrd；headless/nested 合成器；Android emulator | 引导配置、OBJ 产物、跨组件协议 | 本机专有 UEFI/ABL、本机 GPU/DSI/触屏/传感器/音频 codec |
| L3 | HIL 机电夹具 | 舵机/继电器/电磁铁（按键、旋屏台、3.5mm 插头）、USB HID 键盘、USB 声卡+环回线/假负载、USB-C DP 切换器、USB 摄像头+OCR | 真实硬件/固件外设通路 | 极端环境/主观感受 |
| L4 | 人工残余 | 人眼看观感、拇指舒适度、听感主观判断 | 主观验收 | 不应作为唯一功能门 |

平台要求每条用例至少给：**输入层 Lx + 观察面（语义/像素/音频/日志/时序）+ 阳性判据 + 阴性对照 + 证据落盘 + 恢复读回**。

## 2. 7 个人工批次逐一等效化

| # | 人工批次 | 等效输入（建议） | 机判观察面 | 现状/缺件 | 结论 |
|---|---|---|---|---|---|
| 1 | phosh !2018 物理旋转 + 真实 tap + inhibit 边界 | **旋转**：在传感器边界注入四方向（见 §3.1）：优先 `net.hadess.SensorProxy` 测试替身或 libssc/IIO 假设备；**tap**：`device-ctl tap`（uinput-touch，已标定） | `journal` `orientation changed`/`SUGG orient`、`wlr-randr` transform、AT-SPI/截图找按钮并点、inhibit 用 key/app 夹具切锁屏/overview/fullscreen/maximized/SENSOR 档 | 旋转假源需立项（脚本外已有 gdb 白盒只算单测）；锁屏依赖 `loginctl` 被拒 ⇒ 用 uinput KEY_POWER 或合成 power 键 | **软件等效可做**；真加速度计硬件通路保留未上机 |
| 2 | stevia !350 竖屏 split / 真手指 / 长按候选 / key-drag | **触摸**：升级 `uinput-touch` 支持多 slot 多点 + 精确面板坐标（TouchPoints 标定一次）；按键中心用 AT-SPI extents 或布局截图几何自动取 | 逐键输入到靶子文本读回；长按候选弹窗：a11y/截图 bbox+OCR+插入字符；竖屏 0/90/180：截图几何（双簇/双 space 可见、无裁切/重叠）+ 全键命中矩阵；key-drag 用按住+多步 move | `uinput-touch` 当前单指/覆盖 tap/long-press/swipe/hold-arc，缺多点和严格命中矩阵；需一套“键盘几何→按键坐标”自动脚本 | **真手指功能面可等效**；压力/手感和拇指舒适度留 L4 |
| 3 | App 网格首滑抖动 人眼/录屏 | 手势注入用 uinput-touch 定速滑（且给基线/阴性静止对照）；录制用 `ext-image-copy-capture`/`wl-screenrec`/`wf-recorder` 之一全套到设备，或 `drm_vblank_event` trace + 快速 screencopy 采样 | 逐帧时间戳与 `max_frame_gap`、网格行 bbox/质心逐帧位移曲线、滑动起止位置；与既有单枚/组合 A/B vblank 读数一致；保留 mp4 供抽查 | 设备目前无 `wf-recorder`/`kooha`；`grim` 单帧 ~0.5 s 抓不到瞬态。需部署/自编录屏采集器（ext-image-copy-capture 优先，带时间戳与 cursor） | **录屏/指标可机判**；最终“好看”留可选人工复核 |
| 4 | UEFI/GRUB 双系统菜单（QEMU 预演 + 真机） | QMP `send-key`/`screendump` + 串口（已落 `uefi/grub-esp/scripts/qemu-grub-menu-assert.sh` 等） | 菜单出现/高亮移动/选 Linux 项/cmdline 唯一令牌（QEMU 6/6 PASS）；真机 p71 `fastboot boot` 进 GRUB 菜单并起 Linux（已有证据） | **已上机/已完成（QEMU + 真机菜单）**；剩写盘形态（`recovery_b`/BCB）与 HIL 看屏/按键 | QEMU + 菜单/启动已收口；真机写盘形态与物理按键/看屏未上机 |
| 5 | Android ZUXOS 首启/开机向导逐项 | `adb` 在线后：`uiautomator dump` 取控件树 + `adb shell input tap/text/keyevent` 逐屏驱动；`screencap` 逐屏留证；`logcat`/`dumpsys` 断言；可选 `scrcpy` 录屏。若首启早期 adb 不可用，OTG/USB HID 键鼠兜底 | 逐屏截图+控件文本（语言/协议/跳过登录）、进入桌面 `sys.boot_completed=1`、设置→关于指纹、开发人员选项无 `RuntimeException`/crash、桌面 app 启动与触摸操作 | 需确认首启各阶段 adb 在线窗口；缺一份 UIAutomator 场景脚本；真机 logo ~72 s 等待与黑屏/恢复画面判断可用外接相机 OCR 辅助 | **界面流程可自动化**；真机启动时序/外接录屏可加相机夹具 |
| 6 | phoc !838 多输出/热插拔 | **软件**：wlroots headless 多输出（`WLR_BACKENDS=headless` + 多输出，或 wlroots 测试夹具动态 add/remove 输出；nested Wayland 后端子窗口也算输出），配合 `wlr-randr` 逐输出 transform/位置；**HIL**：真实 USB-C/DP 外接屏 + 可编程切换/继电器热插拔 | `wlr-randr` 输出列表/enable/transform、逐输出截图（grim 可指定输出或分别启用）、journal `_COMM=phoc` 无 critical/assertion/Timeout/UAF、phoc/phosh PID、dmesg 无 hangcheck/reset；超时注入验证 A 输出事务不拖 B | 设备单 DSI-1 无外接屏；需确认 wlroots 0.20 headless 多输出/热插拔可控方式；需多输出场景脚本 | **逻辑/事务隔离可软件夹具**；真 DP/EDID 热插拔需 HIL 外接屏 |
| 7 | kernel audio 耳机 HPH 听感 + TX3 模拟麦 | **信号**：`pw-play`/`aplay` 1 kHz/扫频；**采集替代听感**：3.5 mm 环回线/假负载 + USB 声卡（或 `snd-aloop`/PipeWire loopback 先验 userspace）录回，算 RMS/THD/频响/左右分离/串音；**TX3/耳机麦**：外部信号源经隔直/假麦头注入，`arecord`/`pw-record` 采集；**插入检测**：3.5 mm TRRS 测试插头+继电器/伺服（或先手插一次 + 后续自动复测） | 播放/录音文件非静音、1 kHz 频带能量阈值、失真/噪声、左右/外放串音判定；jack/dmesg 事件；mixer numid 与 mute 只读前后值；tplg sha/卡控件数/PID 恢复 | 已有 bare-ALSA 与 metrics 脚本；缺“环回测具/假负载/USB 声卡”硬件与自动化阈值；插入检测若不做 HIL 则只剩插拔瞬间需人 | **听感→客观电声指标可自动判**；模拟插拔与真 codec 硬件通路需小型 HIL 或人工配合一次 |

## 3. 平台架构（推荐落在 `device/fixtures/` 或 `device/scripts/fixture/`）

### 3.1 五个夹具适配器（优先补）

1. **输入夹具**
   - 触摸：扩展 `phosh/scripts/tools/uinput-touch.c` 为多联系人（ABS_MT_SLOT/TRACKING_ID 多槽、并发 down/move/up、可脚本化轨迹），保持 `INPUT_PROP_DIRECT`；坐标统一来源继续走 `device-ctl touch_native`（已有 r78 标定说明）。用 phoc `TouchPoints` D-Bus 开关做一次自动标定/回归（不靠人眼）。
   - 键盘/指针：`uhid` 假 HID 键盘（验证修后语义）、`wlrctl pointer`（不产 evdev）、`wtype`（非 libinput），电源键用只带 `KEY_POWER` 的 uinput 设备。
   - 传感器：方案 A（最贴近设备）在 `libssc` measurement 边界或 `iio-sensor-proxy` D-Bus 接口做可切换假源（四方向 ± 抖动/延时参数）；方案 B 内核 `iio_dummy`/自定义 IIO 测试设备 + udev 强制 `iio-poll-accel`（设备走 SSC，需额外规则；或换测试根）；方案 C phosh 回调白盒仅作单元测试，不作为等效输入门。
   - 音频：`pw-loopback`/`snd-aloop` 先验用户态路由/mute；HIL 用 USB 声卡环回做真实 codec 输出到输入的客观测量。
   - Android/QEMU：ADB+UIAutomator、QMP `send-key`/`screendump`。
2. **观察夹具**
   - 屏幕：`grim` 区域/整帧；**高帧率采集器**（`ext-image-copy-capture` + timestamps，替代 grim 0.5 s 单帧）；QMP screendump；ADB screencap；UVC/相机 OCR。
   - 语义：AT-SPI（`atspi-probe.sh`）、UIAutomator dump、gsettings/`wlr-randr`/`dumpsys`、D-Bus properties。
   - 音频/时序：`arecord`/`pw-record` + metrics；`drm_vblank_event` trace / ftrace；journal/dmesg/logcat。
3. **场景与断言（统一 runner）**
   - 建议用 Python `pytest` 或轻量 YAML 执行器，复用现有 `ux-capture.sh` scene DSL 风格：`setup → baseline → action → settle/capture → assert → negative-control → restore`。
   - 断言原语：`assert_screen_bbox`、`assert_a11y`、`assert_prop`、`assert_no_log(CRITICAL/assertion/Timeout)`、`assert_audio_metrics`、`assert_transform`、`assert_exit_restore`。
   - 所有用例硬性输出：`summary.txt`（含 PASS/FAIL/SKIP/BLOCKED 与类型 L0-L4）、原始读数、截图/录屏/WAV、恢复读回。
4. **设备隔离与恢复**
   - 全部经 `device/scripts/device-lock.sh` / `device-ctl`；默认设备串行；用例结束自动恢复测前件并读回 sha/进程/几何/分区基线；失败按停手阈值落盘。
   - HIL 夹具状态机（继电器/伺服/切换器）也纳入同一 runner 的 lock 与 restore，不与人抢设备。
5. **HIL 最小硬件套件（按性价比）**
   - 3.5 mm TRRS 环回线 + USB 声卡（或带 line-in 的 USB DAC）+ 假负载：替代“听感”最便宜。
   - USB HID 键盘/树莓派 Pico HID：替代 UEFI/Android 键鼠人工；继电器/舵机按物理电源/音量键。
   - USB 摄像头 + OCR/图像断言：替代“看屏/拍照”；外接 USB-C/DP 屏 + 可切换转接：替代热插拔人工。

### 3.2 联网调研到的现成能力对照（供选型）

- **QEMU**：QMP 原生有 `send-key`（键盘）、`screendump`（屏幕 PNG/PPM）、`input-send-event`（键/鼠标/多触点）、`device_add/device_del`（热插拔），可直接做 UEFI/GRUB 菜单与多输出预演；参考 QEMU QMP 参考手册（https://qemu-project.gitlab.io/qemu/interop/qemu-qmp-ref.html）与 SUSE QEMU monitor 文档（https://documentation.suse.com/sles/15-SP7/html/SLES-all/cha-qemu-monitor.html）。
- **PipeWire/ALSA loopback**：`libpipewire-module-loopback` 提供虚拟 sink/source/重映射，`module-null-audio-sink` 可做用户态路由与录音验证；`snd-aloop` 提供内核 ALSA loopback；参考 https://docs.pipewire.org/page_module_loopback.html 与 ArchWiki PipeWire。
- **Linux IIO dummy**：内核 `iio_simple_dummy` 可造出可读写 IIO 通道做传感器注入原型（需确认目标内核 `CONFIG_IIO_SIMPLE_DUMMY`；参考 https://flusp.ime.usp.br/iio/experiment-one-iio-dummy/）。
- **wlroots headless 多输出**：headless 后端支持在无显示设备下创建 fake outputs；wlroots 文档/常见用法 `WLR_HEADLESS_OUTPUTS`/`WLR_BACKENDS=headless` 以及合成器测试接口可做多输出，动态热插拔可能需测试夹具直接 add/remove output 或上真外接屏；参考 wlroots headless 文档/示例。
- **Android UI 自动化**：`uiautomator dump` + `input`/`screencap` 是免 root 的标准路径；首启向导可用 UIAutomator 逐步点击并在最后验证 `sys.boot_completed=1` 与设置页无 crash。
- **电声测量**：USB 声卡环回 + Python(numpy/scipy/sox) 计算 THD+N/频响/通道分离，是“听感”的常用客观替代；设备端 `audio-metrics.py` 已有雏形，需接上采集端与阈值。

## 4. 推荐落地顺序（最小可用 → 系统化）

- **P0（1–2 天，需设备窗口，纯软件先行）**
  1. 统一 runner 骨架（包装 device-lock + put /tmp POSIX sh + 证据目录 + restore 读回）；先接 `device-ctl`/`ux-capture.sh`/`atspi-probe`。
  2. 触摸夹具升级：多点 `uinput-touch` + TouchPoints 自动标定 + stevia 全键命中矩阵/长按/竖屏几何场景。
  3. 旋转夹具：D-Bus `SensorProxy` 替身或 libssc/IIO 假源 + 四方向/延时/抖动/inhibit 边界场景（锁屏用 uinput power key）。
- **P1（3–7 天，需补工具/包或自编）**
  4. 高帧率屏幕采集器（ext-image-copy-capture 优先）+ 抖动指标分析场景；替代“录屏/人眼”。
  5. 音频客观测量：3.5 mm 环回 + USB 声卡（先买/借最小件）或先 PipeWire loopback 验用户态 + 设备端现有 bare-ALSA；把“听感”转成频带能量/THD/串音/左右通道断言。
  6. Android 首启向导 UIAutomator 场景脚本（先验证首启各阶段 adb 可用窗口）。
- **P2（HIL/按需）**
  8. wlroots headless/测试多输出夹具 + （可选）真 USB-C/DP 外接屏热插拔；验证 !838 R2/R5/R6。
  9. 真机 UEFI 菜单 HIL：Pico HID 或继电器按键 + USB 摄像头 OCR；Android 录屏/相机夹具；3.5 mm 继电器插拔夹具。
  10. 仍保留的人工项只作抽检：手感舒适度、观感审美、最终听感确认；在报告里单独标 L4，不冒充机判。

## 5. 统一验收与边界

- **每条机判用例必须同时有**：
  1) 输入投递证据（libinput/TouchPoints/evdev/Audio graph/D-Bus/SensorProxy/QMP 读回）；
  2) 效果面证据（语义/像素/音频指标/日志/几何）；
  3) 阴性对照（空白点/不旋转/不插拔/错误项/静音）；
  4) 恢复读回（sha256/进程数/几何/分区/控件数）。
- **不从旧报告/旧产物拿读数**；每次运行重新采集并落盘到 `reports/artifacts/<fixture>-<UTC>/`。
- **不把 L0/L1/L2 证据写成“硬件通路已验”**；涉及物理控制器/固件/模拟电路的项目必须保留“未上机/HIL 未执行”标签。
- **与现有纪律对齐**：设备串行 lock、POSIX sh 设备侧脚本、`ps -eo comm | grep -cx`（不用 pgrep -x）、
  `fastboot` 写盘先备份并读回、`fastboot boot` 走槽闸、脚本不硬编码个人路径/序列号。

## 6. 关联件

- 人工批次现状：`device/reports/human-device-batches-20261226.md`
- 输入模拟可行性旧报告：`device/archive/2026-12-21-decisions/input-sim-feasibility-r77-20261211.md`
- UX 采样工具：`phosh/ux/scripts/ux-capture.sh`、`phosh/ux/scripts/ux-capture-harness-r77-20261211.md`
- 设备控制/取证：`device/scripts/device-ctl`、`phosh/ux/scripts/atspi-probe.sh`、`device/scripts/lib-device-lock.sh`
- 触摸源：`phosh/scripts/tools/uinput-touch.c`、`phosh/scripts/tools/uinput-touch-build.sh`
- QEMU 全链：`device/scripts/qemu-full-chain-smoke.sh`
- 音频：`kernel/audio/reports/artifacts/audioreach-topology-99-device-20261226/`、`kernel/audio/reports/mute-ctrl-ok-rootcause-20261226.md`
- 传感器用户态：`sensors-userspace/README.md`、`sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md`
