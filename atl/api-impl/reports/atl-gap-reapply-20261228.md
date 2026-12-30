# ATL 功能面拓展 · r137 候选推进：r69/r71/r74 gap 补丁并回最新前缀树（spic + flower_finder 前后判据）

> 任务：taskboard `t-20261228-5756ce` 第 2 项（基于 r137 重基线结果 + `atl/reports/atl-maintainer-reply-r133-20261219.md` §5
> 「须有真实 APK 卡点 + 前后判据」）。
> 纪律：**host-only**（`vscreen` headless profile `lob-remake`）；零设备动作、零外发、未 commit/push；
> 未改历史报告/历史前缀原件（`atl-webview-dialogs-nits-20261222/prefix` sha 未变；新前缀/中间件全在 `device/out/atl-coverage-r137-20261228/`）。
> 报告路径 = 本文件；脚本 = `atl/api-impl/scripts/atl-gap-reapply.sh`；重基线 = `atl/reports/atl-coverage-rebaseline-r137-20261228.md`。

## 0. 数字结论（一页内）

| 项 | 读数 |
|---|---|
| 候选（真实 APK 卡点） | **`spic-v1.4.0` `ViewGroup.setTransitionGroup(Z)V` 缺失**（`NoSuchMethodError` → JNI DETECTED ERROR → SIGABRT，`java=4 signal=1 atl_rc=134`）与 **`views_widgets_samples_flower_finder` `Restarter`/`Resources$NotFound`**（androidx savedstate `IllegalStateException`，`service=4 signal=1 atl_rc=134`）—— 二者都是**最新前缀树（r110 系，上游 master 派生）没带上 r69/r71/r74 本地 gap 补丁** |
| 补丁并回 | 4 个既有补丁（`atl/api-impl/patches/`）：r69 `0001-ViewGroup-setTransitionGroup-stub`、r71 `0001-fragment-lifecycle-dispatch-defer`、r74 `0001-windowinsets-inset-stub`、r74 `0002-resources-sdk-from-targetSdk` |
| 并回入口 | `atl/api-impl/scripts/atl-api-impl-patch.sh`（staging 树 + javac + dx），新前缀 `device/out/atl-coverage-r137-20261228/prefix-gapfix`（`api-impl.jar` sha `e1ccca3f…`）；与主前缀**只差这一个 api-impl.jar**（`diff -rq` 恰 1 文件） |
| 单变量 A/B（3 枚 × 2 臂，只差 `api-impl.jar`） | **spic** `4-framework/java_class` → **`5-window/ran_ok`**（java 4→0、signal 1→0、atl_rc 134→124）；**flower_finder** `4-framework/system_service` → **`5-window/ran_ok`**（service 4→0、signal 1→0、atl_rc 134→124）；**demo_app（阴性对照）** 两臂都 `5-window/ran_ok`（不回归） |
| 判据脚本 | `atl/api-impl/scripts/atl-gap-reapply.sh`：`--self-test` **7/0**（1 正例 + 4 阴性对照 + 2 工程契约）；`--judge` 对已有 A/B 证据 → **PASS/ok**；`--run` 可复现（3 枚 × 2 臂经 `atl-sandbox.sh --run`） |
| 上机与否 | **未上机**（0 次设备运行）；只做宿主 x86-64 前缀 + vscreen headless |

**一句话**：r137 重基线把「推断严格 13/16」打成实测 10/16，差的 3 枚里 2 枚（spic + flower_finder）是
**本地 gap 补丁没并回最新树**——本报告用既有 4 个补丁重编新前缀（只换 `api-impl.jar` 一个产物），
2 枚 APK 由非 `ran_ok` 回到 `ran_ok`、阴性对照 `demo_app` 不回归；另 1 枚（Moonlight）是判据噪声，见重基线报告 §3.3。

## 1. 候选选择（为什么是它们）

r137 重基线（`atl/reports/atl-coverage-rebaseline-r137-20261228.md` §0/§2）实测严格 `ran_ok` **10/16**，
非 `ran_ok` 6 枚 = 期望 3 枚（`sample_unity_app` vulkan、`oculus×2` native_symbol）+ 意外 3 枚：

| 意外枚 | 归因 | 判 | 理由 |
|---|---|---|---|
| `spic-v1.4.0` | `4-framework/java_class`：`NoSuchMethodError: setTransitionGroup(Z)V` | **选中（主）** | 纯 Java 桩级缺口；r69 补丁已有（本地 `atl/api-impl/patches/atl-gap-r69-20261209/`），上游 `!374` 也在飞（same diff）；**最新树 dex/源树现查证明补丁不在**（`setTransitionGroup` 命中 0） |
| `views_widgets_samples_flower_finder` | `4-framework/system_service`：`Restarter …` | **选中（同批）** | 同一根因（树没带上 r71/r74 补丁）；dex `parseTargetSdkInt` 命中 0；`Activity.onPostCreate` 无 fragment 派发 |
| `Moonlight.V+.12.14.18` | `3-native/gl`（gl=1） | 不选（判据噪声，不在本报告） | 良性 `HACK: eglCreateContext failed for GLES1` 行命中 gl 正则；夹具修复 + 自测见重基线报告 §3.3（修后 `ran_ok`） |

排除：`oculus×2`（无真 OpenXR runtime，既定）、`sample_unity_app`（T105 决策③）、多进程/32 位（决策⑥/②）。

## 2. 补丁集与并回（命令可复现）

```bash
cd /home/xuqianhui/y700-elden
ATL_TREE=$PWD/device/out/atl-webview-dialogs-nits-20261222/src/android_translation_layer \
bash atl/api-impl/scripts/atl-api-impl-patch.sh \
  --work $PWD/device/out/atl-coverage-r137-20261228/patch-work-gapfix \
  --out-prefix $PWD/device/out/atl-coverage-r137-20261228/prefix-gapfix \
  --base-prefix $PWD/device/out/atl-webview-dialogs-nits-20261222/prefix \
  --patch atl/api-impl/patches/atl-gap-r69-20261209/0001-ViewGroup-setTransitionGroup-stub.patch \
  --patch atl/api-impl/patches/atl-r71-20261209/0001-fragment-lifecycle-dispatch-defer.patch \
  --patch atl/api-impl/patches/atl-r74-20261210/0001-windowinsets-inset-stub.patch \
  --patch atl/api-impl/patches/atl-r74-20261210/0002-resources-sdk-from-targetSdk.patch
```

读数（原样）：
- 补丁定位 `-p5`（r69）/ `-p2`（r71、r74×2）；要重编 **6** 个 Java 文件（`ViewGroup.java`、`Activity.java`、
  `FragmentTransaction.java`、`WindowInsets.java`、`Build.java`、`EarlyPackageParser.java`）；`javac` 仅一条 unchecked 提示。
- `class 数=20`，`api-impl.jar sha256 = e1ccca3f2de2411da538c18b1dbf2c0c797a64d44ffd6752f2dfbd37882d63db`。
- 与主前缀比对：`diff -rq --no-dereference <nits prefix> prefix-gapfix` **只 1 个文件不同**（`api-impl.jar`）⇒ 单变量。
- 另建只含 r69 的 `prefix-r69`（`api-impl.jar` sha `293cc375…`）做粒度对照：spic 单独加 r69 即 `ran_ok`（`run-prefix-r69/spic-v1.4.0/verdict.txt`）。

## 3. 前后判据（单变量 A/B；同 APK / 同 profile / 同夹具，只差 `api-impl.jar`）

| APK | 臂 | stage / attribution | counters | atl_rc | window_hit |
|---|---|---|---|---|---|
| `spic-v1.4.0` | **base**（nits 前缀） | `4-framework` / **`java_class`** | `java=4 native=0 gl=0 vulkan=0 webview=0 service=3 lifecycle=0 signal=1` | 134 | 1 |
| `spic-v1.4.0` | **fixed**（prefix-gapfix） | `5-window` / **`ran_ok`** | `java=0 … service=0 lifecycle=3 signal=0` | 124 | 1 |
| `views_widgets_samples_flower_finder` | **base** | `4-framework` / **`system_service`** | `java=0 … service=4 lifecycle=0 signal=1` | 134 | 1 |
| `views_widgets_samples_flower_finder` | **fixed** | `5-window` / **`ran_ok`** | `java=0 … service=0 lifecycle=3 signal=0` | 124 | 1 |
| `demo_app`（**阴性对照**） | **base** | `5-window` / `ran_ok` | `java=0 … lifecycle=3 signal=0` | 124 | 1 |
| `demo_app`（**阴性对照**） | **fixed** | `5-window` / `ran_ok` | 同 base（无回归） | 124 | 1 |

证据（`device/out/atl-coverage-r137-20261228/`）：
- base 臂 verdict = `<stem>/verdict.txt`（r137 16 枚 matrix 的同一份读数）；
  fixed 臂 = `run-prefix-gapfix/<stem>/verdict.txt`；r69 粒度对照 = `run-prefix-r69/spic-v1.4.0/verdict.txt`。
- 原始日志：`run-prefix-gapfix/<stem>/raw/atl.log`（spic 无 `NoSuchMethodError`；flower 无 `Restarter`）。
- `--run` 复跑（独立目录 `gap-reapply-ab/`）：同一脚本、`-t 70`，结果 `criteria PASS/ok`（见 `gap-reapply-ab-run.log`）。

## 4. 判据脚本（自检 + 阴性对照 + 可复现）

`atl/api-impl/scripts/atl-gap-reapply.sh`：

| 命令 | rc | 读数 |
|---|---|---|
| `bash atl/api-impl/scripts/atl-gap-reapply.sh --self-test` | 0 | **`self-test: PASS=7 FAIL=0`**：C1 POS（spic+flower 非 ran_ok→ran_ok、对照不回归 ⇒ PASS）；C2–C5 NEG（fixed 臂 spic 仍坏 / fixed 臂 flower 仍坏 / base 臂 spic 本来就 ran_ok / demo_app 对照回归 ⇒ 各自必红）；C6/C7 契约（4 个补丁在位 + 两个并回/沙箱脚本在位） |
| `bash atl/api-impl/scripts/atl-gap-reapply.sh --judge device/out/atl-coverage-r137-20261228 device/out/atl-coverage-r137-20261228/run-prefix-gapfix` | 0 | `criterion	PASS	ok` |
| `bash atl/api-impl/scripts/atl-gap-reapply.sh --run -o device/out/atl-coverage-r137-20261228/gap-reapply-ab -t 70` | 0 | 3 枚 × 2 臂经 `atl-sandbox.sh --run`，末行 `criterion	PASS	ok` |

判据（纯函数 `criterion_of`）：PASS ⇔ ① spic base 非 ran_ok 且 fixed `5-window/ran_ok`；② flower base 非 ran_ok
且 fixed ran_ok；③ `demo_app` 阴性对照两臂都 ran_ok。任一不满足即 `FAIL` + reason。

## 5. 与 r133 §5 的对应 & 上游口径

- r133 §5 第 2 条「候选须有真实 APK 卡点 + 前后判据」：
  - 卡点 = 两枚真实 APK（`spic-v1.4.0` 与 `views_widgets_samples_flower_finder`）的进程 abort 日志（§3 base 臂）；
  - 前后判据 = 同 APK、只差 `api-impl.jar` 一个产物（§3 表 + 证据路径）。
- 上游：`setTransitionGroup` stub ↔ 上游 **`!374`**（`api-impl: add ViewGroup.setTransitionGroup and WindowInsets.inset stub`，含 r69+r74/0001，opened）；
  r71（`Activity.onPostCreate` 分发 fragment `onActivityCreated`）↔ 上游 **`!376`**（`FragmentTransaction: onActivityCreated` 延后）；
  `resources-sdk-from-targetSdk`（r74/0002）↔ 路线 `S3` 的 issue 备料（`atl/runtime/reports/atl-resources-sdk-draft-20261220.md`）。
  **本轮零外发**（未 push / 未评论 / 未开 MR）；本轮工作只是**把已备料补丁并回当前树并补上前后判据**。

## 6. 边界 / 未证实 / 未修

- **未上机**：宿主 x86-64 前缀 + `vscreen lob-remake`；设备（aarch64）未跑。
- `prefix-gapfix` 是**宿主设备外**的一次性新前缀（`device/out/` 被 `.gitignore` 排除）；未改任何历史前缀/历史报告。
- r71 补丁含诊断探针（`ATL_LIFECYCLE_PROBE` 日志行）——只多打日志，不改语义；如后续上游化需按 `!376` 的干净版取。
- 该候选修的是「最新树丢补丁」的**回归**，不是新功能面；`!374`/`!376` 是否被维护者接受 **未证实**。
- 另 1 枚意外（Moonlight `gl` 判据噪声）不在本报告范围：已做夹具修复 + S18/S19 自测，见重基线报告 §3.3。
- 未改 `atl-sandbox.sh` 归因口径，只加一条良性行剥离（`^HACK: eglCreateContext failed for GLES1`）与两条自检。
