# 原生 Android 侧踩坑判据集（ZUXOS / 双系统）

> **角色**：`Android/pitfalls/README.md` 索引表的正文。只写**判据 + 因果 + 证据指针 + 规避/门禁**，不复写会话原文。
> **权威源**：`device/pitfalls/sessions/<原文件>`（编号 `#NNN` 为全局 pitfall 号）与 `device/docs/DEVICE/README.md`。
> **状态词**：只用「未解 / 未证实 / 未上机」；被后续证据推翻的条目显式标「作废」。
> **机器/单元**：除非另注，实测均为 U2（`HA2EXB0E`，16+512，SM8750P，UFS 4.0，LUN0=`/dev/sda`、LUN4=`/dev/sde`，4096 B 扇区）。

---

## 1. 槽位 / GPT / ABL

### SL-01 A/B 槽会漂移；Android 卡启动动画先试另一槽
- **判据**：进过 Android/TWRP/多次 `fastboot boot` 后 `current-slot` 可能 a↔b；「卡启动动画但数据完好」第一步 = 切另一槽试，不是重刷/清数据。
- **因果**：两个槽的引导链/固件代次不同，ABL 对活动槽做校验与启动；漂到不配套的槽就会停在动画。
- **证据**：`device/pitfalls/sessions/01-引导fastboot重启交接.md` #1（2026-09-29 实测 `current-slot=b` 卡动画，仅 `--set-active=a`+`reboot` 即进系统）。
- **规避/门禁**：先 `fastboot getvar current-slot`；**口径边界**：本条只用于「卡动画、数据完好」的恢复，**不得**读成「日常切槽用 `--set-active`」（见 SL-05/SL-08）。

### SL-02 活动槽 ↔ UFS boot LUN 必须配对；本机双代引导固件并存
- **判据**：`slot=a` → `UFS Boot LUN: 1`（`xbl_a` + UEFI `6.0.260611`，Jun 11）；`slot=b` → `UFS Boot LUN: 2`（`xbl_b` + UEFI `6.0.260514`，May 14）。
- **因果**：ABL 按活动槽选 boot LUN；本机 LUN1/`*_a` = 259 原厂（Jun 11），LUN2/`*_b` = 上一版（May 14）。「卡 fastboot」那次是 `slot=b` 却跑在 `LUN1`。
- **证据**：`device/pitfalls/sessions/148-卡fastboot根因是引导固件代次与槽位脱钩.md` #484（gen-代次台账、ABL 字符串 `Boot lun mismatch switch from 2 to 1`）；`device/docs/RUNBOOK-BRINGUP/GPT-MINIMAL-DESIGN.md` §2.4。
- **规避/门禁**：两槽都保留、代次不得单改一半；`--set-active` 是唯一零成本切槽/回退手段（`#484`）。

### SL-03 「只能进 fastboot」判据表（logfs）
- **判据**：三条同时命中 ⇒ 引导固件代次与槽脱钩，先试另一槽，**不要刷分区**：
  1. `logfs` 里 `UFS Boot LUN` 与 `current-slot` 不配对；
  2. **无** `Booting from slot (_x)`；
  3. 总时长 ~7.8 s（`Start EBS[78xx]`）而正常 ~13.3 s（`Start EBS[133xx]`）。
- **因果**：UEFI 代次读错槽 → EBS 后直接落 fastboot，全程不尝试启动槽位。
- **证据**：`device/pitfalls/sessions/148-…` #484（判据表 + 取证命令：`edl.py r logfs/uefi_a/uefi_b/abl_a/devinfo/misc` + `scripts/logfs-decode.py`）。
- **规避/门禁**：EDL 权限 `05c6:9008` 需 udev 规则 + **`udevadm control --reload-rules && udevadm trigger --subsystem-match=usb --action=change`**（只 reload 不 trigger 不生效）；`devinfo` 的 `u.1.1.1` 三字节是正常标志位（unlocked / unlock_critical / charger_screen），别清。

### SL-04 非原厂 GPT 本身就是「全镜像 Device Error」的单变量根因
- **判据**：全量刷回原厂分区仍卡 fastboot、`fastboot boot` 对合法镜像也 `Device Error` 时，先查 LUN0/LUN4 GPT 是否非原厂（改名/多出 `linux17`+`eldenesp`、槽属性非 stock）。
- **因果**：2026-11-17 19:2x 只写回 88 KiB GPT 就把「全镜像 `Device Error`」变成「ABL 真的去启动」；此前「硬件故障/送修」判读全部作废。
- **证据**：`device/docs/DEVICE/README.md` §1.1（2026-11-17 20:0x 块）；`device/pitfalls/sessions/329-…` #697（LUN4 与出厂逐条目比 type GUID/LBA 全同、只有 attribute 不同，仍能出现 `Device Error`）。
- **规避/门禁**：动表前 `scripts/linux-gpt-dump.sh` 六 LUN 主/备表落盘 + `scripts/android-linux-coexist-check.py` rc=0；写后逐字节读回 + 设备端 sha256。

### SL-05 `fastboot --set-active` 是复合非幂等动作（禁连调/禁中断）
- **判据**：一次 `set_active` 同时做三件事：对每对 `X_a/X_b` **交换 type GUID**、改 ACTIVE 位、切 UFS boot LUN 1↔2。
- **因果**：源码 `PartitionTableUpdate.c` 的 `SetActiveSlot`/`SwapPtnGuid`；任一次中途没走完（超时 / `getvar` 无回包 / 人工打断）就留半完成态（见 SL-06/SL-07）。
- **证据**：`device/pitfalls/sessions/329-…` #697 §6；`Android/android-aslot-redeploy-20261225.md` §2.2（明确「禁止连续/中断调用；单发 + 读回 `current-slot`」）。
- **规避/门禁**：单发 + 读回 `fastboot getvar current-slot`；`fastboot devices` 有 SN 但 `getvar` 无回包 = ABL 半挂，只能物理长按电源。

### SL-06 `ValidateSlotGuids`：boot_<s> 与 abl_<s> 的 **type GUID** 必须不同
- **判据**：`boot_<s>` 与 `abl_<s>` 的 PartitionTypeGUID 相同 ⇒ ABL 判 `does not have valid guids`（`EFI_DEVICE_ERROR`）；随后还有 LUN 判据（`_a`↔LUN1、`_b`↔LUN2）。
- **因果**：b 侧未开通，`boot_b`/`abl_b` 类型同为出厂占位 `77036CD4-03D5-42BB-8ED1-37E5A88BAA34`（LUN4 出厂表 22 个分区共用）；canonical 侧（a）不会相同（boot=`20117f86…`、abl=`bd6928a1…`）。
- **证据**：`device/pitfalls/sessions/329-…` #697 §2/§6（`ValidateSlotGuids()` 与 `SetActiveSlot` 源码行号）。
- **规避/门禁**：判 GUID 只看**条目偏移 0 的 type GUID**，不是偏移 16 的 unique GUID；每次改表后对每对 `boot_*`/`abl_*` 单打比较。

### SL-07 半完成态（GUID 侧 ≠ ACTIVE 侧）只能直接改表修
- **判据**：`fastboot --set-active a|b` 只能把错配**原样留着**（`SwitchPtnSlots()` 只在请求槽 ≠ 当前 ACTIVE 时调用，GUID 侧与 ACTIVE 侧永远同步翻）。
- **因果**：错配是人工单改 ACTIVE 位（`slot-attr.py --active`）造成的半完成态。
- **证据**：`device/pitfalls/sessions/329-…` #697 §6(6)（实测每次 set_active 后 logfs 一模一样）。
- **规避/门禁**：唯一修法 = `scripts/gpt-slot-swap-guids.py`（交换每对 type GUID + 写 ACTIVE + 重算双表 CRC + 单向/往返自检）→ `scripts/linux-gpt-apply.sh --lun 4 --apply --reset`；诊断/恢复脚本 `scripts/recover-lun4-slotguid.sh`（默认 dry-run）。**禁**再拿 `slot-attr.py` 单改 ACTIVE 位去「切槽」。

### SL-08 切槽两工具语义不同 ⇒ 本地工具是「假恢复」
- **判据**：`fastboot --set-active=<slot>`（ABL 实现）会把槽标成 active+successful+retry=7+**非 unbootable**；本地 `scripts/eldroid-bootctl slot set-active` 只写 active/retry，**bit7 原样保留**。
- **因果**：ABL 在 UNBOOTABLE 槽上直接进 fastboot；「属性界面看着对」不等于能起。
- **证据**：`device/pitfalls/sessions/313-切槽两工具语义不同-本地工具假恢复.md` #677（`fastboot --set-active=b` 后 `slot-unbootable` yes→no、retry 0→7 实测；`eldroid-bootctl`/`slot-attr.py` 同日修法已落仓，**修法未上机**）。
- **规避/门禁**：任何「切槽当恢复」必须回读 `unbootable`：`python3 scripts/slot-attr.py show` 或 `fastboot getvar slot-unbootable:<slot>`；期望 `active=1 succ=1 retry=7 unbootable=0`。

### SL-09 实验前必读槽属性：UNBOOTABLE 会污染整轮失败样本
- **判据**：`boot_a` byte6 = `0xf7`（bit7 UNBOOTABLE + bit6 SUCCESSFUL + retry 6）时 ABL **连尝试都不尝试** ⇒ 三发「没进 logo→黑屏→回 fastboot」全都不是镜像判据（连全量回滚原厂件都不起，正是槽属性的指纹）。
- **因果**：bit7 由 ABL 在 active 槽连续失败、retry 归零时置；此后所有「能不能起」实验在污染态下做。
- **证据**：`device/pitfalls/sessions/308-unbootable槽标志污染整轮实验.md` #672（本轮 8.28 GiB super_min 三发全败、第三发全量原厂件仍不起；**注意按槽收紧见 SL-10**）。
- **规避/门禁**：每次上机实验前 30 s：`slot-attr.py show`（Linux 侧设备模式）/ `--image` 离线看 LUN4 主备 dump；设备回 fastboot 且无 logo/无背光变化/耗时 <3 s ⇒ **先查槽属性，再怀疑镜像**；实验收尾 `mark-successful <slot>` + `--retry 7`，报告贴原始 `show` 行。

### SL-10 bit7 判据按槽基线：`boot_a` 0x77 / `boot_b` 0xf3（原厂 bit7 就是 1）
- **判据**：`boot_a` 基线 `0x77`（bit7=0，succ=1，retry=6）；`boot_b` 基线 `0xf3`（bit7=1，retry=6）；`uefi_a=0x7f`、`uefi_b=0xfb`。**b 槽不能按 bit7 判**。
- **因果**：同槽 a/b 差 0x80 是 OEM 的「非活动槽」编码；只与设备自己两次 dump 对比分不清「OEM 编码」与「运行时失败标志」，必须拿官方包 GPT 当基线。
- **证据**：`device/pitfalls/sessions/314-boot_b的bit7原厂就是1.md` #678（三份独立来源对照表：`backup/official-rom-15.10.259/gpt_main4.bin`、`gpt_backup4.bin`、设备 dump）。
- **规避/门禁**：安全判据 = ① `retry>0` ② a 槽 bit7==0（b 槽不看 bit7）③ succ 与实验语义一致。`mark-successful b` 会把 `boot_b` 写成 `0x7c` 一类（清 bit7，与原厂 0xf3 不同）——是否无害**未上机**，首次使用时把改前/改后+能否启动记全。

### SL-11 `qbootctl` 不显示 retry/unbootable；a 槽起不来先查 `boot_a` 属性
- **判据**：`qbootctl` 只报 `Bootable 0/1`。`boot_a` byte6 正常 `0x7b`/`0x7a`；`0x82` = retry=0/succ=0/unbootable=1 ⇒ ABL 直接跳过 a 槽，此时任何「刷了还是不启动」都不成立。
- **因果**：ABL 在 retry 归零时置 bit7；a 槽失败后自动回落 b 槽（我们的 Linux）是**自动行为**，不是设备坏了。
- **证据**：`device/pitfalls/sessions/327-a槽起不来先查boot_a的GPT属性.md` #695（起始 `0x82`→复位 `0x7a`→结果仍回落且 BCB=`boot-recovery`、`boot_a` 回 `0x82`；失败在 EBS 之后，pstoredump 无可打印字符）。
- **规避/门禁**：固定三步（设备侧跑 `slot-attr.py`+`partlun.py`，先 scp 到 `/tmp`）：`set a --retry 7 --no-unbootable --successful` → `qbootctl -s a` → 清 BCB（`dd if=/dev/zero of=/dev/disk/by-partlabel/misc bs=4096 count=1 conv=fsync`，读回必须全 0）。`scripts/android-v3-bringup-walkthrough.sh` S1 已含清 BCB，**未**含复位 `boot_a` 属性（补丁未上机）。

### SL-12 Linux 侧 `qbootctl -s` 可切槽、`dd` 可写；`-u` 必失败
- **判据**：`qbootctl -s a` rc=0 且 `qbootctl -a` 读回 `_a`（下一发 ABL 真按 a 起）；`qbootctl -u` 报 `gpt_disk_commit: Invalid args`。
- **因果**：`-u` 要改非活动侧属性必须写 LUN1 的 GPT 并切 UFS bLun，ioctl 失败即整笔放弃；`dd` 写分区字节与切槽解耦。
- **证据**：`device/pitfalls/sessions/340-Linux侧切槽与写分区都不需物理键.md` #707（三发全程未按物理键；`vbmeta_a` 65536 B 写回 sha 一致）；`151-…` #487；`333-…` #701。
- **规避/门禁**：`-s` 只改属性不改件；`-s` 后该槽启动失败，ABL 会标 `Bootable 0` 并回切另一槽 ⇒ 再试前先复位属性（SL-09/SL-11）。

### SL-13 ABL 会自己写槽位 retry（「零写盘」只对 agent 动作成立）
- **判据**：多轮 `fastboot boot` 载荷失败后 `boot_b` byte6 由 `0x7f`(retry7) 变 `0x77`(retry6)；吃到 0 就标 unbootable 并切槽。
- **因果**：`fastboot boot` 载荷失败被 ABL 计为一次启动失败。
- **证据**：`device/pitfalls/sessions/173-reboot-bootloader卡死Linux与ABL写槽位retry.md` #525（`eldroid-bootctl slot info` 崩溃前后对比）。
- **规避/门禁**：每轮崩溃实验后核 slot info，必要时 `slot set-retry 7 b` 补回余量（写前自动备份 GPT）；报告里区分「我没写」与「盘没被写」。

### SL-14 有 boot 分区备份 ≠ 可回滚；写 boot 前先抓基线
- **判据**：写 boot 分区前 30 秒先做只读基线：`logfs`（8 MiB） + LUN4 GPT 主备各 34 块 + `misc` + `fastboot getvar all`。事后「刷回原件无效」多半不是镜像问题，而是 `logfs` 没抓「坏掉那一次」那段。
- **因果**：boot 备份只覆盖内容，不覆盖 GPT 属性、`misc`、`devinfo`、`lenovoraw`、rpmb rollback/版本计数、ABL prevent-flash-verify 类修改检测。
- **证据**：`device/pitfalls/sessions/147-有boot分区备份不等于可回滚.md` #483（事故：`boot_b` 签 UEFI 载荷后只进 fastboot；`fastboot continue` 报 `Failed to load image from partition: Device Error`；`--set-active` 会把 retry 重置为 7，所以「getvar retry 7」不能证明未尝试过）。
- **规避/门禁**：处置模板（EDL 只读）`python3 edl.py --loader=<melf> r logfs before/logfs.bin`、`rs 0 34 --lun=4`、`rs $((TOT-34)) 34 --lun=4`、`r misc`、`fastboot getvar all > before/getvar.txt`；`Device Error` 是 ABL **加载层**独立信号，判据表单列一档。

### SL-15 改非活动槽属性直写 LUN4 双表；`/dev/sde` 短暂消失属正常
- **判据**：`qbootctl -u a` 在活动槽 b 时必失败；正解 `scripts/slot-attr.py set a --unbootable` 直写 `/dev/sde`（LUN4）主备双表 + 重算 CRC，写后 ABL 立即采信（`getvar slot-unbootable:a`=yes）。
- **因果**：`qbootctl` 改属性需切 UFS boot LUN；直写 GPT 不碰 LUN 切换。写 GPT 会让内核重扫 `/dev/sde`，分区节点消失约 3 s（`dd: failed to open '/dev/sde'` 再出现），**不是写坏**。
- **证据**：`device/pitfalls/sessions/151-槽属性直写LUN4与三窗口不被写.md` #487；`313-…` #677（写序已改先备表后主表 + 短写循环 + 写后逐字节/CRC 读回 + 双表都找不到条目 rc≠0）。
- **规避/门禁**：写前双表 dump、写后读回；等待 3 s 再复测，别急着回滚。

### SL-16 分区名 → LUN 归属 = 查表 + sysfs 反查
- **判据**：本机 6 个 UFS LUN、每 LUN 一张独立 GPT，而 Linux 分区命名空间全局；`by-partlabel` / 硬编码 `/dev/sde` 都可能命中错 LUN。`scripts/partlun.py resolve <label>` 唯一→LUN、同名多 LUN→rc=2、未知→rc=3；`verify-dev`/`check-label` 不猜（非 UFS 也 rc=4）。
- **因果**：历史上最贵的事故是静默写到错分区/槽属性写错（`#308/#672`）；2026-11-18 前 `slot-attr.py` 找不到条目时打印 `written + CRCs fixed` 且 rc=0。
- **证据**：`device/pitfalls/sessions/318-分区名到LUN归属要查表加反查.md` #686（静态表 112 个标签来自 `gpt{0..5}-primary.bin`，`--selftest` 现场比对；`slot-attr.py` 加 LUN 闸，默认期望 4）。
- **规避/门禁**：写前 `partlun.py check-label <name> --dev <dev>`；`check-doctor` §19 已加 `partlun.py --selftest`。`flash-b.sh`/`uefi-flashed-trial.sh`/`slotboot-run.sh` 仍走 `by-partlabel`（未接入，登记在案）。

### SL-17 `slot-attr.py` 两处静默失效（依赖件未部署 + sysfs 布局变了）
- **判据**：设备侧 `slot-attr.py` 报 `FileNotFoundError: partlun.py`（兄弟模块从未部署）；部署后又报 `/dev/sde 是 LUN0`（`lun_from_sysfs()` 只认旧 `target0:0:4` 布局，现役内核把 LUN 放 SCSI 设备段 `0:0:0:4`）。
- **因果**：两处叠加 ⇒ A/B 槽健康门恒 `GATE=WARN`，等于没有门。
- **证据**：`device/pitfalls/sessions/828-slot-attr两处静默失效-partlun未部署与lun解析不认新内核布局.md` #828（修后 `slot-attr.py show` 正常、`trial.sh gate --slot b` WARN→OK；`--selftest` 加新布局两例）。
- **规避/门禁**：设备侧 py 工具只要 import 兄弟模块，部署清单必须显式含该文件（`scripts/device-ctl put scripts/partlun.py /usr/local/sbin/partlun.py`）；sysfs 路径解析两段都看、非 0 者即真 LUN；「读不到 ⇒ WARN」必须在同轮追到根因。

### SL-18 `sgdisk --new` 默认对齐会挪动奇数起点
- **判据**：`sgdisk --new=17:73277435:123609082` 后 `sgdisk -i 17` 显示 `First sector = 73277436`（+1 扇区）⇒ ext4 superblock 读不到，重启根挂不上。
- **因果**：`sgdisk` 默认 `--set-alignment=2048`（按 2 扇区边界取整）。
- **证据**：`device/pitfalls/sessions/137-sgdisk默认对齐挪动分区起点.md` #473；`device/docs/DEVICE/README.md` §3.3（以 `--set-alignment=1` 当场改回并逐字核验后才 `resize2fs`）。
- **规避/门禁**：重建/扩容**必须** `--set-alignment=1` → `sgdisk -i <n> | grep 'First sector'` 与原值逐字节相同 → `partx -u /dev/sda` → `blockdev --getsize64` 确认变大 → `resize2fs` → 重启复验。若起点已挪错，**先改回再动文件系统**。

### SL-19 「a 槽 unbootable 挡回落」只挡一次
- **判据**：b 槽载荷失败后 ABL **会自己**把活动槽切到 a 并清掉 a 的 unbootable 位，然后正常启动 Android（实测 `getvar current-slot` 变 a、`slot-unbootable:a` 变 no、进 Android/MTP）。
- **因果**：ABL 的自动回落/切槽逻辑。
- **证据**：`device/pitfalls/sessions/151-…` #487 追加（2026-11-02 上午实测更正）。
- **规避/门禁**：要真切断回落必须让目标槽**内容**不可用（如临时写坏 `boot_a`，`backup/stock-259/boot_a.img` 可回滚），只改属性位不够。

---

## 2. super LP（动态分区容器）

### SP-01 super 内逻辑分区必须按 LP extents 真实映射写，不能假设连续 LBA
- **判据**：写 super 内任意块前先用 `Android/scripts/android-lpdump.py` 同格式解析 `/dev/disk/by-partlabel/super` 的 geom/metadata，算出每个逻辑块的真实物理 LBA；写后要用**真实 extents 构造 dm-linear** 挂载验证，不能用连续映射自证。
- **因果**：`system_a` 共 **15 段 extents**（ext0 LP 0..2898942 → 物理 LBA 303496..3202438；ext1 LP 2898943..2941463 → 物理 3784928..3827448；ext2 → 3842836..3860726 …）。旧 E-I 5 段按连续偏移写 r3/r4 ⇒ 既没写对 `system_a`，又覆盖 `system_ext_a` 36 KiB ⇒ a 槽早期反复复位。
- **证据**：`Android/android-aslot-redeploy-20261225.md` §3.3/§4（修正后 `system_a` capex sha `b3dfad96…` 与 GSI 完好件一致；恢复 `system_ext_a` 后 a 槽进 recovery → Factory data reset → 进 ZUXOS 桌面）。
- **规避/门禁**：写前备份真实 r3/r4（`ei-true-pre/`）并确认哪块属于哪个逻辑分区；旧 `e-i/pre` 的 r3/r4 实际是 `system_ext_a` 备份（不是 `system_a`），别混用。写后判据 = 读回 sha 一致 + 真实 extents 挂载后文件大小/sha 一致。

### SP-02 LUN0 无空闲；`super` 可直接读，用 LP 元数据算 extent
- **判据**：LUN0 `userdata` 到盘尾（无空闲；要加分区必须缩 super/userdata，有数据风险）。`super`(sda10) 可直接读：解析 LP 元数据得各分区 extent `{offset,len}` → `losetup -o <off> --sizelimit <len> /dev/loop0 /dev/sda10`。
- **因果**：LP metadata/geometry 在 super 头部（旧笔记记前 8 MiB；现役解析按头 2 MiB 的 geom+metadata），extent 描述逻辑块到物理偏移的映射。
- **证据**：`device/pitfalls/sessions/03-存储分区持久化.md` #18；`Android/android-aslot-…` §3.3。
- **规避/门禁**：**单位纪律**：旧笔记记 extent 单位 512 B 扇区（losetup 要字节偏移），而 GPT/EDL 的 LBA 单位是 **4096 B**（`#669`）；以 `android-lpdump.py` 输出与 `printgpt` 行为准，勿混用。

### SP-03 split-super 必须「缺片即硬拒」，但别泛化到 userdata
- **判据**：`rawprogram*.xml` 中 `super_1..8` 都写 `label="super"`，缺一片时 `qdl`（尤其 `--allow-missing`）静默跳过 ⇒ 写出「头合法、内容缺段」的 super。预检必须硬拒缺片。
- **因果**：分片信息在 `filename`（`super_1.img`）不在 `label`；同一包里 `userdata_1..11.img` 也声明为程序节点但**刻意不带件**（`/data` 由 `fastboot -w`/首次开发现建）⇒ 泛化到所有 `<stem>_<n>` 会让官方包假 FAIL=11。
- **证据**：`device/pitfalls/sessions/319-split-super缺片硬拒但别泛化到userdata.md` #687（规则 R6/R7-a/R7-b/R5；官方 15.10.259 整包 153 节点/6 XML/72 件/FAIL=0 WARN=16；自检 7 类坏包全抓；`start_sector="NUM_DISK_SECTORS-5."` 允许恰好一个尾点，`int("1_0")` 会静默吃下划线）。
- **规避/门禁**：`scripts/rawprogram-preflight.py` + `scripts/doctor/18-flashpkg-geometry.sh`（整包 6 XML + 6 张主表一起给，只给 0 号表会把 LUN1..5 的 BackupGPT 判成假阳性）。

### SP-04 pending 镜像一律只读：rw loop 挂载会改 superblock 导致 sha 漂移
- **判据**：`system_a.img` 等 pending 件实测 sha 与 MANIFEST/SHA256SUMS 三方账面不一致；`cmp` 差异全部落在 ext4 metadata 区（superblock 偏移 1024 起 + inode/group 表），`UUID`/`Filesystem created` 两边相同，`Last mount time` 被写入。
- **因果**：rw `mount -o loop` 一次，内核回写 mount time/count/state/journal；不是重新 `mke2fs`，也不是页缓存位翻转。
- **证据**：`device/pitfalls/sessions/351-loop挂载pending镜像会改superblock导致sha漂移.md` #718（4.1 GB 里 13880 字节差异；用 `cp --reflink=auto` 从与 MANIFEST 逐字节相同的干净件还原）。
- **规避/门禁**：待上机/待验收件只读处理（`debugfs -R` 或 `mount -o ro,loop`）；确需修改在工作副本上做再重算 MANIFEST/SHA256SUMS；`out-artifacts.tsv` 标 pending 的目录跑一次 O_DIRECT sha 对账。

---

## 3. EDL / fastboot

### EF-01 本机 ABL 不支持 `fastboot fetch`
- **判据**：`fastboot fetch boot_b <file>` 报 `Unable to get max-fetch-size. Device does not support fetch command.`（三次复现）。
- **因果**：`fastboot --help` 有 fetch 子命令 ≠ 设备端 bootloader 实现 `getvar:max-fetch-size`/`fetch:`。
- **证据**：`device/pitfalls/sessions/39-能力靠实测不靠help：fastboot无fetch与同类记错.md` #290（2026-10-06/08/17 三次；`--help` 会被误信）。
- **规避/门禁**：备份三选一 = ① 官方线刷包解出 ② 设备侧 `dd if=/dev/disk/by-partlabel/<part>` 后取回 ③ EDL(9008) 读回；**文档出现 `fastboot fetch` 即视为错误**。同条：「客户端有子命令」≠「设备支持」（`fastboot reboot fastboot` 结果不可判定 ⇒ 只记未证实）。

### EF-02 能用 fastboot 写分区就不进 EDL；`qdl reset` 的返回不是「设备已在 Linux」
- **判据**：写 `denial` 前 `fastboot getvar partition-size:denial` 已返回 `0x60873FB000`（fastboot 认识分区且几何正确）却直接走 `fastboot oem edl` + `qdl write`；`qdl reset` 报 `Command aborted`，随后 USB gadget 枚举 30 s 后断开、再枚举 1 s 后断开，此后 `lsusb` 无 18d1/05c6/1d6b:0104、fastboot 空、SSH 超时。
- **因果**：违反「设备写入口优先」硬规则；`qdl reset` 只代表命令发出。
- **证据**：`device/pitfalls/sessions/949-能用fastboot却进EDL写分区-qdl-reset-aborted后设备不可枚举.md` #949（`qdl write` 6.0 GiB 与设备端 sha 读回一致，但设备不可枚举）。
- **规避/门禁**：写分区前先至少试一次 `fastboot flash <part>` 并记录失败原因，不能凭记忆直接 EDL；`qdl reset` 后必须验证 `fastboot devices` / `ssh` / `lsusb` 三态之一。

### EF-03 本机 loader 不放行 `peek`；EDL 正向能力清单
- **判据**：loader `xbl_s_devprg_ns.melf` 的 Supported Functions 无 `peek`；`rawxml` 手发 `<peek>` 返回 `failed.` + 空回包 ⇒ EDL 直读 DDR 不可用。
- **因果**：loader 侧不实现/被 secboot 门控（明文有 `Peek is disabled on secure boot devices`），不是 host 侧拦截。
- **证据**：`device/pitfalls/sessions/150-EDL-peek本机loader不支持.md` #486。正向同次坐实：`fastboot oem edl` 可用（~4 s 后 `lsusb`=`05c6:9008`）；udev 规则生效（非 root 跑 `udevadm control --reload-rules` 报 varlink permission denied ≠ 规则没写）；`edl-ng 1.6.0` `printgpt -u 4 -l <melf> --memory Ufs` 可用；`edl-ng reset` ~9 s 回 Linux（零写盘实验的安全出口）。
- **规避/门禁**：`scripts/edl-peek.sh` 只留记录勿再试；存储/GPT/读写擦以 `edl-ng` 为准，peek 族不走 python edl。

### EF-04 EDL 静默给错数据；第二把尺子 = `qdl sha256` 设备端摘要
- **判据**：`edl.py` 的 `--lun` 用错**不报错**（把 LUN0 的 LBA 按 LUN4 读回 4 KiB 别的数据仍打印 `Dumped sector …`）；单次读整分区不可靠（512 MiB 一发 600 s 超时/断连），改 16×32 MiB 分块；写路径退出码不可信（`qfil` 静默部分写仍 exit 0、`gpt <dir>` 一字节不写仍打印成功）。
- **因果**：`edl.py` 无分块开关；`program` 被拒绝时 `cmd_program()` 仍返 True。
- **证据**：`device/pitfalls/sessions/305-edl静默给错数据-用qdl设备端sha256当第二把尺子.md` #669（`qdl -R -s ufs <melf> sha256 4/321824+24576`；`qdl` 有 `-u/--out-chunk-size`）。
- **规避/门禁**：9008 取证的每条「读回」至少满足三件中的两件：① LUN 归属（`printgpt` 行）② 扇区单位（**LBA = 4096 B**）③ 第二个工具或第二次独立读。默认用 `~/edl/qdl/build/qdl`（v2.9），`edl.py` 只留 loader/Sahara 与 GPT 小读。

### EF-05 fastboot 不能跑批量/封装脚本；`boot.img` ≤96 MiB
- **判据**：本机 fastboot 响应差、易卡；一律拆单条。报 `Write to device failed (No such file or directory)` 时先单条 `fastboot reboot bootloader` 等待再单条重试。`fastboot boot` 失败后 bootloader 进「脏」状态（连报 `Load Error`），`fastboot reboot bootloader` 可清。
- **因果**：设备端 fastboot 会话状态机对连续命令敏感；`boot_a` = `0x6000000`=96 MiB，超了 `fastboot boot` 报 `Bad Buffer Size`。
- **证据**：`device/pitfalls/sessions/01-引导fastboot重启交接.md` #3/#4/#6。
- **规避/门禁**：封装脚本代跑 fastboot 在本机故障率高（禁忌）；每次读写后读回校验（EF-09）。

### EF-06 `fastboot boot` 三种终态；交棒 ≠ 载荷执行
- **判据**：
  | 终态 | 主机侧 | 含义 |
  |---|---|---|
  | ① 拒（NOJUMP） | `Booting OKAY [10.1 s]`、fastboot 仍应答 | ABL 拒绝，继续按槽启动 |
  | ② 复位回落 | 0.05 s 内 `usb_read failed`、USB 消失、~20 s 后以 Android gadget 再现 | ABL 拆 USB → 校验/加载失败 → 复位 → 启槽位；**载荷没跑** |
  | ③ 挂 logo | 同样 `usb_read failed` + USB 消失，但**再也不回来**，需物理断电 | ABL 自己挂死在加载/解压（82 MB 级镜像） |
- **因果**：`usb_read failed` 只是「ABL 接手」；接受与否还取决于另一槽是否 bootable（`qbootctl -u a` 后 3/3 被拒，`-m a` 后立刻交棒）。
- **证据**：`device/pitfalls/sessions/145-交棒不等于载荷被执行.md` #481（`scripts/uefi-usb-gap.py` 50 ms 轮询：2.4 MB 对照 20.5 s vs 8 KB 自旋 20.2 s，噪声内相同 ⇒ 自旋未执行）；`146-…` #482。
- **规避/门禁**：判「载荷执行」必须另有独立通道（屏/串口/DDR 标记/持久分区）且空结果能与「没跑」区分；**11-01「干净 header 下 7/7 被执行」作废**；历史唯一真执行证据 = 2026-10-05 `v3 header + NoSb + SCALE_FACTOR 3` 的屏上出字。

### EF-07 `fastboot boot` 判定非确定性；判据写统计式
- **判据**：同一未改动镜像同 header 连续三次三种结果（HANDOFF / `Booting OKAY` 拒 / `Invalid Parameter` 拒）。
- **因果**：接受/拒绝是 ABL 侧分支指纹（与另一槽 bootable 相关，但非充分条件），不是 header 逐字段的函数。
- **证据**：`device/pitfalls/sessions/146-fastboot-boot判定非确定性与槽位启动不可恢复态.md` #482（r1/r2/r3/r4 时间与回话；历史上「A2 ✅/N2 ❌ 只差 kernel_size+id」属假归因）。
- **规避/门禁**：同一镜像重复 N 发，只统计真正 HANDOFF 的发次，每发先确认本次真的被接手；**不要**用 boot image header 逐字段差分追接受规则；82 MB 级镜像不适合走 `fastboot boot`，也不适合当临时读取通道。走「槽位正常启动」路径并失败后会进入「只能进 fastboot」态（根因见 SL-02）。

### EF-08 `fastboot boot` 的镜像会活过普通暖复位
- **判据**：`fastboot boot` 起测试内核 → 设备内 `reboot` → 55 s 后还是测试内核（`uptime` 149 s 证明确实重启过），`boot_b` 内容未变。
- **因果**：ABL 未去读 `boot_b`，而是又起了上次 `fastboot boot` 交棒的镜像。
- **证据**：`device/pitfalls/sessions/90-fastboot-boot镜像存活于暖复位.md` #406（`reboot2 bootloader` → `fastboot devices` → `fastboot reboot` 往返后 `uname -r` 才回到 `boot_b` 值）。
- **规避/门禁**：唯一可信判据 = `uname -r` / `/proc/version`（+ vermagic）与 `boot_b` 应有值逐字比对；报告里「设备已回 boot_b」必须附 `uname -r` 输出，不允许只写「已 reboot」。

### EF-09 写盘/刷写判据只认读回
- **判据**：不接受 `fastboot flash` 的 `Writing OKAY`、`qdl write` 成功、`传输完成`；只认 EDL read / 设备侧 `dd | sha256sum` 与主机件逐字节一致（或 `qdl sha256` 设备端摘要）。
- **因果**：写路径存在静默部分写/静默不写（EF-04）；内核重扫 GPT 期间节点短暂消失也易被误判（SL-15）。
- **证据**：`device/pitfalls/sessions/01-…#3`；`151-…` #487（`fastboot flash boot_b` 的 `Writing OKAY [0.056s]` 正常，判据只认回 Linux 后 `dd if=/dev/disk/by-partlabel/boot_b | sha256sum`）；`device/docs/DEVICE/README.md` §1.7/§3.2。
- **规避/门禁**：每次写操作配「写前备份 sha / 写后读回 sha」两行；无读回不写「已修复/已解决」。

---

## 4. AVB / debug / 属性

### AV-01 两槽 AVB 密钥不同；该机的宽容面与致命面
- **判据**：a 槽 `vbmeta`/`boot`/`recovery` 用 `2597c218aae470a130f61162feaae70afd97f011`；b 槽 `vbmeta`/`vbmeta_system` 用 `8fcb864f11f53ed11284615fb67685522085d3a2`。社区免签/KSU 包用的都是 `2597c218`（a 槽本来就信任的 key）。
- **因果**：a 槽本身有一处 chain key 不一致（`vbmeta_a` 说 recovery 是 `8fcb864f`，实际 `recovery_a` 是 `2597c218`）却能正常启动 ⇒ 该机对 **hash descriptor 摘要不匹配**（init_boot/dtbo）与**部分 chain key 不一致**宽容，只有 `boot` 链的 key 不匹配致命（b 槽就这样）。
- **证据**：`device/pitfalls/sessions/13-AVB免签KSU.md` #61（`tools/avbtool.py info_image --image X` 离线核对）。
- **规避/门禁**：`avbtool info_image` 查 key sha1 / Flags / 描述符尺寸；跨槽改 AVB 必须重建整套链，不假设沿用在另一槽。

### AV-02 免解 BL root：改过的 `abl` + 自签 `vbmeta` 必须配套
- **判据**：1.5.10.259 高版本固件改了分区签名，老法（改分区 + 旧签名）会卡机；社区重签包 = 改过的 `abl`（信任自签 key）+ 自签 `vbmeta`/`vbmeta_system`，**必须配套一起刷**。
- **因果**：`abl` 决定信任谁，`vbmeta` 提供自签链；只刷一半不成立。build 核对：三个 vbmeta 的 fingerprint = `ZUXOS_1.5.10.259_260611_PRC`，分区描述符不带槽后缀；重签包 `boot_a.img` 与官方 `boot.img` sha256 相同（真正改的是 `abl_a.img`）。
- **证据**：`device/pitfalls/sessions/08-恢复Android免解BLroot资产.md` #39；回 Android 两步：① `fastboot --set-active=<另一槽>` ② 不行才按 `restore-259/README.md` 刷重签包（`abl` 有砖风险，需 `qdl` + `xbl_s_devprg_ns.melf` 兜底）。
- **规避/门禁**：EDL 救砖链 `fastboot oem edl` / `adb reboot edl` → `~/edl/qdl/build/qdl -s ufs restore-259/xbl_s_devprg_ns.melf read/write <分区> <文件>`；注意 `~/下载/tb322fc/` 原厂目录**不含** dtbo/vendor_boot/recovery/super，不能全量恢复，只能逐分区。

### AV-03 已 unlocked = AVB 宽松态；不必刷改过的 `abl_a`
- **判据**：ABL 传的 cmdline 含 `androidboot.verifiedbootstate=orange`、`androidboot.veritymode=disabled`、`androidboot.vbmeta.device_state=unlocked`。社区免签的核心价值是「在锁定 BL 的机器上 root」。
- **因果**：本机已解锁 ⇒ 只刷 a 槽的 `init_boot`/`vbmeta*`/`recovery` 即可，不需要动 `abl_a`（它同时是唯一砖点）。
- **证据**：`device/pitfalls/sessions/13-AVB免签KSU.md` #63（详见 `restore-259/AVB-KSU-2026-09-29.md`）。
- **规避/门禁**：能不动 `abl_a` 就不动；任何 `abl` 写操作前先做 SL-14 基线。

### AV-04 `init_boot_a` 已是 KSU 版 / `init_boot_b` 是 Magisk 版；descriptor 尺寸会变
- **判据**：`init_boot_a` `strings` 有 `/data/adb/ksud`、`description=Android KernelSU`、`kernelsu.ko`、`KSU_FEATURE`；`init_boot_b` 是 Magisk 版；旧补丁与任何 vbmeta 都不配套。
- **因果**：社区包 `restore-259/KSU/init_boot.img` + `KSU/vbmeta.img` 是自洽一对：`sha256(salt ‖ init_boot[:2850816])` = vbmeta 里 init_boot 描述符 Digest；stock `vbmeta_a` 的 init_boot descriptor 是 2465792 字节（新补丁 2850816），尺寸也会变。
- **证据**：`device/pitfalls/sessions/13-…` #62。
- **规避/门禁**：换 `init_boot` 必须同时换配套 `vbmeta` 并核 Digest 与描述符长度；回原厂要两者一起回。

### AV-05 先比 `vbmeta` Flags，再谈固件
- **判据**：`vbmeta_a` Flags=**0**（校验开，含原厂 boot/recovery/vbmeta_system 链 + props，记录原始 `boot_a` 哈希）vs `vbmeta_b` Flags=**3**（VERIFICATION_DISABLED + HASHTREE_DISABLED）。
- **因果**：`_b` 每发都打 `avb_slot_verify.c:913: ERROR: vbmeta_b: Public key used to sign data rejected.` 仍照常启动（校验被关闭/公钥被拒 ⇒ 放行）；`_a` 用原厂 `vbmeta_a` 时换成任何别的 `boot_a` 都过不了 ⇒ 5 s 警告后不交棒。
- **证据**：`device/pitfalls/sessions/193-flashed判据五坑与vbmeta分支.md` #598（`avbtool info_image` 实测表：key sha1 / Auxiliary Block / Flags）。
- **规避/门禁**：在过这道墙之前问「固件跑到哪一层」无效；同镜像「a 起不来 / b 起得来」的第一比 = Flags。

### AV-06 `boot` 是 chained AVB 分区（自签三条件）
- **判据**：自签必须 AOSP testkey（sha1 `2597c218`）+ rollback `1738713600` + 3 条 prop，缺任一被 ABL 拒。
- **因果**：本机 `boot` 走 chained AVB；写 `boot_b` 后必须读回并核 AVB 身份（签名实际 key = `bootslot-b/avb.key`，换机后公钥重建 = sha1 `1e54e86ef19fad73…`，旧 `fc1e3b33…` 作废）；`vbmeta_b` chain descriptor 要求 `boot` 公钥 sha1 `fc1e3b33…` 而新 key 是 `1e54e86e…` ⇒ 槽位启动靠 `Flags=3` 绕过，`fastboot boot` 走 chain 就必拒（`329-…` #697 §4）。
- **证据**：`device/docs/DEVICE/README.md` §1 表（BL 行）与 §1.1「不随镜像漂移的操作约束」；`device/pitfalls/sessions/329-…` §4。
- **规避/门禁**：写 `boot_b` 后 `python3 tools/avbtool.py info_image --image <件>`；`scripts/sign-boot-b.sh` 同步重签。

### AV-07 debug adb 改 `ro.debuggable=1` 会崩开发人员选项
- **判据**：`ro.debuggable`/`ro.force.debuggable` 改 1 后打开 设置→开发人员选项 崩：`RuntimeException: failed to set system property "persist.logd.logpersistd.buffer"`，SELinux `avc: denied { read } … logpersistd_logging_prop`（`permissive=0`）。
- **因果**：`ro.debuggable=1` 让 Settings 加载 `LogpersistPreferenceController`（`LogdSizePreferenceController.updateState` → `setLogpersistOff`），该控制器写属性被 SELinux 拒。原厂 user build（`ro.debuggable=0`）不加载它。
- **证据**：`Android/android-aslot-redeploy-20261225.md` §3.6/§4（回退 `system_a` 两块 build.prop 到原厂 pre 后 +54 s 进桌面、`ro.debuggable=0`、`ro.adb.secure=1`、adb 仍在线；`vendor_a` 3 块暂留强制 `sys.usb.config adb`）。
- **规避/门禁**：调试 adb 只改必要属性（优先只保留 vendor init 强制 adb，不动 `ro.debuggable`）；改 super 内块必须走 SP-01 的真实 LP extents；回退前备份并读回。

### AV-08 Android 应用数据备份：adb 导出是明文，raw dump 是密文
- **判据**：从运行中 Android 用 `adb exec-out 'tar -C /sdcard/Android/data -cf - <pkg>'` 得明文（FBE 已透明解密）；本机 Android 16 的 `adb shell` 属 `ext_data_rw` 组，无需 root 即可读 `Android/data`（只有 `-rw-------` 的 `tombstone_*` 读不到）。
- **因果**：FBE 文件级加密对已解锁运行态透明；raw 分区 dump 是密文。
- **证据**：`device/pitfalls/sessions/08-恢复Android免解BLroot资产.md` 八之二（Hollow Knight 存档格式 <25 B 头 + base64(AES-256-ECB json) + 0x0b，`scripts/hk-save-decrypt.py` 逐字节可逆；Limbus 本地只是服务器存档缓存）。
- **规避/门禁**：备份走 adb 导出，不走 raw dump；产物落 `~/android-backup/` 带 sha256。

---

## 5. 取证与观测

### EV-01 `logfs` 只有 seg0 是本机；seg1–9 是出厂模板
- **判据**：本机（U2 `HA2EXB0E`，ECID `0x045A7FD29739`，16+512）10 段 `logfs` 里只有 **seg0** 是自己写的；seg1–9 的 ECID 是另一台 12+256（`0x045AC096892B`，`SAMSUNG KLUEG4RHKF-F0H1`），且与官方包 `logfs_ufs_8mb.bin` 9/10 段逐字节相同。
- **因果**：ABL 只覆写 seg0；拿 seg1–9 当本机基线会得出反向结论（11-01 事故报告 §4 的误判来源，已作废）。
- **证据**：`device/pitfalls/sessions/148-…` #485/索引回填 149（`diff segs: [0]`，三份 dump 一致）。
- **规避/门禁**：判「历史正常启动」只看 seg0，并核 ECID/容量/RAM Installed；同一份 `logfs` 内 `UFS Boot LUN` 逐段不同是正常的。

### EV-02 `logfs` 看不到失败那一发，且恢复动作会覆盖它
- **判据**：每发抓两次整分区 `logfs-pre/post`，只有前 64 KiB 变化且内容 = **成功那发 `_b`** 的记录；失败的 `_a` 尝试零记录。
- **因果**：「firmware 没写记录」与「记录被下一发覆盖」在同一槽上是同一现象 ⇒ logfs 对失败发自证能力为零。
- **证据**：`device/pitfalls/sessions/193-flashed判据五坑与vbmeta分支.md` #594（两次在 `set_active b`+reboot 之后才读，slot0 已被恢复那发覆盖，证据丢失）。
- **规避/门禁**：失败发之后**先把 logfs 拷下来再恢复设备**；`fastboot oem sbread` 只存在于自家 UEFI，stock ABL 报 `unknown command`（#595）⇒ 别设计「在 bl 里读 logfs」的探针。

### EV-03 ABL 日志的提取方式
- **判据**：ABL 日志在 LUN4 LBA 409595 的 8 MiB `logfs`，是 **FAT12 卷内的 `UEFILOG1.TXT`**，不是裸 strings；最新一条在 offset 0（环回写），不是末尾。
- **因果**：EDL 只读 `read "4/409595+2048"` → `mdir -i logfs.bin ::/`、`mcopy -i logfs.bin ::/UEFILOG1.TXT .` → grep `ValidateSlotGuids|FindBootableSlot|Boot lun|Launching fastboot`。
- **证据**：`device/pitfalls/sessions/329-…` #697 §1/§6(4)。
- **规避/门禁**：读 logfs 前先 `grep -c 'Booting from slot'` 数条数 + 每条抽 `UEFI Ver`，只认版本与当前固件一致、slot/时间戳连续的；`KeyPress`/`BootReason`/`Fastboot=`/`SilentBoot` 段缺失是 SL-03 的判据之一。

### EV-04 `Image size : 4096 Bytes` 不是通用判据；`17ef:7f3d` 是 Android MTP
- **判据**：`Image size : 4096 Bytes` 在 TB322FC **能正常启动**的段里也出现（TB321FU 才是解析失败标志）⇒ 判据必须按机型实测，不能跨机型照搬。`lsusb` 见 `17ef:7f3d`（class 255/sub 66/proto 1）+ `adb devices` 有设备 ⇒ 设备正常进了 Android（MTP），不是挂死/失联。
- **因果**：判据是对机型/固件代次相关的日志字段；USB PID 归属被误读成「vendor 下载模式」。
- **证据**：`device/pitfalls/sessions/147-…` #483（Image size 条）；`151-…` #487 追加（`17ef:7f3d`=MTP，据此下过的错结论已撤回）。
- **规避/门禁**：日志判据先取同机型的成功样本作正控；USB 枚举先查 VID/PID 语义表再下结论。

### EV-05 裸 `adb`/`fastboot` 探测会发给同总线另一台手机；锁 fd 会泄漏进 adb fork-server
- **判据**：`have_adb() { [ "$(adb get-state)" = device ]; }` 在多设备总线上会被另一台 vivo 命中，`adb reboot bootloader` 发给了它；`have_fastboot() { fastboot devices | grep -q .; }` 同病。另：`lib-device-lock.sh` 的 `exec 9>>lock; flock 9` 被 `adb` 继承，adb fork-server 常驻⇒锁永久持有，`flock -w 300` 卡死且 `fuser <lockfile>` 指向 `adb`/`fastboot`。
- **因果**：adb/fastboot 不带 `-s` 时选谁由守护进程决定；子进程继承锁 fd。
- **证据**：`device/pitfalls/sessions/66-裸adb探测把命令发给同总线另一台手机.md` #371（`slot-switch.sh` 事故链与修法：`adbx() { timeout .. adb "$@" 9>&- ; }`；adb 侧永不猜序列号；fastboot 侧需唯一且 `product` 匹配 `elden`）。
- **规避/门禁**：`adb` 必带 `-s <SN>`（本机 `HA2EXB0E` / `51318dc0`）；会 fork 守护进程的命令都关锁 fd（`9>&-`）；事故后先 `fuser <lockfile>` 再怀疑设备；`device/scripts/device-ctl who` 是设备现态唯一口径（平板恒在 Linux，只看 `ssh 192.168.7.1`）。**设备侧看进程用 `ps -eo comm | grep -cx`，禁 `pgrep -x`/`pkill -f`**。

### EV-06 主机 PATH 里没有 `fastboot` ⇒ 脚本「工具存在性」判据假 MISS
- **判据**：`command -v fastboot` 空，但 `~/.local/opt/platform-tools/fastboot`（v37.0.1）存在可执行；`/usr/bin` 与 `/usr/lib/android-sdk/platform-tools/` 都没有 fastboot（系统只装 adb 包）。
- **因果**：fastboot 是 2026-10-17 从 `dl.google.com` 解压到 `~/.local/opt/platform-tools`，从未进 PATH；历史会话用全路径或临时 export。
- **证据**：`device/pitfalls/sessions/331-主机PATH里没有fastboot-脚本preflight假MISS.md` #699（`android-v3-bringup-walkthrough.sh --step S5 --dry-run` 打印 `MISS fastboot` 退出）。
- **规避/门禁**：一律走 `scripts/lib-hosttools.sh`（`hosttool_resolve`/`ensure_hosttools`，导出 `FB_BIN`/`ADB_BIN`）；前置校验打印解析到的绝对路径+版本；副作用：前置进 PATH 后 `~/.local` 的 adb v37 会优先于系统 adb 34，混用会重启一次 adb server（预期行为）。

### EV-07 失败点在内核之后 + USB 不枚举 + pstore 无 panic ⇒ 已不可取证
- **判据**：一个失败态试验若 ① 失败点在内核之后（pstore 空 ⇒ 无 panic）② 该态下 USB 不枚举（无 05c6/18d1 ⇒ adb/ttyACM 都拿不到）③ 无其他可读面，下一步必须先造通道（串口/早期 gadget/日志落静态分区），而不是再换变量。
- **因果**：a 槽三发（原厂 vbmeta 原厂 data ext4 / f2fs 空 / 自签 vbmeta flags1 + f2fs 空）逐字同现象；「其余旋钮都是十几分钟级写盘或需要日志才能定向」。
- **证据**：`device/pitfalls/sessions/339-a槽三发同现象-先造日志通道再换变量.md` #706（4 min 采样 `adb devices`/`fastboot devices`/`lsusb | grep -ciE '05c6|18d1'` 每 6 s 一行）。
- **规避/门禁**：造通道前先看「设备有没有别的可读面」（本轮靠 `qbootctl` 槽属性 + `pstore` 空 + `/data` fs 类型三样从 Linux 侧结案）；本线当时按用户裁决暂停。

### EV-08 原厂 recovery「双清」的作用域 = `userdata` + `metadata`
- **判据**：解包原厂 `recovery_a`（`backup/official-rom-15.10.259/recovery.img`，sha `3807dd63…` = 在机值），`system/etc/recovery.fstab` 里带 `formattable` 的只有 `metadata`→`/metadata` 与 `userdata`→`/data`；`system/vendor/product/odm/system_ext/*_dlkm` 均 `ro`+`logical`+`slotselect`；`boot`/`misc` 为 `emmc defaults`（非 formattable）；全部条目**没有** `super` 物理分区、`linux17`、`boot_b`。
- **因果**：recovery fstab 决定擦除范围；`fastboot -w` 也只抹 `userdata`/`metadata`。
- **证据**：`device/pitfalls/sessions/339-…` 附（`Android/android-aslot-…` §2.2/§3.5 同口径：当前 18 项 GPT 下只清 userdata/metadata，不碰 `linux17`/`boot_b`）。
- **规避/门禁**：**别拿 `backup/stock-259/recovery_a.img` 当判据**（它是 TWRP 形态，有 `twres/`，不是本机在跑的件）；在非 18 项 GPT（如 minimal 单 `linux`）下该结论不成立。

### EV-09 原厂 recovery 的 `adb reboot bootloader` 会写 `misc` BCB
- **判据**：从 recovery 用 `adb -s HA2EXB0E reboot bootloader` 后，Linux 侧读 misc = `bootonce-bootloader`（19 B）；Linux 侧清 0 后静置 20 s 仍为 0，`qbootctl -m` 也不写它 ⇒ 写者 = recovery 的 reboot 处理。
- **因果**：recovery 启动器把 BCB 写进 misc；ABL **不采纳** `bootonce-bootloader`（写后读回校验通过仍普通重启，`333-…` #701）。
- **证据**：`device/pitfalls/sessions/334-set-active后ABL走recovery-recovery会写BCB.md` #702（**注意该条引用的 logfs 原文已按 #703 收紧**：logfs 只有 seg0 被 ABL 重写，`Loading Image recovery_a` 是头部探测；「ABL 选 recovery_a」属无证据命题，剩余弱证据只有 `adb devices` 枚举为 `HA2EXB0E recovery`）。
- **规避/门禁**：从 recovery 出来**先清 BCB** 再谈样本（Linux：`dd` 4 KiB 零；fastboot：`fastboot flash misc` 4 KiB 零，是 fastboot 侧唯一可用的 BCB 清法）；别把 `misc == bootonce-bootloader` 当「板子会进 fastboot」的证据（它是痕迹）；清 BCB 只写头 4 KiB 安全（本机头 4 KiB 本来就全零，slot 元数据不在这一段）。

### EV-10 首启/恢复出厂后停 logo ~72 s 是正常；等待预算 ≥180 s
- **判据**：恢复出厂后联想 logo 停留 ~72 s（期间完全不枚举 USB）→ 动画 → 系统；`< ~90 s` 且不循环 = 正常。
- **因果**：`/data` 刚重建 + `veritymode=disabled`，首次启动要做完整 dexopt/包扫描与 `/data` 目录树重建，此时 USB gadget 还没上。
- **证据**：`device/pitfalls/sessions/315-首启logo停留72s属正常.md` #679。
- **规避/门禁**：**不要**因「等了一分钟没反应」就长按电源或 `fastboot reboot` 打断（ABL 记一次失败，retry −1，7 次后自标 UNBOOTABLE）；等待脚本预算 ≥180 s、每 5–10 s 打印三态（`lsusb`/`adb`/`fastboot`）；`fastboot -w` 后仍建议在 recovery 里做一次 factory reset（`-w` 不动 ZUI 预装占位图标的 `/data` 数据库残留）。

### EV-11 ABL 自动落盘裁剪按全路径排序 ⇒ 删最新
- **判据**：`elden-abl-dump.sh` 用 `ls -1 "$OUTDIR"/*.img | sort -t- -k1,1nr | tail -n +$((KEEP+1))`；喂进去的是绝对路径，`-t-` 字段 1 = `/var/log/elden`（每行相同）⇒ 键为常量，剪掉**最新**那批、留下最旧 20 份。
- **因果**：目录名 `elden-abl` 含连字符切开了分隔符。
- **证据**：`device/pitfalls/sessions/935-ABL-dump裁剪按全路径排序-t-被目录名连字符切开-留下最旧删掉新件.md` #935（journal 每次 boot 都 `wrote …`，但 `ls` 永远停在 20 份最旧；12-14 13:24 之后的 ABL 证据被自家裁剪删掉且不可恢复）。
- **规避/门禁**：裁剪排序只喂 basename（`( cd "$OUTDIR" && ls -1 *.img ) | sort -rn | tail -n +$((KEEP+1))`）；任何「按路径字段排序/截取」先确认分隔符不出现在目录段，并用夹具目录 `KEEP=3` 做阴性对照；设备件与仓库件 sha 一致。

### EV-12 `flash-b.sh --reboot` 先重启后拍指纹 ⇒ 恒假白等
- **判据**：`sysrq-b` 先重启 → 再 `. lib-wait.sh` → `wait_reboot` 内部才 `wait_boot_capture`；设备已在下电/重启，SSH 拍回空（`DEV_BOOT_ID=""`）⇒ `wa_boot_changed` 恒假 ⇒ 白跑满 `tmo=180 s`。
- **因果**：换代判据需要「重启前的启动指纹」，顺序反了。
- **证据**：`device/pitfalls/sessions/898-flash-b先重启后拍指纹-换代判据恒假白等180s.md` #898（修后 `flash-b --reboot` 墙钟 34 s；`lib-wait.sh` 只在调用方没预拍指纹时才拍，拍不到则降级 `wait_fresh_boot`）。
- **规避/门禁**：判「重启完成」用 `boot_id` 变化 + `uname -r` 新内核；拿不到重启前指纹时用 `uptime < tmo` 新鲜度判据；相关同族 `#288`（soft-reboot 会挂起，故用 sysrq-b）。

### EV-13 计时/外设/记录条数四类假判据
- **判据**：① 停留类计时**只在必然跑完的形态**（`fastboot boot`）能证执行；被复位/看门狗打断的形态 `+0 s` 无信息量（#593）。② **振动不是判据**：自家 FV 无 `I2CHapticDxe`（`strings -a SM8750_EFI.fd | grep -i haptic` 空），只能当「发生了几次启动尝试」的时钟（#596）。③ 读 logfs 先 `grep -c 'Booting from slot'` 数条数 + 每条抽 `UEFI Ver`，旧固件（`6.0.250606`）历史记录不算本轮（#597）。④ `fastboot oem sbread` 只存在于自家 UEFI（#595）。
- **因果**：判据前提（必然执行 / 外设存在 / 记录属本轮 / 命令存在）未证明。
- **证据**：`device/pitfalls/sessions/193-flashed判据五坑与vbmeta分支.md` #593–#597。
- **规避/门禁**：先测同形态无停留基线做差；用外设当判据前先 grep 自己的 FV 有没有该组件；判据要写成「实测发次上有正控」。

### EV-14 判别「谁的责任」最省一发 = 把在跑的槽逐字节刷进另一槽
- **判据**：从设备读回 `boot_b`（100 663 296 B）原样刷进 `boot_a`，两槽逐字节相同后仍起不来；但死法从「logo 一闪→掉电（unbootable=1）」变成「正常解锁警告→无缝回 bl 不掉电（≈16 s，unbootable=0）」。
- **因果**：两种失败形态 = 两条不同 ABL 分支，不能混谈；`/sys/fs/pstore` 空 ⇒ 无内核崩溃转储，偏向「内核没起来」。
- **证据**：`device/pitfalls/sessions/193-…` #599。
- **规避/门禁**：判别前先记录死法形态与 `unbootable` 位，别把两条分支当同一判据。

---

## 6. 关机 / 时序

### TM-01 进 fastboot 的唯一软入口 = `systemctl reboot --reboot-argument=bootloader`；`reboot2` 已退役
- **判据**：`reboot2` 现为 810 B 拒绝壳（`rc=1`，打印正确入口），真件留档 `/var/lib/elden/retired/reboot2-20261127`（sha `0c68ee5f…`）；封装唯一入口 `scripts/lib-soft-bootloader.sh` / `scripts/to-fastboot.sh` / `scripts/elden-to-bootloader.sh`。
- **因果**：旧 `reboot2` 709 368 B ELF 仍在 PATH，无参调用导致 phosh 出现后整机卡死；口径只写在文档里挡不住手滑。**2026-11-24 更正**：`systemctl reboot bootloader` 一直可用（推翻「三条软路径全灭」的第一条腿）；物理键组合 = **音量下 + 电源**（早期写「音量上」是笔误）。
- **证据**：`device/pitfalls/sessions/588-reboot2退役-设备上换成拒绝壳.md` #749；`device/pitfalls/sessions/333-Linux到fastboot三条软路径全灭-要物理键.md` #701（含 11-24 更正）；`345-…` #712。
- **规避/门禁**：rootfs/镜像重建会装回真件 ⇒ 重建后重跑 `scripts/retire-reboot2.sh`；判据 = `reboot2` 返回非 0 且提示正确入口；`misc` BCB `bootonce-bootloader` ABL **不采纳**，`qbootctl -u/-s` 写原语不可用（`gpt_disk_commit: Invalid args`）⇒ 切槽仍必须到 fastboot 用 ABL 的 `--set-active`。

### TM-02 `eldroid-bootctl reboot bootloader`（PSCI 暖复位）后立刻 `fastboot boot` 不可靠，且命令偶发卡死关机路径
- **判据**：`eldroid-bootctl reboot bootloader`（`syscall(SYS_reboot, …, RESTART2, "bootloader")`，跳过 systemd 关机序列）→ fastboot → 立刻 `fastboot boot` 实测黑屏+屏幕崩坏/core dump 告警，几十秒后回正常槽；同镜像同天改走 `ssh elden-root 'sync; reboot bootloader'`（systemd 正常关机路径）一次通过。
- **因果**：暖复位跳过 systemd 关机序列（服务不停、UFS/PMIC 不做有序下电），暖复位后立刻灌新内核时硬件状态/驱动假设不一致（最可疑一层；残留**未解**：无 pstore 记录）。另有 2026-11-07 两次实测 `eldroid-bootctl reboot bootloader` 第一次直接卡死（SSH 断、屏不动），第二次正常 4 s 进 fastboot ⇒ 间歇性；已加 detached 看门狗（`sleep 6; echo b > /proc/sysrq-trigger`），判据 = ≤10 s 出现 `fastboot devices`。
- **证据**：`device/pitfalls/sessions/286-暖复位后立刻fastboot-boot不可靠.md` #650；`173-reboot-bootloader卡死Linux与ABL写槽位retry.md` #525/#542。
- **规避/门禁**：上机默认用 `ssh elden-root 'sync; systemctl reboot --reboot-argument=bootloader'`；`to-fastboot.sh --boot` 标不推荐；必须走暖复位时进 fastboot 后先 `fastboot reboot-bootloader` 让 ABL 重新初始化再 `fastboot boot`。另：`[L] found=1 / [L] LoadImage=Success` 是 BdsDxe 在 `StartImage` 之前打的，不能当证据（#525 §3）。

### TM-03 Linux 关机被用户服务拖 ~90 s ⇒ 软重启到 fastboot 预算 ≥186 s
- **判据**：`journalctl -b -1` 实测：`Stopping session-c1.scope` 10:30:37 → `Stopping timed out. Killing.` 10:32:07（整整 90 s，SIGKILL `gnome-session-i`）；同秒才开始停 `user@1001.service` 与 `audio-share-client.service`；整段关机 91 s。
- **因果**：直接拖 90 s 的是 `session-c1.scope` 的 stop timeout（`gnome-session-i` 不响应 SIGTERM）；`audio-share-client.service` 是 user unit，挂在 `user@1001`，user manager 不结束它就不会被 stop（它不是 90 s 的直接计时器；是否自身忽略 SIGTERM **未解**，待单变量复测）。
- **证据**：`device/pitfalls/sessions/954-Linux关机等待用户服务退出可拖90s-实测session-c1超时audio-share-client要等user-1001.md` #954；`Android/android-aslot-redeploy-20261225.md` §2.1/§4（本轮多次 `soft_to_bootloader` 约 186 s 上线 fastboot）。
- **规避/门禁**：软重启到 bootloader 的等待预算按 ≥186 s 设；待修（未做）：给长驻用户服务加 `TimeoutStopSec=`/`KillMode=`/`ExecStop=`；`session-c1.scope` 补 drop-in；确认 `as-client` 收到 SIGTERM 能关 `pw-cat` 子进程。

### TM-04 ABL 跳转异类载荷后 ~1–2 s 整机掉电
- **判据**：`shim-brk`（`brk #1`）与 `shim-spin`（`b .`）两臂表现相同：`fastboot boot` → 0.05 s 内 `usb_read failed`（ABL 已跳）→ 过联想 logo 立刻掉电 → 重启回落 Android，USB 采样在 ~3 s 消失。
- **因果**：掉电不是载荷崩溃/异常造成，而是 ABL 交棒后系统层固定行为（候选：ABL 跳转前 arm 的 PMIC/SoC boot watchdog，Linux 靠 `qcom_wdt`/SCM 早喂，Mu UEFI 没喂）。
- **证据**：`device/pitfalls/sessions/144-ABL跳转后1-2秒整机掉电.md` #480（`reports/artifacts/uefi-rb-20261031/abortshims/{shim-brk,shim-spin}-v0.img` + `scripts/uefi-boot-trial.sh`）。
- **规避/门禁**：任何「屏上标记/串口打点」方案必须在跳转后 1–2 s 内可见；想延长窗口第一候选 = 在 PrePi 最早期 pet/disable boot watchdog（不是先改显示代码）。**前提注**：该 1–2 s 窗口内是否真的进入载荷**未证实**（与 EF-06 同源）。
