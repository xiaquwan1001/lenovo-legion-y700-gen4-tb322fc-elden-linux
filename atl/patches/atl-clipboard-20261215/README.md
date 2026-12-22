# atl-clipboard-20261215 — ATL 剪贴板读路径（第 109 轮 lane A）

> 补丁对象：`android_translation_layer` pin `b87f0455fda749b8138eba52dee45e0105861656`（2026-11-24）。
> **未外发**（本轮零外发）；本地已应用版本落在 `out/atl-clipboard-20261215/src/android_translation_layer`（基线树副本）。

## 内容

| 文件 | 内容 |
|---|---|
| `0001-clipboard-read-path.patch` | 5 文件（3 Java + 1 JNI C + 生成的 JNI 头），`git apply --check` 对 pin 树 rc=0（见报告 §2） |
| `probe/AndroidManifest.xml`、`probe/java/com/example/atlclipprobe/ClipProbeActivity.java` | 判据探针（`ProbeData.DO_CLIP` 两个变体：probe / blank） |

## 补了什么（一处缺口 = 矩阵行 7 的剪贴板读半边）

ATL 原本只有写半边：`ClipboardManager.setPrimaryClip(ClipData)` → JNI `native_set_clipboard` → `GdkClipboard::set_text`。
读半边全是桩：`getPrimaryClip()/getText()` 恒 `null`、`hasPrimaryClip()/hasText()` 恒 `false`、`setText(CharSequence)` 空函数、
`ClipData.getItemAt()/getItemCount()` 恒 `null`/`0`、`ClipDescription.getMimeTypeCount()/getMimeType()` 恒 `0`/`"FIXME"`。

1. `ClipboardManager.java`：`native_get_clipboard()` 新增；`getPrimaryClip()` → `ClipData.newPlainText(null, text)`；
   `getPrimaryClipDescription()` → 1 项 `text/plain`；`hasPrimaryClip()`/`hasText()` → 非 null 即真；`getText()` → 文本；
   `setText(CharSequence)` → 转 `native_set_clipboard`（弃用 API 从空函数变真写）。
2. `ClipData.java`：`Item` 存 `CharSequence text` 并给 `getText()`；`ClipData` 存 `item`，`getItemAt(0)`/`getItemCount()`
   （0 或 1）不再是 `null`/`0`；`newPlainText` 建带 `text/plain` 描述的项。
3. `ClipDescription.java`：`mimeTypes` 字段落地，`getMimeTypeCount()`/`getMimeType(i)` 按构造实参返回。
4. `android_content_ClipboardManager.c`：新增 `Java_android_content_ClipboardManager_native_1get_1clipboard` ——
   `gdk_clipboard_read_text_async` + 嵌套 `GMainLoop`（2 s 超时 + `GCancellable` 收尾；ctx 堆分配，
   超时后交给异步回调自行释放）；`native_set_clipboard(NULL)` 守卫（清空为 ""）。
5. `generated_headers/android_content_ClipboardManager.h`：`javac -h` 生成的同一函数声明（构建自动重生成）。

## 形态 / 上游判词

- 这是「上游缺半边 API」类缺口（不是产品/平台特例），逻辑是通用的 GdkClipboard 读写映射；**适合上游**（另轮按 T109 走）。
- 未改 JNI 签名兼容面：只**新增**一个 `native_get_clipboard`，旧调用方不受影响。
- 未改 `scripts/atl-sandbox.sh`、未改其它前缀/系统件。

## 回退

删 `out/atl-clipboard-20261215/`（含副本树与已修前缀）、`scripts/atl-clipboard.sh`、本目录即净；
基线与历史前缀（`out/atl-offset-size-20261214/prefix`、`out/atl-r96/prefix`）全程只读未改。

## 重放

```bash
cd "$(git rev-parse --show-toplevel)"   # 在 armlinux-atl 仓根执行
bash scripts/atl-clipboard.sh --build-prefix -o $PWD/out/atl-clipboard-20261215   # 树副本 + 打补丁 + meson/ninja + 只装两个产物
bash scripts/atl-clipboard.sh --build -o $PWD/out/atl-clipboard-20261215          # 两枚探针 APK
bash scripts/atl-clipboard.sh --run -t 40 -o $PWD/out/atl-clipboard-20261215      # 三臂（baseline / fixed / blank）
bash scripts/atl-clipboard.sh --self-test                                         # 31/31 含 NEG
```
