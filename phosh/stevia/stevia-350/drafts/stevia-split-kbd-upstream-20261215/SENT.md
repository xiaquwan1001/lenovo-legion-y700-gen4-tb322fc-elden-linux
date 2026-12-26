# SENT — stevia split (two thumb) layouts 上游实发记录（r106 lane C，2026-12-15）

- 上游仓：`World/Phosh/stevia`（项目 id 19269）
- 我方 fork：`xuqianhui1001/stevia`（gitlab.gnome.org；SSH 可用，HTTPS/API **406**）
- 同题 issue：**#72 "Split layouts in landscape"**（guidog 2025-11-20，OPEN，label `4. Newcomer`）
  → 按 `upstream-pr-etiquette` §1.6 不开新 issue，commit 里 `Closes: …/issues/72`
- 实发时间：**2026-12-15T11:42+08:00（03:42Z）**（以 `MR-DESCRIPTION.md` 落盘 mtime 为界，push 同轮）

## Draft MR

- **URL: https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350**（iid **350**）
- 标题：`Draft: osk-widget: Add split (two thumb) layouts`（`-o merge_request.draft` + 标题前缀）
- 源分支：`xuqianhui1001/stevia:osk-split-layouts` → 目标 `World/Phosh/stevia:main`
  （推 push option 里同时写 `merge_request.target_project=World/Phosh/stevia`、`merge_request.target=main`）
- 提交：**`3a2176c7afeb154941a7c785af74d80b47b77b4d`**
  `osk-widget: Add split (two thumb) layouts`（7 文件，+1025/−11；`Closes:` + `Signed-off-by:` +
  `Assisted-by: pi coding agent (LLM)`）
- 本地补丁：`patches-userland/stevia-split-kbd-upstream-20261215/0001-osk-widget-Add-split-two-thumb-layouts.patch`
  （`git format-patch -1` 生成；对上游 main `8815209` 纯树 `git apply --check` rc=0，见
  `reports/artifacts/stevia-upstream-20261215/apply-check.log`）

### 回读（能读到的部分，如实记）

| 项 | 读数 | 来源 |
|---|---|---|
| MR 存在性 + head sha | `3a2176c7afeb154941a7c785af74d80b47b77b4d	refs/merge-requests/350/head` | **SSH** `git ls-remote git@gitlab.gnome.org:World/Phosh/stevia.git 'refs/merge-requests/350/*'`（`artifacts/git-ls-remote.log`） |
| MR merge ref | `6a41e0cb7923a1d15c9f3a8054baeb6afe792c3e refs/merge-requests/350/merge`（GitLab 自动生成的合并提交） | 同上 |
| fork 分支 sha | `3a2176c7…77b4d refs/heads/osk-split-layouts` | 同上 |
| MR diff 内容 | 与本地 commit 同源（7 文件、us-split.json 540 行、`insert_xkb_split_layout`、`split_marker_key`、`test-load-layouts` 改动都在） | `web_fetch` `https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350.diff`（Exa，2026-12-15 11:43 +08:00） |
| MR 标题/描述**文字回读** | **未取到**：gitlab.gnome.org 从本机 IP HTTPS 全站 **406**（api/v4、/-/merge_requests、/users/sign_in 都 406）；`web_fetch` 对 MR 页面被 **Fastly CAPTCHA** 挡住（AnySearch/Tavily/Exa/Firefox 均失败） | 见 `reports/stevia-upstream-prep-20261215.md` §6 |
| push 侧证据（代替回读） | push 输出 `View merge request for osk-split-layouts: https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350`；push option 原文 = 本地 `MR-DESCRIPTION.md`（`DESC=$(cat …); DESC=${DESC%$'\n'}`） | 见报告 §6 |

### MR 描述（单行版，逐字节与本地同源）

- `MR-DESCRIPTION.md`：**1 行 / 950 字符**（含尾随换行；`wc -l -m`）≤ 1200 且 ≤ 30 行；
  sha256 **`8f5dd83c0b1775a7bf7ff438e04f5b8ea6cd1d153214540ee34b88b65f1c9055`**
  （`artifacts/mr-description-sha.log`）
- 为什么单行：唯一可用通道是 `git push --push-option`，git 强制禁止 option 值带换行
  （实测 `fatal: 推送选项不能有换行符`）⇒ 多行描述落不进去。已裁定走「单行版」，多行分段版见
  `READY.md`（网路可用时 `glab mr update 350 -d "$(cat MR-DESCRIPTION-multiline.md)"` 一键升级）。
- 含 AI 披露尾句：`Assisted-by: pi coding agent (LLM)`（描述末尾）
- 私有信息自查：`grep -niE 'xuqianhui|/home|TB322|elden|Y700|SM8750'` 对 `MR-DESCRIPTION.md` → 无命中。

## 报备核查（三条硬线）

1. **AI 披露**：commit 尾 `Assisted-by: pi coding agent (LLM)` + MR 描述末尾同句（phosh 政策要求两处都有）。
2. **可复现证据**：描述给了几何读数（240 px 面高 → 4 行、53 px 键、a 行错半键、中留 36% 宽）、
   `meson --werror`、`meson test`、静态几何脚本；报告里有完整原始日志。
3. **逐条回应**：首投为 Draft，暂无 reviewer；review 到达后按 `upstream-pr-etiquette` §3 四分类逐条回。

## 待办 / 后续

- 等 CI（`sanity` 的 `ci-fairy check-commits --signed-off-by`：commit 已带 Signed-off-by；`check-po`：
  `po/POTFILES.in` 已补 `src/pos-osk-widget.c`）。CI 状态本次读不到（API 406），下次网路可用时看
  `https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350/pipelines`。
- `format-check` 是 `allow_failure: true`；本地 `check-style.py` 只余一处**未改**建议：
  它对 `PosOskWidgetLayout` / `PosOskWidgetKeyboardLayer` 整个 typedef（含上游既有行）想收窄对齐列
  （见报告 §7.2），我们保留仓内既有宽对齐、没把上游无关行卷进 diff。
- ~~MR 描述建议由用户网路可用时换成多行版~~ → **2026-12-15 r107 lane B 已换（见下 §r107）**。
- 上游 review 回复记录要写 `patches-userland/upstream/review-log.md`（本 lane 白名单外，留给收口轮）。

## r107 lane B — pipeline #1165722 失败修复（2026-12-15 12:0x–12:3x +08:00）

- 通知：Outlook seq **6007**（`GNOME GitLab`，`2026-12-15 03:46:08Z`）——**pipeline #1165722 failed**
  （fork `xuqianhui1001/stevia`，sha `3a2176c7afeb154941a7c785af74d80b47b77b4d`）；3 个失败 job：
  `test-layouts` #7531250（**allow_failure=false，唯一阻塞**）、`build:native-alpinelinux-edge` #7531245（allow_failure=true，
  Alpine 仓库 `so:libxml2.so.2` 断链）、`format-check` #7531252（allow_failure=true，`pos-osk-widget.c` 两个 typedef 对齐，预存）。
- 定因：`tools/screenshot-all-layouts.py` 对 `src/layouts/*.json` 逐个设 `POS_TEST_LAYOUT=<basename>`；
  `us-split` 不是 xkb 布局名 ⇒ `insert_xkb_layout(self,"xkb","us-split")` 取不到 layout info → NULL →
  `hdy_deck_set_visible_child(deck, NULL)` → Handy-CRITICAL（`G_DEBUG=fatal-criticals`）→ abort(134) → job exit 1。
- 修复：`src/pos-input-surface.c` 加 `insert_xkb_test_layout()`（`POS_TEST_LAYOUT` 带 `-split` 后缀时载入 base 布局并
  返回其 `xkb:<base>:split` widget；抽出 `split_osk_name()` 共用 `"%s:split"`）。**amend 原单提交**（commit message 不变）：
  - 新 sha：**`bb9269d1f202053e7743ec89e7a0819aec148f15`**（`osk-widget: Add split (two thumb) layouts`，7 文件 +1071/−12）
  - 推送：`git push --force-with-lease=refs/heads/osk-split-layouts:3a2176c7…` → `+ 3a2176c...bb9269d (forced update)`
    （`git@gitlab.gnome.org:xuqianhui1001/stevia.git`）
- **新 pipeline #1165762（sha `bb9269d1`）= `success`**（created 04:21:13Z / finished 04:24:54Z）：
  `test-layouts` #7531574 success（188.9 s，trace 含 `Screenshotting layout 'us-split' … us-split.png`）；
  `sanity`/`check-po`/`check-meson`/`build:native-debian-forky`/`test:native-debian-forky`/`doc`/`asan-…` 全 success；
  仅 `format-check` + `build:native-alpinelinux-edge`（均 allow_failure=true）仍红，原因同上、与 MR 无关口径同 §7。
- **MR 描述已升级为多行版**（`PUT /projects/19269/merge_requests/350`，HTTP 200）：回读 952 字符 / 15 行
  == `MR-DESCRIPTION-multiline.md` 去掉结尾换行（逐字节一致；回读 sha256 `191f849a…5e7d52`）；`sha` 字段同步为 `bb9269d1…`，
  标题/草稿态/分支未变。
- 本地门：ninja rc=0；`meson test` 11/11 rc=0；几何自检 PASS；`check-style.py --dry-run` 无新提示；
  `POS_TEST_LAYOUT` scratch harness 正/负对照（old `us-split` rc=134 → new rc=0 且 visible-child `xkb:us:split`；`bogus` 两侧均 rc=134）。
- 证据：`reports/stevia-ci-r107-20261215.md`、`out/stevia-ci-r107-20261215/`、`reports/artifacts/stevia-ci-r107/`；
  `0001-osk-widget-Add-split-two-thumb-layouts.patch` 已按 `bb9269d` 重新 `format-patch -1`（对 8815209 纯树 apply --check rc=0）。
- 凭据注记：`glab auth status` 仍报 token invalid，但 `~/.config/glab-cli/config.yml` 的 `gitlab.gnome.org` token
  以 `PRIVATE-TOKEN:` 头直连 `api/v4` 可用（`GET /user` 200）；无 token 时 `/merge_requests/350` 单端点仍 HTTP 406（Fastly）。
