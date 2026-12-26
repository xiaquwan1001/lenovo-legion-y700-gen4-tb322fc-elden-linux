# 独立复核 · ATL 审计遗留修复（P2-1/2/3 + 迁移后路径 + MR !379 内部文档滞留）

> 复核者纪律：只读被复核树（不改任何被复核文件、不 commit / 不 push / 不投上游 / 不动远端 MR）；
> 阴性对照全部在仓外临时目录（`/tmp/atl-review-neg` 本仓 `git clone --no-hardlinks` 副本 + `/tmp/gatecheck`
> mock 目录）完成；唯一落盘文件 = 本报告。所有外部命令套 `timeout -k`。
> 复核对象 = `git diff`（`atl/` 12 文件 + 新增 `atl/webview/reports/atl-p2-fixes-20261222.md`；
> 工作区另有 `phosh/drafts/pms-applications-panel-26/SENT.md` 与 `phosh/pms/pms-418/reports/pms-mr418-tyrylu-a11y-20261221.md`
> 属另一工单，已核对与本轮无关、未判为本工单问题）。

## 结论

**OK with notes** — P0 = 0 / P1 = 1 / P2 = 7（P1 为「`--self-test` 在干净 clone 上 63/65 rc=1」的测试脆性，2 行可修，
不阻断功能面验收但建议随本轮提交前收口）。三块目标（A 迁移后路径、B P2-1/2/3、C 内部文档滞留）**均已真正修到**，
数字逐条对拍一致，负对照有效，历史证据与 `!379` 未被改动。

## 1. 逐项对拍（改了什么 / 是否真修掉）

### A 迁移后检查工具路径

| 项 | 复核读数 |
|---|---|
| `atl/scripts/tools/trajectory-check.py` | 脚本位置三层上溯得主题目录 `atl/`（`atl/scripts/tools/trajectory-check.py:116`）；默认查 `atl/TRAJECTORY.md`；`source_commit` 用主仓 toplevel 校验（`:119-123`）；`--selftest` 传 `git_root`（`:135`）。实测 rc=0 |
| `atl/scripts/tools/redline-check.py` | `git ls-files -z -- atl` + 去 `atl/` 前缀输出（`:20-49`）；allowlist 在 `atl/scripts/tools/`（`:18`）；自排除 `SELF_PATHS`（`:19,40`）；`--update` 写新头注（`:70-79`）。实测 rc=0 |
| `atl/scripts/tools/redline-allowlist.tsv` | 76 条路径 / 186 hits；实测 `--update` 输出与文件**逐字节相同**（clone 内 `diff` 空）⇒ 脚本生成，非手改 |
| `atl/{README.md,MIGRATION.md,TRAJECTORY.md}` | 入口全部改为 `python3 atl/scripts/tools/…`；布局改为 `patches/ drafts/ scripts/ reports/ archive/`；`source_commit` = `46473c80e8…`（`git cat-file -e` 有效，= 改动前 HEAD） |

历史 reports 仅改 1 处数字（`atl/webview/reports/atl-func-webview-dialogs-20261221.md:160` `1.6 GB`→`2.0 GB`；实测
`du -sh device/out/atl-webview-dialogs-20261221` = `2.0G`）；`git diff --stat` 内无其它历史报告/补丁改动。
`phosh/drafts/pms-applications-panel-26/SENT.md` diff 只含 `!418` 内容（与本轮无关）。

### B 三条 P2

- **P2-1 环境门**（`atl/webview/scripts/atl-webview-dialogs.sh:571-584`）：`run_one()` 在解析 verdict 前检查
  `sandbox.out`：必须含 `stage=5-window`，且不含 `attribution=unclear` / `window_hit=0`，否则 `return 2` 且**不写
  `verdict.txt`**；用法头注加 `--out` 不要放 `/tmp`（`:20`）。自测新增 5 条（`:862-905`）。
- **P2-2 探针补全**（`…/probe/…/DialogProbeActivity.java:51,70,90-97`、脚本 `:58-67,117-134,438-500,556-580`）：
  第二枚 `prompt('…-PROMPT-CANCEL','…-DEFAULT2')`（client `result.cancel()`）、JS 侧 `p2===null` ⇒
  `prompt_cancel_null=true|false`；新增 `ProbeData.HAS_CLIENT` 与 `unhandled` 变体（`DO_DIALOG=true, HAS_CLIENT=false`）；
  `verdict_of` 对 fixed 断言 `action=confirm|cancel` ×2 与 `prompt_cancel_null=true`；`unhandled` 分支断言
  `jsd==0`（无 `js_alert|js_confirm|js_prompt` 行）+ `page_finished` + `js_result url=…yes=false&no=false&prompt=null&prompt_cancel_null=true`。
- **P2-3** 数字已改（见上）。

### C 内部文档滞留（`!379` 冻结面）

`upstream/README.md`、`upstream/SENT.md` 已按 rereview P2 行改；`TRAJECTORY.md §4` 已改
（`+178/−1`、CI `3231549238`、门禁 `PASS 21 / FAIL 0 / WARN 0 / SKIP 0`）；patch dir `README.md` 已把本地
0001 统计从 `+119` 改 `+120`、C 文件 `+35`→`+36`、自测 `44/44`→`65/65`、变体描述改三变体四臂。
`git diff --stat -- atl/patches/…/upstream/` **仅** `README.md` +9/−6、`SENT.md` +2/−1 ⇒ 两枚补丁、
`MR-DESCRIPTION.md`、`COMMIT-MESSAGE*.txt` **未改**（`!379` 保持冻结，本地一致）。

## 2. 我自己重跑的读数（均套 `timeout -k`）

| 命令 | rc | 读数 |
|---|---|---|
| `python3 atl/scripts/tools/trajectory-check.py` | 0 | `TRAJECTORY OK: TRAJECTORY.md front-matter 有效且未过期 (today=2026-12-22)` |
| `python3 atl/scripts/tools/trajectory-check.py --selftest` | 0 | `SELFTEST OK: 1 positive + 6 negative cases (all red as expected)` |
| `python3 atl/scripts/tools/redline-check.py` | 0 | `REDLINE OK: 76 files / 186 hits <= frozen baseline (76 allowlisted paths)` |
| `bash atl/webview/scripts/atl-webview-dialogs.sh --self-test` | 0 | `SELF-TEST PASS: 65/65 对照符合契约（含判红阴性对照）`（1.1 s） |
| 干净 clone 内同命令（`/tmp/atl-review-neg`，`device/out` 不存在） | **1** | `SELF-TEST FAIL: 63/65`（见 Finding P1-1） |

### 独立阴性对照（仓外临时目录，未改工作区）

1. **redline 阳性 → 红**：clone 内把一词塞进 `atl/README.md` ⇒ `REDLINE FAIL: 1 file(s)… README.md: hits=6 > allowed=5`，rc=1；
   去掉后（含把本轮 diff + 新报告 `git add -A` 模拟提交态）⇒ `REDLINE OK: 76 files / 186 hits`，rc=0。
   另测：仅把命中写在**未跟踪**文件 ⇒ rc=0（`git ls-files` 只扫跟踪文件，属设计口径，需注意提交后才生效）。
2. **trajectory 阴性**：无 front-matter ⇒ rc=1 `缺少 front-matter`；`source_commit=deadbeef…` ⇒ rc=1
   `source_commit 在 git 历史中不存在`；`--today 2027-06-01` ⇒ rc=1 `active 条目已过期`。
3. **判据函数对真日志变造**（trimmed 脚本 source 后调 `verdict_of`）：
   真 unhandled 日志 ⇒ `PASS unhandled-dismissed-ok`；真 fixed 日志 ⇒ `PASS webview-dialogs-ok`；
   unhandled 日志**注入 1 行 `js_prompt`** ⇒ `FAIL unhandled-callbacks`；
   fixed 日志 `prompt_cancel_null=false` ⇒ `FAIL result-mismatch`；fixed 日志删掉 cancel 行 ⇒ `FAIL prompt-not-reported`；
   **未修前缀日志按 unhandled 判** ⇒ `FAIL page-not-finished`（⇒ unhandled 臂不能靠未修前缀通过）。
4. **P2-1 门独立 mock**（`/tmp/gatecheck`，私有 mock `atl-sandbox.sh` + 真 fixed 日志）：
   `sandbox.out` = `stage=4-framework/attribution=ran_nowindow/window_hit=0` ⇒ `run_one` rc=**2** 且无 `verdict.txt`；
   `sandbox.out` = `stage=5-window/attribution=ran_ok/window_hit=1` ⇒ rc=**0**、`verdict=PASS`（门不误伤正例）。

## 3. 四臂实测证据核对（`device/out/atl-webview-dialogs-p2-20261222/`）

`summary.tsv` 四行与各臂 `verdict.txt` 一致：

| arm | verdict/reason | contract | apk sha256（实测 `sha256sum` 逐字相同） |
|---|---|---|---|
| dialog-baseline | FAIL / dialog-callbacks-missing | ok | `419514d7…f7bfa` (probe) |
| dialog-fixed | PASS / webview-dialogs-ok | ok | `419514d7…f7bfa` (probe) |
| dialog-blank | FAIL / negative-control-blank | ok | `f93accfe…c9a40` (blank) |
| dialog-unhandled | PASS / unhandled-dismissed-ok | ok | `240b4f8a…4e443` (unhandled) |

- 三枚 APK 实际 sha256 与 `probe-apks.sha256` **逐字一致**；`build/{probe,blank,unhandled}/src/ProbeData.java`
  分别为 `(true,true)/(false,true)/(true,false)`；`unhandled` 日志里出现 `prompt_cancel_null=true` ⇒ 新源确已编入。
- 四臂 `sandbox.out` 均 `stage=5-window` / `attribution=ran_ok` / `window_hit=1` / `atl_rc=124 inner_rc=124`；
  `sandbox=bwrap(ro: … /atl-webview-dialogs-p2-20261222/prefix …)` 证明经 symlink 生效。
- 关键 PROBE 行（`atl.log`，剔 NUL 后）：
  - fixed：`js_prompt msg=…-PROMPT default=…-DEFAULT action=confirm url=about:blank` +
    `js_prompt msg=…-PROMPT-CANCEL default=…-DEFAULT2 action=cancel url=about:blank` +
    `page_finished` + `js_result url=atlprobe://dialog?yes=true&no=false&prompt=ATL-R132-REPLY&prompt_cancel_null=true`。
  - unhandled：**无任何** `js_alert/js_confirm/js_prompt`；`page_finished url=about:blank` +
    `js_result url=atlprobe://dialog?yes=false&no=false&prompt=null&prompt_cancel_null=true`。
  - baseline：只有 `onCreate do_dialog=true` + `content_view_set`（无 js_*、无 page_finished）。
  - blank：`onCreate do_dialog=false` + `dialog_skipped (negative control)`。
- 各臂日志 25–26 KB，含完整 ART/Mesa 启动噪声（非伪造行），run 目录时间戳 13:49/13:50/13:51/13:52 与 `--run` 顺序一致。
- `prefix` / `prefix-base` 为 symlink，`readlink -f` 指向 12-21 历史目录；**未复制/未写穿**。
- 历史目录：顶层 mtime 仍 `Dec 21 20:29`；`run-dialog-*/`、`summary.tsv`（650 B，三臂旧值）、两枚 APK 均 12-21 原值未被覆盖。
  但**并非整目录当天零写入**：目录内有 1911 项 mtime 在 `2026-12-22 11:13–12:41`（`src/` 源码 11:32–11:34、
  `build/` 12:41），为**前轮**（非本轮）所改；`-newermt "2026-12-22 13:00"` 命中 **0** 项，本轮 13:48 起的动作未写历史目录。

## 4. 文档数字对拍

| 断言 | 实测 | 结论 |
|---|---|---|
| 0001 = 6 文件 +124/−1（`git apply --stat`，`2db81583` 快照） | 6 files, +124/−1 | ✔（README/SENT 一致） |
| 0002 = 4 文件 +62/−8 | 4 files, +62/−8 | ✔（已从 +64 改正） |
| 合计 6 文件 +178/−1 | 两枚补丁对 pristine 依次 `git apply` rc=0，`add -A` 后 `diff --stat` = `6 files changed, 178 insertions(+), 1 deletion(-)` | ✔（TRAJECTORY/SENT/README 一致） |
| `wc -c MR-DESCRIPTION.md` | 1195 B；1195 字符；14 行；`strip()` 长 1194 | ✔ 与 README/SENT「1195 字节 / 1194 字符」一致，≤1200 字符 / ≤30 行 |
| 门禁 receipt | `device/out/atl-upstream-send-r135-20261222/latest.json` `rc=0`、`counts={pass:21,warn:0,fail:0,skip:0}`、`draft_sha256 = inputs_sha256 = 9a76b7d9…8444` = 当前 `MR-DESCRIPTION.md` sha256 | ✔ 与 README/SENT/TRAJECTORY 一致 |
| 本地 `atl/…/0001-webchrome-js-dialogs.patch` 统计 | 6 files +120（C 文件 +36） | ✔ 与 patch README 改后的 `+120 / +36` 一致 |
| `atl/TRAJECTORY.md` front-matter | `status=active`, `verified_at=2026-12-22`, `review_after=2027-03-22`, `source_commit=46473c80e8…`（`git cat-file -e^{commit}` 存在） | ✔ 时效门 rc=0 |
| 两枚补丁主题/正文 | 主题 60 / 61 字符、`api-impl:` 子系统前缀；正文无 `Assisted-by`/`Signed-off-by`（披露只在 MR 描述）；无产品/机型词（三词 grep 0 命中） | ✔（仅正文 3 行 73–75 列略超 72，见 P2-7） |
| MR 描述合规 | 含 `Assisted-by: pi coding agent (LLM)` + `Signed-off-by:`，有前后读数；无产品/机型词 | ✔ |
| clang-format | 宿主无 `clang-format` 可执行 ⇒ **本轮未独立复核**；仅引用 SENT 中 CI `lint`(3231549238) success | 未复核（非阻断） |
| 远端 MR 状态 / CI | 纪律禁止外网写，本轮**未独立查 GitLab**；本地 `0002` 头 `From 59d0b28e…`（= SENT 声称 HEAD），receipt 绑定描述 sha 与本地文件一致 | 本地一致；远端未复核 |

## 5. Findings

### P1

**P1-1｜`--self-test` 依赖未跟踪证据前缀 ⇒ 干净 clone 上 63/65 rc=1**

- 位置：`atl/webview/scripts/atl-webview-dialogs.sh:887-905`（新增 P2-1 正对照）；根因是 `run_one()` 里
  `[ -d "$prefix/lib/x86_64-linux-gnu/java/dex/android_translation_layer" ]` 用的是 `derive_paths()` 预先算出的
  `PREFIX`（默认 `$REPO_ROOT/device/out/atl-webview-dialogs-20261221/prefix`，**未跟踪**），子壳里只覆盖了 `OUT`。
- 证据：本工作区 `--self-test` = `65/65 rc=0`；本仓干净 clone（`git clone --no-hardlinks`，无 `device/out`）同命令 =
  `SELF-TEST FAIL: 63/65 通过；不符: sandbox.out 到 stage=5-window⇒rc=0（门不误伤） 正对照 verdict=PASS（rc=1）`；
  在 clone 里补建该 prefix 目录后立刻回到 `65/65 rc=0`。脚本头注仍写 `--self-test # 全离线自检`（`:13`）。
- 影响：脚本要推双远端，新 clone/CI 上自检会红，且「全离线」契约不成立；不影响工作区判据结论。
- 最小修法（2 行）：在该 gate 子壳里把目录与 `PREFIX` 一起指到临时目录：
  `mkdir -p "$gate/out/prefix/lib/x86_64-linux-gnu/java/dex/android_translation_layer"` 且
  `( OUT="$gate/out"; PREFIX="$gate/out/prefix"; REPO_ROOT="$gate"; … )`（正/负四条 case 同款）。

### P2

**P2-1｜环境门把「App 启动后崩溃」也归成 rc=2（环境不可用）**

- 位置：`atl/webview/scripts/atl-webview-dialogs.sh:571-579`；归因口径见 `atl/runtime/scripts/atl-sandbox.sh:186-195, 380-389`。
- 事实：门只认 `stage=5-window`（且无 `attribution=unclear`/`window_hit=0`）。而 `stage=3-native`
  (`vulkan|gl|native_symbol`)、`stage=4-framework` (`java_class|webview|system_service`)、甚至 `SIGSEGV`（`nx>0` ⇒
  `attribution=unclear`）都会落到 `return 2` + 无 verdict ⇒ **真回归导致的前段崩溃会被读成「环境不可用」**而非判据 FAIL。
- 对正常臂的误伤：**不会**（四臂实测与我的 mock 正对照均正常）；本条只是分类面偏宽。
- 最小修法：把 rc=2 收敛到 `stage=2-art-boot`、`attribution=ran_nowindow`、以及 `attribution=unclear` **且**
  `signal=0`；其余（`vulkan|gl|native_symbol|java_class|webview|system_service` 或 `signal>0`）走原 verdict 路径出 FAIL/rc=1。

**P2-2｜报告里 allowlist 重冻结的描述不实**

- 位置：`atl/webview/reports/atl-p2-fixes-20261222.md:20-22`「用脚本 `--update` 后人工核对，未引入新路径名」。
- 实测：旧 44 路径 / 99 hits → 新 76 / 186；**新增 42 路径（+103 hits）**，移除 10 路径（−16 hits，含 7 篇已删旧报告与
  改名的 `patches-userland/→patches/`）。新增 42 路径里 39 条是 12-21 迁移/归并提交带入（`archive/…`、`reports/artifacts/r*/receipt.md`、
  `reports/MOVED-TO-…`、`scripts/atl-p0-build.sh`、`patches/atl-openxr-…`），**3 条/8 hits 是 12-22 新报告**
  （`reports/atl-webview-dialogs-real-apk-20261222.md` 5、`reports/atl-arm64-accelerace-real-apk-20261222.md` 2、
  `reports/researcher-atl-accelerace-gaps-20261222.md` 1，均在本轮 diff 之前入库）。`MIGRATION.md 2→3` 对应的是 12-21
  合并时新增的溯源行（HEAD 实测已 3 命中，本轮 diff 前后仍 3）。
- 判定：**本轮 diff 未新增任何红线命中**（逐文件 HEAD vs 工作区命中数差值全为 0）；重冻结总体合理（含 ratchet-down 项），
  但报告应写明 44→76 / 99→186 与那 8 hits 的来源，避免读成「无新增」。

**P2-3｜patch README 重放小节标题仍写旧仓名**

- 位置：`atl/webview/patches/atl-webview-dialogs-20261221/README.md:106` 「在 armlinux-atl 仓根执行」，而其命令是
  `bash atl/scripts/…`（当前主题布局，只能在主仓仓根跑）。最小修法：改成「在主仓仓根执行」。

**P2-4｜脚本默认 `OUT` 仍指向**已冻结的**历史证据目录（foot-gun）**

- 位置：`atl/webview/scripts/atl-webview-dialogs.sh:35`（`OUT="${ATL_DIALOG_OUT:-$REPO_ROOT/device/out/atl-webview-dialogs-20261221}"`，
  非本轮引入）。`--run` 会 `rm -rf "$OUT/run-$arm"`，裸跑即覆盖 12-21 历史四臂证据与 `summary.tsv`；报告只在「遗留」提了
  `--build-prefix` 会写穿 symlink。最小修法：默认改到新目录（如 `…-p2-20261222`）或在 `[ "$OUT" = "<历史目录>" ]` 且用户
  未显式 `-o` 时 `die_env` 提示用 `--out`。

**P2-5｜「历史证据目录只读未改」措辞过宽**

- 位置：`atl/webview/reports/atl-p2-fixes-20261222.md:3` 与 §B 末「历史目录未被写入（`find … -newermt "2026-12-22 13:40:00"` 为空）」。
- 实测：`13:40` 后命中 0 ✔；但目录内 1911 项在 `12-22 11:13–12:41` 被**前轮**改过（`src/` 11:32–11:34、`build/` 12:41）。
  建议改成「本轮（13:48 起）未写入；当日上午前轮改过 `src/build`（非本轮）」，免与后续复核打架。

**P2-6｜unhandled 变体只覆盖「无 client」，未覆盖「覆写回调 `return false`」**

- 事实：`review-atl-webview-dialogs-20261221.md:254` 的 P2-2 原本点了两条分支（client 返回 false / 无 client）；
  本轮只做无 client（`HAS_CLIENT=false`），报告 §遗留已如实登记。判别力评估：unhandled 臂在**未修前缀上必红**
  （我的对照 #6：`page-not-finished`），在无 client 的已修前缀上需同时满足「零 `js_alert|js_confirm|js_prompt` +
  `page_finished` + 精确 `yes=false&no=false&prompt=null&prompt_cancel_null=true`」，自测另有 6 条不利变体全红 ⇒
  **判别力成立**；`return false` 分支仍属未覆盖（P2，非阻断）。

**P2-7｜两处小瑕疵（报告性质）**

- `atl/webview/scripts/atl-webview-dialogs.sh:559` 把 `# shellcheck disable=SC2086` 换成了 `# shellcheck:SC2086`（不再是指令，
  SC2086 不再被抑制）；照抄指令原名即可。
- `atl/webview/reports/reviewer-atl-mr379-rereview-20261222.md:13` 记 `1199 字符（文件 1200）`，与现行 `MR-DESCRIPTION.md`
  （1195 B / 1194 字符，receipt sha 一致）不一致；历史报告按纪律未改，仅记录。另 `trajectory-check.py:145`
  `--today` 非法值、`redline-check.py:22` 仓外调用会抛 traceback（未友好报错），属可选加固。

## 6. 上游化提交规范审计（ATL 侧，只读）

- 补丁可对 pristine `2db81583`（`device/out/atl-r96/upstream-src/android_translation_layer`，`rev-parse HEAD` = `2db81583…`、
  `git status` 空）依次 `git apply`：0001 rc=0 → 0002 `--check`/apply rc=0；合计 6 文件 +178/−1 ✔。
- 提交风格：`api-impl: <祈使句>` 主题（无 `[PATCH n/m]` 后缀问题，`git format-patch` 形态）；正文纯行为描述 + 证据；
  **commit 内无 AI trailer**（披露只在 MR 描述，符合报告口径）；三词红线 grep 0。
- MR 描述：1195 B / 14 行（≤1200 字符、≤30 行）；含 `Assisted-by: pi coding agent (LLM)` 与 `Signed-off-by:`；
  receipt 绑定 sha 与文件一致、`pass=21 fail=0 warn=0 skip=0`。
- 本仓即将提交的改动：`git status` 里只有上述 `atl/` 12 改 + 1 新报告（+ 无关 `phosh/` 两条）；新报告本身三词命中 0
  （已核），提交后 `redline-check` 仍 76/186 rc=0（clone 内 `git add -A` 模拟已验证）；提交时按仓内既有样式
  （`Progress:/Evidence:/Verify:/Status:/Task:` 正文段，见 `46473c80e8`）并同轮推双远端——本复核不代改。

## 7. 最小返工项（若要清零 P1）

1. `atl/webview/scripts/atl-webview-dialogs.sh` 的 P2-1 自测正/负四条 case：子壳里补
   `mkdir -p "$gate/out/prefix/lib/x86_64-linux-gnu/java/dex/android_translation_layer"` 并设 `PREFIX="$gate/out/prefix"`，
   使 `--self-test` 在无 `device/out` 的干净 clone 上仍 65/65 rc=0。（P2-2/3/5 建议同轮改字；P2-1 门收敛可选。）

## 8. 复核者实际跑过的命令（供复现）

```bash
cd <主仓仓根>
timeout -k 10 120 python3 atl/scripts/tools/trajectory-check.py                              # rc=0
timeout -k 10 120 python3 atl/scripts/tools/trajectory-check.py --selftest                    # rc=0
timeout -k 10 180 python3 atl/scripts/tools/redline-check.py                                  # rc=0, 76 files / 186 hits
timeout -k 20 300 bash atl/webview/scripts/atl-webview-dialogs.sh --self-test                         # rc=0, 65/65
timeout -k 10 120 du -sh device/out/atl-webview-dialogs-20261221                              # 2.0G
find device/out/atl-webview-dialogs-20261221 -newermt "2026-12-22 13:40:00" | wc -l           # 0
sha256sum device/out/atl-webview-dialogs-p2-20261222/*.apk                                   # 与 probe-apks.sha256 一致
git -C device/out/atl-r96/upstream-src/android_translation_layer apply --stat <0001/0002>     # 6/+124/-1 ; 4/+62/-8
# 阴性对照（仓外 /tmp，未污染工作区）
git clone -q --no-hardlinks . /tmp/atl-review-neg && git -C . diff -- atl | git -C /tmp/atl-review-neg apply
  # clone 内：干净 clone --self-test = 63/65 rc=1；补建 prefix 目录后 = 65/65 rc=0
  # clone 内：seed 一词到 atl/README.md ⇒ REDLINE FAIL hits=6 > 5 rc=1；`git add -A` 后 ⇒ REDLINE OK
  # clone 内：trajectory --file 坏 front-matter/source_commit/过期 ⇒ 全 rc=1
# /tmp/gatecheck：mock sandbox.out 无 stage=5-window ⇒ rc=2 无 verdict；有 ⇒ rc=0 PASS
```
