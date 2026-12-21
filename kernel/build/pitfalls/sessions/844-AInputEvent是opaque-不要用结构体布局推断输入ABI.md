# #844 `AInputEvent` 是 opaque：App 只走访问器，不要用结构体布局推断「输入 ABI 失配」

> 发现：2026-12-05 第二十五轮 lane a（`reports/atl-input-r25-20261205.md` §1）；被推翻的结论来自 r24 lane b 的 §4.3。
> 关联：`reports/atl-audio-r24-20261205.md`（原始观察）、`TASKS/next/T108.md`（已按本条改写）。

## 现象

r24 判「`ndk_sample_endless_tunnel` 收不到输入」的根因是：ATL 的 `struct AInputEvent { double x; double y; int32 action; }`（24 B）
与 App 期望的 `{int32 type; float; float; int32 source; u8 flags; PointerCoords…}`（≥44 B）不一致。
据此立了「扩结构体」的最小修法包（T108）。

## 判据

- `nm -D --undefined-only <APK>/lib/x86_64/libgame.so` 里**没有任何对 `AInputEvent` 结构的直接读**，只有
  `AInputEvent_getType/getSource/getDeviceId`、`AMotionEvent_getAction/getX/getY/getPointerId/getPointerCount`、`AKeyEvent_*`
  ⇒ App 看到的是 opaque 句柄，结构体布局只有 ATL 自己关心。
- 「跳表只认 6..13」也是读错了：`NativeEngine::HandleInput` 的 `movsxd rdx,[table+rcx*4]` 里 `rcx = type`（不是 `type-6`）；
  `sub rdi,6; ja default` 在 x86 语义下是 `type-6 > 0` 走 default，即只允许 `type ≤ 6`。
  表项 0..6 = `UpdateJoy`/`OnPointerDown`/`OnPointerUp`/`OnPointerMove`/`OnKeyDown`/`OnKeyUp`/`OnBackKeyPressed`
  ⇒ `type=1/2/3` **正是** Down/Up/Move。
- App 里那个 ≥44 B 的布局是它自己的 `CookedEvent`，不是 `AInputEvent`。

## 规则

- 判「输入 ABI 不匹配」前，先把 App 的未定义符号列出来：只出现 `AMotionEvent_*`/`AInputEvent_*` ⇒ ABI 是 opaque 的，改结构体无量。
- 反汇编跳表：**索引寄存器**与**边界判断的条件码**要分开读；`sub x,6; ja` 是「`x-6` 无符号 > 0」而不是「`x-6 ≤ 7`」。
- 结构体布局只在「ATL 自己写的 pipe 读写两端」有意义；注入方必须写 `sizeof(struct)`（含 padding）。
