# atl-r71-20261209 — flower_finder 的 androidx Lifecycle 时序（fragment 派发延后）

## 内容

- `0001-fragment-lifecycle-dispatch-defer.patch`（**交付补丁**）：对 ATL `b87f0455` 树做两处改动
  1. `src/api-impl/android/app/FragmentTransaction.java`：`addFragment()` 保留 attach / `onCreate` /
     `onCreateView` / `onViewCreated`，**删掉** commit 现场的 `onActivityCreated` / `onStart` / `onResume`；
  2. `src/api-impl/android/app/Activity.java`：`onPostCreate()` 里补 `fragment.onActivityCreated(savedInstanceState)`
     （`onStart` / `onResume` 的 fragment 循环原本已有），并加**只打日志**的 `ATL_LIFECYCLE_PROBE` 探针
     （反射读 APK 侧 `getLifecycle().getCurrentState()`；只读，不设状态）。
- `diagnostic/0001-diagnostic-flutter-jni-stubs.patch`（**不进交付档**）：为 PiliNara 探针前缀
  `~/.local/atl-r71-probe` 加的 3 个诊断桩（`android.media.session.MediaController` 的 `Callback`/`PlaybackInfo`、
  `android.app.Activity.setMediaController`、`android.media.Image` + `android.hardware.HardwareBuffer`）。
  apply 顺序 = 先 `0001` 再本件。

## 根因（一句话）

`androidx.core.app.ComponentActivity.onCreate` 在 `super.onCreate` 之后调 `ReportFragment.injectIfNeededIn`；
该函数 `commit()` + `executePendingTransactions()`，而 ATL 的 `FragmentTransaction.addFragment` 在 commit 现场
就同步派发 `onActivityCreated` ⇒ `ReportFragment` 把 androidx `LifecycleRegistry` 从 `INITIALIZED` 推到 `CREATED`
（再 `onResume` 推到 `RESUMED`）⇒ 随后 `androidx.activity.ComponentActivity.onCreate` 的
`SavedStateRegistryController.performRestore` 判 `getCurrentState() != INITIALIZED` 并抛
`Restarter must be created only during owner's initialization stage`。AOSP 里这段派发由宿主 Activity 在
`onCreate` 返回后（`FragmentManager.dispatchActivityCreated`）统一做，commit 现场只做结构动作。

## 部署形态

不是对源树的常驻改动：源树 `out/atl-20261204/src/...` 一字未动。改动只落在新前缀
`~/.local/atl-r71`（= `cp -a ~/.local/atl-gap-r69` 后仅替换
`lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar`，sha `f861857a…`）。
构建链（留痕 `out/atl-r71/patch-work/`）：`javac --release 8`（cp = r69 的 `hax.jar` + art 的
core-all/core-junit/junit-runner `classes.jar`）→ `jar uf` → `dx --dex`（**必须**用
`out/atl-20261204/src/art_standalone/out/host/linux-x86/bin/dx`；前缀自带 `bin/dx` 缺 `framework/dx.jar`）。

## 验证（2026-12-09 本轮实测）

- 阴性对照（只探针、无语义改动，同前缀）：`stage=4-framework / attribution=system_service`，
  `IllegalStateException: Restarter …`（`out/atl-r71/probe2-flower/…/raw/atl.log:126-132`）。
- 改后：`stage=5-window / attribution=ran_ok`，窗口 `RecyclerView Sample`，事件序列
  `INITIALIZED@postCreated → STARTED@postStarted → RESUMED@postResumed`（`out/atl-r71/fix-flower/`）。
- 零回归：默认档 5 枚 + spic 与 r69/r51 读数逐项一致；`sample_unity_app` 的 `3-native/vulkan`
  在 r69 前缀对照下逐项相同（既有 RUNPATH 面，非本轮回归）。`demo_app` 截图 444 色。
- 残留（本轮不修）：改后 flower 仍死在 `Resources$NotFoundException: Resource ID #0x7f07009a`（资源面）。

## 回退

`rm -rf ~/.local/atl-r71 ~/.local/atl-r71-probe` ⇒ 回到 `~/.local/atl-gap-r69` 语义。
基线 `~/.local/atl-20261204`（sha `068ceb32…`）与 `~/.local/atl-gap-r69`（sha `75475ab0…`）本轮只读未动。

## 退役条件

满足任一条即可删除本目录（连同两个前缀）：

1. ATL 上游把 fragment 生命周期派发改回宿主 Activity 驱动（届时 `git log src/api-impl/android/app/FragmentTransaction.java` 可见）；
2. `views_widgets_samples_flower_finder` 语料退役，且默认档语料读数不因删除本桩退化；
3. 源树整体升级到含本改动的基线（r72+ 重开前缀时并入源树）。
