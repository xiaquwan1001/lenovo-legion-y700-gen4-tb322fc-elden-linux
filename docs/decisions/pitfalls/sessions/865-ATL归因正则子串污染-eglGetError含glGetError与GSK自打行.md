## #865 ATL 归因正则把「别人的成功/别人打的警告」当 App 的 GL 失败：`eglGetError` 含子串 `glGetError`、GSK 自打 `gdk_gl_context_make_current() failed`

- **何时** 2026-12-08 第五十轮 lane A（ATL 能力覆盖面 r49 暴露的噪声面）。夹具 `scripts/atl-run.sh` / `scripts/atl-sandbox.sh` 的 GL 档判定。
- **现象** 两枚 APK 在默认前缀下被误归 `3-native/gl`（本应 `5-window/ran_ok`）：
  - `Moonlight.V+`：日志里是 `EGL::: eglGetError: 12288`（**12288 = EGL_SUCCESS**），而 GL 正则写的是 `glGetError` ——
    `eglGetError` 里**逐字包含** `glGetError` 子串 ⇒ 成功码被数成失败。
  - `sample_sdl2_app`：5 行 `(android-translation-layer:…): Gdk-WARNING **: gdk_gl_context_make_current() failed` 是 **GSK 自己**在宿主合成路径上打的，
    正则里 `gdk_gl_context_make_current\(\) failed` 把「谁打印」一起忽略 ⇒ 宿主合成告警被算成 App 的 GL 失败。
- **判据（可复现）** 同一份 `atl.log` 跑改前/改后两套正则：改前 `gl` 计数 >0 且 `window_hit>0`（被判 `3-native`），
  改后 `gl` 计数 0、`stage=5-window/ran_ok`；对照两枚必须**不动** —— `sample_unity_app` 仍 `vulkan`、`oculus_vr_gl2tri3dOXR` 仍 `native_symbol`（否则就是洗掉了真失败）。
- **处置**
  1. 子串类符号一律写**显式左边界**：`(^|[^A-Za-z_])glGetError`。**不要用 `\bglGetError`** —— `e` 是词字符，`\b` 在 `egl` 的 `g` 前不成立，
     但 `grep -E` 的「无边界子串匹配」照样命中；`\b` 只能挡「右边」，挡不住左边粘着的 `e`。
  2. 「第三方库自己打的告警」按**行首前缀**（`Gdk-WARNING`/`Gtk-WARNING`/`(库名:` ）剥离后再计数，别只按错误正文匹配。
  3. 两份夹具（`atl-run.sh` 与 `atl-sandbox.sh`）必须**同步**改，并在脚本注释里写死口径与年份轮次；自检加 2 NEG（`eglGetError: 12288`、GSK 自打行 ⇒ `gl=0`）+ 1 POS（`eglMakeCurrent failed` ⇒ `gl=1`）。
- **教训** 归因计数器是「判据」，不是日志搜索：**命中一条字符串**与**这行是不是被判对象打印的失败**是两件事。
  与 #838（行内状态行被当失败）、#841（前缀不一致造成假阴性）同族；本条是它的第三种形态 = **子串污染 + 打印者混淆**。
