# atl/ — Android Translation Layer（ATL 用户态，主题内按功能面分节）

> 2026-12-26 主题内细分：`webview/ clipboard/ opensles-audio/ openxr/ api-impl/ runtime/` + 上游整备任务 `open-mrs-rework-20261226/`。
> 主题根保留跨轮次 `reports/` 与 `archive/`；脚本随功能面入各节。

## 目录（主题内小板块）

- `webview/`：**WebView / WebChromeClient 功能面（r106/r110/r116/r121/r127/r135 + dialogs !379）**
  - `patches/`：`atl-webview-*`、`atl-webchrome-client-r121`、`atl-webview-dialogs-20261221`（含 upstream/）
  - `scripts/`：`atl-webview.sh`、`atl-webview-js.sh`、`atl-webview-bridge.sh`、`atl-webview-state.sh`、`atl-webchrome-client.sh`、`atl-webview-dialogs.sh`、`atl-webview-dialogs-real-apk.sh`
  - `reports/`：`atl-feature-upstream-r127`、`atl-func-r106/r110/r116/r121`、`atl-func-webview-dialogs`、`atl-webview-dialogs-real-apk`、`atl-nits`、`atl-p2-fixes`、review/reviewer 复核件；`reports/artifacts/`（r106/r110-func/r116-func/r121-func/r121/r127）
- `clipboard/`：**剪贴板读路径（r109，MR !377 已关闭留档）**
  - `patches/atl-clipboard-20261215/`、`drafts/atl-upstream-20261217-clipboard-read-path/`（SENT/MR 描述；重复 patch 已删）、`scripts/atl-clipboard.sh`、`reports/atl-func-r109-20261215.md`、`reports/artifacts/atl-r109-20261215/`
- `opensles-audio/`：**OpenSLES / 音频与桌面集成（r126）**
  - `patches/atl-opensles-audio-20261205/`、`scripts/{atl-opensles-install.sh,atl-opensles-shim.sh,atl-audio-matrix.sh,atl-audio-probe.sh}`、`reports/atl-desktop-r126-20261217.md`、`reports/artifacts/r126/`
- `openxr/`：**OpenXR fail-fast / forge 与 Vulkan/GLES surface**
  - `patches/{atl-openxr-failfast-20261212,atl-openxr-forge-20261213}`、`drafts/01-libandroid-openxr-null-guards/`（!375 草案）、`scripts/{atl-vulkan-wsi.sh,atl-gles-surface.sh}`
- `api-impl/`：**api-impl / libandroid 侧补丁与上游 MR 草案（!368/!369/!373/!374/!376/!383 等）**
  - `patches/`：`atl-20261205`（input accessors）、`atl-alertdialog-dismiss-20261222`（!383）、`atl-gap-r69`、`atl-r25`、`atl-r71`、`atl-r74`
  - `drafts/`：`atl-upstream-20261206`（!368/!369）、`atl-upstream-20261214-queueinput-offset-size`（!373）、`atl-upstream-20261215-compose-stubs`（!374）、`02-api-impl-fragment-activity-created`（!376）
  - `scripts/{atl-api-impl-patch.sh,atl-func-mediacodec.sh}`、`probes/atl-mediacodec/`
  - `reports/`：`atl-gap-reapply-20261228`；r74/0002×multitouch 取舍 triage（2026-12-28）见
    `atl/reports/atl-r74-0002-triage-20261228.md`（证据 `atl/reports/artifacts/atl-r74-0002-triage-20261228/`，
    原型 `atl/api-impl/drafts/atl-r74-0002-triage-20261228/`）；r139 方案 C 落地/复跑（2026-12-28 完成；
    16 枚复跑 14/16 实测 + 2 枚 APK 输入缺失未证实，multitouch 回 ran_ok，strict 11/14 实测）：
    `atl/reports/atl-sdk-guard-r139-20261228.md`（证据 `atl/reports/artifacts/atl-sdk-guard-r139-20261228/`；
    `--sdk-int` 探针 `atl/api-impl/scripts/atl-sdk-int-probe.sh` + `atl/api-impl/probes/atl-sdk-int/`，
    上游备料 `atl/api-impl/drafts/atl-upstream-20261228-r139-sdk-guard/`；收尾（两枚缺失 APK 不可取回、
    未证实结论保持、#131 只读现查 opened/0 评论）见 `atl/reports/atl-r139-close-20261228.md`）
- `runtime/`：**运行时/沙箱/自编链/资源 SDK（跨功能面工具链）**
  - `patches/{atl-20261205-r22,atl-gap-r86-20261212}`、`drafts/atl-resources-sdk-issue-20261220/`
  - `scripts/{atl-run.sh,atl-sandbox.sh,atl-sandbox-matrix.sh,atl-sandbox-tmpdir.sh,atl-p0-build.sh,atl-wrap-repro.sh,atl-pthread-probe.sh,atl-desktop.sh}`
  - `reports/{atl-func-r104,atl-falseclient-20261222,atl-arm64-accelerace-real-apk-20261222,researcher-atl-accelerace-gaps-20261222,worker-atl-accelerace-closure-20261222,atl-resources-sdk-draft-20261220}.md`
- `open-mrs-rework-20261226/`：**open MR 整备一批任务（mr368–mr383 的 README/patch/evidence/outbound + 整备报告）**
- 主题根（跨轮次）：`reports/`（route-plan、maintainer-reply、upstream-send-r*、reviewer audit、`atl-mr383-dismiss-test-plan` 等 + `artifacts/` 轮次证据）、`archive/`（历史归档，默认不检索）。

**2026-12-26 删除（重复/过时，不再搬运）**
- `atl/reports/MOVED-TO-armlinux-atl.md`：迁移期纯指针文档。
- `atl/drafts/atl-upstream-20261217-clipboard-read-path/0001-clipboard-read-path.patch`：与 `atl/clipboard/patches/atl-clipboard-20261215/0001-clipboard-read-path.patch` 逐字节重复（保留 patches 版，草稿目录留 SENT/MR 描述）。
- `atl/drafts/atl-upstream-draft-20261215/`（父 README）：其 01/02 两件已分入 `openxr/drafts/` 与 `api-impl/drafts/`，父目录仅剩索引且与 `reports/atl-upstream-draft-20261215.md` 重复。

---

## 边界 / 上游 / 溯源（吸收自 armlinux-atl，2026-12-22）

通用 ARM Linux 上游跟进仓：**ATL（Android Translation Layer）**。
测试机可能是 Lenovo Y700（elden/TB322FC），但本仓代码/补丁**不带产品/机型特例**；设备 profile 与硬件证据留在 `xqh/y700-elden`。

## 边界
- 各功能面下 `patches/`：ATL 上游补丁系列；`drafts/`：上游草稿；`scripts/`：功能探针/复现/构建脚本；`reports/`：报告与证据。
- 主线台账：`upstream/versions/upstream-watch.tsv`（ATL 8 条 in-flight MR）；轮次报告与 artifacts 在 `atl/reports/`。
- 不收：droidloom/Waydroid 运行时、设备镜像、含 `elden` 名的设备 profile（留 y700）
- `external/`（gitignore，仅本地）：ATL 大件工作区收归——`atl-arm64/`（arm64 交叉 rootfs/工具链，7.2G）、`atl-review-dialogs-20261221/`（对话框复核前缀/探针/证据，1.8G）、`projects/armlinux-atl/`（外部 clone + `out` 软链）；`~/atl-arm64`、`~/atl-review-dialogs-20261221`、`~/projects` 留同名软链指向此处（文档内绝对路径继续可用，2026-12-22 迁入）

## 上游
Android Translation Layer 上游 GitLab（MR/issue 台账见 `reports/atl-*` 与 `upstream/versions/upstream-watch.tsv`）。

## 迁移来源
迁移来源见 `git log -3 -- atl/MIGRATION.md`：来自 `xqh/y700-elden@05b145253f7a2d29ca3c67936ef5e9cd1417f770`，
**289 文件 / 47 commits**，`git filter-repo` 保留历史；源仓历史未改。远端：https://git.ustc.edu.cn/xqh/armlinux-atl（public，main 已首推）；发展轨迹概况用 `git log --oneline -- atl/TRAJECTORY.md` 复核。

## 红线
- 通用代码不写产品/机型特例（elden/TB322FC/Lenovo）。
- 投递上游前按 `upstream/etiquette` 自查；每条论断附可复现证据。

## 收尾屏态终态口径（2026-12-27 增补）

- 根因：2026-12-26 夜夹具收尾后 Linux 显示器留在亮屏过夜 ⇒ 掉电 boot-loop。
- 本主题夹具（`atl-audio-probe.sh`、`atl-audio-matrix.sh`、`atl-pthread-probe.sh`、
  `atl-gles-surface.sh`、`atl-vulkan-wsi.sh`、`atl-clipboard.sh`）均为 **host-only**：GUI 只走宿主
  `vscreen exec <profile>`（headless 显示），无 ssh/device-ctl/adb 调用、不碰平板 Linux 面板
  ⇒ 各脚本统一输出 `screen_teardown=N/A` + 原因（不适用熄屏断言）。
- 若未来 ATL 夹具改为在设备上直跑（而非 vscreen 宿主），需按 `device/scripts/fixture-screen-teardown.sh`
  统一收尾。状态：未上机（host-only）。
