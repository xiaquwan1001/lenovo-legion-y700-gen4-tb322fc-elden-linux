# ATL 上游化：`queueInputBuffer` 忽略 `(offset, size)`（2026-12-14）

件 = `patches-userland/atl-upstream-20261214-queueinput-offset-size/`（补丁 + MR 草稿 + `SEND-STATUS`），
读数 = `out/atl-offset-size-20261214/`。基线 pin `b87f0455f`。**未投**（未 push / 未开 MR / 未发邮件）。

## 1. 定因（三行，源码行号以 pin bc 为准）

1. `src/api-impl/android/media/MediaCodec.java:169-178` — `queueInputBuffer(index, offset, size, …)` 收了两个实参后
   **既没存也没传**：只是把 `index` 塞进 `queuedInputBuffers`，native 调用只带 `(buffer, presentationTimeUs)`。
2. `src/api-impl-jni/util.c:116-156` — native 侧按 Java NIO 窗口取流：`get_nio_buffer()` 返回 `base + position`，
   `get_nio_buffer_size()` 返回 `limit - position`（间接 buffer 还加 `arrayOffset`）。
3. `src/api-impl-jni/media/android_media_MediaCodec.c:303-304` — `pkt->size = get_nio_buffer_size(…)`、
   `pkt->data = get_nio_buffer(…)`。⇒ AOSP 惯用写法（`put()` 后不 `flip()`，`position == size`）让 libav 收到码流之后的零填充，
   `No start code is found` / `Error splitting the input into NAL units` / `-1094995529 = AVERROR_INVALIDDATA`，永不出帧。

## 2. 补丁要点

- 只改 Java 一处（`MediaCodec.queueInputBuffer`）：把 `(offset, size)` 映射成 native 实际吃的 NIO 窗口
  —— `limit(capacity)` → `position(offset)` → `limit(offset + size)`，即 Android 契约 `data[offset .. offset+size)`。
- `tryProcessInputBuffer()` 归还 index 时 `inputBuffers[index].clear()`：`dequeueInputBuffer()` 再次发出来的 buffer
  是干净态（position 0 / limit capacity），与 Android 一致。第 2 点保障「不写死一次成功后 limit 变小」的回归面。
- **JNI 签名不变**（`native_queueInputBuffer(long, ByteBuffer, long)`），所以不存在外部调用方兼容问题；
  native 侧 `util.c` / `android_media_MediaCodec.c` 一行未动，也没有新增 ABI 面。
- 形态：`git format-patch` 单提交，commit message 按本仓 `scripts/msg-style-check.py` 门（**GREEN**：正文 12 行 / 最长 71 列 / 3 段）
  只描述「忽略 offset/size ⇒ 零填充 ⇒ AVERROR_INVALIDDATA」，无产品/平台名；**AI 辅助披露在正文开头**（项目硬线），
  不带 SOB（上游仓无 DCO 痕迹，见 `atl-upstream-20261206/README.md`）。
  > 首版 message 超门（24 行 / 83 列 / 8 段）且披露只在 MR 描述文末 —— 独立复核判 P1，已重写并重新 `git am` 验证。

## 3. 两档读数（同一枚 APK，能红能绿）

探针臂 `aosp` = `probes/atl-mediacodec/` 新增变体（`ProbeData.DECODE=true, FLIP=false`），即**不 flip 的 AOSP 惯用写法**；
判据复用 `scripts/atl-func-mediacodec.sh --arms aosp`（同一套 `verdict_of` + 抓窗口像素），APK sha256 两档相同。

| 档 | ATL 前缀 | verdict | 关键读数 | 证据目录 |
|---|---|---|---|---|
| 阴性对照（**未修**） | `out/atl-r96/prefix`（原封） | **FAIL / probe-fail** | 无帧；`No start code is found` + `-1094995529`；窗口 **67** 色（空白） | `run-aosp-fail-20261214T135450Z/` |
| 正向（**已修**） | `out/atl-offset-size-20261214/prefix` | **PASS / decode-ok** | `first_frame_ms=6 size=8`、`rendered frame#1`、窗口 **3030** 色 | `run-aosp/` |
| 兼容（已修 + 旧 `flip()` 写法） | 同上 | **PASS / decode-ok** | `first_frame_ms=5 size=8`、窗口 **3030** 色 ⇒ 旧的规避写法不破 | `compat-decode/run-decode/` |

`first_frame_ms` 口径 = 单帧解码/出队耗时上界（t0 在 `codec.start()` 之后取），**不是首帧时延**；判别力在 colors
（67 空白 vs 3030 真画面）+ 阴性对照档。APK sha256 = `554af5a360da01ecc3f06867197337bee472b91fb4a192064b32129a1a6a8c26`。

**单变量证明**：`diff -rq --no-dereference out/atl-r96/prefix out/atl-offset-size-20261214/prefix` 只有一处不同 ——
（必须带 `--no-dereference`：两棵树里同目标**悬空**的符号链接（如 `python -> python3` 目标不存在）会让不带该参数时
额外吐 21 行 `没有那个文件或目录`，那是噪声不是内容差异 —— 复核方逐个 `readlink` + `ls -L` 核过）
`…/java/dex/android_translation_layer/api-impl.jar`（`f007f359…0bbc38` → `bab592a2…de75f8`；
未修件留档 `prefix-api-impl.jar.unpatched`）。native 库、`bin/`、`framework-res.apk` 逐字节相同。

## 4. 复跑（3 行）

```
PATH=$HOME/bin:$PATH bash scripts/atl-func-mediacodec.sh --build --arms aosp -o $PWD/out/atl-offset-size-20261214
PATH=$HOME/bin:$PATH ATL_HOST_DISPLAY=:1024 bash scripts/atl-func-mediacodec.sh --run --arms aosp \
  -o $PWD/out/atl-offset-size-20261214 --atl-prefix $PWD/out/atl-offset-size-20261214/prefix
bash scripts/atl-func-mediacodec.sh --self-test   # 13/13 PASS（加了 --arms 后判据逻辑未变）
```

构建：`slots run y700-elden:T109-queueinput-offset --jobs 6 -- ninja -C <atl 树>/build`（114/114），
安装走 `DESTDIR=/tmp/atl-offset-install ninja -C build install` 后只取 `api-impl.jar`（见下「未做」第 2 条）。

## 5. 未做 / 已投

- **未做**：`ninja install` 的 `patchelf` 步在本机构建树上报 `New rpath must not be longer than the old one`（既有问题，
  与本补丁无关；Java 改动不需要重装 native 库，故只从 DESTDIR 取 `api-impl.jar` 并核 sha）。
- **已投**：MR **!373**（2026-12-14，`https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/373`）—— 分支 `fix/queueinput-offset-size`（commit `53bfa02c`，**已 rebase 到上游当前 master `2db81583`**）、CI pipeline `3196584350` = success、`has_conflicts=false`、`changes_count=1`；`SEND-STATUS: SENT`、凭证 = 描述见 `MR-DESCRIPTION.md`，
  投递口径 = `.pi/AGENT-OPS.md` §7（默认允许、发完报备）；记录 = 同目录 `SENT.md`。

## 6. 顺带改动（父会话整合时注意）

1. `probes/atl-mediacodec/java/.../MediaCodecProbeActivity.java`：`input.flip()` 改成 `if (ProbeData.FLIP) input.flip();`
   —— `decode` 臂（FLIP=true）行为与已封账的 `reports/atl-func-20261214.md` 读数等价，只有 `aosp` 臂不 flip。
2. `scripts/atl-func-mediacodec.sh`：新增 `--arms "<列表>"`（默认 `decode no-decode`，行为不变）+ 第三种变体 `aosp`；
   `summary.tsv` 保留原四行键名、额外追加 `arms` / `arm_<名>` / `arm_<名>_apk_sha256`。`--self-test` 仍 13/13 PASS。
3. `patches-userland/atl-upstream-20261214-queueinput-offset-size/` 的目录名匹配 `atl-p0-build.sh` 的
   `patches-userland/atl-*/*.patch` 通配 ⇒ 后续 P0 重建会**自动带上**这条补丁（幂等跳过已打过的树）。
4. `out/atl-r96/src/android_translation_layer` 构建树已打上该补丁并编过（`git diff --stat` 比 pin 多 `MediaCodec.java`
   的 14 行）；`out/atl-r96/prefix` **未改动**。
