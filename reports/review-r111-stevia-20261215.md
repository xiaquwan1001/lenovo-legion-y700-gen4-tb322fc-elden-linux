# 独立复核 — r111 lane B · STEVIA-MR350-REPLY（2026-12-15 19:0x +08:00）

> 复核对象：`.pi/plans/2026-12-15-r111.md` §1 lane B 表「验收判据（gate）」①–⑦。
> 产出方报告：`reports/stevia-mr350-r111-20261215.md`；回执 `reports/artifacts/r111/STEVIA-MR350-REPLY/receipt.md`。
> 本复核**只写** `reports/review-r111-stevia-20261215.md` 与 `reports/artifacts/review-r111-stevia-20261215/**`；
> 未改 worker 产物/补丁/源码/主仓台账，未 git commit/push，未重发 MR 回帖，未碰设备。
> 结论先行：**整体 PASS（OK with notes）**，7 条判据全过；4 条 P2（报告/数据/表述类小问题，均不阻塞）。

## 0 复核方法（独立重跑，不照抄 worker 自述）

| 我做了什么 | 我的证据 |
|---|---|
| 直接读 `api-fresh/notes.json`+`discussions.json`（动手前抓取）与 `api-final/*`（终态），逐 note 对表报告 §2 | `checks-summary.log`、下文 §1 |
| `git -C out/.../stevia show 8815209:src/pos-input-surface.c` / `tools/screenshot-all-layouts.py` 核上游 `test_layout` | 下文 §2 |
| 逐枚 `git show 887cee2 / 0690e08 / d9e43aa`、grep 基类/派生类 vfunc | 下文 §3 |
| 自建只读树（`git archive 8815209` → `applytree/`）逐枚 `git apply --check` + `apply`，再 `diff -r` 对 clone HEAD | `patch-apply-repro.log`（结果：**逐字节一致**） |
| **自己跑** 12 个 aarch64 测试二进制（qemu-aarch64 + vscreen geom-ci + `MALLOC_PERTURB_=125`） | `rerun-tests.log`（12/12 rc=0，30 `ok` / 0 `not ok`）；`checks-summary.log` |
| **自己跑** scratch harness（`POS_TEST_LAYOUT=us/us-split/bogus`） | `rerun-harness.log`（rc=0 / rc=0 / **rc=134**） |
| **自己重跑** `check-style.py --sha 8815209 --dry-run` | `checks-summary.log`（rc=0） |
| **自己现查** `git ls-remote`（fork 分支、upstream MR head、upstream main） | `checks-summary.log`（三处与报告一致） |
| 负对照 3 组 | `negative-controls.log` |
| 主仓 `git status`/mtime 归属核对、凭据 grep | `checks-summary.log` |

## 1 判据逐条判定

### ① 报告含 MR 现态 + 全部 guido 评论/inline 逐条映射 — **PASS**

我直接解析 `api-fresh/notes.json`（6 条）得到的**全部 guidog note**，与报告 §2 表逐一对上：

| note | 类型/位置 | 时间(UTC) | 报告 §2 行 | 我的核验 |
|---|---|---|---|---|
| 2966574 | DiffNote `src/pos-input-surface.c:1608`，正文 `` `test_` ? `` | 07:47:37.074Z | 行 1 | ✓ 处置=保留+helper 改名+解释，回帖 2966723 |
| 2966575 | DiscussionNote 总评（设计/派生类 + fixes·prep·feature 拆分 + tests） | 07:47:37.248Z | 行 2 | ✓ 处置=派生类 + 三提交 + 补测，回帖 2966724 |
| 2966664 | DiffNote `src/layouts/us-split.json:172`，正文 "That's not how such keys are added. See !351" | 09:30:44.303Z | 行 3 | ✓ 处置=照 !351 改 key 对象，回帖 2966725 |
| 2966576 | **system** "left review comments" | 07:47:37.425Z | 行 4 | ✓ 归类为系统 note，无需回帖 |

- 无漏评论：`api-fresh/notes.json` 中 hex 外仅剩 2 条 xuqianhui1001 系统 note（04:21 added commit / changed description），非评审意见。
- 报告 §0「guido 4 条（3 review + 1 system）」= 我数出的 4 条 guidog note，一致。
- 终态 `api-final/discussions.json`：3 条 guido 非系统 thread 各有一条 xuqianhui1001 回复（2966723/2966724/2966725，10:38:09–11Z，`api-fresh/reply-*.json` 正文在案）；`resolved=false` 属正常（应由 reviewer resolve）。
- MR 现态（`api-final/mr350.json`）：`iid=350 / project_id=19269 / source_project_id=41784 / source_branch=osk-split-layouts / target_branch=main / state=opened / draft=true / sha=d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c / has_conflicts=false`，与报告 §0/§7 一致。
- 09:30Z 新评论确实存在（`api/notes.json` 17:30 快照只有 5 条、无 2966664 ⇒ worker「动手前重抓」的说法成立）。

### ② `test_` 问题明确处置 + 上游证据 — **PASS**（含 1 个行号 P2）

我独立核 `8815209` 纯树（不是 HEAD）：

```
git show 8815209:src/pos-input-surface.c | grep -n 'POS_TEST_LAYOUT\|test_layout'
1602:  const char *test_layout = g_getenv ("POS_TEST_LAYOUT");
1606:  if (test_layout) {
1607:    PosOskWidget *osk_widget = insert_xkb_layout (self, "xkb", test_layout);
git show 8815209:tools/screenshot-all-layouts.py | grep -n POS_TEST_LAYOUT
76:                POS_TEST_LAYOUT=layout,
```

- 报告的论断（`POS_TEST_LAYOUT`/`test_layout` 是上游既有钩子、`screenshot-all-layouts.py:76` 会设它）**完全属实**。
- HEAD 落地：`insert_test_layout()`（`src/pos-input-surface.c:2215` 注释起、函数 `2226–2248`）只对 `-split` 后缀取 base 布局并返回 `xkb:<base>:split` widget，其余 basename 原样走 `insert_xkb_layout()`；`:1588` 前置声明、`:1604` `test_layout`、`:1608-1609` 调用位置均与报告一致。
- 我实跑 harness 复现报告 §3 三行表：`us`→rc=0 / visible `xkb:us`；`us-split`→rc=0 / visible `xkb:us:split` / display `英语（美国） (Split)` / osks=2；`bogus`→rc=134（Handy-CRITICAL abort，错误路径未削弱）。逐字一致。
- 处置形态（保留上游钩子 + 解释 + helper 改名）落在 gate 允许的「改名或解释+证据」面内。

### ③ 设计问题有结论并落到代码（派生类隔离、基类无 split 特判）— **PASS**

- `grep -n 'split\|SPLIT' src/pos-osk-widget.c src/pos-osk-widget.h` → **只有** `src/pos-osk-widget.c:1901 parts = g_strsplit (self->layout.locale, "-", -1)`（locale 语法，非 split 键盘逻辑）。基类无 `us-split`/`cluster`/`stagger` 特判（`grep` 仅命中 GtkBorder margin 的既有代码）。
- 基类开放 5 个 vfunc（`src/pos-osk-widget.h:44-56` `parse_layout_extras / parse_row / allocate_keys / locate_key / get_key_scale` + `padding[4]`），调用点全是 dispatch：`pos-osk-widget.c:546`（parse_rows→parse_row）、`:694`（parse_layout_extras）、`:888`（locate_key）、`:1451`（get_key_scale）、`:1519`（size_allocate→allocate_keys），`class_init` 在 `:1613-1618` 赋默认实现。
- 派生类 `src/pos-osk-split-widget.c`：`G_DEFINE_TYPE (PosOskSplitWidget, pos_osk_split_widget, POS_TYPE_OSK_WIDGET)`（:35），`class_init:367-375` 覆盖全部 5 个 vfunc；`allocate_keys:354` 放不下时回退 `parent_class->allocate_keys`。
- 数据侧：`us-split.json` 顶层 `"split": {"margin": 12, "gap": 5, "stagger": [0, 0.5, 0, 0]}` + 行内 `null` 分簇标记（16 个），功能键为 JSON key 对象（shift/backspace/menu/enter/`123`/`={<`/`ABC`），与 !351 形状一致（我对比 `git show origin/mr351:src/layouts/us.json`：`use: toggle/layer: layer-caps/icon: keyboard-shift-filled-symbolic`、`use: delete/symbol: KEY_BACKSPACE/icon: edit-clear-symbolic`、`symbol: KEY_ENTER/icon: keyboard-enter-symbolic/style: return` 均同形）。
- `@...@` marker 已彻底移除：`grep 'split_marker_key\|@enter@\|@backspace@\|@shift@'` 在 `pos-osk-split-widget.c` 与 `us-split.json` 0 命中；`git diff 8815209..HEAD --stat -- po/POTFILES.in` 空；split widget 无 `gi18n` 引用。与报告 §2 行 3 一致。

### ④ 拆分结构（fixes/prep/feature）+ patch 可复核 — **PASS**

- `git log --format='%H %s' 8815209..HEAD` → 恰好 3 枚：`887cee2` (fixes NULL symbol) → `0690e08` (prep derivable) → `d9e43aa` (feature split + `Closes: …/issues/72`)，每枚带 `Signed-off-by` + `Assisted-by: pi coding agent (LLM)`。
- 拆分要点属实：prep 只动 `pos-osk-widget.{c,h}`、新增 `pos-osk-widget-priv.h`、改 `tests/test-osk-widget.c` 1 处调用；`_build`/`prep-build`/`fixes-build` 的 `build.ninja` 里 `split-widget` 命中数 = 55 / **0** / **0** ⇒ 前两枚提交确实不含 feature，且各自构建过（`prep-tests.log`/`fixes-test.log` 尾 rc=0）。
- **patch 保真（我自己复现）**：对 `git archive 8815209` 纯树逐枚 `git apply --check`+`apply` → 三枚 rc=0；再把结果树 `diff -r` 与 clone HEAD（`d9e43aa`）对比 → **无差异（diff-rc=0）**，无漏文件、无多余改动。见 `patch-apply-repro.log`。
- 历史叙述自洽：`bd76c9c` 对象仍在 clone 中且 `git diff bd76c9c d9e43aa --stat` = 仅 `tests/test-osk-widget.c +3`（即把 CI 失败的测试终止符并入 fixes 的 fixup），与报告 §5/§6 的「中间态 → autosquash → d9e43aa」完全吻合。
- 分支可复核：`lsremote-after-push*.log` 记 `bb9269d→bd76c9c→d9e43aa` 两次 forced update；我现查 `git ls-remote` 复核：
  - fork `refs/heads/osk-split-layouts` = `d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c`
  - upstream `refs/merge-requests/350/head` = `d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c`

### ⑤ 测试新增并实跑（含失败前后对照）— **PASS**（我亲自重跑）

- **我自己跑的**（`rerun-tests.log`）：12 个 test 二进制全 **rc=0**，TAP `ok` 30 条 / `not ok` 0 条；
  `test-osk-split-widget` 1..6 全 ok，实测打印 `Row 0..3 max gap 606.0 / 553.0 / 606.0 / 616.0`（@SURFACE_WIDTH=1200）—— 与 worker `meson-test-all-perturb.log`、报告 §4/§6 数字**逐项相同**；运行前后二进制 sha256 未变（未污染产物）。
- 构建树与 HEAD 一致：`ninja -C _build -n` → `no work to do`；`git -C stevia status --porcelain` 空 ⇒ 我跑的就是 `d9e43aa` 的产物。
- 覆盖面核对（读 `tests/test-osk-split-widget.c` 全文）：
  - `is-derived`：`g_type_is_a(POS_TYPE_OSK_SPLIT_WIDGET, POS_TYPE_OSK_WIDGET)` + 5 个 vfunc 指针 plain≠split；
  - `layout-geometry`：4 行、`key_width == key_height`、每行 max gap ≥ 0.25*宽、a 行错落（`0 < Δx < key_width` 且 `Δy > 0`）、`locate_key` 盒内命中与中间空带 == NULL、功能键属性（shift=toggle/CAPS/icon、menu=MENU、space label、backspace=DELETE、enter=KEY）、键盒不越界；
  - `switch-layer`：NORMAL/CAPS/SYMBOLS/SYMBOLS2 + CAPS 下 `locate_key` 命中 `Q`；
  - `symbols`：`g_strv_contains(q/p/space)`（回归 NULL symbol 修复在 split 路径同样成立）；
  - `fallback`：400×100 时 `key_height == 50`（默认）且 gap < 0.25*400；
  - `plain-layout`：普通 `us` 仍走基类网格（gap < 1.0、`key_width != key_height`）。
  - `tests/test-load-layouts.c`：`-split` 布局用 `pos_osk_split_widget_new` 实例化并加载（我跑的日志里有 `# Loading layout us-split` → ok 1）。
- 失败前后对照（我核过原文）：
  - 中间态 CI #1165958：`api-fresh/job-7533020-trace.log:1352/1356` `not ok /pos/osk-widget/symbols_without_symbol - … test-osk-widget.c:175: 'symbols[2]' should be NULL` + `Bail out!`（SIGABRT）；`job-7533021-trace.log:1401/1433` `AddressSanitizer: heap-buffer-overflow … test-osk-widget.c:175`；
  - 修复后 CI #1165969：`job-7533104-trace.log:1342-1343` **`Ok: 78` / `Fail: 0`**，且 `76/78 phosh-osk-stevia:test-osk-split-widget OK 0.10s`；
  - 本地早失败：`test-split-1.log`（早期版 `layout-geometry` 因 Gtk-FATAL-CRITICAL 中止）→ `test-split-3.log` 通过。
- 负对照没做的一项已在 `negative-controls.log` 写明 SKIP 理由（未做源码扰动重编：改源树超 review 写面 + 需重跑 cross 构建）。

### ⑥ 回帖/推送回读（URL/note id/sha/pipeline）落盘 — **PASS**

- `api-final/notes.json`：3 条回帖 note id `2966723/2966724/2966725` 作者 `xuqianhui1001`、时间 10:38:09–11Z，正文与 `patches-userland/stevia-split-kbd-r111-20261215/REPLY-*.md` 对应；此后只有系统 note（10:45:46 "added 3 commits"），**无新 guido 评论**。
- MR 描述：`mr-put.log` = `put_http=200`；`api-final/mr350.json.description` 1159 字符 / 18 行 == 本地 `MR-DESCRIPTION.md` 去尾换行（我算的本地 1160 字符 / 18 行、sha256 前缀 `010458dc` 与 SENT.md 一致）。
- pipeline：`api-final/pipe1165969.json` = `success`，`sha=d9e43aa6…`，10:45:46→10:51:16Z；`pipe1165969-jobs.json` 10 个 job：9 success（含 `test-layouts` #7533107、`test:native-debian-forky` #7533104、`format-check` #7533109、`asan-…` #7533105）+ 1 failed（`build:native-alpinelinux-edge` #7533102，`allow_failure=true`）。
- trace 原文核过：`job-7533107-trace.log:2234` `Screenshotting layout 'us-split' at '_build/screenshots/360x720@1/us-split.png'` + `:2312 Job succeeded`；`job-7533109-trace.log` 尾 `Job succeeded`。
- 我现查 `git ls-remote`（两处 head + upstream main 未动）与 worker 记录一致（见 ④）。

### ⑦ 零越界（不改上游 default、不碰其他 MR、写面白名单、无 token 泄漏）— **PASS**

- 上游 `refs/heads/main` = `8815209ccd967c4ea34f406e2fd44621f318b724`（我现查）⇒ default 分支未动；只动了 fork `osk-split-layouts` + 自己 MR 的 3 条 discussion 回复 + 描述 PUT。
- 其他 MR：产物里对 !351 只有只读痕迹（`api-fresh/mr351/{mr,notes,changes,discussions}.json`、clone 的 `refs/remotes/origin/mr351`、`git ls-remote refs/merge-requests/350/*`）；MR 350 的 notes 只有本 MR 3 条回复，无越界回帖迹象。
- 主仓写面：`git status --porcelain` 18 项，worker 写面内的是 `patches-userland/stevia-split-kbd-r111-20261215/`、`reports/stevia-mr350-r111-20261215.md`、`reports/artifacts/stevia-r111-20261215/`、`reports/artifacts/r111/`（`out/` 被 gitignore）；`patches-userland/stevia-split-kbd-upstream-20261215/` mtime 11:42–12:28（未改）。
  `TASKS/README.md`、`TASKS/next/T133.md`、`versions/bot-review-sent-mids.tsv` 的 mtime = **19:00**（父会话收口，晚于 worker 18:58 收尾，且 T133 新行同时引用本复核文件）⇒ 归属父会话，**非 worker 越界**。
- 敏感串：`grep -rIlE 'glpat|PRIVATE-TOKEN|runners_token|ggop'` 在 worker 产物命中 3 处，全是**扫描口径的文字说明**（报告 :187、receipt :28、SENT :41/:58），无真实凭据；`glpat-…`/`GR1348941…` 形态 0 命中；`api-*` JSON 无 `token/secret/password` 键。
- 设备：产物与日志无设备侧命令；`ssh` 字样只出现在 git push（`git@gitlab.gnome.org`）与报告「无 ssh」表述。

## 2 Finding（P2，全部 report-only，不阻塞）

| # | 级别 | 问题 | 位置 | 证据 | 最小修法 |
|---|---|---|---|---|---|
| 1 | P2 | fixes 提交 numstat 写错：报告写 `src/pos-osk-widget.c +3/−1`、`tests/test-osk-widget.c +33`；实际是 **`+2/−1`**、**`+34/−0`** | `reports/stevia-mr350-r111-20261215.md` §5 表行 1 | `git show --numstat 887cee2` → `2 1 src/pos-osk-widget.c` / `34 0 tests/test-osk-widget.c` | 改两个数字（`+2/−1`、`+34`） |
| 2 | P2 | 「阻塞 job 全绿，含 `test-layouts` 与 `format-check`」表述不准：`format-check`、`asan-test-native-debian-forky` 在 CI 是 **`allow_failure=true`**（非阻塞），报告只把 alpine 标了 allow_failure | 报告 §0/§7、`SENT.md` pipeline 表 | `api-final/pipe1165969-jobs.json`：7533109 `allow_failure=True`、7533105 `allow_failure=True`、7533102 `allow_failure=True` | 把「阻塞 job 全绿」改成「非 allow_failure job 全绿（test-layouts、test:native-debian-forky 等）；format-check/asan 为 allow_failure 但亦 success」 |
| 3 | P2 | 几何数字/断言准确，但 `us-split.json` 的空格键仍未取 !351 形状：用 `{"symbol":" ","label":"space","width":2.0,"style":"space"}`，而 !351 `us.json` 是 `[" "]`（基类 `get_key()` 对 `" "` 会标 `label = self->display_name` 且 `width 2.0/expand`）⇒ 空格键显示硬编码英文 `space`、失本地化 | `src/layouts/us-split.json`（4 个 level 各 2 枚空格键） | 我对比 `git show 8815209:src/pos-osk-widget.c:525-540`（`get_key`）与 `git show origin/mr351:src/layouts/us.json`（`[" "]`）；worker 报告 §9.2 已自认 | 二选一并在回帖说明：把 `"label": "space"` 换成与 !351 `[" "]` 等价的 key 对象（split 需要 width 2.0，可保留 `"symbol":" "`、`"width":2.0` 但删自定义 `label`，或让 split `parse_row` 对 `" "` 复用基类 `get_key()` 的 `self->display_name`）；至少在回帖里把「空格键标签怎么处理」讲明 |
| 4 | P2 | helper 行号收尾偏差 1 行；`insert_test_layout()` 实际 `2226–2248`（报告写 `:2215-2249`，2215 是注释首行） | 报告 §2 行 1、§3 | `grep -n 'insert_test_layout' src/pos-input-surface.c` → 2215(注释)/2226(定义)；函数 `}` 在 2248 | 改成 `:2215-2248` |

> 另附 2 条**不计 P** 的观察（worker 已在 §9 自述，供父会话决定是否入 `PITFALLS`/`TASKS`）：
> ① `src/pos-osk-widget.h` 用手写可派生类型宏（非 `G_DECLARE_DERIVABLE_TYPE`/`G_DEFINE_TYPE_WITH_PRIVATE`），实例结构体留在新 `pos-osk-widget-priv.h` —— 上游维护者可能要一轮机械重构（§9.3 已自认）。
> ② `scripts/check-split-kbd-geometry.py --selftest` 因重构后源码位置变化 rc=1（`geometry-selftest-2.log`）；该脚本是**本机工具**、不在上游门与 worker 写面内，已正确未改并披露（§9.7）。

## 3 关键数字（我实测/现查，可直接复现）

| 项 | 我的读数 |
|---|---|
| MR head（fork + upstream `refs/merge-requests/350/head`） | `d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c`（`git ls-remote` 19:0x） |
| upstream `main` | `8815209ccd967c4ea34f406e2fd44621f318b724`（未动） |
| 提交 | 3 枚 `887cee2` / `0690e08` / `d9e43aa`（`git log 8815209..HEAD`） |
| 3 patch × 纯树 `8815209` | check rc=0 ×3、apply rc=0 ×3；结果树 `diff -r` vs HEAD = **空** |
| 本地测试（我重跑） | 12/12 rc=0；TAP `ok` 30 / `not ok` 0；`test-osk-split-widget` 1..6 ok；max gap 606/553/606/616 |
| harness（我重跑） | `us` rc=0 `xkb:us`；`us-split` rc=0 `xkb:us:split`；`bogus` rc=134 |
| `check-style.py --sha 8815209 --dry-run`（我重跑） | rc=0 |
| CI | #1165969 `success`，`Ok: 78 / Fail: 0`，`test-layouts` success（trace: `Screenshotting layout 'us-split'` + `Job succeeded`） |
| 回帖 | note 2966723 / 2966724 / 2966725（10:38:09–11Z），`api-final/notes.json` 回读在案 |
| MR 描述 | 1159 字符 / 18 行 == 本地 `MR-DESCRIPTION.md` 去尾换行（本地 1160/18，sha256 前缀 `010458dc`） |
| 负对照 | N1 patch 非基线 rc=1（双向）；N2 `bogus` rc=134；N3 数值断言非空转（N3 的源码扰动项 SKIP，理由已写） |
| 凭据 | 真实凭据 0 命中（命中 3 处均为「扫描口径」文字） |

## 4 复现命令（父会话可原样跑；只读）

```console
# ① 测试（我的口径；输出见 reports/artifacts/review-r111-stevia-20261215/rerun-tests.log）
cd /home/xuqianhui/y700-elden
timeout -k 10 600 vscreen exec geom-ci -- env QEMU_LD_PREFIX=$PWD/out/sysroot-sid-arm64 \
  GSETTINGS_BACKEND=memory GSETTINGS_SCHEMA_DIR=$PWD/out/stevia-mr350-r111-20261215/_build/data \
  NO_AT_BRIDGE=1 G_DEBUG=gc-friendly,fatal-warnings MALLOC_CHECK_=2 MALLOC_PERTURB_=125 \
  bash -c 'cd out/stevia-mr350-r111-20261215/_build && for t in tests/test-*; do [ -x "$t" ] && [ ! -d "$t" ] && { qemu-aarch64 "$t"; echo rc=$?; }; done'

# ② 3 patch 保真（纯树 → 对比 HEAD）
git -C out/stevia-mr350-r111-20261215/stevia archive 8815209 | tar -x -C /tmp/rv111 && cd /tmp/rv111 \
  && git init -q . && git add -A && git -c user.email=r@x -c user.name=r commit -qm base \
  && for p in /home/xuqianhui/y700-elden/patches-userland/stevia-split-kbd-r111-20261215/000*.patch; do \
       git apply --check "$p" && git apply "$p" && git add -A && git -c user.email=r@x -c user.name=r commit -qm x; done \
  && diff -r --exclude=.git /tmp/rv111 /home/xuqianhui/y700-elden/out/stevia-mr350-r111-20261215/stevia

# ③ 远端现态
timeout -k 10 60 git ls-remote git@gitlab.gnome.org:xuqianhui1001/stevia.git refs/heads/osk-split-layouts
timeout -k 10 60 git ls-remote git@gitlab.gnome.org:World/Phosh/stevia.git refs/merge-requests/350/head refs/heads/main

# ④ 风格门
cd out/stevia-mr350-r111-20261215/stevia && python3 .gitlab-ci/check-style.py --sha 8815209ccd967c4ea34f406e2fd44621f318b724 --dry-run
```

## 5 整体结论

**PASS（OK with notes）**。gate ①–⑦ 全部满足，且我**独立重跑**了测试、harness、风格门、patch apply，并现查了远端；
worker 报告的关键数字与我的实测逐一吻合（12/12、6 子测、606/553/606/616、rc=134 阴性对照、`Ok: 78`、`d9e43aa`、三 note id、1159/18 描述）。
无 P0/P1；仅 4 条 P2（报告数字/nit + 1 条数据口径建议，见 §2），可由父会话顺手改或转 `TASKS/next/T133.md` 记一笔，不阻塞收口。
