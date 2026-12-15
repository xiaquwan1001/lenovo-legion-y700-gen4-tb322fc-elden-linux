# 02 — `FragmentTransaction`: 把 `onActivityCreated` 交给 `Activity.onPostCreate` 派发

**状态：未外发（草案）**。本轮 lane B 只出草案，**未 push 分支、未建 MR/issue、未评论**。投递 = `bash SEND.sh --yes`（先看 `SEND.sh` dry-run 输出）。

| 项 | 值 |
|---|---|
| 上游落点 | `gitlab.com/android_translation_layer/android_translation_layer`（project `23475119`）→ `master` |
| 固定基线 sha | `2db81583224fa23503ef38ada9dcc25340a5652a`（`master`，2026-12-15 现查仍在此；`git ls-remote`） |
| 源分支名（建议） | `fix/fragment-activity-created`（fork `xiaquwan1001/android_translation_layer`，project `89936235`） |
| commit | `79c13cdb04c57f11d17fe58e4139887afabf9649`（`format-patch` 产出） |
| 关联 issue | 无（`state=all` 查重 `FragmentTransaction`/`onActivityCreated` 各 0/0；上游 README §Contribute 直接背书「失败点 → 改/补桩」的 MR 形态） |
| 件 | `0001-FragmentTransaction-defer-onActivityCreated-to-Activity-onPostCreate.patch`、`MR-DESCRIPTION.md`、`SEND.sh` |
| 本地来源 | `patches-userland/atl-r71-20261209/0001-fragment-lifecycle-dispatch-defer.patch`（r71 **交付补丁**去掉诊断探针后的语义部分）；报告 `reports/atl-pilinara-r71-20261209.md` §1 |

## 改了什么（2 文件，+5 / −1）

- `src/api-impl/android/app/FragmentTransaction.java`：`addFragment()` 删掉 `fragment.onActivityCreated(null);`
- `src/api-impl/android/app/Activity.java`：`onPostCreate()` 里加 `for (Fragment fragment : fragments) fragment.onActivityCreated(savedInstanceState);`

## 为什么「该提」

- **上游 bug**：`androidx.core.app.ComponentActivity.onCreate` 注入的 `ReportFragment` 在 `onCreate` 内 commit+execute 一个事务；
  ATL 在 `FragmentTransaction.addFragment()` 同步调 `onActivityCreated` ⇒ `LifecycleRegistry` 立即被推到 `CREATED` ⇒
  紧接着 `androidx.activity.ComponentActivity.onCreate` 的 `performRestore()` 判 `getCurrentState() != INITIALIZED` 抛
  `IllegalStateException: Restarter must be created only during owner's initialization stage`。
- AOSP 里 activity-created 由宿主 Activity 在 `onCreate` 返回后统一派发（`FragmentManager.dispatchActivityCreated()`）；
  上游已经按同一原则删了 commit 现场的 `onStart`/`onResume`（`3f05cce FragmentTransaction: don't start the Fragment immediately`，
  理由 = 它们本应由 Activity 派发）⇒ **这是同一类问题的最后一格，上游 master 仍在 `FragmentTransaction.java:83` 同步调用**。
- 新落点已验证是宿主派发点：`src/api-impl-jni/app/android_app_Activity.c:199-213` 顺序 = `onCreate` → `dispatchActivityPostCreated` → `onPostCreate`。

## 门读数（原始日志：`reports/artifacts/atl-r109-20261215-upstream/`）

| 门 | 结果 | 日志 |
|---|---|---|
| `git apply --check -v`（干净树 `2db81583`） | **rc=0**（2 文件） | `03-git-apply-check.log` |
| `git am --3way`（与 01 连打） | rc=0 | `04-lint-clang-format.log` |
| CI 同版本 clang-format 22.1.0-rc3 `-Werror --dry-run`（改后 2 个 Java 文件 + 全仓 `find src/`） | **rc=0** | `04-lint-clang-format.log` |
| `SEND.sh` dry-run | rc=0（13 行 / 1191 字符） | `08-send-dryrun-02.log` |

## 与 r71 交付补丁的关系（**不要**直接拿 r71 补丁当 MR 件）

`patches-userland/atl-r71-20261209/0001-*.patch` 含两样只属本地诊断的东西：`ATL_LIFECYCLE_PROBE` 探针（`Activity.probeLifecycle(...)`
与若干埋点）以及已在上游 `3f05cce` 删掉的 `onStart`/`onResume` 删除行（对 master 打会冲突）。
本草案 = 该补丁的**语义部分**（2 文件，无探针），已在 `2db81583` 上重新生成并过 lint。

## 投递（本 lane **未执行**）

```bash
# 1) 先看会做什么（默认 dry-run，不碰任何远端）
bash patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/SEND.sh
# 2) 父会话复核后一键投递（clone 固定基线 → am → push fork 分支 → fork 侧 POST MR）
bash patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/SEND.sh --yes
# 3) 立刻把 iid/URL/时间/CI 读数写进本目录 SENT.md，并回报 T109 台账（TASKS/** 归父会话写）
```

同仓每轮 ≤1 条（`PITFALLS #847`）；01 与 02 **不要同轮投**（两个 MR 分两轮/两天，避免被判 slop）。

## 回退 / 退役

MR 合并后，`patches-userland/atl-r71-20261209/` 的交付补丁可退役（其 `diagnostic/` 子目录与「是否退役」判词归父会话/后续轮）；
若维护者要求保留 `onActivityCreated` 在 commit 现场（例如认为 `executePendingTransactions` 语义应触发），
则改回 fork-local 并把本件转为该 issue 的反例记录。
