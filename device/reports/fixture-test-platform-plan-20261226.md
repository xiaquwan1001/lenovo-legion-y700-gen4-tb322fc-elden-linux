# 夹具测试平台方案：把 Linux 侧人工设备批次转成等效输入 + 机判（2026-12-26）

> 这是 2026-12-26 的设计依据。六批已转机检，实物和主观项不计入机检分母。

## 0. 结论（数字先行）

- 6 个批次里 4 个（触摸/旋转/录屏抖动/音频路由）的**软件链路**可用
  设备侧软件注入或 QEMU/虚拟后端完全机判；2 个（UEFI 真机菜单、多输出真热插拔）需要“软件预演 + HIL 真机夹具”双轨。
- **“等效输入”的核心判据**：注入必须走与真实硬件**同一条下游路径**（例如触摸走 `/dev/uinput` → libinput → phoc → GTK；
  旋转走传感器 D-Bus/IIO 边界 → iio-sensor-proxy/phosh；音频走 ALSA/PipeWire → codec mixer）。
  只改应用内部状态（gdb 直改字段）不算等效输入，只能算白盒单测。
- [统一 runner、适配器与断言](../fixtures/README.md)已有实现；以下是原设计，实际分母按[六批机检](human-device-batches-20261226.md)逐项核对。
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

## 2. 六批输入与观察面（原编号）

| # | 等效输入 | 观察面 | 不能推断 |
|---|---|---|---|
| 1 | SensorProxy 替身、按键和触摸注入 | 建议、transform、锁屏与 overview 抑制 | 真实加速度计与实体操作 |
| 2 | 多点触控注入、四方向键盘几何 | split 命中、逐键文本、长按候选 | 压力与手感 |
| 3 | 首滑注入、逐帧与 vblank | 首滑相对后续滑动的间隔、异常帧 | 录屏无扰动或人眼观感 |
| 4 | QMP 按键、串口与菜单截图 | 选择项、唯一令牌、错误项拒绝 | 真机固件、按键与写盘形态 |
| 6 | 嵌套多输出 | 事务隔离、断言、重绘 | 物理拔插、EDID 与动态新增输出 |
| 7 | 音频流与静音对照 | 路由、频带、静音 | 模拟插孔与真实 HPH/TX3 |

## 3. 夹具选型

### 3.1 实物候选

**HIL 最小硬件套件（按性价比）**
   - 3.5 mm TRRS 环回线 + USB 声卡（或带 line-in 的 USB DAC）+ 假负载：替代“听感”最便宜。
   - USB HID 键盘/树莓派 Pico HID：替代 UEFI/Android 键鼠人工；继电器/舵机按物理电源/音量键。
   - USB 摄像头 + OCR/图像断言：替代“看屏/拍照”；外接 USB-C/DP 屏 + 可切换转接：替代热插拔人工。

### 3.2 联网调研到的现成能力对照（供选型）

- **QEMU**：QMP 原生有 `send-key`（键盘）、`screendump`（屏幕 PNG/PPM）、`input-send-event`（键/鼠标/多触点）、`device_add/device_del`（热插拔），可直接做 UEFI/GRUB 菜单与多输出预演；参考 QEMU QMP 参考手册（https://qemu-project.gitlab.io/qemu/interop/qemu-qmp-ref.html）与 SUSE QEMU monitor 文档（https://documentation.suse.com/sles/15-SP7/html/SLES-all/cha-qemu-monitor.html）。
- **PipeWire/ALSA loopback**：`libpipewire-module-loopback` 提供虚拟 sink/source/重映射，`module-null-audio-sink` 可做用户态路由与录音验证；`snd-aloop` 提供内核 ALSA loopback；参考 https://docs.pipewire.org/page_module_loopback.html 与 ArchWiki PipeWire。
- **Linux IIO dummy**：内核 `iio_simple_dummy` 可造出可读写 IIO 通道做传感器注入原型（需确认目标内核 `CONFIG_IIO_SIMPLE_DUMMY`；参考 https://flusp.ime.usp.br/iio/experiment-one-iio-dummy/）。
- **wlroots headless 多输出**：headless 后端支持在无显示设备下创建 fake outputs；wlroots 文档/常见用法 `WLR_HEADLESS_OUTPUTS`/`WLR_BACKENDS=headless` 以及合成器测试接口可做多输出，动态热插拔可能需测试夹具直接 add/remove output 或上真外接屏；参考 wlroots headless 文档/示例。
- **电声测量**：USB 声卡环回 + Python(numpy/scipy/sox) 计算 THD+N/频响/通道分离，是“听感”的常用客观替代；设备端 `audio-metrics.py` 已有雏形，需接上采集端与阈值。

## 4. 统一验收与边界

- **每条机判用例必须同时有**：
  1) 输入投递证据（libinput/TouchPoints/evdev/Audio graph/D-Bus/SensorProxy/QMP 读回）；
  2) 效果面证据（语义/像素/音频指标/日志/几何）；
  3) 阴性对照（空白点/不旋转/不插拔/错误项/静音）；
  4) 恢复读回（sha256/进程数/几何/分区/控件数）。
- **不从旧报告/旧产物拿读数**；每次运行重新采集并落盘到 `reports/artifacts/<fixture>-<UTC>/`。
- **不把 L0/L1/L2 证据写成“硬件通路已验”**；涉及物理控制器/固件/模拟电路的项目必须保留“未上机/HIL 未执行”标签。
- **与现有纪律对齐**：设备串行 lock、POSIX sh 设备侧脚本、`ps -eo comm | grep -cx`（不用 pgrep -x）、
  `fastboot` 写盘先备份并读回、`fastboot boot` 走槽闸、脚本不硬编码个人路径/序列号。
