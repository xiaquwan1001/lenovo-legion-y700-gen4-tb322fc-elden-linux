# #950 主机 chroot/qemu 全量装 151 包违反「先起最小系统、平板原生装」；且 build-rootfs overlay 在 usr-merge `/lib` 上 rsync 失败留下根属主半成品

- **场景**：2026-12-19 用户指出主机 qemu 装 151 包不理想，应「先进入系统，然后直接在平板装」。当时的后台 `rootfs/debian/build-rootfs.sh --from=0`（`SUITE=sid`、apt-list 151 包）已在运行，且未及时停。
- **结果（实测日志）**：apt 装完 151 包（chroot 3.0 G）后，step 4 `rsync -aHAX --numeric-ids --chown=root:root --keep-dirlinks out/stage-debian/ → /opt/elden/mobian-rootfs-20261219/` 报
  `rsync: [generator] failed to set permissions on "/opt/elden/mobian-rootfs-20261219/lib": Too many levels of symbolic links (40)`，随后 `FATAL rsync overlay 失败`；进程退出，留下 root 属主半成品目录 `/opt/elden/mobian-rootfs-20261219`（3.0 G，待 `sudo rm -rf` 清）。目标根 `/lib -> usr/lib` 是 usr-merge 符号链接，overlay 的 `lib/` 是真目录，现有 `--keep-dirlinks` + `--chown` 组合在此形态上失败（根因未定位，先按不可用记录）。
- **错在哪**：① 方案未对齐就启动数十分钟长任务；② 用户否决后没有立即停；③ 复用/留下半成品根（与 #948 同类：把「能跑起来」当「可复现基线」）。
- **修法/防复发**：统一路线 = 主机只生成当前基线的**最小根**（小包集，不装 151 包），随后平板原生 `apt` 装 phosh/mobian/fork 覆盖；`build-rootfs.sh` 的 overlay rsync 在 usr-merge 根上先修/自测（`/lib` 是 symlink 时改用逐目录同步或先解引用检查）后再用于生成根；长任务启动前先确认方案与停止开关；失败产物要么可重入续跑要么立刻清理，不留在 /opt 当基线。
