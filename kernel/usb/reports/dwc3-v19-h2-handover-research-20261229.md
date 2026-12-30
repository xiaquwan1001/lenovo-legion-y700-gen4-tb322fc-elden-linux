# USB HS mux v19 / S1：H2 双口交接调研（2026-12-29）

**16 条离线调度，8 条推迟 worker 的路径全部吞掉中间的 NONE；旧 v19 实机 4 次 xHCI 移除中 2 次超过 100 ms，最长 317.657 ms；535 个采样里双伙伴 0 次。** 三者分别是可达路径、软件拆除时长、采样覆盖率，不是故障概率或电气测量。**H2 未解。现有 `usb_role_switch_set_role(NONE)` 没有“已断开且保持断开”的语义。**

**建议先做离线的“停住并保持”接口原型和硬件查证，保留 S1 对重叠请求的拒绝，不恢复自动交接，不推 v20。** 不能取得控制器停机与路径隔离证据时，不能以 NONE、超时或“上一次无伙伴”放行换口；严格模式应拒绝未证明的换路，必要时只支持经验证的固定口。现有 S1 *没有* 这道严格门。

- **同为 device**：可以研究保留同一个 UDC/gadget 实例，但要结束旧 USB 会话。走现有主动软断开再连接路径会做 `DCTL.CSftRst`，不能承诺零 reset。自然拔线后不做这种本地主动复位是另一条有条件路径。
- **同为 host**：可以研究保留 xHCI 和 root hub，但须让旧 child 真正离线、禁止旧流量和自动重连、再允许新枚举。当前本板若先处理完 NONE，会走 **H→D→H**，不是保留 host；若合并成 H→H 又没有断开保证。
- **异角色**：保留正常的角色拆建，增加切线前的停止点和切线后的启动许可。换路不等于断开，断开也不等于 VBUS 已关。

本轮只读源码、公开邮件、规范文本和旧日志，宿主机跑 C 对照。没有改内核、板 DTS、[已发 v19](../../dwc3/usb/drafts/dwc3-v19-20261229/) 或 [S1 增量](../../dwc3/usb/drafts/dwc3-v19-sashiko-20261229/)，未上机，未外发。

## 1. 基线和新证据

2026-12-29 06:12 UTC 复查：[Greg usb-testing](https://git.kernel.org/pub/scm/linux/kernel/git/gregkh/usb.git/commit/?id=190437dbf86ed6ae20b8d57d45f9c559c49abfe9) `190437dbf86e`，[mainline](https://github.com/torvalds/linux/commit/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7) `ec4bfec84a86`。两树对照 **13/13** 个选定文件 Git blob 相同，含 role API、DWC3、UDC、UCSI、hub、mux；非全树比较。[逐文件 ID、规范包散列、lore 查询](artifacts/dwc3-v19-h2-20261229/upstream.txt)。下文行号以 `/tmp/dwc3-v19-sashiko` 的 S1 `d369dafbe5e4a262f19df396cfe648a32e539383` 为准；v19 为 `5de9bd696e7a367a5c63b87789b08c87d51c9f0b`。七枚只涉及角色、绑定和维护者文件，DWC3 未改。板级文件是工作树叠加，不在七枚内。

### 旧窗口：两个独立时钟内分别相减

[提取结果与行号](artifacts/dwc3-v19-h2-20261229/witnesses.txt) · [kprobe 原始记录](artifacts/dwc3-v19-hwtest-window-20261229/device/kprobe.log) · [设备 dmesg](artifacts/dwc3-v19-hwtest-window-20261229/device/dmesg-full.txt)

| 次序 | 同 task 的 `dwc3_host_exit` 入口 → `dwc3_set_prtcap` 入口 | 同 task 的首条 xHCI `remove, state` → bus 1 注销日志（bus 2 先注销） |
|---|---:|---:|
| 1 | L24–25，64.599 ms | L4299–4305，64.348 ms |
| 2 | L48–49，85.674 ms | L4895–4910，85.080 ms |
| 3 | L72–73，104.640 ms | L5217–5223，104.381 ms |
| 4 | L96–97，321.640 ms | L5501–5538，317.657 ms |

入口到入口含中间工作及调度，不是函数净耗时。后一列甚至不需要将 ftrace 与 printk 对钟。**100 ms 不是软件拆除上界**；不能反推主机在这段时间持续驱动总线。第 4 次 L5500 已先有 `usb 1-1: USB disconnect`，第 3 次 L5217–5219 则是先 remove 后 child disconnect；移除中产生的 disconnect 消息不证明此前发生过物理断线。另有 L4574、4684–4720 同一 host 窗口中 `1-1` 出现设备号 2、3、4，期间没有对应的 host 重建：这是保留 HCD 时子设备能重新枚举的旁证，原因及是否移动线缆未证实，不能算双口交接。

[watch.tsv](artifacts/dwc3-v19-hwtest-window-20261229/device/watch.tsv) 第 5/7 列 `1/0=384, 0/0=95, 0/1=56, 1/1=0`。字段非原子，采样间仍可漏事件。[events.log L53–63](artifacts/dwc3-v19-hwtest-window-20261229/device/events.log#L53-L63) 有无伙伴间隙。#10/#12/#14 在 kprobe L103–110、119–126、135–142 都是 select 入口 → `dwc3_set_role` → worker → QCOM notifier；所测重建函数零命中，**不是只切 mux**。[探针定义](artifacts/dwc3-v19-hwtest-window-20261229/window-watch.sh#L45-L65) 无入参、返回值、线路与对端捕获。不要从函数名推定具体 role 或硬件动作。[S1 仅长边单口](artifacts/dwc3-v19-sashiko-20261229/ram.txt)，不是上述实机样本。

### 新对照：用真实函数制造两种合法执行顺序

[Python 提取器和日志配对](../scripts/hs-mux-h2.py) · [C 桩及断言](../scripts/hs-mux-h2.c) · [输出](artifacts/dwc3-v19-h2-20261229/witnesses.txt#L14-L36)。GCC 15.2 与 Clang 21.1 输出一致。用 `git show` 提取 S1 的 `usb_hs_mux_update/select`、DWC3 role set/get、排队和整个 `__dwc3_set_mode`、两个 QCOM notifier。模拟同一 work 在首次快照前仍 pending，或在 B 事件前完整执行；锁、PM、GPIO、寄存器、IP 版本分支、host/gadget init/exit 等为桩。计数是**函数调用**，并非 IRQ、真实时间、并发调度分布或物理断开；没模拟 worker 已在中途的全部交错。

从 A 稳定占用出发，输入 `A:NONE → B:数据`，B 之前未被拒。两方向 × 四种角色 × 两种调度。H、D 为本机模式，N 为请求，不是第三种 DWC3 PRTCAP。

| A→B | worker 到 B 请求后才取快照：选线时模式 / 总 exit 次数 | 先处理完 N：选线时模式 / 总 exit 次数 | 风险 |
|---|---|---|---|
| D→D | D / 0 | D / 0 | 前者无 N 通知；后者通知也未停 gadget |
| H→H | H / 0 | D / 2 | 前者可能延续旧 child；后者重建两次，中间可能有 gadget |
| H→D | H / 1 | D / 1 | 前者先把 host 接向新 host；后者默认 D 不代表禁止提前连接 |
| D→H | D / 1 | D / 1 | 即使 N 已处理，切线时仍为 D，不是静默证明 |

**四个补充见证**：① B:H 被拒、A:N、B:H 再被拒、B:N、B:H 可选 B，推迟 worker 则仍零 N 通知；② D→N 排空后 `.get=D`，override 清，注入 `pre_run_stop(true)` 后 override 又置位且 glue 仍为 N；③ 注入 glue 获取 PM 引用失败，N 返回 0，glue 仍 D、`reset_failed=false`；④ 注入 host init 失败，`.get=H`，再报 H 没有重试 init。后两项是错误传播对照，不是本板故障记录。

```sh
# 仓根；只重算旧日志可去掉 --tree 与 --rev。--tree 需要含 S1 对象的独立树。
KDIR=/tmp/dwc3-v19-sashiko
a=kernel/usb/reports/artifacts
for cc in cc clang; do
  HOST_CC="$cc" python3 kernel/usb/scripts/hs-mux-h2.py \
    --trace "$a/dwc3-v19-hwtest-window-20261229/device" \
    --tree "$KDIR" --rev d369dafbe5e4 | diff -u "$a/dwc3-v19-h2-20261229/witnesses.txt" -
done
```

## 2. 为什么先报 NONE 仍不足

[Thinh 12-15 原文](https://lore.kernel.org/linux-usb/ayHJ_BFwMt5vPJWV@vbox/) 问的是为何同角色重建，不是要求永不复位；要求独立驱动、独立节点、双向测试、基于 usb-testing。[12-18 跟进](https://lore.kernel.org/linux-usb/ayR69kwk7o5kTlHi@vbox/) 还要求 host 和 device 都测。两封已核公开 raw。[Sashiko H2](https://lore.kernel.org/all/sashiko-outbox-291133@kernel.org/) 指出的顺序风险成立，但其 NONE-first 建议对当前 DWC3 不是充分条件。

1. [v19 驱动 L45–58、107–154](../../dwc3/usb/drafts/dwc3-v19-20261229/0002-0003-work/usb-hs-mux.c#L107-L154) 按先到者选，旧口 N 可直接选等待口；同角色跳过通知。[S1 第④枚](../../dwc3/usb/drafts/dwc3-v19-sashiko-20261229/0004-usb-roles-separate-HS-mux-ownership-from-the-selecte.patch) 后 `drivers/usb/roles/usb-hs-mux.c:41–117` 分开 owner 与 selected：重叠 B 被 `-EBUSY` 锁住，A:N 释放 owner 而不移线；B 要自己 N 再请求。**若 B 的第一条数据通知落在 A:N 之后，根本没置 blocked**。旧口 N 同步失败才有 `reset_failed`；空闲任一口 N 成功即可清。非 N 失败时新线路已选且保留占用，不能假定失败会退回安全态。cleanup L128–146 也不等完成。
2. [role API](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/include/linux/usb/role.h#L10-L64) 只有 set/get 等，无完成令牌。S1 `roles/class.c:78–128,337–358,518–529` 单 switch 锁内调 `.set`，返回 0 即更新缓存并发 uevent；`.get` 可读缓存或驱动。注销等 callback，不等驱动另排的 work。
3. [drd.c:449–521](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/dwc3/drd.c#L449-L521) 在注册 switch 前已排默认模式；N 映射默认 H 或 D，本板未指定 `role-switch-default-mode`，故 D。`.set` 无条件返回 0，`.get` 看当前模式或默认值。**首次 B 到来时也可能已经有默认 A 路径和运行中的 UDC**，不能只对 `owner != NULL` 的交接设门。
4. [core.c:191–350](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/dwc3/core.c#L191-L350) 更新共享 `desired_dr_role/requested_role/pending`，排同一个 `system_freezable_wq` work。取快照前可覆盖；取完快照后新请求不能撤回本轮动作。worker 持 `dwc->mutex`，先 PM、`pre_set_role`，再判同模式直接退出；异模式先 exit，特定 IP 才 `GCTL.CoreSoftReset` 等 100 ms，然后写 PRTCAP 再 init。L186 已更新 `current_dr_role`，init 出错只记日志。**flush 完一次 worker 也不是持久停止**：它可能刚启动默认角色。`get`、uevent、glue 入口、返回值都不是完成条件。
5. [dwc3-qcom.c:119–132、644–688、784–797](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/dwc3/dwc3-qcom.c#L644-L688)：OTG 默认 `current_role=D`，不是已连接证明。同值早退；值变且 PM 成功时按**旧值** D→非 D 清，H/N→其他置位（包括 H→N、N→H）；PM 失败直接返回。QSCRATCH 同时影响 HS session-valid 和 SS `LANE0_PWR_PRESENT`，不是 VBUS 电源开关。`pre_run_stop(false)` 不清，`true` 无条件置位。故即使 N 真送到也不能据此断言已关、持续关，或 USB3 不受影响。

### 事件源及旁路

- [UCSI 动态路径 L1350–1427](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/typec/ucsi/ucsi.c#L1350-L1427) 由 partner type 推导角色，**不是 `!CONNECTED ⇒ NONE` 的显式门**。L1392 的 `!USB && (quirk && !USB4)` 不能简写成 `!USB`；[GLINK L375–390](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/typec/ucsi/ucsi_glink.c#L375-L390) 中本板 sm8550 fallback 只有 `DELAY_DEVICE_PDOS`，非 X1E。反之[初始注册 L1966–2004](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/typec/ucsi/ucsi.c#L1966-L2004) 无 USB flag 即 N，即使在位也可能 N。动态路径默认类型、附件等也可给 N。不能把 N 计作 CC 拔线，不能假设所有断开都会送到 N。
- `ucsi.c:1467–1603` 在 `con->lock` 下读状态；连接变化先报 role 再注册/注销 partner，partner change 还可再报。`EVENT_PENDING` 与异步读取不是两个口的物理时序记录。设置失败只记错，初始化还把错误清零；延后 `ucsi_check_connection()` 在前后均连接时立刻返回，resume L2246–2248 同样不能保证重发。`ucsi_glink.c:327` 服务掉线走 unregister，`ucsi.c:2030ff,2466ff` 不能当成可靠 N 通知。故既有“先 B 被拒且一直等不到重试”，也有“物理已重叠但回调顺序看似先拔后插”。
- 泛用驱动不能假设上游调用者都像 UCSI：[TCPM](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/typec/tcpm/tcpm.c#L1323-L1376) L1230–1240、1360–1366 在 TCPC `set_roles` 前调用 role switch，错误可中断后续步骤；L5211–5217 reset 时未检查 mux 返回。[usb-conn-gpio.c:105–115](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/common/usb-conn-gpio.c#L105-L115) 报错仍可开 host VBUS 并记 `last_role`。**拒绝数据不等于拒绝供电**，等待未来的 TCPC 操作才返回还可能形成自等待。
- `drd.c:520` 允许控制器 sysfs 直写；[debugfs.c:430–452](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/dwc3/debugfs.c#L430-L452) 直走 `dwc3_set_mode`，可改 desired 而不改 pending 的 requested。控制器写入、UDC bind/soft_connect、恢复与故障恢复都需受同一个停止状态约束；只给两个 mux switch 加锁不够。

## 3. 要证明的四件事

**① 线和电源。** [板图片段](../../dwc3/usb/drafts/dwc3-v19-20261229/dts-work/board-dts-v19-snippet.dts) 与本地 `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts:1287–1363,2026–2077,2970–2975,3064–3113,3164–3206`（SHA-256 `592f8d73b2e7b9ce8ebe61777e77169af05fce0e0160921171b239b17b464ad8`）：两口双角色，GPIO29 低长边/高短边，长边另有独立 SS 路径。`sm8750.dtsi:3083–3084,3200–3201,3237–3238` 指向 M31 eUSB2 和 QMP。**非选中长边仍可能有 SS**；先限制 USB2-only 线材/伙伴再讨论共享 HS，SS 可用的组合要另证互斥，不能从 GPIO 推出整口隔离。

- [原厂 DT L3024–3054](../../dts/reference/stock-elden.dts#L3024-L3054) 有 UCSI GPIO `0x1d`、NXP repeater 供电、复位和 C1/C2 参数；[板参考 L980–986、1049–1052](../../dts/reference/upstream-pengyuluo/sm8750-lenovo-elden.dts#L980-L986) 有固定输出和共享注释，均不是开关原理图。`drivers/phy/qualcomm/phy-qcom-m31-eusb2.c:172–193,227–241` 向 repeater 转模式；[PTN3222 L23–49](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/phy/phy-nxp-ptn3222.c#L23-L49) 只有 init/exit，不能把其 reset 当双口 OE。FSA4480 在板图接 SBU，`drivers/usb/typec/mux/fsa4480.c:82–129` 对 `< TYPEC_STATE_MODAL` 仍开 USB，35 µs 注释是 **SBU**；不能推论 `TYPEC_STATE_SAFE` 隔离 D+/D−。开关型号、所在段、BBM（先断后通）、OE、掉电漏电与 VBUS 防反灌未证实。[Rob 的硬件问题](https://lore.kernel.org/all/20261228160900.GA437253-robh@kernel.org/) 仍成立。
- [gpio-mux L26–84](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/mux/gpio.c#L26-L84) 以 `GPIOD_OUT_LOW` 取线，1 pin 即两态，`.set` 不提供线路确认；`mux-supply` 是 probe 时可选使能。本板未配 idle；[mux core L139–156、323–390、487–499](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/mux/core.c#L487-L499) 默认 `MUX_IDLE_AS_IS`，deselect 释放独占，不是高阻；select_delay 等的是**改变状态之后**。GPIO provider 不接受负的 `MUX_IDLE_DISCONNECT`，其他 provider 如 `drivers/mux/adgs1408.c:40,85` 有此语义，并不说明其适用于 USB。普通 deselect 再 select 中间还可能有别的 consumer；专用提供者要保证整个隔离期间的排他性。`states >= 2` 不能说明存在断开态。
- [USB Type-C R2.5 原包](https://www.usb.org/sites/default/files/USB%20Type-C%202.5%20Release%20202603.zip) §4.5.2、§4.5.2.2.5.2、§4.5.2.2.9.1–2：DR_Swap 与 PR_Swap 分离；常规 Attached.SRC 要持续供电，退出看 CC；常规 sink 退出看 VBUS，PD 交换、复位等有例外。不能用切 VBUS 模拟拔线。先查每口 source/sink、限流、放电、隔离与反向电流、固件对双源/双 sink/混合模式的约束。数据路径必须符合对应口会话有效性；无旧电源时不能借另一口反向驱动上拉。只看软件 `power_role` 不够。

**② 对端识别断开。** [USB 2.0 原包，含 ECN](https://www.usb.org/sites/default/files/usb_20_20250603.zip)，只核文本：`usb_20.pdf` §7.1.5、§7.1.7.3、表 7-13、§11.5.2；`USB 2.0 DCR ECN.pdf` 对 §7.1.7.3 的替换及 Type-C §3.7.8.5。LS/FS 是下行口**不驱动时**连续 SE0 超过 `TDDIS`（检测范围 2.0–2.5 µs）；进入 Suspended/Disabled 时计时器有 4 ms 屏蔽条件。活动 HS 看终端移除后的反射，在延长 SOF EOP 无跳变 32 bit 后的 8 bit 内采样包络，阈值按 DCR ECN，不能照抄旧电压或只看 SE0。挂起无正常 SOF，须另测唤醒/回落（§7.1.7.6）。`Connect Timing ECN.pdf` 的 `TCON_RST ≥ 100 ms` 是**新连接后、总线复位前**系统消抖；不是交接断开时间。高阻≠主动拉 SE0，芯片内部短 BBM≠对端已辨别断开。旧主机的系统日志是实验见证，不是设备侧能同步等到的通用 ACK。

**③ 本地旧会话结束且不再启动。** 下面是拟议的判据，不是当前 role API 的承诺。

| 本机旧角色 | 可以复用的实现和需要补的条件 | 哪些现象不够 |
|---|---|---|
| D | [gadget.c:2678–2902](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/dwc3/gadget.c#L2758-L2902) 处理 EP0、结束活动传输、清 RUN_STOP、保持 IRQ 能清事件、轮询 `DSTS.DEVCTRLHLT`，再停 EP；须检查真实返回、同步 IRQ/请求回收、完成 function 断开并阻止重新上拉。已挂起或未运行需另证安全，不能只看缓存。| `pullups_connected=false` 在轮询前就写；即使超时 L2827 也置 NOTATTACHED，重试还可早退。`usb_gadget_disconnect()` 可能仅改缓存；[udc/core.c:765–825、1186–1195、1463、1683–1684](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/gadget/udc/core.c#L765-L825) 的 VBUS 处理是异步，默认 true，bind 可触发 connect。|
| H | 优先在**真正拔线或隔离**后保持 xHCI 运行让下行口检测断开。匹配本次端口及代次的连接变化、`CCS=0`/port 不再 enabled、旧 child 被移除、旧 URB/端点/slot 清理完成，保持端口不可重新枚举直到授权；无 child 也需确认无进行中的枚举。异角色可走 [host.c:231–239](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/dwc3/host.c#L231-L239) 注销 xHCI，另补实际停止成功判据。| [xhci-hub.c:1111–1125](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/host/xhci-hub.c#L1111-L1125) 变化位并非断开完成；[hub.c:5670–5740](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/core/hub.c#L5670-L5740) 可能复用旧 child。`xhci-plat.c:454–486`、`core/hcd.c:3025–3087` 做移除，`host/xhci.c:121–139,690–711` 的 `xhci_halt` 等 `STS_HALT` 有错误，但 `xhci_stop` 不回传 halt/reset 结果。日志、void exit、总线号变化都不是硬件握手。|

Host 不能要求“先关掉 SOF，然后靠 SOF 检测 HS 断开”。有独立 OE 时先禁止新业务、隔离旧支路并维持 root port 检测，待旧 child 清退再开放新支路；无 OE 且旧设备仍连着时，不能只等 `CCS=0`。可研究 usbcore/HCD 协作的端口禁用与恢复，**不是从 mux 写 PORTSC 或 sysfs**。[port.c:117–178](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/core/port.c#L117-L178) 是先断 child 再操作电源的参考；`xhci-hub.c:270–271,650–681` 需看 `HCC_PPC`，`dwc3/host.c:28–63,148–151` 在 host init 清 PP 是防 glitch，不是换路屏障。[Linux 端口电源文档](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/Documentation/driver-api/usb/power-management.rst#L569-L585) 明确逻辑 off 不保证 VBUS 消失。若切掉数据但继续供电，旧外设甚至可保留地址进入 suspend；回接也要重新 reset，不能假设外设已掉电。

**④ 新连接不是旧会话续传。** USB 2.0 §7.1.7.3、§7.1.7.5、§9.1.1.3–4：HS 设备先以 FS 接入，再经总线 reset 握手；挂起保留地址，reset 后回默认地址。抓新 reset、地址分配和配置，不能以地址数字不同作判据。`gadget.c:4189–4220` disconnect IRQ 与 `:4222–4302` reset IRQ 不同，后者才显式清 DCFG 地址。主动重连 `:2832–2849` 调 [core.c:371–409](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/dwc3/core.c#L371-L409) 做 DCTL reset，重设事件缓冲/EP，再 RUN；还要补查未传出的 `__dwc3_gadget_start()` 错误。分开记录 **实例重建 / PRTCAP 和 GCTL reset / DCTL reset 与 RUN_STOP / USB 总线 reset**。保留前两项不变不表示后两项为零。仅自然断线、真实 disconnect 事件和新枚举均可证明，且中间不会误接时，才评估无额外本地软重连。

## 4. 方案取舍与最小改动路径

| 方案 | 能证明什么 | 本板与通用边界 |
|---|---|---|
| S1 不接等待口 | 互斥和同步错误处理；重叠回调不自动切线 | 等待口可能永久无数据；快速独立通知、默认路线、掉线恢复和物理重叠未覆盖 |
| NONE-first + sleep / poll / flush | 至多改请求顺序；若 provider 自己有同步保证才另论 | DWC3 有上述反例；默认 host 的控制器同理不能假设 N 停 host。不得给 DT 增加猜测的延时 |
| 可确认的控制器停止并保持 | 明确谁结束了旧会话、何时可以选线、谁准许重启 | 优先做 D→D。H→H 需要真实断开或端口级 gate；H↔D 必须在旧角色结束与新角色启动之间停住。即便控制器已停，也不能证明模拟开关不会短接两个外部端口 |
| 真 OFF/OE + 受控选路 | 若有硬件资料及实测，可在 A→OFF→B 期间隔离两端、保持断开并等待检测 | 仍需清理旧会话、验证目标角色与供电，不能只延长 OFF；本板无已知 OFF，通用 binding 无此保证。应在实际 provider 描述硬件，不虚构 GPIO、第三状态或借 repeater 供电 |

**建议的下一步（设计，不是已存在的 API）：**

1. 保持 connector、仲裁与 GPIO 在独立 mux 驱动。把“逻辑需求”“实际路由”“控制器是否保持静默”分开。先只做可拒绝的 `prepare → held → commit/abort` 原型，针对持有独占权限的消费者，按 controller 能力显式选择，不改普通 `NONE` 的 ABI。`prepare` 不得是可被下一次 set 覆盖的同一个 desired 字段。无能力返回不支持，不能退化为 sleep。DWC3 只负责会话生命周期，不知道 A/B 或 GPIO。
2. **先做 D→D 和负例**：控制器独占并禁止新启动，记录代号；在旧线仍选中时完成软断开/回收，确认 halt 且保持。若有真实 OFF 可先隔离、再完成清理；没有 OFF 只允许在已证实物理分离/开关不桥接、两口电源和 SS 都符合条件时移动。收到本代 `held` 后再读目标连接、角色、供电与撤销状态；选择并确认稳定后才允许 `commit` 恢复 gadget。保留原本未绑定、被用户禁用或 deactivated 的意图，不强拉起。H→H 另做 host port 能力；否则拒绝在线同 H 交接。异角色把旧 exit 和新 init 拆成两阶段，不借默认 D 中转。即使第一笔没有 owner，也须处理固件/默认角色；若 provider probe 已会动线，必须更早有安全默认态，否则软件接管前无保证。
3. **并发和失败**：目前锁序为 UCSI `con->lock` → port `sw->lock` → mux mutex → controller `sw->lock`；worker 自持 `dwc->mutex`，短持自旋锁。不要在该调用链内等待依赖同一把锁、PD 后续动作、冻结队列、解绑或回调的完成；不要持自旋锁等 IRQ。可用独立有序工作和代号，短锁记需求，释放回调锁再等待；完成方不回调持锁的上层。若异步接受，必须区分“已接受”和“已应用”，提供失败可见性，不能向要求同步结果的 consumer 谎报成功。`.get` 或旧请求不能证明 fresh attach；UCSI 没有现成的跨口原子快照/会话代号，需生产者协作，拿不到就不自动接管。
4. **从 prepare 到 commit 都要防重入**：本代令牌独占，外部写与启动请求拒绝或排队；撤销、换代或设备移除令旧完成失效。选路前后均复核；选路失败、重读失败、PM/IRQ 超时或目标消失保持停止，有 OFF 则回 OFF，无 OFF 则记录未知/原路线并禁止启动，不回滚已断开会话。停止本身失败时不可宣称静默；不要移线，有独立隔离才可紧急断开。`gadget.c:2889–2899,4832–4864,5032–5058` 涉及 `connect_mutex`、错误恢复和 resume，`core.c:2632–2641,2700–2708` 可重入 gadget；保持 PM 引用且在 suspend 前完成或取消，resume 后重新确认，不能在冻结期等 `drd_work`。unbind 先阻断新请求、唤醒/取消在途代号、排空 work 后释放引用，不能让 `drd.c:594–605` 的注销与回调互等。

[两条 supplier 报错 L59–60](artifacts/dwc3-v19-sashiko-20261229/ram-dmesg.txt#L59-L60) 的 `0x180` 是 `DL_FLAG_INFERRED | DL_FLAG_SYNC_STATE_ONLY`（`include/linux/device.h:449–450`）。`drivers/base/core.c:2218–2246,2297ff` 符合父设备代子节点建宽松链接；L836–859 有 supplier 未就绪、consumer 已 probe 等拒绝条件，**具体分支未证实**。这不是数据断开或 PM 顺序的证明；单口枚举也不证明解绑排序。与 H2 分开记录，先不改 fw_devlink。

## 5. 上游可借用什么

- [Apple 同步 role RFC](https://lore.kernel.org/linux-usb/20250821-atcphy-6-17-v1-6-172beda182b8@kernel.org/) 和 [树内 dwc3-apple.c:352–395](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/dwc3/dwc3-apple.c#L352-L395)：相同 H/D 可跳过，N 走专用 teardown 后不 init。可借鉴同步生命周期，不是通用停机协议。[DWC2 drd.c:86–161](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/dwc2/drd.c#L86-L161) 也会依默认角色改写 N，只有特定分支 soft-disconnect。[QCOM EUD](https://github.com/torvalds/linux/blob/ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7/drivers/usb/misc/qcom_eud.c#L335-L405) 有独立转发和物理仍接时的虚拟 N，不提供交接屏障。
- [12-22 QCOM 改按 next role 控 override](https://lore.kernel.org/linux-usb/20261222-usb_dwc3_vbus_override-v1-1-1b4c7948b255@oldschoolsolutions.biz/) 有 [12-25 review](https://lore.kernel.org/linux-usb/ay44b3cW-8_11pQ9@hu-petche-lv.qualcomm.com/)，报告对象是 X1E，不是本板。12-28 v7 的 [resume 恢复](https://lore.kernel.org/linux-usb/20261228135115.2721732-5-faisal.hassan@oss.qualcomm.com/) 和 [默认 D 在 probe 置位](https://lore.kernel.org/linux-usb/20261228135115.2721732-7-faisal.hassan@oss.qualcomm.com/) 会影响早期接线假设，[后者仍有评审问题](https://lore.kernel.org/linux-usb/sashiko-outbox-290510@kernel.org/)。均应跟踪、分支对照，不重复做同一修补，不把它们当作 N 的 ACK。
- [角色感知 PHY v5](https://lore.kernel.org/linux-usb/20261215-dwc3-phy-set-mode-ext-v2-v5-3-fbaf1679a0a3@foss.st.com/) 针对 STM32MP25 同模式也传播 N；[GLINK 每口 vbus-supply](https://lore.kernel.org/linux-usb/20261225233603.23795-3-gianfranco.mariotti94@gmail.com/) 针对外置电源开关；[eUSB2 host opmode](https://lore.kernel.org/linux-usb/20261228104540.2483332-1-faisal.hassan@oss.qualcomm.com/) 针对测试信号。都不是双口隔离。以上相关改法未见于本次对应基线文件；[linux-usb 主题检索](https://lore.kernel.org/linux-usb/?q=s%3Arole-switch%20AND%20%28s%3Aquiesce%20OR%20s%3Asynchronous%20OR%20s%3Aasync%20OR%20s%3Acompletion%29) 加三组有日期查询未找到可直接复用的通用 held/commit 机制，非全归档无遗漏声明。

## 6. 分阶段验收矩阵（后续，未上机）

| 阶段 | 输入与对照 | 放行条件；不满足就停在该阶段 |
|---|---|---|
| 0 离线 | 保留本次 16+4 反例；原型增加 worker 已取 N 未退出、B 撤销/改角色、旧完成乱序、同口重复、两口启动顺序、冻结/解绑、PM、EP0/HLT、init、GPIO 失败 | 日志按代号证明 `held < select < start`（真 OFF 可先断）；失败/迟到完成不得启动或恢复旧请求；锁检查无循环。基线反例不能改写成新实现通过 |
| 1 资料与观测 | 原理图/BOM、OE/BBM/关断漏电、两路 VBUS 保护与 SS 去向；先 QEMU 全链，再按仓库门禁准备独立串口及回退 | 明确哪些路径真的能隔离。QEMU 不判 TLMM、UCSI、DWC3、电气；没有电源安全依据不做双伙伴 |
| 2 单口 | 长/短 × D/H，冷启带线、空启再接、移除；先 USB2-only，再单测长边 SS；增加无数据伙伴 | 首次路由和默认模式、CC/PD、两路 VBUS、GPIO、glue、UDC 或 root hub 对时。D 看对端 reset/枚举和传输；H 看正确总线 child 和传输；非目标口无意外会话 |
| 3 先拔后插 | 两方向 × DD/HH/DH/HD = 8 格；先完整拔除并确认，再在受控夹具缩短间隔；HS 和 FS 分开，含空闲/传输/挂起 | A 真实断开或隔离、旧请求停、无错角色暴露、B 独立 reset/枚举和双向数据。DD 分列 UDC 重建与 DCTL reset；HH 看 root hub 实例未换和旧 child 先消失，不能只看 bus 编号 |
| 4 重叠，仅硬件门通过后 | 同 8 格，B 先在位、A 先撤回、两口近同时、B 再撤回、同描述符不同实物，另测长边 SS 活动 | S1 负对照应拒绝且不自动换路；候选无完整凭据也必须拒绝。能交接时才检查独立断开、无旧数据跨口、无反灌/争驱、无旧任务复活；禁止把无采样当通过 |
| 5 故障/耐久 | 重复各格、autosuspend、系统睡眠、GLINK 重建、bind/unbind、并发写入拒绝，危险故障仅离线注入 | 每格报告尝试/成功/拒绝/超时、漏事件、最大等待和首个失败链；一次成功不排除间歇故障。未观测项保留未证实 |

建议统一单调时钟记录 `port/代号/UCSI status+change/role/返回码`、worker 入队与快照、glue 旧新值、PM、实际 RUN_STOP/HLT、PRTCAP、xHCI port 状态和 child 删除完成、mux 动作与错误。旧新两端抓 USB 协议，夹具同时记录 SEL/OE、D+/D−、CC 与双路 VBUS/电流，用共同触发标记对齐；采集缺口不能用固定延时补齐。**首先验 D→D 的 held 能否跨越 PM、UDC 重绑和失败重试；若它都保持不住，不进入双口在线窗口。**
