# 踩坑总表（TB322FC / elden mainline Linux）

> **给下一个会话：先读 `INDEX.md` §0（现在一页）+ `.pi/AGENT-OPS.md` §0（开工三件事），再扫本文件。**
> 这里全是花过代价换来的教训，按主题归类。
> **本文件 = 开发经验（踩坑）唯一入口**；**「谁执行、允不允许自动跑」的行为/授权标准在 `.pi/AGENT-OPS.md`**，本文件不定义授权边界。
> **同一坑多个说法时**按 `INDEX.md` §2「时间序裁决」处理：新证据胜，旧的标 `作废（YYYY-MM-DD）` 或删，不并列两说。
> 最后更新：现查 `git log -1 --format=%ad --date=short -- PITFALLS/`（勿写死日期）。**条目编号范围不写死**（写死必漂）：现查 `scripts/check-doctor.sh §8` 的正文编号对账。
> 条目唯一性 = 每个 `#NNN` 在 `sessions/*.md` 里**只被定义一次**；新增条目取当前最大号 +1。
>
> **2026-11-12 去重审计**（`reports/pitfalls-dedup-audit-20261112.md` + `reports/script-cleanup-audit-20261112.md` + `reports/doc-dedup-audit-20261112.md`）：13 组重复已指针化、9 条被推翻条目已加 superseded 标记、`#53/#192/#282–#285` 撞号已让位；**28 个 `#NNN` 的正文只在专题报告**——该欠账 2026-11-20 实测清零：全库 226 条索引、sessions 正文 226/226（机器清单与逐条处置见 `reports/pitfalls-body-backfill-20261120.md`）；原「只在专题报告」条目已在对应主题 sessions 文件补「结论+判据+指针」小节，报告原文仍是细节真源。

---

## 0. 零号纪律（动手前先做这四件事）

- **先查本地既有结论再取证**：`grep -rn -iE "unlock|解锁|rollback|testkey|GPT|EDL" ~/y700-elden/*.md archive/topics/*.md .pi/skills/*/references/*.md`（PITFALLS #87）。
- **动分区/刷写前备份**：**本机 ABL 无 `fastboot fetch`**（实测 `Unable to get max-fetch-size`，**#290**）⇒ 设备侧 `dd if=/dev/disk/by-partlabel/<part>` 后取回 / 官方线刷包解出 / EDL 读回，三选一 + GPT 双表 dump；**写后读回校验**（不看"传输完成"）。
- **单一远程通道的持久系统上不做自锁式实验**（电源/熄屏/网络）；用 `fastboot boot` **零写盘**验证，而非直接改 flash。
   ⚠️ **两种「RAM 启动」别混**（#92/#93）：`-ram` 纯 RAM 变体**不启桌面/会话服务**，只适合内核/引导/分区级验证；
   **功能/服务级测试（桌面、PipeWire、蓝牙音频、Waydroid、相机出流）必须 `fastboot boot` 持久变体**（RAM 内核 + 磁盘根，同样零写盘）。
- **无设备证据不得写「已修复/已解决」**（2026-10-06 新增）：主机侧构建/编译/能进 BDS 一律只算「未上机验证」；间歇性故障**单次样本无效**（须同口径量化 + 单变量 + 长时窗）。见 `archive/topics/SESSION-AUDIT-2026-10-06.md` §3（F2/F4）。
   参 #87、#92、#93、复盘-持久化与睡眠。

> **行为/授权（谁手敲 fastboot、何时停下请用户物理干预、何时可自主执行）见 `.pi/AGENT-OPS.md` §1；本节只讲「动手前该掌握的事实」。**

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
| 09 | WiFi / ath12k / 装包 | [09](sessions/09-WiFiath12k装包.md) |
| 10 | 桌面 / Phosh | [10](sessions/10-桌面Phosh.md) |
| 371 | 电源键短按不熄屏 = `zwlr_output_power_v1` 每屏只许一个请求者（phosh 拿死 proxy） | [10-桌面Phosh.md](sessions/10-桌面Phosh.md) |
| 11 | 存储 / TF 卡 / 扩分区 | [11](sessions/11-存储TF卡扩分区.md) |
| 12 | userdata 缩容（TWRP 路线） | [12](sessions/12-userdata缩容.md) |
| 13 | AVB / 免签 / KSU | [13](sessions/13-AVB免签KSU.md) |
| 14 | 睡眠 / 挂起 | [14](sessions/14-睡眠挂起.md) |
| 15 | 过时 / 废弃 / 功能缺陷登记（DEPRECATED） | [15](sessions/15-过时废弃功能缺陷登记.md) |
| 16 | 自动旋转锁死 / 开关置灰 = iio-sensor-proxy 启动时序 | [16](sessions/16-自动旋转方向锁死开关置灰—iio-sensor-proxy启动时序.md) |
| 17 | 设备侧自动化：会话总线 / DPMS / 传感器总线 | [17](sessions/17-设备侧自动化踩坑：会话总线DPMS传感器总线.md) |
| 18 | GUI/GPU 负载压测与「gfx 电源域」读法 | [18](sessions/18-GUIGPU负载压测与「gfx电源域」读法.md) |
| 19 | 重启通道 / A/B 槽位 / ramdisk 层叠 / Q28 判据 | [19](sessions/19-重启通道AB槽位ramdisk层叠Q28判据.md) |
| 20 | 相机模块加载：第三次栽在「静默跳过」 | [20](sessions/20-相机模块加载：一天之内第三次栽在"静默跳过"上.md) |
| 21 | 相机 ⇄ 熄屏 = 互斥（+ 新工具自测的坑） | [21](sessions/21-相机⇄熄屏=互斥+新工具自测暴露的坑.md) |
| 22 | 构建守卫 & Q28 变量纠正 | [22](sessions/22-构建守卫&Q28变量纠正.md) |
| 23 | Q24 复现定案 + Q28「版本串」变量 + 测试协议陷阱 | [23](sessions/23-Q24复现定案+Q28「版本串」变量+测试协议陷阱.md) |
| 24 | Waydroid 容器（音频/媒体） | [24](sessions/24-Waydroid容器.md) |
| 25 | Q28 冷起判定 = 内核构建身份法则（+ 冷起 A/B 补丁作废） | [25](sessions/25-Q28冷起判定=内核构建身份法则+冷起AB测补丁作废.md) |
| 26 | 跨树驱动比对陷阱：`to_primary_dsi` DSI0/DSI1 伪线索 | [26](sessions/26-跨树驱动比对的方法陷阱：to_primary_dsiDSI0DSI1伪线索.md) |
| 27 | Q24 台架 / 工具链教训 | [27](sessions/27-Q24台架工具链教训.md) |
| 28 | 上游邮件通道 | [28](sessions/28-上游邮件通道.md) |
| 29 | Waydroid 马达透传（vibrator HAL → aw86927 FF） | [29](sessions/29-Waydroid马达透传.md) |
| 30 | Waydroid 马达透传二期：AIDL HAL 替换 | [30](sessions/30-Waydroid马达透传二期：AIDLHAL替换.md) |
| 31 | M1-7.3 上机：缺 `=m` 模块被误判为代码回归 | [31](sessions/31-M1-7.3上机：缺=m模块被误判为代码回归.md) |
| 32 | 上游显示栈 bring-up：DRM GOOD ≠ 面板有画面 | [32](sessions/32-上游显示栈bring-up：DRMGOOD≠面板有画面.md) |
| 33 | 「精确 UTS / 单变量打包」三连坑 | [33](sessions/33-盯“精确UTS单变量打包”的三连坑.md) |
| 34 | WCN MHI 首探必失败、重发即成功 | [34](sessions/34-WCN首探MHI必失败重发即成功.md) |
| 35 | WCN 首探修法：只有「整轮重探」有效 | [35](sessions/35-WCN首探修法：只有整轮重探有效.md) |
| 36 | 构建落点（内存盘）与调试信息实测 | [36](sessions/36-构建落点与调试信息实测.md) |
| 37 | Q28 arm A：命令路径否证、「面板黑」是不变量 | [37](sessions/37-Q28-armA：命令路径否证与「面板黑」是不变量.md) |
| 38 | **#628–#635**（2026-11-12 由撞号 #282–#289 让位改号）M1-7.3 模块树补建：`ARCH` / vermagic 双坑 + 相机栈跑通 | [38](sessions/38-M1-7.3模块树补建：ARCH与vermagic双坑+相机栈跑通.md) |
| 39 | 能力靠实测不靠 `--help`：`fastboot fetch` 不存在等四类记错 | [39](sessions/39-能力靠实测不靠help：fastboot无fetch与同类记错.md) |
| 40 | RAM 启动不部署模块树 ⇒ 无 DRM（会误判成 Q28） | [40](sessions/40-RAM起新内核不部署模块树就没有DRM.md) |
| 41 | 设备侧熄屏自动化：`dpms` 只读、坏发 boot 上会话先崩后稳 | [41](sessions/41-设备侧熄屏自动化：dpms只读与坏发会话崩溃.md) |
| 42 | 相机 AE 三坑：无 sensor helper / 黑电平 / 设备无外网 | [42](sessions/42-相机AE三坑：helper缺失-黑电平-tuning.md) |
| 43 | 相机 AE 正解落地：交叉编译、签名、设备时钟 | [43](sessions/43-相机AE正解交叉编译与设备时钟.md) |
| 44 | 容器 camera provider 前期：64 位自编 / vendor.img / ABI / YUYV | [44](sessions/44-容器侧camera-provider：64位自编-ABI崩溃-YUYV协商.md) |
| 45 | 冷起无桌面 = `greetd` 崩；出流成功 ≠ 成像正确 | [45](sessions/45-冷起无桌面与相机成像验收.md) |
| 46 | 相机 AE 三个独立 bug：`exposureTarget` / 增益步长 / helper 语义 | [46](sessions/46-相机黑帧真根因AGC-target与主机交叉编译.md) |
| 47 | 刷机取证 + 相机 App 无画面 = portal 后端 | [47](sessions/47-刷机取证与相机App-portal根因.md) |
| 48 | 输入法「唤起即崩桌面」= phoc × wlroots 0.20 的 `data=NULL` 约定 | [48](sessions/48-输入法崩溃phoc-wlroots-NULL约定.md) |
| 49 | 设备 HTTPS 全废 / git 随机失败 = 0 字节证书 + PMTU 黑洞 | [49](sessions/49-设备网络HTTPS全废与PMTU黑洞.md) |
| 50 | 相机 App 一直转圈 = phoc 无键盘 ⇒ GTK `is-active` 恒假 | [50](sessions/50-相机App转圈真根因-phoc无键盘致is-active恒假.md) |
| 51 | 容器 camera provider 真根因：`IBinder` vtable 错位 + 符号抢占 | [51](sessions/51-容器camera-provider真根因-vtable错位与符号抢占.md) |
| 52 | WiFi 候选榜只剩已连接项 = 连通态 NM 不复扫（bgscan 写死 86400 s） | [52](sessions/52-WiFi候选榜塌成1项-连通态NM不复扫.md) |
| 53 | **#637**（原 #53，2026-11-12 改号）用户态：先查内置能力，phosh 旋转磁贴重复造轮子 | [53](sessions/53-用户态先查内置能力-phosh旋转磁贴重复造轮子.md) |
| 54 | 构建机随机 ICE / `bad reloc symbol index` = **内存页缓存位翻转**（非磁盘）；三读法判据 + 禁止「重写文件当修复」 | [54](sessions/54-构建机静默文件损坏与坏对象.md) |
| 55 | **#360** 改内核 config 会改 ABI：模块不重编 ⇒ 早期 panic（指令字节当指针） | [55](sessions/55-config改ABI-模块不重编早期panic.md) |
| 56 | **#361** `BindsTo=` + `Restart=always` 不重连：串口日志静默停摆 | [55-config改ABI-模块不重编早期panic.md](sessions/55-config改ABI-模块不重编早期panic.md) |
| 57 | **#362** `make olddefconfig` 不带 ARCH 会把 `.config` 写成 x86（ABI 全变） | [57](sessions/57-olddefconfig不带ARCH把配置写成x86.md) |
| 58 | **#363** `nohup` 起的设备脚本不随终端中断而死：会持续折腾设备 | [58](sessions/58-nohup设备脚本不随终端中断而死.md) |
| 59 | **#364** suspend 驻留判定：RTC epoch 写错 ⇒ 闹钟永不触发（假阴性） | [06-脚本工具.md](sessions/06-脚本工具.md) |
| 59 | 触屏中文输入法三处「看着在跑其实不通」：缺 `fcitx5-gtk` / fcitx5 抢 IM 槽位 / 自编候选条多余 | [59](sessions/59-触屏中文输入法-GTK-IM模块与OSK槽位.md) |
| 60 | **#365** `loginctl suspend` 异步：DBus 3 ms 返回 ≠ 没挂起，须看 suspend_stats/entry 计数 | [06-脚本工具.md](sessions/06-脚本工具.md) |
| 61 | **#366** 单向闩锁把硬件故障伪装成「不可恢复」：失败标志只置位不清零 ⇒ 所有重试都没到硬件 | [61](sessions/61-Q28单向闩锁把硬件故障伪装成不可恢复.md) |
| 62 | **#367** `vermagic` 只比 UTS 字符串：同 UTS 不同 config 的模块树静默用错 struct 偏移（of_node 624 vs 680）⇒ 驱动永不 probe 成功，无警告 | [62](sessions/62-vermagic只比UTS-同UTS不同config模块树静默错位.md) |
| 63 | **#368** `reboot2 bootloader` ⇒ 不进 fastboot 且 USB 全不枚举（无串口无 fastboot），只能人工断电。 | [63](sessions/63-reboot2早期下发致设备USB不枚举.md) |
| 64 | **#369** 显示栈已坏的 boot：`phoc` 在但 DBus 全超时、`dpms` 写 `EACCES`、`reboot2` 静默无效（shutdown 挂住）⇒ 逃生用 `SysRq-b`；熄屏实验前必须过显示健康门 | [64](sessions/64-显示栈坏时phoc-DBus超时与reboot2无效.md) |
| 65 | **#370** 「概率性」故障先两树 `git diff` 枚举语义差 + 用现成 debugfs 验证，别急着加样本 | [65](sessions/65-概率性故障先diff两树语义差.md) |
| 66 | **#371** 裸 `adb get-state`/`fastboot devices`（不带 `-s`）会把命令发给同总线的**另一台手机**；设备锁 fd 还会被 adb fork-server 继承导致后续脚本永久阻塞（`fuser` 判据） | [66](sessions/66-裸adb探测把命令发给同总线另一台手机.md) |
| 67 | **#372** 背光被自动亮度压到 4% ⇒「面板 GOOD 但看起来黑屏」，误判设备状态… | [67](sessions/67-背光4伪装黑屏与容器相机bind从未持久化.md) |
| 68 | **#374** 复位深度的证据在**上一个内核**里（pstore，读后即删），本次 `dmesg` 没有 `SYSTEM_RESET2 vendor`… | [68](sessions/68-pstore才是复位深度证据与splash节点名不统一.md) |
| 69 | **#378** kexec 目标可见性三连坑：① `/init` cmdline 解析是**白名单**，自定义 token（`kexec_marker=1`）被静默丢弃 ⇒ 别用「文件没出现」反推「没跑到」… | [69](sessions/69-kexec目标可见性三连坑.md) 
| 69 | **#380** kexec 实验臂别关兜底看门狗（`elden_q28_nowd`）：目标继承 dwc3/显示活态 ⇒ 无网无图，既不能 SSH 也没人重启 ⇒ 设备停摆需人工断电… | [69](sessions/69-kexec目标可见性三连坑.md) 
| 69 | **#379** SM8750 的 `GICR_CTLR.EnableLPIs` 是 **RES1**（实测 8/8 `00000005→00000005`）：「退出侧把 LPI 清掉」这条路不存在… | [69](sessions/69-kexec目标可见性三连坑.md) 
| 70 | **#381** 单模块构建四连坑：错 ARCH 的 `make prepare` 清掉 `asm-offsets.h` 的 `TSK_STACK_CANARY`（→ `-mstack-protector-guard-offset=` 空）并带偏 `FTRACE_MCOUNT_USE_*`（→… | [70](sessions/70-模块构建三缺件与错ARCH的prepare清空生成头.md) |
| 71 | **#382** EFI `GUID_DEFINED` 段 `DataOffset` 是**相对 section 头**（不是 GUID 位置），差 4 字节 ⇒ LZMA 全失败 ⇒ 误判「固件里没有 DXE/UFSDxe」… | [71](sessions/71-EFI-GUID段DataOffset差4字节导致反向错误结论.md) |
| 72 | **#383** Gunyah 移植两坑：`drivers/virt/Kconfig` 的 `source gunyah` 在 `if VIRT_DRIVERS` 内 ⇒ 只开 `CONFIG_GUNYAH=m` 被 syncconfig 静默丢弃… | [72](sessions/72-gunyah移植两坑-VIRT_DRIVERS门与未导出的set_direct_map.md) |
| 73 | **#384** manifest 的 `kernel_release_matches_image=no` 可能是**假阴性**：查询 `make -s kernelrelease` 的环境少传 `LOCALVERSION=` ⇒ dirty 树被 `setlocalversion` 补尾 `+`，与镜像 banner… | [73](sessions/73-manifest的kernelrelease查询口径差一个加号.md) |
| 74 | **#385** 「零写盘」只保证不写分区：模块装进持久根 `/lib/modules/<UTS>` 后，udev 会按 modalias 自动 `modprobe`（实测日用内核重启后 `gunyah_wdt` 被自动加载，尽管 config 未开）… | [74](sessions/74-模块装进持久根会被udev按modalias自动加载.md) |
| 75 | **#386** 全局 `url.git@github.com:.insteadOf=https://github.com/` 把子模块 https 改写成 SSH ⇒ clone 挂死且 **0 字节流量**（不是资源大）… | [75](sessions/75-全局git把https改写成ssh导致子模块clone挂死.md) |

| 76 | **#387** UEFI/异类载荷 `fastboot boot` 三坑：v3 header 被本机 ABL **静默忽略**（`Booting OKAY` 但设备留在 bootloader、fastboot 仍应答 ⇒ 判据看 USB 是否掉线），同 payload 改 v0 才真交棒… | [76](sessions/76-UEFI载荷fastboot三坑-v3不跳与槽被标记unbootable.md) |

| 77 | **#388** 厂商运行时注入的 DT 节点属性可能是**每次开机新发**：同机两次 reboot 后 `reg`（Gunyah RM capid）全变、只有 `interrupts` 恒定 ⇒ 取一个样本就写死进 DTB 会静默失效… | [77](sessions/77-运行时注入的DT节点值可能每boot都变.md) |

| 78 | **#389** | grep -c __symbols__`（0=本坑）。连带：RM 已绑定时 `rmmod` 承载 overlay 的模块 = 拆节点 ⇒ 20 s 内整机复位，须先卸消费者 | [78-主线DTB缺symbols导致厂商overlay-EINVAL与rmmod复位.md](sessions/78-主线DTB缺symbols导致厂商overlay-EINVAL与rmmod复位.md) |

| 79 | **#390** RAM 启动镜像用 `initramfs-slim`（无 `/lib/firmware`）⇒ `q6v5_pas` 在 switch_root 前拿不到 ADSP/CDSP 固件 ⇒ DSP 永久 offline ⇒ `qcom-battmgr` 全属性 `-EAGAIN`、充电/电量全废。 | grep -c lib/firmware`=0 | [79-RAM启动用slim-initramfs导致DSP离线与电源管理全废.md](sessions/79-RAM启动用slim-initramfs导致DSP离线与电源管理全废.md) |

| 80 | **#391** `fastboot boot` 交棒后 USB 变成 **`1d6b:0104`**（composite gadget），且要 **60–90 s** 才枚举… | [80](sessions/80-fastboot-boot后USB变1d6b0104且慢枚举.md) |

| 81 | **#392** RTC 不可写（`hwclock -w` → `-ENODEV`）导致每次开机被 1970 覆盖：节点/驱动/绑定全正常，根因是 DT 缺 nvmem offset cell（`rtc-pm8xxx` 的 `set_time` 无 cell 即返回 `-ENODEV`）。 | [81](sessions/81-PMIC-RTC不可写因DT缺offset-cell.md) |

| 82 | **#393** `RM rejected … Error: 10` 是**十进制** ⇒ 真实 0xA `MEM_INVALID`（`0x10 IRQ_INUSE` 会打印成 `Error: 16`）。 | [82](sessions/82-dmesg里RM错误码是十进制不是十六进制.md) |

| 83 | **#394** `vermagic` 只比 UTS **release 串**：`…-g<sha>-dirty` 里 `<sha>` 不同就是不同的树，同串不保证任何结构体布局一致… | [83](sessions/83-vermagic同串不代表同一构建导致内存踩踏.md) |
| 84 | **#395** | grep -c __symbols__`（0=本坑）+ `dtbs V=1` 里 dtc 有没有 `-@` | [84-7.3-DTC_FLAGS按target-stem命名导致板DTB无symbols.md](sessions/84-7.3-DTC_FLAGS按target-stem命名导致板DTB无symbols.md) |
| 88 | **#399** 入口收敛三连环：① 仓库 `/init`(444行) 与在机 disk `/init`(350行) **不是一个版本** ⇒ 先退役 `local.d` 会静默断 WiFi（模块 0 个、`wlan0` 接口都不存在，但桌面照起）… | [88](sessions/88-退役local.d前先装init否则静默断WiFi.md) |
| 87 | **#398** `build-manifest.sh` 的 `kernel_sha256`/`kernel_image_sha256` 取自**工作树默认产物**而非实际 `--kernel` 入参 ⇒ 只换 ramdisk、内核取自已解包镜像的 A/B 会记错内核身份（修法：以打包入参为准 +… | [87](sessions/87-manifest内核身份取错树里的产物.md) |
| 86 | **#397** 用户态服务跨 init 迁移三连击：① OpenRC 名 ≠ systemd 单元名（`Requires=localmount` 被**静默忽略**⇒服务乱序、greetd 无桌面）… | [86](sessions/86-用户态服务跨init迁移三个坑.md) |
| 89 | **#400** f2fs 手术的 ramdisk 工具级坑：busybox `tar` 不支持 `--xattrs/--acls`（须从 ext4 取 GNU tar+libacl 走 musl loader）· `oflag=direct`/`/dev/stdin` 在 busybox `dd` 上必失败 · 设备… | [89](sessions/89-f2fs手术五个工具级坑.md) |
| 85 | **#396** 6.12 的 `gunyah.ko` 用 `core_initcall` 且**无 `module_exit`** ⇒ `/proc/modules` 标 `[permanent]`，`rmmod` 报 `Resource busy`（refcnt 可为 0）。 | [85](sessions/85-6.12-gunyah.ko无module_exit所以permanent不可rmmod.md) |
| 90 | **#406** `fastboot boot` 的镜像会**活过普通暖复位**：`reboot` 后 `uname -r` 仍是测试内核，而 `boot_b` 内容逐字未变。 | [90](sessions/90-fastboot-boot镜像存活于暖复位.md) |
| 91 | **#407** 用**陈旧 ramdisk**（`rootfs-vk127.cpio.gz`，其 `/init` 写死 `mount -t ext4`）打 f2fs 生产根的镜像 ⇒ 静默回落 RAM shell：gadget 枚举正常、但无 IP、ssh 不通（串口 `~ #`）。 | [91](sessions/91-陈旧ramdisk静默进RAM-shell.md) |
| 92 | **#408** GNU `ld.bfd` 2.46 在 ~1.6 GB debug 的最终链接上 SIGSEGV（中间 `--strip-debug` 链接都成功）⇒ 用 `LD=ld.lld`，且必须写成 **make 参数**（`LD=… make` 是环境变量，会被 Makefile 的… | [92](sessions/92-ldbfd超大debug链接段错误.md) |
| 93 | **#409** 无 prompt 的 Kconfig 符号钉不住 `=y`（kbuild 的 syncconfig 会按 `select` 重算回 `m`，无提示）… | [93](sessions/93-不可见kconfig符号钉不住.md) |

> **索引只放「一句话主题」**：结论、命令、数字一律在正文 `sessions/NN-*.md`（唯一事实源）。
> 单行超过 800 字节即视为「索引在做正文的活」，`scripts/check-doctor.sh` §8 会报错。
> 编号不写死上下界；唯一性由 §8 的正文编号对账保证。
| 94 | **#410** | grep -q` 在 `pipefail` 下因 SIGPIPE 把「文件在」判成缺失；**#412** `rsync --files-from` 不传空目录 + hexagonrpcd `-R` 根比载荷少一层 | [94-迁移门禁三坑-闭包status与SIGPIPE与空目录.md](sessions/94-迁移门禁三坑-闭包status与SIGPIPE与空目录.md) |
| 95 | **#413** `fastboot boot` 到「磁盘根有问题」的镜像后**全静默**（无 `18d1` 也无 `1d6b:0104`，>7 min）：不是 #391 的慢枚举，而是整条恢复通道（usb0/ttyGS0）都在 `switch_root` **之后**才拉起 ⇒ 磁盘 `/init` 坏、落 `rescue()`、`usb-gadget` 起不来、SoC 硬挂四种情况在主机侧**完全不可区分**。 | [95](sessions/95-fastboot-boot到disk-root坏掉的镜像后全静默.md) |
| 96 | **#414** pstore/pmsg **不能**当取证通道（写 `/dev/pmsg0` 返回 0 但 `/sys/fs/pstore` 恒空，ramoops 三条注册日志全正常… | [96](sessions/96-卡死取证三反直觉-pmsg不落地与console后起与proc搬走.md) |
| 97 | **#417** 门禁脚本里 `grep -r "$REPO"` 会把 13 GiB 内核树/build/out 一起遍历 ⇒ 实测 60 s 不返回（`head -0` 的 EPIPE 救不了，grep 要先走完目录）… | [97](sessions/97-门禁脚本全仓grep与grep-rc误判.md) |
| 98 | **#418** UEFI/异类载荷 repack v0 时 `--base` 必须是 **0x10000000**（`kernel_addr=0x10008000`）：`--base 0x0` 会让 ABL `Booting OKAY` 但**静默不交棒**（fastboot 仍应答），与 header v3 被忽略… | [98](sessions/98-UEFI-v0-repack必须base-0x10000000.md) |
| 99 | **#419** OpenRC `after elogind` 只定顺序、**不保证 D-Bus/seat 就绪**：真 POR 时 greetd 抢跑，`pam_elogind` 建会话失败 ⇒ greeter 连续退出、`respawn_max` 耗尽后 stopped，现象=有 `card0-DSI-1` 但无 phoc/phosh。 | [99](sessions/99-OpenRC-after-elogind不等于就绪-greetd冷起抢跑.md) |
| 100 | **#420** OpenRC oneshot 里的同步 `sleep`（`bt-alias` 等蓝牙固件 30 s）会阻塞串行的 default runlevel ⇒ elogind/greetd/桌面整体晚 30 s… | [100](sessions/100-oneshot-sleep阻塞default-runlevel-与codec读风暴.md) |
| 101 | **#422** 磁盘根的 `/init` preflight 不许要求 `switch_root`（它只在 initramfs 阶段用）：Debian 的 busybox 包只装 `/bin/busybox`、不装 applet 链接 ⇒ 磁盘 `/init` 第一屏判「根不完整」→ `rescue()`，PID 1 无 tty ⇒ **全静默**（≠ 卡在 switch_root 内部）。 | [101](sessions/101-磁盘阶段preflight不该要求switch_root.md) |
| 102 | **#423** overlay 用普通 `tar` 解到 Debian 根会顶掉 usr-merge 符号链接（`/lib -> usr/lib`）⇒ 动态二进制全废… | [102](sessions/102-Debian根到桌面的三个静默失败.md) |
| 103 | **#426** systemd drop-in 按文件名排序合并，`/etc` 的 `10-x.conf` 会被 `/usr/lib` 的 `phrog.conf` 盖掉（判据用 `systemctl show -p ExecStart`，别只看 `cat`）… | [102-Debian根到桌面的三个静默失败.md](sessions/102-Debian根到桌面的三个静默失败.md) |
| 104 | **#429** 电量显示缺的是 **upower 包**（`qcom-battmgr` 驱动一直正常，sysfs capacity/status 都对）… | [103-电量显示与usb0地址两条链.md](sessions/103-电量显示与usb0地址两条链.md) |
| 105 | **#431** Alpine 的 musl 动态件搬到 glibc 根：`which` 命中但 exec 报 "No such file or directory"（`ldd` 才露 `ld-musl` 缺失）… | [104-musl件在glibc根上-systemd变量不分词-waydroid网络.md](sessions/104-musl件在glibc根上-systemd变量不分词-waydroid网络.md) |
| 106 | **#436** Debian sid 的 gnome-session 见到 `X-GNOME-Autostart-Phase` 就打 "no longer manages session services" 并**不执行**该条目（`desktop-file-validate` 通过、目录里有文件、unit 全 ac… | [105-gnome-session跳过autostart条目-脚本必须等wayland-socket.md](sessions/105-gnome-session跳过autostart条目-脚本必须等wayland-socket.md) |
| 107 | **#438** external HAL 只在 **MJPEG** 源下广告 JPEG(BLOB)，loopback 无压缩格式 ⇒ OpenCamera 初始化即 `no picture sizes returned by getOutputSizes`，绕法 = preview+analyze 类 App（扫码器… | [106-容器相机外部HAL的JPEG与REQBUFS三道门.md](sessions/106-容器相机外部HAL的JPEG与REQBUFS三道门.md) |
| 108 | **#442** `qrtr-lookup` 在 Debian 的 **`qrtr-tools`** 包里（`libqrtr` 无 CLI）⇒ `iio-sensor-proxy.pre` 判据工具缺失时白等 60 s 并打误导性的 "svc 400 not seen"… | [107-G1-34-SSC已注册但accel发现不到-缺qrtr-tools.md](sessions/107-G1-34-SSC已注册但accel发现不到-缺qrtr-tools.md) |
| 109 | **#444** lore 已上 Anubis PoW：`curl` 带 UA 也只回挑战页 ⇒ 「lore 查不到」≠ 没投递… | [109](sessions/109-lore-Anubis挑战与投递复核.md) |
| 110 | **#446** 原厂 `vendor_dlkm/*.ko` 常 not stripped ⇒ 寄存器表可直接从 `.data` 取（`readelf -s` 符号 → `.data` 偏移 → 4×u32 `{addr,data,mask,type}`）… | [110](sessions/110-原厂ko取寄存器图.md) |
| 111 | **#447** `scripts/mod-loop.sh --reload` 曾在**模块没换**时逐行打印成功并 `rc=0`（名字 `qcom-camss` vs `qcom_camss` 致 `rmmod` 从不执行 + `modprobe` 错误被吞… | [108-mod-loop假reloaded与make-B毁config.md](sessions/108-mod-loop假reloaded与make-B毁config.md) |
| 112 | **#448** lane 产物提交在**各自的 `lane/*` 分支**上，父 agent 只把「三条 lane 收口」写进文档 ⇒ 主仓 `main` 里 8 条被引用的 `patches/`+`reports/` 路径**不存在**（`check-doctor §8` 只查「报告是否被引用」，不查「被引用的路径是否存在」）。 | [111-lane产物未合入主仓-文档路径说谎.md](sessions/111-lane产物未合入主仓-文档路径说谎.md) |
| 113 | **#449** 读「上游没有 X」要**连谓语一起读**：把 u4 的「无**固件**装载路径」误读成「无波形装载」，又据 `git apply` 失败行号（实为 include 上下文漂移，非功能冲突）下了「上游占半、必须重构」的错判，并写进报告/台账/索引三处后自查纠正。 | [112-投递前必须对linux-next核对.md](sessions/112-投递前必须对linux-next核对.md) |
| 114 | **#450** 重投修订版**必须打 `[PATCH vN]` 并接上原线程**（`git format-patch -v N` + `--in-reply-to=<上一版 id>`）：把 A2 的 v2 当新补丁发（同主题、无 In-Reply-To）⇒ 看起来像重复投稿，且切断了 10-23 已有的往来。 | [113-重投修订版必须打vN标签.md](sessions/113-重投修订版必须打vN标签.md) |
| 115 | **#451** | [114-SSC加速度计缺的是udev属性不是libssc版本.md](sessions/114-SSC加速度计缺的是udev属性不是libssc版本.md) |
| 116 | **#452** | sort -u` 看字段数是否一致，或干脆不留真空字段（`MANIFEST.tsv` 用 `-` 占位即因此） | [115-IFS读TSV折叠空字段导致门禁只查半行.md](sessions/115-IFS读TSV折叠空字段导致门禁只查半行.md) |
| 117 | **#453** 服务 `WantedBy=multi-user.target` 而它 `After=` 一个自带 `After=multi-user.target` 的包单元（Debian `hexagonrpcd`）⇒ **ordering cycle**，systemd **直接不启动该单元**，只打一行… | [116-服务挂错target致ordering-cycle.md](sessions/116-服务挂错target致ordering-cycle.md) |
| 118 | **#454** `bluetoothd` active 但 `No default controller available`、`hci0` BD 全 0/DOWN ≠ 服务崩：真因是 **WCN7861 外设阶段缺 `qca/tmel_peach_20.elf`**（驱动 `MODULE_FIRMWARE` 列出… | [117-BT控制器起不来的真因是缺tmel外设固件.md](sessions/117-BT控制器起不来的真因是缺tmel外设固件.md) |
| 119 | **#455** 换根后用户态门禁 `FAIL=3 WARN=12` **全是假阳性**：门禁缺「根画像」（13 条 openrc 专属路径在 systemd 根上本就不存在）、不知道 `rootfs/debian/overrides.tsv`（`/etc/conf.d/greetd` 在 `EnvironmentFile` 下不能带 `export`）、且**渲染产物↔设备这一层根本没门禁**。 | [118-换根后用户态门禁假FAIL-没有根画像与overlay真值.md](sessions/118-换根后用户态门禁假FAIL-没有根画像与overlay真值.md) |
| 120 | **#456** 取证方法两坑：① `/sys/class/drm/card0-DSI-1/dpms` 在本机是 **0444 只读**（root 也 `Permission denied`，`modetest -w` 同样空操作）⇒ 真实熄屏必须走会话总线… | [119-取证方法两坑-dpms只读与ftrace分组.md](sessions/119-取证方法两坑-dpms只读与ftrace分组.md) |
| 121 | **#457** 投递后按 Message-ID 取 lore raw 复核的三个具体坑（`#444` 说的是「Anubis 挡 curl」，这里是过挑战之后的）：① **Message-ID 不能带尖括号** —— `/all/<…>/raw` 会让 pass-challenge 返回 **404**（换掉尖括号立刻… | [120-lore-raw复核三坑-尖括号与cover空补丁.md](sessions/120-lore-raw复核三坑-尖括号与cover空补丁.md) |
| 122 | **#458** 判「上游无描述」**不能只查 `dsi.xml`**：生成头 `drivers/gpu/drm/msm/generated/*.xml.h` 里每位都有名字 —— B5 第 5 步因此被误判成「永久隔离」：`0x44440400` 的五个位（`CMD_DMA_FIFO_UNDERFLOW`+… | [121-判上游无描述要查生成头xml-h.md](sessions/121-判上游无描述要查生成头xml-h.md) |
| 123 | **#459** 容器相机四个**静默**坑：主机 `/dev/video100` 缺失时 LXC `create=file` bind 在容器里造 **0 字节普通文件**（非 char dev）⇒ 永远 0 台相机且 `modprobe` 不自愈，必须重启容器… | [122-容器相机四个静默坑.md](sessions/122-容器相机四个静默坑.md) |
| 124 | **#460** 容器相机「`metadata is null` 是噪声 + BLOB 只在 MJPEG 源出现 + v4l2loopback MJPEG `sizeimage` 超 HAL 上限」：HAL 硬编码 `kMaxBytesPerPixel=2`，而 loopback 压缩格式 `.depth=32` 给出… | [123-容器相机BLOB缺失与v4l2loopback-sizeimage.md](sessions/124-容器相机BLOB缺失与v4l2loopback-sizeimage.md) |
| 125 | **#461** `read-mail-ustc.py --replies-only` 只认脚本里**硬编码的 3 个 OUR_IDS** ⇒ 换系列后必漏报（10-17 后的 M3/M4/M9/aw86927/camss 全未命中）⇒ 不得据此写「上游没回」… | [125](sessions/125-邮件分诊脚本只认硬编码MessageID.md) |
| 126 | **#462** 投递前 style 门禁三个静默缺口：`dt-check-style` 必须用 dtschema venv 的 python（缺 `ruamel`）… | [126](sessions/126-投递前style门禁三个静默缺口.md) |
| 127 | **#463** 依赖性系列投递前必须先在 pristine 上 `git am`（B5 6 枚在本地树 0E/0W，对 7.3-rc7 却 **0/6**，缺 11 符号+1 结构字段+5 组寄存器定义）… | [127](sessions/127-依赖系列投递前必须pristine-git-am.md) |
| 128 | **#464** 「起没起窗口」之前先核 DRM 输出：`card0-DSI-1` 的 `enabled=disabled`/`dpms=Off` 时 `grim` 报 **`no supported format found`**（不是协议问题）… | [128](sessions/128-截图判据前先核DRM输出状态.md) |
| 129 | **#465** | wc -l`），修法 = bind 覆盖容器 `/proc/cmdline`（`/run` 是 tmpfs，重启需重建） | [129-androidboot-mode-charger毒化容器.md](sessions/129-androidboot-mode-charger毒化容器.md) |
| 130 | **#466** `dl-cam` 手工构 external camera HAL 缺三件套：① 从不生成 **AIDL 头**（`Gralloc4.h` 要 `<aidl/…>`）… | [130](sessions/130-dl-cam手工构建缺AIDL头三件套.md) |
| 131 | **#467** 「镜像里本来就有 X」必须 `pm list packages` 现查（10-28 记的 Binary Eye、10-23 记的 OpenCamera **本机都已不存在**）… | [131](sessions/131-容器App未必已装与APK推进容器.md) |
| 132 | **#468** 自建 `boot.img` 上机后 **USB 整个消失**（宿主 `lsusb` 看不到设备）的三个必要条件：① cmdline 必须带 **`elden_early_gadget=1`**（在 `switch_root` 之前拉起 NCM gadget，缺它=零描述符）… | [132](sessions/132-自建bootimg上机后USB消失三条件.md) |
| 133 | **#469** 对照上游必须取**最新 revision**：线程里出现的 vN 可能落后十几版（本次 lane 用 v6 对照，实际最新是 **v23**，且 v23 的 changelog 里「Replace the CSID AUP/RUP union with separate reg_update/addr… | [133](sessions/133-对照上游要用最新revision.md) |
| 134 | **#470** | [134-dt-binding-check恒为0不能当证据.md](sessions/134-dt-binding-check恒为0不能当证据.md) |
| 135 | **#471** `dt-validate` 的退出码**恒为 0**（`dtschema/dtb_validate.py` 的 `main()` 无 `sys.exit`）⇒ 与 #470 同族陷阱：**不看 rc、只看诊断文本**，且必须用正/反例 DTS 双跑 | [135](sessions/135-dt-validate退出码恒为0.md) |
| 136 | **#472** 本机「串口控制台」与 SSH **同源**（`console=ttyGS0` + `usb0` 都是 USB gadget）：gadget 起不来时三者同时消失，再叠加无外部 UART、无 ramoops ⇒ 早期死机**零证据**… | [136](sessions/136-usb-gadget控制台与SSH同源-失联即全盲.md) |
| 137 | **#473** `sgdisk --new` 默认 2 扇区对齐会把**奇数起点**的分区挪 +1 扇区（512 B）⇒ ext4 挂不上… | [137](sessions/137-sgdisk默认对齐挪动分区起点.md) |
| 138 | **#474** | perl <内核树>/checkpatch.pl --strict --patch -`），并同时记 `lines`（偏大即喂错形态）。同族：`dt_binding_check`/`dt-validate` rc 恒 0（#470/#471） | [138-checkpatch以文件参数喂mbox报假ERROR.md](sessions/138-checkpatch以文件参数喂mbox报假ERROR.md) |
| 139 | **#475** 跨发行版迁移后，任何「按接口名匹配」的等待逻辑都要复验：`net-selfheal.pre` 写死 Alpine 的 `wlan0`，Debian 侧叫 **`wlp1s0`** ⇒ 每轮启动**白等满 120 s**（静默降级、无失败单元）… | [139](sessions/139-等待网卡写死wlan0在Debian侧叫wlp1s0.md) |
| 140 | **#476** | ssh 'cat > /tmp/x && sh /tmp/x'` 会让脚本里的 `cat >` **抢同一份 stdin** ⇒ 目标被截成 **0 字节**。部署一律取 `out/stage-debian/…`，数据与脚本分两条通道 | [140-手工cat部署hook绕过stage.sh丢shebang与截断.md](sessions/140-手工cat部署hook绕过stage.sh丢shebang与截断.md) |
| 141 | **#477**「早期写 framebuffer 安全」是纯静态推理：`ModuleEntryPoint.S:32` 关 MMU + 该区是普通 DDR + SEC 无 SMMU ⇒ 判「安全」… | [141-早期写framebuffer静态说安全上机致命.md](sessions/141-早期写framebuffer静态说安全上机致命.md)  ⚠2026-11-01 勘误（#481）：那两发载荷从未被执行（脏 header）⇒「写 FB 致命」未获证实；本条只按「静态推理不足」引用。 |
| 142 | **#478** 投递前必须跑「系列自足性重放」：`checkpatch` 对**补丁形态**不敏感 —— 裸 `diff --git` 能一路绿灯但 `git am` 报「补丁格式探测失败」（≠内容不自足） ⇒ 正文：`sessions/142-series-selfcontained-replay-gate.md` |
| 143 | **#479** UEFI「交棒/不交棒」判据曾被 **boot image v0 header** 污染：同一份 gz 载荷字节只改 `os_version`/`ramdisk_addr`/`second_addr`/`dtb_*` 等遗留字段，`fastboot boot` 就从「0.05 s 内 `usb_read failed`（ABL 接受，≠执行）」翻成「**恰好 ~10.1 s 后 `Booting OKAY`**、USB 不断（ABL 拒绝）」。 | [143](sessions/143-UEFI交棒判据被boot-image-header污染.md) |
| 144 | **#480** ABL 跳转后 **~1–2 s 整机掉电**（`brk #1` 与 `b .` 自旋两臂表现完全相同、用户目视「过 logo 立刻掉电」）⇒ 掉电是系统层固定行为（候选 = ABL 跳转前 arm 的 boot watchdog 未被喂），**不是**载荷异常… | [144-ABL跳转后1-2秒整机掉电.md](sessions/144-ABL跳转后1-2秒整机掉电.md)  ⚠前提注（#482）：该 1–2 s 窗口内是否真进入载荷未证实；本条只描述「异类载荷→掉电」这一可复现现象。 |
| 145 | **#481** UEFI「交棒(HANDOFF)」**不等于**载荷被执行：`fastboot boot` 后其实有三种终态 —— ①拒（`Booting OKAY [10.1s]`，fastboot 仍应答）②复位回落（`usb_read failed`+USB 消失+**~20 s 后以 Android gadget 重现**）③**挂 logo**（同样消失但再也不回来，需断电）。 | [145](sessions/145-交棒不等于载荷被执行.md) |
| 146 | **#482** `fastboot boot` 的**接受/拒绝是非确定性的**：同一份未改动镜像（`423188a0…`）同 header 连发出现 HANDOFF / `Booting OKAY [10.145s]` / `Invalid Parameter` 三种结果，且与「另一槽是否 bootable」相关… | [146](sessions/146-fastboot-boot判定非确定性与槽位启动不可恢复态.md) |
| 147 | **#483** 「有 boot 分区备份」**≠** 可回滚：把 UEFI 载荷写进 `boot_b` 后设备只能进 fastboot，刷回原件 / 切槽 / 清 `misc` / 刷回原厂 `boot_a` / 断电全无效… | [147](sessions/147-有boot分区备份不等于可回滚.md) |
| 148 | **#484** 「只能进 fastboot」真根因 = **引导固件代次与 A/B 槽脱钩**（非 AVB/镜像/槽位属性）：本机**双代引导固件并存**（`*_a`+LUN1 = 259 原厂 UEFI `6.0.260611`… | [148](sessions/148-卡fastboot根因是引导固件代次与槽位脱钩.md) |
| 149 | **#485** `logfs` 八成为**工厂模板**：本机只有 **seg0** 自己写的，seg1–9 的 ECID 属另一台 12+256 机且与官方包 `logfs_ufs_8mb.bin` 9/10 段逐字节相同 ⇒ 判「历史正常启动」只能看 seg0 并核 ECID/容量（=11-01 事故报告 §4 误… | [148-卡fastboot根因是引导固件代次与槽位脱钩.md](sessions/148-卡fastboot根因是引导固件代次与槽位脱钩.md) |
| 150 | **#486** 本机 EDL loader **不放行 `peek`** ⇒ 「EDL 直读 DDR」不可用：`xbl_s_devprg_ns.melf` 的 Supported Functions 无 peek，`check_cmd` 直接拒，`rawxml` 手发两发亦空回包（loader 侧不实现）… | [150](sessions/150-EDL-peek本机loader不支持.md) |
| 151 | **#487** 改**非活动槽**的 A/B 属性不能用 `qbootctl -u a`（活动槽 b 时必报 `gpt_disk_commit: Invalid args`，改 a 需切 boot LUN）⇒ 用 `scripts/slot-attr.py set a --unbootable` 直写 LUN4 主/… | [151](sessions/151-槽属性直写LUN4与三窗口不被写.md) |
| 152 | **#488** 把「XBL 打印 `EUD Init`」当成「EUD 可用」是误判：`logfs` 10/10 段都有 `EUD Init`（工厂模板文本），但 `EUD wait` **0/10**、运行 DT 里 `qcom,eud` 节点 **0 个** ⇒ **0 次 probe**。 | [152](sessions/152-EUD-Init是XBL打印不是驱动probe.md) |
| 153 | **#489** | [153-共用ops表加钩子不等于本SoC可用.md](sessions/153-共用ops表加钩子不等于本SoC可用.md) <!-- created=2026-11-02, last=2026-11-02 --> |
| 154 | **#490** 「`Booting OKAY ~10.1 s`」也**不等于**载荷被执行到某一步：本轮把它拆成三层判据 —— ① ABL 层（`Sending` 1.4–1.9 s + `Booting OKAY 10.1 s`）= ABL 接受了镜像并跳了… | [157-UEFI载荷执行三层判据与两条通道边界.md](sessions/157-UEFI载荷执行三层判据与两条通道边界.md) |
| 155 | **#491** 早期可见性通道要按「能不能事后取证」分开选：**DDR 标记在本类场景已失效** —— 载荷跑过之后低 4 GiB 出现 ~1.9 GB `0xFF`（`0x82600000`–`0xf37fffff`，含三块 carveout 窗），把 shim 早写的 stage 页一起抹掉，读回恒 100%… | [157-UEFI载荷执行三层判据与两条通道边界.md](sessions/157-UEFI载荷执行三层判据与两条通道边界.md) |
| 156 | **#492** 本机 `splash_region` 的 DT 声明**不可当真**：`reserved-memory/splash_region` 写 `0xFC800000/0x02B00000`（43 MiB），但**只有前 ~448 KiB 可安全写**… | [157-UEFI载荷执行三层判据与两条通道边界.md](sessions/157-UEFI载荷执行三层判据与两条通道边界.md) |
| 157 | **#493** **`[P11]` 不是「已交给 DXE Core」**：`LoadDxeCoreFromFv()` 把控制交给 DxeCore 后**永不返回**，所以屏上出现 `[P11]` = 它**返回了**… | [2026-11-04-UEFI-DxeCore从未启动.md](sessions/2026-11-04-UEFI-DxeCore从未启动.md) |
| 158 | **#494** 构建脚本会**静默打包上一轮旧 FD**：`build_uefi.py` 编译失败（如 `-Werror` 撞到插桩里用了后置定义的函数）仍可能返回 0，脚本只检查 `FD` 是否存在 ⇒ 上一轮的 FD 被当成新产物上机，白烧一发。 | [2026-11-04-UEFI-DxeCore从未启动.md](sessions/2026-11-04-UEFI-DxeCore从未启动.md) |
| 159 | **#495** | [2026-11-04-UEFI-DxeCore从未启动.md](sessions/2026-11-04-UEFI-DxeCore从未启动.md) |
| 160 | **#496** 屏上串口是唯一通道时，**一次输出必须塞进一屏**：`SCALE_FACTOR=3` 只有 75 列 × 50 行，超出就滚屏、第一屏证据直接丢（本轮为此白烧一发）。 | [2026-11-04-UEFI-DxeCore从未启动.md](sessions/2026-11-04-UEFI-DxeCore从未启动.md) |
| 161 | **#497** 头字段只给引导器用，自己的代码必须取构建期常量：repack 把 `image_size` 改写成载荷真实长度（`0x400308`），BootShim 又拿同一字段当拷贝长度且用等值比较判剩余 ⇒ 首轮即落「完成」分支，**只拷了 1 MiB**，下游表现为「LZMA 段解码失败」… | [2026-11-04-bootshim-拷贝长度取自被改写头字段.md](sessions/161-bootshim-拷贝长度取自被改写头字段.md) <!-- created=2026-11-04, last=2026-11-04 --> |
| 162 | **#498** 屏满之后**任何带 `\n` 的屏上打印都会二次异常**：RELEASE 下 `DefaultExceptionHandler` 只剩「第一行 + `ConOut->OutputString`」两条有效路径，`DEBUG()` 全被编掉… | [162](sessions/162-UEFI进DXE之后的取证纪律.md) |
| 163 | **#499** 设备 `Binaries/` 里的**预编译 `ArmPkg/*.efi + .inf`** 会让源码补丁对未来运行时无效（FDF 的 `INF ArmPkg/Drivers/CpuDxe/CpuDxe.inf` 解析到预编译件，`--clean` 也不重建）。 | [162-UEFI进DXE之后的取证纪律.md](sessions/162-UEFI进DXE之后的取证纪律.md) |
| 164 | **#500** ramoops/pstore **不能**跨 `fastboot boot`→UEFI→`fastboot reboot` 取证：在机 DT 只有 4 MiB（build 树是 8 MiB，布局假设全错），实测回 Linux 后 `/sys/fs/pstore/` 全空（连上一 boot 的内核 console 都没有），`/dev/mem` 又被 `STRICT_DEVMEM` 挡。 | [162-UEFI进DXE之后的取证纪律.md](sessions/162-UEFI进DXE之后的取证纪律.md) |
| 165 | **#501** 构建两坑：`uefi-build-variant.sh --patch` 必须**绝对路径**（脚本会 `cd $REPO`）… | [162-UEFI进DXE之后的取证纪律.md](sessions/162-UEFI进DXE之后的取证纪律.md) |
| 166 | **#502** 进 DXE 之后**只留标记不够**：RELEASE 下 `DEBUG()` 全空、屏一刷早先标记全丢。 | [162-UEFI进DXE之后的取证纪律.md](sessions/162-UEFI进DXE之后的取证纪律.md) |
| 167 | **#503** | [163-UEFI-FV内APPLICATION不会被dispatcher启动.md](sessions/163-UEFI-FV内APPLICATION不会被dispatcher启动.md) <!-- created=2026-11-04, last=2026-11-04 --> |
| 168 | **#506** R7 的 `DxeMain.c` 补丁把 `gST->ConOut->OutputString` 换成 no-op 后，**所有 `AsciiPrint`/`Print`/`DEBUG` 都不再上屏**… | [162-UEFI进DXE之后的取证纪律.md](sessions/162-UEFI进DXE之后的取证纪律.md) <!-- created=2026-11-04, last=2026-11-04 --> |
| 169 | **#507** 这棵树 AVB 是**编译期关闭**的：`GetAVBVersion()` 反汇编为 `ret i32 0`（`VERIFIED_BOOT/_2/_LE` 全 0）⇒ `LoadImageAndAuthVB2`/`avb_slot_verify` 整段被删。 | [162-UEFI进DXE之后的取证纪律.md](sessions/162-UEFI进DXE之后的取证纪律.md) <!-- created=2026-11-04, last=2026-11-04 --> |
| 170 | **#508** noauth 路径把**整个 dtbo 分区**当镜像：`dtbo_b` 32 MiB > `DTBO_MAX_SIZE_ALLOWED`(24 MiB) 且内容全 0 ⇒ `EFI_OUT_OF_RESOURCES` 被改写成 `EFI_LOAD_ERROR`，`fastboot continue`/`boot` 都报 "Load Error"。 | [162-UEFI进DXE之后的取证纪律.md](sessions/162-UEFI进DXE之后的取证纪律.md) <!-- created=2026-11-04, last=2026-11-04 --> |
| 171 | **#509** 掉电三种损坏形态同机并发：① **源码 0 字节**（`git status` 只显示 `M`，`git diff --stat` 才暴露「整文件删除」）… | [164-断电零字节与UEFI构建不可复现.md](sessions/164-断电零字节与UEFI构建不可复现.md) <!-- created=2026-11-05, last=2026-11-05 --> |
| 172 | **#510** | [164-断电零字节与UEFI构建不可复现.md](sessions/164-断电零字节与UEFI构建不可复现.md) <!-- created=2026-11-05, last=2026-11-05 --> |
| 173 | **#511** 屏上 / NV 两条取证通道同时不可用时，第四条通道 = **把标记回传给宿主**：fastboot 命令处理里 `AsciiSPrint` 进 `Resp` 再 `FastbootFail()`，宿主读 `diag st=%r last=[%a]` 即知停在哪一阶段。 | [164-断电零字节与UEFI构建不可复现.md](sessions/164-断电零字节与UEFI构建不可复现.md) <!-- created=2026-11-05, last=2026-11-05 --> |
| 174 | **#512** 静默位翻转还有两形态（长度/mtime 都不变）：④ **git pack 校验和不符**（`git diff` 偶发 `inflate: data stream error`，`fsck --connectivity-only` 查不出，必须 `fsck --full`）… | [165-静默位翻转两形态与sha基线制度.md](sessions/165-静默位翻转两形态与sha基线制度.md) <!-- created=2026-11-05, last=2026-11-05 -->
| 175 | **#513** 「读到错数据」≠「文件坏了」：本机实测页缓存副本含翻转字节（`out/boot-elden-vk158.img` 普通读 `932ea232…` vs `dd iflag=direct` `b882abcd…`=基线… | [166-页缓存位翻转与O_DIRECT校验纪律.md](sessions/166-页缓存位翻转与O_DIRECT校验纪律.md) <!-- created=2026-11-05, last=2026-11-05 -->
| 176 | **#514** 探针判**全局变量**=必失效：`VS_STOP(n)` 判的 `SbStopStage` 唯一赋值点在 `BootLinux()`，而 `LoadImageAndAuth()` 先被调用 ⇒ 恒 `-1`，10 发实验全等于对照组（窗口结论作废）。 | [167-探针全局跨命令残留与屏显写穿与假回话.md](sessions/167-探针全局跨命令残留与屏显写穿与假回话.md) |
| 177 | **#515** 屏上调试输出会**自己写穿帧缓冲**：`splash_region` 声明 43 MiB 但只有前 ~448 KiB 可写（#492），`SCALE_FACTOR 3` 下一行文字 = 36 像素行 = **274 176 B** ⇒ 只装 ~1.6 行 ⇒ 「17 回话、18 崩」的真因是调试打印，不是随机崩溃。 | [167-探针全局跨命令残留与屏显写穿与假回话.md](sessions/167-探针全局跨命令残留与屏显写穿与假回话.md) |
| 178 | **#516** `fastboot boot <本地不存在的文件>` 同样 rc=1 ⇒ 被「rc=1 即回话」的判据读成**设备回话**（实测 5 档全假 REPLY，`elapsed=0`/`marker=-`）。 | [167-探针全局跨命令残留与屏显写穿与假回话.md](sessions/167-探针全局跨命令残留与屏显写穿与假回话.md) |
| 179 | **#517** 「只测可达」的等待 = **假成功**：`cycle.sh --wait` / `flash-b.sh` / `kexec-boot.sh` 旧判据都是 `ping` 或 `ssh true` 通就算「新系统起来了」，而复位/`kexec -e` 后头几百毫秒**旧系统仍在正常应答** ⇒ 脚本立刻 `up (~0s)` 并继续读版本/置槽标志，结论建立在「没重启的机器」上。 | [168-等待判据假成功与探针引号与缓存撞布局门.md](sessions/168-等待判据假成功与探针引号与缓存撞布局门.md) |
| 180 | **#518** 探针串里 `$( )` 用**双引号** ⇒ 在**主机**展开：`lib-boot-ready.sh` 的 `probe="echo up=$(cut -d. -f1 /proc/uptime)"` 让远端收到常量 `up=1769`（主机 uptime）⇒ `BOOT_READY_MIN_UPTIME=1200` 的闸门在 uptime=600 的设备上**静默放行**。 | [168-等待判据假成功与探针引号与缓存撞布局门.md](sessions/168-等待判据假成功与探针引号与缓存撞布局门.md) |
| 181 | **#519** 工具缓存落 `$ROOT/.cache/` ⇒ **撞 §14 布局门**：`check-layout.sh` 把 `.cache` 判成「顶层条目未登记」= FAIL，工具自己把门禁弄红，清理时还会被当工作区目录。 | [168-等待判据假成功与探针引号与缓存撞布局门.md](sessions/168-等待判据假成功与探针引号与缓存撞布局门.md) |
| 182 | **#520** 「对全仓文本做引用统计」的工具把自己**输出**的文件算成语料 ⇒ 第二跑起**自证清白**：`static-scan.py --inventory` 的表 `versions/scripts-inventory.tsv` 入库后，表里每行都含某脚本 basename ⇒ 318 个入口全被判 `LIVE`（真值 264）。 | [sessions/169-清单工具自吞语料与整目录忽略失效.md](sessions/169-清单工具自吞语料与整目录忽略失效.md) |
| 183 | **#521** `.gitignore` 写 `/dir/`（尾斜杠整目录忽略）会让后面的 `!/dir/file` **静默失效**：`tools/` 长期整个不在版本控制里，却同时被 `RESOURCES`/`layout.tsv` 登记成 track ⇒ 2026-10-17 换机丢了自研 boot v2 打包器（只剩补做的 `scripts/mkbootimg.py`）。 | [sessions/169-清单工具自吞语料与整目录忽略失效.md](sessions/169-清单工具自吞语料与整目录忽略失效.md) |
| 184 | **#522** 「探针模式开关」漏掉同路径上的旧诊断写 ⇒ `sbprobe=3`（契约：完全不上屏）**实际仍写帧缓冲**：开关只改了 `SbVProbe`/`SbBootProbe`，R15 时代加在 `FindBootableSlot` `out:` 里的无条件 `SerialPortWrite` 没纳入 ⇒ 「34 回话 / 27 崩」被指成 `MarkPtnActive()` 崩，但也等价于「自己的诊断打印写穿屏」。 | [sessions/170-探针模式开关遗漏旧诊断写.md](sessions/170-探针模式开关遗漏旧诊断写.md) |
| 185 | **#523** `ExitBootServices` 之后**宿主判据天然失效**：`ShutdownUefiBootServices()` 拆掉 USB 设备栈 ⇒ 标记回不了宿主，屏上刷 `Usbfn is not enabled`（仍枚举、getvar 无应答）。 | [sessions/171-ExitBootServices后宿主判据失效与固件会话污染.md](sessions/171-ExitBootServices后宿主判据失效与固件会话污染.md) |
| 186 | **#524** 「诊断模式能过」**不能**外推到「真启动能过」：`CmdBoot` 两条分支差 `FastbootOkay()` / `FastbootUsbDeviceStop()` / `ResetBootDevImage()`，且诊断件为塞 token 会**前缀覆写 cmdline**（`root=`/`console=` 全丢）。 | [sessions/172-诊断模式与真启动不是同一条路径.md](sessions/172-诊断模式与真启动不是同一条路径.md) |
| 187 | **#525** Linux→ABL 的 `eldroid-bootctl reboot bootloader`（Alpine 期件，现根已无此件/无 `python3`）偶发卡死关机路径… | [173-reboot-bootloader卡死Linux与ABL写槽位retry.md](sessions/173-reboot-bootloader卡死Linux与ABL写槽位retry.md) |
| 188 | **#526** `SbProbeMode` 被 `LoadImageAndAuth()` 入口**无条件**重置为 0，覆盖掉"默认静默 3" ⇒ 真启动件被自己的探针写屏搞崩（11-06 傍晚的「跳进堆/`MarkPtnActive`/`FastbootUsbDeviceStop`」三条归因全部作废）… | [174-探针模式被运行期重置为0导致真启动必崩.md](sessions/174-探针模式被运行期重置为0导致真启动必崩.md) |
| 189 | **#527** | [uefi-flt-attribution-20261106.md](../reports/uefi-flt-attribution-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 190 | **#528** | [uefi-flt-attribution-20261106.md](../reports/uefi-flt-attribution-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 191 | **#529** 异常归因行必须带 **`ESR` + `FAR`**：本轮 R17 只打了 `pc/img/base/size/off`，正好缺「写穿（FAR 落在 splash 越界处）vs 野指针（FAR 在别处）」的判别依据，只能重启一轮补打。 | [uefi-flt-attribution-20261106.md](../reports/uefi-flt-attribution-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 192 | **#530** | [uefi-flt-attribution-20261106.md](../reports/uefi-flt-attribution-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 193 | **#531** | [uefi-flt-attribution-20261106.md](../reports/uefi-flt-attribution-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 194 | **#532** | [uefi-eb-and-ddr-20261106.md](../reports/uefi-eb-and-ddr-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 195 | **#533** | [uefi-eb-and-ddr-20261106.md](../reports/uefi-eb-and-ddr-20261106.md) <!-- created=2026-11-06, last=2026-11-06 archived=2026-11-14 --> |
| 196 | **#534** 屏显「自检打印」会自己刷爆屏：**每个 DXE 映像各自链接一份 `FrameBufferSerialPortLib`，静态量互不共享** ⇒ 把 `[F] geom/len/stride` 三行写进 `SerialPortInitialize()` 后，加载多少驱动就重复多少遍，整屏被自己的探针吃光… | [175-屏显自检刷屏与logfs通道四坑.md](sessions/175-屏显自检刷屏与logfs通道四坑.md) <!-- created=2026-11-06, last=2026-11-06 --> |
| 197 | **#535** | [175-屏显自检刷屏与logfs通道四坑.md](sessions/175-屏显自检刷屏与logfs通道四坑.md) <!-- created=2026-11-06, last=2026-11-06 --> |
| 198 | **#536** 需要**跨模块/跨阶段共享**的调试状态不能放库静态量，放**固定物理地址**：环形日志放 `0xE3F80000`（32 KiB，头 `Magic/Size/Head/Total`，与 1 MiB 黑匣子窗同段、`R24` 已登记 Reserved+WRITE_BACK_XN）⇒ 任何模块的 `SerialPortWrite` 写同一环。 | [175-屏显自检刷屏与logfs通道四坑.md](sessions/175-屏显自检刷屏与logfs通道四坑.md) <!-- created=2026-11-06, last=2026-11-06 --> |
| 199 | **#537** fastboot 两条硬限制：响应缓冲只有 `MAX_RSP_SIZE=64`（载荷被截断，客户端只显示 `OKAY`）… | [175-屏显自检刷屏与logfs通道四坑.md](sessions/175-屏显自检刷屏与logfs通道四坑.md) <!-- created=2026-11-06, last=2026-11-06 --> |
| 200 | **#543** 「EB 之后专用」的 NoBs 转储链里**仍在调 boot services**：`SbDumpLogNoBs()` 两次 `AllocatePool`/`FreePool`、`SbWriteLogWindowNoBs()` 又一次 ⇒ EB 后 `gBS+0x40`(AllocatePool) 取… | [175-屏显自检刷屏与logfs通道四坑.md](sessions/175-屏显自检刷屏与logfs通道四坑.md) <!-- created=2026-11-07, last=2026-11-07 --> |
| 201 | **#544** 工作区文件被**静默改坏**而 `git status` 仍报干净：git index 用 `mtime+size` 判改没改，长度与 mtime 都不变的就地损坏会被直接跳过（`git fsck`/`git cat-file` 也都正常，`git checkout --` 还不重写它）⇒ 构建报「语… | [175-屏显自检刷屏与logfs通道四坑.md](sessions/175-屏显自检刷屏与logfs通道四坑.md) <!-- created=2026-11-07, last=2026-11-07 --> |
| 202 | **#545** | [176-补丁栈静默回滚失败与子模块CRLF.md](sessions/176-补丁栈静默回滚失败与子模块CRLF.md) <!-- created=2026-11-07, last=2026-11-07 --> |
| 203 | **#546** `ExitBootServices()` 之后**缓存的 `BlkIo` 协议实例已失效**：`BlkIo->WriteBlocks` 读出 0 ⇒ `blr 0` ⇒ `pc=0` IABT（p45 实测：`x3=0x4000`、`x4`=静态缓冲、`x9=[BlkIo+0x20]`=0… | [177-EB后BlkIo不可用与arm64外模ARCH.md](sessions/177-EB后BlkIo不可用与arm64外模ARCH.md) <!-- created=2026-11-07, last=2026-11-07 --> |
| 204 | **#547** UEFI 路径的内核 cmdline 来自 **`boot_b` 分区头部**，不是 `fastboot boot` 送进去的 UEFI 载荷的命令行 ⇒ `sbstop=N`/`sbprobe=N` 这类令牌走 UEFI 时**一律无效**（改行为要改 `boot_b` 或 UEFI 代码）… | [177-EB后BlkIo不可用与arm64外模ARCH.md](sessions/177-EB后BlkIo不可用与arm64外模ARCH.md) <!-- created=2026-11-07, last=2026-11-07 --> |
| 205 | **#548** `TASKS` §1 状态格里只要出现 `✅`（哪怕只是叙述「已打通」）就会被 `check-progress-counts.sh` 判成完成（它按 emoji 优先级取，不看位置）⇒ 完成度静默 +1、与 §0 写的数字打架… | [178-TASKS状态格内对勾翻转机器计数.md](sessions/178-TASKS状态格内对勾翻转机器计数.md) <!-- created=2026-11-07, last=2026-11-07 --> |
| 206 | **#549** 认设备只认 **`fastboot getvar serialno` / 内核 `androidboot.serialno`** —— **USB gadget 的 iSerialNumber 是硬编码常量 `HA2CB1KY`**（`rootfs/usb-gadget:37`），同型号多台机、同一个… | [179-判据归属与易失证据的误判.md](sessions/179-判据归属与易失证据的误判.md) <!-- created=2026-11-07, last=2026-11-07 --> |
| 207 | **#550** 判「UEFI 交棒的内核到底有没有起」用三条**持久**通道，别用屏/USB：内核 `/proc/cmdline` 有没有 `elden_bootpath=uefi`、`/sys/fs/pstore/` 是否空（空 = 连 printk 都没跑到）、`journalctl --list-boots` 每次尝试是否只多一条。 | [180-环行截断与内核是否起的三条持久判据.md](sessions/180-环行截断与内核是否起的三条持久判据.md) <!-- created=2026-11-07, last=2026-11-07 --> |
| 208 | **#551** | [181-交棒成立的判据与UEFI自开的硬件看门狗.md](sessions/181-交棒成立的判据与UEFI自开的硬件看门狗.md) <!-- created=2026-11-07, last=2026-11-07 --> |
| 209 | **#552** 交棒后 ~4 s 硬复位的**三路证伪**：UEFI 标准 arch protocol `SetTimerPeriod(0)` 关成功没用… | [182-UEFI看门狗三路证伪与复位形态.md](sessions/182-UEFI看门狗三路证伪与复位形态.md) <!-- created=2026-11-07, last=2026-11-07 --> |
| 210 | **#553** UEFI 里**盲探 MMIO**：一次读多个字 + 一次 `AsciiSPrint` ⇒ 任一字外部中止就整行值全丢（p56 实证）… | [183-UEFI盲探MMIO的中止与丢值.md](sessions/183-UEFI盲探MMIO的中止与丢值.md) <!-- created=2026-11-07, last=2026-11-07 --> |
| 211 | **#554** UEFI 间接引导「交棒后 ~4 s 整机硬复位」的**真因** = `SdccDxe` 在 `fastboot boot` 路径上初始化了 SD 主控（`8804000.mmc`）却没在交棒前收尾 ⇒ 内核接手后 `mmc0: ADMA error` +… | [184-UEFI间接引导真因SdccDxe抢SD主控.md](sessions/184-UEFI间接引导真因SdccDxe抢SD主控.md) <!-- created=2026-11-07, last=2026-11-07 --> |
| 212 | **#555** | [185-UEFI引导下cmdline的serialno不是Lenovo-SN.md](sessions/185-UEFI引导下cmdline的serialno不是Lenovo-SN.md) <!-- created=2026-11-07, last=2026-11-07 --> |
| 213 | **#556** | [186-GRUB造件三坑与判据通道自验.md](sessions/186-GRUB造件三坑与判据通道自验.md) <!-- created=2026-11-08, last=2026-11-08 --> |
| 217 | **#560** 本机 GRUB 的 `set timeout=N` **不自动推进**（停在菜单直到按键），表现为「设备没反应」而非挂死… | [188-路线B首试判不出来与早退漏填Pname.md](sessions/188-路线B首试判不出来与早退漏填Pname.md) <!-- created=2026-11-08, last=2026-11-08 --> |
| 218 | **#561** | [188-路线B首试判不出来与早退漏填Pname.md](sessions/188-路线B首试判不出来与早退漏填Pname.md) <!-- created=2026-11-08, last=2026-11-08 --> |
| 219 | **#562** | [188-路线B首试判不出来与早退漏填Pname.md](sessions/188-路线B首试判不出来与早退漏填Pname.md) <!-- created=2026-11-08, last=2026-11-08 --> |
| 220 | **#565** 本树 `LinuxLoader.c:295` 把 `BootIntoFastboot = TRUE` **写死**（`GetKeyPress` 段被注释后留下的裸赋值）⇒ `fastboot boot` 起的 UEFI 件永远跳过 `LoadImageAndAuth`/`BootLinux`… | [189-ESPfirst打通的三个坑.md](sessions/189-ESPfirst打通的三个坑.md) <!-- created=2026-11-08, last=2026-11-08 --> |
| 221 | **#566** 本平台 `extra_cmdline` 在 boot.img 头 **608**（Mu 用 `UINT32 id[8]`，AOSP 是 584），但 Mu **不会**把它拼进内核 cmdline ⇒ 判据令牌必须写**主 cmdline**（偏移 64，512 B 内），写完核对… | [189-ESPfirst打通的三个坑.md](sessions/189-ESPfirst打通的三个坑.md) <!-- created=2026-11-08, last=2026-11-08 --> |
| 222 | **#567** 面板（`SerialPortWrite`）不是可靠证据通道（同一份件有时出字、有时 `ASSERT String.c +37` 掉电）… | [189-ESPfirst打通的三个坑.md](sessions/189-ESPfirst打通的三个坑.md) <!-- created=2026-11-08, last=2026-11-08 --> |
| 223 | **#568 + #636**（2026-11-12 补登）「某条启动路径不充电」先别怀疑驱动没加载：`STATUS=Charging` 是 ADSP 状态位，**不等于**有净电流… | [192-启动形态对比与充电净电流判据.md](sessions/192-启动形态对比与充电净电流判据.md) <!-- created=2026-11-08, last=2026-11-09 --> |
| 224 | **#569** | [190-ESP日志存在即崩-Fat空指针与rehook漏挂.md](sessions/190-ESP日志存在即崩-Fat空指针与rehook漏挂.md) <!-- created=2026-11-08, last=2026-11-08 --> |
| 225 | **#570** | [190-ESP日志存在即崩-Fat空指针与rehook漏挂.md](sessions/190-ESP日志存在即崩-Fat空指针与rehook漏挂.md) <!-- created=2026-11-08, last=2026-11-08 --> |
| 226 | **#571** 同一份 Mu 固件：`fastboot boot` 形态下 `SimpleFileSystem=8`（`[K] esp fs=8`），从 `boot_a` flash 启动时只有 **1**（`[K] esp fs=1` → `esp none` → 回退 FV loader 去读 `boot_a`（=固件本身）当内核 → 必失败）。 | [191-UEFI落地两形态差异与槽自动回退.md](sessions/191-UEFI落地两形态差异与槽自动回退.md) <!-- created=2026-11-08, last=2026-11-08 --> |
| 227 | **#572** ABL 槽回退会自动兜住「`boot_a` 装了起不来的东西」：`slot-retry-count:a` 减到 **6** 即置 `slot-unbootable:a=yes` 并切 `_b`（`slot-successful:b=yes`），无需人工救砖… | [191-UEFI落地两形态差异与槽自动回退.md](sessions/191-UEFI落地两形态差异与槽自动回退.md) <!-- created=2026-11-08, last=2026-11-08 --> |
| 228 | **#573** `zram-tools` 的 `/etc/default/zramswap` 写 `ALGO=lz4`，但内核只开了 LZO 后端（`CONFIG_ZRAM_BACKEND_LZ4` 未设）⇒ **静默回退 `lzo-rle`，service 仍 `success`**… | [05-设备上装包环境.md](sessions/05-设备上装包环境.md) <!-- created=2026-11-09, last=2026-11-09 --> |
| 229 | **#574** Mu 树是**单提交浅克隆**（`.git/shallow`）+ 活线 loader 改动**只在工作区** ⇒ R55→R65 每一代 `Loader-*.efi` 曾经整体不可再生（`patches/uefi/` 只有 FD 侧 R54/R55/R56/R61/R62）。 | [574-Mu浅克隆-loader源码只在工作区.md](sessions/574-Mu浅克隆-loader源码只在工作区.md) <!-- created=2026-11-09, last=2026-11-09 --> |
| 230 | **#575** | [575-logfs环形窗口挤掉最早行-dd读回少算尾块.md](sessions/575-logfs环形窗口挤掉最早行-dd读回少算尾块.md) <!-- created=2026-11-09, last=2026-11-09 --> |
| 231 | **#576** `fcitx5-configtool` 只是薄壳，真 UI 在 **`fcitx5-config-qt`**（连带 KF6 依赖）⇒ 只装前者时「点配置图标没反应、无进程留下」；GUI 类包要按它实际启动的进程名去装 | [05-设备上装包环境.md](sessions/05-设备上装包环境.md) <!-- created=2026-11-09, last=2026-11-09 --> |
| 232 | **#577** `gtk4-layer-shell` 在 Python 进程里必须 `LD_PRELOAD=/usr/lib/aarch64-linux-gnu/libgtk4-layer-shell.so.0`（无 `-dev` 时没有 `.so` 链接），否则 `is_layer_window()` 恒 Fals… | [05-设备上装包环境.md](sessions/05-设备上装包环境.md) <!-- created=2026-11-09, last=2026-11-09 --> |
| 233 | **#578** Phosh/phoc **没有 SNI 托盘** ⇒ fcitx5 图标永不显示… | [05-设备上装包环境.md](sessions/05-设备上装包环境.md) <!-- created=2026-11-09, last=2026-11-09 --> |
| 234 | **#579** | [uefi-p62-r63-fastboot-trial-20261109.md](../reports/uefi-p62-r63-fastboot-trial-20261109.md) <!-- created=2026-11-09, last=2026-11-09 archived=2026-11-14 --> |
| 235 | **#580** ** `logfs` 记录**只由 FV 内 `LinuxLoader` 写**（`LinuxLoader.c` 入口 `SbDumpLog("entry")` + `BootLinux()` 的 `"preeb"`，`patches/uefi/20261106R31`），BdsDxe 自己不写 ⇒ ⇒ 正文：`../reports/uefi-p62-r63-fastboot-trial-20261109.md` | <!-- archived=2026-11-14 -->
| 236 | **#581** | [uefi-p62-r63-fastboot-trial-20261109.md](../reports/uefi-p62-r63-fastboot-trial-20261109.md) <!-- created=2026-11-09, last=2026-11-09 archived=2026-11-14 --> |
| 237 | **#582** | [uefi-p62-r63-fastboot-trial-20261109.md](../reports/uefi-p62-r63-fastboot-trial-20261109.md) <!-- created=2026-11-09, last=2026-11-09 archived=2026-11-14 --> |
| 238 | **#583** | grep -qx $SER` 再发 getvar，否则记 `alive=gone` | [uefi-p62-r63-fastboot-trial-20261109.md](../reports/uefi-p62-r63-fastboot-trial-20261109.md) <!-- created=2026-11-09, last=2026-11-09 archived=2026-11-14 --> |
| 239 | **#584** ** 「设备明明在 fastboot，脚本/agent 却看不到」= **`fastboot … | grep -q`（或 `| head`/`| tail`）把 SIGPIPE 送回 fastboot 客户端**，打断设备侧 bulk 通道 ⇒ 之后 `fastboot devices` 空、`g… —— 结论与判据见正文（[专题报告](../reports/uefi-p62-r63-fastboot-trial-20261109.md)） | <!-- archived=2026-11-14 -->
| 240 | **#585** ** 「ssh+fastboot 复合命令整条挂住、timeout 失效」的挂点在**开头裸 ssh**，不是 fastboot —— 结论与判据见正文（[专题报告](../reports/tooling-hang-investigation-20261109.md)） | <!-- archived=2026-11-14 -->
| 241 | **#586** 「落盘信标读到 `st=8`」**不能**证明「这一发跑到了 8」：R66 信标把检查点写到**固定 LBA**（logfs 最后 16 KiB 记录区第 2 块）且内容只含 `st`/`tag` ⇒ 上一发留下的字节与这一发完全相同，两次 dump 逐字节一致。 | [uefi-p63-p66-beacon-20261109.md](../reports/uefi-p63-p66-beacon-20261109.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 242 | **#587** | [beacon-recheck-20261110.md](../reports/beacon-recheck-20261110.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 243 | **#588** | [uefi-p63-p66-beacon-20261109.md](../reports/uefi-p63-p66-beacon-20261109.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 244 | **#589** ** **无条件检查点不能当分支判据** —— 结论与判据见正文（[专题报告](../reports/beacon-recheck-20261110.md)） | <!-- archived=2026-11-14 -->
| 245 | **#590** ** 两件「静默挂死/静默消失」工具坑（2026-11-10 实测，挂 50 min、零输出） —— 结论与判据见正文（[专题报告](../reports/uefi-p63-p66-beacon-20261109.md)） | <!-- archived=2026-11-14 -->
| 246 | **#591** | [uefi-p67-flash-trial-20261110.md](../reports/uefi-p67-flash-trial-20261110.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 247 | **#592** | [uefi-p67-flash-trial-20261110.md](../reports/uefi-p67-flash-trial-20261110.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 248 | **#593** **计时判据只能作正控，不能作反证**：给 PrePi 加 25 s 停留（R70），`fastboot boot` 形态 54.5 s→128.7 s（+74.3 s≈3×25，仪器成立），flashed 形态 28.9 s→28.8 s（+0 s）。 | [uefi-p69-flashed-and-vbmeta-20261110.md](../reports/uefi-p69-flashed-and-vbmeta-20261110.md) <!-- created=2026-11-10, last=2026-11-10 --> |
| 249 | **#594** **logfs 看不到失败那一发，且恢复动作会覆盖它**：每发只有 slot0（前 64 KiB）变化，内容是**成功 `_b`** 的记录… | [uefi-p69-flashed-and-vbmeta-20261110.md](../reports/uefi-p69-flashed-and-vbmeta-20261110.md) <!-- created=2026-11-10, last=2026-11-10 --> |
| 250 | **#595** | [uefi-p69-flashed-and-vbmeta-20261110.md](../reports/uefi-p69-flashed-and-vbmeta-20261110.md) <!-- created=2026-11-10, last=2026-11-10 --> |
| 251 | **#596** | [uefi-p69-flashed-and-vbmeta-20261110.md](../reports/uefi-p69-flashed-and-vbmeta-20261110.md) <!-- created=2026-11-10, last=2026-11-10 --> |
| 252 | **#597** **读 logfs 前先数条数+看固件版本**：本轮早先把 p67 的 8 MiB 数成「2 条记录、`[3806]`/`[12984]` 同一次启动、中间 9 s 空窗」并写进报告… | [uefi-p69-flashed-and-vbmeta-20261110.md](../reports/uefi-p69-flashed-and-vbmeta-20261110.md) <!-- created=2026-11-10, last=2026-11-10 --> |
| 253 | **#598** | [193-flashed判据五坑与vbmeta分支.md](sessions/193-flashed判据五坑与vbmeta分支.md) <!-- created=2026-11-10, last=2026-11-10 --> |
| 254 | **#599** | [193-flashed判据五坑与vbmeta分支.md](sessions/193-flashed判据五坑与vbmeta分支.md) <!-- created=2026-11-10, last=2026-11-10 --> |
| 255 | **#600 ★同一份镜像 `_a` 起不来、`_b` 起得来 ⇒ 先看 `dtbo_a`（原厂 DTBO overlay 被合进我们的 DTB）**：清 `dtbo_a` 全 0 后同件 34 s（RAM）/ 27 s（flashed）就起… | [194-dtbo_a是a槽卡logo的真根因.md](sessions/194-dtbo_a是a槽卡logo的真根因.md) <!-- created=2026-11-10, last=2026-11-10 --> |
| 256 | **#601 判「从哪个槽、哪份件起的」不能用 `androidboot.slot_suffix`**：我们的 `boot.img` 头里烤死 `_b`，ABL 对 Linux 件不追加自己的 suffix ⇒ 从 `boot_a` 起仍只显示 `_b`（害我误判一次）。 | [194-dtbo_a是a槽卡logo的真根因.md](sessions/194-dtbo_a是a槽卡logo的真根因.md) <!-- created=2026-11-10, last=2026-11-10 --> |
| 257 | **#602 `logfs` 对最近的启动根本不再写**：失败发与成功 `_b` 启动前后 sha 完全相同（`9e614b36…`）⇒ `#594/#597` 的「信标未变 ⇒ 没跑到」不成立。 | [194-dtbo_a是a槽卡logo的真根因.md](sessions/194-dtbo_a是a槽卡logo的真根因.md) <!-- created=2026-11-10, last=2026-11-10 --> |
| 258 | **#558** GRUB 起来了、内核 PE 也被 `LoadImage` 了，但**走 EFI-stub 的内核在本平台 `ExitBootServices` 后立即死**，四条取证通道同时静默（面板无输出：`CONFIG_SYSFB_SIMPLEFB` 未开… | [195-GRUB起来了但EFI-stub交接死在本平台.md](sessions/195-GRUB起来了但EFI-stub交接死在本平台.md) <!-- created=2026-11-08, last=2026-11-10 --> |
| 259 | **#603 判「容器有没有网」不能用 `ping` / `resolv.conf`**：校园网 ICMP 出站被拦 ⇒ 宿主自己 `ping 8.8.8.8` 也是 100% loss，容器跟着「不通」… | [droidloom-feasibility-20261110.md](../reports/droidloom-feasibility-20261110.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 260 | **#604** 合成器缺 `wp_linux_drm_syncobj_manager_v1` 时先查「谁没广告」，别先怪内核/驱动** —— 结论与判据见正文（[专题报告](../reports/droidloom-feasibility-20261110.md)） | <!-- archived=2026-11-14 -->
| 261 | **#605 `make olddefconfig` 删 `CONFIG_ARCH_QCOM` 的旧坑已不复现，但验证方式要换** | [droidloom-feasibility-20261110.md](../reports/droidloom-feasibility-20261110.md) <!-- created=2026-11-10, last=2026-11-10 archived=2026-11-14 --> |
| 262 | **#606** 判「合成器支不支持 `linux-drm-syncobj`」别去编 phoc，先起一个 headless wlroots** —— 结论与判据见正文（[专题报告](../reports/droidloom-feasibility-20261110.md)） | <!-- archived=2026-11-14 -->
| 263 | **#607** 内核 LOCALVERSION 一改，设备上整棵模块树就“消失”，症状会伪装成「GPU/显示坏了」** —— 结论与判据见正文（[专题报告](../reports/droidloom-feasibility-20261110.md)） | <!-- archived=2026-11-14 -->
| 264 | **#608** droidloom 在本 rootfs 上过不了它的“祖先目录必须 root:root 且不可组写”契约** —— 结论与判据见正文（[专题报告](../reports/droidloom-feasibility-20261110.md)） | <!-- archived=2026-11-14 -->
| 265 | **#609** 给合成器补 `linux-drm-syncobj-v1` 时 `drm_fd` 必须有值 —— 结论与判据见正文（[专题报告](../reports/droidloom-l2-phoc-syncobj-20261111.md)） |
| 266 | **#610** phoc 主机侧构建的三个硬坑** —— 结论与判据见正文（[专题报告](../reports/droidloom-l2-phoc-syncobj-20261111.md)） |
| 267 | **#611 跑构建目录里的 phoc 要指 `GSETTINGS_SCHEMA_DIR`**：phoc 启动即读 `mobi.phosh.phoc`（它自己的 schema），宿主没装 phosh 就… | [196-phoc广告syncobj与arm64构建坑.md](sessions/196-phoc广告syncobj与arm64构建坑.md) <!-- created=2026-11-11, last=2026-11-11 --> |
| 268 | **#612** 编 phoc 时「设备在版版本」与「系统 wlroots」必须一起看** —— 结论与判据见正文（[专题报告](../reports/droidloom-l2-phoc-syncobj-20261111.md)） |
| 269 | **#613 换合成器二进制后判据要分两层看**：`wayland-info` 里出现目标全局只证明「广告了」，还要看客户端能不能 **bind 后继续跑** —— 本轮两条判据 = ① 57 个全局含 `wp_linux_drm_syncobj_manager_v1` v1… | [droidloom-l2-phoc-syncobj-20261111.md](../reports/droidloom-l2-phoc-syncobj-20261111.md) <!-- created=2026-11-11, last=2026-11-11 --> |
| 270 | **#614 droidloom 起不来先过这四道门**：subuid 给 root / 祖先属主 / `data_dir` 下必须有 `data`+`metadata` / runtime 硬编码 `/usr/bin/droidloom-*`… | [269-droidloom启动四道门.md](sessions/269-droidloom启动四道门.md) <!-- created=2026-11-11, last=2026-11-11 --> |
| 271 | **#615 「点输入框 OSK 不弹」= phoc 的「版本门」，不是缺 `bb1f7465`**：`handle_text_input_enable()` 对 `resource_version >= SHOW_INPUT_PANEL_SINCE_VERSION`（=2）**故意 return**，而 phoc 自… | [270-OSK不弹是phoc版本门.md](sessions/270-OSK不弹是phoc版本门.md) <!-- created=2026-11-11, last=2026-11-11 --> |
| 272 | **#616 droidloom 通知紧循环别用热补丁二进制「降级」**：`Bridge::start`（`0xafc14`）唯一调用点 `0x7a6e0`，返回 `Result` 经 **sret** 落栈后由 `drop_in_place` 析构 ⇒ NOP 调用 = 垃圾 tag + UB。 | [270-OSK不弹是phoc版本门.md](sessions/270-OSK不弹是phoc版本门.md) <!-- created=2026-11-11, last=2026-11-11 --> |
| 273 | **#617 GRUB→EFI-stub 直启在本板 = EBS 之后 60–70 s 硬件掉电，墙在我们的 UEFI 件、不在机型/GRUB**：pstore 空 + 无 `/dev/watchdog` + `uptime` 归零（冷上电）为判据… | [270-OSK不弹是phoc版本门.md](sessions/270-OSK不弹是phoc版本门.md) <!-- created=2026-11-11, last=2026-11-11 --> |
| 274 | **#618 修好 phoc 版本门后 GTK/Firefox 仍不弹 = `GTK_IM_MODULE=fcitx` 让客户端根本不发 text-input-v3**（`im-fcitx5.so` 走 DBus IM，绕过 wayland text-input）。 | [273-OSK仍不弹是GTK_IM_MODULE遮蔽.md](sessions/273-OSK仍不弹是GTK_IM_MODULE遮蔽.md) <!-- created=2026-11-11, last=2026-11-11 --> |
| 275 | **#619 「能打中文但无候选」= 新 IC 拿到 `keyboard-us` 不是 Rime**（phoc 上还须 `CurrentUI=kimpanel`）。 | [274-能打中文但无候选是IC用keyboard-us.md](sessions/274-能打中文但无候选是IC用keyboard-us.md) <!-- created=2026-11-11, last=2026-11-11 --> |
| 276 | **#620 「UEFI 后 60–70 s 硬件掉电」判读作废 —— 三臂日志全是一模一样的 ramoops oops**（`persistent_ram_write`←`ramoops_pstore_write`←`console_flush_one_record`←`free_initmem`←… | [275-掉电判读可能是ramoops-oops.md](sessions/275-掉电判读可能是ramoops-oops.md) <!-- created=2026-11-11, last=2026-11-12 --> |
| 277 | **#621 GRUB `gfxterm` 字号有硬上限：`cols ≥ 40` 且 `rows ≥ 12`**（反汇编 `gfxterm.mod` 定判据：`udiv` 后 `cmp #0x27` / `cmp #0xb`）⇒ 等宽字体 `size ≤ width/24`… | [276-GRUB-gfxterm字号硬上限40列12行.md](sessions/276-GRUB-gfxterm字号硬上限40列12行.md) <!-- created=2026-11-12, last=2026-11-12 --> |
| 278 | **#622 UEFI 路径上「内核有字」的充要条件 = `earlycon=efifb keep_bootcon`，只开 `SYSFB_SIMPLEFB` 不够**：A 臂（只有 simpledrm/fbcon）**全程无字**，A2（加这两个参数）从 `0.000000` 一路滚到 37 s。 | [277-内核有字要earlycon-efifb-keep_bootcon.md](sessions/277-内核有字要earlycon-efifb-keep_bootcon.md) <!-- created=2026-11-12, last=2026-11-12 --> |
| 279 | **#623 `out/ramdisk-vk181-daily.cpio.gz` 前 602 字节全 0 ⇒ `Initramfs unpacking failed: no cpio magic`** | [278-initrd前602字节全0导致no-cpio-magic.md](sessions/278-initrd前602字节全0导致no-cpio-magic.md) <!-- created=2026-11-12, last=2026-11-12 --> |
| 280 | **#624 OSK「自动弹/收没做好」= 桥没固化 + 三条收起判据缺失… | [279-focusd固化unit与零矩形误弹.md](sessions/279-focusd固化unit与零矩形误弹.md) <!-- created=2026-11-12, last=2026-11-12 --> |
| 281 | **#625 主机重启/中断构建后 `.o` 会静默损坏：`LD vmlinux.unstripped` segfault 或 `ld.bfd: bad value`，别先归因给新补丁**（判据 = 手跑 `ld -r` 看 `bad reloc symbol index` 点名的 `.o`，删该对象循环重链… | [280-主机重启后o损坏与suspend落地.md](sessions/280-主机重启后o损坏与suspend落地.md) <!-- created=2026-11-12, last=2026-11-12 --> |
| 282 | **#626 我们自己写的系统要把 SN 锚定原厂值，不能写死模板串**：`usb-gadget` 的 `iSerialNumber` 曾写死 `HA2CB1KY`（非任何机器 SN）⇒ 主机侧按 SerialNumber 认设备必错（`#549`）。 | [281-我们自己的系统要把SN锚定原厂值.md](sessions/281-我们自己的系统要把SN锚定原厂值.md) <!-- created=2026-11-12, last=2026-11-12 --> |
| 283 | **#627 同一东西有两份「安装副本」时缺陷会静默复活**：打包副本 `packaging/… | [282-打包副本与权威源漂移.md](sessions/282-打包副本与权威源漂移.md) <!-- created=2026-11-12, last=2026-11-12 --> |
| 284 | G1-38 边角上机：Alt-Tab 跨窗漏收的确认口径 + 探测脚本「复活」陷阱 | [283-G1-38边角上机AltTab漏收确认与探测复活陷阱.md](sessions/283-G1-38边角上机AltTab漏收确认与探测复活陷阱.md) <!-- created=2026-11-12, last=2026-11-12 --> |
| 285 | **#638–#646**：ssh 复位要套 `timeout`… | [284-fastboot切换ssh半开与ADSP回归与config快照漂移.md](sessions/284-fastboot切换ssh半开与ADSP回归与config快照漂移.md) <!-- created=2026-11-13, last=2026-11-13 --> |
| 286 | **#647–#648**：新 worktree 编模块要 `modules_prepare` + 复制 `Module.symvers`；上游出现正统系列时先逐条对账再发信（没有对照表不发提问） | [108-mod-loop假reloaded与make-B毁config.md](sessions/108-mod-loop假reloaded与make-B毁config.md)、[109-lore-Anubis挑战与投递复核.md](sessions/109-lore-Anubis挑战与投递复核.md) |
| 287 | **#649 对 `blob:none` 部分克隆跑 `git repack -a -d` 会按需拉全量**（实测 1.6→5.0 GiB 反向膨胀、50 min 挂死）⇒ 用 `GIT_NO_LAZY_FETCH=1 git repack -a -d`（10 s） ⇒ 正文：… | [285-部分克隆仓repack会反向膨胀.md](sessions/285-部分克隆仓repack会反向膨胀.md) <!-- created=2026-11-13, last=2026-11-13 --> |
| 288 | **#650 暖复位（`eldroid-bootctl reboot bootloader`）进 fastboot 后立刻 `fastboot boot` 不可靠**：实测黑屏+崩坏告警，同镜像改 systemd `reboot bootloader` 一次通过 ⇒ 上机默认走 systemd 路径… | [286-暖复位后立刻fastboot-boot不可靠.md](sessions/286-暖复位后立刻fastboot-boot不可靠.md) <!-- created=2026-11-13, last=2026-11-13 --> |
| 289 | **#651 `/sys/power/wakeup_count` 读会阻塞**（把 oneshot 服务永久挂住）⇒ 采样一律 `timeout N cat`… | [287-待机采样器两处内核接口坑.md](sessions/287-待机采样器两处内核接口坑.md) <!-- created=2026-11-13, last=2026-11-13 --> |
| 290 | **#652 greetd 重启后「会话不存在」≠ 崩了，是没解锁** | grep -cx phoc` = **1** ② `loginctl list-sessions` 有 1001 的 `user` 会话 ③ 才跑 GUI 判据。禁止把「0 个全局」写成「合成器崩溃/会话没起来」 | [288-greetd重启后会话不存在是没解锁.md](sessions/288-greetd重启后会话不存在是没解锁.md) <!-- created=2026-11-13, last=2026-11-13 --> |
| 291 | **#653 focusd 的 `State==0 ⇒ 收起` 会把非 fcitx 客户端的键盘弹了又立刻收** | [289-focusd的State0判据把非fcitx客户端的键盘弹了就收.md](sessions/289-focusd的State0判据把非fcitx客户端的键盘弹了就收.md) <!-- created=2026-11-13, last=2026-11-13 --> |
| 292 | **#654 给发行版同名包换二进制要 `dpkg-divert` + `apt-mark hold`，只 `install` 会被 apt 悄悄换回**（11-13：syncobj 全局与 OSK 补丁同时消失而无报错）… | [290-替换发行版同名包要divert加hold.md](sessions/290-替换发行版同名包要divert加hold.md) <!-- created=2026-11-13, last=2026-11-13 --> |
| 293 | **#655 同分辨率多模式下 `wlr-randr --mode` 静默按首选模式生效**（本机 8 个 1904x3040@165…24Hz，rc=0 但仍 165Hz）⇒ 真切刷新率用 **`--custom-mode`**，验证看 phoc 日志 `Modesetting with … @ NN Hz`。 | [292-显示线三坑与野phoc抢输入设备.md](sessions/292-显示线三坑与野phoc抢输入设备.md) <!-- created=2026-11-14, last=2026-11-14 --> |
| 294 | **#656 自己随手跑 `phoc -v` 会 EVIOCGRAB 独占 `/dev/input/event*`，让真会话收不到电源键**（logind 有 `Power key pressed short.` 但 phosh 零动作）… | grep input/event0` 只能有 1 个 phoc + seatd + logind。**查版本用 `dpkg -l`，不要起二进制** | [292-显示线三坑与野phoc抢输入设备.md](sessions/292-显示线三坑与野phoc抢输入设备.md) <!-- created=2026-11-14, last=2026-11-14 --> |
| 295 | **#657 「打开 app 一直加载到 10 s 超时」= phosh 0.59~rc1 的 `app-tracker` 只认合成器回报（xdg-activation / gtk_shell1），而 GTK 4.24 一条都不发**（`WAYLAND_DEBUG`：GTK3 发… | [293-phosh启动跟踪只认合成器回报GTK4不发.md](sessions/293-phosh启动跟踪只认合成器回报GTK4不发.md) <!-- created=2026-11-14, last=2026-11-14 --> |
| 296 | **#658 「设备能枚举」≠「fastboot 命令通道可用」** | [294-多项目共用USB主机-fastboot通道被抢.md](sessions/294-多项目共用USB主机-fastboot通道被抢.md) <!-- created=2026-11-14, last=2026-11-14 --> |
| 301 | **#664 ESP 满时 `esp-install-grub.sh --activate` 半成功**：备份 `cp` 报「设备上没有空间」但仍继续覆盖 `BOOTAA64.EFI` ⇒ 升级了文件、丢了备份、且可能是**上一版**菜单（判决与上一发逐字相同，易误判）。 | [299-ESP满时装件半成功.md](sessions/299-ESP满时装件半成功.md) <!-- created=2026-11-15, last=2026-11-15 --> |
| 300 | **#663 以 root 跑「会话侧体检」读到 root 的 HOME 与 root 的总线** | [298-root下跑会话侧检查三类假阴性.md](sessions/298-root下跑会话侧检查三类假阴性.md) <!-- created=2026-11-15, last=2026-11-15 --> |
| 299 | **#662 两个「看起来等价」的陷阱**：① `build/m3v2-7.3rc7` pack 有 3 个坏 object ⇒ `git worktree add`/`git archive` 都假失败，派生树只能 `rsync --exclude=.git` + 用… | [297-坏pack与lane表全等陷阱.md](sessions/297-坏pack与lane表全等陷阱.md) <!-- created=2026-11-15, last=2026-11-15 --> |
| 298 | **#661「GitHub release 直连可达」已失效 / 容器出网「假通」**：宿主取 GitHub 件**必须走代理**（直连 60 s `unexpected eof`，代理 2.25 s / 11 MiB）… | [296-容器出网与GitHub直连失效.md](sessions/296-容器出网与GitHub直连失效.md) <!-- created=2026-11-15, last=2026-11-15 --> |
| 297 | **#659 GRUB（arm64 standalone）把 64 MB initrd 交给内核时数据被毁** | [295-GRUB大initrd交接坏掉.md](sessions/295-GRUB大initrd交接坏掉.md) <!-- created=2026-11-14, last=2026-11-14 --> |
| 303 | **#666 QEMU 复刻「ramoops 盖住 initrd」的两个装法陷阱**：`-M virt -m 2048` 下 `-dtb` 默认落 `0x48000000`，与 `-device loader,addr=0x48000000` 的 initrd… | [302-QEMU复刻ramoops压initrd的两个装法陷阱.md](sessions/302-QEMU复刻ramoops压initrd的两个装法陷阱.md) <!-- created=2026-11-16, last=2026-11-16 --> |
| 302 | **#665 Mu UEFI 把 initrd buffer 分配进 DTB 的 `ramoops` 保留区** | [300-Mu把initrd分配到ramoops保留区.md](sessions/300-Mu把initrd分配到ramoops保留区.md) <!-- created=2026-11-15, last=2026-11-15 --> |
| 304 | **#667 `q28-boot-watchdog` 只认 `/sys/class/drm/card0`：走 UEFI/GRUB 路径时 msm 是 `card1` ⇒ 正常启动被判「Q28 坏发」自动重启两次**（b 槽直启仍是 card0 所以运营线没暴露）… | [303-q28看门狗只认card0-UEFI路径card1误判.md](sessions/303-q28看门狗只认card0-UEFI路径card1误判.md) |
| 305 | **#668 GRUB 嵌入菜单「用 grubenv 选臂」在 menuentry 之外静默无效**（`search`+`load_env`+`save_env` 顶层一组不生效，打点键一个都写不进去）⇒ 永远 default=0… | [304-grubenv选臂不生效-用固定default两枚EFI.md](sessions/304-grubenv选臂不生效-用固定default两枚EFI.md) |
| 306 | **#669 EDL 侧三类「静默」缺陷：`--lun` 用错不报错（读回别处数据）、单次读整分区失联（512 MiB 一发无产出，16×32 MiB 分块才行）、写路径退出码不可信**（bkerler issue 808 `cmd_program()` 拒绝仍回 True / qfil 静默部分写 / `gpt` 打印成功却不写）。 | [305-edl静默给错数据-用qdl设备端sha256当第二把尺子.md](sessions/305-edl静默给错数据-用qdl设备端sha256当第二把尺子.md) |
| 307 | **#670 无桌面会话里 `keyring.get_password()` 无限阻塞**（不是报错、不是密码错、不是网络）：早间批处理 `mail-append-sent.py --check` 200 s 无输出… | [306-无桌面keyring无限阻塞.md](sessions/306-无桌面keyring无限阻塞.md) |
| 308 | **#671 重发新版本前必须 strip 补丁件里的 `Message-ID`/`In-Reply-To`/`References`**：`format-patch --thread` 把旧 MID 写进件，`git send-email` 会照抄 ⇒ 新版本在归档侧被当成旧版本的重复（实测 v12 取回的 raw 是 v11 原文）。 | [307-重发新版本必须strip-Message-ID头.md](sessions/307-重发新版本必须strip-Message-ID头.md) |
| 309 | **#672 实验前先读 A/B 槽属性**：LUN4 GPT `boot_a` 条目 byte6 = `0xf7`（bit7 **UNBOOTABLE**）⇒ ABL 在 UNBOOTABLE 槽**直接回 fastboot、根本不执行镜像**… | [308-unbootable槽标志污染整轮实验.md](sessions/308-unbootable槽标志污染整轮实验.md) <!-- created=2026-11-18, last=2026-11-18 --> |
| 310 | **#673 写盘前先算覆盖冲突**：新建 `linux` 起点 LBA 90504 = 原 `super` 起点 ⇒ 写 6 GiB rootfs 会盖掉 Android 逻辑分区 ⇒ 「回退 = `fastboot --set-active=a`」口径自动作废，真回退 = 旧 GPT 表 + 重刷原厂 `super_1..8`（16 GiB/≈20 min）。 | [309-写盘前先算覆盖冲突.md](sessions/309-写盘前先算覆盖冲突.md) <!-- created=2026-11-18, last=2026-11-18 --> |
| 311 | **#674 第三方「非零块切片」线刷包有空洞**（`super_1..8` 少写 7 段 3.16 MiB）⇒ 解出 `vendor_a` `e2fsck` 报 inode53/目录 inode39 坏… | [310-第三方片包空洞要补齐.md](sessions/310-第三方片包空洞要补齐.md) <!-- created=2026-11-18, last=2026-11-18 --> |
| 312 | **#675 `qdl` 会话生命周期**：一条 qdl 命令结束 = 设备离开 9008 ⇒ 多目标必须写在**同一条**命令里，单独 `qdl reset` 必报 `SAHARA: failed to read request`… | [311-qdl会话生命周期与多目标一条命令.md](sessions/311-qdl会话生命周期与多目标一条命令.md) <!-- created=2026-11-18, last=2026-11-18 --> |
| 313 | **#676 造 rootfs 不能用 `proot`+`fakeroot`** | [312-proot假root造rootfs不可用与门禁写死件名.md](sessions/312-proot假root造rootfs不可用与门禁写死件名.md) <!-- created=2026-11-18, last=2026-11-18 --> |
| 314 | **#677 「切槽」两工具语义不同**：`fastboot --set-active`（ABL 实现）**会**清 bit7 + 补 retry=7… | [313-切槽两工具语义不同-本地工具假恢复.md](sessions/313-切槽两工具语义不同-本地工具假恢复.md) <!-- created=2026-11-18, last=2026-11-18 --> |
| 315 | **#678 `boot_b` 的 bit7 原厂就是 1**：原厂 `boot_a=0x77`/`uefi_a=0x7f`，`boot_b=0xf3`/`uefi_b=0xfb`（差 0x80 = OEM「非活动槽」编码）⇒ 「byte6 bit7=1 即 UNBOOTABLE」**只在 a 槽成立**… | [314-boot_b的bit7原厂就是1.md](sessions/314-boot_b的bit7原厂就是1.md) <!-- created=2026-11-18, last=2026-11-18 --> |
| 316 | **#679 首启/恢复出厂后 Lenovo logo 停 ~72 s 是正常**：此刻**完全不枚举 USB**（lsusb/adb/fastboot 三空），主机侧与「卡死」无法区分… | [315-首启logo停留72s属正常.md](sessions/315-首启logo停留72s属正常.md) <!-- created=2026-11-18, last=2026-11-18 --> |
| 317 | **#680 磁盘根少 `/init`/`usb-gadget` ⇒ `systemd` 照样起但无 gadget/udhcpd/trace，症状 = 「只有背光 + USB 不枚举」与内核坏无法区分**（`rsync stage/` 少件退出码仍 0，`GATE_MIN` 只查 `/sbin/init`）。 | [316-磁盘根缺init与usb-gadget-症状等于内核坏.md](sessions/316-磁盘根缺init与usb-gadget-症状等于内核坏.md) <!-- created=2026-11-19, last=2026-11-19 --> |
| 318 | **#681–#685 minbase 根到桌面的五个静默失败**：根缺 `udev`（模块零加载⇒DP defer⇒只有背光）· phosh 会话必需 `sm.puri.OSK0`（缺⇒`gnome-session-failed` 黑底转圈）· trixie Mesa 25.0.7 不认 Adreno 830（`fd_pipe_new2`⇒greetd `start-limit-hit` ⇒ 正文：`sessions/317-minbase根到桌面五个静默失败.md` |
| 319 | **#686 分区名→LUN 归属必须查表 + sysfs 反查，不能靠 `by-partlabel`/默认 `/dev/sde`**（6 个 LUN 各一张 GPT，而 by-partlabel 是全局命名空间、同名只给一个且不报歧义）⇒ 写错 LUN 时旧行为会打印成功且 rc=0。 | [318-分区名到LUN归属要查表加反查.md](sessions/318-分区名到LUN归属要查表加反查.md) <!-- created=2026-11-19, last=2026-11-19 --> |
| 320 | **#687 split-super「缺片即硬拒」要限定 `stem==super`，别泛化**：分片信息在 `filename`（`super_1.img`）不在 `label`（恒 `super`）⇒ 按 label 匹配 R6 永不触发… | [319-split-super缺片硬拒但别泛化到userdata.md](sessions/319-split-super缺片硬拒但别泛化到userdata.md) <!-- created=2026-11-19, last=2026-11-19 --> |
| 321 | **#688 本仓远端默认分支是 `main`，`git push <remote> HEAD:master` 会静默新建一条 master 而不是报错** | [320-push写HEAD到master会静默新建分支.md](sessions/320-push写HEAD到master会静默新建分支.md) <!-- created=2026-11-19, last=2026-11-19 --> |
| 322 | **#689 重建最小根只恢复「包+桌面」，**非包状态**静默丢：公钥/sudo 免密 ⇒ 默认入口 `ssh elden` 被拒（`ssh elden-root` 仍好，容易误判「设备坏了」）… | wc -l`；收尾必同时验 `ssh elden` 与 `ssh elden-root` | [321-重建根丢的是非包状态.md](sessions/321-重建根丢的是非包状态.md) <!-- created=2026-11-19, last=2026-11-19 --> |
| 323 | ~~**#690 现役主线核（vk192）无 vendor RESTART2 钩子 ⇒ Linux→fastboot/EDL 软路径不存在**~~ ⚠ **已作废（#712，2026-11-23 实测，见 `345-…` 条）**：无钩子核上 `reboot bootloader` 同样进 fastboot（唯一实现… | [322-主线核无vendor-restart2软路径不存在.md](sessions/322-主线核无vendor-restart2软路径不存在.md) <!-- created=2026-11-19, last=2026-11-24 --> |
| 324 | **#691 重装根的启动队列会被两个「我们用不上的包」卡死** | [323-启动队列被droid-juicer与plymouth卡死.md](sessions/323-启动队列被droid-juicer与plymouth卡死.md) <!-- created=2026-11-19, last=2026-11-19 --> |
| 325 | **#692 `hexagonrpcd` attach ADSP sensor PD 会硬崩整机**（无 Oops、无 pstore、journal 直接截断，~1 min 后自动回 Linux）。 | [324-hexagonrpcd-attach导致整机硬崩.md](sessions/324-hexagonrpcd-attach导致整机硬崩.md) <!-- created=2026-11-19, last=2026-11-19 --> |
| 326 | **#693 `droid-juicer`/`plymouth-quit-wait` 不是"慢"是死循环，且 kill/mask 组合伴随整机掉电** | grep running` / `graphical.target` inactive | [325-droid-juicer与plymouth是死循环且伴随掉电.md](sessions/325-droid-juicer与plymouth是死循环且伴随掉电.md) <!-- created=2026-11-19, last=2026-11-19 --> |
| 327 | **#694 进锁屏即整机掉电 = 三件 unit 组合 + 一条零写盘救援舱**：live 上 `disable --now droid-juicer` 实测 ~40 s 掉电（#693 同族，禁在 live 停）… | [326-掉电链定因与systemd.mask救援舱.md](sessions/326-掉电链定因与systemd.mask救援舱.md) <!-- created=2026-11-19, last=2026-11-19 --> |
| 328 | **#695 Android a 槽「起不来」先查 `boot_a` 的 GPT 属性**：`qbootctl` 只报 Bootable 0/1… | [327-a槽起不来先查boot_a的GPT属性.md](sessions/327-a槽起不来先查boot_a的GPT属性.md) <!-- created=2026-11-20, last=2026-11-20 --> |
| 329 | **#696 `make dtbs_check DT_SCHEMA_FILES=<yaml>` 对没有 `select:` 的公共片段恒空转（假绿）** | [328-dtbs_check加DT_SCHEMA_FILES对无select公共片段恒空转.md](sessions/328-dtbs_check加DT_SCHEMA_FILES对无select公共片段恒空转.md) |
| 330 | **#697 「重启又回 fastboot」是三层叠加**：① `boot_b` SUCCESSFUL=0 ⇒ ABL 每发抽 retry，抽到 0 标 UNBOOTABLE… | [329-fastboot卡死的三层真因-GUID占位与LUN错配.md](sessions/329-fastboot卡死的三层真因-GUID占位与LUN错配.md) |
| 331 | **#698 「驱动在、功能没了」= 重建根丢的是资产（不是驱动）**：音频卡能注册（`snd-sc8280xp` bound、`wcd939x` 绑 SoundWire）但 PipeWire 只剩 `虚拟输出`、dmesg 出… | [330-重建根丢的是音频UCM与tplg资产.md](sessions/330-重建根丢的是音频UCM与tplg资产.md) <!-- created=2026-11-20, last=2026-11-20 --> |
| 332 | **#699 本机 `fastboot` 不在 PATH** | [331-主机PATH里没有fastboot-脚本preflight假MISS.md](sessions/331-主机PATH里没有fastboot-脚本preflight假MISS.md) <!-- created=2026-11-21, last=2026-11-21 --> |
| 333 | **#700 重建根丢的是 T9 采样器**（脚本 + 两枚手写 unit + `/var/lib/elden`）⇒ 「没有数据」被读成「还没到下结论的时候」… | [332-重建根丢T9采样器-没数据被读成还没到结论.md](sessions/332-重建根丢T9采样器-没数据被读成还没到结论.md) <!-- created=2026-11-21, last=2026-11-21 --> |
| 334 | ~~**#701 现役 vk192 上「Linux→fastboot」三条软路径全灭**~~ ⚠ **第一条腿已被 #712 推翻（2026-11-23）**… | [333-Linux到fastboot三条软路径全灭-要物理键.md](sessions/333-Linux到fastboot三条软路径全灭-要物理键.md) <!-- created=2026-11-21, last=2026-11-24 --> |
| 335 | **#702 `--set-active=a` 后 ABL 直接走 recovery_a**（即便刚用 `fastboot flash misc` 把 BCB 清成 4 KiB 零）+… | [334-set-active后ABL走recovery-recovery会写BCB.md](sessions/334-set-active后ABL走recovery-recovery会写BCB.md) <!-- created=2026-11-21, last=2026-11-21 --> |
| 336 | **#703 `logfs` 只有第 1 段会被 ABL 覆写，seg1+ 全是出厂内容**（逐段 sha 与 `backup/official-rom-15.10.259/logfs_ufs_8mb.bin` 相同）⇒ 拿 seg≥1 当「本次启动」证据会把归因做反：已推翻「EBS 13311 同族」「ABL 清白（13.3 s）」「`Loading Image recovery_a` ⇒ 落 recovery」三条 ⇒ 正文：`sessions/336-logfs只有第1段被ABL覆写其余是出厂内容.md` |
| 337 | **#704 「某件已不可用 / 需重建」必须查完**构建归档**与**配方真实基线仓**才许写**：2026-11-21 实测三条旧结论全不成立 —— ① esp-first 的 FD 早在归档（p59/p65/p69/pc2，解 LZMA 后命中 `esp blk=`）… | [337-重建前先查构建归档与配方真实基线仓.md](sessions/337-重建前先查构建归档与配方真实基线仓.md) <!-- created=2026-11-21, last=2026-11-21 --> |
| 338 | **#705 门禁的「反作弊自检」不许就地改被 git 跟踪的真件** | [338-门禁反作弊不许就地改被跟踪的真件.md](sessions/338-门禁反作弊不许就地改被跟踪的真件.md) <!-- created=2026-11-21, last=2026-11-21 --> |
| 339 | **#706 安卓 a 槽「三发同现象」之后别再盲试**：原厂/自签 `vbmeta_a`（verity on/off）与 `/data` 从 ext4 换空 f2fs，三组结果逐字相同（BL 警告→黑屏→安卓崩溃警告→logo 一闪→回落 b）⇒ 两个单变量均排除… | [339-a槽三发同现象-先造日志通道再换变量.md](sessions/339-a槽三发同现象-先造日志通道再换变量.md) <!-- created=2026-11-21, last=2026-11-21 --> |
| 340 | **#707 切 A/B 槽与写分区都不需物理键** | sha256sum` 读回校验（`vbmeta_a` 实测逐字节一致）。真需要物理键的只有「进 fastboot 让 ABL 重新验/载 boot 件」；`-s` 后失败会被置 `Bootable 0`，再试须先复位属性 | [340-Linux侧切槽与写分区都不需物理键.md](sessions/340-Linux侧切槽与写分区都不需物理键.md) <!-- created=2026-11-21, last=2026-11-21 --> |
| 341 | **#708 判断「某 EFI 程序是否被执行」只能用**它自己 cfg 里的 token… | [341-判断EFI程序是否执行只能用它自己cfg里的token.md](sessions/341-判断EFI程序是否执行只能用它自己cfg里的token.md) <!-- created=2026-11-21, last=2026-11-21 --> |
| 343 | **#709 `phosh-osk-stub` 0.46 的 `completion-mode` 没有 `always`**（枚举只有 none/hint/manual）⇒ 照新版本文档配会静默无事发生… | [343](sessions/343-osk-stub-046没有always模式.md) | **★11-24 更新**：无需新枚举值，改 `is_completer_active()` 让 name=`rime` 恒活跃（`0005-*.patch`；`gsettings` 设未知 flag 值会被拒）。
| 344 | **#710 上游 pristine 板 DTS 上做 `fastboot boot` = 全盲实验** | grep -c 'status = "okay"'` 算「可观测面」，root 介质 + console 通道 + 判据节点三者缺一即不可上机 | [344-上游pristine板DTB上fastboot-boot是全盲实验.md](sessions/344-上游pristine板DTB上fastboot-boot是全盲实验.md) <!-- created=2026-11-21, last=2026-11-21 --> |
| 345 | **#712 「Linux → BL 只能物理键」是错的** | [345-Linux到BL一直可用-推翻只能物理键.md](sessions/345-Linux到BL一直可用-推翻只能物理键.md) <!-- created=2026-11-23, last=2026-11-23 -->
| 346 | **#713 空 `user-data` 让 librime 每发部署失败（`.userdb` 不持久化 + 产物落进 cwd），** | [346-rime-user-data空串让候选静默为空.md](sessions/346-rime-user-data空串让候选静默为空.md) <!-- created=2026-11-24, last=2026-11-24 --> |
| 347 | **#714 `apt-mark hold` 把 `dpkg-query -W -f='${Status}'` 首词从 `install` 改成 `hold`** | [347-dpkg-hold让包状态门常红.md](sessions/347-dpkg-hold让包状态门常红.md) <!-- created=2026-11-24, last=2026-11-24 --> |
| 348 | **#715「agent 不能注入触摸」已过时**：`/dev/uinput` 在（`CONFIG_INPUT_UINPUT=m`）、`ydotoold`（socket `/tmp/ydotool.sock`）+ `ydotool` + `wtype` + `grim` 都在… | [348-uinput与ydotool与虚拟触摸屏都可用.md](sessions/348-uinput与ydotool与虚拟触摸屏都可用.md) <!-- created=2026-11-24, last=2026-11-24 --> |
| 349 | **#716「输入法键盘唤不起来」有三个成因**：① a11y `screen-keyboard-enabled=false`（重建根默认值）⇒ osk-stub 强制 `visible=FALSE`，收到 `activate` 也不弹… | [349-输入法键盘唤不起的三个成因.md](sessions/349-输入法键盘唤不起的三个成因.md) <!-- created=2026-11-24, last=2026-11-24 --> |
| 350 | **#717 重编 osk-stub 漏打补丁 = 功能静默消失** | [350-重编osk-stub漏打补丁会静默丢功能.md](sessions/350-重编osk-stub漏打补丁会静默丢功能.md) <!-- created=2026-11-24, last=2026-11-24 --> |
| 351 | **#718 把 pending 镜像 loop ** | [351-loop挂载pending镜像会改superblock导致sha漂移.md](sessions/351-loop挂载pending镜像会改superblock导致sha漂移.md) <!-- created=2026-11-25, last=2026-11-25 --> |
| 352 | **#719 设备 RTC 停在 1970 ⇒ `rtcwake -m mem -s N` / `wakealarm +N` 都在 1.6–1.9 s 立即醒，别读成「s2idle 挂不住」**：`success` +1、`boot_id` 不变、dmesg 有 entry→exit、触摸屏重下固件 + wlan 重新… | [352-RTC在1970会让rtcwake立即醒.md](sessions/352-RTC在1970会让rtcwake立即醒.md) <!-- created=2026-11-25, last=2026-11-25 --> |
| 353 | **#720 lisgd 的手势回调是 fork+exec（**不经 shell**）⇒ `VAR=value cmd` 前缀形式静默不执行**：手势照样被识别（`-v` 会打 Execute 行）但命令一次都不跑、无报错… | [353-lisgd回调不走shell.md](sessions/353-lisgd回调不走shell.md) <!-- created=2026-11-25, last=2026-11-25 --> |
| 354 | **#721 POSIX sh 的 `$_cl` ≠ 变量 `_cl`**：`$_` 是特殊参数（上条命令末参数），dash 里 `$_cl` 解析成 `${_}`+字面 `cl`，`set -u` 下报 `cl: parameter not set`（把字面量一起打出来，极具误导性… | [354-sh里下划线开头的变量必须加花括号.md](sessions/354-sh里下划线开头的变量必须加花括号.md) <!-- created=2026-11-25, last=2026-11-25 --> |
| 355 | **#722 systemd ≥257 移除 `reboot` 位置参数 ⇒ `systemctl reboot bootloader` 是 no-op** | [355-systemd257移除reboot位置参数.md](sessions/355-systemd257移除reboot位置参数.md) <!-- created=2026-11-25, last=2026-11-25 --> |
| 356 | **#723 主机侧传 `--auto`、设备侧参数解析器不认 ⇒ 软重启「静默不执行」，表现成「设备没反应」** | [356-主机侧传auto设备侧不认导致软重启静默不执行.md](sessions/356-主机侧传auto设备侧不认导致软重启静默不执行.md) <!-- created=2026-11-25, last=2026-11-25 --> |
| 357 | **#724 判「上游缺口」只查 lore/patchwork 会漏：必须查维护者树的最新提交**（实例 = M12 充电限流：Joonhoe Kim 2026-10-07 已投、Sebastian 2026-11-08 收录为 `be5e7367bceb`，与我方 0001 语义逐条相同… | [357-判上游缺口必须查维护者树.md](sessions/357-判上游缺口必须查维护者树.md) <!-- created=2026-11-25, last=2026-11-25 --> |
| 358 | **#725 `checkpatch.pl <file.patch>` 可能把补丁当源码文件解析？报一串假的 `ERROR: trailing whitespace`** | [358-checkpatch按文件模式解析patch文件会报假trailing-whitespace.md](sessions/358-checkpatch按文件模式解析patch文件会报假trailing-whitespace.md) <!-- created=2026-11-25, last=2026-11-25 --> |
| 359 | **#726 power_supply 的 `usb_type` sysfs：方括号里才是当前值，首词是可用集** | [359-power-supply-usb-type-sysfs方括号才是当前值.md](sessions/359-power-supply-usb-type-sysfs方括号才是当前值.md) <!-- created=2026-11-25, last=2026-11-25 --> |
| 360 | **#727 partial clone 上查缺失对象会静默联网回填 ⇒ 代理挂死时表现为「命令永久卡住」**：`cat-file`/`log -p`/`diff` 撞缺对象时 git 会自己起 `git fetch <promisor> --filter=blob:none`（本机实测 13 min 零进展）… | [360-partial-clone查缺失对象会静默联网回填.md](sessions/360-partial-clone查缺失对象会静默联网回填.md) <!-- created=2026-11-25, last=2026-11-25 --> |
| 361 | **#728 零写盘旧件因「根分区 LABEL 改名」停在 initramfs，像 Q28 只亮背光** | [361-零写盘旧件的根标签漂移停在initramfs.md](sessions/361-零写盘旧件的根标签漂移停在initramfs.md) <!-- created=2026-11-25, last=2026-11-25 -->
| 362 | **#729 大文件下载：curl 直连截断、aria2c 走代理会静默损坏 ⇒ 落地必校验**：同日实测 `curl --noproxy` 280 s 只 901 KB… | [362-大文件下载通道与落地校验.md](sessions/362-大文件下载通道与落地校验.md) <!-- created=2026-11-25, last=2026-11-25 -->
| 363 | **#730 Debian 交叉打包脚本用相对 `--sysroot` 会假报「pkg-config 找不到库」** | [363-debian交叉打包相对sysroot假报找不到库.md](sessions/363-debian交叉打包相对sysroot假报找不到库.md) <!-- created=2026-11-26, last=2026-11-26 --> |
| 364 | **#731 `git commit -m "…"` 里的反引号会被 shell 先执行**（消息静默丢段，甚至真跑命令）… | [364-commit-m-反引号被shell执行.md](sessions/364-commit-m-反引号被shell执行.md) <!-- created=2026-11-26, last=2026-11-26 --> |
| 365 | **#732 `systemctl unmask` 一个本来就 enabled 的 unit = 让它每次开机自启**（本次 `hexagonrpcd` 带 `-s` ⇒ 5 次启动硬崩循环，靠物理 POR + initramfs SSH 修根才断开）。 | [365-unmask-enabled-unit导致开机硬崩循环.md](sessions/365-unmask-enabled-unit导致开机硬崩循环.md) <!-- created=2026-11-26, last=2026-11-26 --> |
| 366 | **#733 ramoops/pstore 在本机读过即毁：DDR 内容不跨复位存活**（开 DT `ecc-size=16` 后 dump 自带 `ECC: 0 Corrected bytes, 780 unrecoverable blocks`… | [366-ramoops内容不跨复位存活-pstore不能当取证通道.md](sessions/366-ramoops内容不跨复位存活-pstore不能当取证通道.md) <!-- created=2026-11-26, last=2026-11-26 --> |
| 367 | **#734 「插着线却充不进电」先查 `charge-watch` 的 **unit 是否真在设备上**（脚本在 ≠ 服务在）**：双口同插（长边数据连 PC + 短边 PD）时 ADSP 只从长边 SDP 取电、默认 `ICL=100000`… | [367-charge-watch-unit从未装到设备-插着线净放电.md](sessions/367-charge-watch-unit从未装到设备-插着线净放电.md) <!-- created=2026-11-26, last=2026-11-26 --> |
| 368 | **#735 屏幕「黑」≠ 面板熄/DPMS 关：判据是「合成器能不能出帧」**：idle 时 phoc 停帧但 **`dpms=On`/`bl_power=0`/`status=connected` 三条 sysfs 全指向「亮」**… | [368](sessions/368-屏幕黑却DPMS-On-判据是合成器出帧.md) |
| 369 | **#736 「校验」脚本自己会写/删 ⇒ 门的 PASS 不可信** | [369-校验脚本自己会写-先删后验等于自己盖章.md](sessions/369-校验脚本自己会写-先删后验等于自己盖章.md) |
| 370 | **#737 ADSP 一停/一错就静默硬复位整机（CDSP 不会）⇒「跑 `-s` 看崩不崩」不能当内核侧判据**：ADSP 故障与 ADSP 停止共用一条「Linux 之外」的复位路径，打了 remote-heap 补丁也一样崩（正文含 3 组实测与复现命令）。 | [576-ADSP-stop硬复位整机-ADSP侧故障一律静默复位.md](sessions/576-ADSP-stop硬复位整机-ADSP侧故障一律静默复位.md) <!-- created=2026-11-26, last=2026-11-26 -->
| 372 | **#738 ABL `logfs` 只留最近一次启动（`UEFILOG1.TXT` size=65536，其余 9 段是陈旧残留）⇒ 复位取证必须「复位后第一发即读」，事后不可回溯；且 `Reset by PSHOLD`/`Hard Reset` 与正常重启同款，不能判根因** | [577-ABL-logfs只留最近一次启动-复位取证不可回溯.md](sessions/577-ABL-logfs只留最近一次启动-复位取证不可回溯.md) <!-- created=2026-11-27, last=2026-11-27 --> |
| 373 | **#739 `regmap` debugfs 没 `access` 文件 = 用户态读不到 PMIC 寄存器；`registers` 是缓存值（含默认值）不能当读数** | [578-regmap-debugfs没有access文件-寄存器缓存值不能当读数.md](sessions/578-regmap-debugfs没有access文件-寄存器缓存值不能当读数.md) <!-- created=2026-11-27, last=2026-11-27 --> |
| 374 | **#740 `scp` 下发的文件在硬复位前未落盘 ⇒ 复位后尺寸不变、内容全 0（看着像「程序跑不起来」）**：ext4 延迟分配 + 硬复位 ⇒ 只有 inode 尺寸落盘。判据 = 下发后 `sync` + `sha256sum` 对账；「二进制无报错却不干活」先 `file`/`sha256sum` 再怀疑逻辑。 | [579-scp下发后未落盘-硬复位后文件内容全0.md](sessions/579-scp下发后未落盘-硬复位后文件内容全0.md) <!-- created=2026-11-27, last=2026-11-27 --> |
| 375 | **#741 SSC 传感器 attach 三必踩：`-R` 要 0.5.0 扁平布局（`<R>/sensors/{config,registry,sns_reg.conf}`、`dsp/<dsp>`）、配置要真 vendor 文件（0 字节占位 ⇒ DSP 断言 `sns_registry_sensor.c:309` ⇒ 本板整机复位）、同一 boot 只能 attach 一次（二次报 `Could not register ADSP default listener`）；另 `fopen_with_env_fd`(36) 未实现会让服务退出（不影响已 attach 的出数）。** | [580-SSC-sensors-attach需要真vendor配置与扁平R树.md](sessions/580-SSC-sensors-attach需要真vendor配置与扁平R树.md) <!-- created=2026-11-27, last=2026-11-27 -->
| 376 | **#742 `hexagonrpcd` 的 `apps_std_procs[]` 按方法号当索引：加新方法必须占对下标、`n_procs` 必须等于表长** | [581-hexagonrpcd方法表按索引dispatch-新方法必须占对下标.md](sessions/581-hexagonrpcd方法表按索引dispatch-新方法必须占对下标.md) <!-- created=2026-11-27, last=2026-11-27 --> |
| 377 | **#743 FastRPC `in sequence<byte>` 的 size word 已在 prim buffer 里：def 别再多写一个 `WORD`；签名不匹配也不要 abort 监听循环** | [582-FastRPC-sequence-byte的size-word别重复计入def.md](sessions/582-FastRPC-sequence-byte的size-word别重复计入def.md) <!-- created=2026-11-27, last=2026-11-27 --> |
| 378 | **#744 hexagonrpcd 的 `'w'` 不能 `O_TRUNC`** | [583-写模式w不能O_TRUNC-固件会多次reopen同一registry文件.md](sessions/583-写模式w不能O_TRUNC-固件会多次reopen同一registry文件.md) <!-- created=2026-11-27, last=2026-11-27 --> |
| 379 | **#745 「≥N 字说明」挡不住模板化用途句**：批量回填 165 行同一句 `记录该次主题核验的结论与证据` 就能把孤儿指针门刷绿（字数够、零信息）；加固 = 空句黑名单 + 同句复用 >3 次作废 + 一行点名 >4 个报告时要求另有一段 ≥40 字真说明（并修 `\S*\.md` 把「`a.md`、`b.md`」当单 token 的分词错）。 | [584-判据门的字数阈值挡不住模板化用途句.md](sessions/584-判据门的字数阈值挡不住模板化用途句.md) |
| 380 | **#746 一条串口上挂了两个读者 ⇒ 输的命令「有时执行、有时被当成用户名」** | [585-ttyGS0两个读者-命令有时执行有时被当用户名.md](sessions/585-ttyGS0两个读者-命令有时执行有时被当用户名.md) <!-- created=2026-11-27, last=2026-11-27 --> |
| 381 | **#747 「一命中就杀」把 QEMU 全链门变成恒假红** | [586-QEMU全链门一命中就杀导致J3J4恒红.md](sessions/586-QEMU全链门一命中就杀导致J3J4恒红.md) <!-- created=2026-11-27, last=2026-11-27 --> |
| 382 | **#748 Coresight 补 CONFIG 不够：三个「静默不生效」条件** | [587-coresight补CONFIG不够-三个半截条件.md](sessions/587-coresight补CONFIG不够-三个半截条件.md) <!-- created=2026-11-27, last=2026-11-27 --> |
| 383 | **#749 `reboot2` 退役只写在文档里挡不住手滑 —— 二进制还在 PATH 就必须换成「拒绝壳」** | [588-reboot2退役-设备上换成拒绝壳.md](sessions/588-reboot2退役-设备上换成拒绝壳.md) <!-- created=2026-11-27, last=2026-11-27 -->
| 384 | **#750 传感器 unit 在 `/dev/fastrpc-adsp` 缺失时别用「`ExecStartPre` 等一会 + `exit 1` + `Restart=on-failure`」** | [589-传感器unit缺fastrpc节点时别用ExecStartPre+Restart-会无限重启.md](sessions/589-传感器unit缺fastrpc节点时别用ExecStartPre+Restart-会无限重启.md) <!-- created=2026-11-27, last=2026-11-27 --> |
| 385 | **#751 删 `out/boot-elden.img`（无版本号默认产物）会让 §5d 内核身份表新鲜度变 FAIL，而门给的修复建议（重跑 `vk-identity.py`）是项目禁区** | [590-vk身份表新鲜度-删无版本号拷贝会FAIL.md](sessions/590-vk身份表新鲜度-删无版本号拷贝会FAIL.md) |
| 386 | **#752 反向接线（数据线短边 + PD 长边）下 `usb_type` 仍写 `[SDP]`；假 `v_bus` 样本（80 mV）与「电池充满后 ICL 写 EINVAL」会让 `charge-watch` 静默跑偏** | [591-反向接线usb_type仍报SDP与假vbus样本.md](sessions/591-反向接线usb_type仍报SDP与假vbus样本.md) |
| 387 | **#753 droidloom 只支持 headless IME + 宿主键盘：图形 Android IME（Trime/Fossify）的窗口永不投到宿主 ⇒ 用 `adb screencap` 验「键盘可见」是假绿** | [592-droidloom图形IME不投影到宿主-adb截图假绿.md](sessions/592-droidloom图形IME不投影到宿主-adb截图假绿.md) <!-- created=2026-11-28, last=2026-11-28 --> |
| 388 | **#754 gmobile 条目「装了但零变化」可能不是没生效** | [593-gmobile条目零变化是阈值不是没生效-交叉编sysroot坑.md](sessions/593-gmobile条目零变化是阈值不是没生效-交叉编sysroot坑.md) <!-- created=2026-11-28, last=2026-11-28 -->
| 389 | **#755 `uinput-touch` 注入触摸只到 toplevel，到不了宿主 OSK 层表面** | [594-uinput注入触摸到不了宿主OSK层表面.md](sessions/594-uinput注入触摸到不了宿主OSK层表面.md) <!-- created=2026-11-28, last=2026-11-28 -->
| 390 | **#756 别 `pkill -x phosh-osk-stub`** | [595-别pkill-phosh-osk-stub-键盘画得出按不动.md](sessions/595-别pkill-phosh-osk-stub-键盘画得出按不动.md) <!-- created=2026-11-28, last=2026-11-28 -->
| 391 | **#757 droidloom 上游没有 PR 通道（`pulls` 端点 API 404），只有 `main` 一条线** | [596-droidloom上游关闭PR通道只能提issue.md](sessions/596-droidloom上游关闭PR通道只能提issue.md) <!-- created=2026-11-28, last=2026-11-28 -->
| 392 | **#758 分页循环终止判据不能认裸 `Next page`，且按列解析外部输出必须有行数守恒断言** | [597-分页判据只认Next-page-page-N.md](sessions/597-分页判据只认Next-page-page-N.md) <!-- created=2026-11-28, last=2026-11-28 -->
| 393 | **#759 换 phoc / `systemctl restart greetd` 之后 `droidloom.service` 不会自己回来** | [598-重启greetd后droidloom不自启-小红书打不开.md](sessions/598-重启greetd后droidloom不自启-小红书打不开.md) <!-- created=2026-11-28, last=2026-11-28 --> |
| 394 | **#760 `tools/uinput-touch` 能点不能滑** | [599-虚拟触屏能点不触手挥手势.md](sessions/599-虚拟触屏能点不触手挥手势.md) <!-- created=2026-11-28, last=2026-11-28 --> |
| 395 | **#761 Android 应用要出宿主键盘，droidloom 窗口必须自己拿到宿主键盘焦点；`adb shell input tap` 不给焦点 ⇒ 自动化验「键盘弹不弹」是假阴性** | [600-Android出宿主键盘需要宿主键盘焦点-adb点击是假阴性.md](sessions/600-Android出宿主键盘需要宿主键盘焦点-adb点击是假阴性.md) <!-- created=2026-11-28, last=2026-11-28 --> |
| 396 | **#762 宿主 OSK 吃住键盘焦点 ⇒ droidloom 的 `enable` 判据死锁** | [601-宿主OSK吃住键盘焦点导致enable判据死锁.md](sessions/601-宿主OSK吃住键盘焦点导致enable判据死锁.md) <!-- created=2026-11-28, last=2026-11-28 --> |
| 397 | **#763 「键盘只能输入一个字」= 应用每键重启输入 ⇒ Android 侧 `HostInputMethod.apply()` 因 `state.active=false`（restart 时 task=0）丢弃后续提交** | [602-只进一个字是应用每键重启输入-纯文本框不受影响.md](sessions/602-只进一个字是应用每键重启输入-纯文本框不受影响.md) <!-- created=2026-11-28, last=2026-11-28 --> |
| 398 | **#764 `iio-sensor-proxy` 重启竞态留下「幽灵 claim」** | [603-iio代理重启竞态留下幽灵claim-ALS永不上报.md](sessions/603-iio代理重启竞态留下幽灵claim-ALS永不上报.md) <!-- created=2026-11-28, last=2026-11-28 --> |
| 399 | **#765 `ACCEL_MOUNT_MATRIX` 旧标定（Alpine 期 `diag(-1,-1,1)`）在本机让平放报 `face-down`** | [604-ACCEL-MOUNT-MATRIX旧标定让平放报face-down.md](sessions/604-ACCEL-MOUNT-MATRIX旧标定让平放报face-down.md) <!-- created=2026-11-28, last=2026-11-28 --> |
| 400 | **#766 非 root `dbus-monitor` 看不到单播 `PropertiesChanged`** | [605-非root-dbus-monitor看不到单播-传感器频次口径作废.md](sessions/605-非root-dbus-monitor看不到单播-传感器频次口径作废.md) <!-- created=2026-11-28, last=2026-11-28 --> |
| 401 | **#767 phosh 代理重启后永不重 claim 加速度计** | [606-phosh只监听has-accelerometer和orientation-代理重启后永不重claim.md](sessions/606-phosh只监听has-accelerometer和orientation-代理重启后永不重claim.md) <!-- created=2026-11-28, last=2026-11-28 --> |
| 402 | **#768 droidloom 升级包覆盖会抹掉本地 patch 承接二进制** | [607-droidloom升级覆盖会抹掉本地patch承接二进制.md](sessions/607-droidloom升级覆盖会抹掉本地patch承接二进制.md) <!-- created=2026-11-28, last=2026-11-28 --> |
| 403 | **#769 `tools/uinput-touch` 绝对坐标在 `Scale=3.0` 的 DSI 上不可靠** | [608-uinput虚拟触摸在scale3下坐标不可靠.md](sessions/608-uinput虚拟触摸在scale3下坐标不可靠.md) <!-- created=2026-11-28, last=2026-11-28 --> |
| 404 | **#772 `elden-sensorspd` 用 `Type=oneshot` + `TimeoutStartSec` 每 190 s 杀掉长驻 hexagonrpcd ⇒ 逐次泄漏 DSP PD** | [609-sensor-unit-flap-pdleak.md](sessions/609-sensor-unit-flap-pdleak.md) <!-- created=2026-11-29, last=2026-11-29 --> |
| 405 | **#773 本板 `echo stop > /sys/class/remoteproc/remoteproc0/state` 会整机复位** | [609-sensor-unit-flap-pdleak.md](sessions/609-sensor-unit-flap-pdleak.md) <!-- created=2026-11-29, last=2026-11-29 --> |
| 406 | **#774 droidloom 里的 OSK 退格失效是三层叠加** | [610-droidloom-osk-backspace-three-layers.md](sessions/610-droidloom-osk-backspace-three-layers.md) <!-- created=2026-11-29, last=2026-11-29 --> |
| 407 | **#775 上游 GNOME GitLab 仓 CI 强制 `Signed-off-by`** | [611-upstream-ci-requires-signed-off-by.md](sessions/611-upstream-ci-requires-signed-off-by.md) |
| 408 | **#776 droidloom 宿主件跨 release 升级必须同时换 runtime 包** | [612-droidloom-host-bins-need-matching-runtime.md](sessions/612-droidloom-host-bins-need-matching-runtime.md) |
| 409 | **#777 本机 `install` 是 uutils coreutils ⇒ `make dtbs_install -jN` / `builddeb` 假失败** | [02-内核DTS构建.md](sessions/02-内核DTS构建.md) <!-- created=2026-11-29, last=2026-11-29 -->
| 410 | **#778 裸读 GPU aperture / qfprom nvmem 会把设备打 panic 重启** | [02-内核DTS构建.md](sessions/02-内核DTS构建.md) <!-- created=2026-11-29, last=2026-12-01 -->
| 411 | **#779 模块目录按 UTS 目录名整目录拷贝/改名 ⇒ vermagic 全盘不匹配，伪装成「GPU/显示回归」** | [02-内核DTS构建.md](sessions/02-内核DTS构建.md) <!-- created=2026-11-29, last=2026-11-29 --> |
| 412 | **#780 slim busybox initramfs 启动件缺 ADSP/CDSP/传感器/声卡 —— 而桌面照常绿** | [02-内核DTS构建.md](sessions/02-内核DTS构建.md) <!-- created=2026-11-29, last=2026-11-29 --> |
| 413 | **#781 自编 Mesa 必须用 Debian 的版本化 soname/VERDEF** | [613-自编Mesa必须用Debian版本化soname.md](sessions/613-自编Mesa必须用Debian版本化soname.md) <!-- created=2026-11-29, last=2026-11-29 --> |
| 414 | **#782 交叉编 lane 的 `_pkggen` 指向 sid sysroot ⇒ 产物要求 sid 符号，NEEDED 计数门抓不到** | [614-交叉编lane的pkggen指向sid-sysroot.md](sessions/614-交叉编lane的pkggen指向sid-sysroot.md) <!-- created=2026-11-29, last=2026-11-29 --> |
| 415 | **#783 `grim`/screencopy 失败先查 output 是否 `enabled`** | [615-grim失败先查output是否enabled.md](sessions/615-grim失败先查output是否enabled.md) <!-- created=2026-11-29, last=2026-11-29 --> |
| 416 | **#784 phosh 锁屏「上滑解锁」走 GTK HdyCarousel，不经 phoc 的 gesture/drag**：无密码时 `lockscreen.c:526-533`（`page==UNLOCK && !require_unlock` ⇒ emit unlock）翻页即解；远程解锁通道全废（`loginctl unlock-session` = `Session does not support lock screen`、`ScreenSaver GetActive`=false、`sm.puri.phosh` 服务名不存在）⇒ 只能真手指上滑或 `systemctl restart greetd`。判据细节、触屏（`novatek-nvt36xxx-spi`，灭屏再点亮才 `boot-ready`）| [616-锁屏上滑走phosh-carousel不经phoc手势.md](sessions/616-锁屏上滑走phosh-carousel不经phoc手势.md) <!-- created=2026-11-29, last=2026-11-29 -->
| 417 | **#785 lisgd 的 `-g` 字段序写反 = 侧滑静默失效** | [617-lisgd-g字段序写反等于静默失效.md](sessions/617-lisgd-g字段序写反等于静默失效.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 418 | **#786 自编 Mesa 只换 libgallium 不够** | [618-自编Mesa-EGL平台缺失与双件配对.md](sessions/618-自编Mesa-EGL平台缺失与双件配对.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 419 | **#787 自编 phoc 把 Xwayland 路径编成构建 staging 目录（`…/build/sync-phoc-20261129/_opt/xserver/bin/Xwayland`）⇒ 设备永远没有 X11** | [619-自编phoc的Xwayland路径编成构建目录.md](sessions/619-自编phoc的Xwayland路径编成构建目录.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 420 | **#788 droidloom 旋转后画面被非等比拉伸：先看合成空间是否被「首个 configure」钉死** | [620-droidloom旋转拉伸先看合成空间钉死.md](sessions/620-droidloom旋转拉伸先看合成空间钉死.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 421 | **#789 phoc 0.59 的 GLib 日志开关不是 `G_MESSAGES_DEBUG`** | grep -i drag` 有行；零输出别当「代码没跑」 | [621-phoc059日志开关不是G_MESSAGES_DEBUG.md](sessions/621-phoc059日志开关不是G_MESSAGES_DEBUG.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 422 | **#790 语音链两个静默坑** | [622-语音链wl-copy-paste-once与su-l的WAYLAND_DISPLAY.md](sessions/622-语音链wl-copy-paste-once与su-l的WAYLAND_DISPLAY.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 423 | **#791 触觉不生效 = `aw86927-haptics` 没人打 `FEEDBACKD_TYPE=vibra`；按键音不响 = `sound-theme-freedesktop` 里没有 `button-pressed.oga`** | [623-haptics缺udev规则与按键音缺件.md](sessions/623-haptics缺udev规则与按键音缺件.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 424 | **#792 语音输入真实底噪下必然幻觉上屏** | [624-语音幻觉三道闸.md](sessions/624-语音幻觉三道闸.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 425 | **#793 Stevia 0.59 语音键：协议照源码抄（ws://127.0.0.1:2700、S16LE 16k 裸 PCM 4000 B/帧、`{"config":…}`/`{"result":[…]}`），且文本只在 completion bar 模式才提交**（`pos-input-surface.c:2404-2415` 非 completion 直接 return；麦克风按钮只在该模式下可见）| [625-stevia语音键协议与completion态约束.md](sessions/625-stevia语音键协议与completion态约束.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 426 | **#794 salsa fork 的 CI 红 ≠ 分支内容有问题** | [626-salsa-fork-ci对mobian包装结构性红.md](sessions/626-salsa-fork-ci对mobian包装结构性红.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 427 | **#795 whisper.cpp 默认只开 `min(4, hw)` 线程** | [627-whisper默认只开4线程.md](sessions/627-whisper默认只开4线程.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 428 | **#796 两个 whisper 进程并发 = 9× 塌陷** | [628-两个whisper并发塌陷9倍.md](sessions/628-两个whisper并发塌陷9倍.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 429 | **#797 模型选型只看设备数** | [629-模型选型只看设备数-q8_0在ARM快2倍.md](sessions/629-模型选型只看设备数-q8_0在ARM快2倍.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 430 | **#798 droidloom 的 cell 入口是 `/usr/bin/droidloom-supervisor`，不是 `droidloomd`** | [630-droidloom-cell入口是supervisor不是droidloomd.md](sessions/630-droidloom-cell入口是supervisor不是droidloomd.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 431 | **#799 `uinput-touch` 能点 GtkButton 却不激活 `GtkListBox` 行** | [631-注入触摸能点按钮但不激活列表行.md](sessions/631-注入触摸能点按钮但不激活列表行.md) <!-- created=2026-11-30, last=2026-11-30 --> |
| 432 | **#800 `device-ctl ssh '<cmd>'` 不转发 stdin ⇒ `cat > 文件` 静默写 0 字节** | [632-device-ctl ssh不转发stdin-cat写空文件.md](<sessions/632-device-ctl ssh不转发stdin-cat写空文件.md>) <!-- created=2026-11-30, last=2026-11-30 --> |
| 433 | **#801 在 `build/daily` 上 `git fetch` 新远程分支 ⇒ `check-doctor §5d` 报「内核身份表已过期」（假阳性）** | [633-fetch远程分支ref会让内核身份表误判过期.md](sessions/633-fetch远程分支ref会让内核身份表误判过期.md) |
| 434 | **#802 上游开 issue 前必须「全量查重」** | [634-上游开issue前必须全量查重.md](sessions/634-上游开issue前必须全量查重.md) |
| 435 | **#803 无人值守 `git send-email` 失败是静默的（keyring 锁 ⇒ 无 `Result:` 行）** | [803-无人值守send-email静默失败-keyring锁.md](sessions/803-无人值守send-email静默失败-keyring锁.md) <!-- created=2026-12-01, last=2026-12-01 -->
| 436 | **#804 设备侧「测试用守护进程」只靠 `trap` 收尾 ⇒ 外层被 SIGKILL/断链时留孤儿** | [804-设备侧守护进程只靠trap收尾留孤儿.md](sessions/804-设备侧守护进程只靠trap收尾留孤儿.md) <!-- created=2026-12-01, last=2026-12-01 --> |
| 437 | **#805 宿主侧脚本 `bash scripts/wake-screen.sh` 恒静默 no-op** | [805-宿主侧脚本调设备侧wake-screen恒静默空转.md](sessions/805-宿主侧脚本调设备侧wake-screen恒静默空转.md) <!-- created=2026-12-01, last=2026-12-01 --> |
| 438 | **#806 「切页/激活」类测量必须先证明「目标真的被激活」** | [806-切页测量必须先证明目标真被激活.md](sessions/806-切页测量必须先证明目标真被激活.md) <!-- created=2026-12-01, last=2026-12-01 --> |
| 439 | **#807 音频「听见」取证两坑** | [807-音频取证-monitor在静音级之前-pw-record不认名字.md](sessions/807-音频取证-monitor在静音级之前-pw-record不认名字.md) <!-- created=2026-12-01, last=2026-12-01 --> |
| 440 | **#809 dt binding 里 `type: string` 是非法写法** | [02-内核DTS构建.md](sessions/02-内核DTS构建.md) <!-- created=2026-12-01, last=2026-12-01 --> |
| 441 | **#810 节点带 `ports` 图对象 ⇒ `allOf: $ref <common>.yaml#` 的注解整批丢失** | [02-内核DTS构建.md](sessions/02-内核DTS构建.md) <!-- created=2026-12-01, last=2026-12-01 --> |
| 442 | **#811 ath12k `board-2.bin` 的 board 名必须等于本机 PCI device id 拼串** | [04-固件外设.md](sessions/04-固件外设.md) <!-- created=2026-12-01, last=2026-12-01 --> |
| 443 | **#812 无关补丁不要带 `[PATCH N/M]` 编号单件投出** | [28-上游邮件通道.md](sessions/28-上游邮件通道.md) <!-- created=2026-12-02, last=2026-12-02 --> |
| 444 | **#815 列表投递前必须确认订阅完成** | [815-列表投递前必须确认订阅完成-Welcome回执是唯一判据.md](sessions/815-列表投递前必须确认订阅完成-Welcome回执是唯一判据.md) <!-- created=2026-12-01, last=2026-12-01 --> |
| 444 | **#813 binding/驱动 claim 只许对 pristine 上游树取证**：本地 payload 的 binding + 本地驱动 = 循环自证（2026-12-02 0002 spmi-flash-led 三条论断全错被 Luca Weiss 拒、0001 pcie vdda 被 Konrad 判 slop；三问门与判据见正文）。 | [813](sessions/813-binding与驱动claim只许对pristine上游树取证-本地payload循环自证.md) <!-- created=2026-12-01, last=2026-12-01 --> |
| 445 | **#814 判「有没有人回」不能只看 patchwork comments，必须抓 `lore.kernel.org/all/<MID>/t.mbox.gz`** | [814](sessions/814-判有人回不能只看patchwork-comments-必须抓lore-t.mbox.gz.md) <!-- created=2026-12-01, last=2026-12-01 --> |
| 446 | **#816 只 `To:` 维护者、不带列表 Cc 的邮件永远查不到 lore 归档** | [816](sessions/816-只To维护者不进lore-回信必须Cc列表.md) <!-- created=2026-12-02, last=2026-12-02 --> |
| 447 | **#817 机器人评审机检自己会假绿（系列短路 + 缓存不失效）** | [817](sessions/817-机器人评审机检会假绿-系列短路与缓存不失效.md) <!-- created=2026-12-02, last=2026-12-02 --> |
| 448 | **#818 OSK 有两条启动者** | [818](sessions/818-OSK双启动者撞名致会话重启.md) <!-- created=2026-12-02, last=2026-12-02 --> |
| 449 | **#819 跨发行版升级（trixie→forky）撞到的两类硬门** | [819](sessions/819-跨发行版升级的两类硬门-根目录属主与mo归属冲突.md) <!-- created=2026-12-02, last=2026-12-02 --> |
| 451 | **#821 `comm` 截断 15 字符 ⇒ `grep -cx phosh-osk-stev` 恒 0（判据空转，两个 OSK 启动者也判绿）** | [821](sessions/821-comm截断15字符致OSK判据恒0空转.md) <!-- created=2026-12-02, last=2026-12-02 --> |
| 452 | **#822 熄屏时触摸点不亮：phoc 在 output disabled 时先 `return` 再 `notify_activity`** | [822](sessions/822-熄屏时phoc丢弃触摸事件致点不亮.md) <!-- created=2026-12-02, last=2026-12-02 --> |
| 453 | **#823 交叉 sysroot 的 soname 必须对齐设备实际库（gnome-desktop `.so.20` vs `.so.21`）** | [823](sessions/823-交叉sysroot的soname必须对齐设备-forky-gnome-desktop21.md) <!-- created=2026-12-03, last=2026-12-03 --> |
| 454 | **#824 判据命令在设备上不存在时 `cmd \| grep -c` 恒 0，会被读成「功能缺失」** | [824](sessions/824-判据命令不存在时grep-c恒0被读成功能缺失.md) <!-- created=2026-12-03, last=2026-12-03 --> |
| 455 | **#825 判据把像素坐标写死成横屏 ⇒ 设备竖屏时越界，被判成「桌面坏了」** | [825](sessions/825-顶栏颜色判据写死横屏坐标-竖屏越界假FAIL.md) <!-- created=2026-12-03, last=2026-12-03 --> |
| 456 | **#826 OSK 编辑键走 vk 私有 keymap 顺序码 ⇒ 吃 raw evdev 的客户端整条事件被丢** | [826](sessions/826-vk私有keymap顺序码被当成Android-evdev-keycode.md) <!-- created=2026-12-03, last=2026-12-03 --> |
| 457 | **#827 屏熄后 `grim` 0 字节 = `DSI-1 Enabled: no`，不是桌面坏** | [827](sessions/827-屏熄后-grim0字节是DSI-1-Enabled-no不是桌面坏.md) <!-- created=2026-12-03, last=2026-12-03 --> |
| 450 | **#820 自编 Mesa 的 soname 必须带 Debian 修订号** | [820](sessions/820-自编mesa的soname必须带Debian修订号.md) <!-- created=2026-12-02, last=2026-12-02 --> |
| 458 | **#828 `slot-attr.py` 两处静默失效 ⇒ A/B 槽健康门恒 WARN** | [828](sessions/828-slot-attr两处静默失效-partlun未部署与lun解析不认新内核布局.md) <!-- created=2026-12-03, last=2026-12-03 --> |
| 459 | **#829 payload 拷了 `.c` 却没登记 Kconfig/Makefile ⇒ 驱动从未编译，而 DSI「静默不算失败」** | [829](sessions/829-payload拷贝c却未登记Kconfig导致驱动未编译-DSI静默不算失败.md) <!-- created=2026-12-03, last=2026-12-03 --> |
| 460 | **#830 截图看不出 DSI 打包错 ⇒ 竖带只能人眼判** | [830](sessions/830-截图看不出DSI打包错-竖带只能人眼判.md) <!-- created=2026-12-03, last=2026-12-03 --> |
| 461 | **#831「cell 无默认路由 / 出网 100% 丢包」是判据错** | [831](sessions/831-ip-route只看main表与ICMP不适格-cell出网误判.md) <!-- created=2026-12-03, last=2026-12-03 --> |
| 462 | **#832 自建 boot 期 unit「挂 multi-user + 长等网络」会与 `ath12k-rescan` 互锁** | [832](sessions/832-自建boot期unit长等网络与ath12k-rescan互锁.md) <!-- created=2026-12-03, last=2026-12-03 --> |
| 464 | **#834 `device-lock.sh` 与 `lib-device-lock.sh` 算出两个不同锁文件 ⇒ 设备串行化形同虚设** | [834](sessions/834-device-lock与lib锁路径不一致两把锁.md) <!-- created=2026-12-04, last=2026-12-04 --> |
| 463 | **#833 子代理探针继承用户 `WAYLAND_DISPLAY` ⇒ 测试窗口弹到用户 `:0`** | [833](sessions/833-子代理探针继承WAYLAND_DISPLAY弹到用户桌面.md) <!-- created=2026-12-04, last=2026-12-04 --> |
| 465 | **#835 `wake-screen.sh` 从 root 的 SSH 会话跑会把 `RUN_DIR` 解析成 `/run/user/0` ⇒ 恒 rc=3 假阴性；屏 `dpms=Off` 时 `grim` 会** | [835](sessions/835-wake-screen的RUN_DIR解析与grim挂住.md) <!-- created=2026-12-04, last=2026-12-04 --> |
| 466 | **#836 `gdm3`/`gdm` 与 `greetd` 双 display manager 抢 seat0 ⇒ 屏幕「进锁屏又被关掉」，而 `phoc`=1/`--failed`=0 全绿** | [836](sessions/836-gdm3与greetd双DM抢seat0-屏幕进锁屏又被关掉.md) <!-- created=2026-12-04, last=2026-12-04 --> |
| 467 | **#837 刚重启就立刻跑 doctor §46 ⇒ `wifi-ipv4` 假红** | [837](sessions/837-刚重启就立刻跑doctor46-wifi-ipv4假红.md) <!-- created=2026-12-05, last=2026-12-05 --> |
| 468 | **#838 合成器/GSK 自己打的 VK 提示被当成 App 的 Vulkan 失败** | [838](sessions/838-合成器自己打的VK提示被当成App的Vulkan失败.md) <!-- created=2026-12-05, last=2026-12-05 --> |
| 469 | **#839 GLThread「surface 到手前的正常等待」被当成 GL 失败 ⇒ `gles3jni` 长期判 `3-native/gl`，被误列为「真墙②」** | [839](sessions/839-GLThread等待行被当成GL失败.md) <!-- created=2026-12-05, last=2026-12-05 --> |
| 470 | **#840 品牌串判据用大小写敏感 grep ⇒ 漏掉 `/vendor/overlay/Droidloom*.apk` 与 idmap 路径，「maps 面 0 命中」假阴性** | [840](sessions/840-品牌串判据大小写敏感漏检.md) <!-- created=2026-12-05, last=2026-12-05 --> |
| 471 | **#841 `pw-record --target <非节点名>` 静默回退默认 monitor ⇒ 音频隔离判据假通过（假 audible / 假 silent 都能出现）** | [841](sessions/841-pw-record-target静默回退默认monitor.md) <!-- created=2026-12-05, last=2026-12-05 --> |
| 472 | **#842 `pipewire-pulse` 对不存在的 `PULSE_SINK` 静默回退默认 sink ⇒「不存在的 sink」不能当阴性对照** | [842](sessions/842-pipewire-pulse对不存在PULSE_SINK静默回退.md) <!-- created=2026-12-05, last=2026-12-05 --> |
| 473 | **#843 ftrace 每 CPU 环缓冲提到 256 MB ⇒ 设备硬复位（无关机序列、pstore 空，归因未证）** | [843](sessions/843-ftrace环缓冲256MB致设备硬复位.md) <!-- created=2026-12-05, last=2026-12-05 --> |
| 474 | **#844 `AInputEvent` 是 opaque：App 只走访问器，不要用结构体布局推断「输入 ABI 失配」** | [844](sessions/844-AInputEvent是opaque-不要用结构体布局推断输入ABI.md) <!-- created=2026-12-05, last=2026-12-05 --> |
| 475 | **#845 向 ATL 的全部 pipe 盲写事件 ⇒ 污染 looper/命令管道，造出「热循环 + 反复 attach」的假象** | [845](sessions/845-向ATL全部pipe盲写事件会污染looper-只写attachLooper的输入管道.md) <!-- created=2026-12-05, last=2026-12-05 --> |
| 476 | **#846 vscreen 下自动点击用 xdotool（XTEST），swaymsg/wlrctl 无效；首次点击常被焦点吞** | [846](sessions/846-vscreen下自动点击用xdotool-XTEST-swaymsg-wlrctl无效.md) <!-- created=2026-12-05, last=2026-12-05 --> |
| 477 | **#847 同一 UTC 日给同一收件人域重投新版本 ⇒ 维护者当面点名；预检/批准/发送三道门都不判频率** | [847](sessions/847-同一UTC日给同一收件人域重投新版本.md) <!-- created=2026-12-05, last=2026-12-05 --> |
| 478 | **#848 判据正则太宽：`grep -qi audible` 命中备注里的 `AUDIBLE_RMS` ⇒ audible 行改成 silent 仍判绿** | [848](sessions/848-判据正则太宽-备注里的AUDIBLE_RMS让silent也算audible.md) <!-- created=2026-12-05, last=2026-12-05 --> |
| 479 | **#849 `device-ctl tap` 坐标系错：`uinput-touch` 只认 `VS_W/VS_H` 环境变量（默认 1904×3042 竖屏），命令行 W/H 被静默忽略 ⇒ 逻辑坐标点全落偏（实测意图 (560,405) 落到 (365.9,3.47)）** | [849](sessions/849-device-ctl-tap坐标系错-uinput-touch只认VS_W环境变量.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 480 | **#850 跨 dylib 按值枚举「中段插入」变体 ⇒ 判别值整体位移、尺寸不变（升级此类包必须整组换；且别抹 `bl` 目标的 `+0xNN`，objdump 会把共享局部块标成「最近符号+0xNN」，抹掉就造出「调用点被换掉」的假结论）** | [850](sessions/850-跨dylib按值枚举中段插变体-判别值位移尺寸不变.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 481 | **#851 droidloom 61 升级有三个部署缺口，不是「lib64 不自洽」**：① bin 55 + lib64 61 ⇒ composer3 HAL 加载期 5 个 undefined symbol（进程不起、journal 无错）；② 61 `libgui.so` 不在 Android linker 搜索路径 ⇒ surfaceflinger 强引用 `writeLaneGrant` 解析失败、每 5 s 崩；③ ~~61 vold 失败 ⇒ init `reboot_on_failure` ⇒ 整机重启~~ **作废（2026-12-06）：那三行是每次 cell 启动的常态，见 #853**。上机前判定：`scripts/droidloom-symbol-matrix.sh` | [851](sessions/851-droidloom-61升级三缺口-bin-lib64代次-libgui搜索路径-vold整机重启.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 482 | **#852 droidloom 升级只换文件不合并 `cell.json` 的 `android_file_overrides` ⇒ 新版 recipe 新增的覆盖项永远装不上**（表现 = 加载期 `CANNOT LINK` / 进程不起；61 的 `libgui.so` 就是这么缺的）。机检 `scripts/droidloom-cell-override.sh --diff-recipe` | [852](sessions/852-droidloom升级不合并cell-json覆盖项-新recipe覆盖项装不上.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 483 | **#853 droidloom 的 `vold: Failed to open default fstab` / `bootctrl` / `reboot_on_failure` 三行是每次 cell 启动的常态**，后果是 cell 级 init re-exec，不是主机重启（推翻 #851 缺口 3）；判主机重启只认 `boot_id` / `Booting Linux on physical CPU` / `uptime` | [853](sessions/853-droidloom-vold三行是每次cell启动常态-不等于主机重启.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 484 | **#854 droidloom cell 判据三坑**：`ps comm` 15 字符截断（composer3 永远匹配不上）、设备上有多个 `comm=init`（要选 root 含 `system/lib64` 的）、`droidloomctl status` 重启后 1 s 就假绿（真判据 = init pid 变化 + `adb getprop sys.boot_completed=1`） | [854](sessions/854-droidloom-cell判据三坑-comm截断-旧init残留-status假绿.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 485 | **#855 重启取证通道早就在役（`elden-serial-logger` → `/var/log/elden-serial/ttyACM0.log`），先核实在役再按旧文档「接串口」= 白干**；14:0x 那次 abrupt 主机复位在日志里有尾巴（`serial closed 14:02:57` 前最后是 surfaceflinger 退出循环，shutdown/panic 标记 0）。pstore 不是备选（ramoops `record_size=0` + #733 DDR 不跨复位） | [855](sessions/855-串口取证通道早在役-先核实再按旧文档重接等于白干.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 486 | **#856 升级物料清单漏了 recipe：`cell-spec-*.json` 不在 runtime/image 任何发布包里，靠人手拷 ⇒ #852 的覆盖项修复等于没落地**。唯一入口 `scripts/droidloom-61-stage.sh`（--check/--mirror/--push/--selftest），check-doctor §48 A5 守「recipe 缺 ⇒ 判红」；附带：`/tmp` tmpfs 复位即丢（要留 `/root` 副本）、仓内 payload49 `*.img` 是 48 MiB 截断件 | [856](sessions/856-升级物料清单漏recipe-cell-spec不在发布包里.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 487 | **#857 `10.177.0.2:5555` 是 cell 的内部地址（设备侧 `dlh1001 10.177.0.1/30`），adb 必须在设备侧跑**；宿主 `adb -s 10.177.0.2:5555` 恒空、`ping` 恒丢包（宿主只有 `192.168.7.9/24` USB-NCM）。宿主 `adb devices` 里的 `MDX5T…` 是别人的机子 | [857](sessions/857-cell-地址10-177-0-2是内部地址-adb必须在设备侧跑.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 488 | **#858 升级回滚只换二进制不恢复 `cell.json` ⇒ 61 覆盖项指向 55 不存在的源件 ⇒ cell `start-limit-hit`、整机没有 Android**，而 `droidloomctl status` 仍报 "Android is ready"、`systemctl --failed` 仍 0（两个读数都判不出）。修 = `backup_all` 备份 + `rollback` 在 start 前恢复；门 = doctor §48 A6（含反作弊） | [858](sessions/858-升级回滚不恢复cell-json-cell起不来.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 489 | **#859 61 转正窗口被 abrupt 主机复位打断：停 cell 后屏幕色带 → 整机复位，零 panic/shutdown 标记**（pstore 不可用）。6 组对照 + 两条 lane 审计：「孤儿 rollback 并发」「vold reboot_on_failure 序列」均已证伪、链路无可达复位原语 ⇒ 按间歇性/硬件面挂账，并补防线（单实例锁/阶段标记/stop_all 不吞错，doctor §48 A8） | [859](sessions/859-61转正窗口被abrupt复位打断-停cell后色带-无panic.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 490 | **#860 `fborphans` 自匹配把合法上机窗口挡掉**：`pgrep -fc "[f]astboot"` 只挡得住 pgrep 自身，`to-fastboot.sh`/`d23-kdump-run.sh`/`trial.sh` 的命令行含该词就自行命中（实测报「4 个 fastboot」而本机为 0）。修 = 词边界模式 + 自身进程链（沿 ppid 走到 `$$`）排除 + 空 cmdline 排除；判据 = T1 脚本名含该词 ⇒ 0 / T2 真孤儿 ⇒ ≥1 / T3 自身命令行以 fastboot 开头 ⇒ 0 | [860](sessions/860-fborphans自匹配把合法上机窗挡掉.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 491 | **#861 AT-SPI `extents` 不是屏幕坐标**：Wayland 客户端拿不到全局位置 ⇒ 非满屏 surface 上「extents→tap」整块偏移且 **rc=0 静默**（`phosh-mobile-settings` 报 `[0,0,800,576]` 实际渲染在逻辑 ~(53..106,29..35)；GTK4 `text box` 报 `[0,0,868,34]` 真实中心 (506,316)；OSK frame 报 `[0,0,1013,272]` 实际贴底 y≈362）。只有满屏/最大化才偶然对（T80 那次是巧合）。修 = `a11y-click.py --origin DX,DY` + 缺它 **rc=7 拒绝点击**；判据 = 满屏 `CLICKS 0→1`、非满屏带 origin `1→2→3`、缺 origin `3→3` 且 rc=7 | [861](sessions/861-AT-SPI-extents不是屏幕坐标-非满屏会静默点错.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 492 | **#862 `send-preflight --tree` 这条路原本是死的**：①显式 `--tree` 时 tag 仍只在 mainline 树里解析（非 mainline 目标树 ⇒ 恒 rc=2，T103 只修了 `BASELINE.tsv` 分支）；②外部 `--tree` 上真 apply 后不回滚 ⇒ 只 warn「请手查残留」，第二次跑变 `[FAIL] G1`（假红 + 污染用户树）。修 = 在该树里解析 tag / 按 `+++ b/<path>` 逐路径 checkout 回退 / 起手要求外部树干净。附：该 delta 备料件漏 `Signed-off-by`，G3 直接判红 ⇒ 备料件也要过 checkpatch | [862](sessions/862-send-preflight-显式tree-tag解析与外部树不回滚.md) <!-- created=2026-12-06, last=2026-12-06 --> |
| 493 | **#863 门禁固定 `/tmp` 日志路径在并发下互相覆盖**：同一轮 `gate.sh --all` 被两个进程同时跑 ⇒ 都写 `/tmp/<round>-lane-b-selftest.log`，断言（`grep -F` 找小结行）红了而落盘日志里那行明明在（`48/49 PASS`），红绿读数不可信；单跑与 25 次连跑（含 10 次并发双跑）均复现不出。修 = 门内临时文件带 `$$` 唯一名、**不加自动重试**；判据 = 并发双跑都 rc=0（14 ok / 0 FAIL）、`grep -c` 固定名形态 = 0。与 **#410**（`grep -q`+`pipefail` 的 SIGPIPE）是两回事 | [863](sessions/863-门禁固定tmp路径并发互相覆盖.md) <!-- created=2026-12-07, last=2026-12-07 --> |
| 494 | **#864 并行 workflow 子代理「写仓内文件」会撞 `Output path changed after it was claimed.`**：child 记 `status=failed`/exitCode=1，产物其实已完整落盘（本例 `reports/reorg-*-20261208.{tsv,md}` 11/125/66 行、计划 gate 全绿）；反向表现 = 只写了 run artifact、`reports/` 下没有（D10 r47）。处置 = 先 `ls`/`wc` 核盘再决定是否重派；派单只绑一种输出（`output:false` 或固定路径，别让 child 再写第二处），父会话负责把交付物搬进 `reports/` | [864](sessions/864-并行workflow子代理写仓内文件撞Output-path-claim.md) <!-- created=2026-12-08, last=2026-12-08 --> |
| 495 | **#865 ATL 归因正则的子串污染**：GSK 自打行与 `eglGetError` 子串被当 App GL 失败 —— `eglGetError` 逐字包含 `glGetError`，`eglGetError: 12288`(=EGL_SUCCESS) 被数成失败；`(android-translation-layer:…): Gdk-WARNING **: gdk_gl_context_make_current() failed` 是 GSK 自己在宿主合成打的。修 = 显式左边界 `(^|[^A-Za-z_])glGetError`（`\b` 挡不住左边粘着的 `e`）+ 按行首前缀剥第三方告警 + 两份夹具同步；对照两枚（unity 仍 vulkan / oculus 仍 native_symbol）不许动。与 #838/#841 同族 | [865](sessions/865-ATL归因正则子串污染-eglGetError含glGetError与GSK自打行.md) <!-- created=2026-12-08, last=2026-12-08 --> |
| 496 | **#866 `gitlab.gnome.org` 经 IPv4 代理出口一律 406（Fastly `via: varnish`）**：换 UA / 加 Accept / IPv4 直连都 406；`curl -6 --noproxy '*'` 走 CERNET IPv6 ⇒ 网页 200、API 401（= 通且认证照常）。406≠401：前者是出口被 CDN 拦，后者才是 token。处置 = 只换出口，不绕认证、不改 hosts、不关代理 | [866](sessions/866-gitlab-gnome-经IPv4代理出口406-换CERNET-IPv6直连200.md) <!-- created=2026-12-08, last=2026-12-08 --> |
| 497 | **#867 `send-preflight` 拿本仓 `pristine-*` 树当 `--tree` ⇒ G1 恒假红（那棵树 HEAD 已推进到 base+6，pre-image 不在）；cover letter 也被 G5 判红、cover 不绿则整包 FAIL** | [867](sessions/867-send-preflight拿pristine树当tree恒假红-cover也会被G5判红.md) <!-- created=2026-12-08, last=2026-12-08 --> |
| 498 | **#868 手写系列 `SEND.sh` 发完不记账 ⇒ 频率门对刚发出的那封是瞎的（同日第二封 `--check` 仍 clear）**：`--record --from-log logs/sent-*.txt --when <ISO>` 必须手工补；判据 = `--stats` 末行 + 补记后同 `--check` 变 BLOCKED | [868](sessions/868-手写SEND-sh发完不记账-频率门对刚发的封是瞎的.md) <!-- created=2026-12-08, last=2026-12-08 --> |
| 499 | **#869 `firmware-swap-a-class.sh --rollback --yes` 按 ledger 倒回**所有**历史行（含半年前的 haptic 件）⇒ 越出本轮 apply 范围**：判据 = dry-run 行数 > 本轮 apply 行数且含更早日期；处置 = 定向手工回滚 + sha/功能面双复核，长期 = 加 `--since`/batch 选择器 | [869](sessions/869-firmware-swap-rollback按ledger倒回所有历史行-越出本轮范围.md) <!-- created=2026-12-08, last=2026-12-08 --> |
| 500 | **#870 `doctor §51` S2 自检读**生产** pending 台账：有合法到期项就判红（ATTN=真信息），pre-commit 被卡**：判据 = `close-txn --only pending --json` 的 `due=N` 与「把 trigger.date 推后即 PASS」；长期 = S2 改桩台账（due=0/due=1 各断言一次） | [870](sessions/870-doctor51-S2自检依赖仓内due数-有合法到期项就卡pre-commit.md) <!-- created=2026-12-08, last=2026-12-08 --> |
| 501 | **#871 文档里的 `scripts/send-mail-ustc.py` 是旧路径（真件在 `~/.local/bin/send-mail-ustc.py`，本仓全史无此文件）**：判据 = `ls scripts/send-mail-ustc.py` 不存在 + `git log --all -- scripts/send-mail-ustc.py` 空；处置 = 一律用 `~/.local/bin/…`，仓内带 `scripts/` 前缀的引用只是历史叙事 | [871](sessions/871-文档里的scripts-send-mail-ustc-py是旧路径-真件在local-bin.md) <!-- created=2026-12-08, last=2026-12-08 --> |
| 502 | **#872 doctor 子门以 100644 入库 ⇒ `timeout "$f"` 报 Permission denied、段输出非空 ⇒ 「无 [FAIL]」计绿，两门（59/60）从未执行过**：判据 = `git ls-files -s scripts/doctor/ \| awk '$1!="100755"'` 出 2 行；修法 = `chmod +x` + 调度器加 `[ -x "$f" ]` 失败即 FAIL（阴性对照：`chmod -x` 后 `--only 60` 必红） | [872](sessions/872-doctor子门模式位100644-从未执行却计绿.md) <!-- created=2026-12-08, last=2026-12-08 --> |
| 503 | **#873 关机「只剩光标卡住」的根因 = `gnome-session-init-worker` 不响应 SIGTERM，`session-c1.scope` 等满 90 s 才 SIGKILL**（电源键在 shutdown 中被丢弃 ⇒ 只能长按断电）：判据 = `systemctl show session-c1.scope -p TimeoutStopUSec`=1min30s + 干净重启两次 scope 停耗时 90.05/90.23 s；修法 = shutdown 类服务 `elden-reap-session-worker`（10 s 宽限后 `pkill -KILL -f "[g]nome-session-init-worker"`）；同时更正 #829 的归因 | [873](sessions/873-关机卡90秒光标的根因是gnome-session-init-worker不理SIGTERM.md) <!-- created=2026-12-08, last=2026-12-08 --> |
| 504 | **#874 新的门自测在 pre-commit hook 下必挂：hook 导出 `GIT_INDEX_FILE`/`GIT_DIR` ⇒ 夹具 `git init`/`worktree add` 建不出来（手工 5/5、hook 1/5，方向随机）**：判据 = `GIT_INDEX_FILE=.git/index bash <门> --selftest` 与手工跑结论不一致；修法 = 自测入口先 `unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX GIT_QUARANTINE_PATH`；已修 = `scripts/tree-lease.sh`、`scripts/doctor/62-tree-lease.sh`、6 处 tree-lease 调用面（`rambuild`/`check-series-selfcontained`/`patch-claim-check`/`send-preflight`/两个 dts gate） | [874](sessions/874-门自测在pre-commit-hook下必挂.md) |
| 505 | **#875 补丁草案/中间产物只落在 `/tmp/<tree>` 里 ⇒ 树一回收就永久丢失（T69 三枚草案实证，`/tmp` 归档器只捕顶层未跟踪件）**：判据 = 报告写「草案在 `/tmp/x`」但 `ls patches/upstream/<系列>` 不存在；硬线 = **产物当天落 `patches/`**，`tree-lease release` 前先 `git -C <tree> status --porcelain` | [875](sessions/875-草案只落tmp树里树回收即永久丢失.md) |
| 506 | **#876 派单写了过期的件代次/目录名 ⇒ 子代理在仓库考古空转、零产物（r67 lane c：「v11 备料」早已整件归档到 `archive/topics/patches-upstream/`、当前件是 v12）**：判据 = 子代理 22 min 零落盘 + 末条工具是 `for-each-ref`/全仓 `git log`；硬线 = **派单里每个路径/代次当场 `ls` 过**、任务书要求先落盘再深入、卡在单次模型调用直接 stop 重派 | [876](sessions/876-派单写过期的件代次-子代理考古空转.md) |
| 507 | **#877 频率门把邮件列表地址当个人域地址 ⇒ 一封列表投递（`linux-firmware@kernel.org`）连带封掉当天所有 `kernel.org` 个人联系；且硬门无审计改道口**：判据 = `send-rate --check` 输出里出现域名键而收件人只有列表地址；修法 = `is_list_addr()` + `effective_keys()` 现算 + `--override-reason`（append `versions/send-log-overrides.tsv`） | [877](sessions/877-频率门把邮件列表当个人域-误拦跨子系统回信.md) |
| 508 | **#878 systemd 依赖列表（`After=`）不能经 drop-in 重置**（空赋值只重置 drop-in 自身贡献）；RAM 冷起上 `After=multi-user.target` 的 `ath12k-rescan` 被 `TimeoutStartSec=240` 的传感器同步拖到 +249 s：判据 = 装 drop-in 后 `systemctl show -p After` 仍含 multi-user；修法 = 整件替换主 unit（`After=systemd-udevd` + `ExecStartPre=/bin/sleep 20`），实测 +9.3 s | [878](sessions/878-systemd依赖列表不能经drop-in重置-与RAM冷起饥饿.md) |
| 509 | **#879 `send-rate.py` 重复给 `--cc` 只保留最后一个**（覆盖语义，非累加）⇒ 6 键的收件面被算成 2 键、频率门**假绿**：判据 = 同一封逗号合并写法 `keys=6` vs 逐 `--cc` 写法 `keys=2`；处置 = 一律合并成单个 `--cc`，`send-preflight`/门里逐 `--cc` 拼参数处逐一复查（本轮不修代码） | [879](sessions/879-send-rate重复cc只取最后一个-频率门假绿.md) |
| 510 | **#880 门禁 `ls -1t "$glob"` 加引号 ⇒ glob 不展开 ⇒ 产物在盘也判「缺报告」**（r69 首版 `latest()`，2 个 lane 假红；修后 2 FAIL → 9 PASS）；同族第二个 = `--all` 里两个 lane 共用 `reports/droidloom-*-r69-*` 族通配，后落盘的 lane e 报告把 lane c 的判据接走：硬线 = **lane 门禁只认显式文件名，不跨 lane 用族通配** | [880](sessions/880-门禁latest用引号包glob判据假红.md) |
| 511 | **#881 子代理 `nohup device-lock.sh sleep 7100` 后台占锁 ⇒ 模型连接错误后留 2 小时空锁**：判据 = `--status` 的 holder 是 `sleep`；处置 = kill 进程树 + 核对设备未受影响；硬线 = 持锁只用「就地包命令」或「前台 `bash -c`」，**禁后台 sleep 占锁**；凡持有型资源（设备锁/build-slot/mem-slot/后台进程）收口必逐项核 | [881](sessions/881-子代理后台nohup占用设备锁-失败后留2小时空锁.md) |
| 512 | **#882 bluez `a2dp-sink` 的 monitor tap 不能用于左右声道归因**（ch1=混合 / ch2 恒 0 ⇒ 会误判「主机丢左声道」）；同一事件里空口抓帧（btmon ACL TX → 剥 RTP → SBC 帧头 mode 位 + ffmpeg 解码）证明两边满幅、丢掉的在耳机固件。配套坑：`busctl get-property … Configuration` 按**十进制**打印字节（`20 21 2 39`=0x14 0x15 0x02 0x27）。硬线 = 归因「主机 or 耳机」只认空口帧；monitor 只证「有没有流」。修法侧：SBC channel-mode 由 pipewire `sbc_channel_modes[]` 硬编码，无配置项 | [882](sessions/882-bluez-sink-monitor不能用于左右声道归因-须空口抓帧.md) |
| 513 | **#883 复核取数三坑：跨层（ssh/adb 双层引号）`\"key\"` 折叠 ⇒ 假「找不到」；`grep -c` 空输入恒 0 ⇒ 假「计数 0」；`package-state.json`（陈旧状态件）当版本源 ⇒ 假「回滚没回」**：判据 = 远端执行的实际 grep 模式已变形 / 输入为空 / 两个同名 release 文件 mtime 不同；修法 = 模式落文件或 `grep -F` 单引号 + 取数带原文 + 先断输入非空 + 版本只认 `package.json` |
> 会话条目索引（逐文件）：`sessions/883-复核取数三坑-跨层引号折叠-grep-c空输入-状态件当版本源.md`（#883 的三条取数坑）
