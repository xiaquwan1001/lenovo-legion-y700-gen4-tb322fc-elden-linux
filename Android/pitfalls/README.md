# Android（原生 ZUXOS / 双系统侧）踩坑索引

> **范围**：原生 Android 侧（ZUXOS/原厂安卓、A/B 槽、ABL、GPT、super LP、EDL/fastboot、AVB/KSU、debug adb、recovery）。
> **不纳入**：容器类（droidloom / waydroid / atl）与 Linux 根/桌面的条目，仍在 `device/pitfalls/sessions/`。
> **SSOT 声明**：本目录是 **Android 侧摘要**，只用于索引与快速判据；每条结论的权威源是下列「原文件指针」，冲突时**以 `device/pitfalls/sessions/` 与 `device/docs/` 为准**。
> 正文：`android-native-pitfalls.md`（按主题归类，每条 = 判据一句 + 因果 + 证据指针 + 规避/门禁）。
> 设备/分区/槽位/双系统布局口径：`../docs/android-device-layout.md`（SSOT = `device/docs/DEVICE/README.md`）。
> 状态词只用「**未解 / 未证实 / 未上机**」；已被后续证据推翻的条目在条目里显式标「作废」。

## 索引表（编号 | 结论一句话 | 原文件指针）

### 槽位 / GPT / ABL

| 编号 | 结论一句话 | 原文件指针 |
|---|---|---|
| SL-01 | A/B 槽会漂移；Android 卡启动动画（数据完好）第一步 = 试另一槽，别急清数据 | `device/pitfalls/sessions/01-引导fastboot重启交接.md` #1 |
| SL-02 | ABL 按**活动槽**选 UFS boot LUN（a→LUN1，b→LUN2）；本机两槽是两代引导固件（Jun11 / May14） | `device/pitfalls/sessions/148-卡fastboot根因是引导固件代次与槽位脱钩.md` #484 |
| SL-03 | 「只能进 fastboot」判据表：logfs 里 `UFS Boot LUN` 与槽位不配对 / 无 `Booting from slot` / 总时长 ~7.8 s vs ~13.3 s | 同上 #484 |
| SL-04 | 非原厂 GPT（LUN0 改名/多出条目、LUN4 槽属性非 stock）本身就是「全镜像 Device Error」的单变量根因 | `device/docs/DEVICE/README.md` §1.1（2026-11-17 20:0x 块） |
| SL-05 | `fastboot --set-active` 是**复合非幂等**动作（搬 type GUID + 改 active + 切 boot LUN）；禁连调、禁中断 | `device/pitfalls/sessions/329-fastboot卡死的三层真因-GUID占位与LUN错配.md` #697 §6；`Android/android-aslot-redeploy-20261225.md` §2.2 |
| SL-06 | `ValidateSlotGuids`：`boot_<s>` 与 `abl_<s>` 的 **type GUID** 相同即被 ABL 拒（b 侧出厂占位 GUID）；要查偏移 0 的 type GUID 而不是偏移 16 的 unique GUID | `device/pitfalls/sessions/329-…` #697 §2/§6 |
| SL-07 | 已处于「GUID 侧 ≠ ACTIVE 侧」半完成态时 `--set-active` 修不了（只同步翻），必须直接改表 `gpt-slot-swap-guids.py` + `linux-gpt-apply.sh` | 同上 #697 §6 |
| SL-08 | 切槽两工具语义不同：`fastboot --set-active` 清 bit7 且 retry=7；本地 `eldroid-bootctl slot set-active` 不清 UNBOOTABLE ⇒ 假恢复 | `device/pitfalls/sessions/313-切槽两工具语义不同-本地工具假恢复.md` #677 |
| SL-09 | 实验前必须先读槽属性：`boot_a` byte6 bit7=UNBOOTABLE 时 ABL **直接跳过**，整轮失败样本全部污染 | `device/pitfalls/sessions/308-unbootable槽标志污染整轮实验.md` #672 |
| SL-10 | bit7 判据**按槽基线**：`boot_a` 原厂 `0x77`（bit7=0），`boot_b` 原厂 `0xf3`（bit7 本来就是 1） | `device/pitfalls/sessions/314-boot_b的bit7原厂就是1.md` #678 |
| SL-11 | `qbootctl` 不显示 retry/unbootable；读准要用 `slot-attr.py show`；a 槽「起不来」第一件事是查 `boot_a` 属性 | `device/pitfalls/sessions/327-a槽起不来先查boot_a的GPT属性.md` #695 |
| SL-12 | Linux 侧 `qbootctl -s` 可切 active、`dd` 可写分区件；`-u`（标 unbootable）因要改 bLun 必失败 | `device/pitfalls/sessions/340-Linux侧切槽与写分区都不需物理键.md` #707；`151-…` #487；`333-…` #701 |
| SL-13 | ABL 会自己写槽位 retry（`boot_b` 7→6），「零写盘」只对 agent 动作成立；每轮崩后核 slot info 并补 retry=7 | `device/pitfalls/sessions/173-reboot-bootloader卡死Linux与ABL写槽位retry.md` #525 |
| SL-14 | 「有 boot 分区备份」≠「可回滚」：写 boot 前必须先抓 `logfs` + LUN4 GPT 双表 + `misc` + `getvar all` 基线 | `device/pitfalls/sessions/147-有boot分区备份不等于可回滚.md` #483 |
| SL-15 | 改**非活动槽**属性正解 = `slot-attr.py` 直写 LUN4 主备双表 + 重算 CRC + 读回；写 GPT 后 `/dev/sde` 消失 ~3 s 属正常 | `device/pitfalls/sessions/151-槽属性直写LUN4与三窗口不被写.md` #487 |
| SL-16 | 分区名 → LUN 归属是**查表 + sysfs 反查**（`partlun.py`，112 个标签），不是猜；`slot-attr.py` 带 LUN 闸 | `device/pitfalls/sessions/318-分区名到LUN归属要查表加反查.md` #686 |
| SL-17 | `slot-attr.py` 两处静默失效：`partlun.py` 未部署 + LUN 解析只认旧 sysfs 布局 ⇒ A/B 健康门恒 WARN | `device/pitfalls/sessions/828-slot-attr两处静默失效-partlun未部署与lun解析不认新内核布局.md` #828 |
| SL-18 | `sgdisk --new` 默认对齐会把奇数起点挪 +1 扇区 ⇒ ext4 起不来；必须 `--set-alignment=1` 并逐字节核 `First sector` | `device/pitfalls/sessions/137-sgdisk默认对齐挪动分区起点.md` #473 |
| SL-19 | 「a 槽 unbootable 挡回落」只挡一次：ABL 会自己把活动槽切到 a 并清掉 unbootable 位 | `device/pitfalls/sessions/151-…` #487 追加条 |

### super LP

| 编号 | 结论一句话 | 原文件指针 |
|---|---|---|
| SP-01 | super 内逻辑分区必须按 **LP extents 真实映射**写，不能假设连续 LBA（`system_a` 15 段；写错会覆盖 `system_ext_a`） | `Android/android-aslot-redeploy-20261225.md` §3.3/§4 |
| SP-02 | LUN0 无空闲；`super` 可直接读：解析头 2–8 MiB 的 LP 元数据得 extent `{offset,len}` | `device/pitfalls/sessions/03-存储分区持久化.md` #18；`Android/android-aslot-…` §3.3 |
| SP-03 | `split-super`（`super_1..8`）必须「缺片即硬拒」，但**别泛化到 userdata**（官方包刻意不带件） | `device/pitfalls/sessions/319-split-super缺片硬拒但别泛化到userdata.md` #687 |
| SP-04 | pending 镜像一律只读：rw `loop` 挂载一次就会改 ext4 superblock/inode metadata 导致 sha 漂移 | `device/pitfalls/sessions/351-loop挂载pending镜像会改superblock导致sha漂移.md` #718 |

### EDL / fastboot

| 编号 | 结论一句话 | 原文件指针 |
|---|---|---|
| EF-01 | 本机 ABL **无 `fastboot fetch`**；备份三选一 = 官方包解出 / 设备侧 `dd` / EDL 读回 | `device/pitfalls/sessions/39-能力靠实测不靠help：fastboot无fetch与同类记错.md` #290 |
| EF-02 | 能用 `fastboot flash` 就不进 EDL；`qdl reset` 报 `Command aborted` 后设备可能不可枚举 | `device/pitfalls/sessions/949-能用fastboot却进EDL写分区-qdl-reset-aborted后设备不可枚举.md` #949 |
| EF-03 | 本机 loader 不放行 `peek`（EDL 直读 DDR 不可用）；正向 = `fastboot oem edl` 可用、`edl-ng` 可用、`edl-ng reset` 回 Linux | `device/pitfalls/sessions/150-EDL-peek本机loader不支持.md` #486 |
| EF-04 | EDL 会静默给错数据（`--lun` 错不报错 / 大块读失联 / 写路径不信退出码）；第二把尺子 = `qdl sha256` 设备端摘要；LBA 单位 = 4096 B | `device/pitfalls/sessions/305-edl静默给错数据-用qdl设备端sha256当第二把尺子.md` #669 |
| EF-05 | fastboot 不能跑批量/封装脚本；失败后进「脏」状态用 `fastboot reboot bootloader` 清；`boot.img` 必须 ≤96 MiB | `device/pitfalls/sessions/01-引导fastboot重启交接.md` #3/#4/#6 |
| EF-06 | `fastboot boot` 有**三种终态**（拒 / 复位回落 / 挂 logo）；`usb_read failed` 只 = ABL 接手，**不等于载荷执行** | `device/pitfalls/sessions/145-交棒不等于载荷被执行.md` #481 |
| EF-07 | 同镜像同 header `fastboot boot` 可三次三结果 ⇒ 判据写统计式；82 MB 镜像会让 ABL 自己挂死在 logo（退回要物理断电） | `device/pitfalls/sessions/146-fastboot-boot判定非确定性与槽位启动不可恢复态.md` #482 |
| EF-08 | `fastboot boot` 的镜像会活过普通暖复位；要退回 `boot_b` 必须经一次 bootloader 往返并核 `uname -r` | `device/pitfalls/sessions/90-fastboot-boot镜像存活于暖复位.md` #406 |
| EF-09 | 一切写盘判据只认**读回**（EDL read / `dd | sha256sum`）；不接受「Writing OKAY / 传输完成」 | `device/pitfalls/sessions/01-…#3`；`151-…#487`；`device/docs/DEVICE/README.md` §1.7 |

### AVB / debug / 属性

| 编号 | 结论一句话 | 原文件指针 |
|---|---|---|
| AV-01 | 两槽 AVB 密钥不同：a 槽 `2597c218…`、b 槽 `8fcb864f…`；该机对 hash descriptor 与部分 chain key 不一致宽容，只有 `boot` 链 key 不匹配致命 | `device/pitfalls/sessions/13-AVB免签KSU.md` #61 |
| AV-02 | 免解 BL root 原理 = 改过的 `abl`（信任自签 key）+ 自签 `vbmeta` 必须**配套**一起刷；核对 build fingerprint（`ZUXOS_1.5.10.259_260611_PRC`） | `device/pitfalls/sessions/08-恢复Android免解BLroot资产.md` #39 |
| AV-03 | 本机已 unlocked（`verifiedbootstate=orange`、`veritymode=disabled`）⇒ 不必刷改过的 `abl_a`（唯一砖点） | `device/pitfalls/sessions/13-…` #63 |
| AV-04 | `init_boot_a` 已是 KSU 补丁版、`init_boot_b` 是 Magisk 版；KSU 的 `init_boot+vmeta` 须自洽一对，descriptor 尺寸也会变（2465792 vs 2850816） | `device/pitfalls/sessions/13-…` #62 |
| AV-05 | 同镜像「a 起不来 / b 起得来」先比 `vbmeta` **Flags**（0 = 校验开，3 = VERIFICATION_DISABLED+HASHTREE_DISABLED） | `device/pitfalls/sessions/193-flashed判据五坑与vbmeta分支.md` #598 |
| AV-06 | `boot` 是 **chained AVB** 分区：自签必须 AOSP testkey（sha1 `2597c218`）+ rollback `1738713600` + 3 条 prop，缺任一被 ABL 拒 | `device/docs/DEVICE/README.md` §1 表（BL 行） |
| AV-07 | debug adb 把 `ro.debuggable`/`ro.force.debuggable` 改 1 ⇒ Settings 开发人员选项崩（打开 logpersist 控制器 + SELinux 拒绝）；只保留 vendor init 强制 adb | `Android/android-aslot-redeploy-20261225.md` §3.6/§4 |
| AV-08 | 运行中 Android 的 `adb exec-out tar …Android/data` 得**明文**（FBE 已透明解密）；raw 分区 dump 是密文 | `device/pitfalls/sessions/08-…` 八之二 |

### 取证与观测

| 编号 | 结论一句话 | 原文件指针 |
|---|---|---|
| EV-01 | `logfs` 只有 **seg0** 被 ABL 覆写；seg1–9 是出厂模板（异机 ECID 0x045AC096892B）⇒ 判历史只看 seg0 并核 ECID/容量 | `device/pitfalls/sessions/148-…` #485/§索引回填 149 |
| EV-02 | `logfs` 看不到失败那一发，且恢复动作（`set_active b`+reboot）会覆盖它 ⇒ 失败后**先拷 logfs 再恢复** | `device/pitfalls/sessions/193-…` #594 |
| EV-03 | ABL 日志在 LUN4 LBA 409595 的 8 MiB `logfs`，FAT12 卷内 `UEFILOG1.TXT`；最新一条在 **offset 0**（环回写） | `device/pitfalls/sessions/329-…` #697 §1/§6 |
| EV-04 | `Image size : 4096 Bytes` 不是通用判据（机型相关）；`17ef:7f3d` 是 Android MTP 不是下载模式 | `device/pitfalls/sessions/147-…` #483；`151-…` #487 追加 |
| EV-05 | 裸 `adb`/`fastboot` 探测会把命令发给同总线的另一台手机；`adb` 必带 `-s <SN>`；锁 fd 用 `9>&-` 防泄漏进 adb fork-server | `device/pitfalls/sessions/66-裸adb探测把命令发给同总线另一台手机.md` #371 |
| EV-06 | 主机 PATH 里没有 `fastboot`（在 `~/.local/opt/platform-tools`）⇒ 脚本「工具存在性」判据假 MISS；一律走 `lib-hosttools.sh` | `device/pitfalls/sessions/331-主机PATH里没有fastboot-脚本preflight假MISS.md` #699 |
| EV-07 | 失败点在内核之后 + 该态 USB 不枚举 + pstore 无 panic ⇒ 已**不可取证**，下一步先造通道，不是再换变量 | `device/pitfalls/sessions/339-a槽三发同现象-先造日志通道再换变量.md` #706 |
| EV-08 | 原厂 recovery 的「双清」只格式化 `userdata` + `metadata`；fstab 无 `super`/`linux17`/`boot_b` 条目 | `device/pitfalls/sessions/339-…` 附 |
| EV-09 | 原厂 recovery 里 `adb reboot bootloader` 会写 `misc` BCB=`bootonce-bootloader`；ABL 不采纳它，只是痕迹 ⇒ 取样前先清 BCB | `device/pitfalls/sessions/334-set-active后ABL走recovery-recovery会写BCB.md` #702；`333-…` #701 |
| EV-10 | 首启/恢复出厂后停 Lenovo logo **~72 s** 是正常；打断 = ABL 记一次失败（retry −1）；主机侧等待预算 ≥180 s | `device/pitfalls/sessions/315-首启logo停留72s属正常.md` #679 |
| EV-11 | ABL 自动落盘裁剪按**全路径** `-t-` 排序被目录名连字符切开 ⇒ 留下最旧、删掉最新 | `device/pitfalls/sessions/935-ABL-dump裁剪按全路径排序-t-被目录名连字符切开-留下最旧删掉新件.md` #935 |
| EV-12 | `flash-b.sh --reboot` 先 `sysrq-b` 后才拍启动指纹 ⇒ 换代判据恒假、白等满 180 s | `device/pitfalls/sessions/898-flash-b先重启后拍指纹-换代判据恒假白等180s.md` #898 |
| EV-13 | 计时判据只作正控（硬复位会剪断）；振动不是判据（FU 无 haptic）；读 logfs 先数条数并核 `UEFI Ver`；`oem sbread` 只在自家 UEFI | `device/pitfalls/sessions/193-…` #593/#595/#596/#597 |
| EV-14 | 判别「谁的责任」最省一发 = 把正在跑的槽内容逐字节刷进另一槽，再比失败形态 | `device/pitfalls/sessions/193-…` #599 |

### 关机 / 时序

| 编号 | 结论一句话 | 原文件指针 |
|---|---|---|
| TM-01 | 进 fastboot/fastbootd 的唯一软入口 = `systemctl reboot --reboot-argument=bootloader`（封装 `lib-soft-bootloader.sh`）；`reboot2` 已换拒绝壳且重建 rootfs 会装回 | `device/pitfalls/sessions/588-reboot2退役-设备上换成拒绝壳.md` #749；`device/pitfalls/sessions/333-…` #701（含 11-24 更正） |
| TM-02 | `eldroid-bootctl reboot bootloader`（PSCI 暖复位）后立刻 `fastboot boot` 实测黑屏+崩坏，且命令偶发卡死关机路径 | `device/pitfalls/sessions/286-暖复位后立刻fastboot-boot不可靠.md` #650；`173-…` #525/#542 |
| TM-03 | Linux 关机被 `session-c1.scope` stop timeout 拖 ~90 s（`audio-share-client` 挂 `user@1001`）⇒ 软重启到 fastboot 预算 ≥186 s | `device/pitfalls/sessions/954-Linux关机等待用户服务退出可拖90s-实测session-c1超时audio-share-client要等user-1001.md` #954；`Android/android-aslot-…` §2.1/§4 |
| TM-04 | ABL 跳转异类载荷后 ~1–2 s 整机掉电 ⇒ 观测窗口只有 1–2 s（该窗口内是否真进入载荷**未证实**） | `device/pitfalls/sessions/144-ABL跳转后1-2秒整机掉电.md` #480 |

## 未纳入与源清单核对

| 源条目 | 处置 | 原因 |
|---|---|---|
| `600-Android出宿主键盘需要宿主键盘焦点…` | 未纳入 | droidloom 容器类 |
| `826-vk私有keymap顺序码被当成Android-evdev-keycode` | 未纳入 | droidloom 容器类 |
| `857-cell-地址10-177-0-2是内部地址-adb必须在设备侧跑` | 未纳入 | droidloom cell 容器类（其中「宿主 `adb devices` 见他人手机」口径已由 EV-05 与 `device/docs/DEVICE/README.md` §1.6 覆盖） |
| `95-fastboot-boot到disk-root坏掉的镜像后全静默` | 未纳入 | Linux 根/ramdisk 侧，不是原生 Android |
| `939-*` | 源不存在 | 文件清单里无 `939-` 前缀；已用同族的 `935-`（ABL dump 裁剪）与 `949-`（fastboot→EDL）覆盖 |
