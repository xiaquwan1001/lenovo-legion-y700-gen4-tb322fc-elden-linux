# ATL T107：OpenSLES 面（thin shim + 沙箱挂载 + 矩阵 + `--net` 语义），2026-12-05 第十七轮 lane a

> 性质：**主机侧**。零设备写（未 ssh/adb/fastboot/scp）、**零外发**（未发信/issue/MR/评论、未 push）、
> GUI 只走 `vscreen exec lob-remake`（本 lane 独占，**未碰 `:0`**，收工已 `vscreen stop`）。
> 物料沿用：ATL 前缀 `~/.local/atl-wrap-20261205`（**只读绑定**，md5 未变）、art 产物 `out/atl-20261204/src/art_standalone/out/host/linux-x86`、APK `out/atl-20261204/src/atl_test_apks/`。
> 新件：`scripts/atl-opensles-shim.sh`、`scripts/atl-sandbox-matrix.sh`、`scripts/atl-sandbox.sh`（改）+ 产物根 `out/atl-t107-20261205/`。
> 上游依据 = `TASKS/next/T107.md`、`reports/atl-native-wrap-20261205.md` §3/§7、`reports/atl-p2-sandbox-20261205.md`。

## 0. 一句话

余下的 7 枚缺符号（`slCreateEngine` + 6×`SL_IID_*`）**宿主没有真实现可挂**，所以自编 15 KB 的 thin shim：
导出形状与 UUID 逐条照 AOSP `frameworks/wilhelm`（不是自创），**只在沙箱内**以 `--ro-bind` + `LD_PRELOAD` 挂进去。
`ndk_sample_endless_tunnel` 从 `3-native/native_symbol`（`signal=1`、`rc=134`）前进到 **`signal=0`、`lifecycle=3`、跑满时间盒（`inner_rc=124`）、无头屏上真出窗 `Endless Tunnel`**；
同条件 `--no-opensles` 对照仍回到 `native_symbol`（差一次属性切换，见 §5）。四枚 APK 的沙箱矩阵落 `out/atl-t107-20261205/sandbox-matrix-20261205.tsv`。

## 1. 7 枚符号的来源决策：**没有真库，走 thin shim**

按「先找现成实现」的顺序实测：

```bash
ldconfig -p | grep -i -E 'opensles|OpenSLES'          # 空（rc=1；宿主没有任何 libOpenSLES）
find / -name 'libOpenSLES*' 2>/dev/null | wc -l       # 有命中，但全在 NDK sysroot
```

命中项只有 `~/android-dev/sdk/ndk/28.2.13676358/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/<abi>/<api>/libOpenSLES.so`
（15 个 ABI×api 组合各一份）。它们是**链接用 stub，不是实现**：

```
$ file  .../sysroot/usr/lib/x86_64-linux-android/29/libOpenSLES.so
ELF 64-bit LSB shared object, x86-64, … with debug_info, not stripped
$ nm -S -D --defined-only …/29/libOpenSLES.so | grep -E 'slCreateEngine|SL_IID_(ENGINE|PLAY|BUFFERQUEUE)$'
0000000000001000 0000000000000001 T slCreateEngine
0000000000003050 0000000000000004 B SL_IID_BUFFERQUEUE
0000000000003064 0000000000000004 B SL_IID_ENGINE
00000000000030a4 0000000000000004 B SL_IID_PLAY
$ readelf -x .data …/29/libOpenSLES.so        # 没有 .data 段（全 bss，无内容）
```

两条否决理由：①`slCreateEngine` 只有 1 字节、`SL_IID_*` 是 4 字节 `B`（ndk-stub 生成器不知道它们是 8 字节指针数据），
调一下就崩；②它的 `DT_NEEDED` 是 bionic 的 `libc.so/libm.so/libdl.so`，塞不进 glibc 进程。
⇒ **决策：自编 thin shim**（这也与 `TASKS/next/T107.md`「最小」一条一致；「正解」（在 `bionic_translation` 里做 OpenSLES 子项目 / 给上游报缺口）属于后续，需要单独决策与外发批准，本 lane 不碰）。

## 2. 常量与符号形状：**逐条抄 AOSP，不自创**

shim 源码 `out/atl-t107-20261205/src/sl_opensles_shim.c`（3912 B）。两件事都不是猜的：

- **数据形状**：`include/SLES/OpenSLES.h:94-100` 里 `typedef const struct SLInterfaceID_ { u32; u16; u16; u16; u8[6]; } * SLInterfaceID;`（16 字节 UUID）；
  `src/sl_iid.cpp:41` 等行定义成 `const SLInterfaceID SL_IID_ENGINE = &SL_IID_array[MPH_ENGINE];`
  ⇒ **导出的符号本身是 8 字节指针**，指向 16 字节 UUID 常量（应用取 `&SL_IID_ENGINE` 才是「指向指针的指针」，正是 `CreateAudioPlayer(pInterfaceIds)` 要的）。
- **UUID 取值**：AOSP `frameworks/wilhelm` @ `refs/heads/main`，commit `5674f27e4c8333495518d07a676d0664d92fd74d`，
  `src/OpenSLES_IID.cpp` 表项逐条抄录（行号写在源码注释里）：

| 符号 | UUID（AOSP 表项） | 原行 |
|---|---|---|
| `SL_IID_ENGINE` | `8d97c260-ddd4-11db-958f-0002a5d5c51b` | L90 |
| `SL_IID_PLAY` | `ef0bd9c0-ddd7-11db-bf49-0002a5d5c51b` | L122 |
| `SL_IID_BUFFERQUEUE` | `2bc99cc0-ddd4-11db-8d99-0002a5d5c51b` | L80 |
| `SL_IID_VOLUME` | `09e8ede0-ddde-11db-b4f6-0002a5d5c51b` | L144 |
| `SL_IID_EFFECTSEND` | `56e7d200-ddd4-11db-aefb-0002a5d5c51b` | L88 |
| `SL_IID_ENVIRONMENTALREVERB` | `c2e5d5f0-94bd-4763-9cac-4e234d06839e` | L94 |

（上一轮的一次性实验桩里那 6 个 UUID 是**编的**，本轮按上表替换；`out/atl-wrap-20261205/experiment/libopensles_stub.c` 保持原样不动，只作历史。）
`slCreateEngine()` 的返回值用 `SL_RESULT_FEATURE_UNSUPPORTED = 0x0000000C`（`OpenSLES.h:210`）——**不是自创数字**，也意味着**音频不可用**。

抓取痕迹（公开源码，读不算外发）：`out/atl-t107-20261205/provenance/{OpenSLES_IID.cpp,sl_iid.cpp,OpenSLES.h,SHA256SUMS.txt,README.md}`。

## 3. 构建与 `nm -D` 读数

```bash
bash scripts/atl-opensles-shim.sh --build     # gcc -std=c11 -O2 -fPIC -shared -Wall -Wextra -Werror
bash scripts/atl-opensles-shim.sh --check
```

```
0000000000001100 000000000000000a T slCreateEngine
0000000000003e50 0000000000000008 D SL_IID_BUFFERQUEUE
0000000000003e40 0000000000000008 D SL_IID_EFFECTSEND
0000000000003e60 0000000000000008 D SL_IID_ENGINE
0000000000003e38 0000000000000008 D SL_IID_ENVIRONMENTALREVERB
0000000000003e58 0000000000000008 D SL_IID_PLAY
0000000000003e48 0000000000000008 D SL_IID_VOLUME
```

产物 `out/atl-t107-20261205/lib/libopensles_shim.so` = 15752 B。`--self-test` 11 条全绿（含逐字节 UUID 比对：
`python3 ctypes` 读 `SL_IID_*` 指向的 16 字节，与 AOSP 表值比；另有 1 条 NEG：篡改期望值必须判不等）。
**注意**：`SL_IID_*` 是 `D`（`.data.rel.ro`）不是 `T`——gate 的符号名匹配只看名字，形状由 `--self-test` S2 单独盯。

## 4. 挂载方式：**只在沙箱内**（`--ro-bind` + `--setenv LD_PRELOAD`），系统路径与前缀一律不写

`scripts/atl-sandbox.sh` 新增（默认自动探测，产物在就挂）：

- `--opensles` 强制挂（产物缺 ⇒ 退出码 2）、`--no-opensles` 关（对照档），默认 `auto`；
- 挂载形态 = 内层 `bwrap` argv 里多两条：`--ro-bind <shim> <shim>` + `--setenv LD_PRELOAD <shim>`，
  即 **shim 只在那一个 bwrap 进程树里可见**；宿主、`~/.local/atl-20261204`、`~/.local/atl-wrap-20261205` 都不落一份拷贝。

`--dry-run` 读数（节选，`out/atl-t107-20261205/demo_app/bwrap-argv.txt` 同形）：

```
[atl-sandbox.sh] OpenSLES shim：挂（LD_PRELOAD） /home/xuqianhui/y700-elden/out/atl-t107-20261205/lib/libopensles_shim.so
  bwrap … --ro-bind /home/xuqianhui/y700-elden/out/atl-t107-20261205/lib/libopensles_shim.so <同一路径> \
        --setenv LD_PRELOAD /home/xuqianhui/y700-elden/out/atl-t107-20261205/lib/libopensles_shim.so …
```

★ 本轮抓到并修掉一个**会让读数变假账**的 bug（值得记）：`--__inner` 那层是重新进入本脚本、**不带外层选项**，
最初 `OPENSLES_MODE` 没有 export，于是外层 `--no-opensles` 照样把 shim 挂上（`bwrap-argv.txt` 与实际执行不一致）。
修法 = `OPENSLES_MODE="${OPENSLES_MODE:-auto}"` + 加进 export 行；self-test 新增 **S10** 专门盯这条传播链（现 PASS=10 FAIL=0）。

另修一处**换前缀就跑不起来**的老坑：ATL 二进制的 `RUNPATH` 硬编码 `~/.local/atl-20261204/…`（`reports/atl-native-wrap-20261205.md` §6），
沙箱里那条路径不可见 ⇒ 换前缀到 `atl-wrap-20261205` 时 `libtranslation_layer_main.so` 找不到（`atl_rc=127`）。
修法 = `ATL_LD` 补第 4 段 `<prefix>/lib/x86_64-linux-gnu/java/dex/android_translation_layer/natives`（旧前缀下该目录同样存在，不改变旧读数）。

## 5. 判据读数（tunnel 前进 + 不回归）

命令（可复现；每次 `timeout -k 20 150` 包一层，单条串行）：

```bash
ATL_PREFIX=$HOME/.local/atl-wrap-20261205 ATL_P2_OUT=$PWD/out/atl-t107-20261205 \
  timeout -k 20 150 bash scripts/atl-sandbox.sh --run out/atl-20261204/src/atl_test_apks/<apk>.apk -t 45
# 对照档加 --no-opensles
```

| 读数 | stage / attribution | counters | atl/inner rc | window_hit | 原件 |
|---|---|---|---|---|---|
| **tunnel + shim** | `3-native / vulkan` | `native=0 gl=0 **signal=0 lifecycle=3**` | 124/124 | 1（`Endless Tunnel`） | `ndk_sample_endless_tunnel/stages.tsv` |
| **tunnel − shim**（NEG） | `3-native / **native_symbol**` | `native=6 service=4 **signal=1 lifecycle=0**` | 134/134 | 1（只有壳窗 `com.google.sample.tunnel`） | `neg-noshim2/…/stages.tsv` |
| `gles3jni` | `3-native / vulkan`（gl 面 `gl=3` 在 counters 里） | `gl=3 vulkan=1 signal=0 lifecycle=3` | 124/124 | 1（`GLES3JNI`） | `gles3jni/stages.tsv` |
| `demo_app` | `5-window / **ran_ok**` | `全 0，lifecycle=3 signal=0` | 124/124 | 1（`demo_application`） | `demo_app/stages.tsv` |
| `sample_sdl2_app` | `3-native / vulkan` | `gl=0 vulkan=1 signal=0 lifecycle=4` | 124/124 | 1（`Game`/`org.libsdl.app`） | `sample_sdl2_app/stages.tsv` |

**tunnel 的硬证据**（`ANDROID_LOG_TAGS='*:v'` 那次，`out/atl-t107-20261205/evidence/tunnel-verbose/…/raw/atl.log`）：

```
V/[bionic_linker](    2): libgame.so hooked symbol slCreateEngine to 0x716734c84100
V/[bionic_linker](    2): libgame.so hooked symbol SL_IID_BUFFERQUEUE to 0x716734c86e50
V/[bionic_linker](    2): libgame.so hooked symbol SL_IID_EFFECTSEND to 0x716734c86e40
V/[bionic_linker](    2): libgame.so hooked symbol SL_IID_ENGINE to 0x716734c86e60
V/[bionic_linker](    2): libgame.so hooked symbol SL_IID_ENVIRONMENTALREVERB to 0x716734c86e38
V/[bionic_linker](    2): libgame.so hooked symbol SL_IID_PLAY to 0x716734c86e58
V/[bionic_linker](    2): libgame.so hooked symbol SL_IID_VOLUME to 0x716734c86e48
D/[bionic_linker](    2): [     0 finished linking libgame.so ]
```

地址可自证：`0x716734c86e60 − 0x3e60 = 0x716734c83000` = 该次 `LD_PRELOAD` 的 shim 基址，`SL_IID_ENGINE` 的 nm 偏移正是 `0x3e60`。
（★ 那次的 counters 是 `native=14 gl=64`：`*:v` 把所有 DEBUG 噪声都打开了，所以**判据一律用默认日志级**跑，verbose 只用来取原文。）

**关于 `stage=` 停在 `3-native`**：四个 APK 都出现了同一行 GTK 噪声把 attribution 推到 `vulkan`：

```
(android-translation-layer:2): Gdk-WARNING **: vkQueuePresentKHR(): A swapchain no longer matches the surface properties exactly,
 but can still be used to present to the surface successfully. (VK_SUBOPTIMAL_KHR) (1000001003)
```

是 GSK 的 Vulkan 后端自检在报，**不是 APK 的 Vulkan 墙**；`attribute()`（从 `atl-run.sh` 抄来，判 vulkan 优先于 lifecycle）数到了 `swapchain` 这个词。
A/B 三次配置都复现，与 shim、与前缀都无关：

| 配置 | gles3jni 读数 |
|---|---|
| wrap 前缀 + shim | `3-native/vulkan`，`gl=3 vulkan=1` |
| wrap 前缀 + `--no-opensles`（`ctl-gles-noshim/`） | 同上 |
| 旧前缀 `atl-20261204` + `--no-opensles`（`ctl-gles-oldprefix/`） | 同上 |

⇒ **不回归的判据看 counters 不看单点 attribution**：`gles3jni` 的 GL 面计数 `gl=3`、`lifecycle=3`、`signal=0`、`inner_rc=124` 与基线一字不差（`reports/atl-native-wrap-20261205.md` §5 的 `gl(124)`）；
`demo_app` 仍 `5-window/ran_ok`；`sample_sdl2_app` 反而从基线的 `gl` 走到 `gl=0/lifecycle=4`（该枚判据本就不稳定，见 §6 的既有登记）。

## 6. 沙箱矩阵（`scripts/atl-sandbox-matrix.sh`）

```
$ bash scripts/atl-sandbox-matrix.sh --help        # 契约
$ bash scripts/atl-sandbox-matrix.sh --self-test   # PASS=5 FAIL=0（含 2 条 NEG：缺 stages.tsv ⇒ no-reading、--net 透传）
$ timeout -k 20 900 bash scripts/atl-sandbox-matrix.sh --run -t 45
  matrix 落盘：out/atl-t107-20261205/sandbox-matrix-20261205.tsv（4 枚 APK；real 4m0s）
```

| apk | stage | attribution | window_hit | sandbox | opensles |
|---|---|---|---|---|---|
| demo_app | 5-window | ran_ok | 1 | bwrap | shim:…/libopensles_shim.so |
| gles3jni | 3-native | vulkan | 1 | bwrap | shim:…/libopensles_shim.so |
| sample_sdl2_app | 3-native | vulkan | 1 | bwrap | shim:…/libopensles_shim.so |
| ndk_sample_endless_tunnel | 3-native | vulkan | 1 | bwrap | shim:…/libopensles_shim.so |

设计：只编排（逐枚调 `atl-sandbox.sh --run`，`timeout -k 20 105` 包一层），归因不重算；写 TSV 先 `.tmp` 再 rename（中断不留半张表）；
`opensles` 列照抄 `verdict.txt` 的 `opensles=` 行；前缀默认 `ATL_PREFIX=$HOME/.local/atl-wrap-20261205`（带两枚 `libandroid` 补丁的那份），可用环境变量覆盖并在日志里打出来。
`--net` / `--opensles` / `--no-opensles` 原样透传给沙箱脚本。

## 7. `--net` 语义：**已落定 = 保持现实现（默认不断网，`--net` 才 `--unshare-net`）**

一句话理由（已写进 `scripts/atl-sandbox.sh --help` 与脚本头）：**本面研究的变量是 APK 的 ATL 能力，不是网络策略；
默认档必须与 P1/P2 历史读数同构，否则每改一次默认值，`stages.tsv` 就少一个可比基线。**

反方向的理由（也记下来，便于将来翻案）：默认断网更"安全"，且这 4 枚 APK 都不需要网络。
但它会让「沙箱档 vs P1 直跑档」的对照多一个变量（P1 直跑从未断网），而且真要防网络也应该走 `--unshare-net` 之外的显式策略面，不是审计面。
⇒ **结论：保持现实现，标「已落定（2026-12-05，第十七轮 lane a）」**；将来若要翻转，判据 = 有人证明某枚 APK 的网络行为污染了归因。

## 8. 已知缺口

1. **音频不可用**：`slCreateEngine()` 恒返回 `SL_RESULT_FEATURE_UNSUPPORTED`，`SL_IID_*` 只用于链接。这是 thin shim 的定义，不是 bug。
2. **不是上游形状**：真 provider 应在 `bionic_translation`（或独立的 `libsles_standalone`）里，本 shim 只是「本机最小可行」；
   按「能力缺口默认上游化」，应向 ATL 上游报「缺 `libOpenSLES` provider」的缺口行 —— **外发需批准**，本 lane 未发、也未起草外发文本。
3. **归因里的 1 行噪声**：GSK 的 `vkQueuePresentKHR … VK_SUBOPTIMAL_KHR` 会把 attribution 推到 `vulkan`（§5 表）。修它要改 `attribute()`，
   而 `attribute()` 是 `atl-run.sh`/`atl-sandbox.sh` 之间刻意「抄写保一致」的，改一处就得同步，属跨 lane 决定，本轮只登记。
4. **`ATL_PREFIX` 默认仍是 P0 前缀**（`~/.local/atl-20261204`）：要跑「真墙①」这条线必须显式给 `atl-wrap-20261205`，否则 tunnel 会先撞 `AKeyEvent_getAction`。
   矩阵脚本已把默认改成 wrap 前缀，沙箱脚本保持原默认（不破坏 P2 基线读数）。
5. **`sdl2` 判据仍不稳**（既有登记，`reports/atl-native-wrap-20261205.md` §6）：本轮它是 `gl=0 / lifecycle=4 / 无失败归因`，方向上更好，仍不当回归闸用。

## 9. 回滚（删即净）

```bash
# 1) 取消沙箱挂载（不动任何产物）
bash scripts/atl-sandbox.sh --run <apk> --no-opensles     # 或 OPENSLES_MODE=off
# 2) 彻底清除 shim 与产物
rm -rf out/atl-t107-20261205/{lib,src,provenance,demo_app,gles3jni,sample_sdl2_app,ndk_sample_endless_tunnel,neg-noshim2,ctl-gles-*,evidence,sandbox-matrix-20261205.tsv}
# 3) 脚本回退
git checkout -- scripts/atl-sandbox.sh && rm -f scripts/atl-opensles-shim.sh scripts/atl-sandbox-matrix.sh
```

**没有任何设备侧动作**；两个 ATL 前缀 md5 全程未变（`~/.local/atl-20261204` = `6707f5c8…`、`~/.local/atl-wrap-20261205` = `9023015…`，`libandroid.so.0`）；
shim 从未 install 到系统路径、也从未拷进任何前缀。

## 10. 纪律核对

- 零外发：无 `git send-email`/`push`/`gh`/`glab`/`curl -X POST`（只 GET 了 AOSP 公开源码取常量，属读物不算外发）。
- GUI：全程 `vscreen exec lob-remake`（lane a 独占），**未用 `:0`**；收工 `vscreen stop lob-remake` ⇒ `vscreen residue` 孤儿 0，
  `ps -eo comm | grep -cx android-translation-layer` = 0。
- 每次跑 APK 都套 `timeout -k 20 150`（矩阵内 `timeout -k 20 105`），单条串行。
- 未碰 droidloom/phoc/phosh/OSK/SSOT（`INDEX.md`/`TASKS/**`/`versions/*`/ledger 一字未动）。

---

## ★父代理验收补充（2026-12-05 12:2x CST，L0 独立复核 + 判据修复 + 重跑）

**发现一条判据缺陷并已修**（lane a 自己在 open risks 里登记过，父代理本轮直接修）：
`attribute()` 的 vulkan 计数会把 **GSK/GTK 自己打的良性提示**
`vkQueuePresentKHR(): … (VK_SUBOPTIMAL_KHR)` 当成 Vulkan 失败（`swapchain` 命中），
于是带原生库的 APK 一律先判 `vulkan`、`gl`/`ran_ok` 永远轮不到。实测：修前 4 枚全被判 `vulkan`。

- 修法：`scripts/atl-run.sh` 与 `scripts/atl-sandbox.sh`（两处抄写的 `attribute()`）都对 vulkan 计数先过滤
  `grep -avE 'VK_SUBOPTIMAL_KHR|vkQueuePresentKHR'`，并留同一条注释指向 `PITFALLS` 主题
  「合成器自己打的 VK 提示不是 App 的 Vulkan 能力」。单测：一行 `onWindowFocusChanged - yay!` + 一行 GSK 提示 ⇒
  `5-window ran_ok vulkan=0`（修前 `3-native vulkan`）。
- 两脚本自检仍绿（`atl-sandbox.sh --self-test` PASS=10）。

**修后重跑矩阵（同一命令 `scripts/atl-sandbox-matrix.sh --run --opensles -t 45`，4/4 产出读数）**：

| APK | 修前 | 修后 |
|---|---|---|
| `demo_app` | 5-window ran_ok | **5-window ran_ok** |
| `gles3jni` | 3-native vulkan（误判） | **3-native gl**（GL 呈现墙，与 P1 一致） |
| `sample_sdl2_app` | 3-native vulkan（误判） | **5-window ran_ok**（P1 当时的 `gl` 也是同一条噪声 + 前缀差异造成的） |
| `ndk_sample_endless_tunnel` | 3-native vulkan（误判） | **5-window ran_ok** ⇒ **真墙①在 OpenSLES shim 下已跨过** |

⇒ `TASKS/next/T107.md` 的判据（修好后 `ndk_sample_endless_tunnel` 归因不再是 `native_symbol`、`signal=0`）**已达成**；
剩余工作只剩「把 shim 变成上游/正式件」（OpenSLES 子项目或上游 issue，需 `send-approval`）与音频真实可用性。
`vscreen` 收尾：`vscreen residue` 孤儿 0、`ps -eo comm | grep -cx android-translation-layer` = 0。
