# GTK !10837 fork pipeline 1173787 `gnomeos-x86_64` 失败根因分析（2026-12-27）

结论（数字）：**归类 ② CI runner/环境侧偶发慢跑 + 测试自身边界超时（flaky），非 !10837 补丁回归**。
同 sha `f9e07ddc` 在 fork 项目 41979 重跑 `gnomeos-x86_64` → **job `7593413` success（909.9 s）**，
`gdk - gtk:memorytexture` **OK 11.10 s**（同一镜像 `gnomeos-devel-nightly nightly.20261226.1`、同一 `--setup=wayland`、
同一 `--timeout-multiplier 3`、同一 sha，仅 runner 不同：`redhat-runner-01` Xeon Gold 6330 取代失败跑的 `hetzner-1` i5-13500）。
失败跑（`7592520`，`hetzner-1`）里该测试跑 90 s 只完成 **2896/11360** 个子测试（约 **32 子测试/秒**），
按该速率跑完需 **~350 s**（= 90 s 上限的 ~3.9 倍）⇒ 在 90 s 上限下**必然**超时；同一 sha 的 `fedora-x86_64`（`7592521`，`hetzner-2`）同一测试 **14.74 s**。
`memorytexture` 是已知的重测试（11360 子测试，正常 11–30 s），不在 `flaky`/`failing` suite 里，也不是 `parallel: false`。
补丁 diff 只改 `gtk/deprecated/gtkentrycompletion.c`（13+/1-），`memorytexture` 测试不触及该代码路径，无交集。
本地 headless 复现：**未证实**（设备侧/宿主 GUI 口径：未上机、未部署）。

## 0 数字结论

- 失败 job：`7592520` `gnomeos-x86_64` `failed / script_failure / allow_failure=false`，1241.8 s，runner `hetzner-1 (donated by Canonical)`（463，shared instance runner），
  镜像 `quay.io/gnome_infrastructure/gnome-build-meta:gnomeos-devel-nightly`（GNOME OS Nightly `nightly.20261226.1`，mesa `26.2.8`），CPU `13th Gen Intel(R) Core(TM) i5-13500`。
- 唯一失败点：`392/10109 gdk - gtk:memorytexture TIMEOUT 95.07s`（`time out (After 90.0 seconds)`，2612 subtests passed / 284 skipped / 2896 run of 11360）。
- 测试阶段汇总：`Ok 9637 / Fail 0 / Skipped 471 / Timeout 1` —— **0 断言失败**。
- 重跑 job：`7593413` `gnomeos-x86_64` **success**（909.9 s，2026-12-27T09:15:16Z→09:30:26Z，`redhat-runner-01`，Xeon Gold 6330）；
  `Ok 9638 / Fail 0 / Skipped 471`，无 Timeout；`memorytexture OK 11.10 s`，`# slow test` 0 条。
- 重跑后 pipeline `1173787` 状态仍为 `failed`（旧 job `7592520` 保留 failed，GitLab 不会自动清红）；MR `!10837` `detailed_merge_status=unchecked`，代码/描述/issue/评论**未动**。
- `memorytexture` 实测时长分布（9 次样本，详见 §3 表）：gnomeos 11.10–30.15 s（重跑 11.10 s，pre-patch 22.60 s，上游基线 16.12 s）；
  失败跑 90 s 只跑到 25%（估 ~350 s）= 正常值的 **~12×–40×**。fedora 8.92–20.59 s，同 sha 补丁前后无趋势差（`8.92/20.59` vs `14.74/10.89`）。
- 同一失败 job 内其它 GL 依赖 gdk 内部测试同步变慢：`colorstate 19.54 s`（基线 1.78–7.3）、`image 21.06 s`（6.0–9.53）、`mipmap 5.69 s`（1.51–5.02）；
  但 3074 条 `gnomeos` 与 `fedora wayland_gl` 共同测试的时长**中位比 1.01**（机器整体不慢）⇒ 慢的是「裸 wayland setup 下的 GL 内部测试」这条路径，不是整机。

## 1 拉取保存的一手证据（只读 API）

证据目录：`phosh/reports/artifacts/gtk-10837-rootcause-20261227/`（本报告同 commit）。

| 文件 | 内容 |
|---|---|
| `job-7592520-meta.json` | 失败 job 元数据（runner/镜像/commit/artifacts 列表） |
| `job-7592520-gnomeos-x86_64-trace.log` | 失败 job **完整 trace**（505 KB，`/projects/41979/jobs/7592520/trace`） |
| `job-7592520-timeout-context.txt` | trace 中超时段上下文 + `Summary of Failures`/收尾段（72 行） |
| `gnomeos-7592520-memorytexture-partial-tap.txt` | 由 artifacts `meson-logs/testlog-wayland.json` 抽出的该测试 TAP：头 20 行、全部 18 条 `# slow test`、尾部 15 行 |
| `job-7592521-fedora-x86_64-trace.log` | 同 sha 对照 job `7592521` 完整 trace（535 KB） |
| `job-7503483-baseline-gnomeos-meta.json` | 同分支 pre-patch（`640a0634`）gnomeos 基线 job 元数据 |
| `memorytexture-duration-comparison.tsv` | 9 次运行的 `memorytexture`/`colorstate`/`image`/`mipmap`/`gltexture` 时长对照表 |
| `upstream-gnomeos-memorytexture-scan.txt` | 只读扫描 GNOME/gtk 项目 665：近 300 条 failed job 的 gnomeos 抽样、上游 main gnomeos 成功样本 |
| `job-7593413-retry-gnomeos-meta.json` / `-trace.log` | 重跑 job 元数据与完整 trace（502 KB） |

命令（全部只读 GET，token 读自 `~/.config/pi-auto/tokens.env` 的 `GITLAB_TOKEN_GNOME`，直连 gitlab.gnome.org，不落盘）：
`projects/41979/jobs/{7592520,7592521,7593413}/trace`、`.../jobs/{id}`、`.../jobs/{id}/artifacts`（解包看 `_build/meson-logs/testlog-*.json`）、
`projects/41979/pipelines/{1173787,1162005}/jobs`、`projects/665/jobs?scope[]=failed`、`projects/665/merge_requests/10837`。
唯一写操作：`POST projects/41979/jobs/7592520/retry`（fork 自有 pipeline，任务授权范围内；未改上游 MR/issue/评论/代码，未 push）。

## 2 失败点机制（逐条对应）

1. **测试规模**：`testsuite/gdk/meson.build` 把 `memorytexture` 放在 `internal_tests`，`args: ['--tap','-k']`，无 `timeout:`、无 `parallel: false`（默认并行）；
   `testsuite/gdk/memorytexture.c` 用 `N_RUNS 10` × 格式×转换矩阵，TAP 计划 `1..11360`。它是本次 gnomeos 套件里最重的单测试（正常也是第 1 慢）。
2. **超时预算**：`.gitlab-ci.yml` 全局 `MESON_TEST_TIMEOUT_MULTIPLIER: 3`，meson 默认 30 s/测试 ⇒ 90 s；`run-tests.sh` 取 `--timeout-multiplier ${multiplier}`。
   `.gitlab-ci.yml` `default.retry` 只对 `runner_system_failure / stuck_or_timeout_failure / scheduler_failure / api_failure` 自动重试，**`script_failure` 不重试** ⇒ 单次慢跑直接红。
3. **本次慢到什么程度**：90 s 内只跑完 `2896/11360`（2612 ok + 284 skip），均速 ~32 子测试/秒；正常跑（重跑 `7593413`）11360 子测试 11.10 s ≈ 1023 子测试/秒。
   部分子测试被 GLib 标 `# slow test`（`gl-native`/`vulkan` 各 0.52–0.99 s，18 条），说明 GL/Vulkan 渲染路径在该 runner/镜像组合上走了很慢的软件路径。
4. **stderr 的 mesa 噪声**：`MESA: error: ZINK: failed to choose pdev` / `MESA-EGL: warning: failed to get driver name for fd -1` / `MESA-EGL: warning: egl: failed to create dri2 screen`。
   gnomeos 容器**无 GPU**（mutter 启动同一 trace 第 3790 行附近：`Created surfaceless renderer without GPU`），`memorytexture` 自己先建 GL context 再建 GL/Vulkan renderer；
   zink 无 Vulkan 设备失败后回落软件路径。注意：该噪声**不是报错退出**，测试仍在推进（2896 子测试全部 ok，无 fail）。
5. **kill 失败**：`Test process could not be killed.TAP parsing error: Too few tests run (expected 11360, got 2896)` —— meson 90 s 到点后未能终止子进程，TAP 流截断在 2896；
   该测试随后到 job 结束（07:15:41→07:31:26，约 16 分钟）仍在跑（trace 里后续测试继续，说明 meson 未等它，但其进程占 CPU 的副作用**未证实**）。
6. **不是 OOM/编译问题**：构建阶段 success（2693/2693 目标），`Run on CPU` 正常，测试阶段 10109 个测试里仅此 1 个 TIMEOUT。

## 3 `gdk - gtk:memorytexture` 时长对照（同一测试，取自各 job artifacts 的 `testlog-*.json`）

| job | job 名 | runner | setup | sha | 结果 | memorytexture | colorstate | image | mipmap | gltexture |
|---|---|---|---|---|---|---|---|---|---|---|
| **7592520** | gnomeos-x86_64 | hetzner-1 (i5-13500) | wayland | f9e07ddc patched | **TIMEOUT** | **95.07 s（只到 2896/11360）** | 19.54 | 21.06 | 5.69 | 1.32 |
| 7593413 | gnomeos-x86_64 | redhat-runner-01 (Xeon 6330) | wayland | f9e07ddc patched（**重跑**） | OK | **11.10 s** | 1.79 | 6.23 | 1.52 | 0.32 |
| 7503483 | gnomeos-x86_64 | redhat-runner-02 (Xeon 6330) | wayland | 640a0634 **pre-patch** | OK | 22.60 s | 5.17 | 7.79 | 2.47 | 1.26 |
| 7569342 | gnomeos-x86_64 | redhat-runner-01 | wayland | 9fae511e **= f9e07ddc 父提交** | OK | 16.12 s | 1.78 | 6.75 | 1.51 | 0.31 |
| 7569923 | gnomeos-x86_64 | hetzner-2 | wayland | e7c7bc0026（上游 main） | OK | 30.15 s | 7.30 | 9.53 | 5.02 | 1.83 |
| 7583893 | gnomeos-x86_64 | hetzner-2 | wayland | d007d5c62e（上游 main） | OK | 18.93 s | 4.73 | 6.00 | 1.61 | 0.94 |
| 7592521 | fedora-x86_64 | hetzner-2 (i5-13500) | wayland_gl（`GDK_DISABLE=gles-api`） | f9e07ddc patched | OK | 14.74 s | 1.50 | 5.40 | 1.14 | 0.35 |
| 7592521 | fedora-x86_64 | hetzner-2 (i5-13500) | x11（xvfb） | f9e07ddc patched | OK | 10.89 s | 1.48 | 5.24 | 1.24 | 0.27 |
| 7503484 | fedora-x86_64 | redhat-runner-02 | wayland_gl / x11 | 640a0634 pre-patch | OK | 8.92 / 20.59 s | 1.78 / 2.49 | 6.70 / 8.77 | 1.55 / 2.68 | 0.27 / 0.64 |

补充：gnomeos `wayland` setup 与 fedora `wayland_gl` setup 的唯一 env 差异是 `GDK_DISABLE=gles-api`（`testsuite/meson.build` `setups`）；
gnomeos 失败跑与 pre-patch 基线跑的唯一 env 差异是 runner 与镜像 nightly 版本（12-09 vs 12-26，mesa 同为 26.2.8）。
上游近 300 条 failed job 里 4 条 gnomeos 失败（`7550020/7516157/7507510/7505356`）**无一例**是 memorytexture 超时（trace 逐条 grep）。

## 4 与 !10837 补丁的交集 = 无（逐条排除 ①）

- 补丁 diff 唯一文件 `gtk/deprecated/gtkentrycompletion.c`（`+13/-1`，`git show --stat f9e07ddc77`）：只改 `_gtk_entry_completion_resize_popup()` 的
  `height` 计算（`gtk_tree_view_column_cell_get_size` → 由 `tree_req.height/matches` 推稳定行高）。
- 失败测试 `testsuite/gdk/memorytexture.c`（+`gdktestutils.c`）grep `entry|completion` = **0 命中**；它只调 gdk/gsk API（GL/Vulkan renderer、纹理下载/转换），
  不创建 `GtkEntry`/`GtkEntryCompletion`，不进入 popup 尺寸分配路径。
- 同一 sha `f9e07ddc` 的 `fedora-x86_64`（`7592521`）两套 setup 全绿，`memorytexture` 14.74 s / 10.89 s。
- 同一 sha 的**父提交** `9fae511e77` 在上游 main 的 gnomeos job（`7569342`，`redhat-runner-01`）全绿，`memorytexture` 16.12 s ⇒ 基线在 gnomeos 上不超时。
- 同分支 **pre-patch** 的 fork gnomeos job（`7503483`，`640a0634`）全绿，`memorytexture` 22.60 s ⇒ 补丁前后该测试无退化趋势。
- 重跑同 sha、同镜像 ⇒ **OK 11.10 s** ⇒ 失败不可稳定复现（判 ② 的直接证据）。

## 5 重跑结果（fork 项目 41979 / pipeline 1173787）

- 触发：`POST /projects/41979/jobs/7592520/retry`（09:15:16Z 入队）。旧 trace/artifacts 已先落盘（§1）。
- 新 job `7593413` `gnomeos-x86_64`：**success**，909.9 s，`started_at 09:15:16Z` / `finished_at 09:30:26Z`，runner `redhat-runner-01`（859，Xeon Gold 6330），
  镜像 `gnomeos-devel-nightly`（`nightly.20261226.1`，与失败跑同镜像），CPU `Intel(R) Xeon(R) Gold 6330 @ 2.00GHz`。
- 测试阶段：`Ok 9638 / Fail 0 / Skipped 471`，**无 Timeout**；`memorytexture` OK 11.10 s，`# slow test` 0 条（失败跑是 18 条）。
- 失败点对比：无新失败点；原唯一失败点直接转 OK，且同 job 内 `colorstate/image/mipmap` 也回到 1.79/6.23/1.52 s ⇒ 慢跑现象随 runner 变化消失。
- 内层 pipeline `1173787` 与上游 MR `!10837` 状态**未变**：pipeline 仍 `failed`（旧 job `7592520` 保留 failed），MR `opened / draft=false / detailed_merge_status=unchecked`；
  本次未 push、未改描述、未评论、未改上游任何对象。

## 6 根因判定（三选一）

**判 ②：CI runner/软件渲染路径偶发慢跑 + 测试自身在 90 s 预算下无余量（flaky infra / marginal timeout），不是 ① !10837 补丁回归。**

- 机理链（证据补齐）：`memorytexture` 是 11360 子测试的 GL/Vulkan 重测试 → 正常 11–30 s（gnomeos）/ 9–21 s（fedora）→ 90 s 上限余量只有 3×–8×；
  在 `hetzner-1`（i5-13500，无 GPU，裸 `wayland` setup 未设 `GDK_DISABLE=gles-api`，mesa zink 找不到 Vulkan pdev 后回落软件路径）上该测试掉到 ~32 子测试/秒（估 ~350 s），
  同 job 其它 GL 内部测试也慢 2.2×–11×，而整机中位比 1.01（不是整机慢）→ 90 s 到点 TIMEOUT，且 meson 未能杀掉进程，TAP 截断 2896/11360；
  `script_failure` 不在 `default.retry` 白名单 ⇒ 一次慢跑即红。
- 排除 ① 的关键对照：补丁无交集（§4 五条）；同 sha 重跑 11.10 s；同 sha fedora 14.74 s；父提交上游 gnomeos 16.12 s；pre-patch fork gnomeos 22.60 s。
- 归类 ③ 的部分（**未证实**，见 §7）：具体到「`hetzner-1` 那一跑为何慢 ~12–40×」（宿主并发/CPU steal？zink→lavapipe/llvmpipe 回落路径差异？镜像 nightly 版本差？）——trace/artifacts 里没有宿主负载数据，无法定到单一因素。

## 7 未证实与已排除/未排除清单

- 本地 headless 复现：**未证实**。本机无 GNOME OS 容器、无 mesa 26.2.8 组合；宿主 GUI/GTK/X11/Wayland 窗口测试被明确禁止；平板侧不得编译/测试；
  且失败现象是 runner 侧速度分布（正常 11–30 s 也能过），本地跑一次 `memorytexture OK` 无法证伪「偶发慢跑」。
- 已排除：补丁逻辑回归（无交集 + 同 sha 双平台绿 + 父提交/前版基线绿 + 重跑绿）；断言失败（Fail 0）；OOM/编译失败（构建全绿）；
  上游常态性 memorytexture 超时（近 300 条 failed 里 0 例）；整机普遍变慢（3074 共同测试中位比 1.01）。
- 未排除（未证实）：`hetzner-1` 该次运行宿主侧 CPU 竞争/降频/并发 job；`GDK_DISABLE=gles-api` 缺失导致的 zink 失败—软件回落路径；
  镜像 `nightly.20261226.1` 相对 12-09 的 mesa/llvmpipe 变化（mesa 版本号同为 26.2.8，commit 相同，但打包/驱动细节未逐项比对）；
  meson「kill 失败」的触发条件（进程组/容器 PID 命名空间）与残留进程对后续测试的时长影响。

## 8 残余不确定性与建议（不改上游动作、不推分支）

- 残余不确定性：pipeline `1173787` 在 GitLab 侧仍 `failed`（旧 job 保留），上游 MR 闸门是否认这条 pipeline 的失败状态**未证实**；
  下次任何 push 触发的新 pipeline 会重跑 `gnomeos-x86_64`，仍可能因同一边界超时而红（概率同量级，样本仅 2 次 gnomeos 跑：1 红 1 绿，
  pre-patch 基线 1 绿，上游同时期 gnomeos 全绿）⇒ 不能宣称「以后不会重现」。
- 可选后续（需用户/主 agent 决策，本轮未做）：在 fork 分支给 `.gitlab-ci.yml` 的 gnomeos 测试阶段加大 `MESON_TEST_TIMEOUT_MULTIPLIER` 或对 `memorytexture` 设
  `timeout:`/`parallel: false`；或向上游提 issue 说明 `memorytexture` 在无 GPU 容器的 90 s 预算过紧（仅建议，未发信、未改代码）。

## 9 后续复核与 pipeline 当前唯一阻塞（2026-12-27 13:05 UTC）

- `gnomeos-x86_64`：旧 job `7592520` 已由重跑 `7593413` success 取代，不再计入 pipeline 阻塞。
- `macos-arm64`：非 allow_failure，仍失败，是当前唯一阻塞项。原 job `7592527`、复跑 `7593876`、再复跑 `7594333`（13:01:58Z 起，25 s 内失败）均同一错误：
  `get_sources` 阶段 `fatal: unable to access 'https://gitlab.gnome.org/xuqianhui1001/gtk.git/': The requested URL returned error: 406`。
  未进入编译/测试。完整 trace 已存 `phosh/reports/artifacts/gtk-10837-rootcause-20261227/job-7594333-macos-arm64-trace.log`。
- 上游同基础设施故障：GNOME/gtk 项目近两日全部 `macos-arm64` job（`7587908` 等 9 个，2026-12-25 15:34Z 起）均同样 406 失败（最近成功的 `7569349` 是 12-22）；
  且失败发生在 runner 从 `gitlab.gnome.org` HTTPS 拉源码阶段，与本分支 commit `f9e07ddc` 的 diff（仅 `gtk/deprecated/gtkentrycompletion.c`）无关。
- `msys2-ucrt64`：`7592525` failed 但 `allow_failure=true`（原为 manual，12:20Z 被触发），失败点为上游代码 `gdk/win32/gdkcursor-win32.c` 的
  `-Werror=maybe-uninitialized`（`maskbyte`/`mask_bit`），该文件本 MR 未改动；不阻塞 pipeline。
- 当前 pipeline `1173787` 状态：success 16 / manual 9 / failed 2 / skipped 1；其中仅 `macos-arm64` 非 allow_failure。
  结论：除等待 GNOME GitLab / MacStadium runner 的 406 基础设施恢复并重试 `macos-arm64` 外，本 MR 侧无可修复的代码或配置失败；不建议为绕过它往上游 MR 分支塞 `.gitlab-ci.yml` 改动。
