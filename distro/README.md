# distro/ — 发行版用户态（装进设备的 Linux 发行版面）

> 2026-12-25 从 `device/` 拆出：`device/` 只放「怎么和设备打交道」（控制/取证/写读/刷写），
> 本目录放「设备上装什么」。两者边界以 `AGENTS.md` 仓库布局为准。

## 目录

- `rootfs/`：现役 Debian/Mobian 根构建面 —— `debian/`（`build-rootfs.sh`、`stage.sh`、
  `units-extra/`、`udev/`、`ime/`、`audio-share/`、`elden-firmware/` 等）、交叉编译 `.ini`、
  `sysroot-trixie.{pkgs,lock}`、`persistent-overlay/`、`tools/`。
- `initramfs/`：设备 `/init` 唯一真源 `init`、`busybox`、`busybox-applets.txt`、`usb-gadget`、
  `probe-device.sh`。
- `packaging/elden-userland/`：发行版无关用户态固化包 —— `MANIFEST.tsv` / `files/` / `extra/` /
  `services.tsv` / `out/units/`；`files/` 为装机快照，主题目录脚本为权威改动源。

## 当前边界说明

- 构建/校验脚本仍在 `device/scripts/`（`build-boot.sh`、`build-initramfs.sh`、`check-init.sh`、
  `test-init-preflight.sh`、`rootfs-minbase-build.sh`、`rootfs-image-check.py`、`sysroot-add.sh`、
  `mobian-daily-baseline.sh` 等），路径已改指 `distro/`；后续可整批收归 `distro/scripts/`。
- 历史文档/归档里出现旧路径 `device/rootfs/` `device/initramfs/` `device/packaging/` 均为 2026-12-25
  前写法，等价于本目录下同名路径。
