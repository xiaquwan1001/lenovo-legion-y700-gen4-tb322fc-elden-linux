`ClipboardManager` only implemented the write side: `setPrimaryClip()` went through `GdkClipboard`, while `getPrimaryClip()`, `getPrimaryClipDescription()`, `hasPrimaryClip()`, `getText()`, `hasText()` returned `null`/`false`, `setText()` was empty, and `ClipData`/`ClipDescription` returned placeholder values (`null`/`0`/`"FIXME"`).

This adds `native_get_clipboard()` using `gdk_clipboard_read_text_async()` with a 2 s timeout, wires the read getters to it, and stores the text item and mime types in `ClipData`/`ClipDescription`.

Tested with a probe app on our prefix (single variable: only `api-impl.jar` and `libtranslation_layer_main.so` differ):
- before: `get_text=<null> has_text=false get_primary=<null> has_primary=false count=-1 desc=<null>`
- after: `get_text=ATL-R109-CLIP-DEPRECATED has_text=true get_primary=ATL-R109-CLIP-PRIMARY has_primary=true count=1 desc=1:text/plain`
- blank negative-control probe: no clipboard read

`clang-format 22.1.0-rc3 -Werror --dry-run` clean on all `src/`.

AI-assisted: the patch was written with AI assistance and reviewed by the author.
