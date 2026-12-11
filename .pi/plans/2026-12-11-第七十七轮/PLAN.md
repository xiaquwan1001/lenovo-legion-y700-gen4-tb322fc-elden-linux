# 第七十七轮 PLAN（2026-12-11 起，追加批次：UX 采样工具 + 三处指针/OSK 面）

> 本批由用户 2026-12-11 一句需求开出（原文要点见 §0）。L0 = 本会话；四条 lane 并行，全部 `custom.ustc-pool/*`。
> 纪律：**零外发**（不投上游、不发邮件）；设备只读（`grim`/`busctl`/`journalctl`），写设备必须 L0 亲自做且带回滚。

## 0 用户需求（逐字要点）

1. **要一个「录屏式」采样工具**：不是录制视频，而是把「我的键鼠操作 → 程序怎么响应 → 页面发生什么变化」按帧存下来，
   方便以后复现/对比。有现成脚本就复用（`scripts/device-ctl.sh` 的 `grab`/`diff`、`scripts/ux-probe.sh`、
   `scripts/osk-face-run.sh`），没有就搭一套。
2. **Bug A（不偶发）**：底部上滑唤出概览/程序搜索页，进程卡片在这里呈现；**上滑一个进程应当清理它**，
   但 `foot` 终端被**鼠标**上滑后卡在「半成品态」——手指成功率高，鼠标约 **7/8** 卡住。
3. **Bug B**：只有**关闭 docked 模式**时，手势下滑才能关掉虚拟键盘；docked 打开就不行。
   而**鼠标**下滑收键盘两种模式下都不行。
4. **能力缺口 C**：OSK 不知道有没有外接键盘 ⇒ 接了外接键盘时整块键盘仍占屏，不会收敛成「只留候选词一行」。

## 1 lane 表

| lane | 类型 | 边界（写权） | 交付 | gate |
|---|---|---|---|---|
| **U** 采样工具 | worker | `scripts/ux-capture.sh`（新建）、`out/ux-capture-r77/`、`reports/ux-capture-harness-r77-20261211.md` | 可复用帧序列采样器 + `--selftest` + 用法；**只读设备** | `scripts/ux-capture.sh --selftest` rc=0；报告存在且含用法示例 |
| **A** 卡片滑清 | worker | `reports/ux-swipe-away-r77-20261211.md`、`patches-userland/phosh-swipe-away-20261211/`（新建）、`out/phosh-swipe-away-r77/` | 源码级定因（file:line）+ 最小补丁草案 + 真机判据（交用户） | 报告含「定因文件:行 ≥3 条」+ 补丁 `git apply --check` rc=0 或明确「不需补丁」 |
| **B** OSK 下滑收起 | worker | `reports/ux-osk-swipe-r77-20261211.md`、`patches-userland/stevia-*/`（**只读**既有目录）、`out/osk-swipe-r77/` | docked on/off 差异的源码定因 + 鼠标路径定因 + 补丁草案 | 报告含两条根因各自的 file:line |
| **C** 外接键盘收敛 | worker | `reports/ux-extkbd-candidate-bar-r77-20261211.md`、`patches-userland/stevia-extkbd-candidate-bar-20261211/` | 「有外接键盘 ⇒ 只留候选栏」的落地设计 + 补丁 + schema 同步方案 | 报告含 schema+件须同批装的判据（PITFALLS #903） |

## 2 依赖与资源

- U 与 A/B/C 无文件交集 ⇒ 可全并行。
- 设备访问：A/B 需要**读**行为证据时走 `scripts/device-lock.sh`（锁串行，等锁不算失败）；C 不需要设备。
- 构建槽：A/B/C 若要编译，走 `slots run elden:<task> --mb 4000 -- …`（规则 17/22/31）。

## 3 验收（本批）

- `bash .pi/plans/2026-12-11-第七十七轮/gate.sh` rc=0（三态；诚实 SKIP）。
- 四条 lane 各留一页报告，结论能指回 `file:line` 或命令读数。
- 本批**不部署**任何件（部署由 L0 在用户在场时做，带 divert/hold/回滚）。

## 4 已知前提（避免各 lane 重踩）

- 设备在役：phosh `0.59.0-1+b1+elden7`（源 `out/phosh-t120-r73/src`）、phoc `acfd3d9e…`（含 T125 指针拖拽补丁，
  源 `~/elden-cache/wt/phoc-pointer-drag-r77`）、stevia `dd0e9ac3…`（含 T125 下滑补丁，源
  `~/elden-cache/wt/stevia-rebase-20261202`，**该树里 T118 未部署补丁已撤掉**）。
- `PITFALLS #903`：worktree 里有未部署补丁时 `ninja` 会把它们编进件 ⇒ 构建前先 `git status` 并核对尺寸/sha。
- 「docked」= `PhoshDockedManager`（`src/docked-manager.c` / `shell.c:1350` 的 `PhoshShell:docked`），不是外接屏本身。
