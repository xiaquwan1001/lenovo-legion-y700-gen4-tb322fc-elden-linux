# #801 在 `build/daily` 上 `git fetch` 新远程分支 ⇒ `check-doctor §5d` 报「内核身份表已过期」（假阳性）

**结论**：`build/daily` 与 `~/elden-cache/src/geekidos-linux` 是**同一个 git 仓库的两个 worktree**（共享 refs）。
在它上面做 `git fetch <remote> <branch>`（例如 rebase 备料需要上游基线）会新增 `refs/remotes/<remote>/<branch>`，
而 `scripts/vk-identity.py` 的身份表 `branches` 列**收录仓库全部 ref**，且该列参与 §5d 新鲜度比对
⇒ 门报 `FAIL 内核身份表已过期 → 跑 scripts/vk-identity.py`，但**镜像 sha / UTS / kbin_sha 全部没变**。

**实测（2026-11-30，父代理三次读数）**

| 时点 | 动作 | `check-doctor` 汇总 |
|---|---|---|
| T0 | 基线 | `FAIL=0 WARN=5` |
| T1 | lane 执行 `git -C build/daily fetch --depth=50 mainline master` | **`FAIL=1`**（§5d） |
| T2 | `git -C build/daily update-ref -d refs/remotes/mainline/master` | `FAIL=0 WARN=5` |

定位 = 把 `python3 scripts/vk-identity.py > /tmp/id.tsv` 与已提交表逐行 diff：**唯一差异是 branch 列多了 `mainline/master`**
（其余 8 列逐字相同，命中行 vk195/vk196/vk197…）。

**处置 / 判据**

- 需要上游基线时：**要么**在独立 clone 里 fetch；**要么**收工删 ref —— `git -C build/daily update-ref -d refs/remotes/<remote>/<branch>`，
  对象仍在（可继续凭 sha `git worktree add <sha>`），删 ref 后复跑 §5d 即回 `FAIL=0`。
- **判据不是「门绿了」而是「diff 只剩 branch 列」**：先 `vk-identity.py > /tmp/id.tsv` 再 `diff` 与原表比，确认没有镜像/UTS 差异。
- **禁止**以「表过期」为由重跑 `scripts/vk-identity.py > versions/vk-kernel-identity.tsv`：项目纪律禁重跑（镜像缺失会清空整表，见 `AGENTS.md` 版本账条）。

**同族**：`PITFALLS #724`（查缺口必须查维护者树，别只查 lore/patchwork）—— 都是「用了错的视角/对象，读出来的红绿都不是真相」。

====
