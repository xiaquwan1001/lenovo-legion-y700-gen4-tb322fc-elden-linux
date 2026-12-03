# Mobian CI：按推荐处理的执行状态（2026-12-03 19:2x）

> 依据 = `reports/mobian-ci-failure-20261203.md`（lane 定因）。本文件只记「做了什么 / 卡在哪 / 还差什么」。
> 三条推荐动作里，**主机侧能做的都做完了**；三条外写动作全部卡在同一件事：**本机没有 salsa.debian.org 凭据**。

## 1. 已完成（主机侧，零外写）

| 件 | 状态 | 判据 |
|---|---|---|
| 上游那条红（`mobian-sdm845-6.12`）**不开 MR** 的结论 | ✅ 已定（动的是 tiol 手排队列 + `gbp pq export --renumber` 牵动编号，且只过第 103 关） | `reports/mobian-ci-failure-20261203.md` §4 |
| 最小修法（Makefile 三行顺序照 `sdm670/0030`） | ✅ 已写进 lane 报告 §4 | 同上 |
| 我方 fork 的 `debian/watch` 修法 | ✅ 出件 `patches-userland/mobian-ci-20261203/0001-debian-watch-v7.x.patch`（`v6.x`→`v7.x`） | 原件来自 salsa API 200；补丁`git apply` 干净（对 `mobian-sm8750-7.2`） |
| 「给维护者一行提示」的文本 | ✅ 见 §3（**未发**） | — |
| base 选择结论 | ✅ 用 `mobian-sdm845-7.3` / `sdm670-7.3` 作模板与 target，**不碰**现役红的 6.12、也不拿 7.2 当最新 | lane 报告 §4 |

## 2. 卡住的三条（都要 salsa 凭据或用户手点）

`secret-tool lookup host salsa.debian.org` = rc=1；`git credential fill` 无返回；`~/.config/pi-auto/tokens.env` 只有 `GITLAB_TOKEN` / `GH_TOKEN` ⇒ 以下三条我没法执行，**没有重试**：

1. **我方 fork CI 重跑 + 变量**（`xuqianhui/qcom-linux`，分支 `mobian-sm8750-7.2`）：
   - 先限定取回（避开 504）：项目 Settings → CI/CD → `GIT_DEPTH`/`GIT_STRATEGY`，或直接点 **Retry** 三个失败 job（`gbp pull` 那一步是传输层 504，重试经常直接过）；
   - 建议加变量 `SALSA_CI_DISABLE_BUILD_PACKAGE_I386: '1'`（arm64-only control 在 amd64 runner 上空跑，值 = 去掉假绿）。
2. **推 `debian/watch` 补丁**到上述分支（仓库件已备）。
3. **给上游维护者一行提示**（§3 文本）——发在哪条线程由 §4 决定。

**给用户两条路**：① 给我一把 salsa PAT（写进 `~/.config/pi-auto/tokens.env` 的 `SALSA_TOKEN=`，0600，我不会打印/落盘）⇒ 上面三条我全做完并报备；② 你自己点（Retry ×3 + 改 watch + 贴 §3 那句）。

## 3. 给上游维护者的一行提示（未发）

> The `mobian-sdm845-6.12` rebase fails at series entry `sdm845/0033-…-fuel-gauge.patch`: its `drivers/power/supply/Makefile` hunk still has `qcom_pmi8998_charger.o` in context, but stable 6.12.118 renamed that target to `qcom_smbx.o` (`2f755c3ea5e5`). Re-ordering to `ug3105` → `CONFIG_BATTERY_QCOM_FG += qcom_fg.o` → `CONFIG_CHARGER_QCOM_SMB2 += qcom_smbx.o` → `mm8013` (as in `sdm670/0030`) resolves it.

## 4. 发在哪里（等 §3 文本批准）

- 首选：上游 `qcom-linux` 的 **MR/MR 线程**（tiol 手排的队列）还是 issue `#61`？—— issue `#61` 是我们自己的 sm8750 提案串，**不该拿它当上游 6.12 的 bug 报**。
- 更合适的是 `Mobian-team/devices/kernels/qcom-linux` 的 **issue 新建一条**（标题形如 `sdm845-6.12: CI rebase fails on 0033 Makefile context after 6.12.118`），或直接在失败的 pipeline/job 下留言（若开启）。
- **这条我要你点头再发**（属外写；`#61` 里我们没有这条的语境）。
