# ATL 真墙①余项（OpenSLES 面 7 枚符号）第三十六轮 lane ATL：定因收口 = **整库缺失，装库即解**（2026-12-06）

> 性质：**主机侧 headless**。全部运行走 `vscreen exec`（`lob-remake` = headless sway + Xwayland）；
> 未在 `:0` 建窗（`atl-run.sh` 自带 `WAYLAND_DISPLAY` 空 + `DISPLAY!=:0` 断言，每跑 `host_display_stripped=yes`）、
> 零设备动作、零外发、零 `git commit`。基线前缀 `~/.local/atl-wrap-20261205` **只读未改**（新前缀 = `~/.local/atl-opensles-r36`，由 `cp -a` 派生）。
> 证据 = `out/atl-opensles-r36-20261206/`（`opensles-symbols.tsv`、`repro-{base,new}/`、四跑 `verdict.txt`+`raw/atl.log`）。

## 0. 结论（一句话）

**能推进，且已推进完：7 枚符号一个都不缺实现——缺的是「把现成库装进 ATL 前缀」这一步。**
ATL 自己不做 OpenSLES（两棵树 `grep SL_IID` = **0**），`bionic_translation` 只做了名字映射
（`cfg.d/bionic_translation.cfg:8` `libOpenSLES.so → libOpenSLES.so.1`），而**没有任何前缀安装那个被映射的文件**
（5 个前缀 `find -name 'libOpenSLES*'` 全空）。上游本来就有实现（ATL 树内 `src/libopensles-standalone`，子模块 `c698262`），
7 枚符号逐一命中、**无名字/版本差异**（`libgame.so` 侧这 7 条 `SL_*` 全是 unversioned `*全局*` 符号，`@LIBC` 只出现在 libc 调用上）。
⇒ 本轮把它装成前缀里的一等件后，`ndk_sample_endless_tunnel` 由 `3-native / native_symbol` 变成
**`5-window / ran_ok`（`native=0 gl=0 lifecycle=3 signal=0`，窗口 `Endless Tunnel`）**，**不需要 `LD_PRELOAD`、不需要沙箱特例**；
`demo_app`/`gles3jni`/`sample_sdl2_app` 同前缀回归 3/3 `5-window` 不回归。

## 1. 符号矩阵（`out/atl-opensles-r36-20261206/opensles-symbols.tsv`）

来源：`libgame.so` = `unzip -p <tunnel.apk> lib/x86_64/libgame.so`（472 624 B），`needed.txt` = `readelf -d`。

| 符号 | 类型 / 重定位 | `DT_NEEDED` 面 | 定义方 | 缺在谁身上 / 判定 |
|---|---|---|---|---|
| `slCreateEngine` | FUNC / `R_X86_64_JUMP_SLOT` | `libOpenSLES.so` | 上游 `libopensles-standalone`（`T slCreateEngine`） | **整库缺失**；非符号级缺口 ⇒ 装库即解 |
| `SL_IID_ENGINE` | OBJECT / `GLOB_DAT` | 同上 | 同上（`D`） | 同上 |
| `SL_IID_PLAY` | OBJECT / `GLOB_DAT` | 同上 | 同上（`D`） | 同上 |
| `SL_IID_BUFFERQUEUE` | OBJECT / `GLOB_DAT` | 同上 | 同上（`D`） | 同上 |
| `SL_IID_VOLUME` | OBJECT / `GLOB_DAT` | 同上 | 同上（`D`） | 同上 |
| `SL_IID_EFFECTSEND` | OBJECT / `GLOB_DAT` | 同上 | 同上（`D`） | 同上 |
| `SL_IID_ENVIRONMENTALREVERB` | OBJECT / `GLOB_DAT` | 同上 | 同上（`D`） | 同上 |

- 缺项枚举（静态全集，非「每阶段首缺」）：`undefined(libgame.so)` = **164** 枚，前缀+宿主提供方并集扣掉后 **= 7 枚，正好上表**
  （`repro-base/missing.txt`；`repro-new/missing.txt` 为空）。
- 三个候选归因逐条否掉：**ATL 侧未实现 = 真**（`src/android_translation_layer` + `src/bionic_translation` 的 `SL_IID` 命中数 0）；
  **bionic_translation 侧 = 映射是悬空的**（`cfg.d:8` 指向 `libOpenSLES.so.1`，前缀里没有这个文件 →
  `linker/linker.c:1541-1547` 换完名字交给宿主 loader，找不到 ⇒ `cannot locate symbol`）；
  **名字/版本差异 = 无**（7 条 unversioned global，与上游导出逐字相同）。

## 2. 判据（一条命令 + 期望输出，可复核）

```sh
# 缺项（静态全集）：换前缀即得到「修前 / 修后」两个读数
timeout -k 10 60 ./scripts/atl-wrap-repro.sh -p ~/.local/atl-opensles-r36 --check ; echo rc=$?
```
期望（本轮实测）：
```
== 缺项 = 0（前缀 /home/xuqianhui/.local/atl-opensles-r36）==
rc=0
```
同命令对未装库的基线前缀 ⇒ `== 缺项 = 7 枚（前缀 /home/xuqianhui/.local/atl-wrap-20261205）==` + `rc=1`（7 行逐条）。
装/判本身：`./scripts/atl-opensles-install.sh -p <prefix> --check`（文件 + SONAME + 7/7 符号 + cfg.d 映射，`rc=0` 才算真）。

## 3. 逐字输出（原件在 `out/atl-opensles-r36-20261206/`）

**(a) 修前**（`ATL_PREFIX=~/.local/atl-wrap-20261205`，加 `ANDROID_LOG_TAGS='*:v' LINKER_PRINT_MISSING_SYMBOLS_AND_DIE=1`；
`baseline-wrap/…/raw/atl.log`，pid 2570156）——`PRINT_MISSING` 模式**每个重定位阶段只报第一枚**：

```
D/[bionic_linker](2570156): dl_err filled:cannot locate symbol "slCreateEngine" referenced by "libgame.so"...
D/[bionic_linker](2570156): dl_err filled:cannot locate symbol "SL_IID_BUFFERQUEUE" referenced by "libgame.so"...
```
（`grep -ao 'cannot locate symbol "[^"]*"' | sort | uniq -c` ⇒ 各 1 次；不加 `*:v` 时这条走 `DEBUG` 被 fake logd 吞掉，只剩 `failed to link libgame.so`。）

**(b) 修后**（`ATL_PREFIX=~/.local/atl-opensles-r36`，**无 `LD_PRELOAD`**，同样 `*:v`；`prefix-real-verbose/…/raw/atl.log`，pid 2814180）：

```
D/[bionic_linker](2814180): Loaded libOpenSLES.so with glibc dlopen
V/[bionic_linker](2814180): libgame.so hooked symbol slCreateEngine to 0x7ed4c8024cb5
V/[bionic_linker](2814180): libgame.so hooked symbol SL_IID_BUFFERQUEUE to 0x7ed4c8038bf8
V/[bionic_linker](2814180): libgame.so hooked symbol SL_IID_EFFECTSEND to 0x7ed4c8038c18
V/[bionic_linker](2814180): libgame.so hooked symbol SL_IID_ENGINE to 0x7ed4c8038c20
V/[bionic_linker](2814180): libgame.so hooked symbol SL_IID_ENVIRONMENTALREVERB to 0x7ed4c8038c30
V/[bionic_linker](2814180): libgame.so hooked symbol SL_IID_PLAY to 0x7ed4c8038ca0
V/[bionic_linker](2814180): libgame.so hooked symbol SL_IID_VOLUME to 0x7ed4c8038cf8
```
`grep -ac 'cannot locate symbol'` = **0**。

**(c) 判据读数（干净档，不带 `*:v`）**

| 跑 | 前缀 / 挂载 | stage / attribution | counters | 窗口 |
|---|---|---|---|---|
| `baseline-noshim` | `atl-20261204`（连 libandroid 两补丁都没有） | `3-native / gl`※ | `native=21 … signal=1`，`atl_rc=134` | `com.google.sample.tunnel` |
| `baseline-wrap-clean` | `atl-wrap-20261205`（有补丁，无 OpenSLES 库），**干净档** | **`3-native / native_symbol`** | `native=6 gl=0 lifecycle=0 signal=1`，`atl_rc=134` | `com.google.sample.tunnel` |
| `baseline-wrap` | 同上，但带 `*:v` 取证开关 | `3-native / gl`※ | `native=20 … signal=1` | 同上 |
| `prefix-real-noload` | **`atl-opensles-r36`（装了库，无 LD_PRELOAD）** | **`5-window / ran_ok`** | **`native=0 gl=0 lifecycle=3 signal=0`** | `Endless Tunnel` |
| `scripted-clone` | 同上（由 `atl-opensles-install.sh --clone-from` 现造） | **`5-window / ran_ok`** | 同上 | `Endless Tunnel` |

※ 这两行 `attribution=gl` 是**我的取证开关造成的假阳性**：`ANDROID_LOG_TAGS='*:v'` 让 app 自己的
`glGetError`×56 + `GLESv2`×8 行可见（`gl` 计数器 0→64），不是 GL 失败；同一前缀的**干净档**（`baseline-wrap-clean`）读数 =
`3-native / native_symbol`。**取证跑与归因跑必须分开**——这条已写进 §5 建议。

**(d) 不回归**（同 `atl-opensles-r36` 前缀，`t=25`）：`demo_app` / `gles3jni` / `sample_sdl2_app` = **3/3 `5-window`**，均 `native=0 gl=0`。

## 4. 改动（只在 `scripts/`）

| 路径 | 改动 | 自测 |
|---|---|---|
| `scripts/atl-opensles-install.sh`（新，`+x`） | 装 + 判：源库 SONAME/7 枚符号**齐了才装**；落 `libOpenSLES.so.1.0.1` + `.so.1`/`.so` 两条软链；`--check` = 文件+SONAME+7/7+cfg.d 映射；`--clone-from` 派生新前缀；`--dry-run`；`--self-test` | `--self-test` **PASS=7 FAIL=0**（S1 无库/S3 空文件/S4 无 cfg/S7 缺 `.so.1` 四条 NEG，S2/S5/S6 三条 POS） |
| `scripts/atl-wrap-repro.sh` | 修一处模型缺口：提供方并集**没算 `cfg.d` 的映射目标**，导致「库已装好」仍被静态差集报成 7 枚缺项（先前必须手加 `-x` 才对）。现按 `cfg.d/*` 的每个 target 在前缀 libdir/`$PREFIX/lib` 里存在即计入 | 基线前缀仍 `rc=1`（7 枚）、新前缀 `rc=0`；`--check` 无 `-x` |

复现（端到端，一条命令起）：
```sh
timeout -k 10 300 ./scripts/atl-opensles-install.sh -p ~/.local/atl-opensles-r36 \
  --clone-from ~/.local/atl-wrap-20261205
ATL_PREFIX=$HOME/.local/atl-opensles-r36 timeout -k 20 180 ./scripts/atl-run.sh -p lob-remake \
  -o out/atl-opensles-r36-20261206/prefix-real-noload out/atl-20261204/src/atl_test_apks/ndk_sample_endless_tunnel.apk
# 期望：stage=5-window / attribution=ran_ok / counters=… native=0 gl=0 lifecycle=3 signal=0
```
回退：`rm -rf ~/.local/atl-opensles-r36 out/atl-opensles-r36-20261206`；两个脚本 `git checkout -- scripts/atl-wrap-repro.sh` + 删新脚本即净。

## 5. 未做 / 下一步（按代价排，都不需外发）

1. **口径决定（父代理，1 行改动）**：`scripts/atl-sandbox.sh` 的 `OPENSLES_MODE=auto` 仍优先 `LD_PRELOAD` 我们的 shim，
   `LD_PRELOAD` 会**盖住**前缀里的真库 ⇒ 沙箱矩阵现在跑的还是 shim。库已是一等件后建议把默认改成「前缀内有 `libOpenSLES.so.1` 就用它，
   否则才 preload shim」（r27 §4 已把这条列为待决）。本轮**不动默认**（未批准）。
2. **`atl-p0-build.sh` 补 `--step 5`**：把 `src/libopensles-standalone` 的 meson 构建 + 本脚本的安装串进 P0 链，
   否则新前缀每轮都要手工克隆/装（当前是 `--clone-from` 两步）。
3. **登记一条 PITFALLS**（建议，本轮只写报告）：`ANDROID_LOG_TAGS='*:v'` 会把 `gl` 计数从 0 抬到 64（app 自己的 `glGetError` 行）
   ⇒ 符号取证档与归因档必须分开跑；与 #838/#839 同类（判据假阳性）。
4. **上游面**（外发需批准，本轮零外发）：`libopensles-standalone` 本来就是 ATL `doc/Build.md:84` 的可选依赖，
   提的只能是「把它做成 P0 前置/安装步骤」这类建议，**不是缺口 issue**。

## 6. 父代理复核 + 已落地的两处口径（2026-12-06 第三十六轮收口）

**独立复跑（不看子代理自述）**：

| 判据 | 命令 | 读数 |
|---|---|---|
| 装/判自检 | `scripts/atl-opensles-install.sh --self-test` | **PASS=7 FAIL=0**（4 条 NEG 含「空文件」「缺 cfg 映射」「缺 .so.1 软链」） |
| 差集修前 | `scripts/atl-wrap-repro.sh -p ~/.local/atl-wrap-20261205 --check`（未装时） | 缺项 **7**、`rc=1` |
| 差集修后 | 同上（装后）/ `-p ~/.local/atl-opensles-r36` | 缺项 **0**、`rc=0` |

**改动 1（已做，父代理口径）：`OPENSLES_MODE=auto` 不再无脑 preload。**
`scripts/atl-sandbox.sh` 的 `opensles_resolve()` 现在判 `$ATL_PREFIX/lib/x86_64-linux-gnu/libOpenSLES.so.1`（可用 `ATL_OPENSLES_REAL_LIB` 覆写）：
**真库在 ⇒ 不挂 shim**（让 bionic_translation 的 cfg.d 映射生效），真库缺席才退回 shim。理由：`LD_PRELOAD` 会盖住真库，
否则「装库即解」在沙箱矩阵里会被 shim 假绿掩盖。判据自证加了两条**成对**子测：

```
S11 auto：前缀有 libOpenSLES.so.1 ⇒ 不 preload shim（让真库走 cfg.d 映射）
S12 auto NEG 控制：真库缺席 + shim 在 ⇒ 退回 preload shim
== self-test: PASS=12 FAIL=0 ==
```

**改动 2（已做）：真库装进默认前缀** `~/.local/atl-wrap-20261205`（`scripts/atl-sandbox.sh` 与 `atl-run.sh` 的探测首选）。
装后 `--check` = `OK 文件/SONAME/符号 7/7/cfg.d`（`rc=0`）；回退 = 删该前缀下 `libOpenSLES.so{,.1,.1.0.1}` 三个件。

**端到端（默认前缀，无 `LD_PRELOAD`，headless `lob-remake`，宿主 `:0` 已剥离）**：

```
./scripts/atl-sandbox.sh --run out/atl-20261204/src/atl_test_apks/ndk_sample_endless_tunnel.apk -t 90
[atl-sandbox.sh] OpenSLES shim：关
stage=5-window  attribution=ran_ok  counters=java=0 native=0 gl=0 vulkan=0 … lifecycle=3 signal=0
window_hits=|Endless Tunnel|3493054;|com.google.sample.tunnel|3493054   opensles=off
```

（`atl_rc=124` = 采样器按时长收尾，非失败；`window_hit=1`。）

**未做**（保持子代理的排序 2/3）：`atl-p0-build.sh --step 5` 串接；`ANDROID_LOG_TAGS='*:v'` 抬 `gl` 计数的 PITFALLS 登记（本轮只在本节留字）。
写盘风险：无（只写用户 `~/.local` 前缀与 `out/`）。
