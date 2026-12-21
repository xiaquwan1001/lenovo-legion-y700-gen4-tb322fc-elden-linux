# patches-userland/atl-upstream-draft-20261215 — ATL 上游化**草案**（r109 lane B，未外发）

> **状态：未外发**。本轮零外发：未 push 分支、未创建 MR/issue、未评论、未发邮件。
> 本目录只是草案包；投递 = 父会话复核后跑各目录 `SEND.sh --yes`（默认 dry-run，不碰远端）。
> 账 = `reports/atl-upstream-draft-20261215.md`；原始日志 = `reports/artifacts/atl-r109-20261215-upstream/`；
> 工作树 = `out/atl-upstream-r109-20261215/`（该目录不入本仓 git）。

## 索引（2 件，均基于上游 `master` 固定基线 `2db81583224fa23503ef38ada9dcc25340a5652a`）

| 目录 | 件 | 落点 | 关联 issue | 该提理由（一行） | 状态 |
|---|---|---|---|---|---|
| `01-libandroid-openxr-null-guards/` | `libandroid: fail cleanly when no OpenXR runtime is present`（`native_window.c` +14 行） | `android_translation_layer` | **`Closes #129`**（本账号 open，0 评论） | 上游 bug：无 OpenXR loader 时 `xr_lazy_call()` 调 NULL 函数指针（`#00 pc 0x0` / `bionic_xrCreateInstance+581`），每个 XR 入口同一洞 | **草案，待投** |
| `02-api-impl-fragment-activity-created/` | `FragmentTransaction: defer onActivityCreated to Activity.onPostCreate`（2 Java 文件 +5/−1） | `android_translation_layer` | 无（查重 0/0） | 上游 bug：`commit()` 现场同步派发 `onActivityCreated` ⇒ androidx `LifecycleRegistry` 过早推进 ⇒ `Restarter` 抛 `IllegalStateException`；上游 `3f05cce` 已删同类 `onStart`/`onResume`，这是最后一格 | **草案，待投** |

**不要同轮投两件**（同仓每轮 ≤1 条，`PITFALLS #847`）。建议顺序：01（有 open issue `#129`，修法已在 issue 里）→ 02。

## 每目录四件套

| 文件 | 用途 |
|---|---|
| `0001-*.patch` | `git format-patch` 正规补丁（含 commit message：正文首段 AI 披露、末行 `Closes #129.`（仅 01）），`git apply --check` rc=0 |
| `MR-DESCRIPTION.md` | `PASTE-BEGIN`…`PASTE-END` = 可粘贴 MR 正文（实测 15 行/1193 字符、13 行/1191 字符）；之后 = 投前核查记录（贡献要求原文摘录 / `state=all` 查重命令与命中数 / AI 披露 / 门读数），**不上 MR** |
| `README.md` | 件说明、基线、为什么该提、门读数指针、投递与退役 |
| `SEND.sh` | 一键投递：默认 dry-run 打印计划 + MR 载荷；`--yes` 才 clone 基线 → `git am` → push fork 分支 → fork 侧 `POST /projects/89936235/merge_requests`（带 `target_project_id=23475119`） |

## 门（全绿，原始日志在 `reports/artifacts/atl-r109-20261215-upstream/`）

| 门 | 结果 |
|---|---|
| 干净基线树 `git apply --check -v`（2/2 补丁） | **rc=0** (`03-git-apply-check.log`) |
| `git am --3way` 两枚连打 | rc=0 (`04-lint-clang-format.log`) |
| 上游 CI 同版本 clang-format（`22.1.0-rc3`，`atl_changes` 工件 zip sha256 `d085e745…`）`-Werror --dry-run`，改后文件 + 全仓 `find src/` | **rc=0** (`04-lint-clang-format.log`) |
| `gcc -fsyntax-only`（01 改后的 `native_window.c`，flags 取自既有 build） | rc=0（唯一 warning 为既有 656 行） (`05-syntax-check-native_window.log`) |
| 01 与 r87 A/B 实测树 diff | 只差 1 注释行 + 1 处多余 cast (`06-diff-vs-r87-tested-tree.log`) |
| 两份 `SEND.sh` `bash -n` + dry-run | rc=0 (`07-send-dryrun.log` / `08-send-dryrun-02.log`) |

## 投递步骤（父会话执行；本 lane 未跑）

```bash
# 0) 先复核：现查在飞 MR/issue 有无维护者新回复（报告 §1 有现查读数）
# 1) dry-run 看计划与 MR 载荷
bash patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SEND.sh
# 2) 真投递（一次只投一件；投完在对应目录写 SENT.md 并回报 T109 台账）
bash patches-userland/atl-upstream-draft-20261215/01-libandroid-openxr-null-guards/SEND.sh --yes
# 3) 另一件隔轮/隔天再投
bash patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/SEND.sh --yes
```

`SEND.sh --yes` 会改的远端只有两处：fork `xiaquwan1001/android_translation_layer` 的新分支、以及 GitLab 上的新 MR。
**不会**改上游 `master`、**不会**发评论/邮件。
