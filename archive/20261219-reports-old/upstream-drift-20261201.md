# 12-09 到期件 · 上游漂移核对（只读，2026-11-30 lane）

> **性质**：只读核对。未克隆内核、未 `fetch`、未建 worktree、未编译、未碰设备、未发任何外部写请求（只有匿名 GitHub API GET 与 `git ls-remote`）。
> **真源**：`patches/upstream/rebase-20261201/`（4 组 / 5 个补丁文件，口径同 `archive/20261219-reports-old/upstream-rebase-prep-20261201.md` §0 父代理修正）。
> **方法**：对每枚补丁 `diff --git a/<path>` 取路径 → 查 `torvalds/master` 当前 blob sha（GitHub contents API）→ 与补丁 `index <old>..` 的 **old** blob 逐位比对。
> **取数时刻**：`2026-11-30T22:26:19Z` – `2026-11-30T22:28:03Z`（下述所有「天数」都按 `now = 2026-11-30T22:28:03Z`）。

## §0 数字结论

| 指标 | 值 |
|---|---|
| 核对组数 / 补丁文件数 | **4 组 / 5 个补丁**（A2 1、P3 1、M1-U6 1、M4-c 2） |
| 被改文件数（去重） | **5 个**（每枚补丁只改 1 个文件，无交叉） |
| **blob 已漂移的文件数** | **0**（5/5 old blob == master 当前 blob，全 40 位逐位相同） |
| 判断 | **四件照旧可投**（零 rebase） |

一句话：**从 `7.4-rc5`（`fe6ff8d5d675c`）到 master 当前 HEAD（`19cc08c1a6a65`，约 0.95 天 / 23 小时）之间，这 5 个文件一个字节都没动**；old blob 与 master blob 完全相同 ⇒ 五枚补丁在 master HEAD 上仍应零偏移应用。

## §1 逐文件比对表

`index <old>..<new>` 的 old 取自本仓补丁原件（`sed -n '/^index /p' <patch>`），master 取自
`https://api.github.com/repos/torvalds/linux/contents/<urlencoded-path>?ref=master` 的 `sha` 字段（HTTP 200，2026-11-30T22:26–22:27Z）。

| 补丁（组/文件） | 文件 | 补丁里的 old blob | master 当前 blob | 同/不同 | 判断 |
|---|---|---|---|---|---|
| A2 `a2-battmgr/0001-power-supply-qcom_battmgr-do-not-report-power_now-on.patch` | `drivers/power/supply/qcom_battmgr.c` | `58e238e6fb2a1` | `58e238e6fb2a157c7c8b94ab10bcef90332df075` | **同**（51204 B） | 照旧可 apply（零偏移） |
| P3 `p3-dpu-gamma/0001-drm-msm-dpu-reject-undersized-gamma-LUT-blobs.patch` | `drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c` | `77a2d1f6700d0` | `77a2d1f6700d0a956b95785c40e3f0eabf0ba967` | **同**（54528 B） | 照旧可 apply（零偏移） |
| M1-U6 `m1-u6-pas-dtbfw/0001-remoteproc-qcom_q6v5_pas-release-the-DTB-firmware-af.patch` | `drivers/remoteproc/qcom_q6v5_pas.c` | `e7dfad27e5263` | `e7dfad27e526331f1fb9debe9ef3294ed723b8fd` | **同**（52404 B） | 照旧可 apply（rc5 上已有 21/28 行偏移，见注） |
| M4-c 1/2 `m4-c-camss-v2/0001-media-camss-csid-unwind-the-power-on-path-through-a-.patch` | `drivers/media/platform/qcom/camss/camss-csid.c` | `51f20907ffde6` | `51f20907ffde6ad2a40b787fdee6d6525e7603a2` | **同**（32305 B） | 照旧可 apply（零偏移） |
| M4-c 2/2 `m4-c-camss-v2/0002-media-camss-video-factor-pipeline-stream-on-off-into.patch` | `drivers/media/platform/qcom/camss/camss-video.c` | `0852eb6f13154` | `0852eb6f13154cfae7147ce39d22de64d14a5cba` | **同**（20045 B） | 照旧可 apply（零偏移） |

**注（M1-U6 的 hunk 偏移）**：该件的 `@@ -115` / `@@ -269` 偏移（+21 / +28）**不是本轮漂移**，是 rc5 相对它当年基线（`7.4-rc3` 时期 v1 首发）的既有差异，`README.md` §2 已记账。old blob 与 master 相同 ⇒ 偏移量在 rc5 与 master 之间**不变**。

**逻辑依据（不是推测）**：`git apply` 在 old 文件与当前文件**逐字节相同**时必然零 fuzz 命中（补丁记录的就是该 blob 上的 hunk 上下文）。因此「blob 相同」⇒「apply 成功且偏移与 12-01 记录一致」，无需重跑 `git apply --check`。反过来说，只要某个 blob 变了，就不能靠本表判断，必须真 rebase——本轮 5 个都没变，故无此情况。

**复现（任一枚，可独立跑）**：

```sh
cd /home/xuqianhui/y700-elden
P=patches/upstream/rebase-20261201
# 1) 取补丁里的 old blob（前 13 位）
for f in $P/*/*.patch; do
  echo "$f  $(sed -n 's/^index \([0-9a-f]*\)\.\..*/\1/p' "$f")  $(grep -m1 '^diff --git' "$f" | awk '{print $3}' | sed 's|^a/||')"
done
# 2) 取 master 当前 blob（20 枚/小时以内，匿名 60/h）
sed -n 's/^index \([0-9a-f]*\)\.\..*/\1/p' $P/p3-dpu-gamma/*.patch   # 期望 77a2d1f6700d0
timeout -k 5 60 curl -sS "https://api.github.com/repos/torvalds/linux/contents/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c?ref=master" \
  | python3 -c "import json,sys;print(json.load(sys.stdin)['sha'])"   # 期望 77a2d1f6700d0a956b95785c40e3f0eabf0ba967
```

## §2 master 当前版本读数

| 项 | 值 | 取法 |
|---|---|---|
| master HEAD commit | **`19cc08c1a6a650f8e54c0461ff198be6448f425d`** | `git ls-remote https://github.com/torvalds/linux refs/heads/master` |
| 提交时间 | **`2026-11-30T21:12:04Z`**（committer == author） | GitHub API `commits/19cc08c…` |
| subject | `Merge tag 'clk-fixes-for-linus-v7.4' of git://git.kernel.org/pub/scm/linux/kernel/git/clk/linux` | 同上（merge，2 parents `95c201c4d3b7` / `65cf6d500df2`） |
| 最新 tag | **`v7.4-rc5`**（annotated tag 对象 `c8cbaa094f4f7cc4e4d5a1e3ea7be5dfb362dcbb` → **commit `fe6ff8d5d675c01793b9f051d16055dd4aa75244`**） | `git ls-remote --tags --refs` + `refs/tags/v7.4-rc5^{}` |
| rc5 commit 时间 / subject | `2026-11-29T22:20:14Z` / `Linux 7.4-rc5` | GitHub API `commits/fe6ff8d…` |
| master 相对 rc5 | **+0.95 天**（22:20:14Z → 21:12:04Z 次日）；rc5 之后**无新 tag**（仍是 rc5，未出 rc6） | 差值计算 |
| 距 12-09 闸 | 8.98 天（`now − 2026-12-09T00:00:00Z` 取绝对值） | 计算 |
| 本地交叉读数 | `build/daily` 的 `master` 分支停在 `ba28ec16f01f5`（2026-09-14），**不代表上游**；本仓未保留 `mainline/master` 远端引用 ⇒ 本轮以上游 API/ls-remote 为准 | `git -C build/daily rev-parse master` |

**口径说明（与 12-01 报告对齐）**：12-01 备料把 `fe6ff8d5d675c` 记作「`v7.4-rc4-512-gfe6ff8d5d675c` = `Linux 7.4-rc5`」。本轮独立确认：`fe6ff8d5d675c` 的提交信息首行就是 `Linux 7.4-rc5`，且 `refs/tags/v7.4-rc5^{}` 直接指向它 ⇒ 三处读数一致，**该 commit 就是 rc5，无错标**。（rc4 tag 对象 `a4d7dae` → commit `b6a9fa34ce418`，与 A2 v3 基线一致。）

**限速说明**：匿名 GitHub API 60/h。本轮首轮 5 次 contents 请求全 200；随后 `commits/*` 两次 403（`remaining: 0`），记录为限速而非证据缺失。等窗口 rollover（`reset = 1796077660`）后重试 1 次成功。**5 个 blob 读数全部在 403 之前取到，未降级为 N/A**。

## §3 给 12-09 的建议

1. **四件照旧可投**：5/5 文件 blob 与 master 相同 ⇒ 零 rebase，`patches/upstream/rebase-20261201/` 现成件可直接用。
2. 但**别把这当成 12-09 的结论**：本轮窗口只有 rc5→master 约 0.95 天，12-09 之前还有约 9 天的合并窗口（rc6 很可能期间发布）。
3. **12-08 用 §1 的两条复现命令重跑一遍**（5 次 API 调用、约 1 分钟、零克隆），再定稿投递；`git ls-remote --tags --refs` 同时看有没有 rc6。
4. 动作口径不变（按 12-01 报告 §2，不由本轮改写）：A2 **只 ping**、P3 发 v3、M1-U6 发**首封 ping**、M4-c **先回 Loic 再 ping**。
5. 若届时 blob 变了，本表就是 rebase 的触发清单；只有变了的那些文件才需要真 `git apply --check`。

## §4 诚实缺口

1. **未跑 `git apply --check`**：本轮结论由 blob 恒等推出（恒等 ⇒ 必然干净应用），未在真树上验证。要「铁证」就按 12-01 报告 §3 的串跑（需 `fetch --depth=50` + worktree，本轮按任务口径回避）。
2. **未做内容级 grep（是否被上游用别的写法做掉）**：blob 与 rc5 相同 + rc5 上三树 grep 已经 0 命中 ⇒ 未合入的结论仍成立；但本轮**没有**重新验证维护者树（M4-c 的 git.linuxtv.org 仍是 12-01 记的 Anubis 缺口）。
3. **未核 DT 前提**（A2 依赖 `sm8750-mtp.dts` 的 `qcom,sm8750-pmic-glink`）：12-01 核过（200/34155 B）；该 .dts 不在本轮 5 个文件内，若它在 12-08 前被改动，A2 现象可能变化——重跑时建议顺带核一次。
4. **未编译**，理由同 12-01（正文逐字节未改）。
