# p-m-s「Apps」面板（per-app 子页）—— 回帖草稿 + 实现范围（**未投递，T79 hold**）

> 触发：`guidog` 在 `phosh-mobile-settings#26` 的 note **2952139**（2026-11-30T15:24:33Z）给了落点裁决：
> **要一个新 panel**；「unmark 也可以，并要一个『恢复默认』按钮（照键盘快捷键那套做）」；
> 后面还要加 g-c-c 那样的 notification 功能 ⇒ **按那种形态设计：每个 app 一个子页**。
> 我方上一条 = note **2952093**（2026-11-30T15:05:01Z，问落点 + 是否要 unmark 路径）。
> 依据与背景 = `patches-userland/phosh-appmenu-20261130/pms-placement.md`（§2 现状证据、§5 两案对比）。
> **状态：草稿只落盘，不发。** 按 T79「外发前用户人工润色 + 逐字确认」执行；投递后把 note id 回填本文件。

## 1. 事实面（现查，2026-12-01）

| 项 | 读数 | 命令/来源 |
|---|---|---|
| p-m-s 版本 | `0.59.0`（本机树 `build/pms-0.59.0`） | `grep -n "version:" build/pms-0.59.0/meson.build` |
| 现有面板 | 无 apps/applications 面板（`src/ui/ms-*-panel.ui` 全列无此项） | `ls build/pms-0.59.0/src/ui/ms-*-panel.ui` |
| `force-adaptive` 引用 | p-m-s 树内 **0** 处（键属于 phosh 的 `mobi.phosh.shell`） | `grep -rn "force-adaptive" build/pms-0.59.0/src/` → 空 |
| 「恢复默认」现成范式 | `src/ms-osk-panel.c` 的 reset 行：`gtk_widget_set_visible(reset_shortcuts_row, !is_default)` + `g_settings_reset(...)` + `AdwToast` 回执（515–560 行） | 同上 |
| 可复用的 app 枚举行 | `src/ms-hidden-app-row.c/.ui`（`AdwActionRow`：前缀控件 + 图标 + 名字）、`src/ms-feedback-panel.c::load_apps()` 的 `g_app_info_get_all()` 过滤范式 | 同上 |
| 侧边栏/栈注册点 | `src/ui/ms-window.ui`（`AdwViewStackPage`）+ `src/meson.build:60` 附近的源列表 | 同上 |

## 2. 待发回帖（草稿，英文；**未投递**）

> 口径：≤ 4 行、先说「按你说的做」、只补一句实现形状、不承诺时间表、不带 AI 段落（T79 政策：AI 披露进 commit 与 MR 描述）。
> **推荐发这一版：251 字符 / 3 行**（上游 merged 常态量级 = 4 行 / 186–190 字符，宁可再短）。

```text
Thanks — new panel it is. One row per app opening its own subpage (mobile-friendly switch + "Reset"
row like the keyboard-shortcut page), so notification controls can live there later. It only
toggles the existing force-adaptive list. Draft MR coming.
```

**备选（把「谁来实现」说更死一点，375 字符 / 4 行）**：

```text
Thanks — new panel it is. I'll add an "Apps" panel where each app is a row that opens its own
subpage holding the mobile-friendly switch plus a "Reset" row modelled on the keyboard-shortcut
page, and design it so notification controls can live on the same subpage later. No new key
needed: it toggles the existing force-adaptive list. I'll open a draft MR and ping you there.
```

## 3. 实现范围（**只是范围，不在本轮写码**）

| 步骤 | 内容 | 文件（p-m-s `0.59.0`） | 估计 |
|---|---|---|---|
| 1 | 新 `MsAppsPanel`：`AdwPreferencesGroup` + 每 app 一行（`AdwActionRow`，`GtkSwitch` 后缀，副标题按 `X-Purism-FormFactor=mobile`/`X-KDE-FormFactor=handset` 判据置灰） | 新 `src/ms-apps-panel.{c,h}` + `src/ui/ms-apps-panel.ui` | ~180 行 |
| 2 | 子页：点行 → `AdwNavigationPage`，内含 ① mobile-friendly switch ② `Reset` 行（`g_settings_reset("mobi.phosh.shell", "force-adaptive")` 的等价：从 strv 里删该 id = 回默认）③ 预留 notification 区（空 group + 注释） | 新 `src/ms-app-subpage.{c,h}` + `.ui` | ~120 行 |
| 3 | 后端：一个 `force_adaptive_set(app_id, on/off)` / `force_adaptive_get(app_id)`，读写 `G_SETTINGS_SCHEMA "mobi.phosh.shell"` 的 `force-adaptive` strv，监听 `changed::force-adaptive` 回读 | 新 `src/ms-apps-util.{c,h}`（或并进 panel） | ~60 行 |
| 4 | 注册：侧边栏名 "Apps"、图标 `applications-symbolic`、栈页 | `src/ui/ms-window.ui`、`src/meson.build` | 4 处 |
| 5 | 测试：`meson test`（仓内 selftest）+ 本机 `phosh-mobile-settings` 起窗、勾选后 `gsettings get mobi.phosh.shell force-adaptive` 逐条核对 + 设备上 `phosh` 应用网格真生效（`app-grid.c` 已监听 `changed::force-adaptive`） | 本机 + 设备 | — |

**硬约束（写进 MR 描述）**：不新增 gsettings key、不加 polkit、不改 shell 侧代码、不动 `phosh!2013` 已关件。

## 4. 投递前置（用户动作）

1. 过一遍 §2 正文（可只改一句）。
2. 发 note 到 <https://gitlab.gnome.org/World/Phosh/phosh-mobile-settings/-/issues/26>（`discussions.json` 匿名只读、发帖需 token ⇒ 解锁 keyring 后由用户或 agent 发）。
3. 发完回填：note id / 时间 / 字符数 → 本文件 §2 下方，并同步 `TASKS/next/T79.md` 待办行。

## 5. 实现状态（2026-12-01，draft 只落本机）

**已实现 + 已编译（新增 TU 双栈各编过一次，`ms-apps-panel.c` 在真实 meson/ninja 工程里产出 `.o`，0 warning/0 error）/ 未目视（整树 `meson compile` 缺 13+ 个 `-dev` 包、本机无 `mobi.phosh.shell` schema，起窗与设备生效均需人在场）。**
出件 = `0001-apps-panel-Add-Apps-panel-with-per-app-subpages.patch`（单 commit，基于 `build/pms-0.59.0`，`git apply --check` 干净；sha256 见 `BUILD.md`/交付回复）；
构建与自测原始输出、缺什么依赖、需上机验什么 → `BUILD.md`。
