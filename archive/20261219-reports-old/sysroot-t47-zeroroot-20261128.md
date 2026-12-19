# T47：交叉编 sysroot 三步机械化（清单 / 零 root / 闭包+lock）—— 已落地并端到端验证

**日期**：2026-11-28 23:0x–23:2x · **执行**：父代理（串行，无子代理）· **主机**：Ubuntu 26.04（uid 1000，**全程无 sudo**）
**依据**：`archive/20261219-reports-old/build-env-cross-vs-podman-20261128.md` §4 的三步（那份报告只给了方案与估时，本轮把它做完并实测）。
**结论**：三步全部落地；**新增依赖 = 改一行清单 + 一条命令（2 min，免 root）**，且版本自动落 lock；用这套 sysroot **从零编出 phoc 并与在机件 NEEDED 逐项一致**。

## 0. 一页结论

| # | 目标 | 结果 |
|---|---|---|
| 1 | 依赖清单唯一化 | ✅ `rootfs/sysroot-trixie.pkgs`（**72 项**，按 `#@group base/glib/phoc/phosh/droidloom` 分组 + 注释），合并了原三处散落的包表（`build-sysroot.sh` 内嵌表 / `sysroot-add-droidloom-deps.sh` / `build-phoc-cross.sh` 头注 + phosh 那 20 个 `-dev`） |
| 2 | 去 root | ✅ 新脚本 `scripts/sysroot-add.sh`（走 `apt-get -o Dir=<sysroot>/.apt`，与 `rootfs/build-sysroot.sh` 同一机制）；**普通用户跑通**，两个旧脚本（chroot 版）已加「首选新脚本」头注但保留（排查 arm64 发行版包状态时仍有用） |
| 3 | 闭包自动解析 + lock | ✅ 闭包 = `apt-get install -s --no-install-recommends` 的 `^Inst`（清单 72 项 ⇒ **662 个包**，不必再手写）；`rootfs/sysroot-trixie.lock` **600 条** `pkg=version`，`--check` 双向核对（lock→debs、debs→lock） |
| 4 | 端到端验证 | ✅ 用该 sysroot（`/tmp/sysroot-t47`）**全新 build dir** 交叉编 phoc 0.46+edge-swipe：`NEEDED` 与在机 chroot 版**逐项相同**、max `GLIBC_2.38`（设备 2.41）、产物 672 456 B |

## 1. 用法（现在起就按这个）

```sh
bash scripts/sysroot-add.sh                      # 装/补齐清单全量（幂等；冷启实测 2m11s / 662 包）
bash scripts/sysroot-add.sh --add libfoo-dev     # 临时补一个包（不写清单；只下载+解包+刷 lock）
bash scripts/sysroot-add.sh --check              # 只读：14 个关键 .pc 版本 + lock 一致性 + 清单覆盖
bash scripts/sysroot-add.sh --lock-only          # 只刷 rootfs/sysroot-trixie.lock
SYSROOT=/tmp/sr-probe bash scripts/sysroot-add.sh --add libwlroots-0.18-dev   # 任意路径建新 sysroot（9 s）
```

加一个新依赖的完整动作 = 在 `rootfs/sysroot-trixie.pkgs` 里加一行 → 跑一次脚本（**不需要 sudo、不需要 chroot、不需要 podman**）。

## 2. 自检判据（脚本内建，FAIL 即 rc≠0）

```
== 关键 .pc（-dev 包是否真的解进来了）
  [ok] glib-2.0 2.84.4   [ok] gio-2.0 2.84.4      [ok] json-glib-1.0 1.10.6
  [ok] wayland-client 1.23.1  [ok] wlroots-0.18 0.18.2  [ok] libinput 1.28.1
  [ok] xkbcommon 1.7.0    [ok] gbm 25.0.7-2+deb13u1   [ok] gtk+-3.0 3.24.49
  [ok] libhandy-1 1.8.3   [ok] gmobile 0.3.1      [ok] libpipewire-0.3 1.4.2
  [ok] dconf 0.40.0       [ok] qrcodegen 1.8.0
== lock 一致性
  [ok] lock ↔ debs 一致
== 清单覆盖
  未解入的清单项：0
```

## 3. 本轮踩到并修掉的两个真问题（都在脚本里堵住了）

1. **清单里有一个不存在的包名** ⇒ `apt-get install -s` 只吐一行 `E: 无法定位软件包 libdisplay-info3`，闭包为空，脚本原来只报「闭包为空（清单包名写错？）」——绕了 20 分钟。
   现在 `closure()` **捕获 rc 并把第一条 `E:` 打出来直接判死**；同时把 trixie 里正确的包名改为 `libdisplay-info2`（`-dev` 包里带的是 2）。
2. **`scripts/build-phoc-cross.sh` 的 cross 文件 `sys_root` 写死成仓库路径** ⇒ 用别的 SYSROOT 建 sysroot 时，meson 会把 `wayland-protocols.pc` 的
   `pkgdatadir`（已由 `pc_sysrootdir` 前缀过一次）**再前缀一次** ⇒ `File /tmp/sysroot-t47/tmp/sysroot-t47/usr/share/wayland-protocols/... does not exist`。
   现在脚本检测 `SYSROOT` 与 cross 文件里的 `sys_root` 不一致时**自动生成匹配的临时 cross 文件**（`/tmp/cross-phoc-XXXX.ini`），并同步 `pkg_config_libdir`。
   注：用仓库默认 sysroot（相对/绝对路径与 cross 文件一致）时行为不变，所以历史上没暴露。

## 4. 残留与后续

- 仓库默认 sysroot `out/sysroot-trixie-arm64`（912 MB，**根属主**，历史 chroot rsync 产物）**没有动**：想让它也走新路径，需要用户执行一次
  `sudo chown -R xuqianhui:xuqianhui out/sysroot-trixie-arm64`（或 `rm -rf` 后 `bash scripts/sysroot-add.sh` 重建，冷启 2m11s）。
  本轮验证用的是 `/tmp/sysroot-t47`（易失；证明流程可用即可）。
- `--check` 的「清单覆盖」走 `/usr/share/doc/<pkg>` 存在性，属**粗判**（`-dev` 包可能被 meta 替代）；包名写错由 §3 第 1 条的 `E:` 拦住，二者互补。
- 未接门禁：`check-doctor` 还没有「lock 与 sysroot 一致」这一门（需要固定 SYSROOT 路径才有意义）；等 §4 第一条归位后再接。

## 5. 复现（最小，全程无 sudo）

```sh
cd ~/y700-elden
time SYSROOT=/tmp/sysroot-t47 bash scripts/sysroot-add.sh          # 2m11s / 662 包 / lock 600 条
SYSROOT=/tmp/sysroot-t47 bash scripts/sysroot-add.sh --check        # 全 ok
SYSROOT=/tmp/sysroot-t47 OUT=/tmp/phoc-t47 bash scripts/build-phoc-cross.sh build/phoc046-edge-swipe bc-t47
# ⇒ NEEDED 与 out/phoc-046-edge-swipe-arm64-20261128/phoc 逐项一致；sha256 62f11abc…59b11（build-id 不同属正常）
```
