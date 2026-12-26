# atl-gap-r69-20261209 — `ViewGroup.setTransitionGroup(Z)V` 桩（spic 缺口收口）

## 内容
- `0001-ViewGroup-setTransitionGroup-stub.patch`：对 ATL `src/api-impl/android/view/ViewGroup.java`
  增加一个 no-op setter `public void setTransitionGroup(boolean)`（紧跟既有 `isTransitionGroup()` 之后）。
  根因：spic-v1.4.0 的 androidx compose 调用链把 `setTransitionGroup(Z)V` 解析到
  `AndroidComposeView`（APK 自带，继承 ATL 桩 `ViewGroup`）的上溯链，ATL 桩只有
  `isTransitionGroup()` 没有 setter ⇒ `NoSuchMethodError` → JNI DETECTED ERROR → SIGABRT。
- `hax-patched.jar`：按上述 patch 重编 `ViewGroup.java`（javac --release 8，classpath =
  旧 hax.jar + core-all/junit）后 `jar uf` 进 r49 的 hax.jar 的产物。
- `api-impl-dex.jar`：`dx --dex`（art_standalone out/host/linux-x86/bin/dx）产物，即
  已装进前缀 `~/.local/atl-gap-r69/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar` 的原件。

## 部署形态
不是对源树的常驻改动：源树 `out/atl-20261204/src/...` 一字未动；改动只落在
**新前缀** `~/.local/atl-gap-r69`（= `cp -a ~/.local/atl-20261204` 后仅替换上面这一个 dex jar）。
回退 = 删除 `~/.local/atl-gap-r69` 目录，基线 `~/.local/atl-20261204` 只读未动。

## 验证（2026-12-09，本轮实测）
- 阴性对照（改前，同一新前缀、同一枚 spic）：`attribution=java_class`，
  `java.lang.NoSuchMethodError: No virtual method setTransitionGroup(Z)V` + `Fatal signal 6 (SIGABRT)`
  （`out/atl-gap-r69/before/spic-v1.4.0/raw/atl.log`）。
- 改后：`attribution=ran_ok`、`java=0 signal=0`、窗口 `Simple Play Integrity Checker` 出窗
  （`out/atl-gap-r69/after/spic-v1.4.0/verdict.txt`）。
- 夹具：`scripts/atl-sandbox.sh --self-test` = PASS=15 FAIL=0；`atl-wrap-repro.sh --check` 缺项=0（未增加）。

## 退役条件
满足任一条即可删除本目录（连同前缀 `~/.local/atl-gap-r69`）：
1. ATL 上游 master 的 `ViewGroup` 自带 `setTransitionGroup(Z)V`（届时前缀重编即覆盖，本件作废）；
2. spic 语料退役（无 APK 再走该调用链），且 16 枚语料复跑读数不因删除本桩退化；
3. ATL 源树整体升级到含本桩的新基线（r70+ 重开前缀时并入源树）。
