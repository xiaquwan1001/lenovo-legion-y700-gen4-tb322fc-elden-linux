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
- `scripts/`：发行版构建/校验脚本（设备控制/刷写脚本仍在 `device/scripts/`）。
- `mobian/`：Mobian 下游打包与上游协作备料 —— `mobian-sm8750-7.3-20261210/`（7.3 内核 debian
  脚手架 + 11 枚 quilt）、`mobian-sm8750-7.2-retired-20261212/`（7.2 退役快照）、
  `mobian-20261121/` `mobian-20261123/` `mobian-20261124/`（droid-juicer / mobian-recipes 备料）、
  `mobian-20261129-lts/`、`mobian-ci-20261203/`（salsa fork CI/打包面小修与 issue 草稿）、
  `droid-juicer-elden-20261203/`（`!46` 合流定稿）。
- 历史文档/归档里出现旧路径 `device/rootfs/` `device/initramfs/` `device/packaging/` 均为 2026-12-25
  前写法，等价于本目录下同名路径；`kernel/build/patches/distro/mobian-*`、
  `kernel/*/patches/(distro|local)/mobian-*`、`device/patches/droid-juicer-elden-20261203/` 旧路径
  等价于 `distro/mobian/` 下同名目录。
