# Mu UEFI/GRUB 把 initrd 分配进 DTB `ramoops` 保留区：当前固件真机复现（2026-12-31）

> 结论先行：**已复现**。当前 Mu UEFI 载荷 p71（sha256 `9427e573…`）经 ESP GRUB
> 交接 64 MB initrd 时，把 initrd 物理区间分配到 `0xc1c10000–0xc59aa5e0`，完整覆盖
> DTB `no-map` 保留区 `ramoops@c2000000`（`0xc2000000–0xc23fffff`，4 MiB）；
> 未守卫内核起不来并回落 `boot_b`，守卫内核打出三段 `ignoring … overlaps the initrd`
> 与 `ramoops disabled for this boot` 后正常起进 `/init` 与 SSH。
> **未外发**：仅落可复现证据与上游草稿（外发仍需用户二次核对 + send-gate）。

## 0. 数字结论

| 项 | 读数 |
|---|---|
| 复现对象 | Mu UEFI 载荷 p71 `uefi-preamble71-r1.img`，67,194,880 B，sha256 `9427e573280099a085e40db5925738c32616414eb7dc7eb1a23fc6d509e7fdcb`（由 `uefi/reports/artifacts/uefi-20261226R78-p71/` 经 `uefi-repack-v2aligned.py --base p69` 逐字节复现） |
| 链路 | active `_b` → `fastboot boot`（`fb-boot.sh` 槽闸 OK）→ p71 → ESP `vendor_boot_b`（FAT32 `ELDENSP`，sha `af97b799…`）→ GRUB `BOOTAA64.EFI` → `/boot/grub/grub.cfg`（`06c23a40…`）→ `/boot/Image` + `/boot/initrd.img`（64,595,425 B，sha `3282ae6c…`）+ `/boot/elden.dtb` |
| initrd 物理区间 | `0xc1c10000–0xc59aa5e0`（跨度 `0x3d9a5e0` = 64,595,424 B） |
| ramoops 保留区 | `0xc2000000–0xc23fffff`（4 MiB，`no-map`）⇒ 完整落在 initrd 内（偏移 `0x3f0000–0x7f0000`） |
| 守卫核证据 | dmesg 3 个 zone 逐条 `ignoring dmesg/console/pmsg zone … it overlaps the initrd (0xc1c10000-0xc59aa5e0)`，随后 `every zone overlaps the initrd; ramoops disabled for this boot`；`Unpacking initramfs...` → `Freeing initrd memory: 63080K` → `Run /init` → SSH 可达 |
| 未守卫对照 | 同一 enabled DTB + 原 `/boot/Image`（无守卫，sha `41178278…`）：GRUB 已运行（logfs `R68LOG n=3`）但内核未起来，ABL 回落生产 `boot_b`（boot_id `4b3ae868-…`）；`/sys/fs/pstore` 无记录（被自身 ramoops 控制台覆盖） |
| 关掉 ramoops 对照 | 原 DTB（`0a4452ac…`，`ramoops@c2000000 status=disabled`）：未守卫内核经 GRUB 正常启动（cmdline 带 `elden_bootmenu=grub`，boot_id `4f515417-…`，logfs `R68LOG n=4`） |
| 还原 | `/boot/Image` → `41178278…`、`/boot/elden.dtb` → `0a4452ac…`，重启回生产 `_b`（uname `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，Active slot `_b`）；全程零 GPT/分区/ESP/`boot_b`/`recovery_b` 写入 |

## 1. 证据与复现命令

证据目录：`forensic/reports/artifacts/pstore-mu-uefi-repro-20261231/`（`README.txt` + 逐发日志）。

关键文件：
- `27-post-guard.txt`：决定发（守卫核）的 uname/cmdline/dmesg 摘要（boot_id `948c9f76-51c9-4156-b1e3-7e94abb91abc`）
- `27-dmesg-guard-full.txt`：同发完整 dmesg
- `07-post-boot.txt`：未守卫发回落生产的读数（boot_id `4b3ae868-…`）
- `16-post-bootonly.txt`：disabled DTB 对照（boot_id `4f515417-…`）
- `22-pre-guard.txt` / `28-post-guard-logfs.txt`：p71 执行的 `R68LOG n=` 跨发自增（3→4→5）
- `29-restore-readback.txt`、`31-post-restore.txt`：还原与生产回路确认

复现要点（设备侧临时换件均先备份、后读回，结束还原）：
1. 把 DTB 的 `ramoops@c2000000` 从 `disabled` 改 `okay`（`fdtput -t s … status okay`，
   sha256 `1e3da693…`）；把 `/boot/Image` 临时换成守卫核 `/boot/Image-vk213-guard`
   （sha `da666d35…`，UTS `…gb0e1bc378bff`）。
2. `device/scripts/device-ctl --yes boot-bootloader` → `device/scripts/fb-boot.sh /tmp/p71-rebuilt.img`
   （p71 由上述 repack 命令复现同 sha；槽闸要求 active=`_b`）。
3. 上机后取 `dmesg | grep -iE 'ramoops|initrd'`、`uname -r`、`/proc/cmdline`。
4. 发完把 `/boot/Image` 与 `/boot/elden.dtb` 还原并读回 sha，`sync; systemctl reboot` 回生产 `_b`。

## 2. 归因与边界

- **直接证据只证明“固件分配的 initrd 区间与 Linux DTB 保留区重叠”**：Mu UEFI 的
  `AllocatePages`/GRUB LoadFile2 路径不识别 Linux DTB 的 `reserved-memory`（Linux 侧概念），
  64 MB initrd 落在 `0xc1c10000–0xc59aa5e0` 并盖住 `ramoops@c2000000`。
- **未守卫发只见到回落生产 `boot_b`**，未直接采到失败发 dmesg（ramoops 自覆盖，符合 pitfall #665）；
  失败因果链沿用 2026-11-15 定案（#665）与 guard 发的 `ignoring … overlaps the initrd` 读数。
- 本轮**未**写 GPT/分区/ESP/槽，未改 `boot_b`；只临时换 `/boot/Image`、`/boot/elden.dtb` 两个文件。
- 与 2026-12-24 只读调研（`forensic/reports/pstore-uefi-grub-path-research-20261224.md`）的差别：
  当时设备无 ESP/GRUB 通道，判「不可复现」；2026-12-26 p69–p71 修复后 ESP 在
  `vendor_boot_b`、GRUB 菜单可进，本次用 `fastboot boot p71`（`active=_b`）恢复了
  「Mu UEFI → GRUB → Image+initrd」链路，无需 `eldenesp`/`set_active a`/写 GPT。

## 3. 上游草稿与门禁

草稿：`uefi/drafts/pstore-mu-uefi-initrd-overlap-20261231/ISSUE-DRAFT.md`
（拟投 `sunflower2333/mu_wide_platforms` issue；**未发**，外发前须用户二次核对 + send-gate）。
门禁读数见 `uefi/drafts/pstore-mu-uefi-initrd-overlap-20261231/GATE.txt`。
