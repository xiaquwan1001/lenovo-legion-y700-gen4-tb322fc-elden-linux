# arm64 ATL + ART 运行时编译与平板实测（Accelerrace，2026-12-22）

- 目标：把 ATL（含 r127 `0001` + 缺口修复 P0/P1/P2）与 `art_standalone` 编成 aarch64，部署到平板（TB322FC，
  内核 `7.4.0-rc6-debug-…`，aarch64 Debian rootfs）跑真实 APK Accelerrace（`org.asafonov.accelerace` 0.12，
  sha256 `fe705a1599e6ce0c86f6a288bc361c9ffb3f6885dcfcc0baacca1921fe7a5a9e`）。
- 结论：**运行时建成并在平板上跑通**（ARM aarch64 ELF；art/ATL 均 rc=0 构建；平板日志 `onCreate/onResume`、
  `onJsConfirm`、`setOnDismissListener called`、`showing the Dialog`，无 `NoSuchMethodError`、无 abort；
  无点击 30 s 后 `timed out waiting for the JsResult` 并 rc=124 自然退出）。
  **confirm→reload 点击闭环在同源 x86 构建上用 xdotool 实测**（见 §4；平板 headless weston 无输入注入协议）。

## 1. art_standalone aarch64（交叉编译）

- 脚本：`device/out/atl-arm64-20261222/build-art-cross.sh`；日志 `device/out/atl-arm64-20261222/build-art-cross.log`。
- 根 sysroot：`/home/xuqianhui/atl-arm64/rootfs`（`/opt/elden/arm64-sid` rsync，uid/gid→0 适配 bwrap 映射）。
- 交叉工具链（`/home/xuqianhui/atl-arm64/cross/{cc,cxx,pkg-config}`，`crosspkg/` 解包 `g++-15-aarch64-linux-gnu`）。
  逐次修掉的真失败（同一失败不原样重试）：
  1. `as: 未识别 -EL` → `cross/cxx` 的 `-B` 指向 `cross/bin`（aarch64 as）。
  2. `-lwolfssl` 找不到 + `libdl_bio` 传递依赖 `bionic_dlsym` 未解析 → 包装器加 `-L…/opt/atl-arm64/lib`
     与 `-Wl,-rpath-link,…/opt/atl-arm64/lib`。
  3. `<stdatomic.h>` 命中 gcc-cross C 头（C++ 下 `_Atomic` 报错）→ 建 `cross/gccdir/include`（除 `stdatomic.h` 外全软链）。
  4. 缺 `aarch64/disasm-aarch64.h` → rootfs 装 `libvixl-dev`（5.1.0），包装器加 `-I…/rootfs/usr/include/vixl`。
- 最终产物（rootfs 内 `/opt/atl-arm64`）：`bin/{dalvikvm,dex2oat,dx}`、`lib/art/lib*.so`、`lib/java/…`
  （`core-all_classes.jar` 等）、`lib/pkgconfig/art-standalone.pc`；`dalvikvm --help` 在 bwrap(arm64) 内可运行。

## 2. ATL aarch64（rootfs 内 native，qemu binfmt）

- 脚本：`rootfs/root/build-atl.sh` + `device/out/atl-arm64-20261222/build-atl-bwrap.sh`；
  日志 `build-atl-r127.log`（baseline）与 `build-atl-r127-worker.log`（合并 P0/P1/P2），均 `rc=0`。
- 修缺件：`libasound2-dev`（`alsa/asoundlib.h`）；`jni.pc` 指向 `/usr/lib/jvm/java-25-openjdk-arm64/include`；
  把 art-standalone.pc 的 prefix 由 host 路径改为 `/opt/atl-arm64`。
- 产物：`rootfs/opt/atl-arm64/bin/android-translation-layer` + `lib/aarch64-linux-gnu/`
  （`libandroid.so.0`、`java/dex/android_translation_layer/{api-impl.jar,ghax.jar,gstub.jar,natives/libtranslation_layer_main.so}`）。
- 运行时探针（bwrap 内）：`android-translation-layer --help` rc=0（需 `LD_LIBRARY_PATH=/opt/atl-arm64/lib/aarch64-linux-gnu:/opt/atl-arm64/lib/art:/opt/atl-arm64/lib`）。
- 打包：`device/out/atl-arm64-20261222/arm64-prefix.tar.zst`（172M，sha256 `35b45a29…`），
  `device-ctl put` → 平板 /tmp → `tar --zstd -xf -C /opt`（解到 `/opt/atl-arm64`，chmod a+rX）。

## 3. 平板实测（Accelerrace，headless weston，不抢物理屏）

- 设备侧脚本：`device/out/atl-arm64-20261222/device-run-accelerace.sh`（以 `xuqianhui1001` 起
  `weston --backend=headless --socket=atl-test`；ATL 环境 `HOME/TMPDIR/ANDROID_APP_DATA_DIR` 指向 /tmp 可写目录，
  `WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1 ATL_UGLY_ENABLE_WEBVIEW=1`，`GSK_RENDERER=cairo`）。
- 设备上补齐的部署缺件（均落在 prefix 内，不改系统包）：
  - 设备缺 `libspeechd.so.2` → 从 rootfs 拷 `libspeechd.so.2.6.0` 到 `/opt/atl-arm64/lib` + 软链；
  - 设备缺 `libvixl.so.5`（`libart-compiler.so` 的 JIT 依赖）→ 拷 `libvixl.so.5.1.0` + 软链；
  - `lib/java/dex/android_translation_layer` → 软链到 `lib/aarch64-linux-gnu/java/dex/android_translation_layer`
    （ATL 按 `lib/art/../java/dex/...` 找 `api-impl.jar`，meson multiarch libdir 装到了 `lib/aarch64-linux-gnu/java`）。
- 失败样本（保留现场）：`device/out/atl-arm64-20261222/arm3-atl.log` —— 缺 PATH/LD_LIBRARY_PATH 时 dex2oat 未能 exec，
  且默认 GSK Vulkan 在 weston headless 触发 `VK_ERROR_SURFACE_LOST_KHR` 后 GTK realize SIGSEGV（rc=139）。
- **成功样本**：`device/out/atl-arm64-20261222/arm4-atl.log`（141 行，NUL 已清）：
  - `- onCreate - yay!` / `- onResume - yay!`（L110/115）
  - `MyWebChromeClient.onJsConfirm(MyWebChromeClient.java:44)`（L131）
  - `AlertDialog.Builder setOnDismissListener called`（L138）
  - `showing the Dialog android.app.AlertDialog@e7c88a9`（L139）
  - `ATL script dialog: timed out waiting for the JsResult to be handled`（L141，30 s 无点击后）
  - 全程 `NoSuchMethodError`/`JNI DETECTED ERROR`/`Fatal signal`/`SIGSEGV` 计数 0；`atl_rc=124`（外层 60 s timeout）。
- 平板限制：headless weston 不支持 `virtual-keyboard`（`wtype` 实测 rc=1），也无 wlroots 输入注入，故**平板侧未做点击注入**；
  点击确认语义在同源代码的 x86 构建上实测（§4）。

## 4. 同源代码 x86 confirm→reload 实测（worker 合并补丁）

- 前缀：`device/out/atl-webview-dialogs-20261222-x86/prefix`（历史 `prefix` 的硬链副本，仅替换 3 个产物；
  `ninja -C build` 100/100 rc=0，新 `api-impl.jar` sha256 `e43e4b7e…`）。
- `run1`（无点击）：窗口 `Accelerrace` + `asafonov.org` 同时命中，`showing the Dialog` 后等待到 timeout；
- `run3`（xdotool 在对话框窗口 (74,30) 点击 OK）：`dismissing the Dialog` 后 16 s 内出现**第二次**
  `making an AlertDialog$Builder` / `showing the Dialog`（日志 `device/out/atl-webview-dialogs-20261222-x86/run3-clean-atl.log` L130-163），
  证明 `JsResult.first-wins` + async wait 让 `confirm()` 返回 true，`location.reload()` 生效、游戏重开再次撞车。

## 5. 复现入口/回退

- 构建：`bash device/out/atl-arm64-20261222/build-art-cross.sh` → `bash device/out/atl-arm64-20261222/build-atl-bwrap.sh atl-r127`（rootfs 内需先有 worker 合并树）。
- 部署：重打 `tar --zstd -C rootfs/opt atl-arm64` → `device-ctl put` → 设备 `tar --zstd -xf -C /opt`，再补 §3 三个缺件。
- 回退：平板侧 `rm -rf /opt/atl-arm64 /home/xuqianhui1001/atl-accelerace.apk /tmp/atl-run-*`；宿主侧删除
  `device/out/atl-arm64-20261222/` 与 rootfs work 树即可（不改系统包/分区，无设备写分区操作）。
