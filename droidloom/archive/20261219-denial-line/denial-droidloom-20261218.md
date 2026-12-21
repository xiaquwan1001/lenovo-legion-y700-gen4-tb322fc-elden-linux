# Denial Mobile 补装 droidloom 67（Debian trixie 根，2026-12-18）

> 设备：TB322FC/elden，`root@192.168.7.1`，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（vk212），
> 根 = Denial Mobile（Debian 13 trixie aarch64，380 GiB，denial 0.7.4）。设备动作全程 `scripts/device-lock.sh`。
> 原始日志：`out/denial-droidloom-20261218/`；安装脚本：`scripts/denial-droidloom-{stage,install,evidence}.sh`。

## 0. 结论（数字）

| 项 | 读数 |
|---|---|
| 安装结果 | **PASS**：`release=67`、`/usr/bin/droidloom*` = 9 件（0 个 0 字节）、3 宿主件 sha 与 `out/droidloom-67/runtime-bins/SHA256SUMS` 逐字节一致 |
| 判据 | 9/9 PASS（`out/denial-droidloom-20261218/07-check.txt`：`判据汇总：FAIL=0 SKIP=0 ⇒ rc=0 PASS`） |
| Android cell | `droidloomctl status` → `cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；`adb devices` = `10.177.0.2:5555 device` |
| 应用启动 | `com.android.settings` 启动成功，截图 `out/denial-droidloom-20261218/settings-window.png`（318,417 B） |
| 服务 | system `droidloomd.service` active；user `droidloom.service` active（greetd/Vulkan 测试重启后仍自动恢复 active） |
| failed | system `systemctl --failed` = 0；user 仅既有 `xdg-document-portal.service` 1 条（非 droidloom） |
| 备份/回退 | 设备备份 `/root/droidloom-backup-d67-20261218-144042`；物料在 `/root/droidloom-d67/`（base-49/runtime-67/image-67） |

## 1. 物料（主机侧，sha256）

- `out/droidloom-67/dl/droidloom-image-0.1.0-67-aarch64.pkg.tar.zst` `f46a4769…8a8b`
- `out/droidloom-67/dl/droidloom-runtime-0.1.0-67-aarch64.pkg.tar.zst` `92ffbc8b…9559`
- `~/下载/droidloom-base-0.1.0-49-aarch64.pkg.tar.zst` `40712a6e…9473`（aarch64 base 仍停 49，by design）
- 3 宿主件（带本地 0002/0003 补丁）`out/droidloom-67/runtime-bins/`：`droidloomd 0838a0f3…`、`droidloom-wayland 95bc2bc5…`、`droidloom-supervisor 04da4fb7…`
- cell 配方：`out/droidloom-67/cell-spec-arm64.json` `2d0c634a…`；overlay/override 脚本 `scripts/droidloom-cell-override.sh`

## 2. 做法

1. **前置**：aarch64/`renderD128`（msm_dpu）/binderfs/uid 1001 在；`apt-get install nftables pkexec`（`uidmap`/`android-tools-adb` 已在）；`/etc` 0755 + `/etc/subuid`、`/etc/subgid` 追加 `xuqianhui1001:300000:100000` 段。
2. **解包安装**（`scripts/denial-droidloom-install.sh`）：把 base-49 + runtime-67 + image-67 的 pkg.tar.zst 解到根（`/usr/lib/droidloom`、`/usr/share/droidloom`、`/var/lib/droidloom` 等）；再用 3 宿主件覆盖 `/usr/bin/{droidloomd,droidloom-wayland,droidloom-supervisor}`（逐件 sha 复核）；`/usr/lib/droidloom/current -> runtime`。
3. **配置**：`/etc/droidloom/cell.json`（由 `cell-spec-arm64.json` + `cell-override` 生成并 `--diff-recipe` PASS）；安装官方 helper/units（`droidloomd.service`、user `droidloom.service`、`droidloom-cell@autostart` 等）。
4. **起服务**：`droidloomd` + user `droidloom.service`；等 `droidloomctl status` 就绪（首次约 15 s）。
5. **验收**：9 项判据（status / adb boot_completed / adb device / failed units / package.json release / 9 件 droidloom 二进制 / 3 宿主件 sha / cell.json 合法 / diff-recipe）→ 9/9；`droidloomctl launch com.android.settings` 出窗截图。

## 3. 备注 / 残余

- `app-droidloom-cell@autostart.service` 曾 failed（`Unit droidloom.service not found` 的旧日志，22:36 之前；之后已出现并 active）；当前 system failed=0。
- GPU：`render_node=/dev/dri/renderD128`、`graphics_backend=drm`；在 **Vulkan 修复后**（见 `archive/20261219-denial-line/denial-vulkan-fix-20261218.md`）Denial 走 Vulkan/Impeller，droidloom 在 greetd 重启后仍 active。
- 未测：真实 APK 安装/联网/GMS（G2 其它面）；未跑全量 device-regression。
- 回退：`systemctl --user -M xuqianhui1001@ stop droidloom`、`systemctl stop droidloomd`；删 `/usr/lib/droidloom /usr/share/droidloom /var/lib/droidloom /etc/droidloom /usr/bin/droidloom*`，恢复 `/root/droidloom-backup-d67-20261218-144042`（如有旧件）。
