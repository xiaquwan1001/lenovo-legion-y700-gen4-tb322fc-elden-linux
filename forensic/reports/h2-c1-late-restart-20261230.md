# H2-C1：晚期 `reboot: Restarting system` 记录点与独立出口（2026-12-30）

**数字结论先行：既有真机四轮 0/4 有可归属原行；本轮是同核 QEMU 离线原型，未追加真机实验、未部署、未改四轮判据。** 同 C1 Image 的 QEMU 矩阵 **10/10 通过**：**5 个用例实际捕获 LINE 原记录**（2 次普通 reboot、1 次无控制台、2 次 systemd/Plymouth），其中 **4 个有独立 PL011 原行交叉核对**；另有忙槽、poweroff、带命令、无时间戳、断串口和用户态仿写负例。离线变异测试 **7/7 方法通过**，现有四轮回归 **4/4 trace-only、2/2 完整 checker、live-test 与 10/10 单测通过**。**捕获点在同核上有实证；独立出口只在 QEMU `ivshmem-plain` 模拟 BAR 上有实证，板端物理/持久出口仍未证实。QEMU 成功不能代替真机打印证据。**

[原四轮及判据](../../kernel/usb/reports/dwc3-v19-h2-c1-a1-causal-plan-20261230.md)不改判；下面的 QEMU 运行来自同一 `dec4385d…` Image，但不是新的真机轮，不能倒填旧 UUID。新原型和证据见[结果表](artifacts/h2-c1-late-restart-20261230/qemu/result.txt)、[离线测试](artifacts/h2-c1-late-restart-20261230/qemu/offline-tests.txt)和[回归记录](artifacts/h2-c1-late-restart-20261230/qemu/regression.txt)。

## 1. 记录点与记录出口：源码复核

### 1.1 普通重启的精确位置（C1 构建）

`K` 指向 C1 构建树（`/tmp/dwc3-h2-c1`，HEAD `d369dafbe5e4a262f19df396cfe648a32e539383`）。其 `.config`、`Image`、`vmlinux` 和打包 DTB 指纹见 [C1 构建核验](artifacts/h2-c1-late-restart-20261230/c1-static.txt)。`kernel/reboot.c:297–308` 的无参数普通重启顺序为：

1. `kernel_restart_prepare(NULL)`：`blocking_notifier_call_chain(&reboot_notifier_list, SYS_RESTART, NULL)`，设 `system_state = SYSTEM_RESTART`，`usermodehelper_disable()`，`device_shutdown()`（`kernel/reboot.c:110–118`）。
2. `do_kernel_restart_prepare()`：调用 `SYS_OFF_MODE_RESTART_PREPARE` 处理器（`kernel/reboot.c:284–288`）。这一步在 `device_shutdown()` **之后**、`syscore_shutdown()` **之前**。
3. `migrate_to_reboot_cpu()`；`syscore_shutdown()`（`kernel/reboot.c:239–263`）。
4. `pr_emerg("Restarting system\n")`（`kernel/reboot.c:304`）；带 non-NULL command 时走 306 行 `Restarting system with command '%s'`。
5. `kmsg_dump(KMSG_DUMP_SHUTDOWN)`（307 行）。
6. `machine_restart(cmd)`（308 行）。

`kernel_halt()` 使用 `SYSTEM_HALT`，`kernel_power_off()` 使用 `SYSTEM_POWER_OFF`，两者也都打印并调用 `kmsg_dump(KMSG_DUMP_SHUTDOWN)`（`kernel/reboot.c:329–336, 720–724`）；kexec 走 `kernel_restart_prepare("kexec reboot")` 和 `KMSG_DUMP_SHUTDOWN`（`kernel/kexec_core.c:1209–1225`）。因此只看 `detail->reason == KMSG_DUMP_SHUTDOWN` 不够，必须同时限定 `system_state == SYSTEM_RESTART`、普通无 command 重启路径及 PID 1。原型还在 `SYS_OFF_MODE_RESTART_PREPARE` 回调里只对 PID 1 的新 `next_seq` 取 `floor`，把读取窗口夹在**设备已经关闭后**到本次 dump 快照之间；标志是一次性的，并在回调中再核对 PID 1 和 `ordinary`。

### 1.2 `kmsg_dump_get_line()` 的真实边界

- `kmsg_dump_desc()` 只按 `reason > max_reason` 过滤（`kernel/printk/printk.c:4893–4918`）；`max_reason = KMSG_DUMP_SHUTDOWN` 只负责不要依赖全局 `always_kmsg_dump`，不区分 halt/poweroff/panic，见上节。
- `kmsg_dump_rewind()` 把 `cur_seq` 设为 `clear_seq`、`next_seq = prb_next_seq(prb)`（`printk.c:5069–5074`）。**`kmsg_dump_get_line()` 自身不按 `iter->next_seq` 截止**；`cur_seq < clear_seq` 时会静默跳到 `clear_seq`，读取也会随 ring 覆盖而跳记录（`printk.c:4938–4974`）。因此原型不使用 `get_buffer` 的模糊尾窗，而是：把 `cur_seq` 显式设成 prepare 阶段记录的 `floor`；用 rewind 时的 `next_seq` 作为快照上界 `end`；要求 `end-floor <= 16`；对窗口中每条记录先用 `NULL` 做 size-only 读取并核对 `cur_seq == seq+1`，再读正文并核对 `len == need` 和同一次序列推进。任何跳号、回绕、跳行、截断或不匹配即放弃本次取证，不重试。
- C1 的 `CONFIG_PRINTK_TIME=y`、`CONFIG_PRINTK_CALLER=y`（打包 DTB 配置核对）；`kmsg_dump_get_line(..., syslog=true, ...)` 的输出包含 `<0>`、时间戳和调用者 `[    T1]`，即 `record_print_text()` 的 syslog 渲染。普通 console 默认不输出 `<0>`，QEMU 的 `console_msg_format=syslog` 对照组则显式让 PL011 也输出它。原行必须按原字节、原长度、原前缀验证，不接受自行拼接。
- 回调运行在 `rcu_read_lock()` 内（`printk.c:4900`）；C1 配置 `CONFIG_PREEMPT_RCU=y`。原型回调不做分配、printk、睡眠、用户态等待或设备重试，只做固定缓冲读取、CRC32 和 `memcpy_toio`/写 BAR。**本原型的 5,000,000 ns 检查值是扫描循环/发送预算，不是内核函数内部或 MMIO 的硬超时**；`kmsg_dump_get_line()` 内部及一次 `memcpy_toio()` 不能被该检查打断。QEMU 的 BAR 写入能完成；真正的板端出口必须另行证明写操作非阻塞、有界、且不依赖已关闭的设备。

### 1.3 取信规则（原型已实现）

- 接收端宿主每轮生成一个全新 UUID challenge，放进共享区；模块只接受同一个 boot UUID、challenge 的 ARM 自检帧和 LINE 帧，并报告 `floor/seq/end/scan_ns/len/data/CRC32`。宿主只在读到并验证 ARM 帧后给 guest 一个 ACK，然后才允许发起 reboot；把 ARM/GO/line/stop 的宿主单调时间存入同目录 `run.json`。
- LINE 正文必须严格匹配 C1 `record_print_text` 的普通重启原行：`<0>[{%5lu}.{%06lu}][    T1] reboot: Restarting system\n`（实际字节含完整前缀、换行，无尾随垃圾），并且只能是窗口中唯一匹配、末条记录；要求窗口内没有伪造/重复命中。为保持严格性，超过 99,999 秒的六位时间戳留空更宽格式会**保守拒绝**（假阴性），不降低判据。
- 用户态通过 `/dev/kmsg` 写入 `<0>reboot: Restarting system\n` 时，C1 `devkmsg_write()` 使用默认 `facility=1`（LOG_USER）：只有显式给出非零 facility 才覆盖，facility 0（`<0>`）保留 LOG_USER ⇒ 内核记为 `<8>`，不是 `<0>`（`printk.c:739–799`）。所以“同 T1、同正文”的用户仿写仍被 facility 0 门禁拒绝；QEMU 的 `restart` 和 `no-time` 正反两行直接验证了这一点。
- 轮次唯一性、boot UUID、原行全文、长度、传输 CRC 和宿主时间都保存；无 LINE、CRC/长度不匹配、旧 UUID/旧 challenge、重复命中、串口截断或 QMP 终止异常均为证据不足，且不影响原关机/复位路径。

## 2. 本轮已完成的同核 QEMU 原型

| 项目 | 值/位置 |
|---|---|
| Image | `dec4385db8001ab118db026ae9bde0b0b609035f6cb2b2ccc671ec4e28b37b72`（同 C1） |
| 基础 initrd | 原 `trace-overlap.904OrWG2/a1.cpio.gz`，sha256 `9fbd6451…` |
| 扩展 initrd | `6e2aa9ad…`（原 cpio 前缀保留，附加 QEMU 临时 fixture/模块/负例 PID 1） |
| 观察模块 | [kernel/general/drafts/h2-late-qemu/h2_late.c](../../kernel/general/drafts/h2-late-qemu/h2_late.c)；`ca298877…`；**仅 QEMU virt**，非设备补丁；checkpatch 0 error/0 warning |
| 宿主 runner | [forensic/scripts/h2-late-qemu.py](../scripts/h2-late-qemu.py) |
| 负例 PID 1 | [forensic/scripts/h2-late-pid1.c](../scripts/h2-late-pid1.c) |
| 离线变异测试 | [forensic/scripts/test-h2-late-qemu.py](../scripts/test-h2-late-qemu.py) |
| 结果/原始证据 | [qemu/result.txt](artifacts/h2-c1-late-restart-20261230/qemu/result.txt)、每条用例的 `serial.txt`、`run.json`、`mailbox.txt` |

模块用 `kmsg_dump_register()` 注册 `max_reason = KMSG_DUMP_SHUTDOWN` 的一次性观察者；只允许 QEMU `linux,dummy-virt` 且 QEMU `ivshmem-plain` 设备（PCI vendor/device `1af4:1110`，BAR 一个 1 MiB 共享区）。回调把固定 160 字节帧写到 arm 槽或 line 槽，最后写 `H2C1` commit 字；宿主 mmap 读取后先验 commit 和 CRC32，再验身份、窗口、原文和宿主时间。QEMU 实际命令、配置和每个 run 的 QMP 事件见 result 与各 `run.json`。`ivshmem-plain` 是 QEMU emulated PCI 共享内存，不是任何真实手机上的硬件出口。

### 2.1 10/10 矩阵

原始 PL011 与完整输出见各目录的 `serial.txt`（保留原始 CRLF；核对时将 CRLF 归一化为 LF，且另存 raw sha256）。每个 run 的 boot UUID 和 challenge 均不同，窗口、CRC、身份与宿主时间均由 `verify()` 重新计算校验。

| 用例 | 触发/配置 | LINE 槽 | PL011 独立真值 | QMP/退出 | 结论 |
|---|---|---|---|---|---|
| `01-restart` | minimal PID 1，普通 `LINUX_REBOOT_CMD_RESTART`；先向 `/dev/kmsg` 写 `<0>` 仿造串 | 有，52 B：`<0>[    3.991159][    T1] reboot: Restarting system\n` | 先 `<8>[    3.980026]…`（仿写），再 `<0>[    3.991159]…` | `guest-reset`，rc=0 | 真/假 facility 区分；独立 BAR 与 PL011 原行一致 |
| `02-restart` | 同 01 第二次 fresh QEMU | 有，52 B：`<0>[    3.425268]…` | 同 01 | `guest-reset`，rc=0 | 重复通过（新 boot/UUID/challenge） |
| `03-busy` | LINE 槽预填 `BUSY`+commit，不能被覆盖 | **无**，原 BUSY 未改，`line_ns=null` | 独立 PL011 仍有 `<0>[    2.728434] reboot: Restarting system` | `guest-reset`，rc=0 | 输出忙/失败不拖住健康重启；**只证明槽预占，不模拟 PCI/MMIO 硬件阻塞** |
| `04-poweroff` | `LINUX_REBOOT_CMD_POWER_OFF` | 无 | `<0>[    3.105990] reboot: Power down` | `guest-shutdown`，rc=0 | halt/poweroff 不误当重启 |
| `05-command` | `LINUX_REBOOT_CMD_RESTART2`，command=`h2-test` | 无 | `<0>[    2.516222] reboot: Restarting system with command 'h2-test'` | `guest-reset`，rc=0 | 有 command 的版本不通过普通原行门禁 |
| `06-no-time` | `printk.time=0` | 无 | 仿写 `<8>[    T1]…` 与真行 `<0>[    T1]…` | `guest-reset`，rc=0 | 时间戳缺失时不接受，也不把仿写当原行 |
| `07-no-console` | `console=tty0`，不接 PL011；仅靠独立 BAR | 有，52 B：`<0>[    2.456679][    T1] reboot: Restarting system\n` | PL011 在 `H2-GO` 后完全静默（无原行可对比，非串口真值） | `guest-reset`，rc=0 | 捕获点不依赖 console/PL011；格式/身份/窗口/CRC 已验证 |
| `08-ignore-serial` | 原 A1 systemd/Plymouth `ignore-serial` 全链 + 34 probe 与独立 function tracer 共存；`debug_locks=1` | 有，52 B，与 PL011 归一化原行一致：`<0>[   11.124085][    T1]…` | PL011 `[   11.124085][    T1] reboot: Restarting system`；sampler `end_us=10766545`，串口时间 `11.124085 s`，**比退出晚 357.540 ms** | `guest-reset`，rc=0 | 同核原行捕获；用户态 tracer 在晚期原行之前退出；probe/function PASS |
| `09-ignore-serial` | 同 08 第二次 fresh QEMU | 有，52 B，PL011 对应 `[   11.436957]` | `end_us=11052366`，`print_us=11436957`，**差 384.591 ms** | `guest-reset`，rc=0 | 重复通过；晚于旧对照 `377.093/392.366 ms` 但同量级，不是真机固定延时 |
| `10-disconnected` | 原 A1 `disconnected` 断串口 + host 144 s cutoff，副本 journal replay | 无，`line_ns=null` | cutoff 后没有 `reboot: Restarting system`；A1 trace 到 `alive_us≈142.1 s`，未见 end 记录 | rc=-9，无 SHUTDOWN | 断串口保持阻塞；无 LINE 不是“原行已打印”的证明 |

**关键读数**：01/02/08/09 的 LINE 槽与独立 PL011 真值逐字节一致（pair 用例串口不渲染 facility 前缀，归一化后 `mailbox LINE == b'<0>' + PL011`；普通 `console_msg_format=syslog` 用例直接一致）；`07-no-console` 证明 LINE 并非由 console 复制而来。03 的槽保留 `BUSY` 原样且 QEMU 仍 `guest-reset`；负例 04/05/06/10 的 LINE 槽保持全零/未写。所有 `run.json` 同时校验 QMP `guest=true` 的 `reason` 与 `shutdown` 一致，避免只看退出码。

### 2.2 离线变异测试（7/7）

`python3 forensic/scripts/test-h2-late-qemu.py device/out/h2-late/final` 在不启动 QEMU、不碰设备的前提下重放上述保存的帧与串口，逐类确认 `verify()` 拒绝：错误/缺失 CRC32、错 commit/长度、篡改正文、不同 facility、错误 caller、`with command`、缺换行/尾随字节、非规范的零填充时间戳、旧 challenge/boot、低于 ARM floor、超大窗口、超过 5 ms 扫描预算、错宿主顺序、重复/缺失 PL011 原行、guest panic、错误 QMP reason/disposition、忙碌槽被改、负例误收 LINE、无控制台缺失 LINE。7/7 方法通过，输出见 [offline-tests.txt](artifacts/h2-c1-late-restart-20261230/qemu/offline-tests.txt)。

**原型局限（不能外推）**：本模块只验证了 QEMU virt 上的普通重启、systemd/Plymouth 链和最小 PID 1；没有加载到真机，没有测试真 DWC3/NCM、真 GENI/UFS/PMIC、真实 systemd 生产环境或任何 fenced F0/F1 状态。QEMU virt fixture 未配置 C1 的 ramoops dumper，因此与现有 ramoops 观察者的并存顺序未实测。`h2_late.ko` 是带 OOT taint 的观察件（未实现卸载路径，仅供一次性 QEMU boot）；`ivshmem-plain` 的 BAR 写入在 QEMU 中完成，不代表真机任何总线/存储可写。`busy` 只模拟“LINE commit 槽被占”，不模拟 MMIO 卡死；5 ms 预算不能硬中断内核 API。**这些成功不是真机 `Restarting system` 原行证据，也不能替代新增故障轮或生产部署。**

## 3. 板端独立出口审查更新

| 候选通道 | 能证明什么 | 本轮核查到的证据/阻断 | 现状判据 |
|---|---|---|---|
| **QEMU `ivshmem-plain` 原型** | 记录点能被捕获；可做原行、UUID、窗口、CRC 的真假/负例离线验证 | [源码](../../kernel/general/drafts/h2-late-qemu/h2_late.c)、[10/10 结果](artifacts/h2-c1-late-restart-20261230/qemu/result.txt) | **仅 QEMU 有实证**；非板上通道，不可部署 |
| 独立物理 UART（首选直接证据） | 外部主机持续收原始字节，独立于 gadget/WLAN/journald | C1 打包 DTB：唯一启用的 `serial@898000` 兼容 `qcom,wcn7861-bt`，启动日志为 `898000.serial: ttyHS1`，是蓝牙链路；`serial@a9c000` 是 `qcom,geni-debug-uart`，`status = disabled`，默认 pinctrl `qup-uart7-default-state` 只写 gpio62/63、function `qup1_se7`。仓库中没有板图/测试点/电平/供电证据；没有测试点、关机时钟或空闲复用证明。GENI `qcom_geni_serial_sys_shutdown()` 还会 `qcom_geni_serial_stop_tx/rx`（`drivers/tty/serial/qcom_geni_serial.c:2174–2184`），设备关机阶段先于 `pr_emerg`；新增 `console=` 又会改变 `/dev/console`、Plymouth 选口和已测 F0/F1 时序 | **未证实**；不接线、不改 pinmux、不据此追加故障轮 |
| 现有 ttyGS0 / NCM / WLAN | 只能定位请求发出和失联，不能覆盖内核晚期 | 四轮真机 trace 均在 Journal stopped 前约 1 ms 被 SIGTERM；本轮同核 QEMU 两次系统开机对照分别晚 357.540/384.591 ms 才见原行；fenced 时 ttyGS0 与 NCM 同 gadget 已断，WLAN 也先断 | **已排除为原行见证**；新 NCM UUID 或重启回执不等于原行 |
| ramoops@c2000000（4 MiB） | 若跨复位保真且晚回调可写，可保留原行；C1 启动确实注册 | [C1 核验](artifacts/h2-c1-late-restart-20261230/c1-static.txt)与四条 before-probe 均为 `Registered ramoops`/`ramoops: using 0x400000@0xc2000000, ecc: 0`；但旧同板物理读回显示 44,723/131,072 B 错（34.1%）、57,506 bit 错、首坏字节偏移 1（见 [旧通道报告](forensic-channel-serial-ramoops-20261219.md)及 [跨复位坑][pitfall-ramoops]），且 C1 无 PSTORE_BLK/NETCONSOLE；生产 vk189 的 UFS pstore 不能反推旧 RAM 区保真 | **不满足跨复位保真判据**；不把“注册了”当作可读回 |
| 生产 UFS pstore / 块设备 | 跨复位持久，但只在正常 block/pstore 写路径可用 | C1 `# CONFIG_PSTORE_BLK is not set`；`ufshcd_wl_shutdown()` 在 `device_shutdown()` 中设置 `shutting_down` 并停 LUN（`drivers/ufs/core/ufshcd.c:10963, 11676`），早于 `syscore_shutdown` 后的原行；在该回调里写 UFS 必须越过已离线 LUN，无证据且会改变磁盘/分区风险 | **排除**；不补写文件/块设备 |
| EFI vars pstore | 固件变量可跨复位 | C1 配置有 `CONFIG_EFI_VARS_PSTORE=y`，但实测启动日志 `[    0.000000] [      T0] efi: UEFI not found.`（[启动事实摘录](artifacts/h2-c1-late-restart-20261230/c1-boot-facts.txt)）；当前 ABL 直接启动，无 EFI runtime | **排除** |
| PMIC SDAM / reboot-reason | 启动模式/复位原因持久位，不是原行 | 打包 DTB 的 `nvram@7100`（`qcom,spmi-sdam`）只登记 `reboot-reason@48`，`bits = <1 7>` 并接到 `nvmem-reboot-mode` 的 `mode-recovery/mode-bootloader`；是 BL 启动模式字段，容量 7 bit，不能挪用或猜邻接偏移。vendor 参考 `kernel/dts/reference/stock-elden.dts` 中其余 SDAM block 也已有热/显示/触觉/USB/LED 等既有归属，无自由块或关机期 SPMI 访问证明；不猜改 PMIC/IMEM | **排除**；禁止借用/猜改 |
| SoC SRAM/SMEM/Coresight | 需有所有权、容量、关机期时钟且跨冷复位保真 | DTB 的 `sram@c3f0000` 是 `qcom,rpmh-stats`（0x400），`sram@17b4e000` 是 SCMI `arm,scmi-shmem`（0x400），`smem@81d00000` 是跨处理器 SMEM；不是留给本观察者的区。C1 `CONFIG_CORESIGHT=m` 等 sink 模块需要 DRAM/SMMU/时钟，不是可独立保留原行的 late reboot 通道；未分配/未验证持久性 | **未证实，不占用** |
| 显示/`tty0`/复位原因 | 只能人肉看屏或给重启类别 | 生产屏态 Off/4；显示不是可程序读回的持久端，不能作为原行独立记录端；PSHOLD/新 NCM UUID 也不能代替原行 | **排除** |

`serial@a9c000` 的 pinctrl 只说明 SoC 复用关系，不证明该 pin 在板上有测试点、外部电平转换、供电或关机可用；即使将来查到测试点，也要单独验证 GENI `.shutdown` 之后是否还能发出末行、以及不以改变 console/Plymouth 行为为代价。当前没有证据支持拆线、改 DT 或增加真机故障轮。

## 4. 还需做什么 / 需要用户决定

### 4.1 当日收尾与待办（2026-12-30）

- 用户已明确：设备**没有物理 UART、没有拆机条件**，但**可以上机**；今天判断继续寻找稳定板端晚期打印出口没有明确收益，先收尾，不投入更多稳定通道工程。
- 待办已登记为 `t-20261230-904c50`（后续由用户选择：激进上机直接排除法 / 另批实验 C1 镜像晚期落盘路线 / 停止取证）；原单 `t-20261229-02f2ae` 保持未结案。
- 本节第 2 条的 UFS 晚期落盘实验镜像变体**未获批准、未开始、未上机**；今天没有设备操作、没有取设备锁、没有新增故障轮，设备状态与上一轮收尾相同。后续若走激进上机排除法，仍应先明确当次授权边界、备份/回滚路径和落盘要求，不把失败轮或 QEMU 结果倒填成真机原行。

1. **当前可交付的结论**：捕获点与取信协议已由同核 QEMU 离线实证；独立出口只有 QEMU 仿真端有实证。没有足够证据将任何板端通道写入生产核或追加 H2 故障轮。
2. **板端通道下一最小验证（另行授权、非本轮）**：
   - 先做**不接线**的板级确认：提供或允许查板图/可拆机检查入口，确认能否不拆机接触独立 UART TX+GND、电平/耐压、脚位归属和关机期供电；若没有，就明确停止在 QEMU，不能把 QEMU 结果降格当判据。
   - 若有可接触独立 TX：先做不改 console 的纯输出旁路 QEMU/静态验证，再在正常（非故障）重启上分别做两次 fresh RAM 对照，确认原行、UUID、观察开销、`debug_locks`、控制台/Plymouth 和屏态均无偏差；未连续两次见末行前不定为可用通道。
   - 只有通道有效且另行授权后，才讨论 F0/F1 配对；不能为了“等更久”或“再轮一次”倒推根因。若所有板端出口都不成立，H2-C1 严格根因继续保留**未证实**，不再消耗故障轮。
3. **仍需用户确认的门**：是否值得投入板图/拆机检查物理 UART 或接受“无独立板端出口，停止取证”；任何真机重启、注入、刷写、安装、部署都需要新授权并先过对应 QEMU 全链和 `device-lease` 规则。

## 5. 可复现入口与证据索引

在仓库根目录，`K` 为 C1 构建树，`B` 为实验 bundle。先核对构建指纹，绝不能用同名异构建：

```sh
export K=/tmp/dwc3-h2-c1
export B=device/out/dwc3-h2-c1
(cd "$K" && sha256sum .config arch/arm64/boot/Image arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb vmlinux)
cmp "$B/readback/dtb" "$K/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb"

# 本轮模块只在 device/out 的 C1 副本上编译，未改原树：
w=device/out/h2-late
mkdir -p "$w/mod"
cp -a --reflink=auto "$K" "$w/k"
cp kernel/general/drafts/h2-late-qemu/{Kbuild,h2_late.c} "$w/mod/"
KDIR="$w/k" JOBS=1 bash kernel/build/scripts/build-kernel.sh M="$w/mod" modules
sha256sum "$w/mod/h2_late.ko"  # ca298877…

# 10-case 可重放 QEMU（保留原归档输入，不改原盘；输出目录须为空）
python3 forensic/scripts/h2-late-qemu.py "$w/k/arch/arm64/boot/Image" \
  "$B/trace-overlap.904OrWG2/a1.cpio.gz" "$w/mod/h2_late.ko" "$w/final" \
  restart restart busy poweroff command no-time no-console ignore-serial ignore-serial disconnected

# 离线变异测试与既有四轮回归
python3 forensic/scripts/test-h2-late-qemu.py "$w/final"
bash kernel/usb/scripts/hs-mux-h2-live-test.sh
python3 kernel/usb/scripts/hs-mux-h2-c1-test.py
python3 kernel/usb/scripts/hs-mux-h2-c1-check.py --trace-only \
  kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f?-pulse?/pulse1
python3 kernel/usb/scripts/hs-mux-h2-c1-check.py \
  kernel/usb/reports/artifacts/dwc3-v19-h2-c1-a1-causal-20261230/a1-f1-pulse?/pulse1
```

本轮证据全部在 [artifacts/h2-c1-late-restart-20261230/qemu/](artifacts/h2-c1-late-restart-20261230/qemu/)：`result.txt`（矩阵与读数）、`offline-tests.txt`、`regression.txt`、每条用例的 `serial.txt`/`run.json`/`mailbox.txt`，以及 systemd pair 的 `trace.txt`/`trace.samples.txt` 和断串口的 `trace-before-replay.txt`/`trace.txt`。旧的时间对照与 C1 指纹仍在[同一 artifacts 目录](artifacts/h2-c1-late-restart-20261230/)的 `crosscheck.txt`、`c1-static.txt`、`c1-boot-facts.txt`。

本轮未运行真机命令、未 acquire 设备锁、未改 `kernel/linux`/C1 原树、未安装/部署、未提交/推送/外发；既有四轮回放结果保持 4/4 与 2/2 不变。

[pitfall-ramoops]: ../../device/pitfalls/sessions/927-ramoops跨复位不保内容-dump区为0时dmesg区根本不建.md
