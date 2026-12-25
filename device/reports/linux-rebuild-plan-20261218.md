# Linux 根重建方案与资产核对（2026-12-18）

> 背景：2026-12-18 17:14–17:23 安卓恢复会话执行原厂全量线刷 + `fastboot -w`，把 LUN0 `linux17`（193.00 GiB）并入 449.75 GiB `userdata` 并被 mke2fs 元数据覆盖，现设备已无可用 Linux；证据见 `reports/android-linux-destroyed-20261218.md`。本文件是**只读核对 + 重建路线**，本轮**未对设备执行任何写操作**。

## 0. 现状（2026-12-18 19:2x 只读核验）

- `device/scripts/device-ctl who`：SSH 不通（`root@192.168.7.1` 超时）；`fastboot devices` = `HA2EXB0E fastboot`；`adb devices` 只有他人机 P40 `MDX5T20730009849`（禁止写）。
- 设备停在 fastboot；按前次取证：`current-slot=a`、`slot-unbootable:a=yes`、`slot-retry-count:a=0`、`slot-retry-count:b=6`；LUN0 当前为原厂 16 分区表（无 `linux17`/`pstoreblk`，`userdata` 449.75 GiB）。
- 仓内**无** `linux17` 全量 rootfs 归档（只有 952 KB `rootfs/` overlay 骨架）；主机根盘 67 GiB 可用，容不下 193 GiB 备份 ⇒ 定位 = **重建，不是数据级恢复**。

## 1. 已核对可用的重建资产（不自造路径）

| 资产 | 路径 | 实测身份 / 用途 |
|---|---|---|
| LUN0 写前 GPT 双表 | `backup/android-restore-20261218/gpt/gpt0-primary.bin`（24K）、`gpt0-backup.bin`（20K） | 本地 `gpt-surgery-tb322fc.py list`：**18 分区**，含 `linux17` first=73277435 last=123871226 = **50593792 扇区 / 193.0 GiB**、`userdata` 5972392..73277434 = 256.7 GiB、`pstoreblk` 5970344..5972391（2048 扇区）；`gpt4-*` 同目录留作 LUN4 对账 |
| 写表工具 | `device/scripts/linux-gpt-apply.sh` | 支持 `--lun 0 --restore <dir>`；单次 qdl 会话读旧表留回退 → 写备表 → 写主表 → 读回 → 设备端 `qdl sha256`；带双表 CRC/互指、live-GPT compare、O_DIRECT sha |
| 最小 ext4 根镜像 | `out/min-restore-20261119/rootfs-minbase-gadget-20261119.ext4.img` | **6,442,450,944 B**；本报告现跑 `device/scripts/odirect-sha.py --tsv` 得 **`abf96ec47067b642677e47f33441be48bd17a6be914a3cba2fffb8ec3c9ee604`**，与 `.sha256` 一致；= 11-19 的 Debian 13 trixie 165 包 minbase（含 `/init`/`usb-gadget`/`udhcpd.conf`），**中间态** |
| vk212 启动件 | `out/kernel-r102/boot-elden-adsp-heap-nomap.img`（`out/boot-elden-vk212.img` 软链） | manifest：image_size **86,257,664 B**、sha **`1718a8fe202389c42ed19ecc3f5e8bb9663610b33d1379980cdba519c697d1f4`**；kernel UTS `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；ramdisk = 全量 `out/ramdisk-vk181-working.cpio.gz`（`3282ae6c…`）；cmdline 含 `elden_root=LABEL=linux androidboot.slot_suffix=_b crashkernel=640M` |
| vk212 整套模块 | `out/kernel-r102/bundle/modules-full-7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb.tar.gz`（20 MB）/ `out/kernel-r102/modstage/lib/modules/<UTS>/` | 必须与 boot 的 UTS 同代，禁沿用旧 rootfs 里的模块树 |
| 签名/槽资产 | `device/scripts/sign-boot-b.sh`、`backup/vbmeta_b-20261110.img`、`out/dtbo-dummy.img` | 生成 `bootslot-b/boot_b.img`；LUN4 的 vbmeta_b/dtbo_b 方案沿用 RUNBOOK |

## 2. 重建路线（推荐顺序）

### S1 只读前置（不许省略）

```sh
export SN=HA2EXB0E
timeout -k 5 20 fastboot -s $SN getvar product
for v in current-slot slot-successful:b slot-unbootable:b slot-retry-count:b; do
  timeout -k 5 6 fastboot -s $SN getvar $v 2>&1 | head -1
done
device/scripts/linux-gpt-apply.sh --lun 0 --restore backup/android-restore-20261218/gpt --dry-run
```

判据：`getvar` 有真值、dry-run 打印 **18 分区**且两表 CRC/互指/entries 一致；设备锁由 `linux-gpt-apply.sh` 持有。
当前 `userdata` 是 449.75 GiB 的新 ext4，缩回 256.7 GiB 会截掉 ext4 尾部；因 Android 数据已被 `-w` 清空且 a 槽 `unbootable=yes`，可接受；今后要起 Android 需在新尺寸上重建 userdata。

### S2 还原 LUN0 GPT（先备表后主表，读回对账）

```sh
device/scripts/linux-gpt-apply.sh --lun 0 --restore backup/android-restore-20261218/gpt \
  --enter-edl --apply
```

- 判据：读回主/备两表与 `backup/android-restore-20261218/gpt/gpt0-*.bin` 逐字节一致 + 设备端 `qdl sha256` 一致；`partlabel` 重新出现 `linux17`/`pstoreblk`，`userdata` 回到 256.7 GiB。
- LUN4 不要盲写回滚：先用 `backup/android-restore-20261218/gpt/gpt4-*` 与设备现表对账，再用 `device/scripts/slot-attr.py` 确认 `active=b` / `mark-successful b`；boot_b 等内容按 S4 重写。

### S3 rootfs（二选一）

**A. 最快救急：复用 minbase ext4 → EDL 写盘 → 设备侧补包**

```sh
timeout -k 10 1800 ~/edl/qdl/build/qdl write 0/73277435 \
  out/min-restore-20261119/rootfs-minbase-gadget-20261119.ext4.img
timeout -k 10 1800 ~/edl/qdl/build/qdl sha256 0/73277435+12582912
```

- `12582912` 扇区 = 6 GiB；设备端 sha 必须 = `abf96ec4…`（写前主机 O_DIRECT 值已复核）。
- 起机后 `resize2fs` 把 6 GiB 扩到 193 GiB；ulimit/设备锁/超时按 `RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md` S3–S9。
- **注意**：此件是 11-19 的 Debian 13 trixie minbase（165 包），不是当前标准基线（forky/sid 0.59 桌面）；只能当中间态，后续需按当前基线收敛。

**B. 更干净：主机侧重建当前基线 rootfs**

- 入口 `rootfs/debian/build-rootfs.sh`（默认 `SUITE=sid`，最小档口径见 `device/scripts/rootfs-minbase-build.sh`），先确认 `rootfs/debian/stage.sh` / 模块树 / apt 源前置；主机磁盘可用 67 GiB 足够（rootfs 目标 ~15–20 GiB）。
- 输出 ext4 或 tar；ext4 走 EDL `qdl write 0/73277435`，tar 需主机侧做成 ext4 再写。好处：模块树/固件/包与 vk212 + 当前桌面基线同源，避免旧 minbase 的 UTS/包代差。

### S4 写 boot_b（vk212）

fastboot 侧先签名再写（`device/scripts/flash-b.sh` 是从 Linux 内 ssh 写盘，当前不可用）：

```sh
device/scripts/sign-boot-b.sh out/kernel-r102/boot-elden-adsp-heap-nomap.img
timeout -k 5 60 fastboot -s $SN flash vbmeta_b backup/vbmeta_b-20261110.img
timeout -k 5 60 fastboot -s $SN flash dtbo_b   out/dtbo-dummy.img
timeout -k 5 60 fastboot -s $SN flash boot_b   bootslot-b/boot_b.img
timeout -k 5 60 fastboot -s $SN --set-active=b
# 按 slot-attr.py 置 slot-successful:b=yes / retry 复位
```

判据：`bootslot-b/boot_b.img` 的签名件 sha 与写后 `qdl sha256 4/<boot_b lba>+<n>` 一致；`out/boot-elden-vk212.img` 保持未签原件身份 `1718a8fe…`。

### S5 整套模块部署

- 把 `out/kernel-r102/modstage/lib/modules/<UTS>` 或 `modules-full-<UTS>.tar.gz` 放进 rootfs `/lib/modules/<UTS>`（整套，含 depmod 产物）；禁止用 minbase 镜像里旧的模块树。
- 判据：`uname -r` == 目录名；`vermagic` 全树一致；`modprobe` 不报 version magic。

### S6 收敛到标准 Linux（先网络，再基线，再桌面）

1. 主机侧 `sudo scripts/ncm-host-up.sh` + NAT/DNS；设备侧确认 `usb0-host-route` 自愈路由。
2. `device/scripts/mobian-daily-baseline.sh`：P0/P1 日用包 + sudo/NOPASSWD、locale、CJK 字体、输入法、zram 等配置。
3. `phosh/scripts/deploy-desktop-shell.sh`：装并启用 `udev phosh phoc greetd seatd gnome-session-bin phosh-osk-stevia libglib2.0-bin gnome-settings-daemon upower dbus-x11 xwayland`，落 greetd/phoc/phosh 会话与返回关窗链。
4. GPU：Mesa 26.1.6 / 自编 Adreno 830 件（`waydroid/scripts/mesa-deploy.sh` / `scripts/install-mesa-a830.sh`）；否则 trixie Mesa 25.0.7 不认 830。
5. 项目 overlay/自编件：`packaging/elden-userland`（phosh-mobile-settings、stevia、camera/audio/haptic/sensor 等）；自编件替换发行版同名包必须 `dpkg-divert` + `apt-mark hold`（`scripts/phoc-install.sh`，PITFALLS #654）。
6. 非包状态：`xuqianhui1001` 的 `authorized_keys` + sudo 免密（`deploy-desktop-shell.sh` §3b）、NetworkManager 连接档（凭据由人输）、dconf/输入法配置；RTC 归零用 `fake-hwclock` + 时间基线。

### S7 验收

- `phosh/scripts/deploy-desktop-shell.sh --check` → MISS=0
- `device/scripts/mobian-daily-baseline.sh --check` → MISS=0
- `device/scripts/zero-to-desktop-check.sh`（S5–S12 一条命令）
- `device/scripts/device-regression.sh --quick` → 目标 **8P/0F/2S**
- `scripts/doctor/43-desktop-baseline.py` → FAIL=0；`scripts/check-doctor.sh` → FAIL=0

## 3. 最小化路径的坑（按代价排序，全部来自既有事故）

1. **缺 `udev` / `systemd-udevd` 未启**：模块零自动加载 → 无 `/dev/dri`、无 fastrpc/ath12k/音频，现象只有背光；判据是 `systemd-udevd active` + `card0/fb0` + DPU 聚合 `bound`（PITFALLS #681）。
2. **缺 `/init`/`usb-gadget`/`udhcpd.conf`**：只有背光且 USB 不枚举（#680）。复用 minbase 镜像前先确认三件都在。
3. **缺 `sm.puri.OSK0`/`phosh-osk-stevia` 或 Mesa 不认 Adreno 830**：黑底转圈 / phoc 起不来（#682/#683）。
4. **6 GiB 根未 `resize2fs`**；minbase 的 fstab/cmdline 用 `LABEL=linux`，不是 `linux17`。
5. **旧模块树/不完整模块包**：UTS 不匹配则 `modprobe` 静默失效；ramdisk 必须是全量（PITFALLS #780）。
6. **非包状态丢失**：只给 root 装公钥 ⇒ `ssh elden` 被拒（#689）；WiFi 凭据、dconf 不属包。
7. **RTC 1970 / TLS 失败**：需 `fake-hwclock` + NTP 基线。
8. **页缓存单比特翻转旧案**：写盘前用 O_DIRECT sha 判据（#513）；本报告已复核 minbase 镜像 O_DIRECT 值。
9. **apt 会冲掉自编件**：自编 phoc/stevia/mesa 必须 divert+hold，且 apt 只装不升级。

## 4. 安全闸与未做事项

- 任何写盘前先读当前 GPT 并留回退基线（`linux-gpt-apply.sh` 内置）；qdl 单会话一事、写后设备端 sha 复核，不信退出码（PITFALLS #669/#675）。
- 本次仅只读检查主机资产与设备通道（fastboot/ssh/adb），**未执行 EDL/fastboot 写操作**；设备保持 fastboot。
- 未验证项：minbase 起机后的实际模块加载/桌面会话、LUN4 当前槽属性（需进 EDL 读表后确认）、主机侧重建路线所需的 stage/apt 源是否现成。
