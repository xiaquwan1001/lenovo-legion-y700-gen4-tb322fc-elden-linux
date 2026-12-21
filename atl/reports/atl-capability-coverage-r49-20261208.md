# ATL 层能力覆盖面（2026-12-08，第四十九轮 lane B）——从 11 行能力表升级为带分母的覆盖面读数

> 零设备、零外发、零系统写入；APK 全部在 headless 合成器里跑（唯一入口 `vscreen`，profile `lob-remake`；
> `scripts/atl-run.sh` 内置 `:0` 隔离断言未绕过，全部外部命令套 `timeout -k`）。
> 基线前缀只读：`~/.local/atl-20261204`、`~/.local/atl-wrap-20261205`。
> 一手证据：`out/atl-coverage-r49-20261208/`（`matrix.tsv`、`gaps.tsv`、`runs/`、`runs-wrap/`、`wrap-check/`、`triage.tsv`、`sym_triage.py`）。

## §0 覆盖面读数（全部带分母）

| 读数 | n / 分母 | 比例 |
|---|---|---|
| 语料 APK 总数 | **16**（atl_test_apks 在盘 14 枚 + spic + Moonlight；派工单写 19 枚是以目录满额计，实际在盘 14 枚 `*.apk`，见 §6） | — |
| `ran_ok`（5-window：nl>0 且 window_hit>0） | **11 / 16** | **68.8%** |
| 六类归因分布（每 APK 取最优证据读数） | ran_ok 11 · native_symbol 2（oculus×2）· vulkan 1（unity）· java_class 1（spic）· system_service 1（flower_finder）· gl 0 · webview 0 | 16 |
| 符号三分（libandroid.so.0 函数导出面） | implemented **198** / stub **3** / missing **55 枚去重**（= 对语料 APK 原生库静态差集的并：jsoncpp 20 + ITM/gmon 5 + zlib 5 + 其它 25 中 sdl2_image 的 65 枚为 APK 内自供不计真缺口） | 函数导出分母 201（nm -D --defined-only 227 项中 201 项为函数并有函数体） |
| libOpenSLES.so.1（补充面） | 函数 4（slCreateEngine + 3 MPH 表）implemented，SL_IID_* 53 枚为数据符号非函数 | — |
| 本轮新增缺口 | **6 项**（gaps.tsv 中 `new_this_round=yes`）：jsoncpp 面×2 APK、setTransitionGroup、Restarter、Moonlight ABI、glmark2 zlib 静态缺项 | — |

注：matrix.tsv 共 21 数据行 = 16 枚默认前缀（atl-20261204）读数 + 5 枚 wrap 前缀（atl-wrap-20261205）复跑读数；
每 APK 的最终归因以「最优证据读数」计（wrap 复跑修正了 2 枚，见 §2）。

## §1 判据口径（不变）

`nl>0 && window_hit>0 ⇒ 5-window/ran_ok`；Gdk-WARNING/Gtk-WARNING 噪声剥离沿用脚本既有逻辑（PITFALLS #838 线）；
bionic_linker 良性告警不计归因。信号/atl_rc 不当否决项（既有口径）。

## §2 运行矩阵（matrix.tsv 摘要 + 复跑说明）

默认前缀一轮 16 枚跑完（`out/atl-coverage-r49-20261208/runs/`，每枚 `-t 120`、外层 `timeout -k 10 240`）：

| 归因 | APK（默认前缀读数） |
|---|---|
| ran_ok（10 枚默认 + 2 枚复跑） | AdaptiveIconDemo / accelerometerdemo / multitouch / compose_demo / demo_app / gles3jni / glmark2 / ndk_sample_endless_tunnel / org.happysanta.gd_29；**复跑归入：sample_sdl2_app、Moonlight.V+** |
| native_symbol | oculus_vr_gl2hittestOXR、oculus_vr_gl2tri3dOXR（两前缀一致，非假阴性） |
| vulkan | sample_unity_app（atl_rc=10，T109 既定真墙，r22 已记账） |
| java_class | spic-v1.4.0（NoSuchMethodError: setTransitionGroup） |
| system_service | views_widgets_samples_flower_finder（Restarter IllegalStateException） |

**复跑说明（按派工单要求的显式 ATL_PREFIX）**：默认前缀下 `sample_sdl2_app` 被 5 行 `Gdk-WARNING **: gdk_gl_context_make_current() failed`（GSK 自打，App 行不带该前缀但 gl 计数器未按「谁打印」剥离）与 `Moonlight` 被 `eglGetError: 12288`（= EGL_SUCCESS，命中 `glGetError` 宽正则）误归 gl 档——即派工单说的那类假阴性面。用 `ATL_PREFIX=$HOME/.local/atl-wrap-20261205` 复跑这 5 枚（`runs-wrap/`）：sdl2 与 Moonlight 都到 `5-window/ran_ok`，oculus 两枚与 unity 读数不变（oculus 在 wrap 前缀下同样 `failed to link libopenxr_app.so`，atl_rc=1）。**matrix.tsv 两种读数都保留**，报告按复跑读数收口。native_symbol 无一例是「前缀换新就消失」的假阴性。

跑完现场：`ps -eo comm` 无 `android-translation-layer` 残留；仅剩 vscreen 常驻 headless 屏本体（sway/swaybg @lob-remake，属 profile 常驻，非本轮遗留）与 lane A 的 headless sway。

## §3 静态符号三分（独立于运行）

命令（识别脚本 = `out/atl-coverage-r49-20261208/sym_triage.py`）：

```sh
python3 out/atl-coverage-r49-20261208/sym_triage.py \
  ~/.local/atl-wrap-20261205/lib/x86_64-linux-gnu/libandroid.so.0 \
  ~/.local/atl-wrap-20261205/lib/x86_64-linux-gnu/libOpenSLES.so.1 \
  > out/atl-coverage-r49-20261208/triage.tsv
```

桩识别规则（ATL 桩形状 = 「printf 一行说明 + return 0」）：函数体反汇编里除 endbr64/push/mov/lea/sub/xor/nop/leave/ret 之外只允许 call printf/puts 类，且指令数 ≤ 25，否则判 implemented。

- **libandroid.so.0**：nm -D --defined-only 共 **227** 导出；函数体三分 = implemented **198** / stub **3**（`AKeyEvent_getKeyCode`、`wl_registry_global_remove_handler`、`ANativeActivity_setWindowFormat`）/ 其余 26 枚为数据符号（AChoreographer 回调表等），不入函数三分分母。
- **libOpenSLES.so.1**：57 导出 = 函数 4（slCreateEngine、MPH_to_*）全 implemented + SL_IID_* 数据 53。
- **missing 的另一半（APK 侧需求差集）**：`scripts/atl-wrap-repro.sh --check -p ~/.local/atl-wrap-20261205` 对 16 枚语料的 x86_64 主库逐枚跑（结果 `wrap-check/`）：缺项非零 5 枚 —— oculus×2 各 **25**（jsoncpp 20 + ITM/gmon 5）、sdl2_image **65**（SDL_*，同 APK libSDL2.so 自供，非真缺口）、glmark2 **5**（zlib crc32/inflate*，运行期未阻塞）、unity il2cpp **2**（`__end__`/`sigsetjmp`，弱符号面）。去重真缺口 ≈ **32 枚符号**（jsoncpp 20 + ITM/gmon 5 + zlib 5 + il2cpp 2）。

## §4 交叉缺口归因（gaps.tsv 全表 + top 缺失）

| # | 缺失符号/类 | 出现次数（APK·库） | 档位 | 新? |
|---|---|---|---|---|
| 1 | `SDL_*` 面 65 枚（sdl2_image 需求） | 1 APK（APK 内自供，非缺口） | 缺原生符号（名义） | no |
| 2 | `Json::*`（jsoncpp）20 枚 | 2 APK × 1 库 | 缺原生符号 | **yes** |
| 3 | zlib `crc32/inflate/inflateEnd/inflateInit_/inflateReset` | 1 APK | 缺原生符号（静态） | **yes** |
| 4 | `AndroidComposeView.setTransitionGroup(Z)V` | 1 APK（spic，致命） | 缺 Java 类/方法 | **yes** |
| 5 | androidx `Restarter` 初始化阶段断言 | 1 APK（flower_finder，致命） | 系统服务/框架 | **yes** |
| 6 | `libmoonlight-core.so`（arm64-only，无 x86_64 档） | 1 APK | 缺原生库(ABI) | yes(实例) |
| 7 | `_ITM_*`/`__gmon_start__` | 2 APK | 编译器弱符号（易 shim） | yes(随 #2) |
| 8 | il2cpp `__end__`/`sigsetjmp` | 1 APK | 弱符号面 | no |

与既有台账对账：r22 的 11 行能力表（Vulkan WSI/GLES-SurfaceView/原生 wrap/pthread/音频/输入/剪贴板通知/MediaCodec/WebView/多进程/32 位）与 r26 MediaCodec 缺口**不重复记账**——本轮 8 号 unity Vulkan 与 6 号 Moonlight ABI 分别是 r22 #1 与「32 位/非 x86_64 档」的既有项实例；**新增**的是 2/3/4/5（jsoncpp、zlib、setTransitionGroup、Restarter），另有 1 号 SDL 面为名义缺口（非真）。gl/webview 归因本轮为 0，与 r22「WebView 未接」无冲突（语料无 WebView 主动走链的样本）。

## §5 夹具自检读数（照抄）

- `scripts/atl-run.sh` **没有 `--self-test` 开关**（本轮确认；等价面 = `--dry-run` 环境自检）。实测：
  `bash scripts/atl-run.sh --dry-run demo_app.apk` → `[atl-run.sh] 环境自检 OK：ATL=/home/xuqianhui/.local/atl-20261204/bin/android-translation-layer profile=lob-remake`，rc=0。
- `scripts/atl-wrap-repro.sh` 亦无 `--self-test`；`--check`（默认 APK=ndk_sample_endless_tunnel，前缀 atl-wrap-20261205）→ `== 缺项 = 0（前缀 /home/xuqianhui/.local/atl-wrap-20261205）==`，rc=0。

## §6 语料口径澄清

派工单写「19 枚」：`out/atl-20261204/src/atl_test_apks/` 实际在盘 `*.apk` **14 枚**（`--list` 输出为证），+ spic + Moonlight = **16 枚**，满足判据 ≥12。目录里的 `.patch`/`NOTES.md`/`README.md` 非 APK。

## §7 硬线

零设备动作（未 ssh/adb 平板）；零外发；未改 `patches/`、`TASKS/`、droidloom 在役件；APK 只在 vscreen（lob-remake）跑，未在 `:0` 建窗；基线前缀只读；未 git commit。
