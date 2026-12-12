# ATL OpenXR 桩 fail-fast · 第八十七轮（2026-12-12，主机侧 / headless / 零设备）

> 任务书 = 本轮 lane A 任务（`.pi/plans/2026-12-12-r87/`）；上游判词 = `reports/atl-gap-r86-20261212.md` §3/§4。
> 全部运行走 `scripts/atl-run.sh`（内建 `vscreen` profile `lob-remake` 的 `:0` 隔离断言），外部命令套 `timeout -k`。
> **基线只读**：`out/atl-20261204/src/android_translation_layer`（源树）、`~/.local/atl-gap-r86`（前缀）、`~/.local/atl-r74-chain` 全部一字未动。
> 新目录：`out/atl-gap-r87/{src,prefix,before*,after*,logs}`。

## 0 结论（一句话）

**桩层 fail-fast 达成、端到端 `atl_rc` 判据未达成。** 补丁确实把「`dlopen`/`dlsym` 返回 NULL 后 `call *%rcx` 跳 0」换成返回
`XR_ERROR_RUNTIME_UNAVAILABLE`（-51），日志出现错误码行、APK 也确实收到了错误码（它自己打了 `[OXR ERROR] … xrCreateInstance`）；
但**这枚 APK 不检查 `XrResult`**，拿着未初始化的 `XrInstance` 继续走 `oxr_confirm_gfx_requirements()`，于是换了个地方继续 SIGSEGV
⇒ `atl_rc` 仍是 139。r86 §4 里「APK 会走自己的错误分支退出」这条预测**被证伪**。

| | before（`out/atl-gap-r87/prefix` + 原始 `libandroid.so.0`） | after（同前缀 + r87 重编 `libandroid.so.0`） |
|---|---|---|
| `verdict.txt` | `stage=4-framework attribution=unclear counters=… signal=1` **`atl_rc=139`** | `stage=4-framework attribution=unclear counters=… signal=1` **`atl_rc=139`** |
| 崩溃点 | `bionic_xrCreateInstance+581`，`fault addr (nil)`，`#00 pc 0x0`（ATL 里跳空指针） | `libopenxr_app.so (oxr_confirm_gfx_requirements+120)`，`rip=0x03038000000003`（**APK 自己的代码**） |
| ATL 的 xr 日志 | 无（原版没有任何 xr 错误串） | 3 行 `xr: cannot load libopenxr_loader.so.1 (…); returning XR_ERROR_RUNTIME_UNAVAILABLE for {xrCreateInstance,xrGetInstanceProperties,xrGetInstanceProcAddr}` |
| APK 侧反应 | 无（直接在 loader 里炸） | `E/gles_app: [OXR ERROR] util_oxr.cpp(105):xrCreateInstance (&ci, &instance)`（错误码确实传到了 APK） |

## 1 判据逐条（任务书第 4 条）

| 判据 | 结果 | 证据 |
|---|---|---|
| 改前读数 = `atl_rc=139` | **达成** | `out/atl-gap-r87/before/oculus_vr_gl2hittestOXR/verdict.txt`（`~/.local/atl-gap-r86` 前缀，与 r86 报告逐字同形）；`before-r87prefix/` 用同前缀 + 字节相同的原始 `.so` 复现 |
| 改后 `atl_rc != 139` | **未达成** | `out/atl-gap-r87/after/oculus_vr_gl2hittestOXR/verdict.txt` = `atl_rc=139`（崩溃点已移出 ATL，见 §0/§4） |
| 改后日志出现错误码行 | **达成** | `strings …/after/…/raw/atl.log \| grep "xr: "` → 三条 `returning XR_ERROR_…`；这些串只存在于 r87 的 `.so`（`strings` 对照原版为空） |
| 只重编受影响的 .so | **部分**：产物级只有 `libandroid.so.0` 变（`nm -D` 导出符号集与改前**完全相同**），但 ninja 因构建目录搬家重跑了 126 个目标（见 §2 末） | `out/atl-gap-r87/logs/ninja.stdout` |

**为什么 `atl_rc` 还是 139（这是本轮真正的产出）**：`libopenxr_app.so` 的 `InitOpenXR_GLES()` 在
`xrCreateInstance` 失败后**只打日志不返回**，继续 `xrGetSystem` / `oxr_confirm_gfx_requirements(instance, …)`，
而 `instance` 是栈上未初始化值 ⇒ 取 `instance->dispatch` 时 `rip` 变成垃圾地址。
这条与 ATL 桩层无关（`#01` 在 APK 自己的 `.so` 里）。要让 `atl_rc != 139` 只剩两条路，**都超出本任务授权面**：
1. 提供真 OpenXR runtime（Monado 一类，r86 §4 已判为立项级）；
2. 让 ATL 的桩在失败时**伪造**一个能让 APK 走到自己退出分支的返回值（改语义，任务书明确禁止）。

## 2 实现（加法；基线零改动）

```sh
# 1) 新源树（不就地改 out/atl-20261204）
mkdir -p out/atl-gap-r87/src
cp -a out/atl-20261204/src/android_translation_layer out/atl-gap-r87/src/

# 2) 补丁（等价于 scripts 里 install.sh 的第 2 步）
patch -p1 -d out/atl-gap-r87/src/android_translation_layer \
  < patches-userland/atl-openxr-failfast-20261212/0001-libandroid-openxr-fail-fast-when-runtime-missing.patch

# 3) 构建
ninja -C out/atl-gap-r87/src/android_translation_layer/build libandroid.so.0   # 实测跑的是整目录 ninja，126 目标全绿

# 4) 新前缀（cp -a 派生，基线只读）
cp -a ~/.local/atl-gap-r86 out/atl-gap-r87/prefix
install -m 0755 out/atl-gap-r87/src/android_translation_layer/build/libandroid.so.0 \
  out/atl-gap-r87/prefix/lib/x86_64-linux-gnu/libandroid.so.0
```

改动内容（`src/libandroid/native_window.c`，两处）：

- `xr_lazy_call()`：`dlopen` 返回 NULL ⇒ `fprintf` 一行 + `return XR_ERROR_RUNTIME_UNAVAILABLE`；
  `dlsym` 返回 NULL ⇒ `fprintf` 一行 + `return XR_ERROR_FUNCTION_UNSUPPORTED`。**成功路径一字未动**
  （`return func(__builtin_va_arg_pack())` 原样保留；`dlerror()` 清账只为让日志里的原因字符串是本函数的）。
- `bionic_xrGetInstanceProperties()`：`xr_lazy_call` 非 `XR_SUCCESS` 时**提前返回**，不再对未初始化的
  `instanceProperties->runtimeName` 做 `strncat` —— 否则 fail-fast 只是把崩溃挪到这一行（这行是本轮必须一起改的，
  属于「让错误路径真的不碰空指针」的最小闭包，不是新增语义）。

错误码取值：**用头文件宏，不用任务书里的 -2/-4** —— `openxr.h` 里 `XR_ERROR_FUNCTION_UNSUPPORTED = -7`、
`XR_ERROR_RUNTIME_UNAVAILABLE = -51`（任务书的 -2/-4 与 OpenXR 规范不符）。

构建环境说明（可复现有用的两点）：

- `cp -a` 出来的 `build/` 里 meson 把源树路径写成**绝对值**（250 处）。不搬这 250 处，ninja 编的还是旧树的 `.c`。
  搬法见 `install.sh` 第 3 步：替换源树绝对路径，并把 `..` 合并出来的 `<新树>/../art_standalone` 改回原处
  （那是兄弟目录里的预编译 `dx`，不属于本补丁）。
- 因为所有编译命令的字符串都变了（路径不同），ninja 判定全部目标过期 ⇒ 重跑 126 个目标（含 Java jar / upcalls.h），
  但**只有 `libandroid.so.0` 的内容变**：`nm -D --defined-only` 导出符号集改前/改后 diff 为空，
  `upcalls.h` 改前/改后字节相同。整轮 `ninja` 用时约 1 分钟，`ninja_exit=0`。

## 3 改前/改后命令（原样可复跑）

```sh
# before（基线前缀 = r86 链；给了 out/ 落地以便与本轮其它读数并排放）
ATL_PREFIX=$HOME/.local/atl-gap-r86 XDG_DATA_DIRS=$HOME/.local/atl-gap-r86/share:/usr/local/share:/usr/share \
  timeout -k 20 300 bash scripts/atl-run.sh -o out/atl-gap-r87/before \
  out/atl-20261204/src/atl_test_apks/oculus_vr_gl2hittestOXR.apk
#   → atl_rc=139（out/atl-gap-r87/logs/before.stdout）

# before'（同前缀、原始 .so；证明 A/B 只差这一枚 .so）
cp out/atl-20261204/src/android_translation_layer/build/libandroid.so.0 \
   out/atl-gap-r87/prefix/lib/x86_64-linux-gnu/libandroid.so.0
ATL_PREFIX=$PWD/out/atl-gap-r87/prefix XDG_DATA_DIRS=$PWD/out/atl-gap-r87/prefix/share:/usr/local/share:/usr/share \
  timeout -k 20 300 bash scripts/atl-run.sh -o out/atl-gap-r87/before-r87prefix \
  out/atl-20261204/src/atl_test_apks/oculus_vr_gl2hittestOXR.apk
#   → atl_rc=139（out/atl-gap-r87/logs/before-r87prefix.stdout）

# after（同前缀 + r87 重编 .so）
cp out/atl-gap-r87/src/android_translation_layer/build/libandroid.so.0 \
   out/atl-gap-r87/prefix/lib/x86_64-linux-gnu/libandroid.so.0
ATL_PREFIX=$PWD/out/atl-gap-r87/prefix XDG_DATA_DIRS=$PWD/out/atl-gap-r87/prefix/share:/usr/local/share:/usr/share \
  timeout -k 20 300 bash scripts/atl-run.sh -o out/atl-gap-r87/after \
  out/atl-20261204/src/atl_test_apks/oculus_vr_gl2hittestOXR.apk
#   → atl_rc=139，但崩溃点在 APK、且日志有错误码（out/atl-gap-r87/logs/after.stdout）
```

`atl-gap-r86` 前缀里的 `libandroid.so.0` 与 `out/atl-20261204/.../build/libandroid.so.0` **字节完全相同**（444920 字节，`cmp` 无差异）
⇒ 上面那组 before' 与 before 是同一枚二进制，A/B 单变量（只差 `native_window.c` 的两处改动）。

同一口径另跑第二枚 APK（`oculus_vr_gl2tri3dOXR.apk`，结果同形）：

```sh
# before-tri3d → atl_rc=139；after-tri3d → atl_rc=139 但同样是「错误码行 + 崩溃点移到 APK」
```

## 4 墙从哪移到哪（供下一轮定位）

| | 改前 | 改后 |
|---|---|---|
| 墙的位置 | ATL 桩层：`bionic_xrCreateInstance+581` 里 `call *%rcx`（`%rcx`=dlsym 结果=NULL） | **APK 侧**：`libopenxr_app.so` 忽略 `XrResult`，拿未初始化的 `XrInstance` 去 `xrGetSystem`/`oxr_confirm_gfx_requirements` |
| ATL 是否还有「缺 runtime 就跳空指针」的地方 | 有 | **没有了**（三处调用点全部返回错误码；`objdump` 见 `out/atl-gap-r87/logs/disasm-xrCreateInstance.txt`：改前 `dlopen→dlsym→call *%rcx` 中间无 NULL 分支，改后 `dlopen` 后与 `dlsym` 后各有 `test/jne` 分支） |
| 归因 | `attribution=unclear` | 仍是 `unclear`（`atl-run.sh` 的六类里没有「APK 不检查 OpenXR 返回值」这一类，符**不建议**为它加档，属 APK 缺陷） |

下一轮若要继续这条线，**最小可证伪的一步**（不是本任务，需要批准）：`libopenxr_loader.so.1` 在 `LD_LIBRARY_PATH` 里
其实也不存在（`dlopen` 的 `dlerror` 原文就是 `cannot open shared object file`），而 APK 自己带了
`lib/libopenxr_loader.so`（r86 的 `openxr-loader-soname.cfg` 已经在 bionic 面做过 `.so.1 → .so` 映射，但**宿主侧 `dlopen` 不读该 cfg**）。
把它接起来才是「成功路径」；这把本补丁从 fail-fast 变成真能跑，属另一个立项。

## 5 产物清单

| 路径 | 内容 |
|---|---|
| `patches-userland/atl-openxr-failfast-20261212/0001-libandroid-openxr-fail-fast-when-runtime-missing.patch` | 唯一源码改动（`patch -p1` 可打；已用干净副本验证 `--dry-run` 与逐字一致） |
| `patches-userland/atl-openxr-failfast-20261212/install.sh` | 新源树 + 新前缀构造器（`--dry-run` 可看将做的事；`bash -n` 通过） |
| `out/atl-gap-r87/src/android_translation_layer/` | 新源树（含打完补丁的 `native_window.c` 与 build 产物） |
| `out/atl-gap-r87/prefix/` | 新前缀（`cp -a ~/.local/atl-gap-r86` + 新 `libandroid.so.0`）；回退 `rm -rf` |
| `out/atl-gap-r87/{before,before-r87prefix,after}/oculus_vr_gl2hittestOXR/**` | 改前/对照/改后 `verdict.txt`、`stages.tsv`、`raw/atl.log` |
| `out/atl-gap-r87/{before-tri3d,after-tri3d}/oculus_vr_gl2tri3dOXR/**` | 第二枚 APK 同口径 |
| `out/atl-gap-r87/logs/{before,before-r87prefix,after,before-tri3d,after-tri3d}.stdout`、`ninja.stdout`、`evidence-summary.txt`、`disasm-xrCreateInstance.txt` | 原始读数（含 exit code） |
| `out/atl-gap-r87/logs/evidence-summary.txt` | 一屏内的 verdict 对 + 崩溃点对（写报告时现抓，不是手抄） |

## 6 复跑与回退

```sh
patches-userland/atl-openxr-failfast-20261212/install.sh --dry-run   # 看将做的事
rm -rf out/atl-gap-r87                                               # 回退（基线全部只读，不受影响）
```

**未达成判据**按任务书要求明写：任务书第 4 条的「改后 `atl_rc != 139`」**未达成**，卡点不在构建面
（`ninja` 全绿、`.so` 装载正常、错误码确实返回），而在**APK 自己忽略 `XrResult`**（详见 §1 末、§4）。

## 7 回归（L0 收尾时补跑，3 枚语料，2026-12-12）

判据 = 「换掉 `libandroid.so.0` 不能把非 XR 的 App 搞坏」。同一批 APK 用新前缀（`out/atl-gap-r87/prefix`）重跑，与 r86 基线（`out/atl-gap-r86/corpus/**`）对比：

| APK | r86 基线 | r87（新 `libandroid.so.0`） | 判词 |
|---|---|---|---|
| `gles3jni` | `stage=5-window attribution=ran_ok window_hit=1` | 同（`window_hits=|GLES3JNI|310287`） | ✅ 无回归 |
| `demo_app` | 同 | 同（`window_hits=|demo_application|335923`） | ✅ 无回归 |
| `ndk_sample_endless_tunnel` | 同，`inner_rc=124` | 同，`inner_rc=137` | ✅ 分类不变（`ran_ok`）；`inner_rc` 差异属 APK 自己的退出码（两次都是 app 自己退），不是本次 .so 改动引入 |

命令：

```sh
for a in gles3jni demo_app ndk_sample_endless_tunnel; do
  ATL_PREFIX=$PWD/out/atl-gap-r87/prefix \
  XDG_DATA_DIRS=$PWD/out/atl-gap-r87/prefix/share:/usr/local/share:/usr/share \
    timeout -k 20 240 bash scripts/atl-run.sh -o out/atl-gap-r87/reg-$a \
      out/atl-20261204/src/atl_test_apks/$a.apk
done
```
