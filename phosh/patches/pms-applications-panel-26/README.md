# pms-applications-panel-26 — phosh-mobile-settings #26「标记为自适应」的 UI

上游件：`World/Phosh/phosh-mobile-settings`（issue #26，维护者 guido/agx）
形态依据：#26 notes 2026-11-30 —— **新 Applications 面板 + 每 app 一个子页 + Reset 到默认**（不是「一页一堆开关」）。

## 意见与读数

- 报告：`reports/t133-pms-adaptive-apps-20261213.md`（构建配方、判据读数、三个自造 bug、回退命令）
- 本地源码树：`~/src/pms-133-adaptive`（分支 `applications-panel-26`，提交 `53eff94`，基于上游 `main@193e5e1`）
- 补丁：`0001-pms-applications-panel-adaptive.patch`（1021 行，含两个新面板文件 + 两个模板 + 一个单测）

## 改动清单

| 文件 | 说明 |
|---|---|
| `src/ms-applications-panel.{c,h}` + `src/ui/ms-applications-panel.ui` | 新面板：列出 app grid 全部应用，行尾对勾 = 当前自适应 |
| `src/ms-application-dialog.{c,h}` + `src/ui/ms-application-dialog.ui` | per-app 子页：`Treat as Adaptive` 开关 + `Reset to Default` |
| `src/ms-util.{c,h}` | `ms_app_info_is_adaptive()`、`ms_force_adaptive_strv()`（纯函数：增/删/去重/保序/幂等） |
| `tests/test-force-adaptive.c` | 8 条单测（`meson test force-adaptive` PASS） |
| `src/ms-main.c` | `g_type_ensure (MS_TYPE_APPLICATIONS_PANEL)`（模板实例化必须注册 GType） |
| `src/ui/ms-window.ui`、`src/meson.build`、`src/mobile-settings.gresource.xml`、`tests/meson.build` | 登记 |

## 上机

- 自编件：`out/t133-pms/phosh-mobile-settings`（sha256 见 `out/t133-pms/SHA256SUMS` 同名文件）
- 安装口径：`dpkg-divert` + `apt-mark hold` + `versions/local-bins.tsv` 登记（PITFALLS #654）
- 回退：`apt-mark unhold phosh-mobile-settings && dpkg-divert --rename --remove /usr/bin/phosh-mobile-settings && apt-get install --reinstall -y phosh-mobile-settings`

## 验收（C1–C6 全 PASS，2026-12-13）

- C1/C2/C3/C5：真机（TB322FC）真手指 + 诊断钩子两路读数；C4：adaptive 过滤的 app grid 改前/改后截图对账。
  逐行读数与命令：`out/t133-pms/c3-c5-c4-readings.txt`；截图 `out/t133-pms/shot-real-subpage-*.png`、
  `out/t133-pms/shot-c4-grid-*.png`。
- 陷阱（读 C4 前必看）：`filter-adaptive` 绑在 `docked-manager:enabled` 的反值上，docked 又看 seat 有无 POINTER；
  本机常驻的 `ydotoold` 虚拟鼠标会把 tablet 判成 docked ⇒ 过滤不生效（停掉 `ydotool.service` 才取证）。
- 上游：形态评论已发 `#26`（note 2964821，登记 `out/t133-pms/SENT.md`）；MR 等 guido 一句认可再开。
