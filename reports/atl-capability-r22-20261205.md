# ATL 能力面（2026-12-05，第二十二轮 lane b）——矩阵 + 一处真实缺口落地：shim 边界守卫

> 子代理在**实验与 A/B 都跑完之后**被网关断连掐死（`litellm.APIConnectionError`），补丁件/报告由父代理从落盘证据收口。
> 基线：`~/.local/atl-20261204`、`~/.local/atl-20261205-patched` **全程只读**；新前缀 = `~/.local/atl-20261205-r22`。
> 一手证据：`out/atl-r22-20261205/`（`ab/{old,new,exp-new}/`、`ab/evidence/`、`matrix/`、`build*.log`）。

## §0 结论

1. **能力面矩阵成形（11 行）**：三处 P1 真墙（原生库 wrap / GLES-SurfaceView / Vulkan WSI）已跨；本轮补上 **pthread/mutex 面**的边界守卫；剩余真缺口按可测性排序 = 音频播放在位性 > MediaCodec 解码可见性 > WebView > 多进程 > 32 位。
2. **本轮落地一处真缺口**：`bionic_translation` 的 `pthread_wrapper` 现在对**非法 mutex 指针**早拒（`EINVAL` + 一行诊断），补丁 `patches-userland/atl-20261205-r22/0001-…patch`（1 文件 +40/−0）。
3. **诚实边界**：这**不是** `0xd8` 的功能修复，**不延长进程寿命**。A/B 三档实测证明「任何 shim 侧非法指针策略只改死法」：shim 内 SIGSEGV(0xd8) → libunity `ud2`(SIGILL) → （对照：返回 0）libunity 0x150。`atl_rc=10` 仍在，因为它来自 libunity 对同一个 NULL 记录的继续解引用。
4. **不回归**：新前缀默认档 **5/5 `5-window ran_ok`**（`matrix/matrix-20261205.tsv`），`sample_unity_app` 采样帧 161（与旧前缀一致）。

## §1 能力面矩阵

| # | 能力面 | 现状 | 判据命令（可复跑） | 缺口 | 补法 | 成本 |
|---|---|---|---|---|---|---|
| 1 | Vulkan WSI | ✅ 跨过（默认档不建 X11 子窗，空句柄干净失败） | `bash scripts/atl-run.sh <unity apk> --profile lob-remake` → `5-window` | 真 swapchain 路径（swappy 记录初始化） | 真 Vulkan surface/swapchain（T109 出列项） | 大 |
| 2 | GLES / SurfaceView | ✅ 跨过（原判据假阳性，PITFALLS #839） | `scripts/atl-gles-surface.sh --self-test` + `atl-run.sh gles3jni` | 无 EGL surface 的 GLThread 等待态 | 已完成（判据修） | — |
| 3 | 原生库 wrap（`libgame.so` 9 枚缺符号） | ✅ 跨过（OpenSLES thin shim） | `atl-run.sh ndk_sample_endless_tunnel` → `ran_ok` | 其它 NDK 面（AAsset/AMediaCodec 等按需） | 逐符号 shim（`patches-userland/atl-20261205/`） | 中 |
| 4 | **pthread / mutex 边界** | 🟡 **本轮落地守卫** | `atl-run.sh sample_unity_app`；A/B 见 §2 | 上游 bug 的「记录为空」不可在此层修 | EINVAL 早拒 + 诊断（本补丁） | 小 |
| 5 | 音频播放（AudioTrack / OpenSLES 播声） | 🟡 链接已通、**出声未验** | 需带音频样本 APK + 宿主 PipeWire 采集（`pw-record`）判据 | 「无声但 ran_ok」不可区分 | 加音频判据（采集 RMS>阈值） | 中 |
| 6 | 输入（直投 InputFlinger） | 🟡 ATL 侧直投可用；宿主键以原始 evdev 码到达 | `archive/20261219-reports-old/droidloom-7479-device-20261204.md` 的 `abcqqqq` 口径 | ATL 侧无 `wl_keyboard.enter` 语义 | 事件映射层 | 中 |
| 7 | 剪贴板 / 通知 | ⬜ 未接 | 无夹具 | 需宿主 wayland 协议桥 | 新增桥 | 中 |
| 8 | MediaCodec 解码可见性 | ⬜ 未接（决策=只做「解码可见性」，不做硬解） | 无夹具 | 软件解码 + 帧可见 | 接 `libstagefright` 桩 | 大 |
| 9 | WebView | ⬜ 未接（双档决策已定） | 无夹具 | WebView 初始化链 | 双档（真 WebView / 桩） | 大 |
| 10 | 多进程 | ❌ 不支持（决策已定） | — | Binder 多进程 | 不在路线 | — |
| 11 | 32 位 | ❌ 不做（设备 `CONFIG_COMPAT=y`，先 arm64-only） | `grep CONFIG_COMPAT` | — | 按需再议 | — |

## §2 `0xd8` 边界守卫：A/B 三档实测（同命令同 APK）

命令（三档只换前缀变量）：
`bash scripts/atl-run.sh ~/apk-20261125/limbus/../../sample_unity_app.apk`（实际用仓内基准 APK，`--profile lob-remake`；每次 `out/atl-r22-20261205/ab/<tier>/`）

| 档 | 前缀 / 改动 | 崩溃原文（`ab/evidence/*.txt`） | stage / 归因 | `atl_rc` | 窗口 |
|---|---|---|---|---|---|
| old | `atl-20261205-patched`（未修） | `signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0xd8` / `#00 pc … libpthread_bio.so.0 (bionic_pthread_mutex_lock+64)` | `5-window` / `ran_ok` | **10** | 出（161 帧） |
| new | `atl-20261205-r22`（本补丁） | `libpthread_bio: bionic_pthread_mutex_lock: invalid mutex pointer 0xd8, refusing (EINVAL)` → `signal 4 (SIGILL), code 2 (ILL_ILLOPN) … #00 pc … libunity.so 0x2be8d5` | `5-window` / `ran_ok` | **10** | 出（161 帧） |
| exp-new | 非法指针**返回 0**（对照，非交付件，已回滚） | `signal 11 … fault addr 0x150` / `#00 pc … libunity.so 0x593c8d` | `5-window` / `ran_ok` | 10 | 出 |

**读法**：三档都 `ran_ok`、都出窗、都 `atl_rc=10` ⇒ 判据面完全一致；差异只在**崩点归属**。旧档崩在 shim（会误导成 ATL 缺陷），新档崩在 libunity 自己（`ud2`，即 libunity 对「mutex lock 失败」的 fatal 路径），对照档死法后移到 `+0x150`。
⇒ 「让这条记录不存在」才是功能解，而那是 T109 真墙③（真 Vulkan swapchain / swappy 初始化成功）的既定出列项，本轮不扩。

## §3 守卫的实际收益（不夸大）

- **可诊断性**：tombstone `#00` 从 `libpthread_bio.so.0` 变成 `libunity.so`，配合一行 `invalid mutex pointer 0x…, refusing (EINVAL)` 能直接读出「调用方把半初始化记录当对象」。
- **健壮性**：ATL 里任何 shim 入口收到脏指针都不再自己炸；同类面（`sem_*`、`pthread_cond_*`）可按同一模式扩。
- **没有的收益**：不改变运行寿命、不改变 `ran_ok` 判据、不绕过反作弊类检测。

## §4 构建与回滚

- 构建：`~/.local/atl-20261205-r22/work/build` 下 `ninja && ninja install`（`out/atl-r22-20261205/build5-final.log`，rc=0）；构建走 `build-slot`（本轮 26 槽 · 授予并发）。
- 回滚：`rm -rf ~/.local/atl-20261205-r22`；基线两个前缀零改动（`ls -l` 时间戳 12-04/12-05 早期）。
- 补丁与说明：`patches-userland/atl-20261205-r22/{0001-*.patch,README.md}`。

## §5 硬线

GUI 全程 `vscreen exec lob-remake`（`atl-run.sh` 内置 `:0` 隔离断言未绕过）；外部命令套 `timeout -k`；零设备动作；未 git commit/push；对 ATL 上游**未发**任何 issue/MR（只写本报告）。

## §6 gate 输出（父代理收口时独立重跑，rc=0）

```
== lane b ==
  ok:   B1 报告契约（矩阵/判据/0xd8/A-B/回归/回滚）
  ok:   B2 补丁 1 枚且含 diff 头（0001-pthread-wrapper-screen-invalid-mutex-pointers.patch）
  ok:   B3 矩阵 5 枚、全部 ran_ok
  ok:   B4 落盘日志里能查到 0xd8（对照可复现）
  ok:   B5 未见 :0 直连
  SKIP: B6 未新增 atl-mutex-probe.sh（可选）
  ok:   X 阴性对照（b）：桩报告判红
== gate rc=0 ==
```

> 收口备注：本 lane 子代理在实验完成后被 `litellm.APIConnectionError` 掐死，**补丁件/README/本报告由父代理从落盘证据补齐**，A/B 与矩阵均为子代理原跑读数（未重跑）。门侧同轮修了两处误红（矩阵无表头被少算一行、`宿主 DISPLAY=:0 已剥离` 说明行被当成直连），并给门加了「判据函数未定义 / `_common.sh` 加载失败 ⇒ 必红」的护栏（已变异验证：语法坏掉 rc=1，正常 rc=0）。
