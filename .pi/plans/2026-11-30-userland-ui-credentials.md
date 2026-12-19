# 2026-11-30 计划：凭据真源 + phosh 用户态三件 UI 问题

> 用户原话四条：① fd.o PAT 到底在不在 keyring（上一轮 AI 判「没有」，导致邮件/GitLab 回复没处理）；② 状态栏下拉里亮度条有概率失去颜色（调节正常）；③ phosh「设置」交互：第一个 Wi-Fi 栏恒有选中高光、切换页有延迟、点太快只高亮不切换（二级条目同样）；④ 找不到调震动强度的 UI。
>
> 台账号：T74（①）、T75（②）、T76（③）、T77（④）。正文 = `TASKS/next/T7{4,5,6,7}.md`。

## 已核事实（父代理本轮现查，2026-11-30 14:0x）

| 项 | 读数 | 命令 |
|---|---|---|
| fd.o PAT | **在** login keyring：label `freedesktop-gitlab-token`、属性 `server=freedesktop`、55 B `glpa…`；`GET /api/v4/user` = **200**（`username=xuqianhui`） | `secret-tool lookup server freedesktop`；`curl -H "PRIVATE-TOKEN: …" https://gitlab.freedesktop.org/api/v4/user` |
| gitlab.gnome.org PAT | **在**：`service=glab:gitlab.gnome.org` / `host=gitlab.gnome.org`，`ggop…`，API 200 | 同上换 host |
| salsa.debian.org PAT | **在**：`server=debian`，API 200 | 同上 |
| 上一轮误判成因 | 属性名写错（按 `service` 查而实际是 `server`）⇒ `secret-tool` 静默空结果；非「没有 PAT」 | — |
| 写回帖 | fd.o #343 用 PAT POST note 恒 **400 spam**（账号 2026-11-29 建，邮箱已确认、2FA 开）；改短/换措辞同样 400 ⇒ 平台风控，不是 PAT 问题 | `POST /projects/wayland%2Fwayland-protocols/issues/343/notes` |
| 设备 phosh | `phosh/phoc/phosh-mobile-settings = 0.59.0-elden1`，GTK `4.18.6`，`accent-color=blue`、`prefer-dark` | `ssh elden 'dpkg-query -W phosh phoc …'` |
| 亮度条样式 | `src/stylesheet/common.css:1242-1278`：`scale trough > highlight { padding:2px }` + `scale highlight { background-color: @theme_selected_bg_color }`（trough 底 = `alpha(@phosh_fg_color,.3)`）⇒ 失color = **highlight 未画**，不是 trough 丢 | 源树 `build/sync-phosh-20261129`（0.59.0） |
| 设置页结构 | 快速设置 = `PhoshQuickSettingsBox`（GtkRevealer + status-page 排队切换，`src/quick-settings-box.c:200-230`）；Wi-Fi 页 = `wifi-status-page.c` 的 `GtkListBox#networks`；「选中高光」候选 = `quick-setting-selection-row.c`（`selected` 属性驱动的 revealer 指示器） | 同上 |
| 震动强度控制面 | `gsettings range org.sigxcpu.feedbackd max-haptic-strength` = **double 0.0–1.0**，现值 `1.0`；`strings /usr/bin/phosh{,-mobile-settings}` 里 `haptic|vibrat` **0 命中** ⇒ 系统设置无入口 | `ssh elden` 现查 |
| 震动强度本机入口 | 有：自研 `elden-kbd-settings`（`/usr/local/bin`，2026-11-30 09:51）+ `/usr/local/share/applications/elden-kbd-settings.desktop`（`Name=键盘设置`, `NoDisplay=false`）⇒ 应用网格里叫「键盘设置」，不在系统设置里 | `ssh elden 'ls -l …'` |

## 派发形状（本轮）

| lane | 号 | 面 | 需设备 | 模型 |
|---|---|---|---|---|
| L-D10 | 常设 | 邮件 INBOX + 上游线程回复（现在 PAT 已解封，只读核查 + 起草，不外发） | 否 | ustc-dsf |
| L75 | T75 | 亮度条失color：源码路径 + 上游 issue/commit 检索 + 可复现实验设计 + 候选补丁 | 否（父代理上机验） | ustc-dsf2 |
| L76 | T76 | 设置交互：设计 vs bug，定位首行高光/切换延迟的确切代码与 GTK 机制 | 否（父代理上机验） | ustc-glm |
| L77 | T77 | 震动强度 UI：全系统入口盘点 + 该加在哪（phosh/上游 or 本机 app 改名） | 否 | ustc-dsf |

**设备面串行归父代理**：截图取证（`grim`）+ uinput 触控（`tools/uinput-touch.c`，PITFALLS #715）+ `GTK_DEBUG=interactive` 不可用时的 CSS 变量复读（`gtk4` inspector 只在开发版）。

## 判据（每条 lane 的交付必须能复核）

- 每条报告必须给出 `file:line` 或「命令 + 原始输出」，禁止只写结论。
- 「设计有意」必须指到上游 code/commit/issue 或维护者原话；查不到就写「查不到」。
- 候选补丁必须能 `git apply` 到 `build/sync-phosh-20261129` 且 `meson compile` 逻辑上不引入新依赖（不必真编）。
- 亮度条/交互类问题一律先给**阴性对照**（什么情况下必然复现/必然不复现），再谈修法。

## 收尾

- 产物落 `reports/`；台账回填 `TASKS/next/T7*.md` + `TASKS/NEXT.md` §4.0a + `TASKS/next/README.md`。
- 凭据口径已写 `~/.pi/agent/memory/failures-git.md`（含全量列举命令与 spam 风控判据）。

## 本轮结果（2026-11-30 14:2x，父代理实测）

1. **T74 凭据**：三个 PAT 都在 keyring 且 API 200（见上表）。fd.o #343 回帖 POST → 400 spam（账号 1 天新）⇒ 记「平台风控」，等老化/网页手发。
2. **T75 亮度条丢色 = 设计**（不是 bug）：`brightness-settings.c` 把 `auto-brightness-enabled` **反向**绑到 `GtkScale:has-origin`；自动亮度开 ⇒ `has-origin=FALSE` ⇒ GTK 不画填充。实测 `ambient-enabled=true` 时亮度 trough 全 `(76,76,76)`，改 `false` 立即出现 `(200,136,0)`，已恢复 `true`。上游 commit `cfb5bf4c`「Remove origin when auto-brightness is enabled」（`Helps: guidog/meta-phosh#19`, `!1810`）明说是有意。证据图 `out/phosh-ui-20261130/brightness-autobrightness-{on,off}*.png`。
3. **T76 设置交互**：应用实为 **gnome-control-center 48.4**。① 首行 Wi-Fi 高光 = GTK `:hover` 残留（指针挪开即消失，实测）；② 切页延迟 = cc 每次同步重建面板（无缓存，源码直证，毫秒未测）；③ 快点只高光不切换 = GtkListBox press-select/release-activate + 拖动阈值（机制解释，未实测）。全账 `archive/20261219-reports-old/phosh-settings-interaction-20261130.md`。
4. **T77 震动强度（已更正）**：上游 **有入口** —— `phosh-mobile-settings` v0.59.0 的 Feedback 面板 `AdwSpinRow#haptic_strenth_row`（Haptic strength，0–100 %）写 `max-haptic-strength`；**本机没装这个包**（`dpkg-query -W phosh-mobile-settings` = 未安装、`command -v` 空、trixie 候选仅 0.46.0-1）⇒ 这才是「找不到 UI」的真因。早前「系统无入口」结论作废：`strings /usr/bin/phosh{,-mobile-settings}` 两个路径都不存在（phosh 在 `/usr/libexec/phosh`）且 dash 不展开花括号 ⇒ 恒 0 命中。新增 **T78 = 装/自编 pms 0.59**。真源 `gsettings org.sigxcpu.feedbackd max-haptic-strength`（double 0–1，现值 1.0）；第二入口 = `elden-kbd-settings`（CLI `--set haptic=0.6`）。
5. **D10 n 轮**（父代理补做，子代理无 shell）：人类新信 2 封 —— Pengyu Luo（无需 Co-developed-by，引用原投稿即可，→ v9 待办）、Jie Gan（接受我方 withdraw，无需回）；fd.o #343 / phosh !2013 / phoc #125 全零增量。全账 `reports/comm-track-20261130-n.md`。
