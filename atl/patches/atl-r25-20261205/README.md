# libandroid 输入面诊断补丁（2026-12-05，第二十五轮）

> 结论先行：**ATL 的输入链路本来是对的，不需要改 ABI**（详见 `reports/atl-input-r25-20261205.md`）。
> 本目录里的补丁**只是取证用的诊断日志**，不是功能修复；生产前缀 `~/.local/atl-wrap-20261205` 未改。

## 内容

- `libandroid-input-trace-r25.patch` = `out/atl-20261204/src/android_translation_layer` 相对其 git HEAD（`b87f0455`）的完整 diff：
  ① 上一轮（r17）的两枚访问器补丁（`AKeyEvent_getAction` / `AInputEvent_getDeviceId`，已在 `../atl-20261205/`）；
  ② 本轮新加的 `ATL_INPUT_TRACE=1` 诊断：`attachLooper` / `getEvent` / `on_event` / `getType`/`getSource`/`getAction`/`getX`/`getY`/`getPointer*` 全部打 stderr。
  其中 `attachLooper` 与 `getEvent enter` 是无条件打印（用于判「谁在 attach / 用哪个 fd」）。

## 构建与安装（只进一次性前缀）

```
build-slot take <slot>:atl-r25 --jobs 6      # <slot> = 宿主 build-slot 名
ninja -C out/atl-20261204/src/android_translation_layer/build -j6 libandroid.so.0
cp -a ~/.local/atl-wrap-20261205 ~/.local/atl-wrap-r25        # 基线前缀只读
cp out/atl-20261204/src/android_translation_layer/build/libandroid.so.0 \
   ~/.local/atl-wrap-r25/lib/x86_64-linux-gnu/libandroid.so.0
build-slot drop <id>
```

读数：`~/.local/atl-wrap-r25/lib/x86_64-linux-gnu/libandroid.so.0` md5 = `e6a9b3a01f6c3571da6cc77f72f4d96d`；
基线 `~/.local/atl-wrap-20261205/...` md5 = `9023015994ebac5cfa5653ef6f56f5f1`（未变）。

回滚 = `rm -rf ~/.local/atl-wrap-r25`（前缀）；源树若要还原：`git -C out/atl-20261204/src/android_translation_layer checkout -- src/libandroid/input.c`
（注意会连 r17 的两枚补丁一起还原，重装见 `../atl-20261205/`）。
