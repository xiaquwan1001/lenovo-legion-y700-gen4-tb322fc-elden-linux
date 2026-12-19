# Mobian fork 推送尝试 — 2026-11-30

**结论：判据 A 不相等 ⇒ 按 task 边界规则停止。未 rebase、未 push、未发任何内容。**
差异面已完全定性：仅 1 个文件，且是上游 tag 内的构建副产物（见 §2）。补 1 个文件即可满足 A，属可修复门禁，不是内容问题。

## 0. 现场参数

- 本机树：`build/replay-20261129/pristine-7.2.15/`（物理 `~/elden-cache/build/replay-20261129/`），分支 `mobian-sm8750-7.2`，HEAD `cc189448e`（**分支指针未动**）
- fork：`ssh://git@salsa.debian.org/xuqianhui/qcom-linux`
- fetch 方式：`timeout -k 30 1800 git fetch --no-tags --progress ssh://git@salsa.debian.org/xuqianhui/qcom-linux refs/tags/v7.2.15:refs/tags/salsa-v7.2.15`
  - 首次 300s 超时（exit=124，服务端在为该 tag 计 pack）；放宽到 1800s 后成功
  - 传输入量级：**9,909,584 deltas**（整棵内核树，fetch 单 tag 也躲不开）
  - 本地仅新增 tag `salsa-v7.2.15`（未触碰任何分支指针）

## 1. 判据 A —— **不相等（FAIL）**

```
$ git rev-parse salsa-v7.2.15^{}          # peeled，与预期一致
497791a0a96b866d90add64041c47acdff49cae6
$ git rev-parse 'salsa-v7.2.15^{tree}'
75784224530ba7f3e44021466d16fe2646c8b9e2
$ git rev-parse 'v7.2.15-base^{tree}'
d4e11561a90e60857d8615dcc6b08e6eeb5fd5ba
```

tag 指向的 commit 与父代理给的 peeled sha 完全一致；**但树 hash 不等**。

## 2. 差异面（A 失败的差异定性）

```
$ git diff --stat v7.2.15-base salsa-v7.2.15
 Documentation/.renames.txt | 1185 ++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 1185 insertions(+)
$ git diff --name-status v7.2.15-base salsa-v7.2.15
A	Documentation/.renames.txt
```

- 首个（且唯一）不同文件：`Documentation/.renames.txt`，**上游多出**，我们的 pristine base 没有
- 性质：`scripts/documentation-file-renames` 在 `make *docs` 时生成的**构建副产物缓存**（1185 行 `旧文档路径 新文档路径` 映射）；kernel.org `linux-7.2.15.tar.xz`（我们的 base，sha256 已验）里没有此文件，Mobian 侧是构建后误提交进 tag 的
- 对内核功能/编译零影响；但按判据 A 的树级等值定义，就是不等

## 3. 判据 B —— 未执行（前置态已采集，供后续对照）

rebase 被禁止执行。rebase 前 `git diff v7.2.15-base..mobian-sm8750-7.2 --stat` 尾行：

```
 184 files changed, 41197 insertions(+), 719 deletions(-)
```

与备料账（`archive/20261219-reports-old/mobian-lts-mr-prep-20261129.md`：184 / +41197 −719；payload 162 / +16334 −719 + `debian/` 22 / +24863）一致。

## 4. 判据 C / push —— 未执行

- 未创建 worktree（A 即失败，无 rebase 可做）
- push 日志：无；push 耗时：N/A
- `git ls-remote` 复核：未执行（未推任何 ref）

## 5. 修复路径（供父代理决策，三选一）

1. **对齐上游树（推荐）**：在 `mobian-sm8750-7.2` 之下补一枚「base 对齐」提交（`git add Documentation/.renames.txt` + commit，tag 如 `v7.2.15-base-aligned`），再 `rebase --onto salsa-v7.2.15 <对齐基点>`；此后 B 应逐字节相等（payload/debian 两个提交内容不变，仅换底座），即可 push。代价：diff 对比基线从 184 文件变 185（多 1 行 A 记录）。
2. **不补文件直接 rebase**：diff 会是 185 文件（多一条 `D Documentation/.renames.txt`？否——是少上游那 1 文件，表现为 `D`）→ B 永远差 1 文件，判据 B 需放宽为「184+1 文件、+41197 −719、唯一差异 = 该文件」。可行但门禁变脏。
3. **反馈 Mobian**：`.renames.txt` 是构建副产物，建议从 tag 里剔除（属 issue #61 顺手可提的一句话，不算催）。

## 6. salsa issue #61 评论草稿（**未发送**；分支 URL 待实际推送后补占位符）

> Hi,
>
> 我把 SM8750（Lenovo Y700 / elden 平板）的内核改动整理成了一个候选分支，想问一下你们希望的贡献形态再决定怎么提：
>
> - **分支**（已推到我的 fork）：`https://salsa.debian.org/xuqianhui/qcom-linux/-/tree/mobian-sm8750-7.2`【占位符：仅在实际推送后可发】
> - **基线**：Mobian 的 `v7.2.15` tag（497791a0），改动 = 2 个提交：内核 payload 162 文件（+16334/−719，SM8750 平台驱动 + board DTS + iris/vdec）+ Mobian 风格 `debian/` 打包 22 文件（7.2.15-1）
> - 构建产物：Image.gz / DTB / 1494 个 .ko 的 deb，已在本机验证（记录：`archive/20261219-reports-old/mobian-lts-mr-prep-20261129.md`）
>
> 想请教几点：
> 1. 希望以「fork 分支 + MR」的形式合入吗？MR 目标分支选哪个？
> 2. 7.2 LTS 够用，还是更希望基于 7.3/7.4？
> 3. `debian/control` 的 `Source:` 名用 `linux` 还是 `linux-7.2-sm8750` 之类？
> 4. `debian/` 走 quilt 补丁形态，还是像现在这样树内 payload？
>
> 另外一个小发现：`v7.2.15` tag 的树里有一个 `Documentation/.renames.txt`（1185 行），是 `make *docs` 的构建副产物，kernel.org 的 7.2.15 tarball 里没有，可能是打包时误提交，供参考。
>
> 谢谢！

## 7. 复用命令

```bash
# 只 fetch 单个上游 tag（整棵树，9.9M deltas，首次 300s 不够，给 1800s）
timeout -k 30 1800 git fetch --no-tags --progress \
  ssh://git@salsa.debian.org/xuqianhui/qcom-linux refs/tags/v7.2.15:refs/tags/salsa-v7.2.15
# 判据 A
git rev-parse 'salsa-v7.2.15^{tree}' 'v7.2.15-base^{tree}'
# 差异定性
git diff --name-status v7.2.15-base salsa-v7.2.15
```
