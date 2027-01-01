# D02 生产 Linux 只读清点（2027-01-01）

**4/4 采证工具有可执行文件，另查 12 个负载名称，6 个在 PATH。1 个 render 节点、1 个 DSI、1 个背光、1 个 SPI 触摸；同一生产 boot 前后均 Off/4，退出占用 0。** EGL 有 `es2gears_wayland`，Vulkan 有 `vkcube`，但没有查到 `vkcube-wayland`；通用程序能否走 Wayland **未证实**。本次只查采证条件，没有运行上述程序，候选未上机，不签收 [D02](../../../build/drafts/vk214-daily-acceptance.md#L261)。

## 同机、同启动、同屏态

- 父会话 13:04:32–45 UTC 按 [B01 身份表](../../../build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv)核 IMAGE、SLIM 摘要并做 [QEMU 对照](../../../../device/scripts/qemu-full-chain-smoke.sh)，J1–J4 4/4。不是在役生产同核或硬件成绩；用户态、面板和输入需上机。
- [13:10:10–13 UTC 生产实读](artifacts/d02-production-20270101/sample.txt#L1)：一次 `dev-lease run`，`-s y700 --mode exclusive --ttl 10m`。在同一前台命令内，先核对别名、TAB 和租约目标一致，确认 fd 9 对应桥锁并持有写锁。首个设备命令 `device/scripts/device-ctl who` 返回 TB322FC/elden、在线 Linux、`_b`；UTS `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb` 与 [D00](../../../build/reports/artifacts/daily-elden-20261231T090126Z/D00/window-baseline.tsv#L2) 相同。只比槽、UTS，不声称与历史 D00 是同次启动或镜像逐字节相同。
- 随后仅 `device-ctl ssh` 固定只读查询。前后 DT 均为 `lenovo,elden`、`qcom,sm8750`，完整 boot_id 相等（文本只留去换行后 SHA-256 前 16 位 `e59172e4d695baaf`），uptime 15400.04 → 15401.58 秒。[后读数和释放](artifacts/d02-production-20270101/sample.txt#L116)：`run` rc=0，退出后 `status -s y700 --json` 为 leased=0、free=1、queue=0。
- 真机 `who` 和四组只读查询均 rc=0，无设备首错、重发或降级。宿主预检曾用错检索正则、查到不存在的缓存目录和本批 H02 路径；隔离 PATH 的首次离线 `--dry-run` 缺 `sed`，补入宿主命令白名单后核对输出才上机。`who` 的 PATH 排除 adb、fastboot，禁用 fastboot 回退。附录为去标识摘录，保留结果与返回码，省略主机名、地址、序列号、input 的 `U:` 行及行尾空格。

## 程序与包

[可执行路径、解析目标与包归属](artifacts/d02-production-20270101/sample.txt#L63)按 SSH 的 `command -v`、普通文件和可执行位、`readlink -e`、`dpkg-query -S/-W` 核对。下列入口均在 `/usr/bin/`，包状态 `ii`；首行三个 Mesa 工具的实际文件在同目录，名称追加 `.aarch64-linux-gnu`。

| 入口名 | 包与版本 |
|---|---|
| `eglinfo`、`es2gears_wayland`、`eglgears_wayland` | `mesa-utils`、`mesa-utils-bin:arm64` 均 `9.0.0-2+b3` |
| `vulkaninfo`、`vkcube`、`vkcubepp` | `vulkan-tools` `1.4.341.0+dfsg1-1` |
| `wlr-randr` | `wlr-randr` `0.5.0-1` |
| `evtest` | `evtest` `1:1.36-1+b1` |
| `weston-simple-egl`、`weston-simple-dmabuf-egl` | `weston` `16.0.2-1` |

未在 PATH 找到 `es2gears-wayland`（注意连字符）、`es2tri_wayland`、`glmark2-es2-wayland`、`glmark2-wayland`、`vkcube-wayland`、`vkmark`；不等于全盘没有。筛选的 [dpkg 记录](artifacts/d02-production-20270101/sample.txt#L106)没有 `glmark2*`、`vkmark`，`libegl-mesa0`、`libgl1-mesa-dri`、`mesa-vulkan-drivers` 均 `26.3.2-2`，`libvulkan1` 为 `1.4.363.0-1`。版本与可执行位不能证明图形会话权限、WSI 后端或渲染器选择。

## 可复核的物理路径

- **DRM**：[唯一 `/dev/dri/renderD128`](artifacts/d02-production-20270101/sample.txt#L21) 为字符设备（十六进制 `e2:80`），其 `device` 指向 `ae00000.display-subsystem/ae01000.display-controller`，`driver` 为 `/sys/bus/platform/drivers/msm_dpu`，模块 `msm`，`OF_COMPATIBLE_0=qcom,sm8750-dpu`。这是平台父设备绑定，不是 GPU 身份或进程打开该节点的证据。
- **屏幕**：[完整节点及读数](artifacts/d02-production-20270101/sample.txt#L11)：`/sys/class/drm/card0-DSI-1` 为 `connected`、`enabled=disabled`、`dpms=Off`；`/sys/class/backlight/aw99706-backlight` 为 `bl_power=4`，`brightness=actual_brightness=1024`，`max_brightness=4095`。后读数逐项相同。灭屏时的 1024 不是发光证明。[modes](artifacts/d02-production-20270101/sample.txt#L30) 有 8 行 `1904x3040`，不能据此区分刷新率或认定当前模式。后续需重新核名；本次 Off/4 不能替代 [20 轮探针](d02-dpms-20270101.md)要求的 On/0 起点。
- **触摸**：[proc 块](artifacts/d02-production-20270101/sample.txt#L40)按 `Bus=001c` 或同名筛选，只有 `NVTCapacitiveTouchScreen` 一块，`Handlers=mouse0 event4`；[sysfs 交叉核对](artifacts/d02-production-20270101/sample.txt#L50) `/dev/input/event4` 为字符设备（十六进制 `d:44`），`/sys/class/input/event4/device` 与 proc 的 `Sysfs` 加 `/sys` 一致，父链 `a90000.spi/spi_master/spi0/spi0.0/input/input4`，总线 SPI、驱动 `novatek-nvt36xxx-spi`、DT `spi@a90000/touchscreen@0`、`novatek,nt36536-ts`。不以名字或 event 序号选点，排除虚拟输入；下次启动重新按父链定位。
- 两处位图一致：`PROP=2`（DIRECT）、`EV=b`（SYN/KEY/ABS）、`KEY=400 0 0 0 0 0`（BTN_TOUCH）、`ABS=661800001000003`（X/Y、压力、MT 槽、接触长轴、MT X/Y、跟踪 ID、MT 压力）。与 [H02 物理归属判据](../../../build/reports/artifacts/daily-elden-20261230T044140Z/H02/input.tsv#L2)对照，能力位不能给出槽数、轴范围或真实触点。

本次未进入 [候选窗口](../../../build/reports/daily-d02-window-20270101.md)，未改设备、启动负载、开 evtest、切屏或调亮度。两项各 ≥60 秒硬件渲染及进程用卡、三档亮度、20/20 灭亮、五点各两次、双指、滑动、键盘、现场观感与日志差分均未证实。
