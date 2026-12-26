# patches-userland/atl-upstream-20261214-queueinput-offset-size — ATL 上游化备料（2026-12-14）

**SEND-STATUS: SENT 2026-12-14**（见同目录 `SENT.md` / `SEND-STATUS`）：MR **!373** open，分支 `fix/queueinput-offset-size`（commit `53bfa02c`，已 rebase 到上游 `master` `2db81583`），CI pipeline `3196584350` success。

上游落点 = `gitlab.com/android_translation_layer/android_translation_layer`，基线 pin
`b87f0455fda749b8138eba52dee45e0105861656`。分支名建议 `fix/queueinput-offset-size`。

## 件

| 文件 | 内容 |
|---|---|
| `0001-media-mediacodec-honour-queueinputbuffer-offset-and-size.patch` | `git format-patch` 格式的单个提交；只动 `src/api-impl/android/media/MediaCodec.java`（JNI 签名不变） |
| `MR-DESCRIPTION.md` | MR 描述草稿（复现 3 行 + 三档读数表 + 分支名建议） |
| `SEND-STATUS` | `SENT`（MR !373） |

## 缺陷（三行）

1. `queueInputBuffer(index, offset, size, …)` 的 `offset` / `size` 在 Java 侧既没存也没往下传。
2. native 侧按 NIO 窗口取流：`get_nio_buffer()` 从 `position` 起、`get_nio_buffer_size()` 返回 `limit - position`（`src/api-impl-jni/util.c`）。
3. 于是 AOSP 惯用写法（`put()` 后不 `flip()`）⇒ `position == size` ⇒ libav 收到码流之后的零填充 ⇒
   `No start code is found` / `Error splitting the input into NAL units` / `-1094995529 = AVERROR_INVALIDDATA`，永不出帧。

## 门禁（本轮实跑）

| 门 | 做法 | 结果 |
|---|---|---|
| 干净可应用 | 对 pin 树 `out/atl-20261204/src/android_translation_layer`（HEAD = b87f0455）`git apply --check` | OK |
| 能编 | `out/atl-r96/src/android_translation_layer` 打补丁后 `ninja -C build`（`slots run --jobs 6`） | 114/114 |
| 装得进前缀 | `DESTDIR=/tmp/atl-offset-install ninja -C build install` | 产物 `api-impl.jar` 取出；同命令末尾 `patchelf` 改 rpath 报 "New rpath must not be longer than the old one"（**既有问题、与本补丁无关**：Java 改动不需要重装 native 库，故只取 jar） |
| 能红能绿 | 同一枚 APK（sha256 `554af5a3…8c26`，`aosp` 臂 = 不 flip）跑未修 / 已修前缀 | 未修 FAIL（67 色 + AVERROR_INVALIDDATA）/ 已修 PASS（3030 色） |

读数与证据目录 = `out/atl-offset-size-20261214/`，报告 = `reports/atl-upstream-queueinput-offset-size-20261214.md`。

## 注意

- 本目录名匹配 `scripts/atl-p0-build.sh` 的 `patches-userland/atl-*/*.patch` 通配 ⇒ **后续 P0 重建会自动带上这条补丁**
  （幂等判据按「首行新增内容已在目标文件」跳过重复打补丁）。不想带就把它挪进子目录（形如 `atl-upstream-20261206/01-…/`）。
- 上游没有任何 `Signed-off-by` 惯例（见 `../atl-upstream-20261206/README.md`），本提交照此不带 SOB；**AI 辅助披露写在 commit message 正文开头**（本仓硬线「开头披露」，不用 trailer 形态）。
- 只动 Java ⇒ 上游 CI 的 `clang-format -Werror --dry-run` 门不涉及本补丁。
