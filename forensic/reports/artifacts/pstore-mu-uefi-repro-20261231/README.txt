# pstore Mu UEFI/GRUB initrd-overlap 真机复现证据（2026-12-31）

设备：HA2EXB0E（Lenovo Y700 2024 / TB322FC / SM8750，elden），active slot=_b。
盘面基线：vendor_boot_b=ESP（FAT32 LABEL=ELDENSP，整分区 sha256 af97b799…），
recovery_b=p69 Mu UEFI 载荷（sha256 38202e12…），boot_b 未写（d7265948…），
/boot/grub/grub.cfg sha256 06c23a4097f374061efe5d88908a2f1791cb99dcb5ecc5f2223fc39aead4f3ab。

## 固件与链路

- 本次上机固件 p71：`uefi-preamble71-r1.img`，sha256
  `9427e573280099a085e40db5925738c32616414eb7dc7eb1a23fc6d509e7fdcb`（67,194,880 B）。
  由 `uefi/reports/artifacts/uefi-20261226R78-p71/`（BootShim.bin+SM8750_EFI.fd）
  经 `uefi/mu-silicium/scripts/uefi-repack-v2aligned.py --base /tmp/uefi-p69-check/uefi-preamble69-r1.img`
  复现同 sha；`fastboot boot` 走 `device/scripts/fb-boot.sh`（槽闸 active=b 通过）。
- 固件执行证据：`logfs` 尾窗 `R68LOG n=` 跨发自增（n=3→4→5），带
  `s1:bds-in … s9:esp-ld-ok`，说明 p71 的 BDS 找到 FAT ESP 并加载 GRUB。
- GRUB 证据：GRUB 成功起内核时 cmdline 含 `elden_bootmenu=grub elden_grub_token=20261226`
  与 `BOOT_IMAGE=/boot/Image`（见 `16-post-bootonly.txt`、`27-post-guard.txt`）。

## 三次真机发次

1. **未守卫内核 + ramoops enabled DTB**（`01`–`10`）：
   `/boot/Image` 原样（sha256 `41178278…`，无 pstore initrd 守卫），
   `/boot/elden.dtb` 临时置 `status=okay`（sha256 `1e3da693…`）。
   结果：GRUB 已运行（logfs `R68LOG n=3`），但内核未起来，ABL 回落生产 `boot_b`
   （`07-post-boot.txt`：uname `…g0c176e8fd5eb`，cmdline 为 ABL 直启无 GRUB token；
   boot_id `4b3ae868-…`）。`/sys/fs/pstore` 无记录（失败发被自身 ramoops 控制台覆盖，符合 pitfall #665）。
2. **未守卫内核 + 原 disabled DTB 对照**（`11`–`17`）：
   `/boot/elden.dtb` 恢复原样（sha256 `0a4452ac…`，ramoops@c2000000 `status=disabled`）。
   结果：GRUB 起 `/boot/Image` 成功（`16-post-bootonly.txt`：cmdline 带 GRUB token，
   boot_id `4f515417-…`，logfs `R68LOG n=4`；dmesg 无 ramoops 重叠日志）。
   ⇒ 唯一变量 = DTB 里 ramoops 是否启用。
3. **守卫内核 + ramoops enabled DTB**（`20`–`29`，决定证据）：
   `/boot/Image` 临时换成守卫核 `/boot/Image-vk213-guard`（sha256 `da666d35…`，
   UTS `7.4.0-rc6-debug-vk189-suspend-rustbinder-gb0e1bc378bff`），
   `/boot/elden.dtb` 用 enabled DTB（sha256 `1e3da693…`）。
   结果（`27-post-guard.txt`）：GRUB 起内核成功（cmdline 带 GRUB token，boot_id
   `948c9f76-51c9-4156-b1e3-7e94abb91abc`，logfs `R68LOG n=5`），dmesg：
   - `OF: reserved mem: 0x00000000c2000000..0x00000000c23fffff (4096 KiB) nomap non-reusable ramoops@c2000000`
   - `ramoops c2000000.ramoops: ignoring dmesg zone 0xc2000000-0xc20fffff: it overlaps the initrd (0xc1c10000-0xc59aa5e0)`
   - `ramoops c2000000.ramoops: ignoring console zone 0xc2100000-0xc22fffff: it overlaps the initrd (0xc1c10000-0xc59aa5e0)`
   - `ramoops c2000000.ramoops: ignoring pmsg zone 0xc2300000-0xc23fffff: it overlaps the initrd (0xc1c10000-0xc59aa5e0)`
   - `ramoops c2000000.ramoops: every zone overlaps the initrd; ramoops disabled for this boot`
   - `Unpacking initramfs...` → `Freeing initrd memory: 63080K` → `Run /init as init process`
   initrd 物理区间 `0xc1c10000–0xc59aa5e0`（跨度 0x3d9a5e0 = 64,595,424 B），
   完整覆盖 ramoops 保留区 `0xc2000000–0xc23fffff`（落入 initrd 内偏移 0x3f0000–0x7f0000）。

## 还原与边界

- `/boot/Image` 已还原 sha256 `41178278…`，`/boot/elden.dtb` 还原 sha256 `0a4452ac…`，
  `/boot/grub/grub.cfg` 未动（`06c23a40…`）；重启回生产 `_b` Linux
  （`31-post-restore.txt`：uname `…g0c176e8fd5eb`，Active slot `_b`）。
- 全程零 GPT/分区/ESP/boot_b/recovery_b 写入；仅 `/boot/Image` 与 `/boot/elden.dtb`
  两个文件临时换件（先备份/读回，后还原/读回；大二进制备份未入库，原 `/boot/Image`
  同件在 `device/out/gtk4-row-vk218-20261231T061644Z/Image`，原 DTB 同件在
  `device/out/daily-elden-20261230T044140Z-hw/parent/diag/prod-elden.dtb`）。
- enabled DTB 可由原 DTB 一条命令重建：
  `fdtput -t s prod-elden.dtb /reserved-memory/ramoops@c2000000 status okay`
  （sha256 `1e3da6932a4c1ae7d0071fdc1f68964a46bfe22fcbb31f672a6c46affa31cd2c`）。
- `*.log` 已统一改名 `*.log.txt` 以符合 reports/artifacts 入库白名单。
