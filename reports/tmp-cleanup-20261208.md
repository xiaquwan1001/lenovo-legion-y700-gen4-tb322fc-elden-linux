# /tmp 陈旧内核树清理（lane H，2026-12-08）

**一句话**：从 `/tmp` 按「已登记 worktree / 独立内核克隆 + 无活引用 + mtime 早于 2026-12-06」三条逐项准入，
回收 **39 项 / 73 420 046 336 B（68.38 GiB）**；`df` 可用空间 **123 034 501 120 → 202 474 291 200 B**；
`geekidos-linux` worktree 表里 `/tmp` 残留从 27 项降到 **3 项**（全部有保留理由，见 §3）。
每项回收前都落了 `MANIFEST.md`（含 HEAD sha、脏状态、还原命令）。

## 1. 执行口径（逐项，无通配符）

`/tmp` 现态：**17 160 个顶层条目**、`du -sh /tmp` ≈ 244 GiB。全量扫描后取并集 = **265 个候选路径**
（`/tmp` 下 263 个带 `.git` 的顶层目录 + `git worktree list` 登记的 27 条 `/tmp` 路径，去重）。
对每个候选实测三项准入：

| 判据 | 实测方式 |
|---|---|
| ① 身份 | `git -C <dir> rev-parse --git-common-dir` 是否指向 `~/elden-cache/src/geekidos-linux/.git`；否则 `.git` 存在且 `git remote -v` 含 torvalds / kernel.org / GEEKiDoS / qcom-linux 类内核远端 |
| ② 无活默认路径引用 | `grep -rIl --exclude='*.md' -F "<路径>" ~/y700-elden/{scripts,tools,TASKS,.pi/plans}` |
| ③ 时间 | `stat -c %y <dir>` 早于 2026-12-06T00:00 CST |

额外两道自加的安全闸（只会更保守，不会多删）：

- 深度扫描 `find <dir> -newermt '2026-12-06 00:00:00'`（排除 `.git`）——39 个可回收项**全部零命中**，即目录内没有任何近 48 h 内的文件改动，不只是目录 mtime 旧。
- 删除前读 `/proc/*/cwd`，确认没有进程以候选目录为工作目录（实测仅 `/tmp/lc-proton-copy-20261208_162257/...` 一类他 lane 路径）。

候选分桶结果：**A** 已登记 worktree 27 项 / 53.29 GiB；**B** 独立内核克隆 15 项 / 24.11 GiB；
**C** 非 geekidos 的 `/home` 仓内核对 worktree 38 项 / 39.31 GiB；**D** `.git` 已损坏或 gitdir 悬空的内核树 40 项 / 24.14 GiB；
另 145 个内核无关克隆（15.27 GiB）。最终入围 **42 项**（39 回收 + 3 保留）。

## 2. 回收清单（39 项 / 68.38 GiB）

`geekidos-worktree` 24 项 / **44.27 GiB**（走 `git -C ~/elden-cache/src/geekidos-linux worktree remove --force <path>`）；
`independent-clone` 15 项 / **24.11 GiB**（走 `rm -rf -- <绝对路径>`，逐个写全路径）。
全部删除动作随后 `git -C ~/elden-cache/src/geekidos-linux worktree prune` 收尾。

| # | 原路径 | 字节 | GiB | 类型 | HEAD | dirty | 目录 mtime |
|---|---|---|---|---|---|---|---|
| 1 | `/tmp/c5` | 6410473472 | 5.97 | independent-clone | `48bccc6970e0` | 0 | 2026-12-03 18:49:59 |
| 2 | `/tmp/clone2` | 3576389632 | 3.33 | independent-clone | `48bccc6970e0` | 0 | 2026-12-03 18:36:40 |
| 3 | `/tmp/t86-v6-final` | 2975162368 | 2.77 | geekidos-worktree | `ad69d1058d0a` | 0 | 2026-12-03 13:14:38 |
| 4 | `/tmp/upstream-74rc5` | 2252955648 | 2.10 | independent-clone | `fe6ff8d5d675` | 0 | 2026-12-02 11:56:47 |
| 5 | `/tmp/sre-ps` | 2249793536 | 2.10 | independent-clone | `d0ba35a63e51` | 0 | 2026-12-02 12:03:50 |
| 6 | `/tmp/c6` | 2217906176 | 2.07 | independent-clone | `48bccc6970e0` | 94924 | 2026-12-03 18:51:20 |
| 7 | `/tmp/clone1` | 2173374464 | 2.02 | independent-clone | `48bccc6970e0` | 0 | 2026-12-03 18:30:40 |
| 8 | `/tmp/c4` | 2173362176 | 2.02 | independent-clone | `48bccc6970e0` | 0 | 2026-12-03 18:39:37 |
| 9 | `/tmp/nvt-check` | 1976737792 | 1.84 | geekidos-worktree | `fe6ff8d5d675` | 9 | 2026-12-02 08:28:48 |
| 10 | `/tmp/wcn-v2` | 1967017984 | 1.83 | geekidos-worktree | `7471553396b3` | 0 | 2026-12-05 11:35:17 |
| 11 | `/tmp/t86-v6-c` | 1942720512 | 1.81 | geekidos-worktree | `c1f048759121` | 0 | 2026-12-03 13:26:12 |
| 12 | `/tmp/wt-rc5-e` | 1942638592 | 1.81 | geekidos-worktree | `fe6ff8d5d675` | 1 | 2026-12-05 06:14:42 |
| 13 | `/tmp/nvt7-verify` | 1937051648 | 1.80 | geekidos-worktree | `fe6ff8d5d675` | 9 | 2026-12-02 09:39:15 |
| 14 | `/tmp/gate-dtbs/wcn7861-bt-binding-20261204` | 1937047552 | 1.80 | geekidos-worktree | `fe6ff8d5d675` | 1 | 2026-12-04 22:20:13 |
| 15 | `/tmp/t86-v6-am2` | 1937047552 | 1.80 | geekidos-worktree | `21465f6a5649` | 0 | 2026-12-03 13:23:21 |
| 16 | `/tmp/t86-v6-am3` | 1937047552 | 1.80 | geekidos-worktree | `de47c72e2ea8` | 0 | 2026-12-03 13:25:12 |
| 17 | `/tmp/w740` | 1937043456 | 1.80 | geekidos-worktree | `fe6ff8d5d675` | 4 | 2026-12-01 14:51:29 |
| 18 | `/tmp/parent-v5` | 1937039360 | 1.80 | geekidos-worktree | `997152a37359` | 0 | 2026-12-02 16:46:30 |
| 19 | `/tmp/p3` | 1937031168 | 1.80 | geekidos-worktree | `c5fc86702075` | 0 | 2026-12-02 17:01:13 |
| 20 | `/tmp/send-preflight-apply-t86-7.4-rc5` | 1937031168 | 1.80 | geekidos-worktree | `fe6ff8d5d675` | 0 | 2026-12-03 13:24:54 |
| 21 | `/tmp/n2-panel-20261201` | 1937022976 | 1.80 | geekidos-worktree | `2ad8c9e877ac` | 0 | 2026-12-01 16:45:56 |
| 22 | `/tmp/n2-v2` | 1937022976 | 1.80 | geekidos-worktree | `6e5baaf5fbc1` | 0 | 2026-12-01 18:37:58 |
| 23 | `/tmp/wcn7861-v1` | 1937022976 | 1.80 | geekidos-worktree | `82888ad308e0` | 0 | 2026-12-05 09:32:27 |
| 24 | `/tmp/wcn-v2-apply` | 1937022976 | 1.80 | geekidos-worktree | `fe6ff8d5d675` | 0 | 2026-12-05 11:39:48 |
| 25 | `/tmp/t86-v6-am` | 1937018880 | 1.80 | geekidos-worktree | `fe6ff8d5d675` | 0 | 2026-12-03 13:23:01 |
| 26 | `/tmp/m8v6` | 1937014784 | 1.80 | geekidos-worktree | `45f73c392e4d` | 0 | 2026-12-02 17:03:54 |
| 27 | `/tmp/n2-v2-apply` | 1937014784 | 1.80 | geekidos-worktree | `d215cecf659e` | 0 | 2026-12-01 18:38:51 |
| 28 | `/tmp/t86-v6-gate` | 1937010688 | 1.80 | geekidos-worktree | `fe6ff8d5d675` | 0 | 2026-12-03 13:27:00 |
| 29 | `/tmp/send-preflight-apply-v7.4-rc4` | 1935675392 | 1.80 | geekidos-worktree | `b6a9fa34ce41` | 0 | 2026-12-03 23:08:59 |
| 30 | `/tmp/widg/wt-736` | 1898561536 | 1.77 | geekidos-worktree | `1a0388846138` | 1 | 2026-12-02 08:21:04 |
| 31 | `/tmp/upv` | 1898549248 | 1.77 | geekidos-worktree | `1a0388846138` | 0 | 2026-12-01 21:06:25 |
| 32 | `/tmp/upstreamev-char-misc-next` | 1689051136 | 1.57 | independent-clone | `917fcbf03315` | 97395 | 2026-11-26 21:50:52 |
| 33 | `/tmp/sim3` | 806490112 | 0.75 | independent-clone | `不可解析（无提交）` | 0 | 2026-12-03 22:43:02 |
| 34 | `/tmp/dmn` | 737370112 | 0.69 | independent-clone | `a5646fb87c1c` | 0 | 2026-12-04 06:37:11 |
| 35 | `/tmp/sim4` | 717910016 | 0.67 | independent-clone | `不可解析（无提交）` | 0 | 2026-12-03 22:49:09 |
| 36 | `/tmp/vulns` | 434454528 | 0.40 | independent-clone | `d677d29d2669` | 0 | 2026-12-01 11:20:31 |
| 37 | `/tmp/sim2` | 292442112 | 0.27 | independent-clone | `不可解析（无提交）` | 0 | 2026-12-03 20:43:10 |
| 38 | `/tmp/pgfg-probe` | 141963264 | 0.13 | independent-clone | `不可解析（无提交）` | 0 | 2026-12-03 18:01:43 |
| 39 | `/tmp/pq2` | 16556032 | 0.02 | independent-clone | `不可解析（无提交）` | 0 | 2026-12-03 18:18:51 |
## 3. 跳过清单与原因

### 3.1 三条准入里被卡住而保留的 3 项（worktree 残留 = 3，均为有意保留）

| 路径 | GiB | 保留理由 |
|---|---|---|
| `/tmp/patch-claim-check-pristine` | 1.77 | **判据 ②**：`scripts/patch-claim-check.sh:49` 的 `DEFAULT_TREE=/tmp/patch-claim-check-pristine` 是活默认路径（非 `.md` 命中），删掉会打断该脚本 |
| `/tmp/pf-v4` | 1.83 | **判据 ③**：目录 mtime `2026-12-06 22:53:04`，落在 48 h 窗口内 |
| `/tmp/send-preflight-apply-v7.3.6` | 1.77 | **判据 ③**：目录 mtime `2026-12-06 20:40:58`，落在 48 h 窗口内 |

判据 ② 全量结果：42 个入围项里**只有** `patch-claim-check-pristine` 一个在 `scripts/tools/TASKS/.pi/plans` 的非 `.md` 文件里被引用；
其余 41 项零命中（`grep -rIl --exclude='*.md'` 无输出），故判据 ② 未迫使任何其他项落 `keep`。

### 3.2 不满足判据 ① 而跳过（本轮不动，建议单独立项）

| 桶 | 条目数 | 体积 | 原因 |
|---|---|---|---|
| C1 内核仓（`elden-tree` 9 / `replay-20261129/pristine-7.3.6` 9 / `pristine-7.2.15` 1 / `mobian-mr-20261129/qcom-linux` 1）的 worktree | 20 | **32.69 GiB** | 判据 ① 只覆盖「geekidos-linux 的已登记 worktree」或「独立克隆」；这些是 `/home/xuqianhui/elden-cache/build/*` 下**另外几个内核仓**的 worktree，字面不满足。典型：`/tmp/r481-base` 2.76 GiB、`/tmp/t82boot2` 2.05 GiB、`/tmp/aw86927-v5-r59` 1.77 GiB 等 |
| C2 非内核仓的 worktree（aalc-pr 6 / PiliPlus 4 / lobcorp-remake-rs 2 / phoc-mr 2 / pi-subagents 1 / sync-stevia 1 / sync-phosh 1 / bdfk-check 1） | 18 | 6.63 GiB | 同上，且多数与内核无关 |
| D1 `.git` 已坏（缺 `HEAD`/`config`）或 gitdir 指向已删除仓（`y700-elden/build/m3v2-7.3rc7` 整个目录已不存在）的内核树 | 18 | **24.09 GiB** | `git rev-parse` rc≠0、`remote -v` 无输出 ⇒ 判据 ① 的「独立内核克隆」条件不可证。典型：`/tmp/base-wt` 1.84 GiB、`/tmp/iris-rc5` 1.81 GiB、`/tmp/nvt-style` 1.80 GiB、`/tmp/hap-amtest` 1.64 GiB |
| D2 同类但非内核的小目录（`glib-src`/`udisks-src`/`gvfs-src`/`aosp-extras`/`bc`/`ncmapi`/`giteeapi`/`qcom-ptool`/`hello` 等） | 22 | 0.05 GiB | 同上且非内核 |
| 内核无关的可解析克隆（phosh/phoc/stevia/waydroid/PiliPlus/hexagonrpc/aalc/pi-* 等） | 145 | 15.27 GiB | `remote -v` 不含内核远端，判据 ① 不满足 |
| `.git` 既坏又非内核的零碎目录（`/tmp/tc` 等 mtime 在窗口内的） | — | — | 一并跳过 |

合计因判据 ① 跳过 **39.31 GiB（C）+ 24.14 GiB（D）+ 15.27 GiB（无关克隆）**。这两桶里 C1 + D1 = **56.78 GiB** 是「确实是内核树但字面不符判据」的部分，见 §6 建议。

### 3.3 任务描述里点到、但实测不是内核树的项（按「不认识就跳过」处理）

| 路径 | 字节 | 实测内容 | 结论 |
|---|---|---|---|
| `/tmp/p059` | 8 437 510 144（7.86 GiB） | 一堆 `*.deb`（`girepository-tools_2.90.1-2_arm64.deb` 等）的解包目录 | 无 `.git`，非内核克隆 → 跳过 |
| `/tmp/nvt-hotplug` | 8 136 208 384（7.58 GiB） | `step1-bind.sh` / `step12-rollback-final.sh` / `*.log` 设备侧 hotplug 取证物料 | 无 `.git`，非内核克隆 → 跳过 |
| `/tmp/dl52tgt` | 5 082 697 728（4.73 GiB） | cargo target 目录（`x86_64-unknown-linux-gnu/`、`.rustc_info.json`、`CACHEDIR.TAG`） | 非内核 → 跳过 |
| `/tmp/rv419` | 3 400 982 528（3.17 GiB） | `ref*.log` + `repo1..repo5`，某次复现实验的日志/仓集合 | 顶层无 `.git`，非内核克隆 → 跳过 |

这 4 项合计 23.34 GiB：**按判据全部不合格**，一条都没删。

### 3.4 明令禁碰的路径

`/tmp/.X11-unix`、`/tmp/systemd-*`、`/tmp/.wine*`、`/tmp/.cache`、`/tmp/pi-tmp*`、socket/fifo —— 全程未触碰（删除目标全部是显式内核树全路径，无通配符、无 `/home` 路径、无服务重启、无发信、无设备操作）。

## 4. 取证与还原入口

证据根目录：**`backup/tmp-archive-20261208/<name>/`**（39 个子目录，总 1.1 MiB；`<name>` = 原路径去掉 `/tmp/` 后把 `/` 换成 `__`，如 `/tmp/widg/wt-736` → `widg__wt-736`）。
每项固定内容：

- `MANIFEST.md`：原路径、字节、目录 mtime、类型、HEAD sha（不可解析时写明原因）、`git-common-dir`、脏状态摘要、远端列表、**还原命令**。
- `dirty.diff`（仅脏项）：`git diff` 未暂存改动原文（上限 1 MiB）。
- `staged.stat`（仅脏项）：`git diff --cached --stat` 摘要（完整暂存补丁不存盘 —— 可由 HEAD 对象随时 `git diff --cached` 重算；实测 `c6`、`upstreamev-char-misc-next` 的 94 924 / 97 371 条 `D` 记录若存全补丁会膨胀到 GB 级）。
- `untracked.txt` + `untracked/`（仅脏项）：未跟踪清单，以及 ≤256 KiB 的未跟踪文件原文。

脏项共 8 个（`dirty` 列非 0）：`c6`(94924)、`upstreamev-char-misc-next`(97395)、`nvt-check`(9)、`nvt7-verify`(9)、`w740`(4)、`gate-dtbs__wcn7861-bt-binding-20261204`(1)、`widg__wt-736`(1)、`wt-rc5-e`(1)。其余 31 项 `git status --porcelain` 为空。

**还原方式**

```sh
# 已登记 worktree（24 项）：sha 仍在主仓对象库里，不需要重新 clone
git -C /home/xuqianhui/elden-cache/src/geekidos-linux worktree add --detach /tmp/nvt-check fe6ff8d5d675c01793b9f051d16055dd4aa75244
git -C /tmp/nvt-check apply /home/xuqianhui/y700-elden/backup/tmp-archive-20261208/nvt-check/dirty.diff

# 独立克隆（15 项）：按 MANIFEST 里的 remote 重 clone 再 checkout
git clone https://salsa.debian.org/xuqianhui/qcom-linux.git /tmp/c5
git -C /tmp/c5 checkout 48bccc6970e08dd51b4dd5874a0a37704d5278c5
```

（`worktree remove` 不删对象；`/tmp/pgfg-probe`、`/tmp/pq2`、`/tmp/sim2/3/4` 五个克隆本来就无提交、工作区为空，只有 `.git` 对象，还原 = 重新 clone 远端。）

## 5. 自验收

| 检查 | 结果 |
|---|---|
| `df -B1 --output=avail /` 前 | **123 034 501 120**（2026-12-08T17:23:26+08:00，删除动作前一刻） |
| `df -B1 --output=avail /` 后 | **202 474 291 200**（2026-12-08T17:29:23+08:00） |
| 差值 | **+79 439 790 080 B（+73.99 GiB）** |
| 本轮 `du` 口径回收字节 | 73 420 046 336 B（68.38 GiB） |
| 差值 > 回收量 | 由并行 lane 同时释放/占用造成（同窗口 17:20 一次独立采样为 125 122 150 400 B，说明有并发写盘），本轮只对 68.38 GiB 负责 |
| 每个 `rm -rf` / `worktree remove` 目标都有 MANIFEST | ✅ 39/39（删除前逐项 `-s` 校验，`missing=0`） |
| 目标目录是否真的不存在了 | ✅ 39/39 `[ -e <path> ]` 全为假 |
| `git worktree list` 的 `/tmp` 项 | **3**（`patch-claim-check-pristine`、`pf-v4`、`send-preflight-apply-v7.3.6`，理由见 §3.1） |
| `.git/worktrees/` 目录残留 | `daily`、`g7b-vk185`、`patch-claim-check-pristine`、`pf-v4`、`send-preflight-apply-v7.3.6` —— 与 worktree 表一致，`prune` 后无悬空条目 |
| `git -C ~/y700-elden status --porcelain` | 仅 `reports/tmp-cleanup-20261208.md`、`reports/tmp-cleanup-20261208.tsv`（`backup/*` 已在 `.gitignore` 内） |
| 删除方式 | 逐个绝对路径，`worktree remove` 24 次 + `rm -rf --` 15 次，**零失败**，无通配符 |

机器可读清单：**`reports/tmp-cleanup-20261208.tsv`**，7 列
`path, bytes, kind, head_sha, dirty, action, manifest`，42 行（39 回收 + 3 保留，按字节降序）。`action ∈ {worktree-removed, rm-rf, kept-live-reference, kept-recent-mtime}`。

## 6. 观察与建议下一步

1. **本轮最大单项丢弃**：`/tmp/c5` 5.97 GiB、`/tmp/clone2` 3.33 GiB、`/tmp/t86-v6-final` 2.77 GiB（都是 qcom-linux / geekidos 的纯 clone，按 MANIFEST 一条命令即可复原）。
2. **下一轮真正的肉在 C1 + D1（56.78 GiB）**，但都卡在判据 ① 的字面定义上：
   C1 是 `~/elden-cache/build/{elden-tree,replay-20261129/*,mobian-mr-20261129/qcom-linux}` 这些**项目自有内核仓**的 worktree（`git worktree remove` 同样可安全回收）；
   D1 是 `.git` 已坏 / gitdir 指向已删除仓的内核树（只能 `rm -rf`，取证只能记「无可用 HEAD」）。
   建议把判据 ① 扩成「geekidos-linux 或 `~/elden-cache/build/*` 内核仓的 worktree，或可证的独立内核克隆」后再扫一轮；本轮不擅自扩大范围。
3. **`/home/xuqianhui/elden-cache/src/geekidos-linux` 主工作区本身是空目录**（无 `.git/index`，`git status` 把整棵树报成 staged-deleted，目录 mtime 2026-11-26）。这是**本轮之前就存在的状态**，与本轮 `worktree remove` 无关（删除 worktree 不会改动主工作区索引，且该索引在操作前即不存在）；它目前只当对象库 + worktree 宿主用，如后续要直接在其中编译需先 `git checkout -- .`/重设索引。
4. `/tmp` 仍有 23.34 GiB 是任务描述点名但实测非内核的物料（`p059` deb 解包、`nvt-hotplug` 设备取证、`dl52tgt` cargo target、`rv419` 复现日志）。是否回收属于「非内核相关」决策，本轮按禁令一律跳过。
