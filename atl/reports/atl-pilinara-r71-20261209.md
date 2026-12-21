# ATL 第七十一轮（lane a）：服务面补完 + 安卓版 PiliNara + limbus 能否用 ATL 替代 droidloom

> 性质：**纯主机侧**。零设备写、零外发、未 `git commit`/`push`。全部运行走 `vscreen` profile `lob-remake`（`:0` 断言从未绕过）。
> 构建槽位：`build-slot take y700-elden:atl-r71 --jobs 8`（20:05:29）→ 收工 `drop`（见 §5）。
> 前缀纪律：基线 `~/.local/atl-20261204`（sha `068ceb32…`）与 r69 基线 `~/.local/atl-gap-r69`（sha `75475ab0…`）**只读未动**；
> 本轮新前缀 = `~/.local/atl-r71`（交付档，sha `f861857a…`）+ `~/.local/atl-r71-probe`（诊断档，sha `a19c6c56…`），回退 = `rm -rf` 这两个目录。
> 证据路径一律相对仓库根；行号 = 该 `atl.log` 的实际行号（`grep -a -n` 可复跑）。

---

## 0. 三张判词表（结论先行）

| # | 事项 | 判词 | 状态 |
|---|---|---|---|
| **A1** | flower_finder 的 androidx `Restarter`（`performRestore` 时序） | **根因已定位并已实现 1 处最小语义改动**：ATL 的 `FragmentTransaction.commit()` 在 commit 现场就同步派发 fragment 的 `onActivityCreated/onStart/onResume`，把 androidx `LifecycleRegistry` 从 `INITIALIZED` 推到 `CREATED/RESUMED`，而 `performRestore` 要求仍是 `INITIALIZED`。修法 = 按 AOSP 时序把这三个回调**交还宿主 Activity 派发**（`onPostCreate`/`onStart`/`onResume`）。改后 `4-framework/system_service` → **`5-window/ran_ok`**，窗口 `RecyclerView Sample`。 | ✅ 已实现，零回归（§1.5） |
| **A2** | 安卓版 PiliNara（Flutter）on ATL | **两档分开判**：① `arm64-v8a` APK = **ABI 面墙**（ATL 只跑宿主 x86_64 原生库，Flutter 自己报 `Looked for: [x86_64, x86], but only found: [arm64-v8a]`）；② `x86_64` APK = 引擎**能装载**，卡在 **ATL api-impl 缺类/缺方法**（`android.media.session.MediaController$Callback` → 补桩后 `android.media.Image` → 再补后 `Bitmap.copyPixelsFromBuffer`/`Path.conicTo`）。**不是 native .so 缺符号**（静态硬缺口 0），**也还没走到 Impeller**。 | ✅ 有判词；引擎/Impeller 面 = 未测（下一步明确） |
| **A3** | limbus 能否用 ATL 替代 droidloom 跑起来 | **不能**。三重**独立**否决：① **ABI**（limbus 原生库只有 `lib/arm64-v8a` 19 枚，含 `libil2cpp.so` 181 MB / `libunity.so` 24.7 MB / `libcovault-appsec.so`；ATL 前缀是 x86_64 宿主，无跨架构执行）；② **形态**（AppSealing 明文有 `app_process` 身份校验 + `/proc/self/maps` 按库名扫描，ATL 进程是宿主 ELF `android-translation-layer`，不是 `app_process64`/zygote）；③ **判定体**在密文（`assets/AppSealing/*`，熵≈8），r49 已判「免重编 = 0」，换运行时改不了判定体。另：完整性面（Play Integrity）在 ATL 上与 droidloom 同属结构性不满足。 | ✅ 有判词 + 推翻条件（§3.4） |

---

## 1. A1：flower_finder androidx `Restarter` —— 探针 → 机制 → 最小语义改动

### 1.1 探针（只打日志，不写状态；沿用 r69 报告 §2「下一动作建议」）

实现（`patches-userland/atl-r71-20261209/0001-…patch` 内的 `ATL_LIFECYCLE_PROBE` 段）：在 ATL `api-impl` 的 `android.app.Activity` 桩里加一个**反射**探针
`Activity.probeLifecycle(where)`：`getClass().getMethod("getLifecycle")` → `lifecycle.getClass().getMethod("getCurrentState")`，
每行打 `where / activity / 实例 hash / onCreate 调用次数 / state / lifecycle 实现类`。探针只读状态，**不设状态**（硬凑 `INITIALIZED` 属伪造，未做）。
挂点 = `onCreate` 入口/出口 + `dispatchActivityPost{Created,Started,Resumed}` + `FragmentTransaction.addFragment` 的前后。

```bash
# 探针档（只有探针，无语义改动）：
ATL_PREFIX=$HOME/.local/atl-r71 ATL_P2_OUT=out/atl-r71/probe2-flower \
  scripts/atl-sandbox.sh --run out/atl-20261204/src/atl_test_apks/views_widgets_samples_flower_finder.apk -t 90
grep -a -n 'ATL_LIFECYCLE_PROBE\|IllegalStateException: Restarter' \
  out/atl-r71/probe2-flower/views_widgets_samples_flower_finder/raw/atl.log
```

**实测读数（`out/atl-r71/probe2-flower/…/raw/atl.log:126-132`，逐字）**：

```
126: stub-onCreate-entry … state=INITIALIZED lifecycle=androidx.lifecycle.LifecycleRegistry
127: stub-onCreate-exit  … state=INITIALIZED lifecycle=androidx.lifecycle.LifecycleRegistry
128: commit-before-attach … state=INITIALIZED
129: commit-before-onActivityCreated … state=INITIALIZED
130: commit-after-onActivityCreated  … state=CREATED      ← 状态在这里被推走
131: commit-after-onResume           … state=RESUMED
132: java.lang.IllegalStateException: Restarter must be created only during owner's initialization stage
     at androidx.savedstate.SavedStateRegistryController.performRestore(SavedStateRegistryController.java:58)
```

⇒ r69 的猜测「`performRestore` 时刻 State ≠ INITIALIZED」**成立**，但**不是** `ComponentActivity` 自己推进的：
AppCompat 链路是 `ComponentActivity.onCreate` → `super.onCreate`（= ATL 桩，此处仍 `INITIALIZED`）→
`androidx.core.app.ComponentActivity.onCreate` 里 `ReportFragment.injectIfNeededIn(this)`（smali 证据：`out/atl-r71/smali-flower/out/androidx/core/app/ComponentActivity.smali:170-176`
= `super.onCreate` 后紧跟 `ReportFragment;->injectIfNeededIn`）→ 该函数 `beginTransaction().add(...).commit()` + `executePendingTransactions()` →
**ATL 的 `FragmentTransaction.addFragment` 同步调 `onActivityCreated`** → `ReportFragment.onActivityCreated` 派发 `ON_CREATE` → `LifecycleRegistry` 变 `CREATED`。
回到 `androidx.activity.ComponentActivity.onCreate` 的 `performRestore`（`…/androidx/activity/ComponentActivity.smali:359,364`）时就已不是 `INITIALIZED`。
`performRestore` 的判据本身写在 `…/androidx/savedstate/SavedStateRegistryController.smali`（`getCurrentState() != INITIALIZED` ⇒ throw；见同文件 84-96 行）。

**AOSP 为什么不会这样**：`FragmentManager.dispatchActivityCreated()` 是由宿主 Activity 在 `onCreate` **返回之后**（`onPostCreate` 段）统一派发的；
`commit()` 现场只做结构动作。ATL 把 fragment 生命周期压进 `commit()`，等价于「事务提交即宣告 activity-created」，时序提前了一整拍。

smali 取证命令（可复跑，产物已落盘）：
```bash
cd out/atl-r71/smali-flower && unzip -o -q ../../atl-20261204/src/atl_test_apks/views_widgets_samples_flower_finder.apk 'classes*.dex'
java -cp "$(find /home/xuqianhui/android-dev/sdk/cmdline-tools/latest/lib/external -name 'smali-baksmali-3.0.3.jar'):…" com.android.tools.smali.baksmali.Main d classes.dex -o out
grep -n 'Restarter must be created' -r out   # → androidx/savedstate/SavedStateRegistryController.smali:93
```

### 1.2 最小语义改动（1 处语义，2 个文件）

| 文件 | 改动 | 理由 |
|---|---|---|
| `src/api-impl/android/app/FragmentTransaction.java` | `addFragment()` 保留 attach / onCreate / onCreateView / onViewCreated，**删掉** `onActivityCreated/onStart/onResume` | 与 AOSP「commit 只做结构动作」对齐 |
| `src/api-impl/android/app/Activity.java` | `onPostCreate()` 增加 `fragment.onActivityCreated(savedInstanceState)`（`onStart`/`onResume` 循环原本已有） | 与 `Activity.performCreate → FragmentManager.dispatchActivityCreated` 对齐 |

补丁 = `patches-userland/atl-r71-20261209/0001-fragment-lifecycle-dispatch-defer.patch`（105 行，含探针段；探针只打日志）。
构建（幂等、可复跑，全部留痕在 `out/atl-r71/patch-work/`）：
```bash
# javac --release 8（cp = r69 的 hax.jar + art 的 core-all/core-junit/junit-runner）→ jar uf → dx --dex
# 见 out/atl-r71/patch-work/{src,out,hax-r71.jar,api-impl.jar}
java … dx --dex --output=api-impl.jar hax-r71.jar
cp api-impl.jar ~/.local/atl-r71/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar
```
（`~/.local/atl-r71` 由 `cp -a ~/.local/atl-gap-r69` 建，**只替换这一个 dex jar**；`dx` 需用 art 树里的那份：
`out/atl-20261204/src/art_standalone/out/host/linux-x86/bin/dx`，前缀自带的 `bin/dx` 因缺 `framework/dx.jar` 不可用 —— 本轮实测踩到，已记在 §5。）

### 1.3 改后读数（同一枚 APK、同一前缀、只差 jar）

| | 探针档（= 改前语义，阴性对照） | 改后 |
|---|---|---|
| verdict | `stage=4-framework` `attribution=system_service` `service=4 signal=1` | **`stage=5-window` `attribution=ran_ok`** `lifecycle=2` |
| 窗口 | `com.example.recyclersample`（无内容） | **`RecyclerView Sample`**（960×540 出窗） |
| 生命周期事件序列 | `INITIALIZED →(commit)→ CREATED → RESUMED` → throw | `INITIALIZED@postCreated → STARTED@postStarted → RESUMED@postResumed` |
| 原始件 | `out/atl-r71/probe2-flower/…/raw/atl.log:126-132` | `out/atl-r71/fix-flower/…/verdict.txt` + `…/raw/atl.log:126-139` |

改后仍有一处**新的**（与 Restarter 无关的）缺口，如实记：`Resources$NotFoundException: Resource ID #0x7f07009a`
（`out/atl-r71/a1-flower-fix/…/raw/atl.log:147` 起 6 次，末尾 `JNI GetObjectClass` → SIGABRT，`atl_rc=134`），
属 `android.content.res.Resources` 面，**本轮不修**（不在 A1 授权内）。
截图：`out/atl-r71/a1-flower-fix/window.png`（该档窗口像素 `colors=1` —— 建窗但首帧即被上面的资源异常打断，属真实读数，非抓取失败；抓取管线自证见 §1.5 `demo_app` 的 444 色帧）。

### 1.4 零回归（默认档 5 枚 + spic + flower）

| APK | r71（带本轮补丁） | 对照 | 结论 |
|---|---|---|---|
| `demo_app` | `5-window/ran_ok`，窗口 `demo_application`，`window.png` **444 色** | r69 前缀同跑：`5-window/ran_ok` 444 色（`out/atl-r71/ctrl-demo-r69/`） | 一致 |
| `gles3jni` | `5-window/ran_ok`，`GLES3JNI` | r51 基线 11/16 里同项 `ran_ok` | 一致 |
| `sample_sdl2_app` | `5-window/ran_ok`，`Game` | 同上 | 一致 |
| `ndk_sample_endless_tunnel` | `5-window/ran_ok`，`Endless Tunnel` | 同上 | 一致 |
| `sample_unity_app` | `3-native/vulkan`、`atl_rc=10`、窗口 `My project` | **r69 前缀同跑 = 逐项相同**（`out/atl-r71/ctrl-unity-r69/`） | 非本轮回归；T105「已知判据不稳：`ATL_PREFIX` 是否为 binary RUNPATH 里那个目录」的既有态 |
| `spic-v1.4.0` | `5-window/ran_ok`，`Simple Play Integrity Checker` | r69 报告 §1「改后」= `5-window/ran_ok` | 一致（`ViewGroup.setTransitionGroup` 桩仍在，前缀继承自 r69） |
| `flower_finder` | `5-window/ran_ok` | r69 = `4-framework/system_service` | **改善（= 本轮目标）** |

逐枚原始件：`out/atl-r71/reg-*/sandbox/<apk>/verdict.txt`；一串跑日志 `out/atl-r71/logs/regress.log`。
`atl_rc=124` 是 `-t 60` 到点被收尸的正常值（r51 同口径）。

### 1.5 A1 判词

**缺口归层 = ATL api-impl 的 fragment 派发时序**（不是「缺系统服务」，也不是单签名缺方法）；**可实现且已实现**，代价 = 2 文件 + 1 处语义；
**禁止项遵守**：探针只读、未伪造 `INITIALIZED`；**零回归**：默认档 5 枚 + spic 与 r69/r51 读数逐项一致，flower 按预期从 `system_service` 转 `ran_ok`。

---

## 2. A2：安卓版 PiliNara on ATL

### 2.1 取件（版本 + sha256，全部与 GitHub release 的 `digest` 字段独立核对）

| 件 | 大小 | sha256 | release digest 核对 |
|---|---|---|---|
| `PiliNara_android_2.2.1-5b5fd2004+6286_arm64-v8a.apk` | 26 924 518 B | `650b5e66…1ed1dea` | ✅ 相同 |
| `PiliNara_android_2.2.1-5b5fd2004+6286_x86_64.apk` | 27 852 970 B | `94ba20de…1d6348d0` | ✅ 相同 |

```bash
timeout -k 60 300 gh release list -R Starfallan/PiliNara            # → 2.2.1 Latest 2026-12-09T05:20:14Z
gh release view 2.2.1 -R Starfallan/PiliNara --json assets          # → digest 字段（见上表右列）
gh release download 2.2.1 -R Starfallan/PiliNara -p 'PiliNara_android_2.2.1*arm64-v8a.apk'
```
**踩坑（如实记）**：`aria2c -x16 -s16 -k1M` 对本 release 下载到**完整字节数但 sha 不符**（`824ec690…` ≠ digest ⇒ 内容坏），
改用 `gh release download` 一次即对。故最终件用 gh 取，`aria2c` 这条路在本件上判**不可用**（不是慢，是坏）。
落盘：`out/atl-r71/apk/` + `out/atl-r71/apk/SHA256SUMS`（含版本串）。

### 2.2 三档运行 + 静态面（"能区分三层"的取证）

| 档 | 前缀 | 结果 | 关键原始行 |
|---|---|---|---|
| ① `arm64-v8a` × r71（交付档） | `~/.local/atl-r71` | `stage=4-framework` `attribution=java_class` `java=12` `window_hit=1`（标题 `com.example.pilinara`、`colors=1` 黑壳） | `out/atl-r71/a2-pilinara-r71/…/raw/atl.log:156` `NoClassDefFoundError: Failed resolution of: Landroid/media/session/MediaController$Callback;`（栈：`androidx.startup.InitializationProvider.onCreate` → `ATLProvider.getContentProvider`） |
| ①' `arm64-v8a` × r69（**阴性对照：无本轮补丁**） | `~/.local/atl-gap-r69` | **与①逐项相同**（`java_class`、`java=12`、同一行） | `out/atl-r71/a2-pilinara-arm64-ctrl-r69/…/verdict.txt` |
| ② `arm64-v8a` × 诊断桩前缀 | `~/.local/atl-r71-probe` | 桩层墙抹平后**立刻撞 ABI**：`E/FlutterLoader: Could not find 'libflutter.so'. Looked for: [x86_64, x86], but only found: [arm64-v8a].` | `out/atl-r71/a2-pilinara-probe/…/raw/atl.log:157` |
| ③ `x86_64` × 诊断桩前缀 | `~/.local/atl-r71-probe` | **引擎装载成功**（`bionic_linker` 载 `libflutter.so`，只剩 `pthread_*` 的良性 wrap 告警）→ JNI 注册失败：`STRAWTOGRASP: FindClass(android/media/Image) returning NULL` → `E/flutter … Could not locate Image class` → `FATAL library_loader.cc(25)` | `out/atl-r71/a2-pilinara-x86_64-probe/…/raw/atl.log:169-171` |
| ③' 同上 + `android.media.Image`/`HardwareBuffer` 桩 | 同上 | 墙再前移一格：`GetMethodID(… conicTo,(FFFFF)V)` / `GetMethodID(… copyPixelsFromBuffer,(Ljava/nio/Buffer;)V) returning NULL` → `Could not locate Bitmap.copyPixelsFromBuffer method` → FATAL | `out/atl-r71/a2-pilinara-x86_64-probe2/…/raw/atl.log:169-172` |

诊断桩（②③档用）**不在交付补丁里**，单独放 `patches-userland/atl-r71-20261209/diagnostic/0001-diagnostic-flutter-jni-stubs.patch`，
只装进 `~/.local/atl-r71-probe`；回退 = `rm -rf ~/.local/atl-r71-probe`。共 3 个桩：`android.media.session.MediaController`（补 `Callback`/`PlaybackInfo` 与 5 个方法）、
`android.app.Activity.setMediaController`、`android.media.Image` + `android.hardware.HardwareBuffer`。
**只做了 1 轮加固就停**（第 2 轮墙已移到 `Bitmap`/`Path`，属 `android.graphics` 长尾，继续补等于把整条 graphics 面桩化，超出本轮授权）。

**native .so 需求面（静态，用仓内既有夹具复算）**：
```bash
for lib in libflutter.so libcnativeapi.so libmpv.so libmediakitandroidhelper.so; do
  scripts/atl-wrap-repro.sh -a out/atl-r71/apk/PiliNara_android_2.2.1-5b5fd2004+6286_arm64-v8a.apk \
    --abi arm64-v8a -l $lib -p $HOME/.local/atl-r71 -o out/atl-r71/apk-libs/repro-$lib --check --quiet
done
```
读数（`out/atl-r71/apk-libs/repro-*/`）：`libflutter.so` 缺项 3 枚 = `OPENSSL_memory_{alloc,free,get_size}`，且
`aarch64-linux-gnu-readelf --dyn-syms` 实测三者均为 **`WEAK UND`**（弱未定义 ⇒ 不解析也合法）；
`libcnativeapi.so` / `libmpv.so` / `libmediakitandroidhelper.so` 缺项 **0**。
`DT_NEEDED`：`libflutter.so` = `libc/libdl/libm/libandroid/libEGL/libGLESv2/liblog/libjnigraphics`（ATL 前缀全部有）。

### 2.3 A2 判词（三层分开说）

| 面 | 判词 | 依据 |
|---|---|---|
| **Flutter/Impeller 引擎面** | **还没成为墙**（未被证伪，也未被证实）：x86_64 变体能把引擎装进进程，但引擎在 JNI 注册阶段就被 ATL 缺类/缺方法打断，**Impeller 一帧都没画** | ③/③' 两条 `library_loader.cc(25) Check failed`；两档 `window.png` 均 `colors=1` |
| **ATL 桩层缺签名/缺类** | **当前正在撞的墙，且是第 1 道**：`android.media.session.MediaController$Callback`（缺内部类）→ `android.media.Image`（缺类）→ `Bitmap.copyPixelsFromBuffer`/`Path.conicTo`（缺方法） | ①/③/③' 三处原始行；`unzip -l hax.jar` 实测 `MediaController.class` 在、`MediaController$Callback.class` 不在 |
| **native .so 缺符号** | **不是墙**：静态硬缺口 0（3 枚弱符号） | `atl-wrap-repro --check` + `readelf --dyn-syms` |
| （额外一类，任务没列但实测存在）**ABI/跨架构** | **arm64 APK 在 x86_64 宿主上结构性不可跑**：ATL 是「x86_64 Android 用户态 → 宿主 glibc」的翻译层，不做机器码翻译。要跑 PiliNara 必须用 release 里的 `x86_64` 变体 | ②的 Flutter 报错 + `demo_app`/`sample_unity_app` 等语料全是 `lib/x86_64/`，而 limbus/PiliNara-arm64 是 `lib/arm64-v8a/` |

### 2.4 窗口证据与截图

| 档 | `verdict.txt` | 截图 | 说明 |
|---|---|---|---|
| ① arm64 × r71 | `out/atl-r71/a2-pilinara-r71/sandbox/…/verdict.txt` | `out/atl-r71/a2-pilinara-r71/window.png` | 960×540，标题 `com.example.pilinara`，`colors=1`（ATL 先建窗、App 在 provider 阶段就 abort ⇒ 黑壳，**不是抓取失败**） |
| ③ x86_64 × 诊断桩 | `out/atl-r71/a2-pilinara-x86_64-probe/sandbox/…/verdict.txt` | —（窗口在主窗映射前就 abort，采样窗口期无窗，`capture.log` 有 `not found` 记录） | 诚实记「无帧」 |
| 抓取管线自证 | — | `out/atl-r71/reg-demo_app/window.png`（444 色）、`out/atl-r71/reg-gles3jni/window.png`（`GLES3JNI` 实渲染） | 同一支 `xwin_capture`+PNG 管线，说明上表的 `colors=1` 是内容读数而非常工具失效 |

抓取方式（不落 `:0`）：`vscreen exec lob-remake -- out/atl-t108-20261205/bin/xwin_capture $(cat /tmp/vscreen/lob-remake/display) @any <out.ppm>`，
每 8 s 一帧，取色彩数最多的一帧转 PNG；封装脚本 `out/atl-r71/run-with-shot.sh`（只读复用既有 `xwin_capture`，不改 `scripts/`）。

---

## 3. A3：limbus 能否用 ATL 替代 droidloom 跑起来

### 3.1 输入（先例引用，不重推）

| 输入 | 关键读数 | 用途 |
|---|---|---|
| `reports/limbus-verdict-r69-20261209.md` | 4 条剩余路线（R-a/R-b/R-c/R-d），推荐 R-d 放弃；「免重编 = 0」 | droidloom 侧的结论底账 |
| `reports/limbus-appsealing-static-r49-20261208.md` | 24 行四分类 = 已阴性 10 / 免重编可改 1 / 须重建 image 2 / **架构性不可达 10**；`libcovault-appsec.so` sha `eded729f…` | 反作弊面可达性 |
| `archive/20261219-reports-old/triage-20261202.md` §1 | 死亡真因 = AppSealing 2.35.1 `Root_Detection=1`（ErrCode 20059），与 GMS 无关 | 现象基线 |
| `archive/20261219-reports-old/c3-pi-tiers-closeout-20261110.md` | PI 三档：BASIC/DEVICE 不满足、STRONG 结构性不可达 | 完整性面天花板（与运行时无关） |

### 3.2 本轮自己复算的读数（命令 + 原始输出）

```bash
# ① ABI（决定性）：limbus 原生库只有 arm64-v8a
unzip -l out/limbus-howto-20261205/split.arm64_v8a.apk | awk '{print $4}' | grep '^lib/' | cut -d/ -f2 | sort -u   # → arm64-v8a
unzip -l out/limbus-howto-20261205/base.apk | grep -c '^.*lib/'                                                       # → 0（base 无 case，原生库全在 split）
# ② 引擎/反作弊 .so 架构与依赖（out/atl-r71/logs/limbus-static-recheck.txt）
file lib/arm64-v8a/{libil2cpp.so,libunity.so,libcovault-appsec.so}      # 3 枚全 ELF aarch64
aarch64-linux-gnu-readelf -d lib/arm64-v8a/libunity.so | grep NEEDED   # libmain/libandroid/liblog/libz/libEGL/libmediandk/libm/libdl/libc
# ③ AppSealing 明文判定面复核（out/atl-r71/logs/limbus-static-recheck.txt）
strings -a lib/arm64-v8a/libcovault-appsec.so | grep -c app_process                 # → 3
strings -a lib/arm64-v8a/libcovault-appsec.so | grep -c Root_Detection             # → 1
strings -a lib/arm64-v8a/libcovault-appsec.so | grep -c '/proc/self/environ'        # → 0
# ④ Play Integrity 依赖复核（r69 [实测] 的独立复算，out/atl-r71/logs/limbus-static-recheck3.txt）
strings -a out/limbus-howto-20261205/ex/classes2.dex | grep -c IntegrityManager            # → 10
strings -a out/limbus-howto-20261205/ex/classes2.dex | grep -c requestIntegrityToken       # → 2
strings -a out/limbus-howto-20261205/ex/classes.dex  | grep -c IntegrityTokenRequest       # → 2
# ⑤ 宿主侧语料对照：ATL 能跑的那枚 Unity APK 是什么架构
unzip -l out/atl-20261204/src/atl_test_apks/sample_unity_app.apk | grep 'libil2cpp\|libunity'   # → lib/x86_64/…
```
（APK 指纹：`base.apk` `32cbf497…9d22da`、`split.arm64_v8a.apk` `ce2c8ca3…f4f4e8aa`，与 `out/limbus-howto-20261205/40-apk-sha.txt` 一致。）

### 3.3 判词表

| 面 | limbus 的现状 | ATL 能提供吗 | 判 |
|---|---|---|---|
| **ABI** | 19 枚原生库全 `arm64-v8a`（`libil2cpp.so` 181 MB、`libunity.so` 24.7 MB、`libcovault-appsec.so` 1.77 MB） | **不能**：ATL 前缀 `~/.local/atl-r71/lib/x86_64-linux-gnu`，ATL 的 `bionic_linker` 只把宿主机器码装进进程；今日实测同型证据 = arm64 PiliNara 被 Flutter 拒（`only found: [arm64-v8a]`） | **否决①（结构性）** |
| **形态（反作弊可见面）** | r49 #12：`0x42484` 做 `app_process` + `/system/bin/` 身份校验并打 `"%s: Not verified app process"`；#10/#23：`/proc/self/maps` 按库名 `strstr`（`libil2cpp.so`/`base.apk`/`libcovault-appsec.so`）；#13 uid | **不能**：ATL 进程 = 宿主 ELF `/…/bin/android-translation-layer`，无 `app_process64`/zygote；maps 里是宿主路径（`/home/…/libil2cpp.so`）不是 APK 安装路径 | **否决②（形态固有）** |
| **判定体** | r49 24 行：10 行「架构性不可达」（判定体在 `assets/AppSealing/*` 密文，熵≈8）+ 2 行须重建 image | **不能**：ATL 换的是「应用运行方式」，不是 cell/镜像身份；密文载荷仍不可读 | **否决③** |
| **完整性（PI）** | `classes2.dex` 里 94 个 Play Core Integrity 类、`classes.dex` 有真实调用点（本轮复算 `IntegrityManager`×10/`requestIntegrityToken`×2）；PI 三档结构性不满足 | **不能**：ATL 无 GMS、无 TEE/RKP 链（与 droidloom 同病） | 换运行时不解 R-c |
| **引擎面（Unity/IL2CPP）** | Unity 2021+ IL2CPP（`global-metadata.dat` 45.8 MB），`libunity` 要 `libEGL`/`libmediandk` | **理论上勉强**：语料 `sample_unity_app`（x86_64）在 ATL 上能出窗（`5-window`）但 **`atl_rc=10` + 空 swappy 记录**（r21 定因），寿命不完整 | 即使①②消，仍要真 Vulkan swapchain（T109 出列项） |

**总判**：**不能替代**。三条否决**互相独立**（去掉任意一条，另两条仍成立），且都是「结构性」而非「还没调」。

### 3.4 推翻条件（任一条被证实即重开；每条都指向可做的取证）

| # | 推翻条件 | 取证动作 | 影响面 |
|---|---|---|---|
| R1 | limbus 出 **x86_64/x86** 变体（`libil2cpp`/`libunity`/`libcovault` 同包） | `gh release view -R ProjectMoon/…`/APKPure 清单里 `lib/x86_64/` 出现 | 消否决① |
| R2 | 证明 AppSealing 2.35.1 **不**做 `app_process` 身份与 maps 库名校验 | 解密 `assets/AppSealing/*`（r49 #22 复启条件）或 uprobe `libcovault` `0x42484`/`0xb7b34` 看是否真被执行 | 消否决② |
| R3 | ATL 上 Unity 能稳定 `5-window` 且不 `atl_rc=10` | 真 Vulkan swapchain（T109 决策③ = 不自研；若上游接 `VK_KHR_wayland_surface` 则重开） | 消「引擎寿命」限制 |
| R4 | 用户重开 droidloom 侧 R-a/R-b/R-c 或新判定面线索 | 见 `reports/limbus-verdict-r69-20261209.md` §2 各行复启条件 | 与 ATL 无关，但会改变「替代品」的需求前提 |

> 一句话给决策：**「ATL 替代 droidloom 跑 limbus」这条提案在 ABI 那一格就已经结束**（limbus 没有 x86_64 原生库，ATL 不翻译机器码）；
> 反作弊面（否决②③）只是把「即使 ABI 解决也没用」补完。**建议不做**，把 ATL 的能力投入放在有 x86_64 变体的目标 App 上（如 PiliNara）。

---

## 4. 产物清单 + 回退方式

| 产物 | 路径 | 回退 |
|---|---|---|
| 报告 | `reports/atl-pilinara-r71-20261209.md`（本文件） | — |
| 判词摘要 | `out/atl-r71/verdict.txt` | 删目录即净 |
| APK + 指纹 | `out/atl-r71/apk/{*.apk,SHA256SUMS}`（53.5 MB） | 同上 |
| 运行证据 | `out/atl-r71/{a1-flower-fix,fix-flower,probe-flower,probe2-flower,reg-*,ctrl-*,a2-*}/`（各 `verdict.txt` + `raw/atl.log` + `window.png`） | 同上 |
| 静态取证 | `out/atl-r71/{apk-libs,limbus-libs,smali-flower,smali-pilinara,logs}/` | 同上 |
| 构建留痕 | `out/atl-r71/patch-work/`（javac/jar/dx 中间件） | 同上 |
| 交付补丁 | `patches-userland/atl-r71-20261209/0001-fragment-lifecycle-dispatch-defer.patch` | `git checkout -- .` 无关（未改源树），删本目录即净 |
| 诊断补丁（不进交付档） | `patches-userland/atl-r71-20261209/diagnostic/0001-diagnostic-flutter-jni-stubs.patch` | 同上 |
| 前缀（交付档） | `~/.local/atl-r71`（784 MB，`cp -a ~/.local/atl-gap-r69` + 1 个 dex jar） | **`rm -rf ~/.local/atl-r71`** |
| 前缀（诊断档） | `~/.local/atl-r71-probe` | **`rm -rf ~/.local/atl-r71-probe`** |

**回退到本轮之前**：`rm -rf ~/.local/atl-r71 ~/.local/atl-r71-probe out/atl-r71 patches-userland/atl-r71-20261209`（源树 `out/atl-20261204/src/`、基线前缀 `atl-20261204` 与 `atl-gap-r69` 本轮**一字未动**：三份 `api-impl.jar` sha 见 §5）。

---

## 5. 纪律自检

| 项 | 读数 |
|---|---|
| 源树只读 | `~/.local/atl-20261204/…/api-impl.jar` = `068ceb32…`（开工前即如此）；`~/.local/atl-gap-r69/…` = `75475ab0…`（与 r69 报告一致）⇒ 两基线未被改 |
| 本轮两个前缀 | `atl-r71` = `f861857a…`；`atl-r71-probe` = `a19c6c56…` |
| 显示隔离 | 每次 verdict 尾行 `host_display_stripped=yes (WAYLAND_DISPLAY 断言为空, DISPLAY!=:0)`；未在 `:0` 建窗 |
| 构建槽位 | `build-slot take y700-elden:atl-r71 --jobs 8`（id `200529-1540740-y700-elden_atl-r71`）→ 收工时该 id 已不在 `build-slot list` 中（`drop` 报「找不到槽位」= 已被回收/过期）；当前 list 只剩他人 `PiliPlus:apk-arm64` 一条，**本 lane 无残留占位** |
| 设备 | 零 ssh / 零 `device-ctl` / 零 adb 写 |
| 外发 | 零实发（未发邮件/MR/issue）；`send-log.tsv` 未动 |
| git | 未 `commit` / 未 `push`；未改 `INDEX.md` / `TASKS/README.md` / `TASKS/UPSTREAM.md` / `PITFALLS/**` / `versions/**`。本轮我只写 §4 表内路径；工作树上另有他人改动（`TASKS/next/T89.md`、`scripts/*`、`reports/README.md`、`versions/out-artifacts.tsv` 的 `out/atl-r71` 一行 = L0 收尾账本），`gate.sh` 20:46 版已把 `versions/out-artifacts.tsv` 显式豁免（原文：由 L0 收尾写）|
| 本轮踩到的两个坑（供下轮省时） | ① 前缀自带的 `bin/dx` 缺 `framework/dx.jar` ⇒ 必须用 `out/atl-20261204/src/art_standalone/out/host/linux-x86/bin/dx`；② `aria2c -x16 -s16` 对 GitHub release 大文件会下出**字节数对、sha 错**的坏件 ⇒ 用 `gh release download` |
