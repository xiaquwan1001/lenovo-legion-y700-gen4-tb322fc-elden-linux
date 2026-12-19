# Denial/Droidloom 体验反馈提 issue（2026-12-19）

> 设备：Lenovo Y700 四代（TB322FC/elden，SM8750P），Debian 13 trixie aarch64，1904x3040@1.75；
> 会话：Denial 0.7.4-1（deniald/denial-flutter-engine），fcitx5 5.1.12-2 + fcitx5-rime 5.1.10-2，droidloom-runtime 0.1.0-67，foot 1.21.0。
> 投递前全部过 `upstream-gate check`（rc=0，FAIL=0）并留 receipt；按上游单主题拆 7 条 issue（第 7 条为后续补充：Firefox 手机视图不满屏）。

## 结果（7/7 已提）

| # | 仓库 | 链接 | 主题 | receipt |
|---|---|---|---|---|
| 1 | denialwm/denial | https://github.com/denialwm/denial/issues/460 | OSK + fcitx5 中文输入法：退格到空残留最后一个字母 + 光标干扰 | `20261219T043955Z-github-issue.json` |
| 2 | denialwm/denial | https://github.com/denialwm/denial/issues/461 | 移动壳 OSK 点击 foot 1.21(+ime) 不自动弹出（inactive text-input endpoint 压制 legacy fallback） | `20261219T043957Z-github-issue.json` |
| 3 | denialwm/denial-apps | https://github.com/denialwm/denial-apps/issues/16 | 设置移动布局搜索栏只有图标可点，整行/标题不可点 | `20261219T043958Z-github-issue.json` |
| 4 | denialwm/denial-apps | https://github.com/denialwm/denial-apps/issues/17 | 缺独立字体大小设置（平板上字偏小）；App size 只缩放应用 | `20261219T043959Z-github-issue.json` |
| 5 | denialwm/website | https://github.com/denialwm/website/issues/5 | 手册未覆盖当前 GPUI 设置与移动键盘选项（resize apps above the keyboard 等），设备侧无手册/入口 | `20261219T044000Z-github-issue.json` |
| 6 | denialwm/denial-apps | https://github.com/denialwm/denial-apps/issues/18 | 设置中文翻译不全（`words.rs` CHINESE 1310 条，catalog 51 条缺译，如 Resize apps above the keyboard） | `20261219T044002Z-github-issue.json` |
| 7 | denialwm/denial | https://github.com/denialwm/denial/issues/462 | 手机壳 + `osk.resizeApps=true`：Firefox 启动后窗口不满屏（底部露壁纸；`keyboard_inset` 恒真、stage 走 fitWidth） | `20261219T050252Z-github-issue.json` |

receipt 目录：`~/.pi/agent/state/upstream-gate/receipts/`；6 条均已 `upstream-gate record` 写入 `~/.pi/agent/state/upstream-gate/records.tsv`。

## 投前门禁读数

- 6 条 check 均 **rc=0（FAIL=0/SKIP=0）**，每条 WARN 4–5（U1 落点措辞、U3 无 reuse、U10 无 SoB、U12 denial 仓 comments_24h=2 软线；该仓命中为 12-18 在 #392 的既有 2 条评论）。
- 查重（全历史 issue+pull+branch）：denial-ime 55 命中 / denial-osk 94 / apps-search 3 / apps-font 4 / apps-i18n 2 / website-manual 3，均已给 `--attach-decision new:` 并在正文引用相邻线（#372/#436/#277/#420/denial#278 等）。
- 证据锚点全部含 file:line；环境/复现/改动面/披露（Assisted-by）齐全。
- 草稿原稿：`/tmp/ug-issues/issue{1-6}-*.md`（投后内容即 GitHub issue 正文）。

## 现场只读印证

- 设备 `dpkg -l`：denial 0.7.4-1、denial-flutter-engine 0.7.4-1、fcitx5 5.1.12-2、fcitx5-rime 5.1.10-2；`droidloomctl status` = cell running / Android ready。
- 用户 settings.json 已有 `osk.resizeApps: true`、`apps.scale: 1.75`、`appearance.shellScales.DSI-1: 1.75`。
- `foot --version` = `1.21.0 +pgo +ime +graphemes`；`/usr/share/doc/denial/` 只有 README/FONTS/CURSORS 等，无手册。
- `apps/settings/src/home.rs` `home_top()`（窄屏非搜索态）仅 `title("Settings")` + `icon_button("search", ...)`；`icon_button()` 尺寸 `px(TOUCH)`。
- `apps/settings/src/words.rs` CHINESE 表 1310 条；对 `catalog.rs` 抽 353 条显示串，51 条无中文条目（含 `Resize apps above the keyboard` 及其 detail）。

## 复核 / 遗留

- 本轮未修代码、未改设备设置；issue 仅按用户反馈与只读现场/上游源码取证提交。
- 上游若追问复现细节（尤其 #460 的具体输入框应用），从设备现场补日志/录屏后在对应 thread 回帖（回帖需另跑 `upstream-gate check --kind reply` 出 receipt）。
