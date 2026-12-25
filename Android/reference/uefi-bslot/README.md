# Android/reference/uefi-bslot/ — UEFI 纯 b 槽 + GRUB 双系统菜单（Android 侧镜像）

> **这是 `kernel/uefi/` 的 Android 侧只读镜像副本（2026-12-25 复制）**。权威原件、后续更新、补丁/构建物都在
> `kernel/uefi/`；此处只保留 Android 侧需要的少量文档/脚本，不含大二进制/构建产物。
> 脚本的 `ROOT` 按原路径（`kernel/uefi/scripts/../../..`）解析，**本目录副本不要直接运行**。

## 0. 结论速览（从原件提炼）

1. **分区角色（纯 b 槽，不动 `boot_b`）**（`uefi-bslot-plan-20261121.md` §0）：
   - `boot_b`：保持 Linux 直启（ABL 直读 `boot_b`，回退路径），不动。
   - `recovery_b`：原厂 Android recovery → 换成 UEFI 载荷（`boot.img` 形状；ABL 只认这个）。
   - `vendor_boot_b`：原厂 vendor_boot → 做成 FAT32 ESP（`EFI/BOOT/BOOTAA64.EFI` + 内核/initrd/grub.cfg）。
   - `dtbo_b` 全 0、`vbmeta_b` 自签 Flags 3（不改）；`uefi_b/abl_b/xbl_b` 等固件分区一律不碰。
   - 进 GRUB 的触发 = 往 `misc` 写 **BCB `boot-recovery`**（有 2026-11-19 实测先例）；回退 = `misc` 清 0，普通重启回 `boot_b`（不依赖 fastboot）。
2. **GRUB 菜单放 a 槽 Android（方案 G）**：GRUB 不认 Android boot 头，必须把 a 槽拆成 GRUB 能吃的四件：
   `Image`（`boot_a` 内核）+ `init_boot_a` generic ramdisk 与 `vendor_boot_a` vendor ramdisk 拼接的 initrd + `vendor_boot_a` 的 dtb +
   `bootconfig` 键值搬进 cmdline（`androidboot.*`）；未知量 U1–U5（verity、bootconfig slot 约束、arm64 `devicetree` 模块、EFI stub、ramdisk 顺序）。
3. **已落地的 2026-11-21 进展**（plan §6，后文有被推翻/更正项）：
   - `vendor_boot_b` 已成 FAT32 `LABEL=ELDENESP` / UUID `88D0-7871` / 4K 扇区；GRUB standalone 6 971 392 B（ARM64）。
   - 外置菜单：EFI 只做 `search --label linux` → `configfile /boot/grub/grub.cfg`；`linux17:/boot` 有 Image/initrd/dtb + `grub.cfg`；
     `linux17:/boot/android-a/` 备了 a 槽四件（Image 36.7M / initrd 9.5M / dtb 6.5M / cmdline）；菜单 4 项（Linux、Android a slot、Android a slot verity disabled、重启/关机）。
   - 两个新坑：FAT 扇区必须 `mkfs.vfat -F 32 -S 4096`（UFS 4K 逻辑扇区，512 会拒挂）；`boot_b` 的 kernel 是 gzip，GRUB 只能吃解压后的 `Image`，`dtb` 靠 FDT magic `d00dfeed` 搜（`dt_size` 字段=2 不可用）。
4. **GRUB arm64 `linux` 命令的硬墙（需先看 `kernel/uefi/`）**：
   `kernel/uefi/archive/20261219-reports-old/uefi-clean-pc1-and-grub-menu-20261110.md` 与
   `grub-direct-vs-secondstage-20261110.md`（PITFALLS #558/#195）记录：arm64 GRUB 的 `linux` 走 EFI-stub 交接，在本平台 `ExitBootServices` 后必死；
   当前唯一可用路径是二级 `LinuxLoader`。因此方案 G 若走 GRUB `linux` 起 Android 内核，先要过这条墙（`uefi-bslot-plan` 的 U4 未决）。
5. **a 槽 `dtbo_a` 与原生 Android 的冲突**（`uefi-dtbo-a-rootcause-20261110.md`）：
   ABL `BootLinux` 后会 `Apply Overlay` 把 `dtbo_<slot>` 套到 DTB；原厂 `dtbo_a` 是合法 Android DTBO，套到自研 Linux DTB 上会卡 logo。
   `uefi-a-slot-prepare.sh` 会把 `dtbo_a` 写成 32 MiB 全 0（并备份原厂件）——**副作用是 Android 不再能从 a 槽启动**；
   要回原生 Android a 槽必须先恢复原厂 `dtbo_a`（现盘备份见 `device/backup/H.../redeploy-.../pre/dtbo_a.img`、历史件 `device/backup/dtbo_a-pre-uefi-20261110.img`）。
6. **槽回退与取证纪律**（pitfalls 191 / 939 / 76）：
   - `fastboot boot` 与 flash 启动的 BDS 枚举结果不同（#571），判据不能跨形态横移。
   - ABL 会自动回退：失败扣 `slot-retry-count`，降到 0 标 `slot-unbootable=yes` 再起另一槽（#572）；但「7 次尝试 ≠ 7 次失败」。
   - `fastboot boot` v3 header 在本机 ABL「接受但不跳」⇒ 实验镜像一律 v0；失败会把当前槽标 unbootable；`logfs` 有 ABL 决策日志但不含崩溃那一发（#387）。
   - 安卓 a 槽失败自动回落 b 后，`logfs` seg0 只剩 `_b`（a 次被覆盖）；等待回落不能拿「ssh 可达」当判据，必须看 `/proc/sys/kernel/random/boot_id` 变化（#939）。
7. **当前状态（2026-12-25）**：`Android/android-aslot-redeploy-20261225.md` §6.2 记录 **UEFI/GRUB 菜单部署尚未上机**；a 槽已回原厂 ZUXOS 并进桌面、`dtbo_a` 为原厂件。本目录内容属于计划/镜像参考，不代表已落地。

> 注：`uefi-bslot-plan-20261121.md` §7 的部分判断在该文末尾已被晚些时候的实测更正（见原目录 `uefi-mu-espfirst-replay-20261121.md` 引用）；读时以 `kernel/uefi/` 最新报告为准。

## 1. 本目录副本清单与原件位置

| 副本（本目录） | 原件 |
|---|---|
| `uefi-bslot-plan-20261121.md` | `kernel/uefi/archive/20261219-reports-old/uefi-bslot-plan-20261121.md` |
| `uefi-dtbo-a-rootcause-20261110.md` | `kernel/uefi/archive/20261219-reports-old/uefi-dtbo-a-rootcause-20261110.md` |
| `191-UEFI落地两形态差异与槽自动回退.md` | `kernel/uefi/pitfalls/sessions/191-UEFI落地两形态差异与槽自动回退.md` |
| `939-安卓a槽失败自动回落b槽-logfs-seg0被覆盖且等待回落须判boot_id变化.md` | `kernel/uefi/pitfalls/sessions/939-安卓a槽失败自动回落b槽-logfs-seg0被覆盖且等待回落须判boot_id变化.md` |
| `76-UEFI载荷fastboot三坑-v3不跳与槽被标记unbootable.md` | `kernel/uefi/pitfalls/sessions/76-UEFI载荷fastboot三坑-v3不跳与槽被标记unbootable.md` |
| `uefi-a-slot-prepare.sh` | `kernel/uefi/scripts/uefi-a-slot-prepare.sh` |
| `esp-install-grub.sh` | `kernel/uefi/scripts/esp-install-grub.sh` |
| `esp-apply.sh` | `kernel/uefi/scripts/esp-apply.sh` |
| `grubenv-set.sh` | `kernel/uefi/scripts/grubenv-set.sh` |

未复制但相关的原件（按需去 `kernel/uefi/` 查）：
- 报告：`archive/20261219-reports-old/{uefi-clean-pc1-and-grub-menu-20261110.md, grub-direct-vs-secondstage-20261110.md, esp-gpt-apply-automation-20261118.md, uefi-mu-espfirst-replay-20261121.md}`
- 脚本：`scripts/{grub-arm64-standalone.sh, grub-arm64-arming-build.sh, grub-bootfiles.sh, uefi-flashed-trial.sh, uefi-grubcfg-arming.sh}`
- 当前 ESP/GRUB 构建物：`kernel/uefi/` 外的 `kernel/cache/build/grub-arm64/`、`device/out/`（不入库，不复制）
- 其它踩坑：`kernel/uefi/pitfalls/sessions/304-*`（grubenv 选臂不生效→固定 default 两枚 EFI）、`276-*`（gfxterm 字号上限）、`295-*`（大 initrd 交接坏）、`186-*`（GRUB 造件三坑）。
