# patches-userland/atl-20261205 — ATL 原生库链的两枚 `libandroid` API 缺口（lane d, 2026-12-05）

上游树 = `out/atl-20261204/src/android_translation_layer`（ATL `b87f0455f`，P0 的 clone，**不在本仓 git 里**），
打补丁的方式：`patch -p1 -d out/atl-20261204/src/android_translation_layer < 000X-*.patch`，
重编：`ninja -C out/atl-20261204/src/android_translation_layer/build -j6`（实测 6 个 step / 0.706 s）。

两枚补丁都只动 `src/libandroid/input.c`，各是一件事，可单独应用（`patch -p1 --dry-run` 对 `b87f0455f` 原始文件全绿）：

| 文件 | 补什么 | 为什么（实测） |
|---|---|---|
| `0001-libandroid-add-AKeyEvent_getAction.patch` | `AKeyEvent_getAction()` 返回 0（`AKEY_EVENT_ACTION_DOWN`） | `ndk_sample_endless_tunnel` 的 `libgame.so` 第一枚 PLT 缺项；不修则 `cannot locate symbol "AKeyEvent_getAction"` → `failed to link libgame.so` |
| `0002-libandroid-add-AInputEvent_getDeviceId.patch` | `AInputEvent_getDeviceId()` 有事件给 0、无事件给 -1 | 修完 0001 后的下一枚 PLT 缺项（同一枚 `.so`，同一解析路径） |

判定依据（`bionic_translation/linker/linker.c`）：`:1824` 先查 `bionic_<sym>`，`:1826` 查已加载 bionic lib，`:1828` 查 `dlsym(RTLD_DEFAULT, <sym>)`，
`:1875` 报 `cannot locate symbol`，`:2929` 报 `failed to link`。所以「ATL 自己的库必须导出这个符号」是硬约束。

性质：**fork-local 补丁**，本轮**未外发**（零外发纪律）。补完之后这条 APK 仍卡在 7 枚 OpenSLES 符号上
（`slCreateEngine` + 6×`SL_IID_*`，我们前缀里没有 `libOpenSLES.so.1`），详见
`reports/atl-native-wrap-20261205.md` §3/§7。
