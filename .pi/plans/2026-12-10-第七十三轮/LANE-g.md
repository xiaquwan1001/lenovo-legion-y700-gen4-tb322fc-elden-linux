# LANE-g — Mobian 投递形态改造（quilt + fragment 脚手架）— 2026-12-10

状态：**完成**（第七十三轮；本 lane 全程未 push / 未 commit salsa / 未发 MR / 未写设备）。

## 产物

- `patches/distro/mobian-sm8750-7.3-20261210/debian/`：quilt + fragment 脚手架
  （范本 = salsa `wip/tiol/7.3-milos`；`Source: linux-7.3-sm8750`、`KVER=7.3`、
  `KVENDOR=sm8750`、changelog `linux-7.3-sm8750 (7.3.8-1) unstable`、
  `gbp.conf` = `mobian-sm8750-7.3` / `mobian/sm8750-%(version)s`、
  `watch` mangle `+sm8750`、`README.sm8750-linux`、
  `config/{debian,debian.arm64,mobian}.config` 逐字节取范本 + `config/sm8750.config` 660 行）。
- `debian/patches/sm8750/0001..0011-*.patch` + `series`（11 枚 / 162 文件 / +15858/−655，
  来源 = `salsa-v7.3.8..wip/mobian-sm8750-7.3` 的非 debian 部分，按子系统分组）。
- 报告：`reports/mobian-7.3-quilt-pack-r73-20261210.md`（分组表 + 读数 + 下一手）。

## 树级等价（硬判据）

- 干净 `salsa-v7.3.8` 树按序 `git apply` 11 枚后 `git write-tree` =
  `77decb3f194c3f47cab9ea86eaaa3a25be3080fc`；
  `wip/mobian-sm8750-7.3^{tree}` = `b18ebb72749ada01c9280c05740c44f39e32e3b4`；
  两者 `:(exclude)debian` diff = **0 文件**（唯一差异 = wip 树内 21 个 debian/ 打包文件，
  即本轮搬出树内的部分）。
- 叠上新脚手架 debian/ 后 write-tree = `879ebde1817a0443a984cf301fbc058f8972ea39`，
  与 wip 树非 debian 路径仍 **0 差异**。
- 坑：上游 `.gitignore:91` 忽略 `/debian/`，验证时 `git add -A` 要 `-f`。

## 遗留（记入下一轮）

1. `arch/arm64/configs/*`（13 文件）仍在 patch 0003 里（判据是不丢改动）；提 MR 前按
   fragment 化口径裁掉或与维护者确认。
2. `config/sm8750.config` 660 行未在 7.3.8 上跑过 olddefconfig 终检（本轮只做树级/语法面）。
3. 下一手 = §4 报告：切 `mobian-sm8750-7.3`（upstream 导入）+ `wip/tiol/7.3-sm8750` +
   draft MR，投递前走 §7 逐次批准。
