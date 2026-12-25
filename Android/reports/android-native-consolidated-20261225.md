# 原生 Android（ZUXOS / a-b 槽）主线浓缩 —— 2026-12-25

> 性质：**只读汇总/提炼**。把 2026-10 .. 12-25 散落在 `device/` 的本主题报告压成一条主线；本轮无新设备动作、无新裁决。
> 最新一手的实测报告在 `../android-aslot-redeploy-20261225.md`（下称 **R25**）；本文件只做索引与浓缩，冲突处以 R25 实测为准并在文中标注。
> 口径：`[实测]` / `[文证]` = 有报告或设备读数；`[未解]` / `[未证实]` / `[未上机]` = 不得当结论。
> 源路径均为 `Android/reports/`（下称 `R/`）或 `Android/archive/`（下称 `A/`）内的副本名，原址见 `R/README.md`。

---

## 0. 一页摘要（先结论）

1. **路线**：2026-11-28 用户裁定「Waydroid 收益低 → 冷备」、G2 主路线 = **droidloom**（应用兼容线）；原生 a 槽 ZUXOS 作为**备选/生产基线**一直保留。12-20 定的 6 候选里 C4（原厂 `rawprogram`/`patch0` + `fastboot -w`）**永久禁止**。12-25 a 槽在设备上实测进桌面（`sys.boot_completed=1`、slot `_a`）——原生路线获得一次有读数的成功。[文证 R25 §3.5；`A/android-compat-route-decision-20261128.md`；`R/route-plan-20261220-zuxos.md` §2]
2. **a 槽起不来的根因不是单点，是一条分层链**（每层都有独立证据）：GPT 改名/type GUID 摆位 → `boot_a` 槽属性 unbootable → `metadata` 根 inode 损坏 → 原厂 `vbmeta_system` hashtree 尺寸不匹配（`-E2BIG`）→ 原厂 `ondevicepersonalization.capex` 损坏（zygote `NoClassDefFoundError`）→ **super LP extents 写错（12-25 才钉死：`system_a` 是 15 段非连续 extents，旧 E-I 的 r3/r4 写到了 `system_ext_a`）** → 进 recovery 后 `/data` 状态不一致（Factory data reset）。
3. **super 内写块必须按 LP extents**，不能假设连续 LBA。写 super 前先解析 `/dev/disk/by-partlabel/super` 的 LP geometry/metadata（`device/scripts/android-lpdump.py` 同格式），写后必须用**真实 extents 映射**挂载验证，不能用连续 dm-linear 自证。[R25 §3.3-3.4, §4.1]
4. **槽切换**：历史两次砖都来自 `fastboot --set-active` 半完成/重复/中断；但 12-25 实测**手改 LUN4 GPT 或只改 active 位不生效**（ABL 报 `Boot lun: 2 and BootableSlot: _a do not match`），**正确方式 = 单发 `fastboot --set-active=a`（会搬 type GUID 并把 boot LUN 2→1）+ 读回 `current-slot`**。这与 12-20 route-plan C0「禁用 `--set-active`」的写法相左，按 R25 实测为准。[R25 §2.1；`R/route-plan-20261220-zuxos.md` §2.3]
5. **写盘工具坑（AGENTS.md 硬断言）**：
   - **禁止对归档 `.img` 原地跑 `fsck.f2fs -l`**（该工具 1.16 的 `-l` 会改写镜像）。两次实证：12-18 `metadata_stock.img` 被改成 `8024c326…`（原厂 `a735fbc7…`），且与 `out/android-min-avb-20261118/metadata.img` 硬链接同 inode 同被改坏；12-25 `pre/metadata.img` 与 `post-eh/metadata-9d4feed6.img` 各被 `-l` 改写 4 字节（offset 1032/1036、checkpoint 副本 5128/5132）。`dump.f2fs` 同样会写它 dump 的镜像。只读检查先复制副本。[`R/android-aslot-process-regression-20261218.md` §2.3；R25 §4.2；`A/artifacts/android-a-slot-forensics-20261121/README.md`]
   - **能用 fastboot 的不进 EDL**；**禁止 `fastboot getvar all | head`**（截断打死 ABL USB 栈）；`fastboot fetch` 本机 ABL 不支持；`qdl reset` 报 `Command aborted`/USB 消失 = 停手，要人物理断电。[`R/android-aslot-process-regression-20261218.md`；`R/android-line-history-followup-20261220.md` §1；`R/route-plan-20261220-zuxos.md` §0]

---

## 1. Android 路线决策线

| 日期 | 决策/事件 | 证据 |
|---|---|---|
| 2026-10-11 | C0「真 Android 对照基线」从 a 槽 stock 采兼容层标准答案（`ZUXOS_1.5.10.259`，BL 已解锁，Widevine L1） | `A/c0-android-baseline-20261011.md` |
| 2026-11-28 | 用户裁定：**Waydroid 路线收益低，不再当主力**（冷备）；G2 主路线 = **droidloom**（R3 原生、shared-kernel） | `A/android-compat-route-decision-20261128.md` §0 |
| 2026-12-02 .. 12-04 | 不编译 AOSP 的六路线打标 + 内核契约 + 可执行路线 + 原生进程运行选型（应用兼容线，均只读） | `A/android-without-aosp-20261202.md`、`A/android-compat-no-aosp-research-20261202.md`、`A/android-no-aosp-executable-route-20261203.md`、`A/android-native-runtime-selection-20261204.md` |
| 2026-12-19 | 路线规划：**A = 现行 Linux 内起 droidloom cell（首选，零 boot 链改动）**；**B = 原生 a 槽单发（备选，需用户裁决 + 物理看屏窗口）** | `R/android-clean-boot-route-20261219.md` §4/§5 |
| 2026-12-20 | 路线 6（ZUXOS 部署）：C0 零新写单发 → C1 原位修 capex → C2 原厂干净 super+补 capex；**C4 原厂线刷+`-w` 判禁止**；C5 Denial 布局重建高不可逆需另裁；门序 G0–G7；**首要阻塞 = 现盘 LUN0 18 项 vs canonical Denial 16 项漂移**（护栏会 DRIFT/拒刷） | `R/route-plan-20261220-zuxos.md` §0 #6-7、§2 |
| 2026-12-25 | 双系统重部署（Phase 0 基线 + a 槽两轮）：**a 槽实测进桌面**；剩余 = 彻底回原厂纯净基线（vendor_a 3 debug 块）、UEFI/GRUB 菜单（未上机） | R25 §0、§3、§6 |

---

## 2. a 槽起不来的根因链（按时间，每层独立证据）

### 2.1 阶段一：GPT / 槽位层（11-16 .. 11-21）

| 日期 | 事件 | 结论/状态 | 证据 |
|---|---|---|---|
| 11-16 夜~11-17 18:53 | GPT-minimal：`super→elden-super`、`userdata→elden-data`（type 改 Linux filesystem） | ABL 级 `Device Error`，两边都起不来 | `R/android-gpt-audit-r111-20261215.md` §1 #4 |
| 11-17 19:2x | T1：只写 88 KiB GPT 回原厂（固件 39/39 未动） | 现象变「ABL 真启动」→ 根因 = 非原厂 GPT | 同上 §1 #5 |
| 11-17 20:02 | 整包原厂线刷 + `fastboot -w` | ✅ `boot_completed=1`（`linux17`/ESP 首次被覆盖） | 同上 §1 #6 |
| 11-18 19:0x | v1 `super_min` + **旧（未 wipe）`/data`** | ✅ **两发 `sys.boot_completed=1`**（历史唯一干净成功样本） | 同上 §1 #8 |
| 11-18 ≤19:35 | **wipe `/data` 后首启** | ❌ 卡 ZUXOS 动画 = 分水岭（同表同镜像） | 同上 §1 #9 |
| 11-18 20:09 | EDL 写回 `gpt_post-surgery_main0.bin` | `userdata` 449.748→**256.748 GiB** + `linux17` 193 GiB 入表；**晚于首次失败** | 同上 §0 #2-3 |
| 11-19 | v3 slim 上机 3 发 | 未进桌面；2 发 BCB 状态混淆按无效样本降级 | 同上 §1 #12；`A/android-slim-v3-20261119.md` |
| 11-20 11:35 | S1：清 BCB + 修 `boot_a` 属性 + `qbootctl -s a` | ❌ 失败回落；发现 `boot_a` 属性 `unbootable=1/retry=0` 前置坑 | `A/android-a-slot-attempt-20261120.md` |
| 11-20 22:35 | `fastboot --set-active` 半完成，只补 active 位 | **LUN4 type GUID 翻到 b 侧 → a 侧按 ABL `ValidateSlotGuids` 判据非法**（持续到 12-17） | `R/android-gpt-audit-r111-20261215.md` §0 #5 |
| 11-21 14:19 | H5 三发（原厂/自签 vbmeta × ext4/f2fs 空 `/data`） | 三发逐字相同 → **H5/H6a 已证伪**；H6b（`/data` 初始化路径）/H2/H7 存活 | `A/a-slot-h5-three-way-20261121.md` |
| 11-21 15:21 | 再调 `--set-active` | 砖：`ValidateSlotGuids: BootableSlot _b does not have valid guids` | `A/bootloader-slotguid-brick-20261121.md` |

### 2.2 阶段二：打开观测通道 + 定因（12-15 .. 12-18）

| 日期 | 轮次 | 关键结论 | 证据 |
|---|---|---|---|
| 12-15 | r110 | 两发 E1/E3 失败回落；**证明 ABL 确实尝试 a 槽**（属性被写成 `0x82`），但 a 尝试期 **USB 零枚举 60 s**，logfs seg0 拿不到 a 记录 ⇒ 观测黑盒（H7） | `R/android-a-slot-r110-20261215.md` §0 |
| 12-15 | r111 | GPT 审计：label 自 11-17 起未变；`userdata` 缩小不能解释首次失败；**新发现 LUN4 type GUID 摆位 a 非法/b 合法**（与失败共变，但 11-20 11:35 a 合法时也失败过 ⇒ 不能解释全部） | `R/android-gpt-audit-r111-20261215.md` §0；复核 `R/review-r111-android-20261215.md` |
| 12-17 | r121 | `fastboot --set-active=a` 把 a 侧 GUID 修回合法 + 刷 `vbmeta_a_root`/`init_boot_ksu` → **+35 s 落 recovery**（`18d1:d001`）；recovery `adb shell` 全部 SIGABRT，无法取 shell | `R/android-aslot-root-r121-20261217.md` §0 |
| 12-17 | r127 | 静态定因：a 槽跑的是**原厂 `recovery.img` ramdisk**；user build recovery adbd 缺 `adbd self:process setcurrent` → `shell_service.cpp:380` abort（结构性死路）；retry 未被消费（仍 =7） | `R/android-boot-recovery-r127-20261217.md` §0 |
| 12-17 | r128 | E-A：EDL 只读 8 MiB logfs → **9 次 `Booting from slot (_a)`**；G1/G3 否证、**G2 成立**（ABL 反复 normal boot a 槽→失败→retry 7→0→标 unbootable→回落 `_b`）；`--set-active` 不写 misc BCB | `R/android-aslot-ea-r128-20261217.md` §0 |
| 12-18 | rawdump | **破黑盒**：`rawdump`（LUN0 `sda14`，256 MiB）内含 Android GKI 6.6.118 minidump（`Raw_Dmp!`）→ ① `F2FS-fs (sda13): Failed to read root inode`（`metadata` 根 inode 损坏，r121 启动写坏 `df4843e3→a4a7b81a`）② `dm-verity: Hash device is too small (-E2BIG)`（原厂 `vbmeta_system_a` hashtree 按 11.25 GiB 算，机上 slim `system_a` 5296 MiB）→ `Attempted to kill init! exitcode=0x00007f00` | `R/android-aslot-rawdump-rootcause-20261218.md` §0 |
| 12-18 | E-F | 写回原厂重建 `metadata` + 自签 `vbmeta_a`（flags=1，`419e01ac…`，verity off）→ **+42 s 落原厂 recovery**（崩溃循环消失）⇒ verity/metadata 两处致命错误消除，剩余门槛 = `/data` 初始化（H6b） | 同上 §2 |

### 2.3 阶段三：surface 层与 LP extents（12-18 .. 12-25）

| 日期 | 事件 | 结论/状态 | 证据 |
|---|---|---|---|
| 12-18 | 发现**原厂 ROM 包自带 `com.android.ondevicepersonalization.capex` 损坏**（deflate `invalid distance code`、`0x269000` 起 57,344 B 全零 = 原厂 rawprogram 14 扇区空洞） | apex 未挂 → `BOOTCLASSPATH` 50 vs 预编译 51 → `boot-framework-adservices.art` component count 31 > 30 → zygote `NoClassDefFoundError` → `system_server` 不启动 → 卡 ZUXOS 动画 | `R/route-plan-20261220-zuxos.md` §0 #5；`R/android-line-history-retrospective-20261219.md` §2.1 |
| 12-18 | E-H 复现（坏 capex + debug adb 5 块） | +42 s 出 `adb HA2EXB0E:device`，卡动画；logcat 命中上述根因链 | R25 §3.1 |
| 12-18 | E-I 换 GSI 完好 capex 5 段（EDL 块写，读回 5/5） | **失败且更早**：177 s 内 0 adb/0 USB，8 次 `Booting from slot (_a)` + `PM: Reset by PSHOLD / Hard Reset`（观测只到 +14 s 就交接中止，判定无结果） | R25 §3.2；`R/android-clean-boot-route-20261219.md` §2.3 |
| 12-18 | 同日 17:14–17:23 `t2-stock-lun45.sh` 原厂线刷 + `fastboot -w` | **`linux17` 193 GiB 被 `userdata` 扩到 449.75 GiB 100% 吞并 + mke2fs 覆盖**（Linux 数据不可恢复；11-17/11-18/12-18 共 3 次毁 Linux 根） | `R/android-linux-destroyed-20261218.md` §0 |
| 12-19 | 只读核实：现盘 super 上 debug adb 5/5 块仍在；capex 5 段 sha = `e-i/rb`（不是复位回 pre） | 只报读数不定因；「a 槽现在能否进桌面」= 未知 | `R/android-clean-boot-route-20261219.md` §2.2-2.3 |
| 12-20 | 只读复核：现盘 LUN0 = 18 项双轨（`5dabc07f…`），canonical = Denial 16 项（`3c158ad6…`） | GPT 护栏/`t2-stock-lun45.sh` 写后 guard 会 DRIFT/拒刷 = **前置阻塞 [未解]** | `R/route-plan-20261220-zuxos.md` §0 #2 |
| 12-21 | 主机侧写 KSU root 用户手册（只写 LUN4 `vbmeta_a`+`init_boot_a`） | 手册明记 a 槽「从未实测 `sys.boot_completed=1`」；该前提已被 12-25 推翻 | `A/android-root-wechat-20261221/RUNBOOK.md` |
| **12-25** | **真正根因 = super LP extents 映射写错**：`system_a` 是 **15 段 extents**（总 2,996,381 个 4K 逻辑块），ext0 LP `0..2898942`→LBA `303496..3202438`，ext1 LP `2898943..2941463`→LBA `3784928..3827448` …；旧 E-I 的 r3(LP 2916352)/r4(LP 2940203..210) 按**连续 LBA** 写到物理 LBA `3219848`/`3243699`，实测属 **`system_ext_a`** ⇒ `system_a` 的 capex 数据块一直没写对，同时 `system_ext_a` 被覆盖 36 KiB | 修复：恢复 `system_ext_a` 原内容 + 按真实 LP extents 写 `system_a`（LBA `3802337`、`3826188×8`）；真实 extents dm-linear 挂载实测 capex 6,492,160 B sha `b3dfad96…` | R25 §3.3-3.4 |
| 12-25 | 修复后 a 槽 **+69~74 s 进 Android recovery**（`Can't load Android system / Your data may be corrupt`），3 次 Try again 均回 recovery → 用户确认 **Factory data reset** → **进 ZUXOS 桌面**，`sys.boot_completed=1`、slot `_a`、指纹 `ZUXOS_1.5.10.259_260611_PRC` | 18 项 GPT 下只清 `userdata`/`metadata`，`linux17`/`boot_b` 安全（`boot_b` sha `d7265948…e46b41` 未变） | R25 §3.5、§1 |
| 12-25 | 设置→开发人员选项崩溃根因：debug adb 补丁把 `system_a` build.prop 的 `ro.debuggable`/`ro.force.debuggable` 改为 `1` → Settings 加载 `LogpersistPreferenceController` → 写 `persist.logd.logpersistd.buffer` 被 SELinux 拒绝（Enforcing）→ `RuntimeException` | 回退 `system_a` 两块为原厂 pre（`ro.debuggable=0`）；`vendor_a` 3 个 debug 块暂留；重启后 +54 s `boot_completed=1`，用户复测不再崩溃 | R25 §3.6 |

---

## 3. GPT / 槽位

- **LUN0 现盘 = 18 项双轨表**（4K 扇区）：`super` 22.00 GiB（`90504..5857671`）、`userdata` 256.75 GiB（`5972392..73277434`）、`linux17` 193.00 GiB（`73277435..123871226`）、`rawdump`、`pstoredump`、`pstoreblk` 等。`userdata` 止于 73277434、`linux17` 起于 73277435。[R25 §2.2；`R/route-plan-20261220-zuxos.md` §1.2]
- **`userdata` 尺寸账**：stock 补丁态 `5972392..123871226` = 449.748 GiB → 11-18 20:09 写回手术表后 `5972392..73277434` = 256.748 GiB。首次失败（11-18 ≤19:35 wipe 后卡动画）发生在缩小**之前**，同表同镜像 ⇒ 尺寸不是首次失败原因；但 11-18 20:09 之后全部成功样本都在「449.748 GiB 无 linux17」、全败样本都在「256.748 GiB + linux17 在表」下，作为二次因素**只能靠后续实测排除/未取证**。[`R/android-gpt-audit-r111-20261215.md` §0 #3-4]
- **LUN4 type GUID 判据**（ABL `ValidateSlotGuids`）：`boot_<slot>.type == abl_<slot>.type` ⇒ 非法（`EFI_DEVICE_ERROR` / `BootableSlot _x does not have valid guids`）；合法 = 两者不同。历史上 GUID 摆位被 `--set-active` 半完成翻到 b 侧（a 非法，11-20 22:35 → 12-17），12-18 13:38–13:43 E-F 的 `--set-active=a` 修回合法。[`R/android-gpt-audit-r111-20261215.md` §0 #5；`R/android-line-evidence-audit-20261219.md` §0]
- **槽属性字节**（GPT attrs byte6）：`boot_a 0x22`(retry4) / `0x3f`(active+retry7) / `0x7f`(active+succ+retry7) / `0x82`(retry0+unbootable)；`boot_b 0x7f`/`0x7a`。b 槽出厂 `boot_b=0xf3`、`uefi_b=0xfb` 是 OEM 编码，**不是**失败标志（PITFALLS #678）。[`R/android-aslot-ea-r128-20261217.md` §0；`A/bootloader-slotguid-brick-20261121.md`]
- **12-25 切槽实测**：手改 LUN4 GPT 换 GUID/active 不生效（ABL 报 `Boot lun: 2 and BootableSlot: _a do not match`）；正确 = **单发 `fastboot --set-active=a`**（会搬 type GUID 并把 boot LUN 2→1）+ 读回 `current-slot`；禁止连续/中断调用（历史两次砖）。软重启到 bootloader 预留 **≥186 s**（Linux 关机 91 s，pitfall #954）。[R25 §2.1-2.2]
- **GPT canonical 漂移 [未解]**：现盘 18 项与 `DEVICE/gpt-denial-limbus64/` 16 项 canonical 不一致，`elden-gpt-guard.py` / `make-stock-guarded-xml.py` / `t2-stock-lun45.sh` 写后 guard / `android-ksu-flash.sh` §2b 会判 DRIFT/拒刷。[`R/route-plan-20261220-zuxos.md` §0 #2]

---

## 4. super / 逻辑分区（LP）

- 格式与工具链：`super` 22 GiB 容器，`lpmake/lpunpack` 往返验证过（`~/bin/`）；super 分片 `super_1..8` 的封装/空洞/精简额度研究见 `A/android-super-format-20261118.md`；包内 3 个候选 super 指纹：v1 `67ff7604…`、v3 `c6278f8e…`、原厂 `12c35980…`（原厂拼装件 sha `0c1b7963…`）。[`A/artifacts/android-a-slot-forensics-20261121/README.md`；`R/android-clean-boot-route-20261219.md` §1.2]
- **写 super 内任意块前先解析 LP geometry/metadata**，算出逻辑块的真实物理 LBA（`device/scripts/android-lpdump.py` 同格式）；写后用**真实 extents** 映射挂载验证（不能用连续 dm-linear 自证）。12-25 的 15 段 extents 与旧脚本连续写法的对比见 R25 §3.3。[R25 §4.1]
- **debug adb 补丁 5 块**（20 KiB）：`system_a` LBA `490538`、`490539`（build.prop：`ro.adb.secure`、`ro.debuggable`/`ro.force.debuggable`）；`vendor_a` LBA `3351335`、`3351337`（build.prop）、`3422683`（`init.qcom.usb.rc` `on boot` 强制 `sys.usb.config adb`）。12-25 后 `system_a` 两块已回退原厂，`vendor_a` 3 块暂留。[R25 §1、§3.6、§6.1；`R/android-clean-boot-route-20261219.md` §2.2]
- **`metadata` 变更史**：`df4843e3…`（r121 前）→ `a4a7b81a…`（r121 a 槽启动写坏，根 inode 0）→ 原厂重建 `a735fbc7…`/`29b7be67…` → `0aa4d38c…`（12-18 后被格式化/双清）→ 12-25 `pre/metadata.img`（注意被 `fsck.f2fs -l` 改过又还原）。[`R/android-aslot-rawdump-rootcause-20261218.md` §0；`R/android-clean-boot-route-20261219.md` §1.2；R25 §4.2]

---

## 5. EDL / 写盘 / 工具坑（踩坑结论，按 AGENTS.md 硬断言）

1. **fastboot 优先，能不进 EDL 不进 EDL**：12-18 有会话在已处于 fastboot 时仍 `oem edl` + `linux-gpt-apply.sh` 写 LUN4 GPT（而 `slot-switch.sh`/`--set-active` 就是 fastboot 命令）；每次 EDL 往返 1–2 分钟，并引入 E-I 误写 `system_ext_a` 的二次复位。12-19 事故 #949 复现同一模式。[`R/android-aslot-process-regression-20261218.md` §2.1；`R/android-line-history-followup-20261220.md` §1]
2. **`fsck.f2fs -l` 改镜像**（12-18 改坏归档件、12-25 再改 `metadata.img` 4 字节）；`dump.f2fs` 也写它 dump 的镜像。只读检查先复制副本；走 O_DIRECT sha 口径（`scripts/odirect-sha.py`）。[`R/android-aslot-process-regression-20261218.md` §2.3；R25 §4.2；`A/artifacts/android-a-slot-forensics-20261121/README.md`]
3. **`fastboot getvar all | head`** 截断响应可打死 ABL USB 栈，只能长按电源物理复位。[`R/android-aslot-process-regression-20261218.md` §2.2]
4. **`fastboot fetch` 本机 ABL 不支持**（备份只能设备侧 `dd`/EDL 读回）。[AGENTS.md 硬断言]
5. **`qdl reset` 报 `Command aborted`/USB 消失 = E-POST-STATE 缺位**：`qdl write` sha 读回成功 ≠ 写后可达态；停手请人物理断电，不反复重试。[`R/android-line-history-followup-20261220.md` §1；`A/android-root-wechat-20261221/RUNBOOK.md` §6.4]
6. **rc 被管道吞**：`bash x | tee y` 不 `pipefail` 会把 `exit 4` 吞成 `rc=0`（12-18 事故样本）；`scripts/t2-stock-lun45.sh` 已改用 `${PIPESTATUS[0]}`。[`R/android-linux-destroyed-20261218.md` §1；`R/android-line-history-followup-20261220.md` §2]
7. **写前备份 + 写后读回**：GPT 双表、`misc` head4k、关键分区 pre；写后读回 sha 与写入件一致才算过（12-25 全部走此流程）。[R25 §2.1、§3.4]
8. **E 执行门（E-GPT-COVERAGE / E-BACKUP-SUFFICIENCY / E-RC-PROPAGATION / E-POST-STATE / E-HIGHRISK-REGISTRY）**：selftest 5/5 rc=0（47 cases），但**生产接线 = 0，仍为 plan-only**（`grep` 在 `scripts/` 与 `.githooks/` 无命中，doctor 未接入）⇒ 规则文本在、机械门未拦。[`R/android-line-history-followup-20261220.md` §0 #2、§2]

---

## 6. AVB / KSU

- **AVB 链**：原厂 `vbmeta_a`（`55929c15…`，Flags=0，verity on）配原厂 `vbmeta_system_a`（`910e013b…`）时，hashtree 按完整 11.25 GiB `system` 计算，遇到 slim/异尺寸 `system_a`（5296 MiB）会 `verity: Hash device is too small (-E2BIG)`；自签 `vbmeta_a`（`419e01ac…`，Flags=1）使 `ro.boot.veritymode=disabled`，可绕开尺寸不匹配（与 11-18 两发成功一致）。[`R/android-aslot-rawdump-rootcause-20261218.md` §0-1]
- **去预装/精简边界**：逻辑字节口径释放 6.53 GiB vs `debugfs` 实回收 6.24 GiB（`A/android-min-avb-facts-20261118.md` §0）；v2 为不出件中间方案，v3 为最终 slim 形态（`A/android-slim-v2-20261119.md`、`A/android-slim-v3-20261119.md`）。
- **KSU 套件**：`out/android-root-20261119/`（`vbmeta_a_root.img` `5d93ba43…`、`init_boot_ksu.img` `e30ce75d…`，`sha256sum -c SHA256SUMS` 8/8 OK，`avbtool verify_image` OK）；`init_boot` 相对 stock 只多 `init.real` + `kernelsu.ko`（init 换壳）。造件报告 `A/android-ksu-avb-20261119.md`；刷写入口 `device/scripts/android-ksu-flash.sh`（默认 dry-run，含 GPT 护栏）。[`R/android-aslot-root-r121-20261217.md` §0；`R/android-boot-recovery-r127-20261217.md` F8]
- **KSU root 上机结果**：r121 刷入 `vbmeta_a_root` + `init_boot_ksu` 后 a 槽只到 recovery，`adb shell`/`su` 不可用 ⇒ **R1/R2 从未执行**；12-21 手册未执行；**「KSU 能否在 a 槽 ZUXOS 上拿到 root」[未证实]**（需在已进桌面的 12-25 状态上重新评估，且手册前提已变）。[`R/android-aslot-root-r121-20261217.md` §0；`A/android-root-wechat-20261221/RUNBOOK.md` §0]

---

## 7. 当前状态（2026-12-25 末，R25 §1 实测）

| 项 | 值 |
|---|---|
| 当前系统 | Android a 槽 ZUXOS，**已进桌面**（有设备读数） |
| `sys.boot_completed` / slot | `1` / `_a` |
| boot 指纹 | `Lenovo/TB322FC_PRC/TB322FC:16/…/ZUXOS_1.5.10.259_260611_PRC:user/release-keys` |
| `ro.debuggable` / `ro.force.debuggable` / `ro.adb.secure` | `0` / `0` / `1`（adb 仍在线，uid=shell） |
| `ro.boot.veritymode` / SELinux | `disabled`（`vbmeta_a` 自签 flags1 `419e01ac…` 未改） / `Enforcing` |
| super `system_a` capex | 6,492,160 B sha256 `b3dfad96…92a63`（GSI 完好件，按真实 LP extents 写入） |
| super debug 补丁 | `system_a` 2 块已回退原厂；`vendor_a` 3 块（LBA 3351335/3351337/3422683）**暂留** |
| Linux b 侧 | `boot_b` sha `d7265948…e46b41` 未变，`linux17` 未写 |
| 备份/证据根 | `device/backup/HA2EXB0E-16+512/redeploy-20261224/`、`device/out/phase0-redeploy-20261224/` |

---

## 8. 未解 / 未证实 / 未上机（不得当结论）

- **[未上机] UEFI/GRUB 菜单部署**：计划 `recovery_b ← Mu UEFI 载荷`、`vendor_boot_b ← FAT32 ESP(4K 扇区)`、`misc` BCB 触发，`boot_b` 保持 Linux 不动；资产在 `kernel/uefi/`，**尚未开始**。[R25 §6.2]
- **[未解] 彻底回原厂纯净 ZUXOS 基线**：`vendor_a` 3 个 debug 块仍在（强制 adb / `vendor.usb.use_gadget_hal=0` / `ro.adb.secure=0`）；回写后 adb 可能停/需授权，需先确认能通过屏幕或 Linux b 侧操作。[R25 §6.1]
- **[未解] ZUXOS/userspace 残留报错**：crash log 另有 `vendor.qti.qvirt-service_rs` 找不到 `liblogger.dylib.so` 的周期性 linker 错误，以及一次 `vendor.qti.frameworks.utils` seapp context 报错；是否原厂既有、是否影响功能**未解**。[R25 §6.3]
- **[未解] GPT canonical 漂移**：现盘 18 项双轨 vs 仓内 canonical Denial 16 项，护栏类脚本会 DRIFT/拒刷；是否需要改 canonical 或改护栏需裁决。[`R/route-plan-20261220-zuxos.md` §0 #2]
- **[未接入] 五条 E 执行门仍 plan-only**：selftest 通过但未接入 `scripts/`/doctor/`.githooks/`。[`R/android-line-history-followup-20261220.md` §2]
- **[未证实] KSU root 在 a 槽 ZUXOS**：从未在 Android userspace 验证（见 §6）。
- **[未证实 / 未解] 应用兼容线（G2）连带项**（非本主题主线，仅指针）：12-19 时 droidloom 在新根未装、`droidloom-base-0.1.0-49` 主机缺件、forky 专属 `unsafe Android storage parent: /` 报错未定位（`R/android-clean-boot-route-20261219.md` §2.1）；需在 droidloom 主题下继续。
- **[未取证] 12-19 19:09 前设备从 Denial 16 项恢复到 18 项双轨的过程**在仓内无报告（`R/route-plan-20261220-zuxos.md` §1.1 归 `[未证实]`）。

---

## 9. 源报告指针（本文件 §1–§8 的出处）

- 最新一手实测：`../android-aslot-redeploy-20261225.md`（R25）
- 现行证据链（12-15..12-20，14 份）：`R/README.md` §1
- 历史归档（10-11..12-04，23 份 + KSU 手册 + 11-21 取证/12-19 清单）：`R/README.md` §2
- 索引与复制规则：`R/README.md`
