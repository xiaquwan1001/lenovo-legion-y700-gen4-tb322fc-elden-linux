# Steam / Proton ARM64 路线（2026-12-18）

> 来源：PC 侧历史报告（`reports/g3-steam-20261028.md`、`reports/g3-x86-rebuild-r91-20261213.md`、`reports/g3-claim-audit-20261129.md`）
> + 平板侧 2026-12-17/18 会话实测（产物归档于 `scripts/steam/`、`evidence/tablet-20261218/`；不搬运会话原文）。

## 0. 结论（先数字）

- **官方 ARM64 原生 Steam 客户端**可起到登录界面（`SetLoginState: WaitingForCredentials - OK`、8 个 `steamwebhelper`），不依赖 box64/wine（2026-10-28 与 2026-12-17/18 两次实测）。
- 平板侧已落地：Steam ARM64 树（steamdeck_stable linuxarm64 feed，`scripts/steam/bootstrap-user.sh`）+ Steam Runtime arm64（52,524,548 B tar.xz）+ **Proton-CachyOS ARM64**（`proton-cachyos-11.0-20261205-base-8-g043733bd-arm64`，373,407,420 B tar.xz，sha512 见 `evidence/tablet-20261218/g3-steam/dl/cachy.sha512sum`）。GE-Proton11-19-aarch64 下载 TLS 失败（`aria2-ge.log`）。
- 显示栈问题（平板侧实测根因）：
  1. 在役 phoc r119 以 `-Dxwayland=disabled` 构建 ⇒ 会话内无原生 Xwayland（`phoc_desktop_setup_xwayland` 为空桩）。
  2. 嵌套 weston 把 OSK 输入法隔离（phoc 只看到 weston 表面，stevia 无法触发/送键）。
  3. 旋转后打不开 = weston 16 在 wayland-backend 焦点 enter 路径崩溃（`wl_array_copy → notify_keyboard_focus_in → libweston-16`，rc=139），不是 Steam。
- **已验证绕行架构**：phoc Wayland 上直接启 standalone Xwayland 全屏 + Steam 使用该 DISPLAY（不走 weston）；旋转 normal→90→normal 后 `steam=1`、`steamwebhelper=8`、`Xwayland=1` 全程存活；OSK 可用 `busctl --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b true` 手动弹出，`wtype` 按键可送达 Xwayland 焦点窗口。

## 1. 两条线要分开

- **G3-A：原生 ARM64 Steam 客户端**（官方 linuxarm64 feed + steamrtarm64）——目标是登录界面/商店/下载，不需要 x86 层。
- **G3-B：x86 / Windows 游戏兼容层**（box64 + wine / Proton）——选型见 `reports/g3-x86-rebuild-r91-20261213.md`：主线 **box64**（设备无 SVE/SVE2、FEX 需再拉 x86_64 rootfs、box64 0.4.5+wine 9.0 曾有窗口 PoC），FEX 仅对照。

历史 PoC 与判据审计：`reports/g3-claim-audit-20261129.md`、`archive/topics/WIN-X86-POC-2026-10-02.md`。

## 2. 推荐运行方式（平板 2026-12-18 实测）

```sh
# 1) 在 phoc Wayland 上直接起 standalone Xwayland 全屏
Xwayland :1 -fullscreen -geometry 1904x3040 -output DSI-1 -noreset -ac
# 2) Steam 指向该 DISPLAY（X11 UI；CEF 强制 x11）
DISPLAY=:1 SDL_VIDEODRIVER=x11 "$HOME/.local/share/Steam/steamrtarm64/steam" -noreactlog
# 3) 需要输入时手动弹 OSK（X11 应用不随焦点自动弹）
busctl --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b true
```

分辨率/输出名按实际设备替换（`-geometry <W>x<H> -output <connector>`）；已脚本化为
`scripts/steam/steam-xwayland-launch.sh`（输出名/分辨率默认从 `wlr-randr` 探测，可用 `--output`/`--geometry`/`--display` 或环境变量覆盖），
OSK 开关为 `scripts/steam/osk-toggle.sh on|off|toggle`。

## 3. 旧启动器（nested weston，保留作参考）

`scripts/steam/steam-arm64.sh` + `desktop/steam-arm64.desktop` + `assets/steam-arm64.svg`：
- 经 nested weston（`--backend=wayland --xwayland`）提供 X11；必须 `SDL_VIDEODRIVER=x11` 并 unset `WAYLAND_DISPLAY`/`DESKTOP_STARTUP_ID`（否则 steamwebhelper SDL_Init 断言失败）。
- 已实测能到登录界面；但**存在上述 OSK 隔离与旋转崩溃限制**，只作历史参考。`scripts/steam/run-steam-user.sh` 为命令行调试版（含 local feed）。

## 4. 下一步

1. 短期（**已脚本化，未上机验证**）：按 §2 新增 `scripts/steam/steam-xwayland-launch.sh`（standalone Xwayland 全屏 + `DISPLAY=:1 SDL_VIDEODRIVER=x11` Steam）与 `scripts/steam/osk-toggle.sh`（`busctl --user call sm.puri.OSK0 /sm/puri/OSK0 sm.puri.OSK0 SetVisible b true|false`）。
   用法：
   ```sh
   scripts/steam/steam-xwayland-launch.sh --dry-run   # 干跑：校验参数/命令/依赖，不启进程
   scripts/steam/steam-xwayland-launch.sh             # 输出名/分辨率由 wlr-randr 探测，DISPLAY 默认 :1
   scripts/steam/steam-xwayland-launch.sh --display :1 --output <connector> --geometry <W>x<H>
   scripts/steam/osk-toggle.sh on    # 弹出；off 收起；toggle 翻转
   scripts/steam/steam-xwayland-launch.sh --selftest && scripts/steam/osk-toggle.sh --selftest
   ```
   已做主机侧静态验证（`bash -n` + 两个 `--selftest` 全过）；真机图形启动仍待上机（本机无真实图形会话未真启窗口），「键盘」桌面入口尚未接入。
2. 正式修复：在补齐 `xcb-util-wm-dev` / `xcb-util-renderutil-dev` 的构建环境用 `-Dxwayland=enabled` 重建 phoc r119 补丁链（显示链改动在设备主仓 / armlinux-phosh 仓处理）。
3. 真登录 / 2FA 未执行（人工门）；Steam 登录后才是下载游戏与 Proton 组合验证。
4. 兼容层路线：先 G3-A（原生 ARM64 Steam）稳定，再按 r91 方案评估 G3-B box64/Proton。

## 5. 证据

- `evidence/tablet-20261218/steam-logs/`：`bootstrap_log.txt`、`steamui_login.txt`、`connection_log.txt`、`console_log.txt`、`launcher-gui.log`、`steamwebhelper.log`、`compat_log.txt`。
- `evidence/tablet-20261218/g3-steam/`：下载/feed 日志、feed version、Proton-CachyOS sha512。
- `scripts/steam/`：bootstrap/run/启动器脚本（已泛化掉本机用户名路径）。
- `reports/g3-steam-20261028.md`、`reports/g3-x86-rebuild-r91-20261213.md`：PC 侧历史结论与选型。
