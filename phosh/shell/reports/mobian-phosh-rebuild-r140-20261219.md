# 完整 mobian+phosh 回归：r140 前置与根重建启动（2026-12-19）

> ⚠ **后续更正（2026-12-19 晚）**：本报告 §3 的主机全量重建命令与「写盘走 EDL」已作废；实际发生的事故（旧 minbase 镜像 / EDL / 主机 qemu 全量装）与正确恢复步骤见 `reports/incident-20261219-mobian-rootfs-mistake.md`，踩坑编号 PITFALLS **#948/#949/#950**。

> 轮次：r140（用户指令：① 把 Denial Mobile 线的进度记录；② 继续走完整 mobian+phosh）。
> 前序：`archive/20261219-denial-line/denial-mobile-line-progress-20261219.md`（Denial 线收束记录）、`reports/phosh-mobian-return-prep-20261219.md`（回切备料 §2.3/§3.3 步骤 1–12）。
> 约束：零外发；设备动作仅只读（SSH 备份采集）；**零设备写盘**（覆盖写 `denial` 须等 ① 根镜像就绪 ② L1 收口 + 用户授权）。

## 0. 结论（数字先行）

- **Denial Mobile 线进度已记录并入库**：`archive/20261219-denial-line/denial-mobile-line-progress-20261219.md` + `INDEX.md` §0 + `TASKS/README.md` 指针，commit **`3cb03658b8`**。
- **设备只读备份完成（按用户「再生方便的不用备份到 pc」口径收窄）**：
  `out/denial-rootfs/backup-20261219/denial-device-state-20261219.tar.zst` **59,566,902 B**、sha256 `cc8d0d530558c85e8f77fb92f931c63d34fe1fe351b48dea248dac53c8a48578`；
  内容 = 非再生状态面（`/etc/denial`、`/usr/local`、`/opt`、`/var/lib/hrpcd-root*`、`/etc/droidloom`、`/etc/apt/{preferences.d,sources.list*}`、`/etc/greetd`、`/etc/systemd/system`、`~/.config`、`~/.local/share/fcitx5`），**1480 条**；跳过可再生的 `/home`（11 G，Steam/Droidloom 物料）与 `/root`（4 G，droidloom 备份等）。
  逐字节核验（设备端 sha ↔ 归档解出 sha）：`/etc/denial/session.conf` `ceb1a7af…` MATCH、`/etc/denial/outputs.conf` `7b7e463f…` MATCH、`/usr/local/sbin/usb-gadget` `c95ff928…` MATCH；另存 `dpkg-selections.txt`（991 行）与 `key-sha-device.txt`。
- **在役件 manifest 落盘（P3）**：`versions/phosh-inservice-manifest-20261219.tsv`（5 件 fork 件 + mesa + vk212 内核/模块/回滚件 + 备份，全部本轮重算 sha256；并记现设备实测 = trixie 原件 phoc 0.46.0-1 / phosh 0.46.0-3+deb13u1，非 fork 件）。
- **根重建配方修好并 dry-run 通过（P1）**：`rootfs/debian/build-rootfs.sh` 桌面档 fstab 门禁去掉 `linux17` 硬编码、改为跟随 `$ROOTSPEC`；`ROOTSPEC=LABEL=linux ROOTDIR=/opt/elden/mobian-rootfs-20261219 OUT=…/out/debian-mobian-20261219 bash rootfs/debian/build-rootfs.sh --dry-run` **rc=0**（apt-list 151 包、stage 141 M、模块树 vk212 UTS、磁盘 233 GiB 可用）。
- **待用户一步（本 hub 会话无 sudo 交付面）**：`sudo_exec` 工具报「requires an interactive session」；`sudo -n -l` 的 NOPASSWD 只覆盖 `elden-chroot-build`/`ncm-host-up.sh`/`mount,umount,losetup`，不含 debootstrap/chroot。真跑重建根需用户在主终端执行 §3 一条命令（后台 detached，日志 `/tmp/mobian-rootfs-build-20261219.log`）。
- **回滚点核对**：`boot_b` 回滚件 `out/denial-step2-20261219/boot_b-rollback-vk212.img` 在位（sha `d7265948…`）；canonical LUN0 GPT `out/gpt-denial-20261218/gpt0-limbus64_{main,backup}0.bin`（sha `3c158ad6…`/`dfe2768d…`）与 12-18 写后读回 `backup/HA2EXB0E-16+512/edl-apply-readback-20261218-204510/gpt0-*.bin` 逐个一致。
  ⚠ 记录不符：`archive/20261219-denial-line/denial-layout-20261218.md` 所称回退目录 `…/edl-apply-readback-20261218-204510/rollback/` **不存在**；同目录实际只有 `pre-write-primary.bin`（sha `1f694b43…` 11 项旧表）与 `pre-write-backup.bin`（sha `1c18d4b1…`），18 分区改前表在 `backup/android-restore-20261218/gpt/gpt0-{primary,backup}.bin`。写盘前回退资产应引这两组，不引不存在的 `rollback/`。

## 1. Denial Mobile 线进度记录（本轮第①件）

- 新增总账 `archive/20261219-denial-line/denial-mobile-line-progress-20261219.md`：§0 现态快照（设备在机：SSH 可通、`uname -r` vk212、Debian 13.8、根 22 G/380 G、`systemctl --failed`=1 `kdump-load.service`）、§1 G-D1–G-D4 阶段表、§2 能力实测（会话/IME/传感器/droidloom 67/x86-Steam/Vulkan 根治）、§3 Step2 r135–r138 取证链与下一刀、§4 资产 sha、§5 收束决策、§6 交接 phosh+mobian。
- SSOT 同步：`INDEX.md` §0 新条（17:3x）+ `TASKS/README.md` 指针；`reports/README.md` 重生（1719 篇）；commit `3cb03658b8`。
- ⚠ 顺带记：Denial 收束后 `kdump-load.service` 又为 failed（12-18 夜曾 =0；r139 也是 failed）——重开 Denial 线或回 Denial 根时需重跑 `scripts/kdump-load.sh --deploy`（boot cmdline 需 `crashkernel=`）。

## 2. phosh+mobian 前置（离线，已做）

### 2.1 设备只读备份（P4 第一部分）

```sh
# 采集面（tar 到 host，zstd -3 -T0）
etc/denial usr/local opt var/lib/hrpcd-root var/lib/hrpcd-root.bak-20261218 \
  etc/droidloom etc/apt/preferences.d etc/apt/sources.list etc/apt/sources.list.d \
  etc/greetd etc/systemd/system home/xuqianhui1001/.config home/xuqianhui1001/.local/share/fcitx5
# 产物 out/denial-rootfs/backup-20261219/：denial-device-state-20261219.tar.zst(.sha256) + dpkg-selections.txt + key-sha-device.txt
```
- 用户口径「再生方便的就不用备份到 pc」⇒ 不含 `/home` 11 G（Steam runtime / Droidloom 物料可再从官方源/`out/droidloom-67` 重装）与 `/root` 4 G（droidloom 安装备份），但保留 `~/.config`（51 M）与 `~/.local/share/fcitx5`（6.4 M）这两处非再生用户配置。
- 回滚：解归档回设备前先用 `key-sha-device.txt` 对 3 个关键 sha；备份不动设备。

### 2.2 在役件 manifest（P3）

`versions/phosh-inservice-manifest-20261219.tsv`（列：role / artifact / bytes / sha256 / install_target / note）：
- phosh elden8 deb 两枚：`486811da…`（6,591,514 B）/ `22106467…`（184,134 B）；二进制 `/usr/libexec/phosh` = `daba3194…`；
- phoc r119：`cc4052b7…`（843,464 B）；stevia D5：`8b13616a…`（2,304,944 B）；pms T138：`861ec12a…`（4,262,904 B）；
- mesa 26.1.6：`libgallium-26.1.6.so` `e9d629bb…`、`libvulkan_freedreno.so` `a723c69b…`（phosh 期原 26.1.6 件）与 Denial 线 lazyfix 覆盖件 `a468fe12…`（16,508,656 B，`out/denial-vulkan-fix-20261218/`；两种口径都在表内注明）；
- vk212：`boot-elden-adsp-heap-nomap.img` `1718a8fe…`（86,257,664 B）、签名回滚件 `d7265948…`（100,663,296 B）、模块包 `a68fed40…`（20,877,015 B）。
- 现设备实测（17:3x 只读 SSH）：`phoc 0.46.0-1` / `phosh 0.46.0-3+deb13u1`；`/usr/bin/phoc` (`e3ffcfcd…`)、`/usr/libexec/phosh` (`e3b1008f…`) 都是 trixie 原件 ⇒ 新 phosh 根重建后必须按 manifest 覆盖这 5 件并走 `dpkg-divert` + `apt-mark hold`（PITFALLS #654）+ `versions/local-bins.tsv` 登记。

### 2.3 根重建配方（P1）

- 改 `rootfs/debian/build-rootfs.sh` 两处：
  1. 桌面档 fstab 门禁：`LABEL=linux17` 硬编码 → `grep -qF "$ROOTSPEC"` 且活行不得出现 `LABEL=linux17|linux18`；
  2. dry-run 门禁文案 `fstab=linux17` → `fstab=$ROOTSPEC`（ROOTSPEC 注释补「denial 新布局必须显式 LABEL=linux」）。
- 判据：`bash -n` 通过；`ROOTSPEC=LABEL=linux … --dry-run` rc=0，计划显示 `fstab（LABEL=linux / ext4）`、`tar -I 'zstd -3 -T0' → out/debian-mobian-20261219/elden-rootfs-<日期>.tar.zst`。
- 前置实查：`rootfs/debian/apt-list.txt` 151 包（已含 daily-baseline P0/P1 全部 51 个；`sudo/fcitx5/xwayland` 等无缺）；`out/stage-debian` 141 M 含固件/模块树 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`/用户态/单元；`etc/apt` sid 索引现查 `phosh`/`phoc`/`phosh-mobile-settings` 候选 = `0.59~rc1-1`（重建后版本高于旧 `/opt/elden/mobian-rootfs` 的 0.58.0-1；fork 件 `0.59.0-1+b1+elden8` dpkg 版本高于 `0.59~rc1-1`，可直接 dpkg -i 覆盖）。

## 3. ⚠【历史·勿执行】主机侧重建 phosh+mobian 根（已作废，见文首更正）

> **此节所有命令已作废（2026-12-19 事故 #948/#949/#950）**：不要按这里复制执行；正确恢复步骤只看 `reports/incident-20261219-mobian-rootfs-mistake.md` §3。

本会话为 pi-hub 会话，`sudo_exec` 拒绝（非交互会话）；请在有终端的主机 shell 执行：

```sh
sudo env ROOTSPEC=LABEL=linux \
  ROOTDIR=/opt/elden/mobian-rootfs-20261219 \
  OUT=/home/xuqianhui/y700-elden/out/debian-mobian-20261219 \
  STAGE=/home/xuqianhui/y700-elden/out/stage-debian \
  LOG=/tmp/mobian-rootfs-build-20261219.log \
  bash /home/xuqianhui/y700-elden/rootfs/debian/build-rootfs.sh --background
# 追进度：tail -f /tmp/mobian-rootfs-build-20261219.log
# 判活：pgrep -af 'build-rootfs.sh --from='
```

- 预期产物：`/opt/elden/mobian-rootfs-20261219`（完整根）+ `out/debian-mobian-20261219/elden-rootfs-20261219.tar.zst`；脚本第 8 步门禁 FAIL=0 才算成功。
- 失败处置：`tail -100 /tmp/mobian-rootfs-build-20261219.log` 看失败步；可重入（已存在 debootstrap/apt 步骤由 `--from=N` 续跑）；不碰 `/opt/elden/mobian-rootfs`（旧 0.58 基线保留作对照）。
- 起跑前只需确认 `/opt/elden/mobian-rootfs-20261219` 不存在（现在确认不存在，旧基线在 `/opt/elden/mobian-rootfs`）。

## 4. 之后（根镜像就绪后，未做 / 不含本轮）

1. 解 tar 检查根内包版本（`dpkg-query` phosh/phoc 应 ≥0.59~rc1）→ 按 §2.2 manifest 覆盖 5 件 fork 件（divert + hold）+ Mesa 26.1.6 + vk212 模块树；
2. 主机侧做 ext4 镜像（`mke2fs -d -L linux`，先小尺寸后设备 `resize2fs` 到 386 GiB）并 O_DIRECT sha 记录；
3. **写盘**（EDL `qdl write 0/22651904 <img>`）——**需 L1 收口 + 用户授权**；写前留 `boot_b` 回滚件 `d7265948…` 与 GPT 回退（§0 注：用 canonical GPT + pre-write 表，不用不存在的 `rollback/`）；
4. 刷 `boot_b`（vk212 签名件）+ `set-active b` + `mark-successful b`（需先修设备 `slot-attr.py` 缺 `partlun.py`）；
5. 起机收敛到桌面：网络 → `mobian-daily-baseline.sh` → `deploy-desktop-shell.sh` → Mesa/fork overlay → `zero-to-desktop-check.sh` + `check-doctor.sh` + `device-regression.sh --quick`；
6. 逐件回归 17 条未收口（`reports/phosh-mobian-return-prep-20261219.md` §1）。

## 5. 本轮改动与证据

- 新：`archive/20261219-denial-line/denial-mobile-line-progress-20261219.md`、`reports/mobian-phosh-rebuild-r140-20261219.md`、`versions/phosh-inservice-manifest-20261219.tsv`、`out/denial-rootfs/backup-20261219/{denial-device-state-20261219.tar.zst,.sha256,dpkg-selections.txt,key-sha-device.txt}`。
- 改：`rootfs/debian/build-rootfs.sh`（fstab 门禁参数化）、`INDEX.md` §0、`TASKS/README.md`、`reports/README.md`（重生）。
- 设备只读实测命令：`ssh elden-root 'uname -r; cat /etc/debian_version; df -BG /; systemctl --failed --no-legend; dpkg-query -W …'`；主机实测：`sha256sum`、`tar --zstd -xO | sha256sum` 比对、`tar -tf | grep -c .`=1480。
