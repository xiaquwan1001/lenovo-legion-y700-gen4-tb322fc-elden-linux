# 只读核查原始读数（2026-12-21）

全部为只读 `GET`/本地只读命令；token 仅从 `~/.config/pi-auto/tokens.env` 读入 shell 变量 `GITLAB_TOKEN_FREEDESKTOP`，未回显、未写入本文件。原始 JSON 暂存 `/tmp/fdo-readonly-20261221/`（本轮临时目录，未入仓）。

## 0. 网络 / 凭据 / 权限

| 项 | 命令 / 端点 | 读数 |
|---|---|---|
| 代理可达 | `curl -I https://gitlab.freedesktop.org`（环境 `https_proxy=http://127.0.0.1:7890`） | HTTP 302 |
| 直连可达 | `curl --noproxy '*' -I https://gitlab.freedesktop.org` | HTTP 302 |
| glab host 配置 | 读取 `~/.config/glab-cli/config.yml`（只列 host 名，不读 token 值） | 仅 `gitlab.com`、`git.ustc.edu.cn`、`gitlab.gnome.org`；**无 `gitlab.freedesktop.org`** |
| 可用 token 来源 | `~/.config/pi-auto/tokens.env`（0600）键名 | 存在 `GITLAB_TOKEN_FREEDESKTOP`（值未打印） |
| whoami | `GET /api/v4/user` | HTTP 200；`id=1271298`、`username=xuqianhui`、`name=xu qianhui`、`state=active`、`can_create_project=True`、`projects_limit=100`、`can_create_group=False`、`two_factor_enabled=True` |
| wayland-protocols 项目权限 | `GET /api/v4/projects/2891` | HTTP 200；`path_with_namespace=wayland/wayland-protocols`、`default_branch=main`；`permissions={'project_access': None, 'group_access': None}` |
| wayland-protocols fork | `GET /api/v4/projects/xuqianhui%2Fwayland-protocols` | HTTP 404（尚未 fork） |
| iio fork | `GET /api/v4/projects/xuqianhui%2Fiio-sensor-proxy` | HTTP 200；`id=29553`，forks from `hadess/iio-sensor-proxy` (5287) |

> 说明：12-20 的 `projects_limit=0` / `can_create_project=false` 记录（见 `phosh/patches/wayland-343-minimal-mr-20261220/README.md`）在本轮只读现查已不成立；本轮仍未执行任何 fork/MR/写请求。

## 1. wayland/wayland-protocols（project 2891）

| 项 | 端点 | 读数 |
|---|---|---|
| `main` HEAD | `GET /projects/2891/repository/branches/main` | `18c75ca1ac8e`，2026-12-10T14:16:59+08:00，`ext-background-effect: clarify capabilities event semantics` |
| issue #343 | `GET /projects/2891/issues/343` | HTTP 200，`state=opened`，`user_notes_count=21`，`updated_at=2026-12-20T11:45:35.886Z` |
| #343 notes | `GET /projects/2891/issues/343/notes?per_page=100&sort=desc` | 22 条（含 system note）；最新 = `xuqianhui` `2026-12-20T11:45:35.853Z` id `3869271`：附 `0001-experimental-add-xx-navigation-intent-v1-protocol.patch` 上传链接（`…/uploads/d3daba532f57e87b1c7615366b13e55b/…`），问 direction / `experimental`+`xx_` 是否合适；此前末条 = Quackdoc `2026-12-18T21:00:47.587Z` |
| MR 查重 | `GET …/merge_requests?search=navigation&state=all` / `search=intent` / `search=xx-navigation-intent` / `author_username=xuqianhui` | navigation=1（`!433` merged 2025-12，无关）；intent=19（无 navigation protocol）；xx-navigation-intent=0；author=xuqianhui=0 |
| 提交体例 | `GET /projects/2891/repository/commits?path=experimental&per_page=20` | 近期新增：`cf59e711 experimental: add xx fractional scale v2 protocol`、`81632409 experimental: Add xx-zones protocol…`、`ea7ff825 experimental: Add xx-cutouts protocol`；另有 `819004ad xx-hotkey-v1: global hotkey protocol` |
| commit 要求 | `GET /projects/2891/repository/files/README.md/raw?ref=main` | L81「explanation and motivation in the commit message」；L94「Please include a `Signed-off-by` line at the end of the commit」；文本无 AI/LLM 政策命中 |
| 本地分支 | `~/src/wp-minimal-draft` | `git branch -av` → `draft-xx-navigation-intent-minimal 71f7797` 基于 `main 18c75ca`；`git status` 干净 |
| 补丁一致性 | `git format-patch --stdout 18c75ca..71f7797` vs 现存补丁 | 两者 sha256 均为 `a862924adc4a71375501c0790504472341667840eed25948bba0a17f99447f0d`（11028 B） |
| 干净 base apply | `git archive 18c75ca` 到临时树 → `git apply --check` 补丁 | OK（3 files: `experimental/xx-navigation-intent/README`、`…-v1.xml`、`meson.build`） |
| 应用后 XML 一致 | 临时树 `sha256sum experimental/xx-navigation-intent/xx-navigation-intent-v1.xml` | `1a76a77b6661a5c9e34511e71f02f2b426734a8c6b5d492e98a40d620869fba5`，与 `phosh/ux/nav-343/drafts/wayland-navigation-intent-20261129/draft-20261219/xx-navigation-intent-v1.xml` 相同 |

## 2. hadess/iio-sensor-proxy（project 5287）

| 项 | 端点 / 命令 | 读数 |
|---|---|---|
| `master` HEAD | `GET /projects/5287/repository/branches/master` | `ca0d5b08bd64`，2026-10-18，`Update .gitlab-ci.yml file to add valac, which provides vapigen` |
| issue #441 | `GET /projects/5287/issues/441` | `opened`，`updated_at=2026-12-21T09:13:28.320Z`，`user_notes_count=2` |
| #441 notes | `GET /projects/5287/issues/441/notes` | 2 条：`sicelo` 2026-12-15T20:18:48Z；`xuqianhui` 2026-12-21T09:13:28Z（本轮之前的回帖，见 `SENT-441.md`） |
| 同题 MR | `GET /projects/5287/merge_requests?search=claim` / `search=ssc` | `!415` opened 2026-12-07（`iio-sensor-proxy.c: Fix race condition during boot`）；`!407` merged 2026-02-09 等；`!418`/`!414` open（availability/capability broadcast） |
| master 是否已判空 | `GET …/files/src%2Fdrv-ssc-light.c/raw?ref=master` | L71/L95/L105 仍是 `g_warning (..., error->message)`（无 `error ?` 判空）；proximity L98 已有 `error ? error->message : "UNKNOWN"` |
| issue 查重（针对 v2/0001） | `GET /projects/5287/issues?search=GError` / `error message` / `NULL dereference` | GError=0；error message=15（无同题，唯一 crash 是 `g_assertion_message_error` #240）；NULL dereference=1（无关） |
| v2/0001 apply check | 从 `ref=3.9` 与 `ref=master` 取 `drv-ssc-{accel,light,compass,proximity}.c` 建临时 git 树 → `git apply --check` | **两棵树均 OK**（3.9 与 master） |
| 前轮裁定/发帖记录 | `kernel/sensors/patches/iio-sensor-proxy-20261128/SENT-441.md` | 2026-12-21 回帖已发（note `3870789`）；判定已重复、不开 MR、不再发新评论 |

## 3. wlroots/wlroots

| 项 | 端点 / 文件 | 读数 |
|---|---|---|
| 项目 | `GET /api/v4/projects/wlroots%2Fwlroots` | `wlroots/wlroots`，default_branch `master` |
| `master` HEAD | `GET …/repository/branches/master` | `9797d0e45dc4`，2026-12-21T03:25:37-05:00 |
| 上游 `types/wlr_output_power_management_v1.c` | `GET …/files/types%2Fwlr_output_power_management_v1.c/raw?ref=master` | L155–158：同 output 已有对象 → `zwlr_output_power_v1_send_failed()` + `output_power_destroy()` + `return`（仍单客户端独占） |
| 协议原文 | 本地 `wayland-protocols-wlr-0.3.12/.../wlr-output-power-management-unstable-v1.xml` | L108–118 `failed` 事件说明列「Another client already has exclusive power management mode control for this output」；收到后客户端应销毁对象 |
| 同题 MR/issue | `GET /projects/wlroots%2Fwlroots/{issues,merge_requests}?search=output%20power&state=all` | 最相关仅 `!4757 merged`（output destroy 时发 `failed`，2024-08-06）、`!5488 merged`（apple-dcp）；无「允许多客户端」同题 |

## 4. pipewire/pipewire

| 项 | 端点 | 读数 |
|---|---|---|
| issue #5659 | `GET /projects/pipewire%2Fpipewire/issues/5659` | `opened`，author `xuqianhui`，created 2026-12-15T12:28:14.314Z，updated 2026-12-21T03:11:42.151Z，notes=0，labels `['bluetooth']`，web_url `https://gitlab.freedesktop.org/pipewire/pipewire/-/work_items/5659` |
| 正文对比 | 线上 `description` vs `kernel/audio/drafts/pipewire-sbc-channel-mode-20261209/issue-draft.md` | 技术内容一致；差异：表格分隔符、段落换行、AI 披露由 `*…*` 变 `_…_`（draft 2775 字符 vs 线上 2822 字符） |
| 相关 issue 列表 | `GET /projects/pipewire%2Fpipewire/issues?search=sbc&state=all` | #5659 在列；近缘 #5545（AirPods Max SBC-XQ 单耳）、#5608（per-device configurable features） |

## 5. mesa/mesa

| 项 | 端点 | 读数 |
|---|---|---|
| a830 chip-id 提交 | `GET /projects/mesa%2Fmesa/repository/commits/2061a5ee` | `2061a5ee6184`，2026-08-19，`freedreno: Add chip-id support for A830v1` |
| turnip lazy-memory 提交 | `GET /projects/mesa%2Fmesa/repository/commits/78f9b71d` | `78f9b71dd7c1`，2026-10-02，`anv, panvk, pvr, radv, tu, v3dv, vn: use new device memory report function` |
| MR !42828 | `GET /projects/mesa%2Fmesa/merge_requests/42828` | `merged`，2026-10-02T10:33:49Z，`vulkan: commonize VK_EXT_device_memory_report`，url `…/-/merge_requests/42828` |

## 6. wayland/wayland

| 项 | 命令 | 读数 |
|---|---|---|
| 本地树状态 | `git -C ~/src/wayland-1.26.0 status --short` / `log -1` | 干净；HEAD `87cc8a8`（`build: bump to version 1.26.0 for the official release`）；无本地分支/修改 |

## 7. 其他扫描面（说明）

- `~/projects/armlinux-phosh/patches-userland/`、`y700-elden`、`~/src` 内 `*.patch` 与报告按项目名扫描（`feedbackd/libinput/libdrm/weston/xdg-desktop-portal/wayland-protocols/pipewire/wlroots/iio-sensor-proxy/mesa`）：除本包 6 组外未发现其它 fd.o 项目的上游投递向本地补丁。
- `libssc` 上游不在 fd.o（`gitlab.freedesktop.org/mobile-linux/libssc` 404；现址 Codeberg，见 `kernel/sensors/archive/20261219-reports-old/sensor-libssc-prep-20261126.md`）。
- `~/y700-elden/droidloom/external/src/droidloom/android/aosp-patches/`（37 枚）含 Android 专属 mesa/libdrm 补丁，属 droidloom 构建面，未纳入。
