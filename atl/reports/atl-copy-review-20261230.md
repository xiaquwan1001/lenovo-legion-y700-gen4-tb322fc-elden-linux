# ATL 正文回读与提交说明操作指南 · 2026-12-30

**建议停在当前描述，不做一轮批量改历史。** 先确认三处描述署名是否有意删除。提交说明只为满足明确的作者要求或纠正事实而改，不为字数、排版或把各条写成同一种风格而改。先处理 !375；每个 MR 至多推一次，观察结果再决定下一条。

## 1. 只读核查结果

2026-12-30 01:47–01:50 UTC，通过 GitLab 公开 API 匿名读取。项目 `23475119`，来源 fork `89936235`。这是回读时点，不是下次操作的授权或远端锁。

- 11/11 条开放正文与[精简稿](../drafts/upstream/polish-pack-20261230/README.md)中对应的英文块逐字一致（含内部换行，不含代码围栏和围栏前的换行），共 5,023 字符，均保留 `Assisted-by`。标题和非系统评论数与 [12-28 快照](atl-upstream-check-20261228.md)一致。[#129](https://gitlab.com/android_translation_layer/android_translation_layer/-/work_items/129)、[#130](https://gitlab.com/android_translation_layer/android_translation_layer/-/work_items/130)、[#131](https://gitlab.com/android_translation_layer/android_translation_layer/-/work_items/131) 分别为 387、419、488 字符。
- 8/8 个 MR 的 head SHA 与 12-28 相同，当前 head pipeline ID 也相同且均为 `success`。这是旧流水线的结果，不是新一轮测试。8 个 MR 的 `blocking_discussions_resolved=true`，`approved_by` 均为空；**没有阻塞线程不等于维护者已认可**。!379、!383 仍为 Draft。
- 10 枚提交可回读。!374、!375、!376、!379（两枚）、!383 的 6 条线上提交说明与 [12-27 回执](../open-mrs-rework-20261226/SENT-20261227.md)所指原代理稿去首尾空白后相同。本仓对应 6 份 `COMMIT-MESSAGE*.txt` 无 Git 差异。如果另存了本人新稿，仅凭线上记录无法核实；不要改写归档文件来表示已经推送。
- [!373 原文](artifacts/atl-upstream-check-20261228/mr-373.json)、[!379 原文](../api-impl/drafts/atl-dialog-click-closure-20261229/MR-379-DESCRIPTION-20261229.md)、[!383 原文](../api-impl/drafts/atl-dialog-click-closure-20261229/MR-383-DESCRIPTION-20261229.md)各有一行 `Signed-off-by`，现在的 **MR 描述**中没有。精简稿未携带签署行；这次没有删除 Git 提交上的签署。未从项目根 README、CI 配置或维护者原话确认 MR 描述必须署名。请本人核对来源与意愿；若误删且本人确认需要保留，只在相应描述中恢复本人确认的行。不要为此重写提交，不要机械补签。

复核入口：[项目](https://gitlab.com/android_translation_layer/android_translation_layer)的 `GET /api/v4/projects/23475119/issues/:iid`、`merge_requests/:iid` 以及 MR 的 `/commits`、`/approvals`。比较 `description`、`sha`、`draft`、`head_pipeline.{id,sha,status}`、`user_notes_count` 和 `approved_by`；评审要求见下方具体评论。只读核查没有执行推送、修改远端、切换 Draft、回复或处理线程。

## 2. 逐件顺序与停止条件

[!375 维护者原话](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375#note_4521436271)是 “commit messages must be fully human-written”。[!374 原话](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/374#note_4521406221)针对两个桩的提交说明太长。两者都不是要求再改 MR 描述。现有 6 条提交说明已经只有 5–7 行，问题在来源，不在多一行少一行。

| 顺序 / 线上提交 | 描述字符 | 原 head（前 12 位） | 建议动作与最小范围 |
|---|---:|---|---|
| 1 · [!375](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375/commits) | 436 | `ecb8a626c0d0` | 先单独处理。本人从 diff 重新写 1 枚；区分 loader 缺失与符号缺失，不暗示应用本身不再崩溃。保留 `Closes #129` 的意图。 |
| 2 · [!374](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/374/commits) | 365 | `e82ae5459b7c` | 确认 !375 回读和 CI 无异常后再做。两个桩可以只写标题，必要时补一句原因。描述为 `Refs #130`，提交却是 `Closes #130`；先决定合并时是否应自动关单，不因润色悄悄改变语义。 |
| 3 · [!376](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/376/commits) | 433 | `db7bf794e84e` | 1 枚，说明回调为何要延后。若近期确有代码修订，一次更新；否则在合入前单独处理，不为了等机会放任代理稿合入。 |
| 4 · [!383](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/383/commits) | 525 | `faa531968ffe` | 1 枚，说明 Builder 转发即可。合并下一次必要修订，最迟在准备转 Ready 之前处理。无需为此现在转 Ready。 |
| 5 · [!379](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/379/commits) | 679 | `e2301ce3015a` | 等嵌套主循环和超时方向。两枚分别讲回调路由与异步应答，保留顺序，一次推送；最迟在准备转 Ready 之前处理。 |
| 暂不动 · [!368](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/368/commits) | 541 | `a8abcf5d0eda` | 2 枚。确认原文由本人撰写即可，不为统一格式重排。 |
| 暂不动 · [!369](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/369/commits) | 374 | `e1de0b74ae48` | 1 枚。无新增改写要求。 |
| 暂不动 · [!373](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/373/commits) | 376 | `c123b7620e0b` | 1 枚。保留已经评审的历史；描述署名是另一件事。 |

后 3 条的撰写来源不靠字数推断。如果确认也直接使用了代理稿，同样由本人重新撰写。若其中某条即将合入，优先级高于表中排序。**不要新增一枚空提交来“更正说明”**，它不会改变旧提交的信息。

### 本人写到什么程度

1. 先看代码差异，关掉旧稿，从空白写。能从标题看懂的改动不必硬加正文；否则用一两句解释“原行为哪里不对、为何这样改”。不设必须凑满的行数。
2. 不搬测试表、机器路径、构建计数、推送过程或聊天记录。真实依赖、设计取舍、必要的 issue 引用留下。不要把语言润色当作人工原创，也不要删除已有的真实披露或代签。
3. 检查原讨论和自动关闭关系。!375 的[旧回复](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375#note_4581183223)曾询问能否算人工撰写，不能把线程已解决当成许可。如旧回复造成作者来源误解，由本人在原线程据实澄清；其他 MR 不批量发“已改”评论。

## 3. 保守操作示例：仅 !375，只改提交说明

**网页 Edit 只改描述。** Git 提交说明属于提交对象，改一个字符也会换 SHA；同一 MR 页面仍在，但 GitLab 可能记录强推、重跑 CI、重置批准或改变旧 diff 的定位。若有新评审、协作者推送、合并列车、自动合并、保护分支、签名要求或来源不明，先停下协调。已有签名不能原样转移到新提交。

以下供本人执行，不是批处理脚本。只在独立 Bash 终端的临时 **ATL fork 克隆**操作，不在 Y700 文档仓运行。先到 [!375 页面](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375) 看最新讨论、源分支和提交。任何检查失败都停止，切勿跳到推送步骤。

### A. 只读获取，固定旧头

```bash
set -eu
branch=fix/openxr-null-guards
expected=ecb8a626c0d0
work=$(mktemp -d)
printf 'Working directory: %s\n' "$work"
git clone --origin fork --single-branch --branch "$branch" --no-tags \
  https://gitlab.com/xiaquwan1001/android_translation_layer.git "$work/atl"
cd "$work/atl"
git remote -v
old=$(git rev-parse HEAD)
test "$(git rev-parse --short=12 HEAD | cut -c1-12)" = "$expected"
test "$(git rev-parse HEAD^)" = 2db81583224fa23503ef38ada9dcc25340a5652a
test -z "$(git status --porcelain)"
git branch before-reword "$old"
git show --show-signature --format=fuller --stat "$old"
git diff "$old^" "$old"
```

若页面已不是表中版本，不要直接更新 `expected` 继续跑。先比较变化。核对原作者、提交者和本地 Git 身份，确认改的是自己的提交。只为只读核查可在此结束。

### B. 本地重写和验收，不推送

```bash
git commit --amend --only
test -z "$(git status --porcelain)"
test "$(git rev-parse HEAD)" != "$old"
test "$(git show -s --format=%P HEAD)" = "$(git show -s --format=%P "$old")"
test "$(git rev-parse HEAD^{tree})" = "$(git rev-parse "$old^{tree}")"
test "$(git show -s --format='%an <%ae> %at' HEAD)" = "$(git show -s --format='%an <%ae> %at' "$old")"
git diff --exit-code "$old" HEAD
git range-diff "$old^..$old" "$old^..HEAD"
git log -1 --format=fuller
```

打开编辑器后用本人新稿替换，不加自动签署选项。`git diff` 应为空；`range-diff` 应只有提交说明变化，没有文件差异。父提交、作者、作者时间和代码树一致；提交者时间、提交 SHA 改变属正常。**可以一直停在这里**，临时克隆中 `before-reword` 保留原头，上游没有任何更新。若还需代码调整，另做代码评审和测试，不能再称为“只改说明”。

### C. 可选：本人确认后，同一个 MR 只更新一次

投前重新查看页面和[上游规范](../../upstream/etiquette/SKILL.md)，确认无新讨论、批准或自动合并，核对推送目标确为自己有权写入的 fork，并通过相应门禁和二次确认。只允许对上面同一临时克隆、同一终端、同一分支做这一条；若凭据或权限不具备就停止。不要用 `--force`、`--no-verify`、跳过 CI 或换一个 MR。

```bash
test "$(git branch --show-current)" = "$branch"
test "$(git rev-parse before-reword)" = "$old"
test "$(git rev-parse HEAD^{tree})" = "$(git rev-parse "$old^{tree}")"
test -z "$(git status --porcelain)"
git remote get-url --push fork
test "$(git ls-remote --exit-code fork "refs/heads/$branch" | cut -f1)" = "$old"
git push --force-with-lease="refs/heads/$branch:$old" fork "HEAD:refs/heads/$branch"
test "$(git ls-remote --exit-code fork "refs/heads/$branch" | cut -f1)" = "$(git rev-parse HEAD)"
```

这里的租约明确绑定先前核对过的完整旧 SHA。远端变化、租约拒绝或网络结果不明时，先回读，不能刷新租约重试或自动回推旧提交。推后看 [Commits](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375/commits)、[Changes](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375/diffs)、[Pipelines](https://gitlab.com/android_translation_layer/android_translation_layer/-/merge_requests/375/pipelines) 和原讨论，确认新 SHA、说明、文件差异、评审状态与 CI。没有对应新 SHA 的成功结果，就不能说新版本 CI 通过。

### D. 两枚提交的 !379 不照抄单提交步骤

等方向确定后再用它自己的分支与最新基线。仅改两枚说明时，在独立克隆保存原头后用 `git rebase -i HEAD~2`，将两行 `pick` 改成 `reword`，不换顺序、不 squash、不换基线。逐一核对新旧 `HEAD~2` 基线、第一枚和第二枚各自的 tree、作者和消息；用 `git range-diff` 对照完整两枚。只看最终 tree 不足以证明中间提交没改。两枚都验收后才考虑一次推送，不要分别推两次。
