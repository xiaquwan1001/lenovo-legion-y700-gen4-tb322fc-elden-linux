# 踩坑总表（历史决策证据档案）

> **本目录 = 只追加历史档案，不是日常入口、不必通读**；现行约束/禁止项已收编进 `AGENTS.md`「禁止项与硬断言」。
> 这里只用于按编号追溯结论证据与长因果链。
> 行为/授权标准见 `AGENTS.md`。
> **同一坑多个说法时**按「实测证据优先、日期次之」处理：新证据胜，旧的标 `作废（YYYY-MM-DD）` 或删，不并列两说。
> 在仓根用 `git log -1 -- '*/pitfalls/*.md'` 查最近更新，`git log --follow -- <正文路径>` 追溯单篇。首次检索前运行 `device/scripts/pitfall migrate` 从 Markdown 建库；用 `device/scripts/pitfall check` 核对正文、编号与索引。
> 条目唯一性 = 每个 `#NNN` 在 `sessions/*.md` 里**只被定义一次**；新增条目取当前最大号 +1。
>
> **2026-11-12 去重审计**（`archive/20261219-reports-old/pitfalls-dedup-audit-20261112.md` + `archive/20261219-reports-old/script-cleanup-audit-20261112.md` + `archive/20261219-reports-old/doc-dedup-audit-20261112.md`）：13 组重复已指针化、9 条被推翻条目已加 superseded 标记、`#53/#192/#282–#285` 撞号已让位；**28 个 `#NNN` 的正文只在专题报告**——该欠账 2026-11-20 实测清零：全库 226 条索引、sessions 正文 226/226（机器清单与逐条处置见 `archive/20261219-reports-old/pitfalls-body-backfill-20261120.md`）；原「只在专题报告」条目已在对应主题 sessions 文件补「结论+判据+指针」小节，报告原文仍是细节真源。

---

## 0. 零号纪律（动手前先做这四件事）

- **先查本地既有结论再取证**：`grep -rn -iE "unlock|解锁|rollback|testkey|GPT|EDL" ~/y700-elden/*.md archive/topics/*.md .pi/skills/*/references/*.md`（PITFALLS #87）。
- **动分区/刷写前备份**：**本机 ABL 无 `fastboot fetch`**（实测 `Unable to get max-fetch-size`，**#290**）⇒ 设备侧 `dd if=/dev/disk/by-partlabel/<part>` 后取回 / 官方线刷包解出 / EDL 读回，三选一 + GPT 双表 dump；**写后读回校验**（不看"传输完成"）。
- **单一远程通道的持久系统上不做自锁式实验**（电源/熄屏/网络）；用 `fastboot boot` **零写盘**验证，而非直接改 flash。
   ⚠️ **两种「RAM 启动」别混**（#92/#93）：`-ram` 纯 RAM 变体**不启桌面/会话服务**，只适合内核/引导/分区级验证；
   **功能/服务级测试（桌面、PipeWire、蓝牙音频、Waydroid、相机出流）必须 `fastboot boot` 持久变体**（RAM 内核 + 磁盘根，同样零写盘）。
- **无设备证据不得写「已修复/已解决」**（2026-10-06 新增）：主机侧构建/编译/能进 BDS 一律只算「未上机验证」；间歇性故障**单次样本无效**（须同口径量化 + 单变量 + 长时窗）。见 `archive/topics/SESSION-AUDIT-2026-10-06.md` §3（F2/F4）。
   参 #87、#92、#93、复盘-持久化与睡眠。

> **行为/授权（谁手敲 fastboot、何时停下请用户物理干预、何时可自主执行）见 `AGENTS.md` §1；本节只讲「动手前该掌握的事实」。**

## 节 → 文件 索引

| # | 主题 | 正文 |
| --- | --- | --- |
| 01 | 引导 / fastboot / 重启交接 | [01](sessions/01-引导fastboot重启交接.md) |
| 02 | 内核 / DTS / 构建 | [02](sessions/02-内核DTS构建.md) |
| 03 | 存储 / 分区 / 持久化 | [03](sessions/03-存储分区持久化.md) |
| 04 | 固件 / 外设（反提取 vendor 资源） | [04](sessions/04-固件外设.md) |
| 05 | 设备上装包 / 环境 | [05](sessions/05-设备上装包环境.md) |
| 06 | 脚本 / 工具 | [06](sessions/06-脚本工具.md) |
| 07 | Wayland / 桌面（weston） | [07](sessions/07-Wayland桌面.md) |
| 08 | 恢复 Android / 免解 BL root 资产 | [08](sessions/08-恢复Android免解BLroot资产.md) |
| 09 | WiFi / ath12k / 装包 | [09](../../kernel/wifi-bt/pitfalls/sessions/09-WiFiath12k装包.md) |
| 10 | 桌面 / Phosh | [10](../../phosh/pitfalls/sessions/10-桌面Phosh.md) |
| 11 | 电源键短按不熄屏 = `zwlr_output_power_v1` 每屏只许一个请求者（phosh 拿死 proxy） | [10-桌面Phosh.md](../../phosh/pitfalls/sessions/10-桌面Phosh.md) |
| 12 | 存储 / TF 卡 / 扩分区 | [11](sessions/11-存储TF卡扩分区.md) |
| 13 | userdata 缩容 | [12](sessions/12-userdata缩容.md) |
| 14 | AVB / 免签 / KSU | [13](sessions/13-AVB免签KSU.md) |
| 15 | 睡眠 / 挂起 | [14](sessions/14-睡眠挂起.md) |
| 16 | 过时 / 废弃 / 功能缺陷登记（DEPRECATED） | [15](sessions/15-过时废弃功能缺陷登记.md) |
| 17 | 自动旋转方向锁死 / 开关置灰 — iio-sensor-proxy 启动时序 | [16](../../kernel/sensors/pitfalls/sessions/16-自动旋转方向锁死开关置灰—iio-sensor-proxy启动时序.md) |
| 18 | 设备侧自动化踩坑：会话总线 / DPMS / 传感器总线 | [17](../../kernel/display/pitfalls/sessions/17-设备侧自动化踩坑：会话总线DPMS传感器总线.md) |
| 19 | GUI/GPU 负载压测与「gfx 电源域」读法 | [18](../../kernel/display/pitfalls/sessions/18-GUIGPU负载压测与「gfx电源域」读法.md) |
| 20 | 重启通道 / A/B 槽位 / ramdisk 层叠 / Q28 判据 | [19](../../kernel/display/pitfalls/sessions/19-重启通道AB槽位ramdisk层叠Q28判据.md) |
| 21 | 相机模块加载：一天之内第三次栽在"静默跳过"上 | [20](sessions/20-相机模块加载：一天之内第三次栽在"静默跳过"上.md) |
| 22 | 相机 ⇄ 熄屏 = 互斥（不是"偶发风险"）+ 新工具自测暴露的坑 | [21](sessions/21-相机⇄熄屏=互斥+新工具自测暴露的坑.md) |
| 23 | 构建守卫 & Q28 变量纠正 | [22](../../kernel/display/pitfalls/sessions/22-构建守卫&Q28变量纠正.md) |
| 24 | Q24 复现定案 + Q28「版本串」变量 + 测试协议陷阱 | [23](../../kernel/display/pitfalls/sessions/23-Q24复现定案+Q28「版本串」变量+测试协议陷阱.md) |
| 25 | Waydroid 容器（音频/媒体） | [24](../../waydroid/pitfalls/sessions/24-Waydroid容器.md) |
| 26 | Q28 冷起判定 = 内核构建身份（版本串）法则 + 冷起 A/B 测补丁作废 | [25](../../kernel/display/pitfalls/sessions/25-Q28冷起判定=内核构建身份法则+冷起AB测补丁作废.md) |
| 27 | 跨树驱动比对的方法陷阱：`to_primary_dsi` DSI0/DSI1 伪线索 | [26](../../kernel/display/pitfalls/sessions/26-跨树驱动比对的方法陷阱：to_primary_dsiDSI0DSI1伪线索.md) |
| 28 | Q24 台架/工具链教训 | [27](sessions/27-Q24台架工具链教训.md) |
| 29 | 上游邮件通道 | [28](sessions/28-上游邮件通道.md) |
| 30 | Waydroid 马达透传（vibrator HAL → aw86927 FF） | [29](../../waydroid/pitfalls/sessions/29-Waydroid马达透传.md) |
| 31 | Waydroid 马达透传二期：AIDL HAL 替换 | [30](../../waydroid/pitfalls/sessions/30-Waydroid马达透传二期：AIDLHAL替换.md) |
| 32 | M1-7.3（7.3-rc7 重基树）上机：缺 `=m` 模块被误判为代码回归 | [31](sessions/31-M1-7.3上机：缺=m模块被误判为代码回归.md) |
| 33 | 上游显示栈 bring-up（P1–P2c 臂）：DRM GOOD ≠ 面板有画面 | [32](../../kernel/display/pitfalls/sessions/32-上游显示栈bring-up：DRMGOOD≠面板有画面.md) |
| 34 | 盯“精确 UTS / 单变量打包”的三连坑 | [33](sessions/33-盯“精确UTS单变量打包”的三连坑.md) |
| 35 | WCN MHI 首探必然失败、重发（fresh re-probe）即成功 | [34](../../kernel/wifi-bt/pitfalls/sessions/34-WCN首探MHI必失败重发即成功.md) |
| 36 | WCN 首探修法：只有「整轮重探（fresh probe）」有效 | [35](sessions/35-WCN首探修法：只有整轮重探有效.md) |
| 37 | 构建落点（内存盘）与调试信息实测 | [36](sessions/36-构建落点与调试信息实测.md) |
| 38 | Q28 arm A：命令路径否证、「面板黑」是不变量、以及我们所有「软件侧点亮代理」的集体失效 | [37](../../kernel/display/pitfalls/sessions/37-Q28-armA：命令路径否证与「面板黑」是不变量.md) |
| 39 | **#628** ★ 裸 `make`（不带 `ARCH=arm64`）会按**主机 x86** 求值 Kconfig，静默删掉整个 QCOM 栈 | [628](sessions/38-M1-7.3模块树补建：ARCH与vermagic双坑+相机栈跑通.md) |
| 40 | 能力靠实测不靠 `--help`：`fastboot fetch` 不存在，以及同类的四类「记错」 | [39](sessions/39-能力靠实测不靠help：fastboot无fetch与同类记错.md) |
| 41 | RAM 启动新内核却不先部署模块树 ⇒ 没有 DRM（会被误判成 Q28 坏发） | [40](../../kernel/display/pitfalls/sessions/40-RAM起新内核不部署模块树就没有DRM.md) |
| 42 | 设备侧熄屏自动化两坑：`dpms` sysfs 只读、坏发 boot 上会话「先崩后稳」 | [41](../../kernel/display/pitfalls/sessions/41-设备侧熄屏自动化：dpms只读与坏发会话崩溃.md) |
| 43 | 相机 AE 三坑：软 ISP 无 sensor helper、黑电平、设备无外网 | [42](sessions/42-相机AE三坑：helper缺失-黑电平-tuning.md) |
| 44 | **#43** 相机 AE 正解（libcamera sensor helper）落地：交叉编译、签名、设备时钟 | [43](sessions/43-相机AE正解交叉编译与设备时钟.md) |
| 45 | **#44** 容器侧 camera provider（64-bit 自编 / vendor.img 烘入 / ABI 崩溃 / YUYV 协商） | [44](../../kernel/camera/pitfalls/sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 46 | **#45** 冷起「没有桌面」= greetd 崩；相机「出流成功」与「成像正确」是两件事 | [45](sessions/45-冷起无桌面与相机成像验收.md) |
| 47 | 相机 AE 三个独立 bug：exposureTarget 不可达 / 增益步长被截断 / helper 语义不符（#323–#330） | [46](sessions/46-相机黑帧真根因AGC-target与主机交叉编译.md) |
| 48 | 刷机取证与「相机 App 无画面」的 portal 根因（#331–#336） | [47](sessions/47-刷机取证与相机App-portal根因.md) |
| 49 | 输入法「唤起即崩桌面」根因：phoc 0.55.1 与内嵌 wlroots 0.20.0 的 signal data 约定不一致 | [48](../../phosh/pitfalls/sessions/48-输入法崩溃phoc-wlroots-NULL约定.md) |
| 50 | 设备网络「HTTPS 全废 / git 随机失败」= 0 字节证书配置 + 手机热点 PMTU 黑洞 | [49](sessions/49-设备网络HTTPS全废与PMTU黑洞.md) |
| 51 | 相机 App 一直转圈的真根因：phoc 无键盘设备 ⇒ `wl_seat` 无 KEYBOARD 能力 ⇒ GTK `is-active` 恒为 false（#343） | [50](../../phosh/pitfalls/sessions/50-相机App转圈真根因-phoc无键盘致is-active恒假.md) |
| 52 | **#51** 容器 camera provider 的真根因：`IBinder` vtable 错位 + ELF 符号抢占 | [51](../../kernel/camera/pitfalls/sessions/51-容器camera-provider真根因-vtable错位与符号抢占.md) |
| 53 | WiFi 候选榜塌成只剩已连接项 = 连通态 NM 不复扫（bgscan 86400 s） | [52](../../kernel/wifi-bt/pitfalls/sessions/52-WiFi候选榜塌成1项-连通态NM不复扫.md) |
| 54 | **#637** 用户态改动前先查「发行版/上游是不是已经有了」——phosh 自动旋转磁贴重复造轮子 | [637](../../phosh/pitfalls/sessions/53-用户态先查内置能力-phosh旋转磁贴重复造轮子.md) |
| 55 | 构建机「静默文件损坏」与坏对象 | [54](sessions/54-构建机静默文件损坏与坏对象.md) |
| 56 | **#360** 改内核 config 会改 ABI：模块不重编 ⇒ 早期 panic（指令字节当指针） | [55](../../kernel/build/pitfalls/sessions/55-config改ABI-模块不重编早期panic.md) |
| 57 | **#361** `BindsTo=` + `Restart=always` 不重连：串口日志静默停摆 | [55-config改ABI-模块不重编早期panic.md](../../kernel/build/pitfalls/sessions/55-config改ABI-模块不重编早期panic.md) |
| 58 | **#362** `make olddefconfig` 不带 ARCH 会把 `.config` 写成 x86（ABI 全变） | [57](../../kernel/build/pitfalls/sessions/57-olddefconfig不带ARCH把配置写成x86.md) |
| 59 | **#363** `nohup` 起的设备脚本不随终端中断而死：会持续折腾设备 | [58](sessions/58-nohup设备脚本不随终端中断而死.md) |
| 60 | **#364** suspend 驻留判定：RTC epoch 写错 ⇒ 闹钟永不触发（假阴性） | [06-脚本工具.md](sessions/06-脚本工具.md) |
| 61 | 触屏中文输入法三处「看着在跑其实不通」：缺 `fcitx5-gtk` / fcitx5 抢 IM 槽位 / 自编候选条多余 | [59](../../phosh/pitfalls/sessions/59-触屏中文输入法-GTK-IM模块与OSK槽位.md) |
| 62 | **#365** `loginctl suspend` 异步：DBus 3 ms 返回 ≠ 没挂起，须看 suspend_stats/entry 计数 | [06-脚本工具.md](sessions/06-脚本工具.md) |
| 63 | **#366** 单向闩锁把硬件故障伪装成「不可恢复」：失败标志只置位不清零 ⇒ 所有重试都没到硬件 | [61](../../kernel/display/pitfalls/sessions/61-Q28单向闩锁把硬件故障伪装成不可恢复.md) |
| 64 | **#367** `vermagic` 只比 UTS 字符串：同 UTS 不同 config 的模块树静默用错 struct 偏移（of_node 624 vs 680）⇒ 驱动永不 probe 成功，无警告 | [62](../../kernel/build/pitfalls/sessions/62-vermagic只比UTS-同UTS不同config模块树静默错位.md) |
| 65 | **#368** `reboot2 bootloader` 在设备刚硬复位后「早期」下发 ⇒ 不进 fastboot、USB 完全不枚举 | [368](../../kernel/usb/pitfalls/sessions/63-reboot2早期下发致设备USB不枚举.md) |
| 66 | **#369** 「显示栈已坏」的 boot 上 `phoc` DBus 全超时 + `reboot2 bootloader` 静默无效（device_shutdown 挂住） | [369](../../phosh/pitfalls/sessions/64-显示栈坏时phoc-DBus超时与reboot2无效.md) |
| 67 | **#370** 「概率性」故障先两树 `git diff` 枚举语义差 + 用现成 debugfs 验证，别急着加样本 | [65](sessions/65-概率性故障先diff两树语义差.md) |
| 68 | **#371** 裸 `adb get-state`/`fastboot devices`（不带 `-s`）会把命令发给同总线的**另一台手机**；设备锁 fd 还会被 adb fork-server 继承导致后续脚本永久阻塞（`fuser` 判据） | [66](sessions/66-裸adb探测把命令发给同总线另一台手机.md) |
| 69 | **#372** 背光 4% 伪装成「设备没响应」 | [372](sessions/67-背光4伪装黑屏与容器相机bind从未持久化.md) |
| 70 | **#374** `psci: SYSTEM_RESET2 vendor reset_type=…` 永远不在「这一发」的 dmesg 里 | [374](sessions/68-pstore才是复位深度证据与splash节点名不统一.md) |
| 71 | **#378** 「目标内核可见性」的三个静默陷阱（本轮各踩一次，共三次上机） | [378](sessions/69-kexec目标可见性三连坑.md) |
| 72 | **#380** kexec 实验臂里**别把兜底看门狗关掉**（`elden_q28_nowd`）——否则设备会停在无网络态 | [380](sessions/69-kexec目标可见性三连坑.md) |
| 73 | **#379** SM8750 的 `GICR_CTLR.EnableLPIs` 是 **RES1**：写过 1 之后再也清不掉 | [379](sessions/69-kexec目标可见性三连坑.md) |
| 74 | **#381** 单模块构建四连坑：错 ARCH 的 `make prepare` 清掉 `asm-offsets.h` 的 `TSK_STACK_CANARY`（→ `-mstack-protector-guard-offset=` 空）并带偏 `FTRACE_MCOUNT_USE_*`（→… | [70](sessions/70-模块构建三缺件与错ARCH的prepare清空生成头.md) |
| 75 | **#382** EFI `GUID_DEFINED` 段 `DataOffset` 是**相对 section 头**（不是 GUID 位置），差 4 字节 ⇒ LZMA 全失败 ⇒ 误判「固件里没有 DXE/UFSDxe」… | [71](../../uefi/pitfalls/sessions/71-EFI-GUID段DataOffset差4字节导致反向错误结论.md) |
| 76 | **#383** Gunyah 移植两坑：`drivers/virt/Kconfig` 的 `source gunyah` 在 `if VIRT_DRIVERS` 内 ⇒ 只开 `CONFIG_GUNYAH=m` 被 syncconfig 静默丢弃… | [72](../../kernel/virtualization/pitfalls/sessions/72-gunyah移植两坑-VIRT_DRIVERS门与未导出的set_direct_map.md) |
| 77 | **#384** manifest 的 `kernel_release_matches_image=no` 可能是**假阴性**：查询 `make -s kernelrelease` 的环境少传 `LOCALVERSION=` ⇒ dirty 树被 `setlocalversion` 补尾 `+`，与镜像 banner… | [73](../../kernel/build/pitfalls/sessions/73-manifest的kernelrelease查询口径差一个加号.md) |
| 78 | **#385** 「零写盘」只保证不写分区：模块装进持久根 `/lib/modules/<UTS>` 后，udev 会按 modalias 自动 `modprobe`（实测日用内核重启后 `gunyah_wdt` 被自动加载，尽管 config 未开）… | [74](sessions/74-模块装进持久根会被udev按modalias自动加载.md) |
| 79 | **#386** 全局 `url.git@github.com:.insteadOf=https://github.com/` 把子模块 https 改写成 SSH ⇒ clone 挂死且 **0 字节流量**（不是资源大）… | [75](sessions/75-全局git把https改写成ssh导致子模块clone挂死.md) |
| 80 | **#387** UEFI/异类载荷 `fastboot boot` 三坑：v3 header 被本机 ABL **静默忽略**（`Booting OKAY` 但设备留在 bootloader、fastboot 仍应答 ⇒ 判据看 USB 是否掉线），同 payload 改 v0 才真交棒… | [76](../../uefi/pitfalls/sessions/76-UEFI载荷fastboot三坑-v3不跳与槽被标记unbootable.md) |
| 81 | **#388** 厂商运行时注入的 DT 节点属性可能是**每次开机新发**：同机两次 reboot 后 `reg`（Gunyah RM capid）全变、只有 `interrupts` 恒定 ⇒ 取一个样本就写死进 DTB 会静默失效… | [77](sessions/77-运行时注入的DT节点值可能每boot都变.md) |
| 82 | **#389** | grep -c __symbols__`（0=本坑）。连带：RM 已绑定时 `rmmod` 承载 overlay 的模块 = 拆节点 ⇒ 20 s 内整机复位，须先卸消费者 | [78-主线DTB缺symbols导致厂商overlay-EINVAL与rmmod复位.md](../../kernel/dts/pitfalls/sessions/78-主线DTB缺symbols导致厂商overlay-EINVAL与rmmod复位.md) |
| 83 | **#390** RAM 启动镜像用 `initramfs-slim`（无 `/lib/firmware`）⇒ `q6v5_pas` 在 switch_root 前拿不到 ADSP/CDSP 固件 ⇒ DSP 永久 offline ⇒ `qcom-battmgr` 全属性 `-EAGAIN`、充电/电量全废。 | grep -c lib/firmware`=0 | [79-RAM启动用slim-initramfs导致DSP离线与电源管理全废.md](sessions/79-RAM启动用slim-initramfs导致DSP离线与电源管理全废.md) |
| 84 | **#391** `fastboot boot` 交棒后 USB 变成 **`1d6b:0104`**（composite gadget），且要 **60–90 s** 才枚举… | [80](../../kernel/usb/pitfalls/sessions/80-fastboot-boot后USB变1d6b0104且慢枚举.md) |
| 85 | **#392** RTC 不可写（`hwclock -w` → `-ENODEV`）导致每次开机被 1970 覆盖：节点/驱动/绑定全正常，根因是 DT 缺 nvmem offset cell（`rtc-pm8xxx` 的 `set_time` 无 cell 即返回 `-ENODEV`）。 | [81](../../kernel/audio/pitfalls/sessions/81-PMIC-RTC不可写因DT缺offset-cell.md) |
| 86 | **#393** `RM rejected … Error: 10` 是**十进制** ⇒ 真实 0xA `MEM_INVALID`（`0x10 IRQ_INUSE` 会打印成 `Error: 16`）。 | [82](sessions/82-dmesg里RM错误码是十进制不是十六进制.md) |
| 87 | **#394** vermagic 只比 UTS 串：同串不代表同一构建，加载即随机踩内存 | [394](sessions/83-vermagic同串不代表同一构建导致内存踩踏.md) |
| 88 | **#395** 7.3 的 DTC_FLAGS 变量名按 `target-stem`（无 `.dtb`），旧写法被静默忽略 ⇒ 板 DTB 无 `__symbols__` | [395](../../kernel/dts/pitfalls/sessions/84-7.3-DTC_FLAGS按target-stem命名导致板DTB无symbols.md) |
| 89 | **#399** 入口收敛三连环：① 仓库 `/init`(444行) 与在机 disk `/init`(350行) **不是一个版本** ⇒ 先退役 `local.d` 会静默断 WiFi（模块 0 个、`wlan0` 接口都不存在，但桌面照起）… | [88](../../kernel/wifi-bt/pitfalls/sessions/88-退役local.d前先装init否则静默断WiFi.md) |
| 90 | **#398** `build-manifest.sh` 的 `kernel_sha256`/`kernel_image_sha256` 取自**工作树默认产物**而非实际 `--kernel` 入参 ⇒ 只换 ramdisk、内核取自已解包镜像的 A/B 会记错内核身份（修法：以打包入参为准 +… | [87](../../kernel/build/pitfalls/sessions/87-manifest内核身份取错树里的产物.md) |
| 91 | **#397** 用户态服务跨 init 迁移三连击：① OpenRC 名 ≠ systemd 单元名（`Requires=localmount` 被**静默忽略**⇒服务乱序、greetd 无桌面）… | [86](sessions/86-用户态服务跨init迁移三个坑.md) |
| 92 | **#400** RAM root 的 `tar` 是 busybox ⇒ `--xattrs --acls` 不受支持，会静默丢 capability/ACL | [400](../../kernel/storage/pitfalls/sessions/89-f2fs手术五个工具级坑.md) |
| 93 | **#396** 6.12 的 `gunyah.ko` 是 `[permanent]`（无 `module_exit`）⇒ `rmmod` 永远 `Resource busy` | [396](../../kernel/virtualization/pitfalls/sessions/85-6.12-gunyah.ko无module_exit所以permanent不可rmmod.md) |
| 94 | **#406** `fastboot boot` 的镜像会活过**普通暖复位**，退回 boot_b 必须经 bootloader | [406](sessions/90-fastboot-boot镜像存活于暖复位.md) |
| 95 | **#407** 用陈旧 ramdisk 打包会静默落在 RAM shell：USB 会枚举、但没有 IP | [407](sessions/91-陈旧ramdisk静默进RAM-shell.md) |
| 96 | **#408** GNU ld.bfd 2.46 在 1.6 GB debug 链接上 SIGSEGV：改用 LD=ld.lld（且必须写在 make 参数位） | [408](sessions/92-ldbfd超大debug链接段错误.md) |
| 97 | **#409** 没有 prompt 的 Kconfig 符号「钉 `=y`」钉不住；顺带：载荷加载器会把 builtin 报成 loaded | [409](../../kernel/build/pitfalls/sessions/93-不可见kconfig符号钉不住.md) |
> **索引只放「一句话主题」**：结论、命令、数字一律在正文 `sessions/NN-*.md`（唯一事实源）。
> 单行超过 800 字节即视为「索引在做正文的活」，`scripts/check-doctor.sh` §8 会报错。
> 编号不写死上下界；唯一性由 §8 的正文编号对账保证。
| 98 | **#410** #412 · 迁移门禁三坑：依赖闭包模拟用错 status、管道 SIGPIPE 误判、rsync 漏空目录 | [410](sessions/94-迁移门禁三坑-闭包status与SIGPIPE与空目录.md) |
| 99 | **#413** `fastboot boot` 到「disk root 有问题」的镜像后设备**全静默**：不是慢枚举，是恢复通道根本没起来 | [413](sessions/95-fastboot-boot到disk-root坏掉的镜像后全静默.md) |
| 100 | **#414** #416 · 卡死取证的三个反直觉事实：pmsg 不落地、串口 console 后起、mount --move 之后 /proc 没了 | [414](sessions/96-卡死取证三反直觉-pmsg不落地与console后起与proc搬走.md) |
| 101 | **#417** 门禁脚本里 `grep -r "$REPO"` 会把 13 GiB 内核树一起扫；`grep -qE` 的 rc 在 `if !` 里不能当正则编译判据 | [417](sessions/97-门禁脚本全仓grep与grep-rc误判.md) |
| 102 | **#418** UEFI 异类载荷 repack v0：`--base` 必须是 0x10000000（0x0 被 ABL 静默不交棒） | [418](../../uefi/pitfalls/sessions/98-UEFI-v0-repack必须base-0x10000000.md) |
| 103 | **#419** OpenRC `after elogind` 不等于「elogind 已就绪」：冷起 greetd 抢跑 → 无桌面 | [419](../../phosh/pitfalls/sessions/99-OpenRC-after-elogind不等于就绪-greetd冷起抢跑.md) |
| 104 | **#420** OpenRC oneshot 里的同步 `sleep`（`bt-alias` 等蓝牙固件 30 s）会阻塞串行的 default runlevel ⇒ elogind/greetd/桌面整体晚 30 s… | [100](../../kernel/audio/pitfalls/sessions/100-oneshot-sleep阻塞default-runlevel-与codec读风暴.md) |
| 105 | **#422** 磁盘根的 `/init` preflight 不许要求 `switch_root`（一个用不到的命令迟滞整台机） | [422](sessions/101-磁盘阶段preflight不该要求switch_root.md) |
| 106 | **#423** overlay 解包顶掉 usr-merge；#424 `.pre` hook 从不安装且无 shebang；#425 跨发行版名字差异；#426 drop-in 文件名排序；#427 debootstrap 根没有桌面用户；#428 一次探测接口名必失败 | [423](sessions/102-Debian根到桌面的三个静默失败.md) |
| 107 | **#426** systemd drop-in 按**文件名排序**合并，`10-` 会被上游包的 `phrog.conf` 盖掉 | [426](sessions/102-Debian根到桌面的三个静默失败.md) |
| 108 | **#429** 电量显示缺的是 UPower（驱动一直正常）；#430 busybox applet 没符号链接 ⇒ udhcpd 不跑，宿主拿不到地址 | [429](../../kernel/usb/pitfalls/sessions/103-电量显示与usb0地址两条链.md) |
| 109 | **#431** musl 件在 glibc 根上「存在但 exec ENOENT」⇒ Waydroid 卡 bootanimation；#432 systemd `${VAR}` 不分词 | [431](../../waydroid/pitfalls/sessions/104-musl件在glibc根上-systemd变量不分词-waydroid网络.md) |
| 110 | **#436** gnome-session 见到 X-GNOME-Autostart-Phase 就「不执行」该条目；#437 autostart 早于 wayland socket 必须等 | [436](sessions/105-gnome-session跳过autostart条目-脚本必须等wayland-socket.md) |
| 111 | **#438** external camera HAL 的 JPEG 只在 MJPEG 源下存在；#439 必须 NV12；#440 REQBUFS 被压到 3 | [438](../../kernel/camera/pitfalls/sessions/106-容器相机外部HAL的JPEG与REQBUFS三道门.md) |
| 112 | **#442** 缺 `qrtr-tools` ⇒ 自写 pre hook 白等 60 s 且日志误报"SSC 没起来"；#443 SSC 真的在，但 iio-sensor-proxy 发现不到 accel | [442](../../kernel/sensors/pitfalls/sessions/107-G1-34-SSC已注册但accel发现不到-缺qrtr-tools.md) |
| 113 | **#444** lore 已上 Anubis PoW：`curl` 带 UA 也只回挑战页 ⇒ 「lore 查不到」≠ 没投递… | [109](sessions/109-lore-Anubis挑战与投递复核.md) |
| 114 | **#446** 原厂 `vendor_dlkm/*.ko` 常 not stripped ⇒ 寄存器表可直接从 `.data` 取（`readelf -s` 符号 → `.data` 偏移 → 4×u32 `{addr,data,mask,type}`）… | [110](sessions/110-原厂ko取寄存器图.md) |
| 115 | **#447** `mod-loop.sh` 的「reloaded」曾经是假的 —— 三处静默失败 + 一个把自己搞坏的 `make -B` | [447](../../kernel/build/pitfalls/sessions/108-mod-loop假reloaded与make-B毁config.md) |
| 116 | **#448** lane 产物提交在分支、主仓只写收口总结 ⇒ 文档开始指向不存在的路径 | [448](sessions/111-lane产物未合入主仓-文档路径说谎.md) |
| 117 | **#449** 「上游没有 X」要连谓语一起读 —— 我把「无固件装载」误读成「无波形装载」，并据此写错了归因 | [449](sessions/112-投递前必须对linux-next核对.md) |
| 118 | **#450** 重投修订版必须打 `[PATCH vN]` —— 我这次把 v2 当新补丁发了 | [450](sessions/113-重投修订版必须打vN标签.md) |
| 119 | **#451** 「`HasAccelerometer=false` 但 `ssccli` 能出数」缺的是 **udev 属性**，不是 libssc 版本 / 内核 / DSP | [451](../../kernel/sensors/pitfalls/sessions/114-SSC加速度计缺的是udev属性不是libssc版本.md) |
| 120 | **#452** `IFS=$'\t'` 读 TSV 会**折叠空字段**，列整体左移 —— 门禁「跑过了但只查了半行」 | [452](sessions/115-IFS读TSV折叠空字段导致门禁只查半行.md) |
| 121 | **#453** 服务挂错 target ⇒ systemd **ordering cycle**，冷起根本不启动（且只有一行警告） | [453](sessions/116-服务挂错target致ordering-cycle.md) |
| 122 | **#454** 「bluetoothd 起了但 `No default controller available`」= 缺一个固件文件，不是服务崩 | [454](sessions/117-BT控制器起不来的真因是缺tmel外设固件.md) |
| 123 | **#455** 换根后用户态门禁 `FAIL=3 WARN=12` **全是假阳性**：门禁缺「根画像」（13 条 openrc 专属路径在 systemd 根上本就不存在）、不知道 `rootfs/debian/overrides.tsv`（`/etc/conf.d/greetd` 在 `EnvironmentFile` 下不能带 `export`）、且**渲染产物↔设备这一层根本没门禁**。 | [118-换根后用户态门禁假FAIL-没有根画像与overlay真值.md](../../kernel/dts/pitfalls/sessions/118-换根后用户态门禁假FAIL-没有根画像与overlay真值.md) |
| 124 | **#456** 取证方法两坑：① `/sys/class/drm/card0-DSI-1/dpms` 在本机是 **0444 只读**（root 也 `Permission denied`，`modetest -w` 同样空操作）⇒ 真实熄屏必须走会话总线… | [119-取证方法两坑-dpms只读与ftrace分组.md](../../kernel/display/pitfalls/sessions/119-取证方法两坑-dpms只读与ftrace分组.md) |
| 125 | **#457** 投递后按 Message-ID 取 lore raw 复核的三个具体坑（`#444` 说的是「Anubis 挡 curl」，这里是过挑战之后的）：① **Message-ID 不能带尖括号** —— `/all/<…>/raw` 会让 pass-challenge 返回 **404**（换掉尖括号立刻… | [120-lore-raw复核三坑-尖括号与cover空补丁.md](sessions/120-lore-raw复核三坑-尖括号与cover空补丁.md) |
| 126 | **#458** 判「上游无描述」**不能只查 `dsi.xml`**：生成头 `drivers/gpu/drm/msm/generated/*.xml.h` 里每位都有名字 —— B5 第 5 步因此被误判成「永久隔离」：`0x44440400` 的五个位（`CMD_DMA_FIFO_UNDERFLOW`+… | [121-判上游无描述要查生成头xml-h.md](sessions/121-判上游无描述要查生成头xml-h.md) |
| 127 | **#459** 容器相机四个**静默**坑：主机 `/dev/video100` 缺失时 LXC `create=file` bind 在容器里造 **0 字节普通文件**（非 char dev）⇒ 永远 0 台相机且 `modprobe` 不自愈，必须重启容器… | [122-容器相机四个静默坑.md](sessions/122-容器相机四个静默坑.md) |
| 128 | **#460** 容器相机「BLOB 缺失 + v4l2loopback sizeimage 超 HAL 上限」两坑 | [460](../../kernel/camera/pitfalls/sessions/124-容器相机BLOB缺失与v4l2loopback-sizeimage.md) |
| 129 | **#461** 「有无上游回复」不能靠 `read-mail-ustc.py --replies-only` | [461](sessions/125-邮件分诊脚本只认硬编码MessageID.md) |
| 130 | **#462** 投递前 style 门禁的三个静默缺口（dt-check-style / yamllint / commit message） | [462](sessions/126-投递前style门禁三个静默缺口.md) |
| 131 | **#463** 依赖性系列投递前必须先在 pristine 上 `git am`；「搬移类」提交要按行多重集判 | [463](sessions/127-依赖系列投递前必须pristine-git-am.md) |
| 132 | **#464** 「起没起窗口」的判据之前，先核 DRM 输出状态（G3/Steam 截图假阴性） | [464](../../kernel/display/pitfalls/sessions/128-截图判据前先核DRM输出状态.md) |
| 133 | **#465** 宿主 `androidboot.mode=charger` 会让整个 Waydroid 容器停在 15 进程 | [465](../../kernel/power/pitfalls/sessions/129-androidboot-mode-charger毒化容器.md) |
| 134 | **#466** `dl-cam` 手工构 external camera HAL 缺的三件事（AIDL 头 / aidl 版本 / 两套 backend） | [466](sessions/130-dl-cam手工构建缺AIDL头三件套.md) |
| 135 | **#467** 容器里「早就装好」的 App 可能并不存在；APK 推进容器不能走宿主 data 目录 | [467](sessions/131-容器App未必已装与APK推进容器.md) |
| 136 | **#468** 自建 boot.img 上机后「USB 整个消失」：三个必要条件缺一个都不行 | [468](../../kernel/usb/pitfalls/sessions/132-自建bootimg上机后USB消失三条件.md) |
| 137 | **#469** 对照上游必须取**最新 revision**：线程里出现的 vN 可能落后十几版 | [469](sessions/133-对照上游要用最新revision.md) |
| 138 | **#470** `make dt_binding_check` 的 rc 恒为 0，不能当 schema 合法的证据 | [470](../../kernel/dts/pitfalls/sessions/134-dt-binding-check恒为0不能当证据.md) |
| 139 | **#471** `dt-validate` 的**退出码恒为 0**（与第 470 条同类，但工具不同） | [471](../../kernel/dts/pitfalls/sessions/135-dt-validate退出码恒为0.md) |
| 140 | **#472** 本机「串口控制台」与 SSH **同源**（都是 USB gadget）⇒ gadget 起不来时**没有任何观测面 | [472](../../kernel/usb/pitfalls/sessions/136-usb-gadget控制台与SSH同源-失联即全盲.md) |
| 141 | **#473** `sgdisk --new` 默认按 2 扇区对齐，会把奇数起点的分区**挪 +1 扇区** ⇒ ext4 起不来 | [473](sessions/137-sgdisk默认对齐挪动分区起点.md) |
| 142 | **#474** `checkpatch.pl` 用「文件参数」喂 mbox 会伪造 ERROR（必须 stdin） | [474](sessions/138-checkpatch以文件参数喂mbox报假ERROR.md) |
| 143 | **#475** 等待网卡的脚本写死 Alpine 的 `wlan0`：Debian 侧叫 `wlp1s0` ⇒ 每轮启动白等满超时 | [475](../../kernel/wifi-bt/pitfalls/sessions/139-等待网卡写死wlan0在Debian侧叫wlp1s0.md) |
| 144 | **#476** 手工 `cat >` 部署 hook 会绕过 `stage.sh` 的三件事：shebang、属主、内容 | [476](sessions/140-手工cat部署hook绕过stage.sh丢shebang与截断.md) |
| 145 | **#477** 「早期写 framebuffer 是安全的」是纯静态推理 —— 上机两次都致命 | [477](../../kernel/display/pitfalls/sessions/141-早期写framebuffer静态说安全上机致命.md) |
| 146 | **#478** 投递前必须跑「系列自足性重放」，裸 diff 不能 `git am` | [478](sessions/142-series-selfcontained-replay-gate.md) |
| 147 | **#479** UEFI「交棒/不交棒」判据曾被 boot image v0 header 污染 —— 同载荷换 header 结果翻面 | [479](../../uefi/pitfalls/sessions/143-UEFI交棒判据被boot-image-header污染.md) |
| 148 | **#480** ABL 跳转后 ~1–2 s 整机掉电（自旋/BRK 都掉）—— 异类载荷的观测窗口只有 1–2 s | [480](sessions/144-ABL跳转后1-2秒整机掉电.md) |
| 149 | **#481** UEFI「交棒（HANDOFF）」**不等于**载荷被执行 —— 半年前唯一真执行证据仍是 10-05 屏上出字 | [481](sessions/145-交棒不等于载荷被执行.md) |
| 150 | **#482** `fastboot boot` 的**接受/拒绝是非确定性的**，不能拿 header 逐字段差分去追 | [482](sessions/146-fastboot-boot判定非确定性与槽位启动不可恢复态.md) |
| 151 | **#483** 「有 boot 分区备份」≠「可回滚」：写 boot 分区前必须先抓当前态基线（`logfs` + GPT 双表） | [483](sessions/147-有boot分区备份不等于可回滚.md) |
| 152 | **#484** 「只能进 fastboot」的真根因 = 引导固件代次与 A/B 槽脱钩（非 AVB / 非镜像 / 非槽位属性） | [484](sessions/148-卡fastboot根因是引导固件代次与槽位脱钩.md) |
| 153 | **#485** `logfs` 八成为**工厂模板**，不是本机历史 | [485](sessions/148-卡fastboot根因是引导固件代次与槽位脱钩.md) |
| 154 | **#486** 本机 EDL loader 不放行 `peek` ⇒ 「EDL 直读 DDR」通道不可用（含三条正向事实：`fastboot oem edl` 可用 / udev 生效 / edl-ng 够用） | [486](sessions/150-EDL-peek本机loader不支持.md) |
| 155 | **#487** 切 A/B 槽属性的正解是 `slot-attr.py` 直写 LUN4 双表（`qbootctl -u a` 必失败）；且「同屏三窗口」全程不被写 | [487](sessions/151-槽属性直写LUN4与三窗口不被写.md) |
| 156 | **#488** `EUD Init` 是 XBL 的 printk，不是 Linux 侧驱动 probe | [488](sessions/152-EUD-Init是XBL打印不是驱动probe.md) |
| 157 | **#489** 共用 host-ops 表里加钩子 ⇒ 「钩子存在」不等于「本 SoC 可用」 | [489](sessions/153-共用ops表加钩子不等于本SoC可用.md) |
| 158 | **#490** 「`Booting OKAY ~10.1 s`」也**不等于**载荷被执行到某一步：本轮把它拆成三层判据 —— ① ABL 层（`Sending` 1.4–1.9 s + `Booting OKAY 10.1 s`）= ABL 接受了镜像并跳了… | [157-UEFI载荷执行三层判据与两条通道边界.md](../../uefi/pitfalls/sessions/157-UEFI载荷执行三层判据与两条通道边界.md) |
| 159 | **#491** 早期可见性通道要按「能不能事后取证」分开选：**DDR 标记在本类场景已失效** —— 载荷跑过之后低 4 GiB 出现 ~1.9 GB `0xFF`（`0x82600000`–`0xf37fffff`，含三块 carveout 窗），把 shim 早写的 stage 页一起抹掉，读回恒 100%… | [157-UEFI载荷执行三层判据与两条通道边界.md](../../uefi/pitfalls/sessions/157-UEFI载荷执行三层判据与两条通道边界.md) |
| 160 | **#492** 本机 `splash_region` 的 DT 声明**不可当真**：`reserved-memory/splash_region` 写 `0xFC800000/0x02B00000`（43 MiB），但**只有前 ~448 KiB 可安全写**… | [157-UEFI载荷执行三层判据与两条通道边界.md](../../uefi/pitfalls/sessions/157-UEFI载荷执行三层判据与两条通道边界.md) |
| 161 | **#493** **`[P11]` 不是「已交给 DXE Core」**：`LoadDxeCoreFromFv()` 把控制交给 DxeCore 后**永不返回**，所以屏上出现 `[P11]` = 它**返回了**… | [2026-11-04-UEFI-DxeCore从未启动.md](../../uefi/pitfalls/sessions/2026-11-04-UEFI-DxeCore从未启动.md) |
| 162 | **#494** 构建脚本会**静默打包上一轮旧 FD**：`build_uefi.py` 编译失败（如 `-Werror` 撞到插桩里用了后置定义的函数）仍可能返回 0，脚本只检查 `FD` 是否存在 ⇒ 上一轮的 FD 被当成新产物上机，白烧一发。 | [2026-11-04-UEFI-DxeCore从未启动.md](../../uefi/pitfalls/sessions/2026-11-04-UEFI-DxeCore从未启动.md) |
| 163 | **#495** | [2026-11-04-UEFI-DxeCore从未启动.md](../../uefi/pitfalls/sessions/2026-11-04-UEFI-DxeCore从未启动.md) |
| 164 | **#496** 屏上串口是唯一通道时，**一次输出必须塞进一屏**：`SCALE_FACTOR=3` 只有 75 列 × 50 行，超出就滚屏、第一屏证据直接丢（本轮为此白烧一发）。 | [2026-11-04-UEFI-DxeCore从未启动.md](../../uefi/pitfalls/sessions/2026-11-04-UEFI-DxeCore从未启动.md) |
| 165 | **#497** 头字段只给引导器用，自己的代码必须取构建期常量：repack 把 `image_size` 改写成载荷真实长度（`0x400308`），BootShim 又拿同一字段当拷贝长度且用等值比较判剩余 ⇒ 首轮即落「完成」分支，**只拷了 1 MiB**，下游表现为「LZMA 段解码失败」… | [2026-11-04-bootshim-拷贝长度取自被改写头字段.md](sessions/161-bootshim-拷贝长度取自被改写头字段.md) <!-- created=2026-11-04, last=2026-11-04 --> |
| 166 | **#498** 屏满之后，**任何带 `\n` 的屏上打印都会二次异常**；RELEASE 下寄存器 dump 一条都打不出来 | [498](../../uefi/pitfalls/sessions/162-UEFI进DXE之后的取证纪律.md) |
| 167 | **#499** 设备 `Binaries/` 里预编译的 `ArmPkg/*.efi + .inf` 会让**源码补丁对未来运行时无效 | [499](../../uefi/pitfalls/sessions/162-UEFI进DXE之后的取证纪律.md) |
| 168 | **#500** ramoops/pstore **不能**跨 `fastboot boot` → UEFI → `fastboot reboot` 取证 | [500](../../uefi/pitfalls/sessions/162-UEFI进DXE之后的取证纪律.md) |
| 169 | **#501** 构建两坑：`--patch` 必须绝对路径；增量补丁必须在「基线已 staged」时生成 | [501](../../uefi/pitfalls/sessions/162-UEFI进DXE之后的取证纪律.md) |
| 170 | **#502** 进 DXE 之后**只留标记不够**，要留「带名字的 load map + 启动点」 | [502](../../uefi/pitfalls/sessions/162-UEFI进DXE之后的取证纪律.md) |
| 171 | **#503** FV 里的 `UEFI_APPLICATION` 永远不会被 DXE dispatcher 启动 | [503](../../uefi/pitfalls/sessions/163-UEFI-FV内APPLICATION不会被dispatcher启动.md) |
| 172 | **#506** ConOut 被 no-op 之后，AsciiPrint/DEBUG 一律不可见 | [506](../../uefi/pitfalls/sessions/162-UEFI进DXE之后的取证纪律.md) |
| 173 | **#507** 这棵树 AVB 是编译期关闭的：`GetAVBVersion()` = `ret i32 0` | [507](../../uefi/pitfalls/sessions/162-UEFI进DXE之后的取证纪律.md) |
| 174 | **#508** dtbo 分区 32 MiB > DTBO_MAX_SIZE_ALLOWED 24 MiB 会把 boot 变成 "Load Error" | [508](../../uefi/pitfalls/sessions/162-UEFI进DXE之后的取证纪律.md) |
| 175 | **#509** 掉电后的三种损坏形态：**0 字节 / NUL 尾巴 / 元数据已增长但内容全 0 | [509](../../uefi/pitfalls/sessions/164-断电零字节与UEFI构建不可复现.md) |
| 176 | **#510** UEFI FD **不跨构建可复现**：差的是 `__DATE__`/`__TIME__` 与它引起的立即数偏移 | [510](../../uefi/pitfalls/sessions/164-断电零字节与UEFI构建不可复现.md) |
| 177 | **#511** 屏上 / NV 都不可用时，把标记**回传给宿主**：fastboot 响应是第四条通道 | [511](../../uefi/pitfalls/sessions/164-断电零字节与UEFI构建不可复现.md) |
| 178 | **#512** 静默位翻转的第四、五种形态：git pack 校验和不符 / 文件名位翻转 —— 以及 sha 基线制度 | [512](sessions/165-静默位翻转两形态与sha基线制度.md) | <!-- created=2026-11-05, last=2026-11-05 -->
| 179 | **#513** 第三种「读得不对」：页缓存位翻转（同文件普通读 vs `O_DIRECT` 读哈希不一致），以及 `drop_caches` 会把本机卡死重启 | [513](sessions/166-页缓存位翻转与O_DIRECT校验纪律.md) | <!-- created=2026-11-05, last=2026-11-05 -->
| 180 | **#514** 探针判全局变量：`SbStopStage` 跨 fastboot 命令保留，且赋值点可能在你的探针之后 | [514](sessions/167-探针全局跨命令残留与屏显写穿与假回话.md) |
| 181 | **#515** 屏上调试输出会自己写穿帧缓冲：43 MiB 声明 ≠ 可写；`SCALE_FACTOR 3` 下一行就吃掉 274 KiB | [515](sessions/167-探针全局跨命令残留与屏显写穿与假回话.md) |
| 182 | **#516** 「本地文件不存在」也会被读成设备回话：`fastboot boot` 的 rc=1 不能当「收到 diag」 | [516](sessions/167-探针全局跨命令残留与屏显写穿与假回话.md) |
| 183 | **#517** 「只测可达」的等待 = 假成功 | [517](sessions/168-等待判据假成功与探针引号与缓存撞布局门.md) |
| 184 | **#518** 探针串里的 `$( )` 用双引号 ⇒ 在主机展开 | [518](sessions/168-等待判据假成功与探针引号与缓存撞布局门.md) |
| 185 | **#519** 工具缓存放在仓库根 = 撞 §14 布局门 | [519](sessions/168-等待判据假成功与探针引号与缓存撞布局门.md) |
| 186 | **#520** 派生表进了自己的语料 ⇒ 全表刷成 LIVE（假成功的一种） | [520](sessions/169-清单工具自吞语料与整目录忽略失效.md) |
| 187 | **#521** `.gitignore` 的 `/dir/` 让 `!/dir/file` 静默失效 | [521](sessions/169-清单工具自吞语料与整目录忽略失效.md) |
| 188 | **#522** 「探针模式开关」漏掉同路径上的旧诊断写 ⇒ `sbprobe=3` 的契约是假的 | [522](sessions/170-探针模式开关遗漏旧诊断写.md) |
| 189 | **#523** `ExitBootServices` 之后**宿主侧判据天然失效**（≠ 崩溃）+ 同会话 stage≥40 会污染 | [523](sessions/171-ExitBootServices后宿主判据失效与固件会话污染.md) |
| 190 | **#524** 「诊断模式能过」不能外推到「真启动能过」——`CmdBoot` 两条分支差三件事 | [524](sessions/172-诊断模式与真启动不是同一条路径.md) |
| 191 | **#525** `eldroid-bootctl reboot bootloader` 可能卡死 Linux；UEFI 实验失败会让 **ABL 写槽位 retry | [525](sessions/173-reboot-bootloader卡死Linux与ABL写槽位retry.md) |
| 192 | **#526** `SbProbeMode` 被运行期无条件重置为 0 ⇒ **真启动被我们自己的探针写屏搞崩 | [526](sessions/174-探针模式被运行期重置为0导致真启动必崩.md) |
| 193 | **#527** | [uefi-flt-attribution-20261106.md](../../uefi/archive/20261219-reports-old/uefi-flt-attribution-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 194 | **#528** | [uefi-flt-attribution-20261106.md](../../uefi/archive/20261219-reports-old/uefi-flt-attribution-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 195 | **#529** 异常归因行必须带 **`ESR` + `FAR`**：本轮 R17 只打了 `pc/img/base/size/off`，正好缺「写穿（FAR 落在 splash 越界处）vs 野指针（FAR 在别处）」的判别依据，只能重启一轮补打。 | [uefi-flt-attribution-20261106.md](../../uefi/archive/20261219-reports-old/uefi-flt-attribution-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 196 | **#530** | [uefi-flt-attribution-20261106.md](../../uefi/archive/20261219-reports-old/uefi-flt-attribution-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 197 | **#531** | [uefi-flt-attribution-20261106.md](../../uefi/archive/20261219-reports-old/uefi-flt-attribution-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 198 | **#532** | [uefi-eb-and-ddr-20261106.md](../../uefi/archive/20261219-reports-old/uefi-eb-and-ddr-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 199 | **#533** | [uefi-eb-and-ddr-20261106.md](../../uefi/archive/20261219-reports-old/uefi-eb-and-ddr-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 200 | **#534** 每个 DXE 映像都有自己一份库静态变量 ⇒ 「自检打印」变成刷屏洪水 | [534](../../uefi/pitfalls/sessions/175-屏显自检刷屏与logfs通道四坑.md) |
| 201 | **#535** `ReadBlocks/WriteBlocks` 的 `Lba` 是块号，不是字节偏移 | [535](../../uefi/pitfalls/sessions/175-屏显自检刷屏与logfs通道四坑.md) |
| 202 | **#536** 需要跨模块/跨阶段共享的调试状态，放固定物理地址而不是库静态量 | [536](../../uefi/pitfalls/sessions/175-屏显自检刷屏与logfs通道四坑.md) |
| 203 | **#537** fastboot 侧两个硬限制：响应 64 B；`oem` 的 `Arg` 带命令名 | [537](../../uefi/pitfalls/sessions/175-屏显自检刷屏与logfs通道四坑.md) |
| 204 | **#543** 「EB 之后专用」的 NoBs 路径里仍然调用了 boot services（`AllocatePool`）+ LBA 单位漏改 | [543](../../uefi/pitfalls/sessions/175-屏显自检刷屏与logfs通道四坑.md) |
| 205 | **#544** 工作区文件「静默改坏」但 `git status` 仍报干净（stat 缓存 + size/mtime 未变） | [544](../../uefi/pitfalls/sessions/175-屏显自检刷屏与logfs通道四坑.md) |
| 206 | **#545** 补丁栈脚本「回滚失败也返回成功」⇒ 工作区残留改动藏在子模块里 | [545](sessions/176-补丁栈静默回滚失败与子模块CRLF.md) |
| 207 | **#546** EB 之后缓存的 `BlkIo` 协议实例已失效：`WriteBlocks` 读出 0 ⇒ `blr 0` | [546](sessions/177-EB后BlkIo不可用与arm64外模ARCH.md) |
| 208 | **#547** UEFI 路径的 cmdline 来自 `boot_b` 头部，不是 `fastboot boot` 那份 boot.img | [547](sessions/177-EB后BlkIo不可用与arm64外模ARCH.md) |
| 209 | **#548** `TASKS` §1 状态格里混入 `✅` ⇒ 机器完成度静默 +1（脚本按 emoji 优先级取，不看位置） | [548](sessions/178-TASKS状态格内对勾翻转机器计数.md) |
| 210 | **#549** 判据必须**归属到具体设备**，且不能只用易失证据 | [549](sessions/179-判据归属与易失证据的误判.md) |
| 211 | **#550** 三条持久判据 + 环行截断 | [550](sessions/180-环行截断与内核是否起的三条持久判据.md) |
| 212 | **#551** 交棒成立的判据 & 谁在 4 s 后复位整机 | [551](../../uefi/pitfalls/sessions/181-交棒成立的判据与UEFI自开的硬件看门狗.md) |
| 213 | **#552** UEFI 交棒后 ~4 s 硬复位：三条「关看门狗」的路全证伪，且复位**不是**独立定时器 | [552](../../uefi/pitfalls/sessions/182-UEFI看门狗三路证伪与复位形态.md) |
| 214 | **#553** UEFI 里盲探 MMIO：一次读多个字 + 一次打印 = 异常时整行值全丢；错误基址的代价是人工断电 | [553](../../uefi/pitfalls/sessions/183-UEFI盲探MMIO的中止与丢值.md) |
| 215 | **#554** UEFI 间接引导「交棒后 ~4 s 整机硬复位」的真因 = `SdccDxe` 抢初始化 SD 主控 | [554](../../uefi/pitfalls/sessions/184-UEFI间接引导真因SdccDxe抢SD主控.md) |
| 216 | **#555** UEFI 引导的内核 cmdline 里 `androidboot.serialno` **不是** Lenovo SN（`51318dc0` vs `HA2EXB0E`） | [555](../../uefi/pitfalls/sessions/185-UEFI引导下cmdline的serialno不是Lenovo-SN.md) |
| 217 | **#556** x86 发行版**没有** arm64 GRUB 模块；但可以从 ubuntu-ports 的 arm64 deb 里解包交叉用；两个连带坑 | [556](../../uefi/pitfalls/sessions/186-GRUB造件三坑与判据通道自验.md) |
| 218 | **#560** 本机 GRUB 的 `set timeout=N` **不会自动推进**（停在菜单直到按键） | [560](sessions/188-路线B首试判不出来与早退漏填Pname.md) |
| 219 | **#561** ESP-first 早退会漏填 `Info->Pname` ⇒ `CheckMDTPStatus()` 里 `PartitionNameLen -= (MAX_SLOT_SUFFIX_SZ-1)` 无符号下溢 | [561](sessions/188-路线B首试判不出来与早退漏填Pname.md) |
| 220 | **#562** ESP（vfat）的 dirty bit 会让 `mount -o ro` **直接失败**，而且「脏」是 `umount` 不干净留下的 | [562](sessions/188-路线B首试判不出来与早退漏填Pname.md) |
| 221 | **#565** 本树 `LinuxLoader` 把 `BootIntoFastboot = TRUE` **写死**，`fastboot boot` 起的 UEFI 件永远进不了 `BootLinux` | [565](sessions/189-ESPfirst打通的三个坑.md) |
| 222 | **#566** `extra_cmdline`（boot.img 头偏移 **608**）不会被 Mu 拼进内核 cmdline ⇒ 令牌必须写**主 cmdline**（偏移 64） | [566](sessions/189-ESPfirst打通的三个坑.md) |
| 223 | **#567** 面板（`SerialPortWrite`）**不是**可靠证据通道；掉电也不丢的证据 = 落盘到 ESP 的日志文件 | [567](sessions/189-ESPfirst打通的三个坑.md) |
| 224 | **#568** `STATUS=Charging` 是 ADSP 状态位，**不等于**有净电流；判「在不在充电」只看 `charge_counter` | [568](sessions/192-启动形态对比与充电净电流判据.md) |
| 225 | **#569** `Root->Open(Root, NULL, \\loader.log, READ\|WRITE, 0)` 在**文件已存在**时 = 写地址 0 → 同步异常 | [569](sessions/190-ESP日志存在即崩-Fat空指针与rehook漏挂.md) |
| 226 | **#570** ESP 路径**跳过了异常处理器重挂**（R18 在 R13 里），于是崩溃取证退化成 stock handler + 递归 dump | [570](sessions/190-ESP日志存在即崩-Fat空指针与rehook漏挂.md) |
| 227 | **#571** 同一份固件：`fastboot boot` 里 `SimpleFileSystem = 8`，从 `boot_a` 起时只有 `1` | [571](../../uefi/pitfalls/sessions/191-UEFI落地两形态差异与槽自动回退.md) |
| 228 | **#572** ABL 的槽回退会自己兜住「boot_a 装了不能起的东西」 | [572](../../uefi/pitfalls/sessions/191-UEFI落地两形态差异与槽自动回退.md) |
| 229 | **#573** `/etc/default/zramswap` 的 `ALGO=lz4` 在缺 `CONFIG_ZRAM_BACKEND_LZ4` 的内核上**静默回退**，服务仍 `success` | [573](sessions/05-设备上装包环境.md) |
| 230 | **#574** Mu 树是**单提交浅克隆**，「活线 loader 源码只在工作区」⇒ `Loader-*.efi` 曾整体不可再生 | [574](sessions/574-Mu浅克隆-loader源码只在工作区.md) |
| 231 | **#575** logfs 的 8 KiB 环形窗口会**挤掉最早的行**；`dd bs=1M count=N` 读回镜像会少算尾块 ⇒ 两个假结论 | [575](../../uefi/pitfalls/sessions/575-logfs环形窗口挤掉最早行-dd读回少算尾块.md) |
| 232 | **#576** `fcitx5-configtool` 只是薄壳 —— 缺 `fcitx5-config-qt` 时「点配置图标没反应」 | [576](sessions/05-设备上装包环境.md) |
| 233 | **#577** `gtk4-layer-shell` 在 Python 里必须 `LD_PRELOAD`，否则每条 `set_*` 都警告且无 layer surface | [577](sessions/05-设备上装包环境.md) |
| 234 | **#578** Phosh 没有 SNI 托盘；Wayland 的输入法槽位（`text-input-v3`）OSK 与 fcitx5 **二选一 | [578](sessions/05-设备上装包环境.md) |
| 235 | **#579** | [uefi-p62-r63-fastboot-trial-20261109.md](../../uefi/archive/20261219-reports-old/uefi-p62-r63-fastboot-trial-20261109.md) <!-- created=2026-11-09, last=2026-11-09 archived=2026-11-14 --> |
| 236 | **#580** ** `logfs` 记录**只由 FV 内 `LinuxLoader` 写**（`LinuxLoader.c` 入口 `SbDumpLog("entry")` + `BootLinux()` 的 `"preeb"`，`mu-silicium/patches/20261106R31`），BdsDxe 自己不写 ⇒ ⇒ 正文：`../archive/20261219-reports-old/uefi-p62-r63-fastboot-trial-20261109.md` | <!-- archived=2026-11-14 -->
| 237 | **#581** | [uefi-p62-r63-fastboot-trial-20261109.md](../../uefi/archive/20261219-reports-old/uefi-p62-r63-fastboot-trial-20261109.md) <!-- created=2026-11-09, last=2026-11-09 archived=2026-11-14 --> |
| 238 | **#582** | [uefi-p62-r63-fastboot-trial-20261109.md](../../uefi/archive/20261219-reports-old/uefi-p62-r63-fastboot-trial-20261109.md) <!-- created=2026-11-09, last=2026-11-09 archived=2026-11-14 --> |
| 239 | **#583** | grep -qx $SER` 再发 getvar，否则记 `alive=gone` | [uefi-p62-r63-fastboot-trial-20261109.md](../../uefi/archive/20261219-reports-old/uefi-p62-r63-fastboot-trial-20261109.md) <!-- created=2026-11-09, last=2026-11-09 archived=2026-11-14 --> |
| 240 | **#584** ** 「设备明明在 fastboot，脚本/agent 却看不到」= **`fastboot … | grep -q`（或 `| head`/`| tail`）把 SIGPIPE 送回 fastboot 客户端**，打断设备侧 bulk 通道 ⇒ 之后 `fastboot devices` 空、`g… —— 结论与判据见正文（[专题报告](../../uefi/archive/20261219-reports-old/uefi-p62-r63-fastboot-trial-20261109.md)） | <!-- archived=2026-11-14 -->
| 241 | **#585** ** 「ssh+fastboot 复合命令整条挂住、timeout 失效」的挂点在**开头裸 ssh**，不是 fastboot —— 结论与判据见正文（[专题报告](../archive/20261219-reports-old/tooling-hang-investigation-20261109.md)） | <!-- archived=2026-11-14 -->
| 242 | **#586** 「落盘信标读到 `st=8`」**不能**证明「这一发跑到了 8」：R66 信标把检查点写到**固定 LBA**（logfs 最后 16 KiB 记录区第 2 块）且内容只含 `st`/`tag` ⇒ 上一发留下的字节与这一发完全相同，两次 dump 逐字节一致。 | [uefi-p63-p66-beacon-20261109.md](../../uefi/archive/20261219-reports-old/uefi-p63-p66-beacon-20261109.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 243 | **#587** | [beacon-recheck-20261110.md](../../kernel/wifi-bt/archive/20261219-reports-old/beacon-recheck-20261110.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 244 | **#588** | [uefi-p63-p66-beacon-20261109.md](../../uefi/archive/20261219-reports-old/uefi-p63-p66-beacon-20261109.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 245 | **#589** ** **无条件检查点不能当分支判据** —— 结论与判据见正文（[专题报告](../../kernel/wifi-bt/archive/20261219-reports-old/beacon-recheck-20261110.md)） | <!-- archived=2026-11-14 -->
| 246 | **#590** ** 两件「静默挂死/静默消失」工具坑（2026-11-10 实测，挂 50 min、零输出） —— 结论与判据见正文（[专题报告](../../uefi/archive/20261219-reports-old/uefi-p63-p66-beacon-20261109.md)） | <!-- archived=2026-11-14 -->
| 247 | **#591** | [uefi-p67-flash-trial-20261110.md](../../uefi/archive/20261219-reports-old/uefi-p67-flash-trial-20261110.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 248 | **#592** | [uefi-p67-flash-trial-20261110.md](../../uefi/archive/20261219-reports-old/uefi-p67-flash-trial-20261110.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 249 | **#593** 计时判据只能作**正控**，不能作反证（硬复位会把它剪断） | [593](sessions/193-flashed判据五坑与vbmeta分支.md) |
| 250 | **#594** logfs **看不到**失败那一发；而且**恢复动作会覆盖它 | [594](sessions/193-flashed判据五坑与vbmeta分支.md) |
| 251 | **#595** `oem sbread` **只存在于我们自己的 UEFI**，stock fastboot 里没有 | [595](sessions/193-flashed判据五坑与vbmeta分支.md) |
| 252 | **#596** 别拿**振动**当判据 —— 固件里根本没有 haptic 驱动 | [596](sessions/193-flashed判据五坑与vbmeta分支.md) |
| 253 | **#597** 解读 logfs 前先数**记录条数与固件版本**：别把历史记录当本轮的 | [597](sessions/193-flashed判据五坑与vbmeta分支.md) |
| 254 | **#598** 同一镜像 `_a` 起不来 / `_b` 起得来时，**先比 `vbmeta` Flags，再谈固件 | [598](sessions/193-flashed判据五坑与vbmeta分支.md) |
| 255 | **#599** 判别「谁的责任」最省的一发 = **把正在跑的槽逐字节刷进另一槽 | [599](sessions/193-flashed判据五坑与vbmeta分支.md) |
| 256 | **#600 ★同一份镜像 `_a` 起不来、`_b` 起得来 ⇒ 先看 `dtbo_a`（原厂 DTBO overlay 被合进我们的 DTB）**：清 `dtbo_a` 全 0 后同件 34 s（RAM）/ 27 s（flashed）就起… | [194-dtbo_a是a槽卡logo的真根因.md](../../kernel/dts/pitfalls/sessions/194-dtbo_a是a槽卡logo的真根因.md) <!-- created=2026-11-10, last=2026-11-10 --> |
| 257 | **#601 判「从哪个槽、哪份件起的」不能用 `androidboot.slot_suffix`**：我们的 `boot.img` 头里烤死 `_b`，ABL 对 Linux 件不追加自己的 suffix ⇒ 从 `boot_a` 起仍只显示 `_b`（害我误判一次）。 | [194-dtbo_a是a槽卡logo的真根因.md](../../kernel/dts/pitfalls/sessions/194-dtbo_a是a槽卡logo的真根因.md) <!-- created=2026-11-10, last=2026-11-10 --> |
| 258 | **#602 `logfs` 对最近的启动根本不再写**：失败发与成功 `_b` 启动前后 sha 完全相同（`9e614b36…`）⇒ `#594/#597` 的「信标未变 ⇒ 没跑到」不成立。 | [194-dtbo_a是a槽卡logo的真根因.md](../../kernel/dts/pitfalls/sessions/194-dtbo_a是a槽卡logo的真根因.md) <!-- created=2026-11-10, last=2026-11-10 --> |
| 259 | **#558** 从 GRUB 走「EFI-stub 内核」在本平台会在 ExitBootServices 之后立即死，**四通道同时静默 | [558](../../uefi/pitfalls/sessions/195-GRUB起来了但EFI-stub交接死在本平台.md) |
| 260 | **#603 判「容器有没有网」不能用 `ping` / `resolv.conf`**：校园网 ICMP 出站被拦 ⇒ 宿主自己 `ping 8.8.8.8` 也是 100% loss，容器跟着「不通」… | [droidloom-feasibility-20261110.md](../../droidloom/archive/20261219-reports-old/droidloom-feasibility-20261110.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 261 | **#604** 合成器缺 `wp_linux_drm_syncobj_manager_v1` 时先查「谁没广告」，别先怪内核/驱动** —— 结论与判据见正文（[专题报告](../../droidloom/archive/20261219-reports-old/droidloom-feasibility-20261110.md)） | <!-- archived=2026-11-14 -->
| 262 | **#605 `make olddefconfig` 删 `CONFIG_ARCH_QCOM` 的旧坑已不复现，但验证方式要换** | [droidloom-feasibility-20261110.md](../../droidloom/archive/20261219-reports-old/droidloom-feasibility-20261110.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 263 | **#606** 判「合成器支不支持 `linux-drm-syncobj`」别去编 phoc，先起一个 headless wlroots** —— 结论与判据见正文（[专题报告](../../droidloom/archive/20261219-reports-old/droidloom-feasibility-20261110.md)） | <!-- archived=2026-11-14 -->
| 264 | **#607** 内核 LOCALVERSION 一改，设备上整棵模块树就“消失”，症状会伪装成「GPU/显示坏了」** —— 结论与判据见正文（[专题报告](../../droidloom/archive/20261219-reports-old/droidloom-feasibility-20261110.md)） | <!-- archived=2026-11-14 -->
| 265 | **#608** droidloom 在本 rootfs 上过不了它的“祖先目录必须 root:root 且不可组写”契约** —— 结论与判据见正文（[专题报告](../../droidloom/archive/20261219-reports-old/droidloom-feasibility-20261110.md)） | <!-- archived=2026-11-14 -->
| 266 | **#609** 给合成器补 `linux-drm-syncobj-v1` 时 `drm_fd` 必须有值 —— 结论与判据见正文（[专题报告](../../droidloom/archive/20261219-reports-old/droidloom-l2-phoc-syncobj-20261111.md)） |
| 267 | **#610** phoc 主机侧构建的三个硬坑** —— 结论与判据见正文（[专题报告](../../droidloom/archive/20261219-reports-old/droidloom-l2-phoc-syncobj-20261111.md)） |
| 268 | **#611 跑构建目录里的 phoc 要指 `GSETTINGS_SCHEMA_DIR`**：phoc 启动即读 `mobi.phosh.phoc`（它自己的 schema），宿主没装 phosh 就… | [196-phoc广告syncobj与arm64构建坑.md](../../phosh/pitfalls/sessions/196-phoc广告syncobj与arm64构建坑.md) <!-- created=2026-11-11, last=2026-11-11 --> |
| 269 | **#612** 编 phoc 时「设备在版版本」与「系统 wlroots」必须一起看** —— 结论与判据见正文（[专题报告](../../droidloom/archive/20261219-reports-old/droidloom-l2-phoc-syncobj-20261111.md)） |
| 270 | **#613 换合成器二进制后判据要分两层看**：`wayland-info` 里出现目标全局只证明「广告了」，还要看客户端能不能 **bind 后继续跑** —— 本轮两条判据 = ① 57 个全局含 `wp_linux_drm_syncobj_manager_v1` v1… | [droidloom-l2-phoc-syncobj-20261111.md](../../droidloom/archive/20261219-reports-old/droidloom-l2-phoc-syncobj-20261111.md) <!-- created=2026-11-11, last=2026-11-11 --> |
| 271 | **#614** droidloom 起不来先过这四道门，别怀疑内核 | [614](../../droidloom/pitfalls/sessions/269-droidloom启动四道门.md) |
| 272 | **#615** 「点输入框 OSK 不弹」在 phoc 上是协议分工（`enable` 对 v≥2 客户端**故意** return） | [615](../../phosh/pitfalls/sessions/270-OSK不弹是phoc版本门.md) |
| 273 | **#616** droidloom 通知紧循环：不能靠热补丁二进制「降级」，只能重编加 env 门 | [616](../../phosh/pitfalls/sessions/270-OSK不弹是phoc版本门.md) |
| 274 | **#617** GRUB→EFI-stub 直启在本板「60–70 s 硬件掉电」，墙在我们这套 UEFI 件、不在机型/GRUB | [617](../../phosh/pitfalls/sessions/270-OSK不弹是phoc版本门.md) |
| 275 | **#618** 修好 phoc 版本门后 Firefox/GTK **仍不弹**：`GTK_IM_MODULE=fcitx` 让客户端根本不发 text-input-v3 | [618](../../phosh/pitfalls/sessions/273-OSK仍不弹是GTK_IM_MODULE遮蔽.md) |
| 276 | **#619** 「能打中文但没有候选词」= fcitx5 当前 IC 用的是 `keyboard-us`，不是 Rime；且 phoc 上必须 `CurrentUI=kimpanel` | [619](sessions/274-能打中文但无候选是IC用keyboard-us.md) |
| 277 | **#620** 「UEFI 后 ~60–70 s 硬件掉电」这个判读**可能是错的** —— 三臂日志全是一模一样的 ramoops oops | [620](sessions/275-掉电判读可能是ramoops-oops.md) |
| 278 | **#621** GRUB `gfxterm` 字号有**硬上限**：≥40 列 × ≥12 行，否则整块终端退回 EFI 文本模式 | [621](../../uefi/pitfalls/sessions/276-GRUB-gfxterm字号硬上限40列12行.md) |
| 279 | **#622** UEFI 路径上「内核有字」的充要条件 = `earlycon=efifb keep_bootcon`；打开 `SYSFB_SIMPLEFB` 单独不够 | [622](sessions/277-内核有字要earlycon-efifb-keep_bootcon.md) |
| 280 | **#623** initrd 前 602 字节全 0 ⇒ `Initramfs unpacking failed: no cpio magic` ⇒ 没有 initramfs、没有 USB gadget/SSH | [623](sessions/278-initrd前602字节全0导致no-cpio-magic.md) |
| 281 | **#624** focusd 固化（systemd user unit）+ 「自动弹/收」四个真缺口 | [624](sessions/279-focusd固化unit与零矩形误弹.md) |
| 282 | **#625** 主机重启后构建树的 `.o` 会静默损坏（ld 报 bad reloc / segfault，看着像内核或补丁坏了） | [625](../../kernel/power/pitfalls/sessions/280-主机重启后o损坏与suspend落地.md) |
| 283 | **#626** 我们自己写的系统（Linux gadget / initramfs / UEFI…）必须把 SN 锚定原厂值，不能写死模板串 | [626](sessions/281-我们自己的系统要把SN锚定原厂值.md) |
| 284 | **#627** 同一个东西存在两份「安装副本」时，缺陷会静默复活：打包副本（`packaging/**/files`）与权威源（`scripts/`、`rootfs/`）必须逐字同步 | [627](sessions/282-打包副本与权威源漂移.md) |
| 285 | G1-38 边角上机：Alt-Tab 跨窗漏收的确认口径 + 探测脚本「复活」陷阱 | [283-G1-38边角上机AltTab漏收确认与探测复活陷阱.md](sessions/283-G1-38边角上机AltTab漏收确认与探测复活陷阱.md) <!-- created=2026-11-12, last=2026-11-12 --> |
| 286 | **#638** `to-fastboot.sh` 的 ssh 半开：设备暖复位后连接不会 FIN，脚本停在「device -> fastboot」十几分钟 | [638](../../kernel/sensors/pitfalls/sessions/284-fastboot切换ssh半开与ADSP回归与config快照漂移.md) |
| 287 | **#647** 新 worktree 里单独编模块，要先 `modules_prepare` + 复制 `Module.symvers` | [647](../../kernel/build/pitfalls/sessions/108-mod-loop假reloaded与make-B毁config.md) |
| 288 | **#649** 对 `blob:none` 部分克隆仓跑 `git repack -a -d`：会按需拉全量 blob（反向膨胀 3 倍），断网/限速时挂死；正解 `GIT_NO_LAZY_FETCH=1` | [649](sessions/285-部分克隆仓repack会反向膨胀.md) |
| 289 | **#650** 用 `eldroid-bootctl reboot bootloader`（PSCI SYSTEM_RESET2 暖复位）进 fastboot 后马上 `fastboot boot`，实测 1 次黑屏 + 屏幕崩坏/core dump 告警；改 `ssh elden-root 'reboot bootloader'`（systemd 正常关机路径）后同镜像一次通过 | [650](sessions/286-暖复位后立刻fastboot-boot不可靠.md) |
| 290 | **#651** `/sys/power/wakeup_count` 一读就阻塞（把 systemd oneshot 服务永久挂住）；`/sys/power/suspend_stats` 是**目录**不是文件 | [651](sessions/287-待机采样器两处内核接口坑.md) |
| 291 | **#652** greetd 重启后会话「不存在」≠ 崩了：是**没解锁 | [652](../../phosh/pitfalls/sessions/288-greetd重启后会话不存在是没解锁.md) |
| 292 | **#653** focusd 的 `State==0 ⇒ 收起` 会把非 fcitx 客户端的键盘弹了又立刻收 | [653](../../ime/zh-ime/pitfalls/sessions/289-focusd的State0判据把非fcitx客户端的键盘弹了就收.md) |
| 293 | **#654** 给发行版同名包换二进制：只 `install` 不够，必须 divert + hold | [654](sessions/290-替换发行版同名包要divert加hold.md) |
| 294 | **#655** 同分辨率多模式时 `wlr-randr --mode` 会**静默按首选模式生效**（本机 8 个 1904x3040@165/144/120/90/60/40/30/24） | [655](../../phosh/pitfalls/sessions/292-显示线三坑与野phoc抢输入设备.md) |
| 295 | **#656** 自己随手跑一个 `phoc -v` 会独占输入设备，让真会话收不到按键 | [656](../../phosh/pitfalls/sessions/292-显示线三坑与野phoc抢输入设备.md) |
| 296 | **#657** 「打开 app 一直加载到超时」= phosh 0.59 的 `app-tracker` 等不到启动完成信号（GTK 4.24 不发） | [657](../../phosh/pitfalls/sessions/293-phosh启动跟踪只认合成器回报GTK4不发.md) |
| 297 | **#658** 「设备能枚举」不等于「fastboot 命令通道可用」：多项目共用一台 USB 调试主机时，隔壁项目的孤儿 `fastboot` 进程会抢走通道，表现为**我们的命令发出后设备黑屏崩溃 | [658](../../kernel/usb/pitfalls/sessions/294-多项目共用USB主机-fastboot通道被抢.md) |
| 298 | **#664** ESP 满时 `esp-install-grub.sh --activate` 会「半成功」：备份 cp 失败但覆盖照做，跑的是上一版 EFI | [664](sessions/299-ESP满时装件半成功.md) |
| 299 | **#663** 以 root 跑「会话侧体检」会静默读到 root 的 HOME 与 root 的 D-Bus 总线：三类假阴性一次全中 | [663](sessions/298-root下跑会话侧检查三类假阴性.md) |
| 300 | **#662** 两个「看起来等价」的陷阱：坏 pack 让 worktree/archive 假失败；lane 表「逐字节全等」≠ 行为等价（settle/skew 两组根本不写） | [662](sessions/297-坏pack与lane表全等陷阱.md) |
| 301 | **#661** 「GitHub release 直连可达」已失效：`--noproxy '*'` 会 60 s 超时；而容器出网前必须先手工起 `host-net-proxy` | [661](sessions/296-容器出网与GitHub直连失效.md) |
| 302 | **#659** GRUB（arm64 standalone）把 64 MB initrd 交给内核时数据被毁：设备上 36 ms 就 `Initramfs unpacking failed: broken padding`，而同一份件在 QEMU `-kernel` 直接启动要 6.45 s 才解包成功 | [659](../../uefi/pitfalls/sessions/295-GRUB大initrd交接坏掉.md) |
| 303 | **#666** QEMU 复刻「ramoops 盖住 initrd」时两个必踩的装法陷阱：`-dtb` 与 `-device loader` 抢同一地址；`-initrd` 让物理地址不可控 | [666](sessions/302-QEMU复刻ramoops压initrd的两个装法陷阱.md) |
| 304 | **#665** Mu UEFI 把 initrd buffer 分配进 DTB 的 `ramoops` 保留区，内核自己的 pstore 控制台把 initrd 中间几 MB 写掉 | [665](sessions/300-Mu把initrd分配到ramoops保留区.md) |
| 305 | **#667** `q28-boot-watchdog` 只认 `/sys/class/drm/card0`：走 UEFI/GRUB 路径时 msm 是 **card1** ⇒ 一次完全正常的启动被判「Q28 坏发」并自动重启两次 | [667](../../uefi/pitfalls/sessions/303-q28看门狗只认card0-UEFI路径card1误判.md) |
| 306 | **#668** GRUB 嵌入菜单里「用 grubenv 变量选臂」在 menuentry 之外不生效：`search`+`load_env`+`save_env` 顶层一组静默无效 ⇒ 永远走 default=0 | [668](../../uefi/pitfalls/sessions/304-grubenv选臂不生效-用固定default两枚EFI.md) |
| 307 | **#669** EDL 侧「静默给错数据 / 静默不写 / 大块读失联」三类工具缺陷；正解 = 用 `qdl sha256` 让设备端算摘要当第二把尺子 | [669](sessions/305-edl静默给错数据-用qdl设备端sha256当第二把尺子.md) |
| 308 | **#670** 无桌面会话里 `keyring.get_password()` 会**无限阻塞**（不是报错）⇒ 任何"邮件/凭据自动化"脚本必须给预算 + 环境变量退路 | [670](sessions/306-无桌面keyring无限阻塞.md) |
| 309 | **#671** 重发新版本前必须 strip 补丁件里的 `Message-ID`/`In-Reply-To`/`References`，否则 git send-email 照抄旧 MID | [671](sessions/307-重发新版本必须strip-Message-ID头.md) |
| 310 | **#672** 实验前必须先读 A/B 槽属性：`boot_x` 条目 byte6 的 bit7(0x80)=UNBOOTABLE 会让 ABL **直接拒绝执行镜像**，把一整轮失败样本全部污染 | [672](sessions/308-unbootable槽标志污染整轮实验.md) |
| 311 | **#673** 写盘前先算「覆盖冲突」：`linux` 起点 LBA 90504 = 原 `super` 起点 ⇒ 写完 6 GiB rootfs 之后，「回退 = `fastboot --set-active=a`」这条口径自动作废 | [673](sessions/309-写盘前先算覆盖冲突.md) |
| 312 | **#674** 第三方「非零块切片」线刷包有空洞：覆盖式刷机能用，**重建 super 时必须补齐**（否则 vendor 是坏的） | [674](sessions/310-第三方片包空洞要补齐.md) |
| 313 | **#675** `qdl` 的会话生命周期：**一条 qdl 命令结束 = 设备离开 9008**；多目标必须写在同一条命令里，单独 `qdl reset` 必然报 `SAHARA: failed to read request` | [675](sessions/311-qdl会话生命周期与多目标一条命令.md) |
| 314 | **#676** `proot` + `fakeroot` 不能用来造 Debian rootfs（`signal 11` + `libfakeroot payload not recognized`，6 连败）⇒ `sudo` 真 root + 注册 `qemu-aarch64` | [676](sessions/312-proot假root造rootfs不可用与门禁写死件名.md) |
| 315 | **#677** 「切槽」在两个工具里语义不同：`fastboot --set-active`（ABL 实现，**会**清 bit7 + 补 retry=7）vs 本地 `eldroid-bootctl slot set-active`（只写 active/retry，**不清 UNBOOTABLE**）⇒ 后者是「假恢复」 | [677](sessions/313-切槽两工具语义不同-本地工具假恢复.md) |
| 316 | **#678** `boot_b` 的 bit7 **原厂就是 1**（`0xf3`/`0xfb`），`boot_a` 是 0（`0x77`/`0x7f`）⇒ 「byte6 bit7=1 就是 UNBOOTABLE」只在 **a 槽**成立，判据必须**按槽基线**比 | [678](sessions/314-boot_b的bit7原厂就是1.md) |
| 317 | **#679** 首次启动 / 恢复出厂后，**停在 Lenovo logo 72 s** 是正常的；按「>1 min = 卡死」判断会误杀，而**打断启动 = ABL 记一次失败**（retry −1，7 次后自标 UNBOOTABLE） | [679](sessions/315-首启logo停留72s属正常.md) |
| 318 | **#680** 磁盘根少 `/init` 或 `/usr/local/sbin/usb-gadget` 时，`systemd` 照样起 ⇒ 设备症状是「只有背光 + USB 完全不枚举」，与「内核坏了/卡死」**无法区分 | [680](../../kernel/usb/pitfalls/sessions/316-磁盘根缺init与usb-gadget-症状等于内核坏.md) |
| 319 | **#681** #685 minbase 根到桌面的五个静默失败 | [681](sessions/317-minbase根到桌面五个静默失败.md) |
| 320 | **#686** 分区名 → LUN 归属不是「猜」，是查表 + sysfs 反查（脚本审查 P1-3 落地） | [686](sessions/318-分区名到LUN归属要查表加反查.md) |
| 321 | **#687** split-super 必须「缺片即硬拒」，但别把它泛化到 userdata（官方包刻意不带件） | [687](sessions/319-split-super缺片硬拒但别泛化到userdata.md) |
| 322 | **#688** 本仓远端默认分支是 `main`：`git push <remote> HEAD:master` 会**静默新建**一条 master，而不是报错 | [688](sessions/320-push写HEAD到master会静默新建分支.md) |
| 323 | **#689** 重建最小根只恢复「包 + 桌面」，**非包状态**（公钥/sudo/WiFi 凭据/dconf）会静默丢 —— 症状是「ssh 不通」 | [689](sessions/321-重建根丢的是非包状态.md) |
| 324 | **#690** 现役主线核（vk192）**没有** vendor RESTART2 钩子 ⇒ Linux→fastboot/EDL 的软路径不存在（旧脚本全部静默空等） | [690](sessions/322-主线核无vendor-restart2软路径不存在.md) |
| 325 | **#691** 重装根的启动队列会被两个「我们用不上的包」卡死：`droid-juicer` 与 `plymouth-quit-wait` ⇒ 屏上停在开机服务日志、桌面永远不出现 | [691](sessions/323-启动队列被droid-juicer与plymouth卡死.md) |
| 326 | **#692** 让 `hexagonrpcd` attach ADSP sensor PD 会**硬崩整机**（无 Oops、无 pstore、journal 直接截断）—— 复现前必须带走证据再上机 | [692](../../kernel/sensors/pitfalls/sessions/324-hexagonrpcd-attach导致整机硬崩.md) |
| 327 | **#693** 自建根上的两件「开机卡死 / 整机掉电」——`droid-juicer` 与 `plymouth-quit-wait` 不是"慢"，是**死循环**；且不是普通卡死（连 syslog 都不刷了） | [693](sessions/325-droid-juicer与plymouth是死循环且伴随掉电.md) |
| 328 | **#694** 「进锁屏即整机掉电」的掉电链：三件 unit 的组合，以及一条零写盘救援舱（`systemd.mask=` on cmdline） | [694](sessions/326-掉电链定因与systemd.mask救援舱.md) |
| 329 | **#695** Android a 槽「起不来」的第一件事是查 `boot_a` 的 GPT 属性，不是查镜像 | [695](sessions/327-a槽起不来先查boot_a的GPT属性.md) |
| 330 | **#696** `make dtbs_check DT_SCHEMA_FILES=<yaml>` 对**没有 `select:` 的公共片段**恒空转（假绿） | [696](../../kernel/dts/pitfalls/sessions/328-dtbs_check加DT_SCHEMA_FILES对无select公共片段恒空转.md) |
| 331 | **#697** fastboot「无限回落」的三层真因（GUID 占位 / LUN 错配 / retry 抽干）与恢复顺序 | [697](sessions/329-fastboot卡死的三层真因-GUID占位与LUN错配.md) |
| 332 | **#698** 「驱动在、功能没了」——重建根丢的是**资产**（tplg / UCM2 / 取证工具），不是驱动 | [698](../../kernel/audio/pitfalls/sessions/330-重建根丢的是音频UCM与tplg资产.md) |
| 333 | **#699** 本机 PATH 里没有 `fastboot`：脚本的「工具在不在」判据会假 MISS，把整轮设备窗口挡在门外 | [699](sessions/331-主机PATH里没有fastboot-脚本preflight假MISS.md) |
| 334 | **#700** 重建根丢的是 T9 采样器（脚本 + 两枚手写 unit + `/var/lib/elden`）：「没有数据」会被读成「还没到下结论的时候」 | [700](sessions/332-重建根丢T9采样器-没数据被读成还没到结论.md) |
| 335 | **#701** 现役 vk192 上「Linux → fastboot」三条软路径全灭：BCB 复测不采纳、qbootctl 写失败、PSCI 钩子缺 ⇒ 只能物理键 | [701](sessions/333-Linux到fastboot三条软路径全灭-要物理键.md) |
| 336 | **#702** `--set-active=a` 后 ABL 直接走 recovery_a；而 recovery 里的 `adb reboot bootloader` 会改写 misc BCB | [702](sessions/334-set-active后ABL走recovery-recovery会写BCB.md) |
| 337 | **#703** `logfs` 只有第 1 段会被 ABL 覆写，seg1+ 全是出厂内容 —— 拿它当「本次启动」证据会把归因全做反 | [703](../../uefi/pitfalls/sessions/336-logfs只有第1段被ABL覆写其余是出厂内容.md) |
| 338 | **#704** 「某件已不可用 / 需要重建」这两个结论，都必须在查完**构建归档**和**配方真实基线仓**之后才许写 | [704](sessions/337-重建前先查构建归档与配方真实基线仓.md) |
| 339 | **#705** 门禁「反作弊自检」不许就地改被 git 跟踪的真件：`trap` 兜不住 SIGKILL，门会自己制造假 FAIL | [705](sessions/338-门禁反作弊不许就地改被跟踪的真件.md) |
| 340 | **#706** 安卓 a 槽「三发同现象」之后别再盲试：先拿日志通道；附恢复区「双清」作用域的实证 | [706](sessions/339-a槽三发同现象-先造日志通道再换变量.md) |
| 341 | **#707** 切 A/B 槽与写分区都不需要物理键：`qbootctl -s` 从 Linux 可用，`dd` 可写可读回 | [707](sessions/340-Linux侧切槽与写分区都不需物理键.md) |
| 342 | **#708** 判断「某个 EFI 程序是否被执行」只能用**它自己 cfg 里的 token**；`elden_bootpath=uefi` 与 logfs 信标都不够 | [708](sessions/341-判断EFI程序是否执行只能用它自己cfg里的token.md) |
| 343 | **#709** `phosh-osk-stub` 0.46 的 `completion-mode` **没有 `always`**（枚举只有 none/hint/manual）——照新版本文档配会静默「什么都不发生」 | [709](../../phosh/pitfalls/sessions/343-osk-stub-046没有always模式.md) |
| 344 | **#710** 上游 pristine 板 DTS 上做 `fastboot boot` = **全盲实验**：DTB 里 `ufs` 是 `disabled`，内核起来也挂不到根 | [710](../../kernel/dts/pitfalls/sessions/344-上游pristine板DTB上fastboot-boot是全盲实验.md) |
| 345 | **#712** 「Linux → BL 只能物理键」是错的：`reboot bootloader` 一直可用 | [712](sessions/345-Linux到BL一直可用-推翻只能物理键.md) | <!-- created=2026-11-23, last=2026-11-23 -->
| 346 | **#713** 空 `user-data` 让 librime 每发部署失败（`.userdb` 不持久化 + 产物落进 cwd），**不是**「候选为空」 | [713](../../ime/zh-ime/pitfalls/sessions/346-rime-user-data空串让候选静默为空.md) |
| 347 | **#714** `apt-mark hold` 会把 `dpkg-query -W -f='${Status}'` 首词改成 `hold`，门禁只匹配 `install ok installed` 就常红 | [714](sessions/347-dpkg-hold让包状态门常红.md) |
| 348 | **#715** 设备上「agent 不能注入触摸」已过时：`/dev/uinput` + ydotool + 自建虚拟触摸屏都能用（但虚拟**键盘**会压住 OSK） | [715](sessions/348-uinput与ydotool与虚拟触摸屏都可用.md) |
| 349 | **#716** 「输入法键盘唤不起来」在 Phosh 栈上有**三个**互不相同的成因，其中两个是被部署造出来的 | [716](sessions/349-输入法键盘唤不起的三个成因.md) |
| 350 | **#717** 重编 osk-stub 漏打一枚补丁 ⇒ 功能静默消失（没有报错、键盘照弹、只有 `strings` 能查） | [717](../../phosh/pitfalls/sessions/350-重编osk-stub漏打补丁会静默丢功能.md) |
| 351 | **#718** 把 pending 镜像 loop 挂载一次 ⇒ sha 与 MANIFEST 漂移（数据块没变，变的全是 superblock/inode metadata） | [718](sessions/351-loop挂载pending镜像会改superblock导致sha漂移.md) |
| 352 | **#719** 设备 RTC 停在 1970 ⇒ `rtcwake -m mem -s 120` / `wakealarm +180` 都**立即醒**（1.6–1.9 s），别读成「s2idle 挂不住」 | [719](../../kernel/power/pitfalls/sessions/352-RTC在1970会让rtcwake立即醒.md) |
| 353 | **#720** lisgd 的手势回调是 **fork+exec（不经 shell）** ⇒ `VAR=value cmd` 前缀形式会**静默不执行 | [720](../../phosh/pitfalls/sessions/353-lisgd回调不走shell.md) |
| 354 | **#721** POSIX sh 里 `$_cl` 不是「变量 _cl」——`$_` 是特殊变量，会被解析成 `${_}` + 字面 `cl` | [721](sessions/354-sh里下划线开头的变量必须加花括号.md) |
| 355 | **#722** systemd ≥257 移除了 `reboot` 的位置参数 ⇒ `systemctl reboot bootloader` 是 **no-op**（rc=0、设备纹丝不动） | [722](sessions/355-systemd257移除reboot位置参数.md) |
| 356 | **#723** 主机侧传 `--auto`、设备侧参数解析器不认 ⇒ 软重启「静默不执行」，表现为「设备没反应」 | [723](sessions/356-主机侧传auto设备侧不认导致软重启静默不执行.md) |
| 357 | **#724** 判「上游缺口」时只查 lore/patchwork 会漏：必须查**维护者树的最新提交 | [724](sessions/357-判上游缺口必须查维护者树.md) |
| 358 | **#725** `checkpatch.pl <file.patch>` 可能把补丁本身当**源码文件**解析 ⇒ 报一串假的 `ERROR: trailing whitespace` | [725](sessions/358-checkpatch按文件模式解析patch文件会报假trailing-whitespace.md) |
| 359 | **#726** power_supply 的 `usb_type` sysfs 是「方括号里才是当前值」，把首词当值会误判整条结论 | [726](../../kernel/usb/pitfalls/sessions/359-power-supply-usb-type-sysfs方括号才是当前值.md) |
| 360 | **#727** partial clone 上查缺失对象会**静默联网回填**：代理链路挂死时表现为「命令永久卡住」 | [727](sessions/360-partial-clone查缺失对象会静默联网回填.md) |
| 361 | **#728** 零写盘旧件的根标签漂移停在 initramfs | [728](sessions/361-零写盘旧件的根标签漂移停在initramfs.md) | <!-- created=2026-11-25, last=2026-11-25 -->
| 362 | **#729** 大文件下载通道与「落地校验」 | [729](sessions/362-大文件下载通道与落地校验.md) | <!-- created=2026-11-25, last=2026-11-25 -->
| 363 | **#730** Debian 交叉打包脚本用**相对** `--sysroot` 会假报「pkg-config 找不到库」 | [730](sessions/363-debian交叉打包相对sysroot假报找不到库.md) |
| 364 | **#731** `git commit -m "…"` 里的反引号会被 shell 先执行 | [731](sessions/364-commit-m-反引号被shell执行.md) |
| 365 | **#732** `systemctl unmask` 一个**本来就 enabled** 的 unit = 让它每次开机自启（本次 = 5 次启动硬崩循环） | [732](sessions/365-unmask-enabled-unit导致开机硬崩循环.md) |
| 366 | **#733** ramoops/pstore 在本机**读过即毁**：DDR 内容不跨复位存活（ECC 780/780 不可恢复） | [733](sessions/366-ramoops内容不跨复位存活-pstore不能当取证通道.md) |
| 367 | **#734** 「插着线却充不进电」先查 charge-watch **unit 是否在设备上**（脚本在 ≠ 服务在） | [734](../../kernel/power/pitfalls/sessions/367-charge-watch-unit从未装到设备-插着线净放电.md) |
| 368 | **#735** 屏幕「黑」不等于面板熄/DPMS 关：判据是合成器能不能出帧，唤醒靠注入输入事件 | [735](../../kernel/display/pitfalls/sessions/368-屏幕黑却DPMS-On-判据是合成器出帧.md) |
| 369 | **#736** 「校验」脚本自己会写/删 —— `--check` 必须只读，否则门在给自己盖章 | [736](sessions/369-校验脚本自己会写-先删后验等于自己盖章.md) |
| 370 | **#737** ADSP 一停/一错就**静默硬复位整机**：CDSP 不会；「跑 `-s` 看崩不崩」不能当内核侧判据 | [737](../../kernel/sensors/pitfalls/sessions/576-ADSP-stop硬复位整机-ADSP侧故障一律静默复位.md) | <!-- created=2026-11-26, last=2026-11-26 -->
| 371 | **#738** ABL `logfs` 只留**最近一次**启动的日志，且 `Reset by PSHOLD` 与正常重启同款 ⇒ 复位取证必须「复位后第一发即读」 | [738](../../uefi/pitfalls/sessions/577-ABL-logfs只留最近一次启动-复位取证不可回溯.md) |
| 372 | **#739** `regmap` debugfs **没有 `access` 文件**时，用户态读不到 PMIC 任意寄存器；`registers` 是**缓存值**（含默认值），不能当新鲜读数 | [739](sessions/578-regmap-debugfs没有access文件-寄存器缓存值不能当读数.md) |
| 373 | **#740** `scp` 下发的文件若在**硬复位前没落盘**，复位后「尺寸不变、内容全 0」——看起来像"程序跑不起来" | [740](sessions/579-scp下发后未落盘-硬复位后文件内容全0.md) |
| 374 | **#741** SSC 传感器 attach：`-R` 必须是 **0.5.0 扁平布局** + 配置必须是**真 vendor 文件**；同一 boot **只能 attach 一次 | [741](../../kernel/sensors/pitfalls/sessions/580-SSC-sensors-attach需要真vendor配置与扁平R树.md) | <!-- created=2026-11-27, last=2026-11-27 -->
| 375 | **#742** `hexagonrpcd` 的 `apps_std_procs[]` **按方法号当索引**：加新方法时必须占对下标且 `n_procs` 等于表长，否则越界读全局区（ASan 一次定位） | [742](../../kernel/sensors/pitfalls/sessions/581-hexagonrpcd方法表按索引dispatch-新方法必须占对下标.md) |
| 376 | **#743** FastRPC `in sequence<byte>` 的 **size word 就在 prim buffer 里**：def 里别再多写一个 `WORD`；且签名不匹配不要 abort 监听循环 | [743](../../kernel/sensors/pitfalls/sessions/582-FastRPC-sequence-byte的size-word别重复计入def.md) |
| 377 | **#744** hexagonrpcd 的 `'w'` **不能** `O_TRUNC`：固件会把同一个 registry 文件反复 reopen 续写 | [744](sessions/583-写模式w不能O_TRUNC-固件会多次reopen同一registry文件.md) |
| 378 | **#745** 判据门的「≥N 字说明」挡不住模板化用途句：批量回填能刷绿而零信息 | [745](sessions/584-判据门的字数阈值挡不住模板化用途句.md) |
| 379 | **#746** 一条串口上挂了两个读者 ⇒ 输的命令「有时执行、有时被当成用户名」 | [746](sessions/585-ttyGS0两个读者-命令有时执行有时被当用户名.md) |
| 380 | **#747** 「一命中就杀」的等待逻辑把 QEMU 全链门变成恒假红（J3/J4 结构上不可能 PASS） | [747](sessions/586-QEMU全链门一命中就杀导致J3J4恒红.md) |
| 381 | **#748** Coresight 补 CONFIG 不够：三个「静默不生效」的半截条件 | [748](../../kernel/interconnect/pitfalls/sessions/587-coresight补CONFIG不够-三个半截条件.md) |
| 382 | **#749** `reboot2` 早该退役，但二进制还在 PATH 里 —— 只写「已停用」挡不住下一次手滑 | [749](sessions/588-reboot2退役-设备上换成拒绝壳.md) | <!-- created=2026-11-27, last=2026-11-27 -->
| 383 | **#750** 传感器 unit 在 `/dev/fastrpc-adsp` 缺失时**不能用 `ExecStartPre` 等一会就 `exit 1` + `Restart=on-failure`**（实测每 65 s 重启，累积 47 次） | [750](../../kernel/sensors/pitfalls/sessions/589-传感器unit缺fastrpc节点时别用ExecStartPre+Restart-会无限重启.md) |
| 384 | **#751** 删 `out/boot-elden.img`（无版本号默认产物）会让 §5d 内核身份表新鲜度变 **FAIL**，而它的修复提示（重跑 `vk-identity.py`）是本项目的禁区 | [751](sessions/590-vk身份表新鲜度-删无版本号拷贝会FAIL.md) |
| 385 | **#752** 反向接线（数据线短边 + PD 长边）下 `usb_type` 仍写 `[SDP]`；且假 `v_bus` 样本与「充满后 ICL 写 EINVAL」都会让 `charge-watch` 静默跑偏 | [752](../../kernel/usb/pitfalls/sessions/591-反向接线usb_type仍报SDP与假vbus样本.md) |
| 386 | **#753** droidloom 不投影「图形 Android IME」窗口 ⇒ 宿主看不到软键盘；用 `adb screencap` 验键盘 = 假绿 | [753](../../droidloom/pitfalls/sessions/592-droidloom图形IME不投影到宿主-adb截图假绿.md) |
| 387 | **#754** gmobile 面板条目「装了但零变化」不一定是没生效：phosh 的 corner shift 有 MIN_PADDING=9 逻辑 px 门槛；交叉编用户态件先修 sysroot 默认路径 | [754](../../phosh/pitfalls/sessions/593-gmobile条目零变化是阈值不是没生效-交叉编sysroot坑.md) | <!-- created=2026-11-28, last=2026-11-28 -->
| 388 | **#755** `uinput-touch` 注入的触摸只到 toplevel，**到不了宿主 OSK 层表面** ⇒ 自动化测键盘会是假阴性 | [755](../../phosh/pitfalls/sessions/594-uinput注入触摸到不了宿主OSK层表面.md) | <!-- created=2026-11-28, last=2026-11-28 -->
| 389 | **#756** 别 `pkill -x phosh-osk-stub`：键盘会「画得出来但按不动」，只能重启会话来复原 | [756](../../phosh/pitfalls/sessions/595-别pkill-phosh-osk-stub-键盘画得出按不动.md) | <!-- created=2026-11-28, last=2026-11-28 -->
| 390 | **#757** droidloom 上游**没有 PR 通道**（API 404）：只能 issue + compare 链接；上游只有 `main` 一条线 | [757](../../droidloom/pitfalls/sessions/596-droidloom上游关闭PR通道只能提issue.md) | <!-- created=2026-11-28, last=2026-11-28 -->
| 391 | **#758** 分页循环终止判据不能认裸 `Next page`（stub 的 `Next page:` ⇒ 无限自我分页，挂死 30 min）；Outlook XOAUTH2 / 翻页失败不能当空箱，按日期限窗并核对行数 | [758](sessions/597-分页判据只认Next-page-page-N.md) | <!-- created=2026-11-28, last=2027-01-02 -->
| 392 | **#759** 换 phoc/重启 greetd 后 `droidloom.service` 不会自己回来（症状 = 小红书打不开、catalog 每 2 s 报 `No such file or directory`） | [759](../../droidloom/pitfalls/sessions/598-重启greetd后droidloom不自启-小红书打不开.md) |
| 393 | **#760** `tools/uinput-touch` 的**点按**能进合成器，但**滑动不触发 phoc 手势**（手势验收只能真手指） | [760](sessions/599-虚拟触屏能点不触手挥手势.md) |
| 394 | **#761** Android 应用要出宿主键盘，droidloom 窗口必须**自己有宿主键盘焦点**；`adb shell input tap` 不给焦点 ⇒ 自动化会假阴性 | [761](sessions/600-Android出宿主键盘需要宿主键盘焦点-adb点击是假阴性.md) |
| 395 | **#762** 宿主 OSK 吃住键盘焦点 ⇒ droidloom 的 `enable` 判据死锁（「点输入框唤不出键盘」的真因，T43 ① 修不了） | [762](../../phosh/pitfalls/sessions/601-宿主OSK吃住键盘焦点导致enable判据死锁.md) |
| 396 | **#763** 「键盘只能输入一个字」是**应用每键重启输入**触发的 Android 侧丢弃，不是宿主键盘坏了；纯文本输入框不受影响 | [763](sessions/602-只进一个字是应用每键重启输入-纯文本框不受影响.md) |
| 397 | **#764** `iio-sensor-proxy` 重启竞态留下「幽灵 claim」⇒ ALS 永不上报、`LightLevel` 恒 0 | [764](sessions/603-iio代理重启竞态留下幽灵claim-ALS永不上报.md) |
| 398 | **#765** `ACCEL_MOUNT_MATRIX` 旧标定在本机是错的：平放屏幕朝上却报 `face-down`（tilt 反向） | [765](../../kernel/sensors/pitfalls/sessions/604-ACCEL-MOUNT-MATRIX旧标定让平放报face-down.md) |
| 399 | **#766** 非 root 的 `dbus-monitor` 看不到单播 `PropertiesChanged` ⇒ 「lux 60 s 变化 12 次」这类口径作废 | [766](sessions/605-非root-dbus-monitor看不到单播-传感器频次口径作废.md) |
| 400 | **#767** phosh 在 `iio-sensor-proxy` 重启后**永不重新 claim** 加速度计（客户端侧缺重连 + 属性竞态 + 缓存失效） | [767](../../phosh/pitfalls/sessions/606-phosh只监听has-accelerometer和orientation-代理重启后永不重claim.md) |
| 401 | **#768** droidloom 升级包覆盖会**抹掉本地 patch 承接二进制**（`/usr/bin/droidloomd`、`package-helper`）⇒ cell 起不来 | [768](../../droidloom/pitfalls/sessions/607-droidloom升级覆盖会抹掉本地patch承接二进制.md) |
| 402 | **#769** `tools/uinput-touch` 的绝对坐标在 `Scale=3.0` 的 DSI 上**不可靠**（小按键盲打必错） | [769](sessions/608-uinput虚拟触摸在scale3下坐标不可靠.md) |
| 403 | **#772** `elden-sensorspd` 的 `Type=oneshot` + `TimeoutStartSec` 每 190 s 杀一次长驻 rpcd ⇒ 逐次泄漏 DSP PD，最后 ENOSPC、传感器静默死 33 h | [772](../../kernel/sensors/pitfalls/sessions/609-sensor-unit-flap-pdleak.md) |
| 404 | **#773** 本板 `echo stop > /sys/class/remoteproc/remoteproc0/state` 会**整机复位**（ssh 立即断，1 min 后自回） | [773](../../kernel/sensors/pitfalls/sessions/609-sensor-unit-flap-pdleak.md) |
| 405 | **#774** droidloom 里 OSK 退格失效是三层独立缺陷叠加（数字键盘把退格当文本发 / 私有 keymap 被当 evdev / 键路由认宿主焦点） | [774](../../droidloom/pitfalls/sessions/610-droidloom-osk-backspace-three-layers.md) |
| 406 | **#775** 上游 GNOME GitLab 仓 CI 强制 `Signed-off-by`（`ci-fairy check-commits --signed-off-by`）：漏了必红，且不影响 `mergeable` | [775](sessions/611-upstream-ci-requires-signed-off-by.md) |
| 407 | **#776** droidloom 宿主件跨 release 升级被 image 侧 `input wire ABI` 挡住（54 件装上即 Cell 起不来） | [776](../../droidloom/pitfalls/sessions/612-droidloom-host-bins-need-matching-runtime.md) |
| 408 | **#777** 本机 `install` 是 uutils coreutils ⇒ `make dtbs_install -jN` 与 `builddeb` 会假失败 | [777](sessions/02-内核DTS构建.md) | <!-- created=2026-11-29, last=2026-11-29 -->
| 409 | **#778** 本机裸读 GPU aperture / qfprom nvmem 会直接把设备打 panic 重启 | [778](sessions/02-内核DTS构建.md) | <!-- created=2026-11-29, last=2026-12-01 -->
| 410 | **#779** 模块目录按 UTS 目录名整目录拷贝/改名 ⇒ vermagic 全盘不匹配，伪装成「GPU/显示回归」 | [779](sessions/02-内核DTS构建.md) |
| 411 | **#780** slim busybox initramfs 启动件缺 ADSP/CDSP/传感器/声卡 —— 而桌面照常绿 | [780](sessions/02-内核DTS构建.md) |
| 412 | **#781** 自编 Mesa 必须用 Debian 的版本化 soname/VERDEF —— 否则 phoc 照样起、`gbm` 消费者全废（假绿） | [781](sessions/613-自编Mesa必须用Debian版本化soname.md) |
| 413 | **#782** 交叉编 lane 的 `_pkggen` 指向 sid sysroot ⇒ 产物 RPATH/符号要求 sid，NEEDED 计数门抓不到 | [782](sessions/614-交叉编lane的pkggen指向sid-sysroot.md) |
| 414 | **#783** `grim`/screencopy 失败先查 output 是否 enabled —— idle 关屏态下 screencopy 必然失败，且 `wlr-randr --off` 会让 phoc 退出 | [783](sessions/615-grim失败先查output是否enabled.md) |
| 415 | **#784** phosh 锁屏「向上滑动以解锁」走 GTK HdyCarousel 翻页，**不经过** phoc 的 gesture/drag 路径 —— 别把解锁不了归因到合成器补丁 | [784](../../phosh/pitfalls/sessions/616-锁屏上滑走phosh-carousel不经phoc手势.md) | <!-- created=2026-11-29, last=2026-11-29 -->
| 416 | **#785** lisgd 的 `-g` 字段序写反 = 侧滑**静默**失效（不报错、不日志、看不出） | [785](../../phosh/pitfalls/sessions/617-lisgd-g字段序写反等于静默失效.md) |
| 417 | **#786** 自编 Mesa 只换 libgallium 不够：EGL 平台被砍 + `libEGL_mesa` 必须成对 + `ldconfig` 会把 soname 软链改指 `.dpkg-dist` | [786](sessions/618-自编Mesa-EGL平台缺失与双件配对.md) |
| 418 | **#787** 自编 phoc 把 Xwayland 路径编成**主机构建目录** ⇒ 设备上永远没有 X11（老应用全废，桌面照样绿） | [787](../../phosh/pitfalls/sessions/619-自编phoc的Xwayland路径编成构建目录.md) |
| 419 | **#788** droidloom 旋转后画面被（非等比）拉伸：先看合成空间是否被「首个 configure」钉死 | [788](../../droidloom/pitfalls/sessions/620-droidloom旋转拉伸先看合成空间钉死.md) |
| 420 | **#789** phoc 0.59 的 GLib 日志开关不是 `G_MESSAGES_DEBUG`：改用 `g_log_writer_default_set_debug_domains`（env 按**空格**切） | [789](../../phosh/pitfalls/sessions/621-phoc059日志开关不是G_MESSAGES_DEBUG.md) |
| 421 | **#790** 语音输入链两个静默坑：`wl-copy --paste-once` 立即退出（wl-clipboard 2.2.1）；`su -l` 给的 `WAYLAND_DISPLAY` 是 `wayland-1` 而 socket 是 `wayland-0` | [790](../../kernel/display/pitfalls/sessions/622-语音链wl-copy-paste-once与su-l的WAYLAND_DISPLAY.md) |
| 422 | **#791** 触觉不生效 = `aw86927-haptics` 没人给它打 `FEEDBACKD_TYPE=vibra`；按键音不响 = 主题里没有 `button-pressed.oga` | [791](../../kernel/haptics/pitfalls/sessions/623-haptics缺udev规则与按键音缺件.md) |
| 423 | **#792** 语音输入在真实房间底噪下必然幻觉上屏：单一 dB 门不够，要「地板自适应 + VAD + 置信度」三道闸 | [792](sessions/624-语音幻觉三道闸.md) |
| 424 | **#793** Stevia 0.59 的语音键：协议要照源码抄，且**文本只在 completion bar 模式才提交 | [793](../../phosh/pitfalls/sessions/625-stevia语音键协议与completion态约束.md) |
| 425 | **#794** salsa fork 的 CI 红 ≠ 分支内容有问题：Debian 通用 salsa-ci 与 Mobian 包装结构性不兼容 | [794](../../kernel/audio/pitfalls/sessions/626-salsa-fork-ci对mobian包装结构性红.md) |
| 426 | **#795** whisper.cpp 默认只开 `min(4, hw)` 线程：8 核机上端侧 STT 白慢 44% | [795](sessions/627-whisper默认只开4线程.md) |
| 427 | **#796** 两个 whisper 进程并发 = 9× 塌陷（3.26 s → 29.5 s），partial 必须可 kill 且与终稿串行 | [796](sessions/628-两个whisper并发塌陷9倍.md) |
| 428 | **#797** 模型选型只看设备数：q8_0 在本机 ARM 上比 q5_1 快 2.1×，主机上只快 25% | [797](sessions/629-模型选型只看设备数-q8_0在ARM快2倍.md) |
| 429 | **#798** droidloom 的 cell 入口二进制是 `/usr/bin/droidloom-supervisor`，不是 `droidloomd`：只换 droidloomd 会**静默不生效 | [798](../../droidloom/pitfalls/sessions/630-droidloom-cell入口是supervisor不是droidloomd.md) |
| 430 | **#799** `uinput-touch` 能点 GtkButton，却不激活 `GtkListBox` 行（cc 侧栏/列表验收别用注入） | [799](sessions/631-注入触摸能点按钮但不激活列表行.md) |
| 431 | **#800** `device-ctl ssh '<cmd>'` 不转发 stdin ⇒ `cat > 文件` 会**静默写空文件 | [800](sessions/632-device-ctl ssh不转发stdin-cat写空文件.md) |
| 432 | **#801** 在 `build/daily` 上 `git fetch` 新远程分支 ⇒ `check-doctor §5d` 报「内核身份表已过期」（假阳性） | [801](sessions/633-fetch远程分支ref会让内核身份表误判过期.md) |
| 433 | **#802** 上游开 issue 前必须跑「全量查重」：只看最近 N 条 ⇒ 重复三年前的同题件（p-m-s#143 撞 #26） | [802](sessions/634-上游开issue前必须全量查重.md) |
| 434 | **#803** 无人值守 `git send-email` 的失败形态是**静默**：keyring 锁 → 只打印 3 行文件名，`Result:` 一行都没有 | [803](sessions/803-无人值守send-email静默失败-keyring锁.md) | <!-- created=2026-12-01, last=2026-12-01 -->
| 435 | **#804** 设备侧「测试用守护进程」只靠 `trap` 收尾 ⇒ 外层被 SIGKILL/断链时留孤儿（还会占着已消失的虚拟 evdev 节点） | [804](sessions/804-设备侧守护进程只靠trap收尾留孤儿.md) |
| 436 | **#805** 宿主侧脚本 `bash scripts/wake-screen.sh` 恒静默 no-op（它是**设备侧**脚本，且失败被 `\|\| true` 吞掉） | [805](../../kernel/power/pitfalls/sessions/805-宿主侧脚本调设备侧wake-screen恒静默空转.md) |
| 437 | **#806** 「切页/激活」类测量必须先证明**目标真的被激活**：cc 收到未知面板 id 是静默 no-op（rc=0），锁屏态下窗口在锁屏背面 | [806](sessions/806-切页测量必须先证明目标真被激活.md) |
| 438 | **#807** 音频「听见」取证的两个仪器事实：sink 静音不影响 `.monitor`；`pw-record --target <名字>` 静默回落默认 source | [807](sessions/807-音频取证-monitor在静音级之前-pw-record不认名字.md) |
| 439 | **#809** dt binding 里写 `type: string` 不是合法写法：dt 标量类型必须走 `$ref: /schemas/types.yaml#/definitions/*` | [809](sessions/02-内核DTS构建.md) |
| 440 | **#810** dtschema 下节点带 `ports` 图对象时，`allOf: $ref <common>.yaml#` 分支的注解会整批丢失 ⇒ 必须做「去 ports 对照」才能把「属性缺声明」和「工具链 artifact」分开 | [810](sessions/02-内核DTS构建.md) |
| 441 | **#811** ath12k 的 `board-2.bin` board 名必须与**本机 PCI device id** 精确字符串相等：容器里写 `device=1107`（WCN7850）而本机是 `17cb:110e` ⇒ 只改 `board_api1_only` 不会生效，会静默回落 api1 的 `board.bin` | [811](sessions/04-固件外设.md) |
| 442 | **#812** 无关补丁不要带 `[PATCH N/M]` 编号单件投出：编号在告诉维护者「这是同一系列的第 N 枚」 | [812](sessions/28-上游邮件通道.md) |
| 443 | **#815** 列表投递前必须确认订阅真的完成：Mailman 3 的 `nonmember hold` 会静默扣审，唯一正面判据是 Welcome 回执 | [815](sessions/815-列表投递前必须确认订阅完成-Welcome回执是唯一判据.md) |
| 444 | **#813** binding/驱动 claim 只许对 pristine 上游树取证；本地 payload 的 binding + 本地驱动 = 循环自证 | [813](../../kernel/dts/pitfalls/sessions/813-binding与驱动claim只许对pristine上游树取证-本地payload循环自证.md) |
| 445 | **#814** 判「有没有人回」不能只看 patchwork comments；必须抓 `lore.kernel.org/all/<MID>/t.mbox.gz` | [814](sessions/814-判有人回不能只看patchwork-comments-必须抓lore-t.mbox.gz.md) |
| 446 | **#816** 只 `To:` 维护者、不带列表 Cc 的邮件永远查不到 lore 归档 | [816](sessions/816-只To维护者不进lore-回信必须Cc列表.md) |
| 447 | **#817** 「每轮必扫」的机器人评审机检自己会假绿：系列短路 + 缓存不失效 | [817](sessions/817-机器人评审机检会假绿-系列短路与缓存不失效.md) |
| 448 | **#818** OSK 有两个启动者：`systemctl --user start mobi.phosh.OSK.service` 会撞名 → 重启风暴 → 整个会话重启 | [818](../../phosh/pitfalls/sessions/818-OSK双启动者撞名致会话重启.md) |
| 449 | **#819** 跨发行版升级（trixie→forky）撞到的两类硬门：`/` 属主、`.mo` 归属 | [819](sessions/819-跨发行版升级的两类硬门-根目录属主与mo归属冲突.md) |
| 450 | **#821** `comm` 截断 15 字符：`grep -cx phosh-osk-stev` 恒 0 ⇒ 判据空转（两个 OSK 启动者也判绿） | [821](../../phosh/pitfalls/sessions/821-comm截断15字符致OSK判据恒0空转.md) |
| 451 | **#822** 熄屏时触摸点不亮：phoc 在 output disabled 时**先 return 再 notify_activity**（触摸事件被整条丢弃） | [822](../../phosh/pitfalls/sessions/822-熄屏时phoc丢弃触摸事件致点不亮.md) |
| 452 | **#823** 交叉 sysroot 的 soname 必须对齐**设备实际**的库：gnome-desktop `.so.20` vs `.so.21` ⇒ phoc/stevia 两件上机即死 | [823](sessions/823-交叉sysroot的soname必须对齐设备-forky-gnome-desktop21.md) |
| 453 | **#824** 判据命令在设备上不存在 ⇒ `cmd \| grep -c …` 恒 0，被读成「功能缺失」 | [824](sessions/824-判据命令不存在时grep-c恒0被读成功能缺失.md) |
| 454 | **#825** 设备判据把坐标写死成横屏 ⇒ 设备竖屏时该点越界，被判成「桌面坏了」 | [825](sessions/825-顶栏颜色判据写死横屏坐标-竖屏越界假FAIL.md) |
| 455 | **#826** OSK 的编辑键走「vk 私有 keymap 顺序码」⇒ 吃 raw evdev 的客户端（droidloom/Android）整条事件被丢 | [826](sessions/826-vk私有keymap顺序码被当成Android-evdev-keycode.md) |
| 456 | **#827** 屏熄后 `grim` 取帧 0 字节 = `DSI-1 Enabled: no`，不是桌面坏；`--on` 才恢复 | [827](../../kernel/display/pitfalls/sessions/827-屏熄后-grim0字节是DSI-1-Enabled-no不是桌面坏.md) |
| 457 | **#820** 自编 Mesa 的 soname 必须带 Debian 修订号（`VERSION` = 全版本） | [820](sessions/820-自编mesa的soname必须带Debian修订号.md) |
| 458 | **#828** `slot-attr.py` 的两处静默失效：依赖件未部署 + LUN 解析不认新内核布局 | [828](sessions/828-slot-attr两处静默失效-partlun未部署与lun解析不认新内核布局.md) |
| 459 | **#829** payload 拷了 `.c` 却没登记 Kconfig/Makefile ⇒ 驱动从未编译，而 DSI 会「静默不算失败」 | [829](../../kernel/display/pitfalls/sessions/829-payload拷贝c却未登记Kconfig导致驱动未编译-DSI静默不算失败.md) |
| 460 | **#830** 截图看不出 DSI 打包错：竖带只能人眼判 | [830](../../kernel/display/pitfalls/sessions/830-截图看不出DSI打包错-竖带只能人眼判.md) |
| 461 | **#831** 「cell 没有默认路由 / 出网 100% 丢包」是判据错：`ip route` 只看 main 表 + ICMP 不适格 | [831](sessions/831-ip-route只看main表与ICMP不适格-cell出网误判.md) |
| 462 | **#832** 自定义 boot 期 unit 若「挂在 multi-user.target 上 + 长等网络」⇒ 与 ath12k-rescan 互锁，wifi 永远起不来 | [832](../../kernel/wifi-bt/pitfalls/sessions/832-自建boot期unit长等网络与ath12k-rescan互锁.md) |
| 463 | **#834** `device-lock.sh` 与 `lib-device-lock.sh` 算出**两个不同锁文件** ⇒ 设备串行化形同虚设 | [834](sessions/834-device-lock与lib锁路径不一致两把锁.md) |
| 464 | **#833** 子代理的探针脚本继承用户会话 `WAYLAND_DISPLAY` ⇒ 测试窗口直接弹到用户 `:0` 桌面 | [833](../../kernel/display/pitfalls/sessions/833-子代理探针继承WAYLAND_DISPLAY弹到用户桌面.md) |
| 465 | **#835** `wake-screen.sh` 从 root 的 SSH 会话跑会把 `RUN_DIR` 解析成 `/run/user/0` ⇒ 恒 rc=3 假阴性；屏 DPMS=Off 时 `grim` 会**挂住**（无 timeout ⇒ ssh 一起卡死） | [835](../../kernel/power/pitfalls/sessions/835-wake-screen的RUN_DIR解析与grim挂住.md) |
| 466 | **#836** gdm3 与 greetd 双 display manager 抢 seat0：屏幕「进锁屏又被关掉」，而 phoc=1/failed=0 判据全绿 | [836](../../phosh/pitfalls/sessions/836-gdm3与greetd双DM抢seat0-屏幕进锁屏又被关掉.md) |
| 467 | **#837** 刚重启就立刻跑 doctor §46 ⇒ `wifi-ipv4` 假红（DHCP 未落，89 s 后自愈） | [837](../../kernel/wifi-bt/pitfalls/sessions/837-刚重启就立刻跑doctor46-wifi-ipv4假红.md) |
| 468 | **#838** 合成器/GSK 自己打的 VK 提示被当成 App 的 Vulkan 失败 ⇒ 4 枚 APK 全判 `vulkan` | [838](sessions/838-合成器自己打的VK提示被当成App的Vulkan失败.md) |
| 469 | **#839** GLThread「surface 到手前的正常等待」被当成 GL 失败 ⇒ `gles3jni` 长期被判 `3-native/gl` | [839](sessions/839-GLThread等待行被当成GL失败.md) |
| 470 | **#840** 品牌串判据用大小写敏感 grep ⇒ 漏掉 `/vendor/overlay/Droidloom*.apk` 与 idmap 路径，「maps 面 0 命中」假阴性 | [840](sessions/840-品牌串判据大小写敏感漏检.md) |
| 471 | **#841** `pw-record --target <非节点名>` 静默回退默认 monitor ⇒ 音频隔离判据假通过（假 audible + 假 silent） | [841](sessions/841-pw-record-target静默回退默认monitor.md) |
| 472 | **#842** `pipewire-pulse` 对不存在的 `PULSE_SINK` 静默回退默认 sink ⇒「不存在的 sink」不能当阴性对照 | [842](../../kernel/audio/pitfalls/sessions/842-pipewire-pulse对不存在PULSE_SINK静默回退.md) |
| 473 | **#843** ftrace 每 CPU 环缓冲提到 256 MB ⇒ 设备硬复位（无关机序列、pstore 空，归因未证） | [843](sessions/843-ftrace环缓冲256MB致设备硬复位.md) |
| 474 | **#844** `AInputEvent` 是 opaque：App 只走访问器，不要用结构体布局推断「输入 ABI 失配」 | [844](../../kernel/build/pitfalls/sessions/844-AInputEvent是opaque-不要用结构体布局推断输入ABI.md) |
| 475 | **#845** 向 ATL 的全部 pipe 盲写事件 ⇒ 污染 looper/命令管道、造出「热循环 + 反复 attach」的假象 | [845](sessions/845-向ATL全部pipe盲写事件会污染looper-只写attachLooper的输入管道.md) |
| 476 | **#846** vscreen 下给 X11/GTK 客户端自动点击：用 xdotool（XTEST），swaymsg/wlrctl 无效；首次点击常被焦点吞 | [846](sessions/846-vscreen下自动点击用xdotool-XTEST-swaymsg-wlrctl无效.md) |
| 477 | **#847** 同一 UTC 日给同一收件人域重投新版本 ⇒ 维护者当面点名；门禁只看内容不看频率 | [847](sessions/847-同一UTC日给同一收件人域重投新版本.md) |
| 478 | **#848** 判据正则太宽：`grep -qi audible` 命中备注里的 `AUDIBLE_RMS=200` ⇒ 把唯一的 audible 行改成 silent 仍判绿 | [848](sessions/848-判据正则太宽-备注里的AUDIBLE_RMS让silent也算audible.md) |
| 479 | **#849** `device-ctl tap X Y` 的坐标系是错的：`uinput-touch` 只认 `VS_W/VS_H` 环境变量，命令行 W/H 被静默忽略 ⇒ 落点全偏 | [849](sessions/849-device-ctl-tap坐标系错-uinput-touch只认VS_W环境变量.md) |
| 480 | **#850** 跨 dylib 按值枚举**中段插入**变体 ⇒ 判别值整体位移、尺寸不变（`objdump` 还会把它伪装成「调用点被换掉」） | [850](sessions/850-跨dylib按值枚举中段插变体-判别值位移尺寸不变.md) |
| 481 | **#851** droidloom 61 升级的三个部署缺口：bin/lib64 代次、libgui 搜索路径、vold `reboot_on_failure` | [851](../../droidloom/pitfalls/sessions/851-droidloom-61升级三缺口-bin-lib64代次-libgui搜索路径-vold整机重启.md) |
| 482 | **#852** droidloom 升级只换文件不合并 `cell.json` 的 `android_file_overrides` ⇒ 新版 recipe 的新覆盖项永远装不上（表现 = 加载期 CANNOT LINK / 进程不起） | [852](../../droidloom/pitfalls/sessions/852-droidloom升级不合并cell-json覆盖项-新recipe覆盖项装不上.md) |
| 483 | **#853** droidloom 的 `vold: Failed to open default fstab` / `bootctrl` / `reboot_on_failure` 三行是**每次 cell 启动的常态**，不等于主机重启 | [853](../../droidloom/pitfalls/sessions/853-droidloom-vold三行是每次cell启动常态-不等于主机重启.md) |
| 484 | **#854** droidloom cell 的三个判据坑：`ps comm` 15 字符截断、旧 cell init 残留 pid、`droidloomctl status` 重启后 1 s 就假绿 | [854](../../droidloom/pitfalls/sessions/854-droidloom-cell判据三坑-comm截断-旧init残留-status假绿.md) |
| 485 | **#855** 重启取证通道早就「接好了」：`elden-serial-logger` 在役，14:0x 那次主机重启的尾巴就在日志里（先核实再按旧文档重接 = 白干） | [855](sessions/855-串口取证通道早在役-先核实再按旧文档重接等于白干.md) |
| 486 | **#856** 升级物料清单漏了 recipe：`cell-spec-*.json` 不在任何发布包里，靠人手拷 ⇒ 覆盖项那条修复等于没落地 | [856](sessions/856-升级物料清单漏recipe-cell-spec不在发布包里.md) |
| 487 | **#857** `10.177.0.2:5555` 是 cell 的**内部**地址：adb 必须在设备侧跑；宿主 `adb devices` 只会看到别人的 USB 机 | [857](sessions/857-cell-地址10-177-0-2是内部地址-adb必须在设备侧跑.md) |
| 488 | **#858** 升级回滚只恢复二进制、不恢复 `cell.json` ⇒ cell 起不来（`start-limit-hit`），整机没有 Android | [858](sessions/858-升级回滚不恢复cell-json-cell起不来.md) |
| 489 | **#859** 61 转正窗口被 abrupt 主机复位打断（停 cell 后屏幕色带 → 整机复位），无 panic/shutdown | [859](sessions/859-61转正窗口被abrupt复位打断-停cell后色带-无panic.md) |
| 490 | **#860** `fborphans` 自匹配：脚本名里带 `fastboot` 就把合法上机窗口挡掉（「本机有 4 个 fastboot 进程」） | [860](sessions/860-fborphans自匹配把合法上机窗挡掉.md) |
| 491 | **#861** AT-SPI `extents` 不是屏幕坐标：非满屏 surface 上「extents→tap」会静默点到错处且 rc=0 | [861](sessions/861-AT-SPI-extents不是屏幕坐标-非满屏会静默点错.md) |
| 492 | **#862** `send-preflight --tree` 这条路其实是死的：tag 恒在 mainline 树里解析 + 外部树被真 apply 后不回滚 | [862](sessions/862-send-preflight-显式tree-tag解析与外部树不回滚.md) |
| 493 | **#863** 门禁里用固定 `/tmp` 日志路径：并发跑同一轮 gate 会互相覆盖，红绿读数不可信 | [863](sessions/863-门禁固定tmp路径并发互相覆盖.md) |
| 494 | **#864** 并行 workflow 子代理「写仓内文件」会撞 `Output path changed after it was claimed.` ⇒ status=failed 但产物其实已落盘 | [864](sessions/864-并行workflow子代理写仓内文件撞Output-path-claim.md) |
| 495 | **#865** ATL 归因正则把「别人的成功/别人打的警告」当 App 的 GL 失败：`eglGetError` 含子串 `glGetError`、GSK 自打 `gdk_gl_context_make_current() failed` | [865](sessions/865-ATL归因正则子串污染-eglGetError含glGetError与GSK自打行.md) |
| 496 | **#866** `gitlab.gnome.org` 经 IPv4 代理出口一律 **406**（Fastly varnish），换 CERNET **IPv6 直连** 即 200 | [866](sessions/866-gitlab-gnome-经IPv4代理出口406-换CERNET-IPv6直连200.md) |
| 497 | **#867** `send-preflight` 拿本仓 `build/replay-*/pristine-*` 当 `--tree` ⇒ G1 恒**假红**（那棵树 HEAD 已不是 base tag）；且 **cover letter 也会被 G5 判红**、cover 不绿则整个 preflight FAIL | [867](sessions/867-send-preflight拿pristine树当tree恒假红-cover也会被G5判红.md) |
| 498 | **#868** 手写的系列 `SEND.sh` 发完**不记账** ⇒ 频率门对「刚发出的那 7 封」是瞎的（同日第二封照样 clear） | [868](sessions/868-手写SEND-sh发完不记账-频率门对刚发的封是瞎的.md) |
| 499 | **#869** `firmware-swap-a-class.sh --rollback --yes` 会按 ledger **把所有历史行都倒回**（含半年前的 haptic 行）⇒ 超出本轮 apply 范围 | [869](sessions/869-firmware-swap-rollback按ledger倒回所有历史行-越出本轮范围.md) |
| 500 | **#870** `doctor §51` 的 S2 自检**依赖仓内 pending 台账的当前状态**：只要有一条**合法到期**的项，S2 就判红，于是 `git commit` 的 pre-commit 被卡 | [870](sessions/870-doctor51-S2自检依赖仓内due数-有合法到期项就卡pre-commit.md) |
| 501 | **#871** 文档里的 `scripts/send-mail-ustc.py` 是**旧路径**：真件在 `~/.local/bin/send-mail-ustc.py` | [871](sessions/871-文档里的scripts-send-mail-ustc-py是旧路径-真件在local-bin.md) |
| 502 | **#872** 子门脚本模式位 100644 ⇒ doctor 里从未执行却计绿（「非空输出」不等于「真跑过」） | [872](sessions/872-doctor子门模式位100644-从未执行却计绿.md) |
| 503 | **#873** 关机「只剩一个光标的空白屏、卡住」= `gnome-session-init-worker` 不响应 SIGTERM，`session-c1.scope` 要等满 90 s | [873](sessions/873-关机卡90秒光标的根因是gnome-session-init-worker不理SIGTERM.md) |
| 504 | **#874** 新的门自测在 pre-commit hook 下必挂：hook 注入 `GIT_INDEX_FILE`/`GIT_DIR` ⇒ 夹具 `git init` / `worktree add` 建不出来 | [874](sessions/874-门自测在pre-commit-hook下必挂.md) |
| 505 | **#875** 补丁草案/中间产物只落在 `/tmp/<tree>` 里 ⇒ 树一回收就永久丢失（T69 的 3 枚草案实证） | [875](sessions/875-草案只落tmp树里树回收即永久丢失.md) |
| 506 | **#876** 派单里写了**过期的件代次/目录名** ⇒ 子代理在仓库考古空转，零产物（r67 lane c 实证） | [876](sessions/876-派单写过期的件代次-子代理考古空转.md) |
| 507 | **#877** 频率门把**邮件列表地址**当个人域地址 ⇒ 一封列表投递连带封掉当天所有同域个人（r67 回 Loic 被误拦） | [877](sessions/877-频率门把邮件列表当个人域-误拦跨子系统回信.md) |
| 508 | **#878** systemd 依赖列表（`After=`）**不能经 drop-in 重置**；RAM 冷起上 `After=multi-user.target` 的服务会被 `TimeoutStartSec=240` 的传感器同步拖到 +4 min | [878](sessions/878-systemd依赖列表不能经drop-in重置-与RAM冷起饥饿.md) |
| 509 | **#879** `send-rate.py` 重复给 `--cc` 只保留**最后一个** ⇒ 频率门假绿（6 键的收件面被算成 2 键） | [879](sessions/879-send-rate重复cc只取最后一个-频率门假绿.md) |
| 510 | **#880** 门禁里 `ls -1t "$glob"` 加了引号 ⇒ glob 不展开 ⇒「产物在盘也判缺报告」（判据假红） | [880](sessions/880-门禁latest用引号包glob判据假红.md) |
| 511 | **#881** 子代理用 `nohup … device-lock.sh sleep 7100` 后台占锁 ⇒ 模型连接一失败就留下 2 小时空锁 | [881](sessions/881-子代理后台nohup占用设备锁-失败后留2小时空锁.md) |
| 512 | **#882** bluez sink 的 monitor tap 不能用于左右声道归因（ch1=混合 / ch2=零），ground truth 只有空口抓帧 | [882](sessions/882-bluez-sink-monitor不能用于左右声道归因-须空口抓帧.md) |
| 513 | **#883** 复核取数三坑：跨层引号折叠 ⇒ 假「找不到」；`grep -c` 空输入恒 0 ⇒ 假「计数 0」；状态件当版本源 | [883](sessions/883-复核取数三坑-跨层引号折叠-grep-c空输入-状态件当版本源.md) |
> 会话条目索引（逐文件）：`sessions/883-复核取数三坑-跨层引号折叠-grep-c空输入-状态件当版本源.md`（#883 的三条取数坑）
| 514 | M1-7.3 模块树补建：`ARCH=arm64` 与 vermagic `+` 双坑 + 相机栈首次跑通 | [38](sessions/38-M1-7.3模块树补建：ARCH与vermagic双坑+相机栈跑通.md) |
| 515 | 改内核 config 会改 ABI：模块不重编 ⇒ 早期 panic | [55](../../kernel/build/pitfalls/sessions/55-config改ABI-模块不重编早期panic.md) |
| 516 | `make olddefconfig` 不带 `ARCH`/`CROSS_COMPILE` 会把配置写成 x86 | [57](../../kernel/build/pitfalls/sessions/57-olddefconfig不带ARCH把配置写成x86.md) |
| 517 | `nohup` 起的设备脚本不会随监控中断而死 —— 它会继续折腾设备 | [58](sessions/58-nohup设备脚本不随终端中断而死.md) |
| 518 | 单向闩锁把「硬件故障」伪装成「不可恢复」——所有「重试无效」结论先查提前 return | [61](../../kernel/display/pitfalls/sessions/61-Q28单向闩锁把硬件故障伪装成不可恢复.md) |
| 519 | `vermagic` 只比 UTS 字符串——**同 UTS 不同 config 的模块树会静默用错 struct 偏移** | [62](../../kernel/build/pitfalls/sessions/62-vermagic只比UTS-同UTS不同config模块树静默错位.md) |
| 520 | **#65** #370** 「概率性」故障先用两树 `git diff` 枚举语义差，别急着加样本 | [65](sessions/65-概率性故障先diff两树语义差.md) |
| 521 | **#66** 裸 `adb`/`fastboot` 探测把命令发给同总线的**另一台手机**；锁 fd 还会泄进 adb 守护进程 | [66](sessions/66-裸adb探测把命令发给同总线另一台手机.md) |
| 522 | **#67** 「面板 GOOD 但看起来像黑屏」= 背光被自动亮度压到 4%；顺手一个真发现：容器相机的 `/dev/video100` bind 从来没进持久配置 | [67](sessions/67-背光4伪装黑屏与容器相机bind从未持久化.md) |
| 523 | **#68** 复位深度的证据在 **上一个内核** 里（pstore），不在本次 dmesg；顺手：`splash_region` 节点名两棵树不同、「没有 simpledrm」≠「没有交接 framebuffer」 | [68](sessions/68-pstore才是复位深度证据与splash节点名不统一.md) |
| 524 | **#86** 用户态服务跨 init 迁移的三个静默坑（#397） | [86](sessions/86-用户态服务跨init迁移三个坑.md) |
| 525 | **#87** `build-manifest.sh` 把「树里的内核」记成「打进镜像的内核」（#398） | [87](../../kernel/build/pitfalls/sessions/87-manifest内核身份取错树里的产物.md) |
| 526 | **#88** 退役 `local.d` 前必须先装新 `/init`，否则静默断 WiFi（#399） | [88](../../kernel/wifi-bt/pitfalls/sessions/88-退役local.d前先装init否则静默断WiFi.md) |
| 527 | **#89** f2fs 路线 A 手术的五个工具级坑（#400–#405） | [89](../../kernel/storage/pitfalls/sessions/89-f2fs手术五个工具级坑.md) |
| 528 | **#100** OpenRC oneshot 里同步 `sleep` 会阻塞整个 default runlevel；WCD939X 冷起 5k 行错误读吃掉 20 s | [100](../../kernel/audio/pitfalls/sessions/100-oneshot-sleep阻塞default-runlevel-与codec读风暴.md) |
| 529 | **#109** lore.kernel.org 的 Anubis 挑战：别把「查不到」当成「没投递」 | [109](sessions/109-lore-Anubis挑战与投递复核.md) |
| 530 | **#110** 原厂 `.ko` 未 strip ⇒ 寄存器表可直接从 `.data` 取出对账 | [110](sessions/110-原厂ko取寄存器图.md) |
| 531 | **#118** #455 换根（Alpine→Debian）后用户态门禁 FAIL=3 全是假阳性：门禁缺「根画像」与「overlay 真值」 | [118](../../kernel/dts/pitfalls/sessions/118-换根后用户态门禁假FAIL-没有根画像与overlay真值.md) |
| 532 | **#119** #456 两个「取证方法」坑：`dpms` sysfs 是只读 + ftrace 分组不能按时间间隔切 | [119](../../kernel/display/pitfalls/sessions/119-取证方法两坑-dpms只读与ftrace分组.md) |
| 533 | **#120** #457 按 Message-ID 取 lore raw 的三个具体坑（投递逐字节复核） | [120](sessions/120-lore-raw复核三坑-尖括号与cover空补丁.md) |
| 534 | **#121** #458 「上游无描述」不能只查 `dsi.xml`：生成头 `generated/*.xml.h` 里其实有名字 | [121](sessions/121-判上游无描述要查生成头xml-h.md) |
| 535 | **#122** #459 容器相机的四个「静默」坑：bind 占位文件 / session start 身份 / `waydroid shell` 参数 / 守卫写死 uid | [122](sessions/122-容器相机四个静默坑.md) |
| 536 | **#157** UEFI：载荷执行的三层判据 + 两条通道在本机的真实边界 | [157](../../uefi/pitfalls/sessions/157-UEFI载荷执行三层判据与两条通道边界.md) |
| 537 | **#161** UEFI：载荷只拷了 1 MiB —— 拷贝长度取自被 repack 改写的头字段（主机侧定案，零上机） | [161](sessions/161-bootshim-拷贝长度取自被改写头字段.md) |
| 538 | **#186** GRUB/EFI 造件三坑：x86 发行版没有 arm64 模块、`strings` 验不了含中文的嵌入 cfg、判据通道自己没验证 | [186](../../uefi/pitfalls/sessions/186-GRUB造件三坑与判据通道自验.md) |
| 539 | **#188** 路线 B 首试「判不出来」：RELEASE 剥 DEBUG + 菜单歧义 + GRUB 超时不推进 | [188](sessions/188-路线B首试判不出来与早退漏填Pname.md) |
| 540 | **#189** 路线 B（ESP-first）打通路上踩到的三个坑：`BootIntoFastboot` 写死、`extra_cmdline` 不生效、面板不是证据通道 | [189](sessions/189-ESPfirst打通的三个坑.md) |
| 541 | **#194** `dtbo_a` 是「a 槽卡 logo」的真根因（flashed 形态三年全败的真正解释） | [194](../../kernel/dts/pitfalls/sessions/194-dtbo_a是a槽卡logo的真根因.md) |
| 542 | **#195** GRUB 起来了、内核也被 PE 装载了，但 EFI-stub 交接在本平台死掉（且一点日志都没有） | [195](../../uefi/pitfalls/sessions/195-GRUB起来了但EFI-stub交接死在本平台.md) |
| 543 | **#290** 本机 ABL 不支持 `fastboot fetch`（写死结论，别再抄 help） | [290](sessions/39-能力靠实测不靠help：fastboot无fetch与同类记错.md) |
| 544 | **#291** 「客户端有子命令」≠「设备支持」：判断顺序要反过来 | [291](sessions/39-能力靠实测不靠help：fastboot无fetch与同类记错.md) |
| 545 | **#292** 文档指向「已归档/已删除」的脚本：26 处悬空指针 | [292](sessions/39-能力靠实测不靠help：fastboot无fetch与同类记错.md) |
| 546 | **#293** `lsmod` 为空 ⇒ DP 控制器永久 `-EPROBE_DEFER` ⇒ DPU 组件集不齐 ⇒ 无 `card0` | [293](../../kernel/display/pitfalls/sessions/40-RAM起新内核不部署模块树就没有DRM.md) |
| 547 | **#294** `/sys/class/drm/card0-DSI-1/dpms` 是**只读**的（`-r--r--r--`），root 也写不进 | [294](../../kernel/display/pitfalls/sessions/41-设备侧熄屏自动化：dpms只读与坏发会话崩溃.md) |
| 548 | **#295** Q28 坏发 boot 上的 `phoc` 会 crash-loop，约 3 分钟后才稳定 | [295](../../kernel/display/pitfalls/sessions/41-设备侧熄屏自动化：dpms只读与坏发会话崩溃.md) |
| 549 | **#296** libcamera 软 ISP **没有 sensor helper** ⇒ 把 V4L2 增益码当真实增益（AE 直接废掉） | [296](sessions/42-相机AE三坑：helper缺失-黑电平-tuning.md) |
| 550 | **#297** 软 ISP 的**黑电平**只来自 helper 或 tuning 文件，默认 0 ⇒ pedestal 被当环境光 | [297](sessions/42-相机AE三坑：helper缺失-黑电平-tuning.md) |
| 551 | **#298** 设备（Alpine）有 `wlan0` IP 但**没有外网** ⇒ 就地装构建依赖这条路走不通 | [298](sessions/42-相机AE三坑：helper缺失-黑电平-tuning.md) |
| 552 | **#299** 设备冷起时钟 = **1970** ⇒ 所有 HTTPS 立刻失败，容易被读成「没网/镜像坏」 | [299](sessions/43-相机AE正解交叉编译与设备时钟.md) |
| 553 | **#300** 交叉编 libcamera IPA 的三个硬点 | [300](sessions/43-相机AE正解交叉编译与设备时钟.md) |
| 554 | **#301** 「设备失联」先看 USB 里它是什么形态，别先怀疑网卡/Q28 | [301](sessions/43-相机AE正解交叉编译与设备时钟.md) |
| 555 | **#302** 平板不做重编译（过热） | [302](sessions/43-相机AE正解交叉编译与设备时钟.md) |
| 556 | **#303** 软 ISP 的 AE 收敛慢是设计（统计每 4 帧一次），别当故障 | [303](sessions/43-相机AE正解交叉编译与设备时钟.md) |
| 557 | **#304** 相机 A/B 实验必须控「场景」和「起点」 | [304](sessions/43-相机AE正解交叉编译与设备时钟.md) |
| 558 | **#305** libcamera-devel 是 **members-only**：不订阅直接投 = 被 hold | [305](sessions/43-相机AE正解交叉编译与设备时钟.md) |
| 559 | **#306** vendor.img 是「100% 满」的：`debugfs write` 直接 `Could not allocate inode` | [306](../../kernel/camera/pitfalls/sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 560 | **#307** 上游 external camera HAL 只有 32 位；Waydroid 通用镜像里没有任何 camera HAL | [307](../../kernel/camera/pitfalls/sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 561 | **#308** Debian 的 `aidl` 不接受 `@VintfStability`；NDK 编译要用 AOSP prebuilt | [308](../../kernel/camera/pitfalls/sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 562 | **#309** NDK libc++ ≠ 平台 libc++：provider 注册成功后**首笔 binder 事务**就 SIGSEGV | [309](../../kernel/camera/pitfalls/sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 563 | **#310** `cannot find suitable cropping type` 是两个坑叠加：格式枚举回退 + 四cc 白名单 | [310](../../kernel/camera/pitfalls/sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 564 | **#311** Waydroid 1.6.2（openrc）容器启动的两个死点 | [311](../../kernel/camera/pitfalls/sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 565 | **#312** 设备侧长命令必须带 `timeout`；Q28 坏发要用「有界重启」而不是人手连按 | [312](../../kernel/camera/pitfalls/sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 566 | **#313** 换机后 `avbtool.py` + `bootslot-b/avb.key` 丢失：重建 key ⇒ 公钥 sha1 变 ⇒ vbmeta_b 必须同步重签 | [313](../../kernel/camera/pitfalls/sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 567 | **#314** VINTF manifest 的三个「ill-formed」陷阱（错一个 → 整份 vendor manifest 作废） | [314](../../kernel/camera/pitfalls/sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 568 | **#315** A/B 结论会翻转：平台自产二进制也崩 ⇒ 先验证「环境」再怀疑自编件 | [315](../../kernel/camera/pitfalls/sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 569 | **#316** 先写「最小客户端冒烟」再怀疑业务代码（3 行程序省掉一天） | [316](../../kernel/camera/pitfalls/sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 570 | **#317** Waydroid 容器 vk127 上「64-bit HIDL 服务集体崩」的已知边界 | [317](../../kernel/camera/pitfalls/sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 571 | **#318** 冷起无桌面：`greetd` 崩了，而面板/DRM 是好的（别去查 Q28） | [318](sessions/45-冷起无桌面与相机成像验收.md) |
| 572 | **#319** 相机：`出流成功`（驱动级）≠ `成像正确`（画面级）——判据要分开写 | [319](sessions/45-冷起无桌面与相机成像验收.md) |
| 573 | **#320** libcamera `simple` + `SoftwareIsp`：只有第 0 帧被写进输出缓冲 | [320](sessions/45-冷起无桌面与相机成像验收.md) |
| 574 | **#321** 排查「ISP 只写第 0 帧」时，先用最小 EGL 程序排掉 Mesa/一致性 —— 三条假设的实测结论 | [321](sessions/45-冷起无桌面与相机成像验收.md) |
| 575 | **#322** libcamera：**启用 libcrypto 的构建 ⇒ 软 ISP 后续帧全黑**；不带 libcrypto（IPA 隔离）⇒ 正常 | [322](sessions/45-冷起无桌面与相机成像验收.md) |
| 576 | **#323** `exposureTarget` 有不可达下限 | [323](sessions/46-相机黑帧真根因AGC-target与主机交叉编译.md) |
| 577 | **#324** 推翻 #322 的方法论教训 | [324](sessions/46-相机黑帧真根因AGC-target与主机交叉编译.md) |
| 578 | **#325** 增益步长必须 ≥ 1 个增益码（"后摄永远黑"的第二因） | [325](sessions/46-相机黑帧真根因AGC-target与主机交叉编译.md) |
| 579 | **#326** helper 增益语义必须与所用驱动一致 | [326](sessions/46-相机黑帧真根因AGC-target与主机交叉编译.md) |
| 580 | **#327** （最贵的一条）装完必验 helper 真的编进去了 | [327](sessions/46-相机黑帧真根因AGC-target与主机交叉编译.md) |
| 581 | **#328** `cam -cN` 与 `cam --list` 编号不一致 | [328](sessions/46-相机黑帧真根因AGC-target与主机交叉编译.md) |
| 582 | **#329** 设备 `/tmp` 是 7.3 G tmpfs | [329](sessions/46-相机黑帧真根因AGC-target与主机交叉编译.md) |
| 583 | **#330** 主机交叉编译 aarch64-musl（Alpine）三件套 | [330](sessions/46-相机黑帧真根因AGC-target与主机交叉编译.md) |
| 584 | **#331** `fastboot boot` 在本机不生效 | [331](sessions/47-刷机取证与相机App-portal根因.md) |
| 585 | **#332** UTS 必须与在机模块目录逐字一致 | [332](sessions/47-刷机取证与相机App-portal根因.md) |
| 586 | **#333** `olddefconfig` 会偷偷加符号 | [333](sessions/47-刷机取证与相机App-portal根因.md) |
| 587 | **#334** 改 `.config` 的两个致命操作 | [334](sessions/47-刷机取证与相机App-portal根因.md) |
| 588 | **#335** 「相机 App 没画面」先查 portal，别查驱动 | [335](sessions/47-刷机取证与相机App-portal根因.md) |
| 589 | **#336** `CONFIG_SUSPEND=y` 在这棵树上启动即死（未定点） | [336](sessions/47-刷机取证与相机App-portal根因.md) |
| 590 | **#340** 0 字节的 `/etc` 配置文件 ⇒ 设备零信任锚（HTTPS 全废） | [340](sessions/49-设备网络HTTPS全废与PMTU黑洞.md) |
| 591 | **#341** 手机热点 PMTU 黑洞 + TLS 后量子 ClientHello 超 MTU ⇒ git 随机失败 | [341](sessions/49-设备网络HTTPS全废与PMTU黑洞.md) |
| 592 | **#342** 修完不等于修好——冷启动验证是必须的 | [342](sessions/49-设备网络HTTPS全废与PMTU黑洞.md) |
| 593 | **#344** 「`BHwBinder::transact` 崩在 `pc=0xffffffffffffffe0`」= 容器 `IBinder` 比 AOSP 多一个虚函数 | [344](../../kernel/camera/pitfalls/sessions/51-容器camera-provider真根因-vtable错位与符号抢占.md) |
| 594 | **#345** 我们导出的 libc++/libhidl 模板实例会**抢占**平台同名 WEAK 符号 ⇒ 数据结构错配 | [345](../../kernel/camera/pitfalls/sessions/51-容器camera-provider真根因-vtable错位与符号抢占.md) |
| 595 | **#346** 不要自己生成 `android.hidl.manager.*` 的 Bn/Bp —— 平台已有，会盖掉 | [346](../../kernel/camera/pitfalls/sessions/51-容器camera-provider真根因-vtable错位与符号抢占.md) |
| 596 | **#347** clang-14 在 `-O2` 下编某些 hidl-gen 生成文件会 ICE（exit 139） | [347](../../kernel/camera/pitfalls/sessions/51-容器camera-provider真根因-vtable错位与符号抢占.md) |
| 597 | **#348** 容器里跑自编探针的三条限制（别浪费时间） | [348](../../kernel/camera/pitfalls/sessions/51-容器camera-provider真根因-vtable错位与符号抢占.md) |
| 598 | **#349** Q24 口径更正：「相机模块在位 ⇒ 熄屏必掉电」不是绝对的 | [349](../../kernel/camera/pitfalls/sessions/51-容器camera-provider真根因-vtable错位与符号抢占.md) |
| 599 | **#350** 64 位下 `kDevicePrefixLen = sizeof(kDevicePath) + kPrefixLen + 1` ⇒ 设备号恒为 0（★「0 devices」的最后一跳） | [350](../../kernel/camera/pitfalls/sessions/51-容器camera-provider真根因-vtable错位与符号抢占.md) |
| 600 | **#351** 容器的 camera 相关排查手感（省时间） | [351](../../kernel/camera/pitfalls/sessions/51-容器camera-provider真根因-vtable错位与符号抢占.md) |
| 601 | **#352** Linux 相机「couldn't play camera stream」= 容器 loopback 生产者独占了 CSI/CSID 链路 | [352](../../kernel/camera/pitfalls/sessions/51-容器camera-provider真根因-vtable错位与符号抢占.md) |
| 602 | **#353** 容器「图形界面拉不起 / 进程起不来」= session 挂到了 headless 的空合成器上 | [353](../../kernel/camera/pitfalls/sessions/51-容器camera-provider真根因-vtable错位与符号抢占.md) |
| 603 | **#354** 连通态「候选榜只剩已连接那一个」= NM 自己不复扫 + bgscan 86400 s | [354](../../kernel/wifi-bt/pitfalls/sessions/52-WiFi候选榜塌成1项-连通态NM不复扫.md) |
| 604 | **#355** 别去改连接的 `802-11-wireless.bgscan` —— 1.52 里它不被读取 | [355](../../kernel/wifi-bt/pitfalls/sessions/52-WiFi候选榜塌成1项-连通态NM不复扫.md) |
| 605 | **#356** 静置观察「有没有周期扫描」必须排除 UI/SSH 客户端干扰 | [356](../../kernel/wifi-bt/pitfalls/sessions/52-WiFi候选榜塌成1项-连通态NM不复扫.md) |
| 606 | **#357** OpenRC `supervise-daemon` 的 pidfile 记的是**它自己**，不是子进程 | [357](../../kernel/wifi-bt/pitfalls/sessions/52-WiFi候选榜塌成1项-连通态NM不复扫.md) |
| 607 | **#358** 给 phosh 新增「自动旋转」快捷磁贴 = 重复实现，核心早已内置 | [358](../../phosh/pitfalls/sessions/53-用户态先查内置能力-phosh旋转磁贴重复造轮子.md) |
| 608 | **#373** 容器相机 0 devices = bind 没进持久配置；`cam-loopback.sh` 的互斥检查 100% 假阳性 | [373](sessions/67-背光4伪装黑屏与容器相机bind从未持久化.md) |
| 609 | **#375** 两个小陷阱：DT 节点名两棵树不同；「无 simpledrm」被当成「无交接 FB」 | [375](sessions/68-pstore才是复位深度证据与splash节点名不统一.md) |
| 610 | **#376** 采集脚本的「就绪门」必须**每发重过**，不能只在开头过一次 | [376](sessions/68-pstore才是复位深度证据与splash节点名不统一.md) |
| 611 | **#377** ramoops 在 POR 后不清零 ⇒ 新旧文本按行交错把关键行「写坏」；判据要抗噪 + 防残留 | [377](sessions/68-pstore才是复位深度证据与splash节点名不统一.md) |
| 612 | **#401** 「两股 tar 流 sha 相等」是**错判据**，`tar --compare` 才是 | [401](../../kernel/storage/pitfalls/sessions/89-f2fs手术五个工具级坑.md) |
| 613 | **#402** 内核拒绝 `-o ro` 挂一个"上次 rw 挂过/留痕"的 ext4（`would change RO state`），随后整盘 `dd` EBUSY | [402](../../kernel/storage/pitfalls/sessions/89-f2fs手术五个工具级坑.md) |
| 614 | **#403** busybox `dd` 不认 `oflag=direct`，ramdisk 里也没有 `/dev/stdin` | [403](../../kernel/storage/pitfalls/sessions/89-f2fs手术五个工具级坑.md) |
| 615 | **#404** 设备侧没有 `python3` ⇒ 用 `python3 -c` 算 dd 偏移会静默产出 **0 字节** dump | [404](../../kernel/storage/pitfalls/sessions/89-f2fs手术五个工具级坑.md) |
| 616 | **#405** USB NCM 重枚举后主机侧静态 IP 不会自己回来（每次 reboot 都要补） | [405](../../kernel/storage/pitfalls/sessions/89-f2fs手术五个工具级坑.md) |
| 617 | **#411** `dpkg-deb -c \| grep -q` 在 `set -o pipefail` 下会把「文件在」判成「缺失」 | [411](sessions/94-迁移门禁三坑-闭包status与SIGPIPE与空目录.md) |
| 618 | **#412** `rsync --files-from` 不传空目录 → 「目录存在」的门禁假红，且布局会缺一层 | [412](sessions/94-迁移门禁三坑-闭包status与SIGPIPE与空目录.md) |
| 619 | **#415** 串口 console 是「后起」的：gadget 起来之前的 printk 全丢 | [415](sessions/96-卡死取证三反直觉-pmsg不落地与console后起与proc搬走.md) |
| 620 | **#416** `mount --move /proc` 之后，脚本自己就看不见 `/proc` 了（连带时间戳变空） | [416](sessions/96-卡死取证三反直觉-pmsg不落地与console后起与proc搬走.md) |
| 621 | **#424** systemd 单元引用 `ExecStartPre=/usr/local/libexec/elden/<svc>.pre`，但**没人安装那个文件 | [424](sessions/102-Debian根到桌面的三个静默失败.md) |
| 622 | **#425** 同一个服务在两个发行版里「名字不同」，写死就必挂 | [425](sessions/102-Debian根到桌面的三个静默失败.md) |
| 623 | **#427** debootstrap 出来的根**没有任何发行版之外的用户** ⇒ greetd appliance 模式直接死循环 | [427](sessions/102-Debian根到桌面的三个静默失败.md) |
| 624 | **#428** 在循环外只探测一次接口名 ⇒ ath12k 异步绑定必然探测失败 | [428](sessions/102-Debian根到桌面的三个静默失败.md) |
| 625 | **#430** `udhcpd` 在 Debian 的 busybox 里**有 applet、没有符号链接 | [430](../../kernel/usb/pitfalls/sessions/103-电量显示与usb0地址两条链.md) |
| 626 | **#432** systemd `ExecStart` 里 `${VAR}` **不分词**（`$VAR` 才分） | [432](../../waydroid/pitfalls/sessions/104-musl件在glibc根上-systemd变量不分词-waydroid网络.md) |
| 627 | **#433** `ssccli` 在 `libssc-bin`，不在 `libssc2` | [433](../../waydroid/pitfalls/sessions/104-musl件在glibc根上-systemd变量不分词-waydroid网络.md) |
| 628 | **#434** Waydroid 起不来的三个"不是配置"的真相：`-P`、会话握手、网桥 | [434](../../waydroid/pitfalls/sessions/104-musl件在glibc根上-systemd变量不分词-waydroid网络.md) |
| 629 | **#435** `XDG_RUNTIME_DIR` 跨发行版不同：Alpine `/run/phosh` vs Debian `/run/user/<uid>` | [435](../../waydroid/pitfalls/sessions/104-musl件在glibc根上-systemd变量不分词-waydroid网络.md) |
| 630 | **#437** delay 也没用 ⇒ 启动脚本必须自己等 socket | [437](sessions/105-gnome-session跳过autostart条目-脚本必须等wayland-socket.md) |
| 631 | **#439** 源格式必须 NV12；`exclusive_caps` 必须 1 | [439](../../kernel/camera/pitfalls/sessions/106-容器相机外部HAL的JPEG与REQBUFS三道门.md) |
| 632 | **#440** `VIDIOC_REQBUFS expected 4 buffers, got 3 instead` —— 只能在**写端**解决 | [440](../../kernel/camera/pitfalls/sessions/106-容器相机外部HAL的JPEG与REQBUFS三道门.md) |
| 633 | **#441** App 级停帧：框架侧一切正常，App 自己的分析器停了 | [441](../../kernel/camera/pitfalls/sessions/106-容器相机外部HAL的JPEG与REQBUFS三道门.md) |
| 634 | **#443** SSC 存在且可用；卡点在 iio-sensor-proxy 的**传感器发现 | [443](../../kernel/sensors/pitfalls/sessions/107-G1-34-SSC已注册但accel发现不到-缺qrtr-tools.md) |
| 635 | **#538** `dpkg-query -f '${Status}'` 判「装没装」不能用 `*installed` 通配——`unknown ok not-installed` 也会命中 | [538](sessions/05-设备上装包环境.md) |
| 636 | **#539** `debootstrap minbase` + `--no-install-recommends` 建出来的根「能起桌面，但没法当日常系统用」 | [539](sessions/05-设备上装包环境.md) |
| 637 | **#540** Debian 的 fcitx5 没有用户级自启单元；`/etc/systemd/user` + `graphical-session.target.wants` 才是「构建侧和现场同一路径」 | [540](sessions/05-设备上装包环境.md) |
| 638 | **#541** 合成按键（`wtype`）不触发 IM 组词 ≠ 触摸 OSK 的路径也坏 | [541](sessions/05-设备上装包环境.md) |
| 639 | **#542** （2026-11-07 补）：卡死实锤 + 兜底看门狗落进 `eldroid-bootctl` | [542](sessions/173-reboot-bootloader卡死Linux与ABL写槽位retry.md) |
| 640 | **#557** 「判据通道自己没验证」又一次：GRUB 真把内核起来了，只是串口没输出 | [557](../../uefi/pitfalls/sessions/186-GRUB造件三坑与判据通道自验.md) |
| 641 | **#559** 实验件没有**面板可见**的自证标记时，一次上机的屏照可以同时兼容「成功路径没跑」和「跑了自己死」⇒ 整轮白烧 | [559](sessions/188-路线B首试判不出来与早退漏填Pname.md) |
| 642 | **#629** ★ vermagic 末尾多一个 **`+`** ⇒ `depmod` 全绿、但**上机 `insmod` 必被拒 | [629](sessions/38-M1-7.3模块树补建：ARCH与vermagic双坑+相机栈跑通.md) |
| 643 | **#630** 相机栈首次在 M1-7.3 上跑通；出流失败可**单变量定位到 VFE/RDI 实例 | [630](sessions/38-M1-7.3模块树补建：ARCH与vermagic双坑+相机栈跑通.md) |
| 644 | **#631** ★ `cam-mode.sh off` 会在**卸载失败时反而把熄屏打开** ⇒ 亲手激活 Q24 掉电条件 | [631](sessions/38-M1-7.3模块树补建：ARCH与vermagic双坑+相机栈跑通.md) |
| 645 | **#632** ★★ 「死前最后看到的日志」被当成死因：`mxc.lvl → 0` 其实是**常规关轨 | [632](sessions/38-M1-7.3模块树补建：ARCH与vermagic双坑+相机栈跑通.md) |
| 646 | **#633** ★ `sync_state` 类门控是**一次性、只在开机窗口生效**的 —— 运行期 `modprobe` 测它会得到假否证 | [633](sessions/38-M1-7.3模块树补建：ARCH与vermagic双坑+相机栈跑通.md) |
| 647 | **#634** ★★ `reboot` 在本机当前状态**会挂起** ⇒ `sleep-sweep.sh` 的 "ALIVE" 是**假阳性 | [634](sessions/38-M1-7.3模块树补建：ARCH与vermagic双坑+相机栈跑通.md) |
| 648 | **#635** ★★ `PITFALLS #212`「配对 + 熄屏 = 最小触发」在本台架**12 发全存活**、不可复现 | [635](sessions/38-M1-7.3模块树补建：ARCH与vermagic双坑+相机栈跑通.md) |
| 649 | **#636** 启动形态对比（ESP/路线 B vs `boot_b`）与「到底有没有在充电」的判据 | [636](sessions/192-启动形态对比与充电净电流判据.md) |
| 650 | **#639** 日常线一直缺 ADSP `qcom,non-secure-domain`：`/dev/fastrpc-adsp` 不出现、传感器假死，而 vk185 那次是好的 | [639](../../kernel/sensors/pitfalls/sessions/284-fastboot切换ssh半开与ADSP回归与config快照漂移.md) |
| 651 | **#640** 「config 快照」与镜像不同源 + ABI 门默认参考停在 10-18 旧件 ⇒ 门禁要么必红、要么自己比自己 | [640](../../kernel/sensors/pitfalls/sessions/284-fastboot切换ssh半开与ADSP回归与config快照漂移.md) |
| 652 | **#641** `build/` 被 gitignore ⇒ 「在机内核的源侧状态」根本不在 git 里，树一丢就重做 | [641](../../kernel/sensors/pitfalls/sessions/284-fastboot切换ssh半开与ADSP回归与config快照漂移.md) |
| 653 | **#642** `patches/current-tree` 指到了「验证树」而不是「在机内核那棵树」（静默编错树，2 个月无人发现） | [642](../../kernel/sensors/pitfalls/sessions/284-fastboot切换ssh半开与ADSP回归与config快照漂移.md) |
| 654 | **#643** 「候选词又没了」的真凶是**我们自己的基线脚本**：`daily-baseline.sh` 把 `Items/0=keyboard-us` 写回去 | [643](../../kernel/sensors/pitfalls/sessions/284-fastboot切换ssh半开与ADSP回归与config快照漂移.md) |
| 655 | **#644** 「点空白处键盘收不起来」不是时延参数问题：**Firefox 根本不给 blur 信号**，桥只能靠空闲超时收 | [644](../../kernel/sensors/pitfalls/sessions/284-fastboot切换ssh半开与ADSP回归与config快照漂移.md) |
| 656 | **#645** 候选窗一直没有：`CurrentUI=kimpanel` 时**面板（focusd）就是唯一该画候选的人**，而它只桥 OSK | [645](../../kernel/sensors/pitfalls/sessions/284-fastboot切换ssh半开与ADSP回归与config快照漂移.md) |
| 657 | **#646** 候选浮条 v1 上机失败：**layer-surface 一 map，焦点/输入上下文被打断**，页面被顶掉再回来、组字缓冲被直接提交 | [646](../../kernel/sensors/pitfalls/sessions/284-fastboot切换ssh半开与ADSP回归与config快照漂移.md) |
| 658 | **#648** 上游有「正统系列」时，先逐条对账再决定收发；没有对照表不发提问 | [648](sessions/109-lore-Anubis挑战与投递复核.md) |
| 659 | **#682** phosh 会话必需 `sm.puri.OSK0`（Debian 包 `phosh-osk-stub`） | [682](sessions/317-minbase根到桌面五个静默失败.md) |
| 660 | **#683** trixie 自带 Mesa 25.0.7 的 freedreno 不认 Adreno 830 | [683](sessions/317-minbase根到桌面五个静默失败.md) |
| 661 | **#684** RTC 只读 + 冷起给「镜像构建日」 | [684](sessions/317-minbase根到桌面五个静默失败.md) |
| 662 | **#685** usb0 只有地址、没有默认网关（主机侧地址还会随 gadget 重建消失） | [685](sessions/317-minbase根到桌面五个静默失败.md) |
| 663 | **#808** 退信根因不在列表侧，而在 Cc 里抄来的「下游 MAINTAINERS 死地址」：`wangweidong.a@awinic.com` 三版共 9 封退信 | [808](sessions/28-上游邮件通道.md) |
| 664 | **#884** 门禁判据写成「子串出现即绿」必被自己的自检输出骗过；`-f` 也骗得过 0 字节产物 | [884](sessions/884-门禁判据子串可满足-假绿.md) |
| 665 | **#885** 自检脚本（selftest）对环境变量敏感：继承 `GIT_DIR` 会把临时夹具仓指回外层仓，pre-commit 上必假红 | [885](sessions/885-selftest对环境变量敏感-GIT_DIR污染临时仓.md) |
| 666 | **#886** 门禁的「阳性对照」拿真实收件域当夹具 ⇒ 真台账一用满，对照被误拦成假红（判据自毁） | [886](sessions/886-门禁阳性对照用真实域当夹具-被判据自毁成假红.md) |
| 667 | **#887** UX 抽检判据三坑：`/sys/bus/iio/devices` 不是本机传感器面；`kbd` handler ≠ 外接键鼠；logind 的 `HandlePowerKey` 被会话抑制锁覆盖 | [887](../../kernel/sensors/pitfalls/sessions/887-UX抽检判据三坑-IIO-sysfs不是传感器面-kbd handler不等于外接键鼠-logind值被抑制锁覆盖.md) |
| 668 | **#888** 非交互会话里 `keyring.get_password()` 会无限阻塞 ⇒ 发信脚本静默空转（0 输出 / 0 字节 log / 邮件没发） | [888](sessions/888-非交互会话里-keyring-get_password-无限阻塞-发信静默空转.md) |
| 669 | **#889** greetd 重拉会话时 `gnome-session-init-worker` 撞 systemd `TransactionIsDestructive` ⇒ SIGABRT ⇒ 无限重启循环 | [889](../../phosh/pitfalls/sessions/889-greetd重拉会话撞gnome-session-init-worker-TransactionIsDestructive-无限重启.md) |
| 670 | **#890** 双引号串里的反引号会被当命令执行 —— 提示文案/DOC 例句写进脚本就炸（本轮 `round-close.sh` 自伤） | [890](sessions/890-双引号里的反引号在命令替换中被当命令执行-工具自伤.md) |
| 671 | **#891** 两个会话同时写同一棵临时内核树：lane 的 rebase 会改写另一方刚建的提交，两边还会各导出一份补丁目录 | [891](sessions/891-两个会话同时写同一棵临时内核树-rebase改写他人提交与双份产物.md) |
| 672 | **#892** phosh 的 Screenshot D-Bus 方法**拒绝覆盖已存在文件**：只看返回假的 `false` 不看文件，读数全是上一轮的旧图 | [892](../../phosh/pitfalls/sessions/892-phosh-Screenshot-DBuss拒绝覆盖已存在文件-读数全是旧图.md) |
| 673 | **#893** 设备侧触摸注入「静默空转」两连坑：root 建的 fifo 会话用户写不进 + phoc 抱着已销毁的 event inode | [893](../../phosh/pitfalls/sessions/893-设备侧触摸注入静默空转-fifo权限与phoc死inode.md) |
| 674 | **#894** OSK 实验的两个「看起来该成立、实际不成立」的前提：Escape 不隐藏 OSK；greetd 重启后停在 greeter 锁屏 | [894](../../phosh/pitfalls/sessions/894-OSK实验的两个假前提-Escape不隐藏OSK与greetd重启停在greeter锁屏.md) |
| 675 | **#895** 触摸注入坐标漏了 Transform 270 的 x 轴镜像 ⇒「Firefox 不响应触摸」是假象 | [895](sessions/895-触摸注入坐标漏镜像-Firefox不响应触摸是假象.md) |
| 676 | **#896** `LOCALVERSION=` 与 `.config` 里的 `CONFIG_LOCALVERSION` **叠加**，UTS 变成 `…-suspend-debug-vk189-suspend-g…`；而 `deploy-modules.sh` 用 `make kernelrelease` 推导 UTS（不含该 env）⇒ 模块装进另一个目录 | [896](../../kernel/build/pitfalls/sessions/896-LOCALVERSION与CONFIG_LOCALVERSION叠加-UTS双写且模块目录错位.md) |
| 677 | **#897** `build-boot.sh` 找不到 rootfs cpio 时**静默回退** 1 MB busybox initramfs（不含固件）⇒ 上机看到"无声卡/无传感器"，会误判成内核回归 | [897](sessions/897-build-boot回退slim-initramfs不含固件-上机看到无声卡是假阴性.md) |
| 678 | **#898** `flash-b.sh --reboot` 先重启、后拍启动指纹 ⇒ `wait_reboot` 的换代判据恒假，白等满 180 s（现象 = 「reboot 已成功，命令还在跑」） | [898](sessions/898-flash-b先重启后拍指纹-换代判据恒假白等180s.md) |
| 679 | **#899** 在外树 worktree 里裸跑 `make … qcom/<board>.dtb` ⇒ 触发 oldconfig 交互，`.config` 被写坏（`# CONFIG_ARCH_QCOM is not set`） | [899](../../kernel/build/pitfalls/sessions/899-裸make触发oldconfig写坏外树.config-ARCH_QCOM丢失.md) |
| 680 | **#900** 上游 7.4 把 GPU 的 zap `firmware-name` 从 SoC dtsi 挪到**板级** ⇒ 板 DTS 没跟就 `gpu hw init failed: -2` + GMU OOB 死循环（看起来像 GMU 地址/基座问题） | [900](../../kernel/display/pitfalls/sessions/900-上游7.4把zap固件名挪到板级-没跟就GPU-hw-init-ENOENT加GMU-OOB超时.md) |
| 681 | **#901** `out/mail-*/ping-*.txt` 草稿不能直接喂 `send-mail-ustc.py`（首个空行在元数据块里） | [901](sessions/901-ping草稿不能直接喂发信脚本-首空行在元数据块里.md) |
| 682 | **#902** `send-rate.py --check --date D` 不移动节奏层（7 天窗 / 48h 间隔）⇒ 未来日判定会假绿或假红 | [902](sessions/902-send-rate-date不移动节奏层-未来日判定假绿假红.md) |
| 683 | **#903** worktree 里躺着未部署的补丁时 `ninja` 增量重编会把它编进件（schema 缺键 ⇒ OSK 起不来） | [903](../../phosh/pitfalls/sessions/903-worktree带未部署补丁-ninja增量把特性编进件-schema缺键OSK起不来.md) |
| 684 | **#904** phoc「物理键盘」检测补丁把会话打死：wlroots `device_from_keyboard` 断言 + greetd `start-limit-hit` 双重锁死 | [904](../../phosh/pitfalls/sessions/904-phoc物理键盘检测补丁打死会话-wlroots断言加greetd限流.md) |
| 685 | **#905** `send-preflight.sh` 的 G8 频门不透传 `--date`：明天的件今天跑必红 | [905](sessions/905-preflight-G8不透传date-明天的件今天跑必红.md) |
| 686 | **#906** 把上游 docked 的「整语义包」当 bug 修 + 把 TODO 的判据方向读反 + 手势补丁不分输入类型 | [906](sessions/906-上游docked语义包被当bug-TODO方向读反-手势补丁对触摸也生效.md) |
| 687 | **#907** `send-rate.py` 的「答复 3 封/天」上限是死代码：拦截值算出来了却没并进判定，且拒发分支缺 return | [907](sessions/907-send-rate答复上限是死代码-拦截值没并进判定且拒发分支缺return.md) |
| 688 | **#908** 「台账阶段 = 合入✅」不等于「这个系列没有待投内容」：板文件已进树，但功能节点仍是 disabled | [908](sessions/908-台账合入不等于系列无待投内容-板文件进树但功能节点仍disabled.md) |
| 689 | **#909** 整机硬挂 ≈26 s 后由 Linux 之外强制复位：APSS 侧**注定零痕迹**，别拿「串口没 panic」当结论 | [909](sessions/909-整机硬挂26s后由Linux之外强制复位-APSS零痕迹与两处观测缺口.md) |
| 690 | **#910** 把 ping 在 CALENDAR 标 `CANCELLED` 之后，`gate.sh` 的 D5 反而假红 | [910](sessions/910-ping标CANCELLED后D5反而假红-真源缺失回落到草稿旧日期.md) |
| 691 | **#911** `apply-kernel-fragment.sh` 在外树（`K=` 非默认）上返回 0，但 `.config` 已被改成 **x86**；它自己的「逐条核对」只查片段里的符号 ⇒ 假绿 | [911](../../kernel/build/pitfalls/sessions/911-apply-kernel-fragment在外树产出x86配置-自检只查片段符号.md) |
| 692 | **#912** 同一个镜像名出现在两个归档目录 ⇒ `vk-identity.py` 扫描出重复行，身份表恒「过期」且报「表独有 0 / 扫描独有 0」 | [912](../../kernel/build/pitfalls/sessions/912-vk-identity扫描重复行导致身份表恒过期-差异计数全0.md) |
| 693 | **#913** droidloom 升级在 `apply:install` 中途设备复位 ⇒ 7 个 `/usr/bin/droidloom*` 留成 0 字节；旧回滚只备 3 件 ⇒ 「回滚成功」但 cell 仍起不来 | [913](../../droidloom/pitfalls/sessions/913-droidloom升级install中途复位留下0字节件-旧回滚只备3件.md) |
| 694 | **#914** 交叉编出来的 phosh 插件目录 = `/usr/local/lib/aarch64-linux-gnu/phosh/plugins`，而包把插件装到 `/usr/lib/phosh/plugins` ⇒ 所有插件型快捷设置/状态图标静默不生效 | [914](../../phosh/pitfalls/sessions/914-phosh插件目录prefix不一致-插件型快捷设置静默不生效.md) |
| 695 | **#915** 锁屏的真机会话无法 screencopy ⇒ 用 headless cage 给 GTK4 app 取证；新面板在模板里的三个必踩点 | [915](../../kernel/display/pitfalls/sessions/915-锁屏会话无法screencopy用headless-cage取证-新面板模板三坑.md) |
| 696 | **#916** 常驻的 `ydotoold` 虚拟鼠标让平板被判成 docked ⇒ `app-filter-mode=adaptive` 完全不生效 | [916](sessions/916-ydotoold虚拟鼠标把平板判成docked-adaptive过滤完全不生效.md) |
| 697 | **#917** `pkill -x ydotoold` 停不掉它（user unit `ydotool.service` 有 Restart=always） | [917](sessions/917-pkill-x-ydotoold被user unit拉起-E3的A-B假阴性.md) |
| 698 | **#918** root over ssh 读 `gsettings` 拿到的是 root 自己的空 dconf（不是用户的真值） | [918](sessions/918-ssh根用户读gsettings得到root自己的空dconf.md) |
| 699 | **#919** phosh 的 `org.gnome.Shell.Screenshot` 会在同一会话内**静默失效**（`(false,'')`、无日志），`grim` 正常 | [919](../../phosh/pitfalls/sessions/919-phosh截图D-Bus本会话内静默失效-frames卡死.md) |
| 700 | **#920** `droidloomctl restart` 在 root / `su` 下是**假重启**（旧实例继续跑）；`cell.json` 曾被清成 0 字节 | [920](../../droidloom/pitfalls/sessions/920-droidloomctl-restart在root下是假重启-cell.json曾被清0.md) |
| 701 | **#921** AIDL HAL 不注册会卡住 system_server 开机；`devInitCheck :-19` 只对应服务缺席 | [921](sessions/921-AIDL-HAL不注册卡住system_server开机-devInitCheck-19只对应服务缺席.md) |
| 702 | **#922** greetd 反复失败重启后音频 codec 的 pm_runtime 会坏（`-110/-61`），ADSP 侧不能停（#576）⇒ 只能整机重启 | [922](../../phosh/pitfalls/sessions/922-greetd反复失败重启后音频codec的pm_runtime坏掉-ADSP不能停只能整机重启.md) |
| 703 | **#923** 自编 phoc 上机前必须 `patchelf --set-rpath '$ORIGIN:/opt/elden-phoc-059'`；漏掉会静默加载**发行版** libwlroots（`RUNPATH` 是构建树相对路径，装到 `/usr/bin` 后失效） | [923](../../phosh/pitfalls/sessions/923-自编phoc必须patchelf-rpath-否则装到usr-bin后加载发行版wlroots.md) |
| 704 | **#924** droidloom 的目录投影：宿主 uid 1001 在 cell 里映射成 `radio`（1001）⇒ 目录 0770 时 cell 内 HAL（`system`=1000）`Permission denied` | [924](sessions/924-目录投影宿主uid1001在cell里是radio-0770让system进不去.md) |
| 705 | **#925** `vscreen start` 的无头 Xwayland 会抢 `:0`，撞上 `atl-run.sh` 的 `ATL_HOST_DISPLAY` 兜底 ⇒ 首次运行被自家闸 `REFUSE` 拦下 | [925](../../kernel/display/pitfalls/sessions/925-vscreen无头Xwayland分到X0-与atl-run的ATL_HOST_DISPLAY兜底撞车.md) |
| 706 | **#926** 整机硬复位的取证顺序：powerlog 二值（`CLEAN-STOP`）+ `btime` 钉时刻 + PON reason 导出；ABL 的 `PM: Reset by PSHOLD` 对「正常重启 vs 意外复位」**没有区分力**；APSS 零痕迹 ≠ 没原因 | [926](../../uefi/pitfalls/sessions/926-整机硬复位取证顺序-先读ABL-logfs的PM-Reset-by再用powerlog二值与btime钉时刻.md) |
| 707 | **#927** ramoops 在本机跨复位不保内容（实测 131 072 B 里 34 % 字节被改坏）⇒「pstore 空」不能推「没 panic」；且 `dump_mem_sz = 0` 时 dmesg 区根本不建 | [927](sessions/927-ramoops跨复位不保内容-dump区为0时dmesg区根本不建.md) |
| 708 | **#928** 不要在 pstore console 前端（printk 路径）里打印：一行 pr_err 自激成 boot 循环；同类根因还有「best-effort 块设备在 IRQs-off 时不写盘 ⇒ panic 记录留不住」 | [928](sessions/928-pstore前端里打印会自激成boot循环-best-effort块设备留不住panic.md) |
| 709 | **#929** kdump/kexec-on-panic 在本机落地的四个硬约束（`kexec_file_load` only、未压缩 Image、`crashkernel=` 在 boot.img cmdline、崩溃内核别跑 systemd） | [929](sessions/929-kdump在本机的四个硬约束-kexec_file_load-未压缩Image-cmdline预留-崩溃内核别跑systemd.md) |
| 710 | **#930** 取证脚本自身的三类自伤：`X=$(func)` 把日志吞进值、变量撞名把证据文件截断、最小 initramfs 里 `busybox --install` 不生效 | [930](sessions/930-取证脚本自身的三类自伤-命令替换吞日志-变量撞名截断证据-最小initramfs里applet软链不生效.md) |
| 711 | **#931** `/var/crash` 轮转的三条判据陷阱：`du` 不认 sparse、mtime 同秒不能排序、systemd timer 的 `Persistent=` 只管 `OnCalendar` | [931](sessions/931-crash轮转三条判据-du不认sparse-mtime同秒不能排序-Persistent只管OnCalendar.md) |
| 712 | **#932** 宿主 uinput 虚拟触屏**到不了** droidloom 的 Android（宿主 UI 照旧有反应 ⇒ 自动机会假绿） | [932](../../droidloom/pitfalls/sessions/932-宿主uinput虚拟触屏到不了droidloom的Android-宿主UI照旧有反应是假绿.md) |
| 713 | **#933** atouch（uinput 虚拟触屏）在 droidloom cell 内**不可用**：cell 既无 `/dev/uinput` 也无 `/dev/input` | [933](../../droidloom/pitfalls/sessions/933-atouch在droidloom-cell内不可用-无uinput无input节点-mknod-EPERM.md) |
| 714 | **#934** `files/` 与 `extra/` 同 dst 各存一份：单源靠人记 ⇒ 改一处另一处不动（静默漂移） | [934](sessions/934-files与extra同dst两存导致静默漂移-单源断言与去重方向.md) |
| 715 | **#935** ABL 自动落盘裁剪按**全路径**排序：`-t-` 被目录名 `elden-abl` 切开 ⇒ 常量键、留下最旧 20 份、每次新写的都被删 | [935](sessions/935-ABL-dump裁剪按全路径排序-t-被目录名连字符切开-留下最旧删掉新件.md) |
| 716 | **#936** bwrap 沙箱泄漏宿主 `TMPDIR` ⇒ GdkPixbuf 解码失败 ⇒ `<bitmap> needs a valid 'src'` | [936](sessions/936-bwrap沙箱泄漏宿主TMPDIR导致GdkPixbuf解码失败-bitmap-needs-valid-src.md) |
| 717 | **#937** ABL logfs 镜像有 10 个 64 KiB 槽位：slot1..9 是另一台 12+256 机的静态出厂残留 | [937](../../uefi/pitfalls/sessions/937-ABL-logfs镜像有10个64KiB槽位-slot1到9是另一台设备的静态出厂残留.md) |
| 718 | **#938** `vscreen exec` 不传 profile 的 `WAYLAND_DISPLAY`/`XDG_RUNTIME_DIR` ⇒ `wl-copy` 写进用户真会话剪贴板 | [938](sessions/938-vscreen-exec不传profile环境变量-wl-copy写进用户真会话剪贴板.md) |
| 719 | **#939** 安卓 a 槽失败自动回落 b 时：`logfs` seg0 只剩 `_b` 记录（a 次被覆盖），且等待回落不能拿「ssh 可达」当判据 | [939](../../uefi/pitfalls/sessions/939-安卓a槽失败自动回落b槽-logfs-seg0被覆盖且等待回落须判boot_id变化.md) |
| 720 | **#940** kdump 落盘件 mtime 停在 1970（crash kernel 时钟未同步）⇒ 按时间排序会漏读 panic 现场，把内核 panic 误判成「APSS 零痕迹硬复位」 | [940](sessions/940-kdump件mtime为1970排在旧件后-按时间排序漏读panic现场.md) |
| 721 | **#941** 在役内核有 ADSP heap `reusable` bug 时，设备侧 `depmod -a` 也会触发同一 external abort：部署新 UTS 模块要在主机预生成 modules.dep，并 sync 后再切换 | [941](sessions/941-旧内核上部署新UTS模块别在设备跑depmod-同根因panic会丢事务.md) |
| 722 | **#942** wlr_allocator_create_buffer 返回的 buffer 是 drop 不是 lock（n_locks=0）⇒ 误用 wlr_buffer_unlock 会触发断言 abort | [942](sessions/942-wlr_allocator_create_buffer返回的buffer是drop不是lock-误用wlr_buffer_unlock会触发断言abort.md) |
| 723 | **#943** wlroots 渲染 pass 的 damage 是「输出 native buffer 坐标」——用 `wlr_output_transformed_resolution()` 会让 transform 90/270 的快照只画上部，留下约 1/3 黑带 | [943](sessions/943-wlr_render_pass的damage是buffer原生坐标-用output_transformed_resolution会在旋转过渡留1-3黑带.md) |
| 724 | **#945** phoc 在 Mali/panfrost 上只广告 `WL_SHM_FORMAT_XBGR8888` 的 shm 抓帧格式：`cursor-capture` 只认 ARGB8888/XRGB8888 ⇒ 真机抓帧 rc=6 | [945](../../phosh/pitfalls/sessions/945-phoc只广告XBGR8888-shm格式-cursor-capture需解码XBGR8888.md) |
| 725 | **#944** Mailman 非订阅信延迟审核放行：列表补投副本 = **新 UID + 旧 Date + 同 Message-ID**，按 Date 分诊会漏 | [944](sessions/944-Mailman非订阅信延迟审核放行-列表补投副本旧Date新UID-按Date分诊会漏.md) |
| 726 | **#946** 上游路线选错：phosh!1563 重基投入 3 轮后才读到 tracker #65 / 维护者自推的 gtk!10010 | [946](sessions/946-上游GTK4路线预检-先看tracker与维护者在推MR再投陈旧Draft重基.md) |
| 727 | **#947** 治属主的批量 `chown -R` 会静默洗掉 setuid/setgid 位和 file caps：sudo 在但报「必须设置 setuid 位」（与 #689 缺 sudo 配置区分） | [947](sessions/947-chown-R洗掉setuid与file-caps导致sudo报必须设setuid位.md) |
| 728 | **#948** 重建根时为绕 sudo 复用旧 minbase 镜像：旧 UTS / 旧包 / 旧 6 GiB 布局，属退化 | [948](sessions/948-重建根绕sudo复用旧minbase镜像-旧UTS旧包旧6GiB布局.md) |
| 729 | **#949** 能用 fastboot 写分区却绕 EDL：`fastboot getvar partition-size:denial` 已通仍走 `qdl write`，`qdl reset` aborted 后设备不可枚举 | [949](sessions/949-能用fastboot却进EDL写分区-qdl-reset-aborted后设备不可枚举.md) |
| 730 | **#950** 主机 chroot/qemu 全量装 151 包违反「先起最小系统、平板原生装」；且 build-rootfs overlay 在 usr-merge `/lib` 上 rsync 失败留下根属主半成品 | [950](../../kernel/dts/pitfalls/sessions/950-主机qemu全量apt违反先最小系统平板原生装-且overlay在usr-merge-lib失败留半成品.md) |
| 731 | **#951** 板级使能 iris 必须写板级 `firmware-name`（同一 rootfs 跨多设备），commit message 只写本 patch 相关（Konrad 2026-12-21） | [951](../../kernel/dts/pitfalls/sessions/951-板级使能必须写板级firmware-name-共享rootfs.md) |
| 732 | **#952** kexec 暖启 iris external abort 根因=旧核 iris/PAS 会话未 quiesce；rmmod 或旧核启动禁 iris 后暖启正常 | [952-kexec-暖启-iris-external-abort-根因-旧核-iris-PAS-会话未-quiesce-rmmod-或旧核启动禁-iris-后暖启正常.md](sessions/952-kexec-暖启-iris-external-abort-根因-旧核-iris-PAS-会话未-quiesce-rmmod-或旧核启动禁-iris-后暖启正常.md) |
| 733 | **#953** 禁止在仓根对 . 跑 grep -rn/find：扫进 kernel/cache 巨型树导致子代理 240s+ 卡死 | [953-禁止在仓根对-.-跑-grep--rn-find-扫进-kernel-cache-巨型树导致子代理-240s-卡死.md](sessions/953-禁止在仓根对-.-跑-grep--rn-find-扫进-kernel-cache-巨型树导致子代理-240s-卡死.md) |
| 734 | **#954** Linux关机等待用户服务退出可拖90s-实测session-c1超时audio-share-client要等user@1001 | [954-Linux关机等待用户服务退出可拖90s-实测session-c1超时audio-share-client要等user-1001.md](sessions/954-Linux关机等待用户服务退出可拖90s-实测session-c1超时audio-share-client要等user-1001.md) |
| 735 | **#955** fastboot boot 只合 active 槽 dtbo：active=a（stock Android）必卡 Lenovo logo 回 fastboot | [955-fastboot-boot-只合-active-槽-dtbo-active-a-stock-Android-必卡-Lenovo-logo-回-fastboot.md](sessions/955-fastboot-boot-只合-active-槽-dtbo-active-a-stock-Android-必卡-Lenovo-logo-回-fastboot.md) |
| 736 | **#956** 切槽读回要匹配完整 fastboot 键；`qbootctl -x` 不是成功位 | [956](sessions/956-slot-switch-readback.md) |
| 737 | **#957** boot v2 只改参数不能只比较载荷：重打包可能改 OS 版本、丢尾部 | [957](sessions/957-boot-v2-cmdline.md) |
| 738 | **#958** dmesg 没有 Iris 字样不能判定硬解不可用 | [958](../../kernel/display/pitfalls/sessions/958-iris-silent-dmesg.md) |
| 739 | **#959** 转接器共用供电，不能按 regulator 总计数或 schema 推断使能者 | [959](../../kernel/power/pitfalls/sessions/959-shared-rail-votes.md) |
| 740 | **#960** 生产 vk212 的 LOCALVERSION 仍写着 vk189，不能按短号或样本文件名认构建 | [960](../../kernel/build/pitfalls/sessions/960-vk212-localversion.md) |
| 741 | **#961** SCMI 注册可吞掉延迟探测；两簇可调频不代表有带宽投票 | [961](../../kernel/reliability-next/cpu-opp/pitfalls/sessions/961-scmi-defer.md) |
| 742 | **#962** H2 健康对照须联验端口、代次、锁与唯一请求；UFS2 请求内取 GO、宿主单调计时，C1 复核 C0 原件；中断双读核序号、回滚范围和同轮日志，缺确认不重试 | [962](../../kernel/usb/pitfalls/sessions/962-h2-control-receipts.md) |
| 743 | **#963** 普通原线程回信同版只确认一次；不要求补丁 DCO 或独立审阅声明，须本人报送的发现不代发 | [963](../../kernel/upstream/pitfalls/sessions/963-kernel-reply-gate.md) |
| 744 | **#964** 渲染主动停止与超时不能都收 124；GNU 和 uutils 返回码不同 | [964](../../kernel/display/pitfalls/sessions/964-render-timeout.md) |
| 745 | **#965** AW99706 两列亮度可同显失败写入的目标值；调档和恢复均须核写返回 | [965](../../kernel/display/pitfalls/sessions/965-backlight-echo.md) |
| 746 | **#966** evtest 的 Type B 选槽与坐标会省略不变值；不能数 SLOT 行或两个 ID 判双指 | [966](../../kernel/display/pitfalls/sessions/966-type-b-slot.md) |
| 747 | **#967** `set -e` 下记录 trace 首错后继续运行，服务错误可抢先退出；用双错对照核返回码 | [967](../../kernel/build/pitfalls/sessions/967-d02-hook-first-error.md) |
| 748 | **#968** 清空 GTK 输入框不等于键盘收起；先移焦再禁用，关窗前核空串和隐藏 | [968](../../kernel/display/pitfalls/sessions/968-d02-surface.md) |
| 749 | **#969** evtest 动作顺序正确仍可能抢点；键盘开启前须核同一回执及逐事件提示区间 | [969](../../kernel/display/pitfalls/sessions/969-d02-cue.md) |
| 750 | **#970** 中途换了桌面服务，末次读回正常也不能确认清理；观察进程异常不发关窗回执 | [970](../../kernel/display/pitfalls/sessions/970-d02-seat-owner.md) |
| 751 | **#971** 关窗逐步未超时，合计仍可超过 5 秒；已有正确回执也不能放行过期请求 | [971](../../kernel/display/pitfalls/sessions/971-d02-seat-clock.md) |
| 752 | **#972** 第一次灭屏也能读到 Off/4，断联恢复还须核对采集和探针退出码 | [972](../../kernel/display/pitfalls/sessions/972-d02-completion.md) |
| 753 | **#973** 只读观察进程导入 GTK 也会等待 Wayland；仅窗口导入，静默套接字下核零连接和四阶段回复 | [973](../../kernel/display/pitfalls/sessions/973-d02-observer-gtk.md) |
| 754 | **#974** 关窗回执先于控制器退出；父进程实收退出码、消费者核同轮回执和目录移除后才准继续 | [974](../../kernel/display/pitfalls/sessions/974-d02-seat-exit.md) |
| 755 | **#975** 卸载再挂同一 ext4 可复用 mountinfo 编号；切根前后另核同轮唯一挂载 ID，NO_XDEV 不能证明根没换 | [975](../../forensic/pitfalls/sessions/975-mount-id-reuse.md) |
| 756 | **#976** 不同 LUN 跨启动可同为 259:0；父链和存储标识要独立核对，同位同标识的完整副本仍不可辨 | [976](../../forensic/pitfalls/sessions/976-lun-parent.md) |
| 757 | **#977** 页 0x83 存在不等于有 LU 标识；端口变可带动整页变，UFS 序列显示串另发主动查询 | [977](../../forensic/pitfalls/sessions/977-vpd-lu.md) |
| 758 | **#978** Bash 命令替换丢尾换行和 NUL，坏操作者回执可被误收；原始文件逐字节比对，非零状态优先 | [978](../../kernel/display/pitfalls/sessions/978-d02-operator-bytes.md) |
| 759 | **#979** 裸 device 探针命中另一台设备；按 y700 绑定并另核板锁、租约、桥锁和身份 | [979](sessions/979-taskboard-device.md) |
| 760 | **#980** 先验能否决路线的实机前提：B17 要求 LU NAA，B18 生产根仅 EUI，停止原方案，不能用 QEMU 补票 | [980](../../forensic/pitfalls/sessions/980-b17-device-first.md) |
| 761 | **#981** ATL 按钮重入，二次回调不等于关窗；GTK4 退出顶层登记不等于释放，清场异常不得盖过回执缺行 | [981](../../atl/pitfalls/sessions/981-dismiss-callback.md) |
| 762 | **#982** D00 复核 Q01 不能只看矩阵摘要；逐臂核串口日志与文件身份 | [982](../../kernel/build/pitfalls/sessions/982-d00-q01-log.md) |
| 763 | **#983** D00 超时核全部传输后代和原两锁；双锁可取时独立写者仍可从 1/3 写到 3/3，非恢复 | [983](../../kernel/build/pitfalls/sessions/983-d00-transport-lock.md) |
| 764 | **#984** 预约未到不等于锁忙；按最近开窗和既有退让截止唤醒，避免空闲错过短窗 | [984](sessions/984-hw-scheduler-wakeup.md) |
| 765 | **#985** 模拟队列中断建表后仍报空；整库初始化同一事务，缺事件表或控制行数异常拒读 | [985](sessions/985-hw-scheduler-init.md) |
| 766 | **#986** D00 写操作返回 0 也要先验回执原始字节，再清 pending；否则可能误删上传或放行重启 | [986](../../kernel/build/pitfalls/sessions/986-d00-guard-receipt.md) |
| 767 | **#987** 派前别只看待测标记；独立执行卡预留即占单窗，写者冻结待复核也占窗 | [987](sessions/987-hw-window-conflict.md) |
| 768 | **#988** 模拟锁改名后仍忙；新文件可锁不证明原件释放，三锁各留独立观察端核身份与退场 | [988](sessions/988-hw-scheduler-lock-object.md) |
