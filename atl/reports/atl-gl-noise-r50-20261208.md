# ATL GL 判据噪声单点修（2026-12-08，第五十轮 lane A）

> 零设备、零外发、零 ATL 源树改动、基线前缀（`~/.local/atl-20261204` / `atl-wrap-20261205`）未动一个字节；
> 只改仓内两件夹具脚本。全部外部命令套 `timeout -k`，窗口只建在 vscreen headless 屏（lob-remake）。
> 一手证据：`out/atl-gl-noise-r50-20261208/`（`scripts-before/`、`before/`、`after/`、`matrix-before.tsv`、
> `matrix-after.tsv`、`selftest/`、`evidence-*`）。PITFALLS #838 线（判据噪声归属）建议追加本条，见 §6。

## §1 真因（两条，均已复现）

`scripts/atl-run.sh` 与 `scripts/atl-sandbox.sh` 的 `attribute()` 里 GL 计数正则（`ng`）：

1. **`glGetError` 是 `eglGetError` 的子串**：宽正则无词边界，`EGL::: eglGetError: 12288`
   （= `EGL_SUCCESS`，一次**成功**读回）被当成 GL 失败。注意 `\b` 也救不了——`e` 是词字符，
   `\bglGetError` 在 `eglGetError` 中间不成立，但子串匹配照样命中。
   原始证据（r49 与本轮改前复跑各一份，逐字节同类）：
   - `out/atl-coverage-r49-20261208/runs/Moonlight.V+.12.14.18/raw/atl.log:281`：`EGL::: eglGetError: 12288`
   - `out/atl-gl-noise-r50-20261208/before/Moonlight.V+.12.14.18/raw/atl.log:268`：`EGL::: eglGetError: 12288`
   ⇒ Moonlight.V+.12.14.18 被误归 `3-native/gl`（实际出窗，`window_hit=1`）。
2. **GSK 自打 `gdk_gl_context_make_current() failed` 被计入**：该行由 GSK/GDK 打（前缀
   `(android-translation-layer:<pid>): Gdk-WARNING **:`），App 的 GL 失败行从不带 Gdk-/Gtk- 日志前缀。
   原始证据：
   - r49：`runs/sample_sdl2_app/raw/atl.log` 第 112/114/116/118/120 行，5 行全带该前缀；
   - 本轮改前复跑：`out/atl-gl-noise-r50-20261208/before/sample_sdl2_app/raw/atl.log` 第 112–120 行，同为 5 行。
   ⇒ sample_sdl2_app 被误归 `3-native/gl`（实际 5-window 全齐，`lifecycle=5`、`window_hit=1`）。

## §2 修法与口径（两份脚本同步）

**备份**：改前 `cp -a` 落 `out/atl-gl-noise-r50-20261208/scripts-before/`（atl-run.sh、atl-sandbox.sh 各一份）。

两条口径都写进了两脚本的就地注释：

1. `glGetError` 改显式边界 `(^|[^A-Za-z_])glGetError`（行首或前一字符非字母/下划线才算独立函数名）；
   不用 `\b`（理由见 §1.1）。
2. GSK 自打行按「**谁打印的**」剥离：正则里**删掉** `gdk_gl_context_make_current\(\) failed` 模式，
   并在计数前先把 `Gdk-WARNING.*gdk_gl_context_make_current` 行从流里滤掉（双保险）。选这个口径的
   理由：该行只可能是 GSK/GDK 的日志（带 `Gdk-WARNING` 前缀），App 代码不可能以这个前缀打日志；
   若保留模式再按前缀豁免，等价但更绕。App 真打不出前缀行，故不漏真失败。
3. 实现细节（本轮踩到又修掉的坑）：`cnt()` 的第二个参数是**文件名**，过滤后的内容必须走管道
   （`grep -avE … | grep -aciE …`），不能当参数传给 `cnt` —— 否则 grep rc=2、计数恒 0，自检 S15 抓住了这一点。

同步改动面：`scripts/atl-run.sh` `attribute()` 的 `ng` 与 `first-errors.txt` 的 GL 抽样模式；
`scripts/atl-sandbox.sh` 抄写版 `attribute()` 的 `ng`。改后 `bash -n` 两件均过。

diff 规模：atl-run.sh **±15 行**、atl-sandbox.sh **±27 行**（含注释与自检用例）。

## §3 自检读数（`scripts/atl-sandbox.sh --self-test`，PASS=15 FAIL=0）

新增 S13–S15（既有自检入口，照抄读数；原文落 `selftest/sandbox-selftest.txt`）：

- **NEG-1 (S13)**：造一行 `EGL::: eglGetError: 12288` ⇒ `gl=0`，不算 gl — ok
- **NEG-2 (S14)**：造一行 GSK 风格 `(android-translation-layer:999): Gdk-WARNING **: … gdk_gl_context_make_current() failed` ⇒ `gl=0`，不算 gl — ok
- **POS-1 (S15)**：造一行真失败 `GLESv2: eglMakeCurrent failed (EGL_BAD_ALLOC)` ⇒ `gl=1`，仍算 gl — ok
- 混合行 smoke（`selftest/mixed.log`，3 行混放）⇒ 计数 = 1（只数真失败）。

## §4 四枚改前/改后同命令对照

命令完全一致：`scripts/atl-run.sh -t 120 -o out/atl-gl-noise-r50-20261208/{before,after} <apk>`，
默认前缀（不设 `ATL_PREFIX` ⇒ `~/.local/atl-20261204`），vscreen profile `lob-remake`。

| apk | 改前 (before) | 改后 (after) | 判定 |
|---|---|---|---|
| sample_sdl2_app | 3-native / **gl** / window_hit=yes / inner_rc=124 | **5-window / ran_ok** / yes / 124 | 修正 ✅ |
| Moonlight.V+.12.14.18 | 3-native / **gl** / yes / 134 | **5-window / ran_ok** / yes / 134 | 修正 ✅ |
| sample_unity_app | 3-native / vulkan / yes / 10 | 3-native / **vulkan**（不变）/ yes / 10 | 真失败未洗掉 ✅ |
| oculus_vr_gl2tri3dOXR | 3-native / native_symbol / yes / 134 | 3-native / **native_symbol**（不变）/ yes / 1* | 真失败未洗掉 ✅ |

TSV：`matrix-before.tsv` / `matrix-after.tsv`（列 = apk/stage/attribution/window_hit/atl_rc）。
\* oculus 两次运行 atl_rc 有运行期方差（134→1，均为 openxr 库链接失败的同一归因面，`failed to link libopenxr_app.so`），
归因与 stage 逐字不变，非判据漂移。改后计数器核对：sdl2 `gl=0 lifecycle=5`、Moonlight `gl=0 service=6 lifecycle=3`、
unity `vulkan=1`、oculus `native=5`——**gl 计数器没有一刀切归零**，真 GL 失败信号面完整保留（S15 为证）。

## §5 残留与现场

- 跑完现场：`ps -eo comm` 无 `android-translation-layer` 残留；sway 仅两路常驻
  （`/tmp/vscreen/lob-remake` = 本轮 lob-remake headless 屏本体、`limbus-auto/tools/headless` = 他人 lane 常驻），非遗留。
- 未碰 `:0`；`--self-test` 全程离线。

## §6 PITFALLS 归属建议

并入 **#838 线**（「归因判据噪声」系列，2026-12-05 VK_SUBOPTIMAL_KHR / Gdk-WARNING 同族），
建议补一行要点：**GL 计数正则里裸函数名必须加 `(^|[^A-Za-z_])` 边界（`eglGetError` 事件），且
`gdk_gl_context_make_current() failed` 是 GSK 自打日志（带 `Gdk-WARNING` 前缀）不算 App GL 失败；
另外 `cnt()` 第二参是文件名，过滤内容必须走管道**。
