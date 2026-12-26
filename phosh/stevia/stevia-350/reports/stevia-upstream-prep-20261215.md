# stevia 分栏（split）上游客稿 — 2026-12-15（r106 lane C）

> 结论先行：**Draft MR 已开** → `https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350`
> （iid **350**，commit `3a2176c7afeb154941a7c785af74d80b47b77b4d`，`Closes: …/issues/72`）。
> 备料：`patches-userland/stevia-split-kbd-upstream-20261215/`（`MR-DESCRIPTION.md` / `SENT.md` /
> `READY.md` / `0001-…patch`）。原始日志：`reports/artifacts/stevia-upstream-20261215/`。
> 查重原始台账：`out/stevia-upstream-20261215/dedup.log`。

## 0 关键数字

| 项 | 读数 |
|---|---|
| 上游 `main`（现取 2026-12-15 11:1x） | `8815209ccd967c4ea34f406e2fd44621f318b724` |
| 上游补丁 | **1 枚 commit** / 1 文件（`0001-osk-widget-Add-split-two-thumb-layouts.patch`，7 文件 +1025/−11） |
| 同题 issue | stevia **#72**（OPEN，guidog 自开，`4. Newcomer`）⇒ 不开新 issue |
| 构建（aarch64 交叉） | `meson setup` rc=0；`ninja` **rc=0 / 0 warning**（128 目标） |
| 单测 | **11/11 rc=0**（aarch64 件 + qemu-aarch64 + `vscreen exec geom-ci` 的 X display） |
| 几何自检 | `check-split-kbd-geometry.py --measured 240 --selftest` ⇒ **PASS**，13 条负控制全红 |
| `git apply --check`（上游 main 纯树） | rc=0（`artifacts/apply-check.log`） |
| MR 描述 | 1 行 / **950 字符**（≤1200、≤30 行），含 `Assisted-by: pi coding agent (LLM)` |
| 私有信息 | `MR-DESCRIPTION.md` 关键词扫描无命中；补丁 diff 无本机路径/机型/编号 |
| 设备 | **零触碰**（本 lane 无 ssh / 无 device-lock） |

## 1 上游贡献要求（逐字摘录）

### 1.1 仓内 `CONTRIBUTING.md`（`git show 8815209:CONTRIBUTING.md`）

- 开头：`# Contributing to Stevia` / `Please make sure to check our [Code of Conduct], for
  interactions in this repository [GNOME's Code of Conduct] also applies.`
- 构建：`## Building` / `For build instructions, see the README.md`
- MR：`## Merge requests` / `Before filing a pull request, run the tests:` →
  `meson test -C _build --print-errorlogs`；`Use descriptive commit messages, see
  <https://wiki.gnome.org/Git/CommitMessages> and check <https://wiki.openstack.org/wiki/GitCommitMessages>
  for good examples.`；`The commits in a merge request should have "recipe" style history rather than
  being a work log.`；`The advantage is that the code stays bisectable and individual bits can be
  cherry-picked or reverted.`；`See our [developer documentation][submitting] for more details.`
- 风格：`### Coding Style` / `For coding style see our [developer documentation][coding-style].`；
  `For internal API documentation as well as notes for layout development see [here][stevia-api].`

### 1.2 `.gitlab-ci/commit-rules.yml`（CI `sanity` 用的硬规则）

```yaml
patterns:
  deny:
    - regex: '^$CI_MERGE_REQUEST_PROJECT_URL/(-/)?merge_requests/$CI_MERGE_REQUEST_IID$'   # 不得含自己 MR 链接
    - regex: '^[^:]+: [a-z]'      # "Commit description in commit message subject should be properly Capitalized. E.g. 'monitor: Avoid crash on unplug'"
    - regex: '^\S*\.(c|h|ui):'    # 前缀不含 .c/.h
    - regex: '([^.]\.|[:,;])\s*$' # 主题行不得以标点结尾
    - regex: '^[A-Z]\S*:'         # "Identifier in commit message subject should start lowercase"
  require:
    - regex: '^[a-z0-9,\.\+\-/#=_]+:'  # "Commit message should start with a lowercase identifier"
```

### 1.3 `.gitlab-ci.yml`（相关 job）

- `sanity`：`ci-fairy check-commits --signed-off-by --junit-xml=…`（⇒ **每枚 commit 必须有
  `Signed-off-by:`**）。
- `check-po`：`.gitlab-ci/check-po` 跑 `intltool-update -m` + `msgfmt -v -c *.po`；POTFILES 漏文件或
  .po 坏都红。
- `check-style.py`（`format-check`，**`allow_failure: true`**）：对 MR diff 的每个 chunk 跑
  uncrustify（`.gitlab-ci/uncrustify.cfg`），有 diff 即红。
- `test-layouts`：改了 `src/layouts/*.json` 或 `src/pos-osk-widget.c` 会触发
  `tools/screenshot-all-layouts.py`（CI 里 phoc 截图）。
- 公共变量：`COMMON_BUILD_OPTS: --werror -Db_coverage=true -Dprefix=/usr`（⇒ **要 `--werror` 干净**）。

### 1.4 `dev.phosh.mobi/docs/development/submitting/`（CONTRIBUTING 的 `[submitting]` 指针）

- `Each merge request consists of one or more git commits. The commits should be in a recipe style
  order (rather than a work log).` / `If you are contributing a code change make sure that each
  commit compiles.`
- commit 模板：`identifier: Summary of the changes` + 空行 + 正文 wrap 80 +
  `Closes: https://repo.example.com/…/1234` + `Signed-off-by: <youremail@example.com>`。
- `Helps:` / `Fixes:` 用法；`Developer's Certificate of Origin 1.1` 原文（`Signed-off-by:` 即接受 DCO）。
- 更新 MR：`push your changes to the same branch… Keep using the existing merge request; don't create
  a new one.` / `add a new comment … Use a changelog-style summary (v2, v3, etc.)`。

### 1.5 `GenAI` 政策（`phosh-dev-site` PR #15 `contributing-guidelines.md`，逐字）

- `1. All genAI usage in any form must be disclosed. You must state the tool you used (e.g. Claude
  Code, Cursor, Amp, ChatGPT) along with the extent that the work was AI-assisted. Add Assisted-by:
  lines to the relevant commits and the merge request description.`
- `2. The human-in-the-loop must fully understand the contributed code.`
- `3. Issues and discussions can use AI assistance but must have a full human-in-the-loop.`
- `4. No AI-generated media is allowed (images, videos, audio, etc.).`
- `5. You must be certain that the contributed code can be distributed under the projects license.`

### 1.6 落点 5 问（按技能 §1，答案已进 MR 首段）

1. **落点**：stevia 的 `osk-widget`（布局几何）+ `layouts/`（数据）。`#72` 是 guidog 在 **stevia**
   自己开的 split 布局需求（「isolated project」），不是 phosh/phoc/p-m-s/gmobile。
2. **为什么**：宽屏平板/手机横屏时不用把手指伸到屏幕正中（#72 原话）。
3. **复用了什么**：既有 `PosOskKey`（`pos_osk_key_set_box`/`get_box`/`get_width`）、
   `parse_layout`/`parse_row`/`parse_layers`、`pos_osk_widget_locate_key`、
   `pos_osk_widget_size_allocate`、`insert_xkb_layout`/`insert_osk`（`pos-input-surface.c`）、
   `g_resources_lookup_data`；没有新增外部依赖、没有新 GSettings key。
4. **长度**：1 行 / 950 字符 / ≤30 行。
5. **人工过一遍**：删掉自造术语与四级标题；无本机私有信息。

## 2 查重（`upstream-pr-etiquette` §1.6 硬门）

**通道**：gitlab.gnome.org 从本机 IP HTTPS **全站 406**（见 §6.1），API 不可用 ⇒ 用 `web_fetch`
渲染 GitLab 搜索页（外网出口），`state=all`、时间不限、issue+MR 两边、5 组同义词、4 个邻近仓。
完整台账见 `out/stevia-upstream-20261215/dedup.log`；要点：

| 面 | 检索 | 命中 | 判读 |
|---|---|---|---|
| stevia MR | `split` / `thumb` / `stagger` / `two` / `layout` / `portrait` | 4 / 0 / 0 / 8 / 70 / 2 | 全无关（`split` 命中的 !68 是 "Split completer selection…" 类名） |
| stevia issue | `split` | **2** → **#72 "Split layouts in landscape"**、#122 speech | **同题 = #72** |
| stevia issue | `thumb` / `landscape` | 0 / 3（#72、#82、#52） | 仅 #72 相关 |
| phosh / phoc / p-m-s | `split keyboard` / `split` | 0 / 0 / 1（#107 共享库拆分，无关） | 无邻近实现 |
| squeekboard | 网页搜索 | **#374 "Split keyboard layout"**（2023，OPEN） | 上一代 OSK 的历史需求；dcz 当时要「layout language 设计提案」；本 MR 不提（保持短） |

**#72 原文**（2025-11-20，guidog）：
> For wider tablets being able to split the keyboard into a left and right half would be nice so one
> doesn't have to reach so far into the center of the screen. See e.g. https://ruhr.social/@awai@fosstodon.org/115050383404653305

**guidog 同日评论**：
> We deliberately don't make that any simpler as there's squeekboard for that and our aim is good out
> of the box experience rather than configurability. … Making split layouts work for everyone out of
> the box is a nice, isolated project.

⇒ 按 §1.6 **不开新 issue**；commit `Closes: https://gitlab.gnome.org/World/Phosh/stevia/-/issues/72`；
MR 描述里明说「现在是从布局菜单选（`English (US) (Split)`），不是自动切 —— 若你要自动切请说」，
把「out of the box」这个口径留给维护者裁。

## 3 从 13 枚本地补丁里剥离出「只含 split」

基线 = `~/elden-cache/wt/stevia-rebase-20261202`（v0.59.0 `810aba7` + 13 枚本地补丁，清单见
`patches-userland/stevia-059-rebase-20261202/README.md`）。split 改动 = 该目录 0001+0002。

**做了哪些切**（工作树 = `~/elden-cache/trees/active/stevia-upstream-20261215`，`tree-lease take …
--sha 8815209`，原工作树未提交改动**未碰**）：

| 动作 | 原因 |
|---|---|
| **不取** `po/zh_CN.po` 的 `msgid "space"` 翻译 | 翻译归译者/上游 l10n；本地 zh_CN.po 是补丁 07 引入的（上游 main 的 zh_CN.po 内容不同，硬套会冲突）|
| **不取** 任何其余 12 枚本地补丁（terminal/keypad/rime/po/编环境/ime-activate 等） | 与 split 无关；上游补丁里 0 依赖 |
| 删注释里 `.pi/plans/…草案.md` 路径 | 本机私有路径，不得进上游 |
| 补 `po/POTFILES.in` += `src/pos-osk-widget.c` | 新加 `_("space")` 后 `intltool-update -m`（CI `check-po`）会红 |
| 改 `tests/test-load-layouts.c` | 上游单测对每个 `layouts/*.json` 做 `gnome_xkb_info_get_layout_info(<basename>)` → `us-split` 不是 xkb 布局名，**不改必红**（本地树没跑过上游单测所以 v3 时没发现）。改成：剥 `-split` 后缀取 xkb id，并用文件 basename 作为要加载的 JSON、`variant=NULL` |
| uncrustify 对**新代码**的重排（`render_hint` 续行、`gdk_display_get_monitor_at_window` 换行、if/else 去花括号、一处分隔注释缩进） | `check-style.py` 会要求；见 §7.2 残留 |
| `#include <glib/gi18n-lib.h>` 放到 `<pango/pangocairo.h>` 之后 | 与 `pos-input-surface.c` 同位置 |

**没进上游补丁的本地构建 delta**：上游 `meson.build:133` 要 `libsoup-3.0 >= 3.6.6`，本机 sysroot 只有
3.6.5 ⇒ 在**工作树**改 `>= 3.6.5`（未提交，与本地补丁 10 同一行）；上游补丁**不含**这一行。

**commit**：`3a2176c osk-widget: Add split (two thumb) layouts` — 7 文件 +1025/−11
（`po/POTFILES.in`、`src/layouts/meson.build`、`src/layouts/us-split.json`、`src/phosh-osk-stevia.gresources.xml`、
`src/pos-input-surface.c`、`src/pos-osk-widget.c`、`tests/test-load-layouts.c`）；
trailer：`Closes: …/issues/72` + `Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>` +
`Assisted-by: pi coding agent (LLM)`。规则核对（§1.2）：前缀小写 `osk-widget`、主题首词大写 `Add`、
无句末标点、`< 80` 列、无 `.c:`、无本 MR 链接 ✓。

## 4 构建 / 单测 / 自检（读数）

```console
$ slots run y700-elden:stevia-upstream-20261215 --jobs 8 --mb 4000 -- meson setup --wipe \
    --cross-file build/sync-stevia-20261129/cross-aarch64-stevia.ini \
    -Dtests=true -Dgtk_doc=false -Dman=false -Dbuildtype=debugoptimized \
    out/stevia-upstream-20261215/_build ~/elden-cache/trees/active/stevia-upstream-20261215
→ rc=0（log: artifacts/meson-setup.log）

$ slots run … -- ninja -C out/stevia-upstream-20261215/_build
→ [128/128] Linking target src/phosh-osk-stevia   rc=0，warning: 0（artifacts/ninja-build.log）

$ vscreen exec geom-ci -- env QEMU_LD_PREFIX=out/sysroot-sid-arm64 GSETTINGS_BACKEND=memory \
    GSETTINGS_SCHEMA_DIR=out/stevia-upstream-20261215/_build/data NO_AT_BRIDGE=1 \
    bash -c 'cd out/stevia-upstream-20261215/_build && qemu-aarch64 tests/test-…'
→ 11/11 rc=0（clipboard-manager / completer / completer-base / completer-hunspell / completers /
  emoji-db / input-surface / load-layouts / osk-widget / size-manager / vk-driver；
  log: artifacts/meson-test.log；其中 load-layouts 末尾 `# Loading layout us-split` → `ok 1`）

$ python3 scripts/check-split-kbd-geometry.py \
    --layout <树>/src/layouts/us-split.json --src <树>/src/pos-osk-widget.c \
    --measured 240 --selftest
→ u=53 half=285 gap=419 (41.4%) … selftest: 6 几何负控制全红 / PASS（artifacts/geometry-selftest.log）
```

### 4.1 `test-load-layouts` 的红与绿（值得记）

第一次跑 `tests/test-load-layouts` 在 `us-split` 挂：`gnome_xkb_info_get_layout_info(xkbinfo,"us-split",…)`
返回 FALSE。第二次我把 `layout` 参数也换成 basename，结果 `ch+fr` 挂（`set_layout` 的 path 规则是
`layout + "+" + variant`，`ch+fr` + variant `fr` 拼成 `ch+fr+fr.json`）。最终形态：xkb id 用剥后缀
的 `us`，JSON basename 用 `us-split`，split 布局 `variant=NULL`（它没有 xkb variant）。改后 11/11 绿。

### 4.2 上游要求 `--werror` 与 CI `test-layouts`

- 本地没有 `-Dwerror=true`（交叉 sysroot 的修复版本可能引入无关 warning）；`ninja` 实测 **0 warning**。
- `test-layouts` job（phoc + `screenshot-all-layouts.py`）本地无 phosh/phoc 会话，**未跑**；
  该 job 会在 MR CI 里自动跑（改了 `src/layouts/*.json` + `src/pos-osk-widget.c` 会触发）。
- `check-po`：`intltool-update` 本地未装（sysroot 无 intltool）；已按脚本逻辑人工补 `POTFILES.in`。
- `sanity`：`ci-fairy` 本地无；已按 §1.2 逐条核对 trailer 与主题规则。

## 5 备料（`patches-userland/stevia-split-kbd-upstream-20261215/`）

| 文件 | 说明 |
|---|---|
| `0001-osk-widget-Add-split-two-thumb-layouts.patch` | `git format-patch -1`，对上游 `main` 纯树 `git apply --check` rc=0 |
| `MR-DESCRIPTION.md` | **1 行 / 950 字符**（含尾换行）；sha256 `8f5dd83c…1c9055`；含 `Assisted-by:` 尾句；无私有信息 |
| `MR-DESCRIPTION-multiline.md` | 多行分段版（供网路可用时 `glab mr update 350 -d` 升级） |
| `SENT.md` | URL / iid 350 / 时间 / commit sha / 回读与读不到的部分 |
| `READY.md` | 精确卡点（406、Fastly CAPTCHA、push option 禁换行）＋已做步骤＋网路可用后两步命令＋回滚 |

## 6 实发与回读

### 6.1 通道（实测）

- `git ls-remote https://gitlab.gnome.org/…` → `fatal: … error: 406`；`glab api` → `HTTP 406`；
  `curl` 对 `api/v4/version`、`/-/merge_requests`、`/users/sign_in` 三路径都 **406 / 0 字节**
  ⇒ GitLab API + 网页 + 自建 fork 全走不了。
- SSH 正常：`ssh -T git@gitlab.gnome.org` → `Welcome to GitLab, @xuqianhui1001!`；
  `git ls-remote git@gitlab.gnome.org:World/Phosh/stevia.git` 取到 main `8815209`；
  fork `xuqianhui1001/stevia` 已存在（2026-11-29 推过 !344 的分支）。
- ⇒ 唯一写入通道 = `git push` + **push options**。`merge_request.description` 的 option 值 git 禁换行
  （实测 `fatal: 推送选项不能有换行符`）⇒ 描述只能单行（已由超级会话裁定走单行版）。

### 6.2 推送与建 MR（一次成功，未反复试错）

```console
$ cd ~/elden-cache/trees/active/stevia-upstream-20261215
$ DESC=$(cat …/MR-DESCRIPTION.md); DESC=${DESC%$'\n'}
$ git push git@gitlab.gnome.org:xuqianhui1001/stevia.git HEAD:refs/heads/osk-split-layouts \
    -o merge_request.create -o merge_request.draft \
    -o merge_request.target_project=World/Phosh/stevia -o merge_request.target=main \
    -o "merge_request.title=Draft: osk-widget: Add split (two thumb) layouts" \
    -o "merge_request.description=$DESC"
remote:
remote: View merge request for osk-split-layouts:
remote:   https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350
remote:
 * [new branch]      HEAD -> osk-split-layouts
```

### 6.3 回读（能读到的，如实）

| 项 | 读数 | 手段 |
|---|---|---|
| MR 存在 + head | `3a2176c7afeb154941a7c785af74d80b47b77b4d refs/merge-requests/350/head`（= 本地 commit） | SSH `ls-remote`（`artifacts/git-ls-remote.log`） |
| merge ref | `6a41e0cb7923a1d15c9f3a8054baeb6afe792c3e refs/merge-requests/350/merge` | 同上 |
| fork 分支 | `3a2176c7…77b4d refs/heads/osk-split-layouts` | 同上 |
| MR diff | 与本地 commit 同源（us-split.json 540 行、`insert_xkb_split_layout`、`split_marker_key`、`tests/test-load-layouts.c` 改动均在） | `web_fetch …/merge_requests/350.diff`（Exa） |
| **MR 标题/描述文字** | **未读回**：MR 页面被 **Fastly CAPTCHA** 拦（AnySearch/Tavily/Exa/Firefox 都失败）；API 406 | — |
| 描述 sha（本地） | `8f5dd83c0b1775a7bf7ff438e04f5b8ea6cd1d153214540ee34b88b65f1c9055` | `artifacts/mr-description-sha.log` |

> 按超级会话口径：读不回的部分如实注明，**以 push 输出为准，不伪造回读**；描述文字最终以 MR 页面为准，
> 网路可用时用 `READY.md` 的 `glab mr view 350 --output json` 补一次逐字节比对（预期与
> `MR-DESCRIPTION.md` 去掉尾换行后相同）。

## 7 未测面 / 残余风险

1. **CI 状态未知**（406 读不到）。风险点按 §4.2 逐条列了本地对应检查；最可能红的是 `check-po`
   （本地无 intltool）或 `format-check`（`allow_failure: true`）。
2. **`format-check` 残留**：`check-style.py --dry-run` 仍提示 `PosOskWidgetLayout` /
   `PosOskWidgetKeyboardLayer` 两个 typedef 的字段对齐要收窄（`char    *name;` 形态）。它对**上游既有行**
   也提同样的改法（因为 `-U0 --function-context` 的 chunk 覆盖整个 typedef）；把上游无关行卷进 diff
   不划算，故**未改**（保留仓内宽对齐）。该 job `allow_failure: true`。
3. **布局菜单 vs 自动切**：#72 维护者口径是「out of the box」；本 MR 是**布局菜单里多一项**
   （`English (US) (Split)`），不自动切。已在描述末段点明并把选择权交回维护者；若维护者要求自动切，
   改动点 = `insert_xkb_split_layout()` + 可能的 GSettings（新 key 需进 `data/*.gschema.xml`）。
4. **只有 `us-split.json`**：其它语言布局没有 split 变体（数据驱动，后续照 `us-split.json` 抄即可）。
5. **竖屏分支**（`GdkMonitor` 判方向、`g`/`m` 收紧、`stagger×0.5`）在**真机已验**（v3 报告
   `reports/stevia-split-kbd-v3-20261213.md`），但上游单测只验「能加载 + 能分配」，不校验具体像素。
6. **`_("space")` 新 msgid**：`POTFILES.in` 已补；上游 po 里没有该 msgid 的翻译（由译者补）。
7. **共享构建树**：`~/elden-cache/trees/active/stevia-upstream-20261215` 里 `meson.build` 有一行
   未提交的 build-env delta（`libsoup >= 3.6.5`）；收口可 `tree-lease release stevia-upstream-20261215`。

## 8 复现命令

```console
# 上游 main 现取（SSH）
git ls-remote git@gitlab.gnome.org:World/Phosh/stevia.git refs/heads/main     # 8815209…

# 上游补丁对纯上游树 apply
git -C ~/elden-cache/build/sync-stevia-20261129 archive 8815209 | tar -x -C out/stevia-upstream-20261215/applycheck
( cd out/stevia-upstream-20261215/applycheck && git apply --check …/0001-osk-widget-Add-split-two-thumb-layouts.patch )

# 构 / 测 / 自检（命令全文见 §4 与 out/stevia-upstream-20261215/collect-logs.sh）
bash out/stevia-upstream-20261215/collect-logs.sh

# 几何自检
python3 scripts/check-split-kbd-geometry.py \
  --layout ~/elden-cache/trees/active/stevia-upstream-20261215/src/layouts/us-split.json \
  --src ~/elden-cache/trees/active/stevia-upstream-20261215/src/pos-osk-widget.c \
  --measured 240 --selftest

# MR 存在性与 head（SSH，不依赖 API）
git ls-remote git@gitlab.gnome.org:World/Phosh/stevia.git 'refs/merge-requests/350/*'

# 门
bash .pi/plans/2026-12-15-r106/gate.sh --lane c
```

## 9 指针

- MR：https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350 ｜ 同题 issue #72
- 备料：`patches-userland/stevia-split-kbd-upstream-20261215/`（`MR-DESCRIPTION.md` / `SENT.md` / `READY.md` /
  `0001-osk-widget-Add-split-two-thumb-layouts.patch`）
- 原始日志：`reports/artifacts/stevia-upstream-20261215/`（`ls-remote.log` = 首次 406 记录；
  `git-ls-remote.log`、`meson-setup.log`、`ninja-build.log`、`meson-test.log`、`geometry-selftest.log`、
  `build-summary.log`、`commit.log`、`apply-check.log`、`mr-description-sha.log`）
- 前序：`patches-userland/stevia-split-kbd-20261213/README.md`、`reports/stevia-split-kbd-v3-20261213.md`、
  `reports/stevia-split-kbd-20261213.md`（只读，未改）
- 查重台账：`out/stevia-upstream-20261215/dedup.log`
- 规则源：`CONTRIBUTING.md` / `.gitlab-ci/commit-rules.yml` / `.gitlab-ci/check-po` /
  `.gitlab-ci/check-style.py`（均在 `8815209` 树上）；`dev.phosh.mobi/docs/development/submitting/`；
  `codeberg.org/Phosh/phosh-dev-site/pulls/15`（GenAI 政策原文）
