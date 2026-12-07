# ATL 覆盖面重基线（2026-12-08，第五十一轮 lane A）——修后夹具全语料 16 枚重跑

> 零设备、零外发、零 ATL 源树改动、基线前缀（`~/.local/atl-20261204`）未动一个字节；
> 只用第五十轮修后夹具（`scripts/atl-run.sh`，PITFALLS #865 修法）。
> 一手证据：`out/atl-coverage-r51-20261208/`（`runlog.txt`、`prefix-sha.before`、`matrix-r51.tsv`、
> `diff-r49-vs-r51.tsv`、`runs/`×16）。全部窗口建在 vscreen headless 屏（profile `lob-remake`，
> SWAYSOCK 指向既有常驻 sway 728557），未碰 `:0`；每枚 `-t 120`、外层 `timeout -k 10 240`。
> 注：本轮首次运行被宿主会话重载打断（跑完 1 枚后中断），重派后按 runlog 判重，已有完整 raw 的
> AdaptiveIconDemo 未重跑，其余 15 枚续跑完成（逐枚追写 `runlog.txt`）。

## §1 新基线读数（全部带分母）

| 读数 | n / 分母 | 比例 | r49 旧值（带噪声口径） |
|---|---|---|---|
| 语料 APK 总数 | **16**（atl_test_apks 在盘 14 枚 + spic + Moonlight） | — | 16 |
| `ran_ok`（5-window：lifecycle>0 且 window_hit=1） | **11 / 16** | **68.8%** | 11 / 16（68.8%） |
| 六类归因分布 | ran_ok 11 · native_symbol 2（oculus×2）· vulkan 1（unity）· java_class 1（spic）· system_service 1（flower_finder）· gl 0 · webview 0 | 16 | ran_ok 11 · native_symbol 2 · vulkan 1 · java_class 1 · system_service 1 · gl 0 · webview 0 |

**结论：修后基线与 r49 最终（最优证据）读数逐枚一致，ran_ok 均为 11/16。** r49 报告的
「默认前缀一轮 16 枚」原始读数里 2 枚假阴性（sdl2 / Moonlight 被误归 `gl`）正是 #865 的两个噪声源，
r49 当时已用 wrap 前缀复跑订正；本轮用修后夹具在默认前缀下直接跑出正确归因，等于把那次「换前缀绕噪声」
的临时手段正式收口——**r49 的 11/16 数字维持有效，不需要向下订正**。

## §2 matrix-r51.tsv（16 行，7 列，字段数校验单一值=7）

| 归因 | APK（默认前缀 `atl-20261204` 直接读数） |
|---|---|
| ran_ok（11 枚） | AdaptiveIconDemo / accelerometerdemo / multitouch / compose_demo / demo_app / gles3jni / glmark2 / **Moonlight.V+** / ndk_sample_endless_tunnel / org.happysanta.gd_29 / **sample_sdl2_app** |
| native_symbol（2 枚） | oculus_vr_gl2hittestOXR（failed to link libopenxr_app.so，rc=1）、oculus_vr_gl2tri3dOXR（同，rc=134） |
| vulkan（1 枚） | sample_unity_app（rc=10，T109 既定真墙） |
| java_class（1 枚） | spic-v1.4.0（NoSuchMethodError: setTransitionGroup） |
| system_service（1 枚） | views_widgets_samples_flower_finder（Restarter IllegalStateException） |

加粗两枚即 r49 默认前缀下曾被误归 `gl` 的那两枚——本轮修后夹具一次跑对。

## §3 diff-r49-vs-r51.tsv 要点（逐枚 16 行，全列对照）

- **归因级变化：0 枚。** 16 枚的六类归因与 r49 最终读数全部一致。
- **由 #865 解释的方向（2 行）**：`sample_sdl2_app`（r49 默认读 gl → r51 ran_ok，GSK 自打
  `gdk_gl_context_make_current() failed` 噪声已按「谁打印」剥离）、`Moonlight.V+`（r49 默认读 gl →
  r51 ran_ok，`eglGetError: 12288` 子串误计已修）。证据同 `out/atl-gl-noise-r50-20261208/` §4。
- **不能由 #865 解释、单独标出的行（3 行，均非归因变化）**：
  1. `Moonlight.V+`：对照 r49 **wrap 复跑行**（rc=124/signal=0/service=2），r51 为 rc=134/signal=1/service=6
     —— 差异来自默认前缀 vs wrap 前缀的运行期行为（r50 改后复跑同为 134/signal=1，可复现）；
     r51 崩点证据 = `runs/Moonlight.V+.12.14.18/raw/atl.log` 尾部
     `UnsatisfiedLinkError: … couldn't find "libmoonlight-core.so"`（出窗+lifecycle=3 之后的 abort，
     归因仍按判据收 ran_ok）。
  2. `spic-v1.4.0`：counters java=5→4、service=4→3。#865 只改 GL 计数正则，java/service 正则未动 ⇒
     **这 2 个 counter 差异不能归功修法**；两轮 `first-errors.txt` 逐字相同（同一 NoSuchMethodError），
     差异属同错误行捕获条数的运行期方差。
  3. `oculus_vr_gl2tri3dOXR` / `hittestOXR`：atl_rc 在 1↔134 间摆（r49 两前缀之间已存在同方差），
     r50 已记账「同一归因面的运行期方差，非判据漂移」，本轮维持。
- 归因判据全程未动（`nl>0 && window_hit=1 ⇒ 5-window/ran_ok`；信号/rc 不当否决项）。

## §4 夹具自检读数（照抄）

```
$ bash scripts/atl-sandbox.sh --self-test
  ok:   S13 NEG: eglGetError: 12288 不计 gl（gl=0）
  ok:   S14 NEG: GSK 自打 gdk_gl_context 行不计 gl（gl=0）
  ok:   S15 POS: 真失败（eglMakeCurrent failed）仍计 gl（gl=1）
== self-test: PASS=15 FAIL=0 ==
```

## §5 现场与纪律

- 跑完残留：`pgrep -af android-translation-layer` 为空（仅自身命令自匹配）✔
- sway 常驻两路均为既有（`/tmp/vscreen/lob-remake` 728557 = 他人/本 profile 屏本体、
  `limbus-auto/tools/headless` = 他人 lane），本轮未启停任何 sway ✔
- 未设 `ATL_PREFIX`（默认 `~/.local/atl-20261204`）；`prefix-sha.before` 已存档且前缀未动 ✔
- 全程未碰 `:0`、未碰设备；外部命令均套 `timeout -k` ✔
- 判据 A 逐项：matrix 16 行 ≥ 12 ✔；列含 apk/stage/attribution ✔；新 ran_ok 11/16 + r49 旧值 11/16 已给 ✔；
  归因变化逐条列出（0 条 + 2 条 #865 方向 + 3 条非 #865 标出）✔；自检 15/0 ✔；无残留 ✔

## §6 r49 数字订正说明

**无需订正**：r49 报告收口时已按最优证据读数（wrap 复跑修正 2 枚）给出 11/16，与修后基线一致；
被订正的只是「默认前缀单轮」的中间读数（sdl2/Moonlight 的 `gl` 假阴性），该两枚在本轮 matrix 中
已直接以正确归因落档。
