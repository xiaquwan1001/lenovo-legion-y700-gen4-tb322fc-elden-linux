# ATL 真墙①：原生库 wrap/导出表（T105 §3 P2 前置，2026-12-05 第十六轮 lane d）

> 性质：**主机侧**（零设备写、零外发、零 `:0` 建窗）。物料 = P0 的 `out/atl-20261204/src/{android_translation_layer,bionic_translation}` 与新前缀
> `~/.local/atl-wrap-20261205`（旧前缀 `~/.local/atl-20261204` 全程未改，见 §7 md5）。夹具 = `scripts/atl-run.sh`（未改）；vscreen profile = **lob-render**（lane d 独占，lane c 用 lob-remake）。
> 复现脚本 = `scripts/atl-wrap-repro.sh`（新）；补丁 = `patches-userland/atl-20261205/`；产物 = `out/atl-wrap-20261205/`。

## 0. 一句话

`failed to link libgame.so` **不是一件事，是 9 个符号**：2 枚是 ATL 的 `libandroid` 少导出两个 NDK 输入访问器（**窄改，已修，两枚补丁**），
7 枚是**整个 OpenSLES 库在我们前缀里根本不存在**（`slCreateEngine` + 6 个 `SL_IID_*`，不是 wrap 表能补的一行）。
修完 2 枚后卡点从 9 降到 7；用一次性实验桩补齐剩下 7 枚后 `libgame.so` **链接成功并跑满时间盒**（`finished linking libgame.so`、`lifecycle=3`、`signal=0`、`rc=124`）——
即这条链上再没有第二个未知墙，剩下的只是「OpenSLES 要不要装/怎么装」这个决策。

## 1. 复跑与原始报错块（改前基线，lob-render）

```bash
timeout -k 20 150 ./scripts/atl-run.sh -p lob-render -o out/atl-wrap-20261205/before -t 45 \
  out/atl-20261204/src/atl_test_apks/ndk_sample_endless_tunnel.apk
# ⇒ stage=3-native attribution=native_symbol，inner_rc=134，window_hit=1
```

`out/atl-wrap-20261205/before/ndk_sample_endless_tunnel/raw/atl.log:57-63` 原文（未删节，pid 3456015）：

```
W/[bionic_linker](3456015): ../linker/linker.c:955| WARNING: 
W/[bionic_linker](3456015): `out/atl-wrap-20261205/before/ndk_sample_endless_tunnel/appdata/ndk_sample_endless_tunnel.apk_/lib/libgame.so` is not a prelinked library
E/[bionic_linker](3456015): ../linker/linker.c:2929| ERROR: 
E/[bionic_linker](3456015): failed to link libgame.so
java.lang.IllegalArgumentException: Unable to load native library: out/atl-wrap-20261205/before/ndk_sample_endless_tunnel/appdata/ndk_sample_endless_tunnel.apk_/lib/libgame.so
	at android.app.NativeActivity.onCreate(NativeActivity.java:195)
A/android-translation-layer(3456015): java_vm_ext.cc:563] JNI DETECTED ERROR IN APPLICATION: JNI GetMethodID called with pending exception java.lang.IllegalArgumentException: Unable to load native library: …/libgame.so
```

同目录 `Fatal signal 6 (SIGABRT), code -6 (SI_TKILL)`（`atl.log:695`）。与 P1 报告 §1 第 5 行一致（换 profile 后仍复现）。
**第一次出现的那行不是根因**：`:2929` 是 `apkenv_relocate_image()` 的公共 `fail:` 标签（`linker/linker.c:2929`），
真正的原因要靠 `DL_ERR()` 的内容，而 `DL_ERR` **只写缓冲区不打日志**（`linker/linker.c:182-188`：`format_buffer(apkenv___linker_dl_err_buf, …)`），
只有同一行的 `DEBUG("dl_err filled:…")` 才把它漏出来；而 `DEBUG` 走 `_PRINTVF(3, …)` = `ANDROID_LOG_DEBUG`，
在 art 的 fake logd（`system/core/liblog/fake_log_device.c:188`，全局阈值默认 `ANDROID_LOG_INFO`）下被丢弃。
**这就是 P1 只看到一句 `failed to link` 的原因**——不是 linker 没报，而是报在了 DEBUG 级。

## 2. 未解析符号清单（两条独立证据链）

### 2.1 运行期：打开 DEBUG 才是「真·报错原文」

```bash
ANDROID_LOG_TAGS='*:v' LINKER_PRINT_MISSING_SYMBOLS_AND_DIE=1 \
  ./scripts/atl-run.sh -p lob-render -o /tmp/atl-wrap-syms out/…/ndk_sample_endless_tunnel.apk
grep -a "cannot locate symbol" /tmp/atl-wrap-syms/ndk_sample_endless_tunnel/raw/atl.log
```

读数（原件 `out/atl-wrap-20261205/evidence/runtime-first-missing-*.txt`）：

| 前缀状态 | 运行期报出的缺项 |
|---|---|
| 旧前缀（未打补丁） | `"AKeyEvent_getAction"`（PLT 阶段首缺）、`"SL_IID_BUFFERQUEUE"`（REL 阶段首缺） |
| +补丁 1 | `"AInputEvent_getDeviceId"`（PLT 首缺）、`"SL_IID_BUFFERQUEUE"` |
| +补丁 1+2 | `"slCreateEngine"`（PLT 首缺）、`"SL_IID_BUFFERQUEUE"` |
| +补丁 1+2+OpenSLES 实验桩 | **（空）** |

★ 读法（本轮实测）：`LINKER_PRINT_MISSING_SYMBOLS_AND_DIE=1` 分支里是 `return 0`（`linker/linker.c:1877-1879`），
**直接返回整个 `apkenv_reloc_library()`**，不是 `continue`；所以**每个重定位阶段只报第一枚**（PLT 一枚、REL 一枚）。
「运行期只看到 2 枚」≠「只缺 2 枚」，这是本轮最容易误判的一处。

### 2.2 静态：`nm -D` 全集 + 提供方差集（`scripts/atl-wrap-repro.sh`）

```bash
./scripts/atl-wrap-repro.sh -p ~/.local/atl-20261204 -o out/atl-wrap-20261205/repro-old-prefix
./scripts/atl-wrap-repro.sh                                   # 默认新前缀
```

- `unzip -p …ndk_sample_endless_tunnel.apk lib/x86_64/libgame.so` = 472624 B（418 行 `unzip -l` 里 x86_64 那份）；
- `readelf -d` 的 `DT_NEEDED` = `libandroid.so libEGL.so libGLESv2.so liblog.so libOpenSLES.so libm.so libdl.so libc.so`（8 条）；
  `PLTRELSZ=12936`、`RELASZ=15288`、`RELACOUNT=155`；
- `nm -D --undefined-only` = **164 枚**未定义；
- 提供方并集 = 15 个库 / 12608 个导出（`<prefix>/lib/x86_64-linux-gnu/{libc_bio,libpthread_bio,libdl_bio,libandroid,libstdc++_bio}` + `<prefix>/…/art/{liblog,libandroidfw}` + 宿主 8 枚）；
  另有 wrap 表本体 = 三个 `*_bio` 里 `bionic_` 去掉前缀的 227 枚（`libc_bio` 132 导出/114 个 `bionic_`、`libpthread_bio` 49/49、`libdl_bio` 46/8）；
- **差集（旧前缀）= 9 枚**：`AKeyEvent_getAction`、`AInputEvent_getDeviceId`、`slCreateEngine`、`SL_IID_BUFFERQUEUE`、`SL_IID_EFFECTSEND`、
  `SL_IID_ENGINE`、`SL_IID_ENVIRONMENTALREVERB`、`SL_IID_PLAY`、`SL_IID_VOLUME`；
- **差集（新前缀，+补丁 1+2）= 7 枚**：上面那 7 个 OpenSLES 符号。

两条链互相印证：运行期「每阶段首缺」全部落在静态差集里，且静态差集把 `return 0` 吃掉的后续缺项补齐。

## 3. 缺项点名（文件:行）——以及为什么这不是「wrap 表加一行」

shim linker 的解析顺序（`out/atl-20261204/src/bionic_translation/linker/linker.c`）：

1. `:1824` `dlsym(RTLD_DEFAULT, "bionic_" + sym)` → wrap 表（`bionic_*` 导出，`pthread_wrapper/libpthread.c` 等）
2. `:1826` `apkenv__do_lookup(si, sym, &base)` → 已加载 bionic lib 的 dynsym
3. `:1828` `dlsym(RTLD_DEFAULT, sym)` → **ATL 自己的库**（`libandroid.so.0` 等）或宿主 glibc
4. `:1835` `eglGetProcAddress(sym)` → 只对 `gl*` 前缀
5. 都不行 ⇒ `:1875` `DL_ERR("cannot locate symbol \"%s\" …")` → `:1877` 有 `LINKER_PRINT_MISSING_SYMBOLS_AND_DIE` 就 `return 0`，否则 `return -1`
   → 回到 `apkenv_relocate_image()` 的 `fail:` `:2929` `ERROR("failed to link %s\n")`。

| 缺项 | 该由谁提供 | 文件:行 | 判定 |
|---|---|---|---|
| `AKeyEvent_getAction` | ATL `libandroid` 导出（第 3 条路径） | `out/atl-20261204/src/android_translation_layer/src/libandroid/input.c:274`（**打补丁前** `b87f0455f` 上，该文件唯一的 `AKeyEvent_*` 就是 `AKeyEvent_getKeyCode`；全树 `grep -rn AKeyEvent` = 1 命中） | **窄改**：加一个函数即解（§4） |
| `AInputEvent_getDeviceId` | 同上 | 同文件 `:96`/`:106` 只有 `AInputEvent_getType`/`_getSource`，没有 `_getDeviceId` | **窄改**：加一个函数即解（§4） |
| `slCreateEngine` + 6×`SL_IID_*` | `libsles_standalone`（上游独立子项目） | `~/.local/atl-20261204/share/bionic_translation/cfg.d/bionic_translation.cfg:8` 写了 `libOpenSLES.so → libOpenSLES.so.1`，但**前缀里没有任何 `libOpenSLES*`**（`find ~/.local/atl-20261204 -name 'libOpenSLES*'` = 空；`nm -D` 三个 `*_bio` + `libandroid` 里 `SL_IID` = 0）；`grep -rn SL_IID` 两棵源码树 = **0 命中**（ATL 在本 checkout 里根本没有 OpenSLES 实现，`src/` 下只有 `api-impl{,-jni}/ghax/gstub/libandroid/main-executable/test-runner`） | **不是 wrap 表一行**：是「整个库缺失」，见 §7 下一最小实验 |

即：**「wrap 表缺行」这个假设本身不成立**——真正的两端是 ①`libandroid` 的 API 缺口（wrap 表的第 3 条路径）②一整块未构造的上游子项目。

## 4. 补丁（两枚，各做一件事）+ 构建读数

- `patches-userland/atl-20261205/0001-libandroid-add-AKeyEvent_getAction.patch`（+8 行）
- `patches-userland/atl-20261205/0002-libandroid-add-AInputEvent_getDeviceId.patch`（+9 行）

两者都是 `src/libandroid/input.c` 里的独立 hunk，各自都能单独打在 `b87f0455f` 的原始文件上（`patch -p1 --dry-run` 全绿；
打完后与本次实际编译树 `diff` = 完全一致）。实现风格照抄邻居：只在「有事件/无事件」两态返回常数，
`AKeyEvent_getAction` 直接给 0（`AKEY_EVENT_ACTION_DOWN`），并在注释里写清「我们只合成触摸事件（`make_touch_event`），真按键事件到不了这里」。

构建（**只重编 ATL，不碰 bionic_translation / art**；`build-slot take y700-elden:atl-wrap --jobs 6`）：

```
$ ninja -C out/atl-20261204/src/android_translation_layer/build -j6
[1/6] Compiling C object libandroid.so.0.p/src_libandroid_input.c.o
[2/6] Linking target libandroid.so.0
[3/6] Generating symbol file libandroid.so.0.p/libandroid.so.0.symbols
[4/6] Linking target libtranslation_layer_main.so
[5/6] Generating symbol file libtranslation_layer_main.so.p/libtranslation_layer_main.so.symbols
real 0m0.706s
```

装法（**绝不动旧前缀**）：`cp -a ~/.local/atl-20261204 ~/.local/atl-wrap-20261205`（783 M，0.5 s）后
只把 `build/libandroid.so.0` 覆盖进新前缀的 `lib/x86_64-linux-gnu/`，并重建 `libandroid.so` 符号链接。
md5 三态可核：`build/` = 新前缀 = `9023015994ebac5cfa5653ef6f56f5f1`，旧前缀 = `6707f5c8425a730fceb5a2d25d683a62`（未变）。
`nm -D --defined-only` 新前缀 `libandroid.so.0`：`AKeyEvent_getAction`、`AInputEvent_getDeviceId` 均在（227 个导出）。

## 5. 四枚 APK 复跑对照（`stages.tsv`，改前 `before/` vs 改后 `out/atl-wrap-20261205/<apk>/`）

| APK | 改前 stage/attribution (inner_rc) | 改后 stage/attribution (inner_rc) | 判据 | 结论 |
|---|---|---|---|---|
| `ndk_sample_endless_tunnel` | 3-native / **native_symbol**（134） | 3-native / **native_symbol**（134） | 缺项 9→7 | 卡点变小、未通（OpenSLES） |
| `gles3jni` | 3-native / **gl**（124） | 3-native / **gl**（124） | 应仍 `gl` | ✅ 不回归（两前缀各 1 次，读数一致） |
| `sample_sdl2_app` | 3-native / **gl**（124，`gdk_gl_context_make_current()` 失败 5 次） | 5-window / **ran_ok**（137，0 次） | 应仍 `gl` | ⚠ 判据不稳定，见 §6；方向上**变好** |
| `demo_app` | 5-window / **ran_ok**（124） | 5-window / **ran_ok**（124） | 应仍 `ran_ok` | ✅ 不回归 |

原始行：`out/atl-wrap-20261205/{before,}/<apk>/stages.tsv`。改后那 4 枚的命令：

```bash
for apk in ndk_sample_endless_tunnel gles3jni sample_sdl2_app demo_app; do
  ATL_PREFIX=$HOME/.local/atl-wrap-20261205 timeout -k 20 150 ./scripts/atl-run.sh -p lob-render \
    -o out/atl-wrap-20261205 -t 45 out/atl-20261204/src/atl_test_apks/$apk.apk; done
```

## 6. 一处必须写清的判据不稳（**与本补丁无关**，已做 A/B）

`sdl2` 从 `gl` 变成 `ran_ok`，看着像「补丁改了行为」，实测**不是**：

| 试验 | 前缀 | 携入的 `libandroid.so.0` | `-o` | 读数 |
|---|---|---|---|---|
| 1 | 旧 | 旧 | `out/…/before` | gl（5 次 GL 报错） |
| 2 | 旧 | 旧 | `out/…/before2` | gl（5） |
| 3 | 旧 | 旧 | `/tmp/atl-env-new`（=试验 6 的 out 目录） | gl（16 / 5） |
| 4 | 新 | **补丁** | `out/…/` | ran_ok（0） |
| 5 | 新 | **补丁** | `out/…/after2` | ran_ok（0） |
| 6 | 新 | **旧**（把旧前缀的 lib 拷进新前缀） | `out/…/ab-oldlib` | ran_ok（0） |
| 7 | 旧前缀的**整份拷贝**（`~/.local/atl-copy-test`，实验后已删；重建 = `cp -a ~/.local/atl-20261204 ~/.local/atl-copy-test`） | 旧 | `/tmp/atl-ab-copy` | ran_ok（0） |

⇒ 变量是「**ATL_PREFIX 是不是 binary RUNPATH 里那个目录**」（`readelf -d` 的 RUNPATH 硬编码 `…atl-20261204/lib/…/{art,java/dex/…/natives}`）：
只要前缀是别处的副本（试验 6/7），`gdk_gl_context_make_current()` 就**不再报错**、stage 从 3-native 升到 5-window；
换成同一 out 目录（试验 3）仍是 gl，故与 `ANDROID_APP_DATA_DIR`/产物目录无关。**机制未定**，本轮不据此改判任何东西，
只登记为下一轮低优先级待查项（`sdl2 的 gl` 这条判据在共享链上不稳定，不能当回归闸的单点）。

## 7. 结论与「下一最小实验」

**结论 = 前进但未通**：
- 前进：缺项 9 → 7，两枚 `libandroid` API 缺口修掉并实测跨过（运行期首缺从 `AKeyEvent_getAction` 变成 `AInputEvent_getDeviceId`，再变成 `slCreateEngine`）；
- 未通：剩下 7 枚全是 OpenSLES，**不是补丁能解决的一件事**，需要立项（本 lane 不自行决定装哪个）。

**下一最小实验（已在本轮用一次性实验桩验证过可行，只需把它变成正式件）**：
1. 造最小 OpenSLES 桩：导出 `slCreateEngine` + 6 个 `SL_IID_*` 数据对象（150 行以内，`slCreateEngine` 返回 `SL_RESULT_FEATURE_UNSUPPORTED`=12）。
   本轮验证件 = `out/atl-wrap-20261205/experiment/{libopensles_stub.c,libopensles_stub.so}`（**不是补丁、不进前缀**，只经 `LD_PRELOAD` 进了实验跑）。
2. 实测结果（`out/atl-wrap-20261205/experiment/ndk_sample_endless_tunnel/`）：
   `D/[bionic_linker] [0 finished linking libgame.so ]`；`stages.tsv` = `3-native / gl(计数器噪声) / inner_rc=124 / lifecycle=3 / signal=0 / window_hit=1`
   ⇒ **链接通过、Activity 活到时间盒结束、无 SIGABRT**。也就是说这条 APK 的硬墙到 OpenSLES 为止。
3. 二选一（**需裁决，属范围决策**）：
   a) 收上游 `libsles_standalone` 真实现（对齐「能力缺口默认上游化」）；b) 先落本机最小桩（音频不可用），与 a) 并列记账。
   建议 b) 先行 + 同时给上游报「ATL 缺 `libOpenSLES` provider」的缺口行——两者不互斥。
4. 落法（若走 b)）：把桩做成 `patches-userland/atl-20261205/0003-libopensles-…`（或独立 `patches-userland/atl-20261205-libsles/`），
   install 成 `<prefix>/lib/…/libOpenSLES.so.1`（cfg 第 8 行已经映射好了），再用 `scripts/atl-wrap-repro.sh --check` 应 rc=0 作为入口判据。

## 8. 回滚

```bash
# 1) 丢掉新前缀（旧前缀从未被写）
rm -rf ~/.local/atl-wrap-20261205            # 以及实验用的 ~/.local/atl-copy-test
# 2) 源码树回到 b87f0455f（out/atl-20261204/src/android_translation_layer 是独立 clone，不在本仓 git 里）
git -C out/atl-20261204/src/android_translation_layer checkout -- src/libandroid/input.c
# 3) 需要旧二进制时重编一次即可（上游状态 = 未改）
ninja -C out/atl-20261204/src/android_translation_layer/build -j6
```

新前缀是完整副本，删掉即恢复；两枚补丁只动 `src/libandroid/input.c`（+17 行、无 #include、无构建系统改动），`git checkout` 即净。

## 9. 纪律与越界核对

- **零设备**：未 ssh/adb/fastboot/scp；**零外发**：未 `git send-email`/`push`/`gh`/`glab`/`curl -X POST`，补丁只落仓。
- **不碰 `:0`**：全部 GUI 走 `vscreen exec`；本轮只用 profile **lob-render**（另 lane 用 lob-remake，未并发同一 profile）。
  收工读数见 LANE-d.md（`vscreen residue` 孤儿 0、`ps -eo pid,comm | grep android` = 0）。
- **时间盒/并发**：每次 APK 跑 `timeout -k 20 150 … -t 45/40`，单条串行（≤2 的上限没用满）。
- **SSOT**：未改 `INDEX.md`/`TASKS/**`/`versions/*`/`.pi/pending/ledger.jsonl`；未改 `scripts/atl-run.sh`。
- **越界自查**：本 lane 写到的仓内路径 = `reports/atl-native-wrap-20261205.md`、`scripts/atl-wrap-repro.sh`(新)、
  `patches-userland/atl-20261205/`、`out/atl-wrap-20261205/`、`.pi/plans/2026-12-05-ATL-P2沙箱与D12裁定/LANE-d.md`；此外只动了 `out/atl-20261204/` 下的上游 clone（源码 + 构建产物）。
