# UEFI+原厂安卓双系统重部署：安卓 a 槽恢复原厂 ZUXOS 当日两轮总结（2026-12-25）

## 0. 摘要（先结论）

1. **安卓 a 槽已恢复并进入桌面**：`sys.boot_completed=1`、slot `_a`、指纹 `Lenovo/TB322FC_PRC/TB322FC:16/BQ2A.250610.001-BP2A.250605.031.A3/ZUXOS_1.5.10.259_260611_PRC:user/release-keys`、`ro.boot.veritymode=disabled`、SELinux `Enforcing`。
2. **E-I「好 capex 起不来」真正根因 = super LP extent 映射写错**：当前 `system_a` 是 **15 段 extents**，旧 E-I 的 r3/r4 被按连续 LBA 写到了 `system_ext_a`，既没改对 `system_a`，又覆盖了 `system_ext_a` 36 KiB。按真实 LP extents 修正并恢复 `system_ext_a` 后，a 槽不再早期复位。
3. 修正后 a 槽先落到 Android recovery（`Can't load Android system / Your data may be corrupt`），执行 **Factory data reset** 后正常进桌面（只影响 userdata/metadata；当前 18 项 GPT 下不碰 `linux17`/`boot_b`）。
4. 设置 → 开发人员选项崩溃根因 = debug adb 补丁把 `ro.debuggable`/`ro.force.debuggable` 改为 `1`，触发 Settings 的 `LogpersistPreferenceController` 写 `persist.logd.logpersistd.buffer`，被 SELinux 拒绝（`permissive=0`）→ `RuntimeException: failed to set system property`。已回退 `system_a` build.prop 两块为原厂 pre（`ro.debuggable=0`），复测正常；vendor_a 的 3 个 debug 块暂时保留（强制 adb），adb 仍可用。
5. Linux b 侧全程未破坏：`boot_b` sha 保持 `d7265948…e46b41`，`linux17` 未写。UEFI/GRUB 菜单部署**未上机**（尚未开始）。

---

## 1. 当前设备状态（2026-12-25 末实测）

| 项 | 值 |
|---|---|
| 当前系统 | Android a 槽 ZUXOS，已进桌面 |
| `sys.boot_completed` | `1` |
| `ro.boot.slot_suffix` | `_a` |
| boot 指纹 | `Lenovo/TB322FC_PRC/TB322FC:16/BQ2A.250610.001-BP2A.250605.031.A3/ZUXOS_1.5.10.259_260611_PRC:user/release-keys` |
| `ro.debuggable` / `ro.force.debuggable` | `0` / `0` |
| `ro.adb.secure` | `1`（adb 仍在线可用，uid=shell） |
| `ro.boot.veritymode` | `disabled`（`vbmeta_a` 自签 flags1 `419e01ac…` 未改） |
| SELinux | `Enforcing` |
| super `system_a` 的 `com.android.ondevicepersonalization.capex` | 大小 `6,492,160`，sha256 `b3dfad96…92a63`（GSI 完好件，按真实 LP extents 写入） |
| super debug 补丁 | `system_a` 2 块已回退原厂；`vendor_a` 3 块（LBA 3351335/3351337/3422683）暂留 |
| 槽状态 | active `_a`；b 槽 Linux 启动项未改，`boot_b` sha `d7265948…e46b41` |
| 备份/证据根目录 | `device/backup/HA2EXB0E-16+512/redeploy-20261224/`、`device/out/phase0-redeploy-20261224/` |

---

## 2. 第一轮（交接前 + 12-25 上午）：Phase 0 基线与 a 槽首测

### 2.1 已完成
- **Phase 0 只读基线与备份**（git commit `d84310586c`，任务板 `t-20261225-15a47d`）：
  - GPT 双表：`device/backup/HA2EXB0E-16+512/redeploy-20261224/{lun0-primary,lun0-backup,lun4-primary,lun4-backup}.bin` + `SHA256SUMS.txt`
  - 12 个 key 分区 pre 备份：`pre/{metadata,misc,rawdump,boot_a,vbmeta_a,vbmeta_system_a,dtbo_a,init_boot_a,vendor_boot_a,recovery_a,recovery_b,vendor_boot_b}.img`
  - 原始读数/哈希/日志：`device/out/phase0-redeploy-20261224/`（`device/out` 不入 git，仅本机存在）
- **a 槽首测失败**：手改 LUN4 GPT 换 GUID/active=a 不生效（ABL 报 `Boot lun: 2 and BootableSlot: _a do not match`）；正确切槽必须走 `fastboot --set-active=a`（会搬 type GUID 并切 boot LUN 2→1）。已恢复原 LUN4 GPT 回 Linux b。
- **关机慢 pitfall #954**：Linux 关机耗时 91 s（`session-c1.scope` stop 超时 90 s，`audio-share-client.service` 随 `user@1001` 才停），落盘 `device/pitfalls/sessions/954-…`；软重启到 bootloader 需预留 ≥180 s，实测本轮多次 `soft_to_bootloader` 约 **186 s** 上线 fastboot。

### 2.2 事实记录
- LUN0 = 18 项双轨表：`super` 22 GiB、`userdata` 256.75 GiB、`linux17` 193 GiB；`userdata` 止于 LBA 73277434，`linux17` 起于 73277435。
- 历史三次毁 Linux 根均因原厂 GPT/`patch0`/`fastboot -w` 把 userdata 扩到盘尾；**在当前 18 项 GPT 下只清 userdata/metadata 不吞 linux17**。
- `fastboot --set-active` 禁止连续/中断调用（历史两次砖）；本轮均单发 + 读回 `current-slot`。

---

## 3. 第二轮（12-25 下午）：E-H/E-I A/B、LP extent 根因与修复、进桌面

### 3.1 E-H 复现（坏 capex + debug adb）
状态：原厂坏 capex + 20 KiB debug adb 5 块，active a。
- `fastboot --set-active=a` 单发读回 a；`fastboot reboot` 后：
  - **+42 s** 出现 `adb HA2EXB0E:device`（USB `17ef:7f3d Lenovo Y700`）
  - 卡 ZUXOS 动画，`init.svc.zygote=restarting`，无 `system_server`
  - logcat 命中已知根因链：`Unexpected component count in /system/framework/arm64/boot-framework-adservices.art, received 31, expected non-zero and <= 30` → 原厂 `com.android.ondevicepersonalization.capex` 损坏，apex 未挂载，BOOTCLASSPATH 50 vs 51，zygote `NoClassDefFoundError`。
- 证据：`device/out/phase0-redeploy-20261224/12-eh-reboot-observe.log`、`13-eh-android-adb/zygote-diag.txt`。

### 3.2 E-I 原始失败（好 capex 写入后早期反复复位）
- 用 EDL 写 GSI 完好 capex 的 5 段（读回 5/5 匹配），reset 后观测：
  - 177 s 内 0 adb、0 USB 枚举，随后回落 Linux b；
  - `logfs` 约 8 次 `Booting from slot (_a)` + `PM: Reset by PSHOLD / Hard Reset`；
  - 屏幕连 ZUXOS 动画都没有，用户确认「更早阶段就挂」。
- 期间还验证了 `metadata` 回到 pre `0aa4d38c` 仍失败，排除了 metadata 唯一变量。
- 证据：`14-ei-write.log`、`15-ei-reboot-observe.log`、`18-metadata-test-observe.log`、`logfs-after-…`。

### 3.3 真正根因：super LP extents 不是连续 LBA
从 `/dev/disk/by-partlabel/super` 头 2 MiB 解析 LP geometry + metadata（脚本 `device/scripts/android-lpdump.py` 同格式）：

- `system_a` 共 **15 段 extents**，总 2,996,381 个 4K 逻辑块；关键段：
  - ext0：LP `0..2898942` → 物理 LBA `303496..3202438`
  - ext1：LP `2898943..2941463` → 物理 LBA `3784928..3827448`
  - ext2：LP `2941464..2959354` → 物理 LBA `3842836..3860726`
  - （其余 ext3..ext14 见 `/tmp/sysa_dm_table.txt` 生成方法，报告见 `device/out/phase0-redeploy-20261224/19-fix-extent-mapping-write.log`）
- 旧 E-I 5 段实际落点错误：
  - r0/r1/r2 在 ext0，物理 LBA 303496/336269/344850 → **正确**
  - r3（LP 2916352）和 r4（LP 2940203..210）在 ext1，旧脚本按连续偏移写到物理 LBA **3219848 / 3243699**
  - 实测这两个 LBA 属于 **`system_ext_a`**（LP 14336、38187..38194），且写入读回 sha 与 patch r3/r4 完全一致（`6e85c892…`、`3f2c5f87…`）
- 结果：`system_a` 的 bitmap 与新 capex 数据块一直没写对；同时 `system_ext_a` 被覆盖 36 KiB。

### 3.4 修复动作与读回
写前备份真实 `system_a` r3/r4 到 `device/out/phase0-redeploy-20261224/ei-true-pre/`（sha `93ca7575…` / `c3502047…`）。随后在 Linux b 侧对 `/dev/sda` 写：
1. **恢复 `system_ext_a` 原内容**（来源 `e-i/pre/r3`、`r4`，即旧脚本从错误 LBA 读到的原 `system_ext_a` 备份）：
   - LBA 3219848 sha=`926c70e1…`（读回一致）
   - LBA 3243699×8 sha=`864b5297…`（读回一致）
2. **把 E-I patch 写到 `system_a` 真实 LP 位置**：
   - LBA 3802337（LP 2916352，g89 bitmap）sha=`6e85c892…`
   - LBA 3826188×8（LP 2940203..210，新 capex 数据块）sha=`3f2c5f87…`
3. 用真实 LP extents 构造 dm-linear 挂载 `system_a` 实测：
   - `/system/apex/com.android.ondevicepersonalization.capex` 大小 `6,492,160`，sha256 `b3dfad96…92a63`。

### 3.5 进 recovery 与 Factory data reset
- 修复后 a 槽不再 20 s 早期复位，而是 **+69~74 s 进入 Android recovery**（`adb devices` = `HA2EXB0E recovery`，USB `18d1:d001`，adb shell 因 user build recovery `shell_service.cpp:380` SIGABRT 不可用）。
- 屏幕提示：`Can't load Android system. Your data may be corrupt`，提供 Try again / Factory data reset。
- 分析：此前坏 capex 启动已往 `/data`、`/metadata` 写过不完整状态；连续 3 次 Try again 均回 recovery。按用户确认执行 **Factory data reset**。
- 当前 18 项 GPT 下只清 userdata/metadata，`linux17` 与 `boot_b` 安全。
- 结果：**成功进入 ZUXOS 桌面**，`sys.boot_completed=1`，slot `_a`。

### 3.6 设置 → 开发人员选项崩溃根因与修复
- 用户报告：打开开发人员选项崩溃退出。
- 抓取 `adb logcat -d -b crash`：
  - `Process: com.android.settings`
  - `RuntimeException: failed to set system property "persist.logd.logpersistd.buffer" to ""`
  - 栈：`AbstractLogpersistPreferenceController.setLogpersistOff` ← `onLogdSizeSettingUpdate` ← `LogdSizePreferenceController.updateState` ← `DashboardFragment.onResume`
  - 另有 SELinux 记录：`avc: denied { read } for name="u:object_r:logpersistd_logging_prop:s0"` 等（Enforcing，`permissive=0`）。
- 触发条件：debug adb 补丁把 `system_a` build.prop 的 `ro.debuggable` / `ro.force.debuggable` 从 `0` 改成 `1`，使 Settings 加载 `LogpersistPreferenceController`；该控制器在部分平台上写 `persist.logd.logpersistd.buffer` 被 SELinux 拒绝 → 设置崩溃。原厂 user build `ro.debuggable=0` 时不加载该控制器。
- 修复（EDL 单次写 2 块 + 读回一致）：
  - `system_a` LBA 490538 → `debug-patch/pre/system_a_187042.bin` sha=`02dec7d1…`（`ro.adb.secure=1`）
  - `system_a` LBA 490539 → `debug-patch/pre/system_a_187043.bin` sha=`4e19c8c6…`（`ro.debuggable=0`、`ro.force.debuggable=0`）
  - 备份/读回在 `device/out/phase0-redeploy-20261224/debug-revert-sysa/`
- 保留未回退：`vendor_a` 3 个 debug 块（LBA 3351335/3351337/3422683）仍强制 `sys.usb.config adb`。
- 重启后实测：**+54 s `sys.boot_completed=1`**，`ro.debuggable=0`、`ro.force.debuggable=0`、`ro.adb.secure=1`、adb 在线；用户复测开发人员选项不再崩溃。

---

## 4. 今日新增关键教训 / 坑

1. **super 内逻辑分区必须按 LP extents 映射，不能假设连续 LBA**（本轮核心）：写 super 内任意块前先用 `android-lpdump.py` 同格式解析 `/dev/disk/by-partlabel/super` 的 geom/metadata，算出每个逻辑块的真实物理 LBA；写后必须用**真实 extents 映射**挂载验证，而不能用连续 dm-linear 自证。
2. **`fsck.f2fs -l <img文件>` 会原地修改镜像**（实测改 4 个字节：offset 1032/1036 及 checkpoint 副本 5128/5132，把 log_sectorsize 12/0 改成 9/3）：
   - `device/backup/.../pre/metadata.img` 被 `-l` 改过，已按原 hash 还原回 `0aa4d38c…`；
   - `post-eh/metadata-9d4feed6.img` 也重新下载还原 `9d4feed6…`。
   - 以后对 f2fs 镜像做只读检查先复制副本，或只用 `--dry-run` 并在副本上跑。
3. **旧 `e-i/pre` 的 r3/r4 实际是 `system_ext_a` 备份，不是 `system_a` 备份**；真实 `system_a` pre 已另存 `ei-true-pre/`。
4. **debug build.prop 改 `ro.debuggable=1` 会打开 Settings 的 logpersist 控制器**，在 Enforcing + 该 SELinux 策略下会崩开发人员选项；调试 adb 尽量只改必要属性（或只保留 vendor init 强制 adb，不动 `ro.debuggable`）。
5. **软重启到 fastboot 要留 ≥186 s**（#954 关机慢）；`fastboot --set-active` 单发 + 读回；不要在恢复期反复触发失败启动消耗 slot retry。

---

## 5. 证据与备份索引

- 备份根：`device/backup/HA2EXB0E-16+512/redeploy-20261224/`
  - `pre/`：GPT 外 12 个关键分区（含 `metadata.img` 已还原 `0aa4d38c…`）
  - `post-eh/metadata-9d4feed6.img`：E-H 后 metadata（已还原）
- 运行日志/读数：`device/out/phase0-redeploy-20261224/`
  - 基线/备份：`00-baseline.txt`、`01-gpt-dump.log`、`02-partition-sha.txt`、`03-super-blocks.txt`、`04-partition-backup.log`
  - E-H：`10-soft-to-bootloader.log`、`11-eh-set-active-a.log`、`12-eh-reboot-observe.log`、`13-eh-android-adb/`
  - E-I 误写与观测：`14-ei-write.log`、`15-ei-reboot-observe.log`、`16-20…`、`18-metadata-test-observe.log`
  - extent 修复：`19-fix-extent-mapping-write.log`、`ei-true-pre/`、`ei-pre-rb/`、`ei-new-rb/`
  - recovery/桌面反弹：`21-set-active-a-ei-fixed.log`、`22-ei-fixed-observe.log`、`23-ei-fixed-clear-misc-observe.log`
  - 开发人员选项修复：`debug-revert-sysa/{before,after}_490538.bin`、`{before,after}_490539.bin`
- 历史根因报告：`device/reports/android-aslot-rawdump-rootcause-20261218.md`、`device/reports/route-plan-20261220-zuxos.md`

---

## 6. 遗留与下一步

1. **彻底回原厂纯净基线（未做）**：当前 `system_a` 两块已回原厂，但 `vendor_a` 3 个 debug 块仍在（强制 adb / `vendor.usb.use_gadget_hal=0` / `ro.adb.secure=0`）。若要完全 stock ZUXOS：
   - 用 `debug-patch/pre/{vendor_a_15007,vendor_a_15009,vendor_a_86355}.bin` 按真实 LP extents 回写 3 个物理位置；
   - 回写后 adb 可能停止/需授权，先确认能通过屏幕或 Linux b 侧操作；
   - 回写前保留当前 super 相关块备份与读回。
2. **UEFI/GRUB 菜单部署（未上机）**：计划 `recovery_b ← Mu UEFI 载荷`、`vendor_boot_b ← FAT32 ESP(4K 扇区)`、`misc` BCB 触发；`boot_b` 保持 Linux 不动。资产/方案在 `kernel/uefi/`（`uefi-bslot-plan-20261121.md`、`grub-arm64-*.sh`、`esp-*.sh`）。注意任何 super 内写都必须走真实 LP extents。
3. **未解/未证实**：crash log 中另有 `vendor.qti.qvirt-service_rs` 找不到 `liblogger.dylib.so` 的周期性 linker 错误，以及一次 `vendor.qti.frameworks.utils` seapp context 报错；不属于本次开发人员选项崩溃，是否原厂既有、是否影响 ZUXOS 功能**未解**，后续可按需查。
4. 进度记录：git commit trailers + 任务板 `t-20261225-15a47d`；本报告按用户要求放在 `Android/` 目录。
