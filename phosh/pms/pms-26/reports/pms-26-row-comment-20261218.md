# pms #26 — guido 2026-12-17T16:47Z 细节回复处置（2026-12-18）

## 上游输入

- `World/Phosh/phosh-mobile-settings#26` note **2969476**（guidog，`2026-12-17T16:47:20Z`）：
  > It's a detail but you would rather print the application name and comment rather than the desktop file name in the application row.
- 背景：我方 r96 回帖 note `2965025`（四条评审改完），该回复是后续 UI 细节，不是否决。

## 改动

- 源码树 `~/src/pms-133-adaptive` 分支 `applications-panel-26`（工作区未提交，基于 `53eff94` + r96 改动）。
- `src/ms-applications-panel.c` `create_app_row()`：标题仍为 `g_app_info_get_display_name()`；副标题由 `g_app_info_get_id()` 改为 `g_app_info_get_description()`（desktop `Comment`，GLib 按 locale 取值）；`comment` 为空时不设 subtitle（不回退 desktop id）。
- 依据：设备 `/usr/share/applications` 现查 113 个 .desktop 中 27 个无 `Comment`，故必须处理空值。
- 补丁：`patches-userland/pms-26-row-comment-20261218/0001-applications-panel-use-app-comment.patch`（`git apply --check` rc=0）。

## 构建 / 测试读数

```sh
sudo -n /usr/local/sbin/elden-chroot-build /home/xuqianhui/src/pms-133-adaptive --name pms-133 \
  --test force-adaptive --test application-sections -- \
  --native-file /build-pms-133/src/_buildenv/native-pms.ini -Dintrospection=false -Dman=false
# 384/384 ninja; 2/2 meson test OK (application-sections 0.13s, force-adaptive 0.14s); RESULT: PASS
```

- 日志：`reports/artifacts/pms-row-comment-20261218/build.log`
- 产物：`out/pms-26-row-comment-20261218/phosh-mobile-settings`，2 234 672 B，sha256 `d323566804c9744e46c19bb491b6e19bb1876769e29e86c51118ff925d61b3a9`
- 未部署到设备（设备在役为 T138 `gcc-panels=true` 件 `861ec12a…`，不覆盖；本轮主机侧改动不需要上机）。

## 外发

- 已回帖 issue #26：note **2969970**（`2026-12-18T03:16:34Z`），说明标题/副标题改法、空 comment 处理、本地构建测试读数，仍说 MR 等整体形态敲定后再开。
- 仍未开 MR。
