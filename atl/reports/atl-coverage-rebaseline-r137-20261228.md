# ATL 16 枚全语料重基线（r137，2026-12-28）—— 推断严格 13/16 → 实测 10/16

> 任务：taskboard `t-20261228-5756ce`（同题旧单 `t-20261226-56ef54`）；路线来源 `atl/reports/route-plan-20261220-atl.md` §3 S2。
> 纪律：**host-only**（GUI 只走 `vscreen` headless profile `lob-remake`；零设备动作、零外发、未 commit/push）；
> 只写本报告 + `atl/api-impl/scripts/atl-gap-reapply.sh` + `atl/runtime/scripts/{atl-sandbox.sh,atl-run.sh}` 的
> gl 判据噪声行 + 各自自检；**未改任何历史报告/前缀原件**（nits 前缀 sha 前后逐字相同，§4）。
> 证据根（`device/out/` 已被 `.gitignore` 排除）：`device/out/atl-coverage-r137-20261228/`。

## 0. 数字结论（一页内）

| 读数 | 值（实测） | 口径 / 证据 |
|---|---|---|
| 语料分母 | **16** | `atl_test_apks` 在盘 14 枚 + `spic-v1.4.0` + `Moonlight.V+.12.14.18`（与 r49/r51/r96 同口径） |
| 前缀 | `device/out/atl-webview-dialogs-nits-20261222/prefix`（最新构建，12-22 19:10） | `api-impl.jar` sha `2eb41bba…`（r127 + dialogs 0001+0002 r136 终版）；`prefix-sha.{before,after}` 逐字相同 |
| 夹具 | `atl/runtime/scripts/atl-sandbox.sh --run`（修后：bwrap + TMPDIR pin + GL 噪声剥离） | `--self-test` **19/0**（含新增 S18/S19）；`atl-run.sh --self-test` **5/5** |
| **严格 `ran_ok`（本 matrix 读数）** | **10 / 16**（62.5%） | `matrix.tsv` 16 数据行；严格 = `attribution=ran_ok` 且 `signal=0` |
| 推断值 vs 实测 | 推断 **13/16** → 实测 **10/16**（**差 3 枚**，逐枚归因见 §2） | 推断来源 r104 §6（未重跑） |
| 非 `ran_ok` 6 枚 | 期望 3 枚（`sample_unity_app` + `oculus×2`）+ **意外 3 枚**（`spic-v1.4.0`、`flower_finder`、`Moonlight`） | §2 |
| 夹具噪声修复后（Moonlight 重跑） | **11 / 16**（`gl→ran_ok`，其余 15 行不动） | §3.3；只改了判据噪声行，APK/前缀未动 |
| 候选推进（同轮交付） | 把 r69/r71/r74 gap 补丁并回最新树 → **spic + flower_finder 非 ran_ok → ran_ok**（+ 对照不回归） | `atl/api-impl/reports/atl-gap-reapply-20261228.md` |
| 残留进程 | `ps -eo comm \| grep -cx android-translation-layer` = **0** | 收工实测 |

**一句话**：用当前最新前缀实测，严格 `ran_ok` 是 **10/16** 不是 13/16 —— 多出来的 3 枚不是「ATL 不行」，
而是 ① 最新前缀树（r110 系，从上游 master 派生）丢了 r69/r71/r74 三处本地 gap 补丁 ⇒ spic 与 flower_finder
回到旧归因；② 新 ATL 的 GLES1 良性回退行被 gl 正则误捕 ⇒ Moonlight 判据噪声（夹具修后即 ran_ok）。

## 1. matrix（`device/out/atl-coverage-r137-20261228/matrix.tsv`，16 数据行逐字）

```
apk	stage	attribution	window_hit	atl_rc	counters	strict_ran_ok	quality
AdaptiveIconDemo.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
com.ashwin.example.accelerometerdemo.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=2 lifecycle=3 signal=0	1	ran_ok
com.leocardz.multitouch.test_19.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
compose_demo_app.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
demo_app.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
gles3jni.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
glmark2.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
ndk_sample_endless_tunnel.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
oculus_vr_gl2hittestOXR.apk	3-native	native_symbol	1	134	java=0 native=6 gl=0 vulkan=0 webview=0 service=4 lifecycle=0 signal=1	0	non-ran_ok:native_symbol
oculus_vr_gl2tri3dOXR.apk	3-native	native_symbol	1	134	java=0 native=5 gl=0 vulkan=0 webview=0 service=3 lifecycle=0 signal=1	0	non-ran_ok:native_symbol
org.happysanta.gd_29.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=3 signal=0	1	ran_ok
sample_sdl2_app.apk	5-window	ran_ok	1	124	java=0 native=0 gl=0 vulkan=0 webview=0 service=0 lifecycle=4 signal=0	1	ran_ok
sample_unity_app.apk	3-native	vulkan	1	10	java=0 native=0 gl=0 vulkan=1 webview=0 service=0 lifecycle=3 signal=2	0	non-ran_ok:vulkan
views_widgets_samples_flower_finder.apk	4-framework	system_service	1	134	java=0 native=0 gl=0 vulkan=0 webview=0 service=4 lifecycle=0 signal=1	0	non-ran_ok:system_service
spic-v1.4.0.apk	4-framework	java_class	1	134	java=4 native=0 gl=0 vulkan=0 webview=0 service=3 lifecycle=0 signal=1	0	non-ran_ok:java_class
Moonlight.V+.12.14.18.apk	3-native	gl	1	134	java=0 native=0 gl=1 vulkan=0 webview=0 service=6 lifecycle=3 signal=1	0	non-ran_ok:gl
```

列：`strict_ran_ok` = `attribution=ran_ok` 且 `signal=0`；`quality` 给出质量列（`ran_ok` / `non-ran_ok:<归因>`）。
16 行逐枚来自 `device/out/atl-coverage-r137-20261228/<stem>/{stages.tsv,verdict.txt}`（`runlog.txt` 逐枚追写）。

## 2. 非 `ran_ok` 6 枚逐枚归因（3 期望 + 3 意外）

| APK | 归因（实测） | 期望? | 归因链 / 根因 | 证据 |
|---|---|---|---|---|
| `oculus_vr_gl2hittestOXR` | `3-native/native_symbol`（native=6 service=4 signal=1） | ✔ 期望 | 无真 OpenXR runtime（r87/r96 既定；`failed to link libopenxr_app.so`） | `oculus_vr_gl2hittestOXR/raw/atl.log` |
| `oculus_vr_gl2tri3dOXR` | `3-native/native_symbol`（native=5 service=3 signal=1） | ✔ 期望 | 同上 | `oculus_vr_gl2tri3dOXR/raw/atl.log` |
| `sample_unity_app` | `3-native/vulkan`（atl_rc=10 vulkan=1 signal=2） | ✔ 期望 | T105 决策③ 不自研 Vulkan WSI（既定裁决） | `sample_unity_app/raw/atl.log` |
| **`spic-v1.4.0`** | `4-framework/java_class`（java=4 signal=1 atl_rc=134） | ✘ 意外 | `NoSuchMethodError: No virtual method setTransitionGroup(Z)V in class Landroidx/compose/ui/platform/AndroidComposeView;` → JNI DETECTED ERROR → SIGABRT。**最新前缀树缺 r69 的 `ViewGroup.setTransitionGroup` 桩**（`api-impl.jar` dex strings `setTransitionGroup` 命中数 = 0；源树 `ViewGroup.java:644` 只有 `isTransitionGroup()`） | `spic-v1.4.0/raw/atl.log:159,164,914`；dex 检查 §3.1 |
| **`views_widgets_samples_flower_finder`** | `4-framework/system_service`（service=4 signal=1 atl_rc=134） | ✘ 意外 | `IllegalStateException: Restarter must be created only during owner's initialization stage`（androidx savedstate）→ JNI DETECTED ERROR → SIGABRT。**最新前缀树缺 r71（`Activity.onPostCreate` 分发 `fragment.onActivityCreated`）与 r74（`resources-sdk-from-targetSdk` + `WindowInsets.inset`）**：源树 `Activity.java` 的 `onPostCreate` 仅 `Slog.i(...); return;`；dex `parseTargetSdkInt` 命中数 = 0 | `views_widgets_samples_flower_finder/raw/atl.log:126,132,716,819`；§3.1 |
| **`Moonlight.V+.12.14.18`** | `3-native/gl`（gl=1 service=6 lifecycle=3 signal=1 atl_rc=134 window_hit=1） | ✘ 意外 | **判据噪声**：新 ATL 在 `com_google_android_gles_jni_EGLImpl.c:72` 打的良性回退行 `HACK: eglCreateContext failed for GLES1; …` 命中 gl 正则 `eglCreate[A-Za-z]* failed`。App 实际出窗（`window_hits=|Moonlight V+|`）、`lifecycle=3`；终局 abort 是 `UnsatisfiedLinkError: couldn't find "libmoonlight-core.so"`（arm64-only 库，r51 就如此，r51 记 `ran_ok` 且 `gl=0`） | `Moonlight.V+.12.14.18/raw/atl.log:340`（HACK 行）、尾部 UnsatisfiedLinkError；r51 对照 `device/out/atl-coverage-r51-20261208/runs/Moonlight.V+.12.14.18/verdict.txt` |

## 3. 差 3 枚的根因（逐条带读数）

### 3.1 最新前缀树丢 r69/r71/r74 gap 补丁（说明 spic + flower_finder 两枚）

r110 起的 webview 系前缀树是从上游 master 重新派生的（`git log` 只有 2 枚：`b87f0455` + `004f7175 r110 state`），
r69/r71/r74 是当年只落在**独立前缀**（`~/.local/atl-gap-r69`、`out/atl-r96/prefix`、`out/atl-r74/patch-chain`）
而没并进这条线的本地补丁（r69 README 写明「不是对源树的常驻改动」）。逐前缀 dex strings 现查：

| 前缀 | `setTransitionGroup` | `parseTargetSdkInt` |
|---|---|---|
| `out/atl-r96/prefix`（r96 线） | 1 | 1 |
| `out/atl-r74/patch-chain` | 1 | 1 |
| `out/atl-offset-size-20261214/prefix`（r104 线） | 0 | 0 |
| `out/atl-webview-state-r127-20261217/prefix` | 0 | 0 |
| `out/atl-webview-dialogs-20261221/prefix` | 0 | 0 |
| **`out/atl-webview-dialogs-nits-20261222/prefix`（本次）** | **0** | **0** |

命令（可复现）：
```bash
cd /home/xuqianhui/y700-elden
for p in device/out/atl-webview-dialogs-nits-20261222/prefix device/out/atl-r96/prefix; do
  unzip -p $p/lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar classes.dex \
    | strings | grep -c -e setTransitionGroup -e parseTargetSdkInt
done
grep -n "isTransitionGroup" device/out/atl-webview-dialogs-nits-20261222/src/android_translation_layer/src/api-impl/android/view/ViewGroup.java
```

### 3.2 与「推断 13/16」的对账

r104 §6 的 13/16 是**把 r69（spic）+ r71/r74（flower_finder）视为仍在前缀里**的推算；
本次实测前缀里的 dex 现查（§3.1）证明这两枚补丁在那条树上**从头就不在**（r110 起）。所以 13/16 这个数
在「当前最新前缀」上不成立 ⇒ 以实测 10/16 为基线（夹具噪声修后 11/16）。

### 3.3 Moonlight 判据噪声（已修夹具 + 自测，不改历史证据）

- 现象行：`Moonlight.V+.12.14.18/raw/atl.log:340`
  `HACK: eglCreateContext failed for GLES1; Creating desktop GL compatibility context instead, …`
  该行来自 ATL 自己的 GLES1 回退（`src/api-impl-jni/egl/com_google_android_gles_jni_EGLImpl.c:72`）：
  ES1 上下文失败后改建设桌面 GL 兼容上下文（`egl_context` 非空、App 照常出窗）。r51 的旧前缀不打印该行
  （r51 Moonlight 日志 `grep -c GLES1` = 0），所以 r51 是 `gl=0/ran_ok`。
- 修法（夹具）：`atl/runtime/scripts/atl-sandbox.sh` 与 `atl/runtime/scripts/atl-run.sh` 的 `ng` 计数管道
  在 gl 正则之前多一条按行首的剥离 `grep -avE '^HACK: eglCreateContext failed for GLES1'`
  （只认行首 HACK 原文；真 `eglCreate* failed` 失败行仍计 gl）。自检新增 **S18 NEG**（该行不计 gl）
  与 **S19 POS**（无 HACK 前缀的 `eglCreateContext failed` 仍计 gl）：`atl-sandbox.sh --self-test` **19/0**。
- 重跑读数（同前缀、同 APK、只差夹具）：
  `device/out/atl-coverage-r137-20261228/run-moonlight-fixture-fix/Moonlight.V+.12.14.18/verdict.txt`
  `stage=5-window attribution=ran_ok counters=… gl=0 … service=6 lifecycle=3 signal=1 atl_rc=134 window_hit=1`
  （HACK 行仍在日志里，1 条；`gl` 计数 = 0）。**修前读数**保留在 `moonlight-fixture-before/{verdict.txt,stages.tsv,hack-line.txt}`。
- 影响面：`grep -l 'HACK: eglCreateContext failed for GLES1' .../raw/atl.log` 只命中 Moonlight 一枚 ⇒ 其余 15 行不受影响。
  ⇒ **修夹具后严格 ran_ok = 11/16**（10 + Moonlight）。

## 4. 现场、命令、纪律

```bash
cd /home/xuqianhui/y700-elden
# 前缀 sha 前后（只读，未写穿）
sha256sum <prefix>/{lib/x86_64-linux-gnu/java/dex/android_translation_layer/api-impl.jar,...}  # prefix-sha.before / .after
# 夹具自检（19/0、5/5）
ATL_PREFIX=$PWD/device/out/atl-webview-dialogs-nits-20261222/prefix bash atl/runtime/scripts/atl-sandbox.sh --self-test
bash atl/runtime/scripts/atl-run.sh --self-test
# 16 枚逐枚（driver 与逐枚命令）
bash device/out/atl-coverage-r137-20261228/run-corpus.sh          # 每枚：ATL_PREFIX=<nits> timeout -k 10 240 atl-sandbox.sh --run <apk> -t 120
# 收尾
ps -eo comm | grep -cx android-translation-layer                  # 0
```

- `vscreen` profile：`lob-remake`（headless sway + Xwayland，本轮 `vscreen start lob-remake` 起；`timeout -k` 全程套壳）。
  中途（12:11）一次 `vscreen start` 失败（旧会话在网关重启时被收），重起后 Moonlight 夹具重跑一次通过；失败 run 目录已清。
- `prefix-sha.after` 与 `prefix-sha.before` 的 sha 列逐字相同（前缀原件未动一字节）。
- 16 枚 runs 全在 `device/out/atl-coverage-r137-20261228/<stem>/{raw/atl.log,stages.tsv,verdict.txt,bwrap-argv.txt}`；
  `runlog.txt` 有逐枚 `=== RUN … --- rc=… (n/16)`。
- 候选推进产物：`atl/api-impl/scripts/atl-gap-reapply.sh`（`--self-test` 7/0、`--judge` PASS）、
  `atl/api-impl/reports/atl-gap-reapply-20261228.md`、新前缀 `device/out/atl-coverage-r137-20261228/prefix-gapfix`。
- **零设备动作、零外发、未 commit/push**；未改任何历史报告；未改 `atl-sandbox.sh` 的归因判据口径（只加一条噪声剥离 + 两条自检）。

## 5. 边界 / 未证实

- **未上机**：全部是宿主 x86-64 前缀 + `vscreen` headless；设备（aarch64）侧未跑。
- `Moonlight` 的 `signal=1` / `atl_rc=134` 仍在（`libmoonlight-core.so` 只有 arm64 档，x86_64 宿主无对应 ABI ⇒ 出窗后 abort）——
  这是 r51 起就有的既定项（32 位/ABI 面，T105 决策②），**不是** ran_ok 判据的否决项。
- spic/flower_finder 的「修好」依赖把 r69/r71/r74 并回（见候选报告）；本 matrix 是**未并回**的实测基线。
- 判据噪声类（Moonlight）只做了 gl 正则这一条；若后续新 ATL 再打别的良性行，需按同法加 NEG 自检。
