# vk215 真机功能面实测（2026-12-30）

**结论：原始 vk215 镜像不能作为可用候选启动；把 DTB 的 APSS watchdog 节点禁用后可以启动，但功能仍有回退。未签收 D01，未部署，未写 boot 分区。** 设备最终回到 vk212 生产核，`active=b`、`boot_b`/GRUB 哈希未变、生产失败单元 0。原始候选 `boot-elden-vk215.img`（`c0ed1c0d…`）首次 `fastboot boot` 后 SSH 回到生产核，未取得候选用户态证据；未改动原候选文件或原签收报告。

## 1. 启动失败定位（二进制 DTB 诊断）

诊断 initramfs 尝试把内核 ring buffer 落盘并重启，不改分区。0 B 表示没有持久标记，不能确定是否执行过 `/init`。完整对照（每次结束后均核对生产槽、UTS、`boot_b`、GRUB，均为 `diag_safe_end=1`）：

| 内核 / DTB / initrd | 是否取得诊断 init 日志 | 落盘日志 | 产物 SHA-256 |
|---|---:|---:|---|
| vk212 生产内核 + 生产 DTB + diag | 是 | 69,882 B | image `39a4dd9b…`；日志 `89bd9f0e…` |
| vk215 内核 + 生产 DTB + diag | 是 | 69,165 B | image `943e6fc6…`；日志 `4420a3b9…` |
| vk212 生产内核 + vk215 原 DTB + diag | 否 | 0 B | image `03b22b76…` |
| vk215 内核 + vk215 原 DTB + diag | 否 | 0 B | image `947bc7f0…` |
| vk215 内核 + vk215 DTB（仅删 `watchdog@16410000`）+ diag | 是 | 71,063 B | image `bff8f52e…`；日志 `547e85a0…` |

定位到 **`/soc@0/watchdog@16410000`**（BASE 38d060 带来的 `qcom,apss-wdt-sm8750` 节点；生产 DTB 无此节点）。两种内核配原 DT 均未留下诊断标记；按相同 vk215 内核和同一 diag ramdisk 对照，删该节点即有标记。完整系统仅将节点 `status = "disabled"` 后可启动。实际故障指令和复位原因未证实；两版诊断 ramdisk 与一件被覆盖的镜像见[启动复核](vk215-apss-wdt-boot-20261230.md)。

**功能实测变体**（不冒充 B01 原件）：内核、`Image.gz`、原 `ramdisk-vk181-working.cpio.gz`、模块和 cmdline 不变，只将候选 DTB 的 watchdog 节点设为 disabled。  
boot 镜像 `device/out/daily-elden-20261230T044140Z-hw/parent/nowdt-test/boot-vk215-nowdt.img` SHA-256 `6f544c07d8f95d1081074d3f977aa729c502416e14889d553206d39f33743ade`；DTB `a0e17ba56931b09ce309a917c8cf3845f0806766fe1c6451261096e53db4eae7`；Image.gz `412c36cb…`；ramdisk `3282ae6c…`。该镜像三次临时启动均到候选 SSH，三次均回生产；[严格收尾 2/3、quick 0/3](artifacts/vk215-regressions-20261230/rounds.tsv)，首轮探针失败且回程失败单元 1（候选 boot_id：`679aaa12…`、`307cd366…`、`9112e615…`）。原始 B01 候选仍为 `device/out/boot-elden-vk215.img` SHA `c0ed1c0d…`，**未通过启动**。

## 2. 功能面对照（生产基线 vs 诊断候选）

基线来自本批 D00 生产启动；候选来自 `nowdt` 最终一次启动（uptime 100 s 后采，生产/候选同一 rootfs，按各自 UTS 使用不同模块目录）。完整读数：[候选 functions](artifacts/vk215-nowdt-ondevice-20261230/candidate-functions.tsv)、[基线 functions](artifacts/vk215-nowdt-ondevice-20261230/baseline-functions.tsv)、[候选 quick](artifacts/vk215-nowdt-ondevice-20261230/candidate-quick.json)、[候选 extra](artifacts/vk215-nowdt-ondevice-20261230/candidate-extra.txt)、[dmesg 摘录](artifacts/vk215-nowdt-ondevice-20261230/candidate-dmesg-excerpt.txt)。

| 功能面 | 生产 vk212 基线 | 诊断候选 vk215（watchdog disabled） | 实测判据 / 未证实项 |
|---|---|---|---|
| 启动 / 槽 / 恢复 | `g0c176e8fd5eb`，active=b | `ge0b91505a034`，active=b，SSH、Phosh/Phoc 正常 | 三次临时启动；每次普通重启回生产并读回 `boot_b` `d726…`、GRUB `06c2…`、槽 b 上；未写分区、未进 D 签收 |
| GPU / 显示 | EGL `Adreno (TM) 830`；Vulkan `Adreno (TM) 830` + Turnip；DSI connected；1904x3040@165；背光 1024 | EGL `Adreno (TM) 830v1`；Vulkan `Adreno (TM) 830v1` + Turnip；DSI connected、相同 mode/亮度 | 新 GPU 芯片 ID 在 Mesa 渲染器字符串生效；**vkcube 120 帧在生产与候选均 20s 超时 rc=124，不能算 3D 负载通过**；实体看屏未证实 |
| DSI / 时钟启动日志 | `DSI PLL(0) lock failed` ×4、`orphan reparent failed` ×4 | 两者均 0 条 | 同版 dmesg 对比；实际显示画面观感未证实 |
| 触屏 / 双马达 | input `NVTCapacitiveTouchScreen` ×1；`aw86927-haptics` ×2 | 同左 | 驱动/设备节点在位；未做实体触摸、双马达振动测试 |
| 音频 / 功放 | ALSA `Lenovo-Y700-Gen4`，playback 2/capture 1，Speaker Sink 3，aw88461 ×2 绑定 | 同左；未出现新的 ALSA 卡缺失 | **未播放测试音、未录音、未验左右声道/麦克风**；启动早期 `No soundcards found` 属模块加载前 |
| 触控/摄像头枚举 | media entity 1；probe `vfe` 17；摄像头 i2c 驱动在基线首次启动 `gc08a8` 超时，重启后曾绑定 | media entity 2；`vfe` 34；`gc08a8`/`s5kjns`/`gt9764` 均绑定；`vfe` 为节点枚举计数 | 仅枚举/绑定改善线索；**未取出帧，不能证明相机成像** |
| 无线 Wi-Fi | `ath12k_wifi7_pci` up，已关联，`wlan.associated=1` | 同左 | 未做断线重连/传输/吞吐，SSID 不落库 |
| 蓝牙 | `bluetoothctl` 有 Controller 且 `Powered: yes`；两边均无 `hci0/address` | `hci0` 链接存在；`No default controller available`；`bt.controller=0` | 固件 `qca/brhbtfw20.tlv`/`qca/brhbtnv20.bin` 下载并 `QCA setup on UART is completed`，但 BlueZ 无控制器。[回退未解](vk215-bt-regression-20261230.md)：H08 未带入 `local-bd-address`，须核候选 missing options，不以 sysfs 文件判地址 |
| CPU 变频 | `scaling_driver=scmi` | `/sys/devices/system/cpu/cpu0/cpufreq/scaling_driver` 不存在；dmesg `Failed to add OPP[0]` ×8 + `scmi-cpufreq ... registering cpufreq failed, err: -19` | [回退未解](vk215-cpufreq-regression-20261230.md)：3/3 轮 SCMI 动态首项失败，随后 cpufreq-dt 取时钟失败；先查 OPP/ICC 依赖，重复 OPP 未证实 |
| 新 NTC 温度通道 | 55 个 thermal zone，无 `flash-ntc-thermal`，无 `in_temp325_input` | 56 zones；`flash-ntc-thermal` 28.575°C；`adc.in_temp325_input=29360`；`in_temp3_input=30448` | 新 H05 ADC/NTC 通道可读；实体热源标定未证实 |
| 取证 / pstore | `crashkernel` 预留 805,306,368 B，`kexec_crash_loaded=1`，pstore_blk 注册，ramoops 未注册 | 同左（`pstore_blk: attached`，ramoops 0） | 只读确认，未做 panic/写入验证 |
| 系统服务 | D00 基线失败单元 0；sensorspd active | 启动后 `elden-sensorspd.service` 失败（status 4 `/dev/fastrpc-adsp: Permission denied`），重启后 active | **间歇性 udev/权限竞态**：候选与生产返回启动均出现过；候选 quick 因此 7 PASS/1 FAIL/2 SKIP。该失败不是 DTB 独有，D01/D02 前需修 rootfs/unit 启动顺序或权限等待 |

候选 `quick` 的 1 FAIL 只有 `failed-units`（sensorspd），`windows`/`ui-row` 为 SKIP；`a11y` 在补 `ATSPI_PROBE` 后通过。生产最终返回后 `systemctl --failed` 为 0。

## 3. 结论与下一步

- **原 vk215 候选（B01 DTB `f7dfc9c1…`）不能直接上机放行**：真机在原 DTB 上未取得候选用户态证据，触发条件定位为 `/soc@0/watchdog@16410000` 节点启用。仅在二进制 DTB 上禁用该节点后完整系统可启动。
- **诊断变体仍不能作为交付候选**：功能面只有枚举/可读层面改善，存在 3 个需先处理的回退/阻断：BlueZ 无默认控制器、CPUfreq 未注册、sensorspd 启动竞态；另有 vkcube 超时与物理项未测。
- 下一步：H08 板级禁用 `watchdog@16410000`；核 H04/H08 逐机蓝牙地址策略；对照 CPU OPP/ICC 回退；修 sensorspd udev 依赖；以新 RUN 重建 DTB/Image/模块并更新 B01/B02/Q01 身份，再按清单重跑 D01 三轮与功能 D 卡。当前不签收 D01、不提交日常常驻、不刷写。
- 原始 D01 失败事件与部署记录见 [首次失败事件](artifacts/vk215-nowdt-ondevice-20261230/d01-failed-first-boot-events.tsv)、[部署记录](artifacts/vk215-nowdt-ondevice-20261230/d01-deploy.tsv)、[身份行](artifacts/vk215-nowdt-ondevice-20261230/d01-failed-first-boot-identity.txt)；本报告只记录诊断与实测，不改任何原签收卡。

证据目录：[artifacts/vk215-nowdt-ondevice-20261230](artifacts/vk215-nowdt-ondevice-20261230/)（含 SHA256SUMS）。
