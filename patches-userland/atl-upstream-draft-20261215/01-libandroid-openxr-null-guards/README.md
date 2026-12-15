# 01 — `libandroid`: 无 OpenXR runtime 时干净失败（`xr_lazy_call` 空函数指针）

**状态：未外发（草案）**。本轮 lane B 只出草案，**未 push 分支、未建 MR/issue、未评论**。投递 = `bash SEND.sh --yes`（先看 `SEND.sh` dry-run 输出）。

| 项 | 值 |
|---|---|
| 上游落点 | `gitlab.com/android_translation_layer/android_translation_layer`（project `23475119`）→ `master` |
| 固定基线 sha | `2db81583224fa23503ef38ada9dcc25340a5652a`（`master`，2026-12-15 现查仍在此；`git ls-remote`） |
| 源分支名（建议） | `fix/openxr-null-guards`（fork `xiaquwan1001/android_translation_layer`，project `89936235`） |
| commit | `610c527a9934bcaad0a6b37e923598a2345f90e6`（`format-patch` 产出；author/date 固定 ⇒ `git am` 可复现同主题） |
| 关联 issue | `#129`（opened，本账号 2026-12-13 开，0 评论 = 本 MR 的 `Closes` 目标） |
| 件 | `0001-libandroid-fail-cleanly-when-no-openxr-runtime-is-present.patch`、`MR-DESCRIPTION.md`、`SEND.sh` |
| 本地来源 | `patches-userland/atl-openxr-failfast-20261212/0001-*.patch`（r87，pin `b87f0455f` 上做的 A/B）；报告 `reports/atl-openxr-failfast-r87-20261212.md` |

## 改了什么（只动 `src/libandroid/native_window.c`，+14 行）

1. `xr_lazy_call()`：`dlopen("libopenxr_loader.so.1")` 失败 ⇒ 打一行原因 + `return XR_ERROR_RUNTIME_UNAVAILABLE`；
   `dlsym()` 失败 ⇒ 打一行原因 + `return XR_ERROR_FUNCTION_UNSUPPORTED`。成功路径一字未动（`return func(__builtin_va_arg_pack())` 原样）。
2. `bionic_xrGetInstanceProperties()`：`xr_lazy_call` 非 `XR_SUCCESS` 时提前返回，不再对未初始化的
   `instanceProperties->runtimeName` 做 `strncat`。

## 为什么「该提」

- **上游 bug**：无 OpenXR runtime 的普通桌面机，任何碰 OpenXR 的 App 都在 `libandroid.so` 里 `call *%rcx`（`%rcx` = NULL）
  跳地址 0（`#00 pc 0x0` / `#01 bionic_xrCreateInstance+581`）。同一 wrapper 被 `xrCreateInstance` / `xrCreateSession` /
  `xrGetInstanceProperties` / `xrCreateReferenceSpace` / `xrGetInstanceProcAddr` 共用 ⇒ 每个入口同一洞。
- `#129`（本账号 issue）已把机制、错误码（`-51` / `-7`，头文件宏）与修法范围写清；**上游 master 仍是未打补丁状态**
  （`out/atl-upstream-r109-20261215/clean/src/libandroid/native_window.c:501-508`）。
- 不是本地夹具、不是产品特例：改的是 OpenXR 规范的错误码返回。

## 门读数（原始日志：`reports/artifacts/atl-r109-20261215-upstream/`）

| 门 | 结果 | 日志 |
|---|---|---|
| `git apply --check -v`（干净树 `2db81583`） | **rc=0** | `03-git-apply-check.log` |
| `git am --3way` | rc=0 | `04-lint-clang-format.log` |
| CI 同版本 clang-format 22.1.0-rc3 `-Werror --dry-run`（改后文件 + 全仓 `find src/`） | **rc=0** | `04-lint-clang-format.log` |
| `gcc -fsyntax-only`（flags 取自既有 build `compile_commands.json`） | **rc=0**（唯一 warning 是既有 656 行 `-Wdiscarded-qualifiers`） | `05-syntax-check-native_window.log` |
| 与 A/B 实测树（`out/atl-gap-r87`）逐行 diff | 只差 1 行注释 + 1 处多余 `(xr_func)` cast | `06-diff-vs-r87-tested-tree.log` |
| `SEND.sh` dry-run | rc=0（15 行 / 1193 字符） | `07-send-dryrun.log` |

## 投递（本 lane **未执行**）

```bash
# 1) 先看会做什么（默认 dry-run，不碰任何远端）
bash patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SEND.sh
# 2) 父会话复核后一键投递（clone 固定基线 → am → push fork 分支 → fork 侧 POST MR）
bash patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SEND.sh --yes
# 3) 立刻把 iid/URL/时间/CI 读数写进本目录 SENT.md，并回报 T109 台账（TASKS/** 归父会话写）
```

同仓每轮 ≤1 条（`PITFALLS #847`）：`!368/!369/!373/!374` 都在飞；投前再看一遍 `!373`/`!374` 有没有维护者新回复。

## 回退 / 退役

MR 合并后，本地 `patches-userland/atl-openxr-failfast-20261212/` 与 r87 报告里的本地件可退役（前缀重建即覆盖）；
若被维护者要求改写（如错误码口径或日志文案），按 T109 纪律先回帖再改分支。
