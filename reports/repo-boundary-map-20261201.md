# 报告：上游化子仓库/子树边界测绘（2026-12-01）

任务 lane b1c43a10。交付：`REPOS.md`（75 行）、`versions/repo-boundaries.tsv`（52 行 = 51 条路径 + 表头）、
`scripts/repo-boundary-check.py`。全部路径现查，无网络操作。

## 关键数字结论

1. **51 条路径入账**（TSV 51 行），`--check` 51 rows / 0 failures（原始输出见文末）。
2. **`linux/` = `geekidos-linux/` = 同一棵树**：`ls -ld` 实测 `linux -> geekidos-linux`、
   `geekidos-linux -> /home/xuqianhui/elden-cache/src/geekidos-linux`；两者 HEAD 同为
   `44137cb4e92976dcb9d914c0a581159f616f3c81`（分支 `elden-archive/v7.2-elden`），
   `git rev-parse --git-dir` 同指一处；du 实测单份 7.7G。**不存在两个克隆。**
3. **pristine 基线** = `build/elden-tree`（torvalds `aebb7274476403040d582c61478df8f4a7bf9cd3`），
   其 worktree `build/g7-tree`、`build/g7a-tree` 同 HEAD。
4. **geekidos 的 worktree 共 4 个**：`wt/nt36536-20261201`（`23868db1…`）、
   `wt/fastrpc-sensorspd-test` 与 `build/daily`（同 `4da9a8b6…`）、`build/g7b-vk185`（`ec74c479…`）。
5. **内核侧废料 2 处**：`wt/linux-7.4-rc3`（599M 裸仓无 checkout，HEAD 解析失败）、
   `wt/linux-gs-7.4-rc3`（17M 同状）——可删候选。
6. **用户态上游面 7 棵 git 树**：phoc×2（`phoc-mr-20261128` wip/edge-swipe-back `180951e0…`、
   `sync-phoc-20261129` ime-popup-t28 `5cc9041d…`）、phosh×2（`sync-phosh-20261129` 与
   `phosh-appmenu-20261130-src` 同 HEAD `d587ead7…`）、stevia `82e042b6…`、gmobile `ee063f75…`、
   osk-stub `810aba74…`、droidloom×2（`sync-droidloom-20261129` 与 `droidloom-54-src` 同 HEAD
   `bb527c6f…`，remote `github.com/denialwm/droidloom`）。**iio-sensor-proxy 无独立源码树（未立项）。**
7. **非 git 快照/产物 16 条**（phoc/phosh-src debian 快照、pms×3、droidloom-51/52、mesa-a830、
   replay、voice、grub-arm64、uefi-woa-prep、external sysroot/cross 等），其中
   `external/alpine-sysroot`、`external/lc-cross` 是编译依赖**勿删**。
8. **特别标记**：`wt/t84-rotation-suggest` 的 gitdir = `/home/xuqianhui/y700-elden/.git`
   （**本仓主 .git 的 worktree**，main `4d294b98…`）；`external/phoc-work/phoc` 与
   `external/ext-repos/mu-dodge` **非 git 仓库**；`build/mobian-mr-20261129/qcom-linux`
   有 remote（`git@salsa.debian.org:xuqianhui/qcom-linux.git`）但无 checkout（待复验）；
   `build/build` 为空目录。

## 现查命令与原始输出片段

```
$ ls -ld linux geekidos-linux
lrwxrwxrwx ... linux -> geekidos-linux
lrwxrwxrwx ... geekidos-linux -> /home/xuqianhui/elden-cache/src/geekidos-linux
$ git -C geekidos-linux rev-parse --git-dir && git -C geekidos-linux rev-parse HEAD
/home/xuqianhui/elden-cache/src/geekidos-linux/.git
44137cb4e92976dcb9d914c0a581159f616f3c81
$ git -C build/elden-tree remote get-url origin && git -C build/elden-tree rev-parse HEAD
https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git
aebb7274476403040d582c61478df8f4a7bf9cd3
$ git -C wt/t84-rotation-suggest rev-parse --git-dir
/home/xuqianhui/y700-elden/.git
$ du -sh /home/xuqianhui/elden-cache/src/geekidos-linux
7.7G
$ ls patches/upstream | wc -l
118
```

消费面（grep 实测）：`grep -rlE "geekidos-linux|wt/nt36536|qcom-linux-sdm670|phoc-work|ext-repos" patches/upstream/*/SENT.md reports TASKS/UPSTREAM.md`
命中 20+ 个 reports（upstream-watch/style-remediation/merge-candidates 等）——下游树与参考树在
报告中广泛引用，**不能直接删**，删除需走 out-archive + 引用清理。

## Verify 原始输出

```
$ python3 scripts/repo-boundary-check.py --check
checked 51 rows, 0 failures
rc=0
$ python3 scripts/repo-boundary-check.py --selftest
ok(阴性1 路径不存在 => 路径不存在: no/such/path)
ok(阴性2 head 改错 => HEAD 不一致: 表=0000000000000000000000000000000000000000 现查=23868db124957fdd1bab5a9a410f18a4a2707fa4 (wt/nt36536-20261201))
ok(阴性3 kind 非法 => 检出)
selftest PASS
rc=0
$ wc -l REPOS.md versions/repo-boundaries.tsv
   75 REPOS.md
   52 versions/repo-boundaries.tsv
  127 total
```

## 残留风险 / 待办

- `build/mobian-mr-20261129/qcom-linux`：remote 指我方 salsa fork 但 HEAD 解析失败（可能空克隆/浅仓），kind 标 `fork-clone-broken`，待复验。
- `external/phoc-work/phoc` 非 git，来源不明（疑为某次解包残留），删除前建议人工确认无独有改动。
- iio-sensor-proxy 尚无源码树；stevia/gmobile 的 MR 落点在 `build/sync-notes-*.md` 有记录，本报告未逐条核对 MR 号。
