# GTK !10837 + issue #8610 合规整改（2026-12-26）

> 仅本地产物：未 push、未改 GitLab MR/描述/评论、未删附件、未外发。本主题对设备零写入；
> 设备只读可测性核对结论 = **未上机 / 未证实**（见「设备可测性核对」）。
> 上游：MR <https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10837>（opened，非 Draft），
> issue <https://gitlab.gnome.org/GNOME/gtk/-/issues/8610>（opened，1 note 为我方）。

## 现态（2026-12-26 只读 API 复核，未变）

- MR head = `640a0634a7c3635bd4af5f3980c9a88f60e59967`，`source_project_id=41979`（fork `xuqianhui1001/gtk`，分支
  `fix-entrycompletion-popup-oscillation`），`target_branch=main`（现 `9fae511e77`），`merge_status=unchecked`，
  `has_conflicts=false`，`updated_at=2026-12-09T10:04Z`，**0 条人类 note**（唯一 note `2961501` 是 system）。
- 该 MR 的 pipeline 只在 **fork 项目 41979**：`1162004 / 1162005` = success（`merge_request_event`）；
  `GET /projects/665/merge_requests/10837/pipelines` 也只列这两条。**上游 665 没有该 sha 的 pipeline 属 GNOME
  一惯行为**（同项目其它 fork MR 的 MR pipeline 同样挂在 fork 项目，例如 `!10897`→42289、`!10898`→1275）⇒ 上游合并闸
  由该 MR pipeline 状态判定（`detailed_merge_status` 现为 `unchecked`，因为 head 未变而 GitLab 尚未重算）。
- issue #8610 附件 5 个：`ec_repro.py`、`gtk4.22.4_N11_cellgetsize_vs_measure.log`、`gtk4.22.4_N10_stable.log`、
  **`patch-proposal.diff`（upload `ae1743e3b13c8bea25c5fd1ed80d1602`，违反 CONTRIBUTING「不要往 issue 附 diff/patch」）**、
  `libverification.txt`。

## 4 条政策依据（CONTRIBUTING.md @ main，落盘 `CONTRIBUTING-gtk-main-20261226.md`）

| # | 原文位置 | 要点 | 现状态 |
|---|---|---|---|
| 1 | §AI Contribution Policy / Disclosure（行 295-300） | **Always disclose the use of LLM/GenAI tools when creating an issue or a merge request.** 且 **Do not include trailers like “Co-authored-by:” or “Assisted-by:” in commit messages** | issue/MR/commit 三处**均无披露** ⇒ 需补（MR 描述 + issue 描述/评论；commit 不加 trailer，现无 trailer 是**对的**） |
| 2 | §Submitting patches（行 167） | **Do not attach a diff or a patch file to a GitLab issue.** | issue 附图 `patch-proposal.diff` ⇒ 需删并说明改走 MR |
| 3 | §Commit messages（行 181-225） | 首行一句话 ≤72 列；issue 用 GitLab 关闭语法 `Closes #1234` / `Fixes: …` | 末行 `See: GNOME/gtk#8610` **不是关闭语法**，且 4 段 19 行、最长 76 列 |
| 4 | §Code reviews（行 171-177） | CODEOWNERS 里列出评审人；`gtk/deprecated` 无专属条目 ⇒ 落 `* @matthiasc`（maintainer） | MR 无 reviewer/assignee |

另：GTK 不要求 `Signed-off-by`（main 最近 200 枚提交带 SOB 的 = **0**；CONTRIBUTING 只在「代别人提交」时提 `--signoff`），
故 U10 的 SOB FAIL 不照办；AI policy 也禁止 commit 加 `Assisted-by:`/`Co-authored-by:` trailer。

## 本地整改（/tmp 干净分支，未动仓根 git）

- 干净克隆：`/tmp/gtk10837-rework/repo`（partial clone `gitlab.gnome.org/GNOME/gtk`，`main` = `9fae511e77`）；
  另拉 `640a0634` 核对（`640a0634..origin/main` = **61** 提交，其中触碰 `gtk/deprecated/gtkentrycompletion.c` 的 = **0**）。
- 分支 `fix-entrycompletion-popup-oscillation`（与 fork/MR 同名），基于当前 `origin/main` `9fae511e77`，
  新 commit **`f9e07ddc772ac492bc41133743e87d2445feaae3`**：
  - **代码行零改动**：`git diff 640a0634^..640a0634` 与 `git diff HEAD^..HEAD` 除 `index` 行外逐字相同（`index` 行也相同
    `59f654aa68..18c6dc1c1f`），`git range-diff` 只显示 commit message 差异（见 `range-diff-and-base-check.txt`）。
  - commit message：首行 54 列、正文最长 **72 列**（≤72）、3 段（现象 / 修法 / `Closes #8610`），**无任何 AI trailer**；
    逐行长度见 `commit-message-lengths.txt`。
  - patch：`0001-entrycompletion-use-a-stable-row-height-for-the-popu.patch`（在干净 `9fae511e77` worktree 上
    `git apply --check` rc=0）。
- 草案：
  - `MR-DESC.md`：原描述全文 + 末尾新增 `AI disclosure: …` 段 + `See: GNOME/gtk#8610` → `Closes #8610`
    + 新增「Verification scope」段（数值来自 x86_64 4.22.4 构建；当前分支头只做过编译检查，未链接/未跑，也没做设备测试）。
  - `ISSUE-COMMENT.md`：issue 更正评论（补 AI 披露 + 说明 `patch-proposal.diff` 已删除、补丁改走 !10837，**不贴新 diff**；
    补「4.24.1 仍无数据」段：只拿得到 runtime 库、无开发头/无 gtk4.pc/无 demo、无 patched 构建，且未做设备测试；全篇 ≤72 列）。
  - `ISSUE-DESC.md`：issue 描述全文替换版 = 原文 **去掉** `patch-proposal.diff` 附件行 **+** 加一行 AI 披露（其余逐字未改）。

## 构建 / 静态检查（本机 x86_64，非 chroot）

- 环境：meson 需 ≥1.11（subproject fontconfig 2.19 要求），用 `/tmp/meson111`（`PYTHONPATH=/tmp/meson111`，
  meson 1.12.1）；`subprojects/` 复用 `~/src/gtk10010/subprojects`（已在 `.gitignore` 内，不脏树）。
- 配置：`meson setup build --buildtype=plain -Dwayland-backend=true -Dx11-backend=false -Dbroadway-backend=false
  -Dvulkan=disabled -Dmedia-gstreamer=disabled -Dprint-cpdb=disabled -Dprint-cups=disabled -Dcloudproviders=disabled
  -Dsysprof=disabled -Dtracker=disabled -Dcolord=disabled -Daccesskit=disabled -Dintrospection=disabled
  -Ddocumentation=false -Dman-pages=false -Dbuild-demos=false -Dbuild-testsuite=false -Dbuild-examples=false
  -Dbuild-tests=false -Df16c=disabled -Dpango:build-testsuite=false -Dpango:build-examples=false` → 成功。
- 结果（`build-verification.txt`）：目标文件单独重编 **rc=0、无 warning**；`gtk/libgtk.a.p/*.o` **578/578 全编过**；
  唯一失败是 subproject **pango** 的 `pangofc-fontmap.c:798` 需要 fontconfig ≥2.19 的 `FcSortedFontSet`（本机 2.17.1）
  ⇒ `libgtk-4.so` 链接与运行时复现**未证实**（与本改动无关；4.22.4 的实测数字来自原 issue/MR）。
- 未做：clang-format（本机无 `clang-format` 二进制；.gitlab-ci.yml 的 MR 检查里也没有该 job）、运行时 repro、
  设备侧测试（未上机，见下节）。

## 设备可测性核对（2026-12-26，设备只读；结论：未上机 / 未证实）

设备侧只读探针（TB322FC/elden，Linux 槽 `_b`，内核
`7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，Debian forky/sid）读数：
- 包/库：`libgtk-4-1 4.24.1+ds-1`、`libgtk-4-common 4.24.1+ds-1`、`gir1.2-gtk-4.0 4.24.1+ds-1`；
  `/usr/lib/aarch64-linux-gnu/libgtk-4.so.1 -> libgtk-4.so.1.2400.1`（13,880,240 B，2026-10-04）；
  导出 `gtk_entry_completion_*` **25** 个、`gtk_tree_view_column_cell_get_size` **1** 个，
  `_gtk_entry_completion_resize_popup` **不导出**（0 命中，与改动落在内部函数一致）；`phoc_n=1 phosh_n=1`
  依赖该系统库。
- 开发/测试面：**无** `libgtk-4-dev` / `gtk-4-examples`（`/usr/include/gtk-4.0` 不存在、
  `pkg-config --exists gtk4` **rc=1**）；`gtk4-demo` / `gtk4-demo-application` / `gtk4-widget-factory` /
  `gtk4-builder-tool` / `gtk4-encode-symbolic-svg` 全 **absent**（`/usr/bin` 只有
  `gtk4-update-icon-cache` / `gtk-update-icon-cache`）。

**未上机原因（按优先级）**：
1. 没有 patched `libgtk-4.so` 可部署：本机 x86_64 只编过 578/578 个 gtk 对象，`libgtk-4.so` 链接被 fontconfig
   2.17.1 挡住（subproject pango 需 ≥2.19，见上「构建 / 静态检查」）⇒ 无可用替换件。
2. 设备无 GTK dev 头 / dev 包 / `gtk4.pc`（`pkg-config --exists gtk4` rc=1）/ 测试程序，无法在设备上构建「>10 匹配项 → 测弹窗行高抖动」的
   复现程序（且设备侧编译被项目纪律禁止）。
3. 替换系统 `libgtk-4.so.1` 会影响正在运行的 `phoc`/`phosh`，属核心库替换，不在低风险范围。

**未证实**：`>10 匹配项时 25 px 稳定行高、不再抖动` 无设备读数，宿主也无运行时读数；结论仍只依据原
issue/MR 的 4.22.4 实测数字；改动的上游数值口径也未获维护者确认。GTK 路线对设备 **零写入、零编译**。

**证据路径**：`device/reports/device-tests-atl-gtk-misc-20261226.md` §3（结论见 §0/§6.2）；原始读数
`device/reports/artifacts/device-tests-atl-gtk-misc-20261226/11-probe-gtk-dj.txt`、
`12-probe-partlabels.txt`，探针脚本同目录 `probe-gtk-dj.sh`。

## 门禁 preflight（本地、离线、无 receipt；2026-12-26 重跑）

命令原文见 `preflight-commands.txt`（可复现）；三份日志为本轮重跑结果。

- MR 描述（`preflight-mr.log`）：`rc=1 FAIL=3 WARN=5 SKIP=2` — FAIL = `U4/U20` 缺 dedup 证据、`U10` 缺
  Signed-off-by（GTK 实践不需要）。WARN：`U7` 长（**42 行 / 2224 字符** > 软线，回填验证范围段后从 36/1907 增）、
  `U9` 未含 Assisted-by 字面（改在正文用 `AI disclosure:` 明说，避开 GTK 禁止的 trailer 形态）、
  `U10` 给了 `--issue 10837` 但正文写的是 `Closes #8610`（指向 issue，正确）、`U1` 组件名未在正文出现
  （正文写的是文件名 `gtk/deprecated/gtkentrycompletion.c` 路径）。其余项（U2/U3/U5/U8/U11/U13/U15/U16/U17/U18/U19/U26）
  均 PASS，与回填前一致。
- issue 评论（`preflight-issue-comment.log`）：`rc=1 FAIL=1 WARN=5 SKIP=3` — 仅 `U4` dedup 缺证据；
  `U21` 回帖 lint PASS、`U7` 20 行 > 软线 12（回填 4.24.1 段后从 13 增）、`U9` 披露项为 WARN（同上，正文已披露）。
  `U13` SKIP 因 `/home/xuqianhui/y700-elden/scripts/mail-style-audit.py` 不存在（脚本路径缺失，非草案问题）。
- dedup（`preflight-dedup.log`）：`upstream-gate dedup --forge gitlab --repo GNOME/gtk --keywords
  'entrycompletion,resize_popup,GtkEntryCompletion popup'` → **rc=2，仍失败**：`glab api failed: {"error":"404 Not Found"}`。
  已定位到直接原因（未改工具，只归因记录）：`glab api --help` 写明 `-f/--field` 会把默认方法改为 POST，而
  `upstream-gate dedup` 的 gitlab 分支正好用 `glab api projects/<repo>/search -f ...`；只读实测
  `glab api -X GET projects/665/search -f scope=issues -f search=resize_popup`（直连 gitlab.gnome.org）能正常返回
  issue 8610。另：即使 `dedup` 跑通，cmd_dedup 输出也不含 `files_fetched` / `pulls[].files[]`，`U20` 仍会 FAIL。
  修 gate 脚本不属本主题，未动。
- 手工查重代偿（`dedup-search.txt`，只读 API）：`GNOME/gtk` 全状态搜 `entrycompletion` / `resize_popup` /
  `GtkEntryCompletion popup`，无第二个「弹窗行高抖动/循环缩放」issue 或 MR（最接近 `!5956`、`!4892` 是别的问题）。

## 待用户放行的外部动作（均未执行）

见 `COMMANDS.sh`（默认只打印清单并退出 2；必须显式 `GTK_10837_RELEASE=1` 才执行；token 读 `GITLAB_TOKEN_GNOME`，
直连 `gitlab.gnome.org`，不打印/不落盘）：

1. `git push --force-with-lease=refs/heads/fix-entrycompletion-popup-oscillation:640a0634a7c3…` 到
   `ssh://git@ssh.gitlab.gnome.org/xuqianhui1001/gtk.git`（SSH 已验证可用；push 后 fork 41979 自动建新的
   `merge_request_event` pipeline，即上游合并闸所看的那条；随后回读 `detailed_merge_status`）。
2. `PUT /projects/665/merge_requests/10837`：title 不变、description = `MR-DESC.md`（含原描述 + AI 披露 +
   `Closes #8610` + 验证范围段）。
3. `PUT /projects/665/issues/8610`：description = `ISSUE-DESC.md`（先改描述去掉附件行，避免死链）。
4. `DELETE /projects/665/uploads/ae1743e3b13c8bea25c5fd1ed80d1602/patch-proposal.diff`（删 issue 附件本体；
   放在第 5 步之前，因为 `ISSUE-COMMENT.md` 写的是 “I removed the … attachment”）。
5. `POST /projects/665/issues/8610/notes`：body = `ISSUE-COMMENT.md`。
6. 只读回读：MR 新 sha / `detailed_merge_status` / 两处 pipelines / issue 描述尾段。

手动单条版本（等价，按同样顺序）：

```sh
TOK=$(grep -E '^GITLAB_TOKEN_GNOME=' ~/.config/pi-auto/tokens.env | cut -d= -f2- | tr -d '"'"'"'')
# a) MR 描述
curl --noproxy '*' -X PUT -H "PRIVATE-TOKEN: $TOK" --data-urlencode "description@MR-DESC.md" \
  https://gitlab.gnome.org/api/v4/projects/665/merge_requests/10837
# b) issue 描述
curl --noproxy '*' -X PUT -H "PRIVATE-TOKEN: $TOK" --data-urlencode "description@ISSUE-DESC.md" \
  https://gitlab.gnome.org/api/v4/projects/665/issues/8610
# c) 删除 issue 附件（待放行；如 404/403 即停，退路是只改描述 + 评论改词或不发）
curl --noproxy '*' -X DELETE -H "PRIVATE-TOKEN: $TOK" \
  https://gitlab.gnome.org/api/v4/projects/665/uploads/ae1743e3b13c8bea25c5fd1ed80d1602/patch-proposal.diff
# d) issue 评论（删完附件后再发）
curl --noproxy '*' -X POST -H "PRIVATE-TOKEN: $TOK" --data-urlencode "body@ISSUE-COMMENT.md" \
  https://gitlab.gnome.org/api/v4/projects/665/issues/8610/notes
```

## 未证实 / 风险

- **上游 CI 是否真的“绿灯可达”**：fork pipeline 跑的是 fork 自己的 CI 配置/runner（`1162005` 用了 1698 s），
  上游 665 的 `only_allow_merge_if_pipeline_succeeds=true` 认的是 MR pipeline ⇒ 已成功的那条就是闸；
  但上游 665 侧不会出现该 sha 的 pipeline，`merge_status` 要等 push 后由 GitLab 重算（**现为 `unchecked`，未证实**）。
- **删除 upload 的 API**：`DELETE /projects/:id/uploads/:secret/:filename` 是 GitLab v4 项目级入口，本实例未实测
  （未执行）；`COMMANDS.sh` 里它排在评论之前且 `set -e`，若返回 404/403 即停、评论不发（否则
  `ISSUE-COMMENT.md` 的 “I removed …” 不成真）；退路是只改描述（附件行去掉后链接不可达）+ 评论改词或不发。
- **SOB 争议**：`upstream-gate` U10 期望 `Signed-off-by`，但 GTK 200 枚提交 0 个 SOB、CONTRIBUTING 无 DCO 条款 ⇒
  按 GTK 实践不加；若维护者要求可再加（不改代码）。
- **issue 描述里的 `## Possible fix` 代码片段**（非附件）保留：政策只禁「attach a diff or a patch file」，
  片段属于报告正文。若担心观感，可在评论里说明「片段仅作分析，最终代码见 !10837」。
- **是否会被拒收**：GTK 维护者对 17 天零评审的 AI 披露补丁是否接受，无任何上游回复，**未证实**。
- **未上机 / 未证实**：宿主无 patched `libgtk-4.so`（链接被 fontconfig 2.17.1 挡）、设备无 GTK dev 包 / `gtk4.pc` /
  测试程序且系统 `libgtk-4.so.1` 被 `phoc`/`phosh` 依赖不可轻换 ⇒ 无设备读数、无宿主运行时读数（见「设备可测性核对」）；
  结论仍依赖原 issue/MR 的 4.22.4 实测数字。另：未尝试 arm64/chroot 构建 patched `libgtk-4`（如需上机，先产出
  可回滚件并评估 phoc/phosh 风险）。

## 回滚点

- 远端未动：fork 分支仍 `640a0634a7c3635bd4af5f3980c9a88f60e59967`，MR/issue 描述与附件未改。
- 本地临时树：`/tmp/gtk10837-rework/`（`repo` 分支 `fix-entrycompletion-popup-oscillation` + `wt-main` worktree + `build`），
  删掉即回滚；仓内无源码改动，仅本目录与 `phosh/gtk/gtk-10837/reports/gtk-10837-rework-20261226.md` 落盘。
