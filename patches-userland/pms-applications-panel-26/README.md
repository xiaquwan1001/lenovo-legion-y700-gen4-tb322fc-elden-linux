# pms-applications-panel-26 — phosh-mobile-settings #26「标记为自适应」的 UI

上游件：`World/Phosh/phosh-mobile-settings`（issue #26，维护者 guido/agx）
形态依据：#26 notes 2026-11-30 —— **新 Applications 面板 + 每 app 一个子页 + Reset 到默认**（不是「一页一堆开关」）。

## 意见与读数

- 报告：`reports/t133-pms-adaptive-apps-20261213.md`（构建配方、判据读数、三个自造 bug、回退命令）
- 本地源码树：`~/src/pms-133-adaptive`（分支 `applications-panel-26`，提交 `bb6525b`，基于上游 `main@193e5e1`）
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

## 未完成（人做一次即可）

C3/C5（在 UI 里点开关）、C4（改前/改后 app grid 行为）需要**真手指点一次**：
本轮的指针注入（ydotool 无 EV_ABS、自建 ABS 设备、headless cage 无 seat）都没能把点击稳定落到行上，
`row-activated` 没有触发（应用日志里 `Opening per application page` 不出现）。
