# Mobian CI：按推荐处理的执行状态（2026-12-03 19:2x）

> 依据 = `archive/20261219-reports-old/mobian-ci-failure-20261203.md`（lane 定因）。本文件只记「做了什么 / 卡在哪 / 还差什么」。
> 三条推荐动作里，**主机侧能做的都做完了**；三条外写动作全部卡在同一件事：**本机没有 salsa.debian.org 凭据**。

## 1. 已完成（主机侧，零外写）

| 件 | 状态 | 判据 |
|---|---|---|
| 上游那条红（`mobian-sdm845-6.12`）**不开 MR** 的结论 | ✅ 已定（动的是 tiol 手排队列 + `gbp pq export --renumber` 牵动编号，且只过第 103 关） | `archive/20261219-reports-old/mobian-ci-failure-20261203.md` §4 |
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

---

## 5. 2026-12-03 20:1x 执行结果（凭据到手后）

**凭据**：`gitlab-token list` 显示 keyring 里有 `salsa.debian.org  xuqianhui  pat`；`curl /api/v4/user` = `xuqianhui` id **30840** ⇒ PAT 有效。
⚠ 附带发现：`git-credential-keyring`（19:56 那版）仍查不到它 —— 该条目是 `org.freedesktop.Secret.Generic` schema（`host/server/kind=pat`），helper 只搜 `org.xuqianhui.git.credential`。本次推送改用 `GIT_ASKPASS` 走 `gitlab-token get`，未把 token 写进 URL/命令/仓库。

| 动作 | 结果 | 证据 |
|---|---|---|
| ① 项目变量 `SALSA_CI_DISABLE_BUILD_PACKAGE_I386=1` | ✅ 已建（`env_var`, unprotected） | `GET /projects/120653/variables` |
| ① Retry 三个失败 job（10743703/04/05） | ⚠ 已重跑 → 全部再红，**同一处 504** | 新 job 10766016/17/18，`gbp:error: … HTTP 504` 行 440/410/422 |
| ② 推 `debian/watch` 补丁 | ✅ `48bccc6970e0..064079b8a8f0` 已推 `mobian-sm8750-7.2` | commit `064079b8a8f0`，`git apply --check` rc=0 |
| ② 推送触发新 pipeline | 新 pipeline **1228977**（子 1228978）：`i386` 已不再出现（变量生效，失败 job 3→2），`test-build-any` / `test-build-all` = success，`build` / `build source` = **504 再红** | job 10766036 / 10766037 trace 行 422 / 440 |
| ③ 上游 issue | **未发**（等用户点头） | — |

### 5.1 504 的现测根因（不是「偶发网络」）

- `gbp pull --ignore-branch --pristine-tar --track-missing` → `gbp:info: Fetching from default remote for each branch` → 60 s 后 `RPC failed; HTTP 504`。
- 本机复现：对同一 fork，**定向 fetch**（`git fetch origin mobian-sm8750-7.2`，浅克隆）**5.5 s 成功**；而 **无 refspec 的 `git fetch origin`（= 全部分支）150 s 未完成**（`--dry-run` 亦然）。
- fork 现有 **53 个分支**（多数是整棵内核历史）；`origin` 的 refspec 是 `+refs/heads/*:refs/remotes/origin/*` ⇒ salsa-ci 的默认远端 fetch 要把全部内核分支的增量一起协商，超过 GitLab 侧 60 s 上限 ⇒ 504。
- 这也解释了为什么上游 `Mobian-team/qcom-linux` 的同款 pipeline 能绿：其对象共享、增量小。

### 5.2 三条可选修法（都要改仓库/设置，等用户选）

1. **收窄 fork 的 `remote.origin.fetch`**（治本）：把 CI 配置里的 fetch refspec 限到 `mobian-sm8750-7.2` —— 需改 `mobian-ci.yml@Mobian-team/packaging-tools`（别人的项目）或把本项目 `ci_config_path` 指到自仓文件再 `include` 它。
2. **给 gbp pull 加 `--depth`**（gbp 支持 `--depth=N`，只「加深」浅克隆）：同样要改 CI 命令，无法用项目变量注入。
3. **清理 fork 分支**（最省事但动仓库）：53 个分支里除 `mobian-sm8750-7.2` 外都是上游副本；删掉后默认 fetch 只剩一条。**属破坏性操作，需用户点头**。

结论：**主机侧与凭据侧能做的已做完**；CI 转绿卡在「CI 定义不在本仓 + fork 分支多」这一层，不是我们能靠重试解决的。

---

## 6. 2026-12-03 20:4x 后续实验：分支清理无效，根因不在分支数

| 实验 | 结果 |
|---|---|
| 把 fork 默认分支改到 `mobian-sm8750-7.2`，**删掉其余 52 条分支**（删前逐条核实 tip sha 在上游仓存在，`out/mobian-fork-branches-20261203/ledger.tsv` 52/52 = 200；前置件 `fork-branches-before.json` / `upstream-branches.json`） | ✅ 52/52 删除成功，剩 1 条分支；**504 依旧** |
| 用项目变量注入 `GIT_CONFIG_COUNT/KEY_0=remote.origin.tagOpt/VALUE_0=--no-tags`，再跑 pipeline | ✅ 变量生效（201），**504 依旧** |
| 各次 pipeline | 1228995 / 1229000 均：`test-build-any` / `test-build-all` success，`build` + `build source` 504 |

**实测时间线（关键）**：
- runner 初始 clone（`git depth set to 1`）**38 s（清理前）/ 49 s（清理后）** —— 分支数无关；
- 同一 fork 从本机定向浅 fetch **3 s**（`/tmp/sim`，`git fetch --depth=1 origin mobian-sm8750-7.2`）；
- `gbp pull` 的 fetch 固定在 **60–62 s** 后 504。

⇒ **不是分支多、不是 tag 自动跟随**（两者都排除了），而是 salsa 对该 fork 出 pack 显著慢（CI 侧 38–49 s vs 本机 3 s），`gbp pull` 的**不带深度**的 fetch 于是撞上 GitLab 侧 60 s 上限。上游 `mobian-ci.yml` 的 `linux-rebase` job 之所以绿，是因为它显式用 `git fetch --depth=1` + `git pull --shallow-since`（trace 行 50/53）。

### 6.1 长期收益的修法（按先后）

1. **上游修 CI 定义**（治本、对所有 fork/分支都有效）：`mobian-ci.yml@Mobian-team/packaging-tools` 里 build job 的 `gbp pull --ignore-branch --pristine-tar --track-missing` 改为带深度或浅取，例如
   `git -c remote.origin.tagOpt=--no-tags fetch --depth=1 --no-tags origin` 前置 + `gbp pull --depth=1 ...`（gbp pull 支持 `--depth`，实测 manpage「deepening shallow git clones」）。
2. **本仓兜底**（只影响我们）：把 `ci_config_path` 指到自仓文件，`include` 上游模板后对 build job 覆盖 script（代价 = 与上游 CI 版本脱钩，需跟进）。
3. **分支清理**（已完成，但对本次 504 无效）：唯一价值是让 fork 干净；不要再当作修法。

> **2026-12-03 21:2x 更正**：§6 的「分支多 / 出 pack 慢」判断已被推翻。真正根因 = `gbp pull` 无条件 `git fetch --tags`（源码 L180 + 本机 3.2 s vs 64.8 s 对照），详见 `archive/20261219-reports-old/mobian-ci-gbp-tags-rootcause-20261203.md`。分支清理与 tagOpt 变量均无效（保留作已执行事实）。
