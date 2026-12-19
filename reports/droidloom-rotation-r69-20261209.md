# droidloom T73 旋转复测（cell release 61）+ 完整性只读读数（lane e，2026-12-09 12:5x–13:1x CST）

> 设备 = 本机平板 TB322FC/elden（`ssh root@192.168.7.1`，USB-NCM），全部命令经 `scripts/device-lock.sh` 串行（就地包裹，末尾自动释放）。
> 产物目录 `out/dl-rot-r69/`（每条读数一个原始文件）。标注：[实测] = 本机命令原始输出；[待判] = 现象已存证、机理未取证。
> 零写盘纪律：本轮**未改任何设备持久面**（window-policy 逐字节未动，sha256 前后一致，见 §5）。

## 0. 一页结论

| # | 问题 | 读数 | 结论 |
|---|---|---|---|
| 1 | cell release 61 基线下 T73 旋转是否仍坏（12-04 release 55：`configure`=0、旧 bounds 残留、合成错位） | release 61 上每次旋转让 **`xdg_toplevel.configure` ≥1 次**、`mBounds` 跟随新方向（1902×2898 ↔ 3039×1761）、两向 `grim` 截图均无拉伸/裁切/旧方向残留 | **release 61 上 T73 现象不复现**（[实测]，§3） |
| 2 | 阴性对照 | 90 → normal → 90 三步，第 3 步读数与第 1 步逐项一致（transform/Android 尺寸/mBounds/截图） | **复原成立**（[实测]） |
| 3 | 完整性现状（喂 lane d，**不做结论**） | DRM 仅 clearkey HAL、无 GMS/vending 包、verifiedbootstate=green 等 | 原始读数 §4 |

## 1. 起点读数（改前，`out/dl-rot-r69/01-start-readings.txt` + `00-*`）

| 项 | 读数 | 命令 |
|---|---|---|
| cell | `u1001 running … Android is ready` | `droidloomctl status` |
| release | `"release": 61` | `grep -o '"release": [0-9]*' /usr/share/droidloom/package.json` |
| 输出 | `DSI-1 transform=normal scale=3.0 enabled=True`（1904×3040） | `wlr-randr --json` |
| 会话 | `c1 1001 xuqianhui1001 seat0 … yes`（active） | `loginctl list-sessions` |
| 进程 | `ps -eo comm` 计数 = **540**；droidloom*/phoc/phosh 各 1 | `ps -eo comm \| wc -l` |
| window-policy | `fit_output`（12-04 残留态），sha256 `8e7d18da…d5`，属主 1001 | `sha256sum`/`ls -la`（`00-window-policy-before.txt`） |
| adb | `10.177.0.2:5555 device`（cell 内 adbd） | `adb devices`（设备侧） |

开工时屏幕 = phosh 桌面（截图 `00-screen-now.png`，1904×3042），无需解锁。

## 2. T73 旋转复测（release 61）

### 2.1 方法与干扰说明
- 开一枚窗口：`adb -s 10.177.0.2:5555 shell am start -a android.settings.SETTINGS` → freeform 窗口。
- **干扰 1**[待判]：用户自己的 phosh 原生窗口 PiliPlus（`/opt/PiliPlus/piliplus`，cell 外进程，**未杀未动**）叠在其上且带半透明 —— 竖屏首张截图 `rot-baseline-normal.png` 呈两窗内容混叠（Settings 在下、PiliPlus 在上；混叠机理未取证，不下结论）。
- 干扰 2：presenter 重启后 cell 键盘锁 + phosh `LockedHint=yes` 先后出现；分别用 `adb input swipe`（未果）→ `loginctl unlock-session c1`（成功）解锁；解锁后 presenter 重建的 toplevel 回到栈顶，PiliPlus 被完整遮挡，后续截图不再有混叠。
- 协议级证据：`systemctl --user set-environment WAYLAND_DEBUG=1` + `restart droidloom.service`（12-04 同款挂法；收尾已 unset + 重启还原，`show-environment | grep -c WAYLAND_DEBUG` = **0**）。

### 2.2 三步读数（`03-rotation-ABC.txt`、`r69-A/B/C-*`）

| 步 | wlr transform | `dumpsys window displays`（第 3 行） | Settings `mBounds`（freeform） | configure/viewport（journal） | grim |
|---|---|---|---|---|---|
| A：90（横） | `90` scale 3.0 | `init=3040x1904 … cur=3040x1904 app=3040x1904` | `Rect(0, 0 - 3039, 1761)` | （A 步在挂 debug 前后各一次，协议行见 C 步对称项） | `r69-A-90.png`：Settings 横屏全屏、无拉伸 |
| B：normal（竖） | `normal` | `init=1904x3040 … cur=1904x3040` | `Rect(0, 0 - 1902, 2898)` | `xdg_toplevel.configure`=**1**；`zxdg_output_v1.logical_size (634,1013)` → `configure (634,966)` → `set_destination(634,966)` | `r69-B-normal.png`：竖屏单列布局正常 |
| C：回 90（阴性对照） | `90` | `init=3040x1904 … cur=3040x1904` | `Rect(0, 0 - 3039, 1761)` | `configure`=**1**；`logical_size (1013,634)` → `configure (1013,587)` → `set_destination(1013,587)` | `r69-C-90again.png`：与 A 一致 |

- 原始协议行：`out/dl-rot-r69/05-wayland-raw-lines.txt`（含 `xdg_toplevel@33.configure`、`wp_viewport@35.set_destination` 全行）；计数：`04-wayland-debug-counts.txt`。
- **判据核验**：两向截图均无非等比拉伸、无裁切、无旧方向窗口残留；Android 显示尺寸与窗口 bounds 每步同步翻转；**configure 计数 > 0**（对比 12-04 release 55 的 =0，`archive/20261219-reports-old/droidloom-7479-device-20261204.md` §3.2）。
- **阴性对照/复原**：C 步与 A 步逐项一致（transform、Android 尺寸、mBounds、渲染）⇒ 现象与 transform 双向绑定、可复原。

## 3. 完整性只读读数（喂 lane d，不做结论；`06-integrity-readings.txt` / `06b-*`）

| 项 | 原始读数 |
|---|---|
| `dumpsys media.drm` | `Can't find service: media.drm`（服务不存在） |
| DRM HAL | `service list` 仅 `android.hardware.drm.IDrmFactory/clearkey`；`dumpsys drm.drmManager` 也不存在 ⇒ **无 Widevine 服务可查** |
| `pm list packages` gms/vending/gmscore | **0 命中**（总包数 139） |
| `dumpsys package com.google.android.gms` | `Unable to find package` |
| `getprop` 过滤 | `remote_provisioning.tee.rkp_only=1`、`ro.boot.verifiedbootstate=green`、`ro.build.version.security_patch=2026-06-05`、`ro.vendor.build.security_patch=`（空）、`security.perf_harden=1` |

## 4. 收尾（全部完成，`07-cleanup.txt` / `09-` `10-` `11-*`）

| 项 | 读数 |
|---|---|
| 测试 App | `am force-stop com.android.settings` rc=0（已关） |
| `WAYLAND_DEBUG` | unset + `droidloom.service` 重启，环境里 grep -c = **0**（已还原） |
| transform | 回 `normal` scale 3.0 enabled（= 开工原态） |
| window-policy | **逐字节未动**：sha256 `8e7d18da8a0092753666f8281b8361d9fb5d1a3ef4bf313139cceed9e34209d5`、214 B、属主 `xuqianhui1001`、mtime 12月4日 17:24 —— 与开工一致（本轮零写盘，无需备份还原动作） |
| 屏幕 | `08-final-state.png` = phosh 桌面（与开工 `00-screen-now.png` 同态；PiliPlus 进程未杀，被 phosh home 覆盖，用户点开即回） |
| cell | `Android is ready`；`systemctl --failed` = **0** 条 |
| `device-ctl who` | 内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`（vk200）、host=elden、Linux 在线 |
| `slot-switch.sh status` | Current slot: **_b**（Active 1 / Successful 1 / Bootable 1；_a 全 0） |
| 设备 `/tmp` | 本轮物料已清（`ls /tmp/r69-*` = 0） |
| 设备锁 | `scripts/device-lock.sh --status` = **free**（`11-lock-status.txt`） |

## 5. 边界与遗留

- 本轮**未改**：slot、dtbo/vbmeta/分区、`/etc` 持久面、window-policy、任何用户进程（PiliPlus/Steam/Limbus 均未动）。
- 两次 `droidloom.service`（presenter）重启 + 一次 `loginctl unlock-session` = 本轮全部非只读动作，均已还原/无持久效应。
- [待判] 遗留：① 竖屏首张截图的两窗混叠机理（PiliPlus 半透明 or 合成器混合）未取证；② presenter 重启会重建 toplevel 并改变 phoc 栈序（收尾已用 phosh home 手势把栈序复原到近似原态）。
- 需用户/需重启事项：**无**（本轮未触发任何「需用户许可」场景）。

## 6. 复现命令（核心三条）

```bash
scripts/device-lock.sh ssh root@192.168.7.1 'adb -s 10.177.0.2:5555 shell "dumpsys window displays | sed -n 3p"'   # Android 显示尺寸
scripts/device-lock.sh ssh root@192.168.7.1 'sudo -u xuqianhui1001 env XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 wlr-randr --json'  # transform/scale
scripts/device-lock.sh ssh root@192.168.7.1 'grep -o "\"release\": [0-9]*" /usr/share/droidloom/package.json'      # cell release
```
