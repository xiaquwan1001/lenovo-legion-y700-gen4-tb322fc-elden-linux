# 上机批次 D1（实机执行）：UEFI/GRUB 写盘尝试 + 切回 Android a 槽纯净基线（2026-12-26）

> 口径：`[实测]` = 本轮设备实读/实写读回；`[未解]` = 无设备证据；`[未上机]` = 仅备料。
> 本轮设备窗口（UTC 09:27–09:55，本地 17:27–17:55）：串行经 `device/scripts/device-ctl` + `device-lock.sh`；writer 每步读回。
> 当前收尾状态：**Android a 槽已进桌面（纯净基线）**，设备不再在 Linux b 槽；证据落盘 `device/reports/artifacts/d1-ondevice-20261226/`。

## 0. 结果（数字先行）

| 项 | 结果 | 证据 |
|---|---|---|
| UEFI/GRUB P2（写 `linux17:/boot` 四件） | ✅ 完成并逐件 sha 读回一致（`Image` 解压件 `41178278…`、`initrd.img` `3282ae6c…`、`elden.dtb` `0a4452ac…`、`grub.cfg` `9a03b0ea…`；`grep linux17`=0） | `01-p2-readback.txt`、`grub.cfg` |
| UEFI/GRUB P3（写 `recovery_b` = p69 UEFI 载荷 `38202e12…`） | ✅ 写后 Linux 读回前 67,194,880 B sha = `38202e12…`；`vendor_boot_b` 已 `esp4k.img` `af97b799…` 未改；`boot_b`/`vbmeta_b` 全程 `d7265948…`/`906e6922…` | `04-flash-recovery_b.log`、`06-p3-readback.txt` |
| UEFI/GRUB P4（写 `misc` BCB `boot-recovery` `8698abf4…` 后普通重启） | ❌ **未得到 GRUB 菜单/GRUB 令牌**：等待 SSH 超时后设备为 **ABL fastboot**（`fastboot devices` = `HA2EXB0E`，`current-slot: b`、`slot-unbootable:b: no`、`slot-retry-count:b: 7`）；已立即 `fastboot flash misc <4K 零>` 清 BCB 并回 `boot_b` Linux（`boot_id` 变、cmdline 无 GRUB 令牌、`misc` 头 4K=`ad7facb2…`）`[未解]` | `08-reboot-bcb.log`、`09/10/11/12-*.txt` |
| UEFI/GRUB 残局 | `recovery_b` 仍是 p69、`vendor_boot_b` 仍是 esp4k、`linux17:/boot` 四件仍在；`misc` 头 4K 全 0；b 槽日常路径仍可直接起 Linux。**菜单本身未证实**；故障原因待用户屏见/下一窗诊断 | `12-post-recovery-readback.txt` |
| Android P5（a 槽纯净基线） | ✅ **已进 ZUXOS 桌面**：`_a`、`sys.boot_completed=1`、指纹 `ZUXOS_1.5.10.259_260611_PRC`、`veritymode=disabled`、`verifiedbootstate=orange`、`ro.debuggable=0`、`ro.force.debuggable=0`、`ro.adb.secure=1`、`zygote=running`、`system_server` 在 | `05-android-props.txt`、`04-observe-a-boot.log` |
| P5 写入读回 | `vendor_a` 3 块已回原厂 pre（LBA 3351335→`3ce08a06…`、3351337→`0f70a86e…`、3422683→`e86cc40f…`）；`init_boot_a`=`e8206b81…`（259 stock）；`vbmeta_a`=`419e01ac…`（pre-KSU Flags1）；`boot_a` attr=`0x7f`；`misc` 头 4K 全 0 | `00-write-readback.txt`、`01-slot-switch-a.txt`、`02-restore-activea-gpt.txt` |
| 现状 | **设备在 Android a 槽**（SSH/NCM 不在）；Linux b 侧 `boot_b` 仍 `d7265948…` 未动 | `device-ctl who` / `05-android-props.txt` |

## 1. UEFI/GRUB 执行事实

1. 主机备料：`REPACK_BASE=$PWD/device/out/uefi-20261104R21-hostdiag-r1.img bash uefi/mu-silicium/scripts/uefi-r21-p7-ladder.sh --gen p69 --mkimg-only --outdir device/out/uefi-deploy-20261226` → `uefi-preamble69-r1.img` 67,194,880 B sha `38202e12…4fcc`（与 SURV 记录一致）。
2. P2：`device-ctl put` 四件到 `/boot`（`Image` 用解压件，非 gz 内核段）；读回 sha 全等、`head -c2 Image`=`MZ`、DTB `/reserved-memory/ramoops@c2000000 status=disabled`、cfg 无 `linux17`。
3. P3：`device-ctl --yes boot-bootloader`（`soft_to_bootloader` 186 s 上线 fastboot）→ 单发 `fastboot -s HA2EXB0E getvar current-slot`=`b` → `fastboot flash recovery_b uefi-preamble69-r1.img` OKAY → `fastboot reboot` → 8 s 回 Linux → 读回 `recovery_b` 前 16405×4096 B sha = p69，`boot_b` 仍 `d7265948…`，`qbootctl -a=_b`。
4. P4：写 `misc` 头 4K BCB（读回 `8698abf4…`）→ 普通 `sync; reboot`；**等待 SSH 400 s 超时**，检查发现设备在 fastboot（不是 GRUB 菜单、不是 Android、不是 SSH）；getvar 显示仍 `_b`、`slot-unbootable:b: no`、`retry 7`、`successful: yes`；用 `fastboot flash misc zero-4k.bin` 清 BCB → reboot → 6 s 回 Linux；`misc` 整分区 sha 回 `8da2a417…`。
5. 取证局限：`logfs` 只保留最近一次启动（#738），清 BCB 回 Linux 后 seg0 已被这次正常启动覆盖，**BCB 那发的 ABL/UEFI 记录未在清 BCB 前取回，已丢失**；**Mu UEFI 是否启动、是否出屏、GRUB 是否执行均 `[未解]`**，需要用户回忆/屏见（黑屏/logo/Mu 字/GRUB 菜单/fastboot 图标）或下一窗用屏的可见证据定位。`[未上机]/[未证实]` 项不变：p69 在 `recovery_b` flashed 形态仍未证明进 BDS/ESP。

## 2. Android a 槽纯净基线执行事实

1. 写前备份：`device/backup/HA2EXB0E-16+512/aslot-clean-20261226/`（LUN0/LUN4 GPT 主备、misc、KSU `vbmeta_a`/`init_boot_a`、当前 vendor_a debug 3 块、以及目标件 pre 与 SHA256SUMS）。
2. super 内写 3 块（Linux 侧 `/dev/sda` 4096 B 物理 LBA 写 + O_DIRECT 读回）：`3351335/3351337/3422683` 从 debug 块回写 `debug-patch/pre/vendor_a_{15007,15009,86355}.bin`，读回逐字节一致。
3. a 分区写：`init_boot_a` ← `revert/init_boot_a_259stock.img`（`e8206b81…`）；`vbmeta_a` ← `revert/vbmeta_a_flags1_selfsigned_20261118.img`（`419e01ac…`，即 R25 能进桌面的 pre-KSU 基线；未选 `--revert` 的原厂 Flags=0，避免撞已知 vbmeta_system/slim super 不匹配）。读回一致。
4. 槽属性与切槽：`slot-attr.py set a --retry 7 --no-unbootable --successful`，然后 `qbootctl -s a`；`qbootctl -a` 读回 `_a`。
5. **新发现（重要）：`qbootctl -s a` 在本机 96 项 LUN4 GPT 上是「部分交换」**：它只换了 11 个分区的 type GUID（boot/abl/dtbo/aop/tz/hyp/modem/keymaster/devcfg/qupfw 等），`recovery/vendor_boot/uefi/init_boot/aop_config/...` 等仍保持 b 槽侧 GUID，且把 busy 分区 attr 写成 `0x0f`；而真实可用 active-a 表（`device/backup/HA2EXB0E-16+512/edl-20261226-v2-pre/gpt4-{primary,backup}.bin`）是全部槽对交换。为避免 hybrid GPT，本轮从该 active-a 备份写回 LUN4 主备切片（写后 sha = `04fe58e9…` / `ad2dedcf…`），再用 `slot-attr.py` 把 `boot_a` 修为 `0x7f`；读回 `qbootctl -a=_a`、双表一致。**旧结论「Linux 侧 `qbootctl -s` 可安全切槽」（SL-12）需要收窄**；下次 a→b 切槽建议用单发 `fastboot --set-active=b` + 读回，或直接回写 canonical GPT 切片（active-b canonical 切片已留 `device/backup/HA2EXB0E-16+512/activeb-gpt-20261226/`）。
6. 清 `misc` 头 4K 全 0 后 `sync; reboot`；约 +200 s `adb HA2EXB0E device` 上线，随后 `sys.boot_completed=1`，全部判据见 §0。`/data/adb` 因 shell 权限不可列；KSU 移除以 `init_boot_a`/`vbmeta_a` 读回 sha 为证。

## 3. 回滚/续做指针

- 证据：`device/reports/artifacts/d1-ondevice-20261226/`；主机运行目录 `device/out/uefi-deploy-20261226/`。
- 备份：`device/backup/HA2EXB0E-16+512/uefi-deploy-20261226/`（写前 UEFI 相关）、`.../aslot-clean-20261226/`（a 槽写前/目标）、`.../activeb-gpt-20261226/`（canonical active-b GPT 切片）、`.../edl-20261226-v2-pre/`（canonical active-a GPT 切片）。
- 回 Linux b：单发 `fastboot -s HA2EXB0E --set-active=b` → 读回 `current-slot: b`+`slot-unbootable:b: no` → `fastboot reboot`（禁连调/中断；或 `qbootctl -s b` 前先核对 canonical 切片，见 §2.5 的新发现）。
- 撤掉 UEFI 部署（若不再试）：清 `misc` 4K 零；`fastboot flash recovery_b pre/recovery_b.img`（TWRP `dfaf3dde…`）；删除 `linux17:/boot` 新写四件（原为空）。
- UEFI 失败诊断待做：需用户屏见/照片；无屏结论前不重复写 BCB。失败即停已执行，未叠做。
