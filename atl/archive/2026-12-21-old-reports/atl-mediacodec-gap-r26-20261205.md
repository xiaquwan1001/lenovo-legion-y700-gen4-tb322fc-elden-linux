# ATL MediaCodec 面缺口取证（只读，2026-12-05 第二十六轮 lane c）—— T105 能力面 #8 首次盘点

> 性质：**只读取证**。前缀 `~/.local/atl-wrap-20261205`（现役默认档）与基线 `~/.local/atl-20261204` 零改动（md5 前后对照见
> `out/atl-r26-20261205/baseline-md5.{before,after}.tsv`）；零设备动作、零外发、未 commit。
> 产物：`out/atl-r26-20261205/mediacodec-symbols.tsv`（32 行，present/missing 两态都有）+ 原件 `symbols-raw/`。

## §0 一句话判决

**「整块未构造」**：前缀 `libandroid.so` 把 23 枚 `AMediaCodec_*` + 14 枚 `AMediaFormat_*` + 1 枚 `AMediaExtractor_new`
**全导出**，但逐一核到机器码层——**全部是恒返回桩**（`mov $0x0,%eax; ret` 或 `return -1`，无一有实现体，
源 = `src/libandroid/media.c`，前缀 binary 0xd6c2/0xd580/0xd9b4 三处 objdump 实证）；
另有 NDK API 面的 9+ 枚符号**连导出都没有**（getName/configureSimple/getInputImage/getOutputImage、
AMediaExtractor 的 delete/readSampleData/selectTrack/setDataSourceFd 等 ~19 枚里只导出 new 1 枚）。
不是「部分缺」：不存在任何一条能产出真帧的路径。

## §1 证据（全部可复现）

| 面 | 前缀导出 | 实现状态 | 证据 |
|---|---|---|---|
| AMediaCodec_* | 23 枚 | **全桩**（创建返回 NULL、configure/start/queue 返回 -1） | `symbols-raw/libandroid.exported.txt` + `stub-disasm.AMediaCodec_createDecoderByType.txt`（`mov $0x0,%eax; ret`）+ media.c:216-330 |
| AMediaFormat_* | 14 枚 | **全桩**（`AMediaFormat_new` 返回 NULL ⇒ 连格式对象都造不出来） | `stub-disasm.AMediaFormat_new.txt` + media.c:66 |
| AMediaExtractor_* | 仅 `new` 1 枚 | **桩**（返回 NULL）且其余 ~19 枚（delete/readSampleData/selectTrack/setDataSourceFd…）未导出 | `stub-disasm.AMediaExtractor_new.txt` + media.c:580 |
| ANativeWindow_* | 12 枚 | **真实现**（`fromSurface` 481 条指令；SDL2 要的 5 枚全满足） | native_window.c:169/188/253；`demand.sample_sdl2_app.libSDL2.txt` |
| AAsset*/AAssetManager_* | 16 枚 | **真实现**（asset_manager.c） | `demand.ndk_sample_endless_tunnel.libgame.txt`（间接持有 manager） |
| AConfiguration_*（19 枚） | 全导出 | **真实现** | libgame.so 未定义符号 19 枚全部满足（tunnel `5-window ran_ok` 为行为侧佐证） |

**需求侧（3 样本 `nm -D --undefined-only` + `readelf -d`，原件 `symbols-raw/demand.*.txt`）**：
`libgame.so`（tunnel）/`libgles3jni.so`/`libSDL2.so`+`libmain.so` 的未定义符号里 **AMedia*/AMediaExtractor*/AMediaFormat* = 0 枚**
⇒ 现役基准样本对 MediaCodec 面**零需求**，该缺口目前不阻塞任何 `ran_ok` 读数（与 r22 能力矩阵行 8「未接」一致）。
SDL2 的媒体面需求只有 5 枚 `ANativeWindow_*`（已真实现）+ ALooper/ASensor（looper.c/sensor.c 在，另面）。

## §2 TSV 读数

`mediacodec-symbols.tsv`：**32 行** = present **23**（其中 **stub 14** / 真实现 **9**）+ missing 9；两态都有（门 C2 对照成立）。
> 2026-12-05 父代理复核更正：初稿写「31 行 / present 22 / 真实现 8」，与磁盘计数不符（`awk -F'\t' 'NR>1{print $2}' out/atl-r26-20261205/mediacodec-symbols.tsv | sort | uniq -c` ⇒ 9 missing / 23 present；其中桩 14 / 真实现 9）。数字以本节为准。
`needed_by` 列写明每枚符号的样本引用关系；notes 列对 stub 行给出机器码证据指针。

## §3 补法与成本（沿 `patches-userland/atl-20261205/` thin shim 先例，三档）

| 档 | 内容 | 成本 | 产出 |
|---|---|---|---|
| 诊断级 | 桩升级为「真对象图 + 显式 `AMEDIA_ERROR_UNSUPPORTED` + 一行诊断」（沿 r22 pthread 守卫先例） | 小（1 文件 +~40 行，整链重编 wrap 副本前缀） | 可测性：App 调用落点可归因，不再静默吞 |
| 解码可见级（r22 矩阵行 8 的既定口径：**只做解码可见性，不做硬解**） | 薄 shim 把 `AMediaCodec_dequeueInput/OutputBuffer` 桥到宿主 **libavcodec 62**（本机已有）+ `AMediaExtractor` 桥 libavformat，输出帧走既有 `ANativeWindow` 真实现上屏 | **大**（格式协商/codec 映射/缓冲区生命周期，且需一个带媒体播放的样本 APK 当夹具——现役 3 样本零需求 ⇒ 还要新物料） | 矩阵行 8 由 ⬜ 转 🟡 |
| 不做 | 硬解（GPU codec）/`AMediaCodec_getInputImage` 图像输入面 | — | 维持 missing |

结论：**本轮不投**。零样本需求 + 大件成本，收益排位仍在音频（已收口 audible）之后；夹具物料是先决条件。

## §4 边界

未改任何脚本/前缀/源码（本任务全部只读 + 两个新报告 + TSV）；`pw-record`/`parec`/vscreen 未涉及；
基线前缀 md5 前后一致（C5）。参考面：`reports/atl-capability-r22-20261205.md` §1 行 8、`reports/atl-audio-matrix-r26-20261205.md`（同轮 lane c）。
