# T138 上游 issue/MR 草稿（**未外发**，待用户裁定落点与措辞）

> 生成：2026-12-17；前置：G1–G3 本地/上机全 PASS（见 `reports/t138-pms-gcc-panels-20261217.md`）。
> 本文件只作草稿，不投递、不评论、不开 MR；外发前需按 §7 逐次批准并按 `upstream-kernel-style` / `upstream-pr-etiquette` 复核。

## 事实（可直接引用，均已实测）

- phosh `v0.59.0` `src/ui/wifi-status-page.ui:83-84`：Wi-Fi 展开页底部 `Wi-Fi Settings` 按钮固定执行
  `panel.launch-mobile-panel` target `("wifi", [""])`（上游 commit `da1c0ea1` / MR `!1952`，2026-08-22）。
- 该 action 走 `phosh_util_open_settings_panel(panel="wifi", mobile=TRUE)`，始终打开 `mobi.phosh.MobileSettings.desktop` 并调用其
  `set-panel` action，不会落到 `org.gnome.Settings`（GNOME Control Center）。
- phosh-mobile-settings `0.59.0` `meson.options:17`：`gcc-panels` 默认 `false`；Debian 包 `phosh-mobile-settings 0.59.0-1`
  的 `debian/rules` 也未传 `-Dgcc-panels=true`，其二进制未链 `libnm/libnma/libmm/libgoa`、无 g-c-c 面板资源。
- 结果（Debian/默认构建的 PMS + phosh 0.59）：点 `Wi-Fi Settings` 只打开没有 Wi-Fi 页的 Mobile Settings（`set-panel wifi` 报
  `panel 'wifi' not available`，停在默认页），用户看不到 Wi-Fi 设置；而该按钮的意图是打开 Wi-Fi 面板。
- 本地以 `-Dgcc-panels=true` 编译 PMS 0.59（带 g-c-c 50.4 subproject 三枚补丁）后，点同一按钮进入 PMS 内嵌 **Wi-Fi 面板**
  （Wi-Fi 开关/Saved Networks/隐藏网络/热点/Airplane Mode/可见网络列表），侧栏也出现 Wi-Fi/Network/Bluetooth/Cellular/Online Accounts。

## 候选落点（三选一，待裁）

1. **PMS（上游 issue/MR）**：讨论是否让 `gcc-panels` 默认开启（或至少在 README/发布说明里写清 phosh 0.59 的
   `Wi-Fi Settings` 按钮依赖它）；若默认开启需列出新增 dev 依赖与构建成本。→ 对象：`World/Phosh/phosh-mobile-settings`。
2. **phosh（上游 issue）**：`Wi-Fi Settings` 在 PMS 无对应面板时应回退到 GNOME Settings 的 `launch-panel`（或检测 PMS 是否支持该 panel），
   避免明确写着 "Wi-Fi Settings" 的按钮打开无 Wi-Fi 页的窗口。→ 对象：`World/Phosh/phosh`；关联 MR `!1952` / commit `da1c0ea1`。
3. **打包/文档**：Debian（或发行版）开启 `-Dgcc-panels=true`，或至少在变更说明中标注该入口需要此构建选项。→ 对象：Debian 包 / 发行版。

## 草稿标题候选

- （PMS）`gcc-panels is disabled by default; phosh 0.59's "Wi-Fi Settings" button opens Mobile Settings with no Wi-Fi panel`
- （phosh）`Wi-Fi Settings quick-settings button opens Mobile Settings even when PMS is built without gcc-panels`

## 草稿正文（PMS 落点，待用户确认后润色）

Hi,

phosh 0.59 routes the "Wi-Fi Settings" button in its Wi-Fi status page to
`mobi.phosh.MobileSettings` via `phosh_util_open_settings_panel("wifi", ..., mobile=TRUE)`,
expecting phosh-mobile-settings to embed the GNOME Control Center panels.

With a default build of phosh-mobile-settings 0.59 (`-Dgcc-panels=false`, which is the
meson default and what Debian's 0.59.0-1 package uses), `set-panel wifi` finds no `wifi`
panel, so the button opens Mobile Settings on its default page with no Wi-Fi settings.
I verified that building with `-Dgcc-panels=true` (g-c-c 50.4 subproject + the three
wrap patches) makes the same button open the embedded Wi-Fi panel as intended.

Is enabling `gcc-panels` by default (or documenting the requirement / coordinating with
phosh's fallback to GNOME Settings) something you'd consider? I can provide the build
details and dependency list from my test build.

（注：此正文为草稿，发前应按项目风格门再压缩、确认披露 AI 辅助与签名口径。）
