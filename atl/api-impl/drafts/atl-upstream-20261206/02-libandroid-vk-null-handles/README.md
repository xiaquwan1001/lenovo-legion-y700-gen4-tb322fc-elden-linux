# 02 — `libandroid`：`vkCreateAndroidSurfaceKHR` 空句柄校验（ATL MR，备好待发）

产物：`0001-libandroid-refuse-a-Vulkan-surface-without-native-handles.patch`（基于 pin `b87f0455f`，`git apply --check` 绿）、`mr.md`。

**这一件此前在仓库里没有补丁文件**（只存在于 `reports/atl-vulkan-wsi-20261205.md` §1 的片段和
`~/.local/atl-20261205-patched` 前缀里）—— 本轮把它固化成可发件，是最值得回流的一条。

## 三问门

1. **落点为什么是这里**：崩点在 ATL 自己的 `src/libandroid/native_window.c`（`bionic_vkCreateAndroidSurfaceKHR`），
   不是驱动、不是 `bionic_translation`；上游 master（2026-12-06 现查）仍是「直接塞 create-info」，无任何空值校验。
2. **为什么现在提**：**上游 bug**（把 NULL display 交给 ICD，驱动侧 `XGetWindowAttributes(NULL,0)` SIGSEGV），
   且修法 = 6 行、与同函数既有分支同形；不提则每个想在默认档跑 Unity/Maplibre 类 App 的下游都要带这一份。
   **与 `T105.md` §2 决策③「不自研 WSI」不矛盾**：本件不实现 WSI，只做「没有句柄就干净失败」，
   正是决策③里「上游 ATL 自己接 WSI 之前，C 档不应崩在驱动里」的最小前置。
3. **被拒了怎么办**：若维护者要求「默认档也建 X11 子窗」（即把 `ATL_DIRECT_EGL` 的行为默认化），
   改法 = 反向补丁（在 `ANativeWindow_fromSurface` 里建子窗，代价 = 默认档引入 X11 依赖、Wayland-only 环境退化，
   依据 `reports/atl-default-arch-20261205.md` §4 三条）；若被拒「上游自己会修」，转 fork-local，并在 release 说明里留指针。

## 门禁读数（本轮实跑）

| 门 | 命令 | 读数 |
|---|---|---|
| 补丁可应用 | `git apply --check`（干净 pin 树） | OK |
| 内容 = 已实测件 | `diff` 对 `~/.local/atl-20261205-patched/src/src/libandroid/native_window.c` | IDENTICAL |
| 上游 CI lint | `clang-format -Werror --dry-run`（CI 同版本 22.1.0-rc3 + `src/.clang-format`） | CLEAN |
| 查重 | `search=Vulkan` / `search=vkCreateAndroidSurfaceKHR`，`state=all`，issues + MR | `vkCreateAndroidSurfaceKHR` **0/0**；`Vulkan` 命中 issue !2（2024 构建失败，无关）、MR !334（Java 触摸事件传播，提到 Vulkan 但不动此处）、MR !60（SkArea→GskCanvas，无关）⇒ **无撞车** |
| A/B 证据 | `out/atl-t110-20261205/control2` vs `final2`（同命令同 APK） | 未修：`fault addr 0x968` / `XGetWindowAttributes+21`；修后：该崩消失且 `5-window ran_ok` |

## 发送（**本轮不发**）

同 01 的流程；**与 01 分轮**（同仓每轮 ≤1 条）。建议顺序：先 01（缺 API，零风险），后 02（bug 修复，需 reviewer 判「拒绝 vs 建子窗」）。
