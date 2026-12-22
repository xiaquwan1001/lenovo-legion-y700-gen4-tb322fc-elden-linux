# 桌面上游化整理包（freedesktop + GTK，2026-12-21 起；2026-12-22 并入 GTK 索引）

**范围**：把散落在 `y700-elden`、`~/projects/armlinux-*`、`~/src` 里「指向 `gitlab.freedesktop.org` / GNOME GTK 上游项目」的本地改动，按内容分类整理成可投递格式。
**组织裁定（2026-12-22）**：不新建 `armlinux-wlroots` / `armlinux-gtk` 子仓；本目录作为跨项目统一上游跟踪面（每上游项目一个 `INDEX.md`）。如将来确需公开独立仓，最多建一个聚合仓 `armlinux-desktop-upstream`。
**本轮红线（已遵守）**：只读核查（`GET`）+ 本地新增文件；**未** `git commit`、**未** fork/push、**未** 开/改 MR、**未** 评论、**未** 发信、**未** 碰设备；原有补丁、历史报告全部未改。任何 token/凭据未打印、未落盘。

## 总表（2026-12-21 只读现查）

| 项目（fd.o 路径） | 改动分类 | 投递状态（现查） | 是否可投 | 阻塞 |
|---|---|---|---|---|
| `wayland/wayland-protocols` | 新协议（`experimental/xx-navigation-intent-v1`，3 文件 +191） | **#343 评论已发**（note `3869271`, 2026-12-20T11:45:35Z，附同一补丁）；**未 fork / 未开 MR**；#343 `opened`（21 user notes）；无同题 MR | **是**（补丁就位：`wayland-protocols/0001-…patch`） | 等维护者对「是否要协议层 / experimental+`xx_` 形状」表态；如要开 MR：fork `xuqianhui/wayland-protocols` 尚未建（权限 12-21 现查已可用），且需用户放行 + 重跑外发门禁 |
| `hadess/iio-sensor-proxy` | 5 枚本地补丁：claim race（重复）、ALS deadband/smoothing（设备光感策略）、`v2/0001` GError NULL 解引用、`v2/0002`（#441 剩余部分） | **#441 已回帖**（2026-12-21T09:13:28Z，note `3870789`）；**用户 2026-12-21 裁定：#441 已判重复，不投/不发 MR**；fork `xuqianhui/iio-sensor-proxy`（id 29553）已存在（保留） | **否（已判重复，不发）** | 理由 = #441 已附等价最小补丁（h4rm00n/Duskward +21/-4）且 MR `!415`（维护者偏好，+40/-35）在开；本地 5 枚均为同题或设备策略，不重复投递、不开 MR |
| `wlroots/wlroots` | 2 枚 `phoc-output-power-20261114` 补丁：① 允许同一 output 多个 power client；② 诊断日志 | 未投；上游 `master` `9797d0e4` 仍是「每 output 只允许一个，否则 `failed`」；无同题 MR/issue | **否（不投）** | 理由 = ① 与 `wlr-output-power-management-unstable-v1` 协议原文冲突（明文写 *Another client already has exclusive power management mode control*）⇒ 上游行为符合协议，属本机合成器侧规避、不是通用缺陷；② 第二枚仅是调试日志；两枚都不构成可投上游的通用修法 |
| `pipewire/pipewire` | 无代码补丁；SBC channel-mode 是 issue 提案（推荐暴露 `bluez5.a2dp.sbc.channel-mode`） | **issue #5659 已开**（作者 `xuqianhui`，created 2026-12-15，updated 2026-12-21T03:11:42Z，`notes=0`），正文与本地 draft 一致（仅排版/AI 披露格式微差） | **否（仅 issue，无 patch 可投）** | 理由 = 目前只有需求/提案（SBC channel-mode 选择），尚无上游确认的 API/实现方案，也没有可复现的代码补丁与测试读数（不伪造补丁）；按 issue #5659 等维护者回应后再决定是否出代码补丁 |
| `mesa/mesa` | 两处 26.1.6 本地回移：a830 chip-id、turnip lazy-memory 空指针 | **已上游化**：`2061a5ee`（a830 chip-id，26.3 起）与 `78f9b71d` / MR `!42828`（merged 2026-10-02） | **否（无需投）** | 仅剩可选动作：提名 `2061a5ee` backport 到 `26.2`（`kernel/general/drafts/mesa-turnip-830-44050001-20261208/README.md` §3，需用户批准，未做） |
| `wayland/wayland` | **无本地改动**（`~/src/wayland-1.26.0` 干净，tag `1.26.0` = `87cc8a8`，只用于构建 `wayland-scanner 1.26.0`） | — | **否** | 无 |
| `GNOME/gtk`（桌面工具箱，非 fd.o） | GDK 导航意图补丁 `phosh/patches/wayland-nav-gdk-20261219/0001-…patch`（10 文件 +347，基于干净 `origin/main`）；本地 fork `~/src/gtk10010`（9 文件 +161）；另 `gtk4-layer-shell` 本地改动（4 文件 +12/−4） | 未投；`gtk4-layer-shell#134` open 0 comments；`GTK!10314`/`!10010` 为上游自身 Draft（只跟踪） | **否（暂不投）** | 等 `wayland-protocols #343` 收口 + GTK 公开 API 形状/披露口径 + 用户放行；详见 `gtk/INDEX.md` |
| 其他 fd.o 项目（`feedbackd` / `libinput` / `libdrm` / `weston` / `xdg-desktop-portal` 等） | **无上游投递向本地补丁**（扫描 `*.patch` + 报告，无对应改动）。注 1：`libssc` 上游已迁 Codeberg（fd.o `mobile-linux/libssc` 404），不属本清单。注 2：`~/y700-elden/droidloom/external/src/droidloom/android/aosp-patches/` 有 37 枚 Android AOSP 补丁，其中若干 `*-mesa-*` / `libdrm-*` 属 droidloom/Android 专属构建改动，非 freedesktop 上游可投格式，未纳入。 | — | **否** | 无 |

> 「可投」= 已有干净 base 的 `git format-patch` 补丁、无同题重复、无产品特例，且本轮外发批准未被裁决为「不投」。
> 各项目的完整判据/证据指针/待办见子目录 `INDEX.md`（GTK 见 `gtk/INDEX.md`）；只读接口读数摘录见 `EVIDENCE/readonly-checks-20261221.md`。

> 注：note id `3869271`/`3870789` 与 upload id `d3daba53…` 为上轮带凭据只读记录；本轮无凭据 `GET …/notes` 返回 401，只能复核 `updated_at`/`user_notes_count` 秒级吻合。

## 凭据 / 权限只读核查（无 token 输出）

- `glab` 配置（`~/.config/glab-cli/config.yml`）：只有 `gitlab.com`、`git.ustc.edu.cn`、`gitlab.gnome.org` 三个 host，**没有 `gitlab.freedesktop.org` 登录**。
- 实际可用凭据在 `~/.config/pi-auto/tokens.env` 的 `GITLAB_TOKEN_FREEDESKTOP`（0600，本轮只在 shell 内存读取用于 `GET`）。
- 只读 API 现查（2026-12-21）：`GET /api/v4/user` → **HTTP 200**，`id=1271298`、`username=xuqianhui`、`state=active`、`can_create_project=true`、`projects_limit=100`、`can_create_group=false`（即 12-20 的 `projects_limit=0` 门已不再成立）。
- `GET /api/v4/projects/2891`（wayland-protocols）：`permissions.project_access/group_access = null`（无上游直推权）；`GET /api/v4/projects/xuqianhui%2Fwayland-protocols` → **404**（尚未 fork）。
- `GET /api/v4/projects/xuqianhui%2Fiio-sensor-proxy` → **200**，id `29553`（既有 fork）。
- 网络：`curl -I https://gitlab.freedesktop.org` 经代理与直连均 **302** 可达。
- 结论：**凭据可用、fork 名额已恢复**；「是否有 MR/推送权限」属于仓库/组角色门，仍需在真正 fork+MR 时按上游规则办；本轮按红线未做任何写动作。

## 自检（红线）

- 归档面 = 本目录；2026-12-22 只增 `gtk/INDEX.md` 与 README 表/组织裁定，未改上游面文件、未外发。
- 未改 `kernel/sensors/patches/**`、`phosh/**`、`projects/armlinux-*/**` 与任何历史报告；未 `git commit`；未产生 staged 文件。
