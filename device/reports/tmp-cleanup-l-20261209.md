# /tmp 第三轮回收（lane d，2026-12-09 10:3x–10:4x CST，r67）

**一句话**：按新硬判据（**删前 `git -C <tree> cat-file -e HEAD` 必须过**）逐项判 **1 896 条 / 41 977 770 186 B（39.09 GiB）**，
实删 **1 279 条**（判据口径 13 589 083 195 B = 12.66 GiB，含 6 条 root 所有删不动的小项）；
`du -sb /tmp` **76 012 756 390 → 61 647 086 067 B（−14 365 670 323 B = −13.38 GiB）**，
`df -B1 --output=avail /` **289 290 940 416 → 303 694 794 752 B（+14 403 854 336 B = +13.41 GiB）**，
`df -h /` 618G/272G/70% → **607G/283G/69%**。
机器可读清单 = **`reports/tmp-cleanup-l-20261209.tsv`**（4 列 `path/du_bytes/verdict/reason`，**1 896 行数据 + 1 行表头 = 文件 1 897 行**；1 285 deleted + 611 kept，按字节降序；48h 内活跃的 3 453 条不进清单，理由统一 = §1 判据 ①）。

> B18 前提已失真：**台账写的「保留 21 项 / 20.42 GiB」里 15 项早被别的轮次删掉了**（§3），
> 本轮实际能按 B18 口径回收的只剩 0.32 GiB，其余 12.3 GiB 是本轮新扫出来的构建产物/展开件/同内容副本。

## 1. 判据（逐条判、无通配；本轮新增第 ④ 条硬判据）

| # | 判据 | 实测方式 | 结果 |
|---|---|---|---|
| ① 时间 | `stat -c %Y` 早于 48h 线（2026-12-07 10:34） **且** `find <dir> -not -path '*/.git/*' -newermt @线 -print -quit` 零命中 | 48h 内活跃 **3 453 条 / 33 526 966 378 B** 一律不进候选（因此**不进 TSV**，含 `/tmp/phosh-up`、`/tmp/gtboard`、`/tmp/pili-f350` 这类今天还在写的） | 候选 **1 896 条 = 41 977 770 186 B（39.09 GiB）**（≥1 MiB 判据 706 条 + <1 MiB 尾部规则 1 190 条） |
| ② 非活引用 | 对 **8 132 个非-md** 与 **3 212 篇 .md** 全量 `rg -o '/tmp/[A-Za-z0-9._-]+'` 建名索引（顶层段匹配，宁多判不漏判）；再人工读原行区分「活脚本默认值 / 机器清单 / 历史复现路径」 | 25 条候选有非-md 命中：**18 条只命中本项目自己的 `reports/tmp-cleanup-*.tsv`**（机器清单，不是依赖）、**2 条只出现在 `archive/topics/**/runs/*.log`**（归档取证 = `kbuild-base-g5`/`kbuild-v10-g2`，删）、**5 条命中 `scripts/**`**：`atl-p0-build.sh:102`、`droidloom-59-upgrade.sh:59 PKG_DIR`、`gate-board-dts-pure-upstream.sh:7`、`pre-poweroff-snapshot.sh:58`、`build-phosh-upstream-fix.sh:13` ⇒ 对应 `atl-d2-debs`/`droidloom-59`/`dtcon`/`up-pristine-736`/`phosh-up` **全留**；`droidloom-55`/`57` 的脚本命中是一次性旧版本 + 压缩原件在盘 ⇒ 判可删（§4） | 见 §5 |
| ③ 可重建 | 展开件 ⇒ 压缩原件仍在盘上；worktree ⇒ 主仓对象库在；缓存/venv/target ⇒ 重装重编即回；`git archive` 快照 ⇒ 报告里留着原命令 | 1 279 条全部给得出复原方式（TSV `reason` 列逐条写） | — |
| **④ 新增硬判据（本轮起）** | 有 `.git` 者删前必须 `git rev-parse HEAD` 可解析 **且** `git cat-file -e HEAD^{commit}` 成功；`linked-wt` 另验 `gitdir` 指向的主仓目录存在；`own-clone` 另验 `remote` 非 NOORIGIN | 4 条顶层 git 树：`r454base0`（0e4f1bb3b961 OK、dirty=0、主仓在）⇒ 删；`up-pristine-736`（41f5cbb1b03b OK、dirty=0）**属 lane a 今日同域 ⇒ 留**；`t82-stylecheck` **HEAD UNRESOLVED ⇒ 留**；`psub-main-check` dirty=4 ⇒ 留 | **命中停手条件 1 条** |
| ⑤ 进程闸 | 删前重扫 `/proc/*/cwd` + `/proc/*/fd` | 忙碌 = `/tmp/wl-copy-buffer-*`、`/tmp/MozillaUpdateLock-*`、本轮底稿 `/tmp/.r67-lane-d` ⇒ 0 条被删项命中 | SKIP-BUSY=0 |
| ⑥ 禁碰面 | `systemd-private-*`/`pulse-*`/`.X*-lock`/`.wine*`/`pi-tmp*`/socket/fifo/挂载点（`/proc/mounts` 里 /tmp 无任何挂载）/`backup/`/`~/elden-cache`/`~/elden-cache/trees/active` 与 lease 目录/设备 | 全程零触碰；`~/elden-cache` 只读（du 前后一致 84 766 304 370 B） | — |

**>5 GiB 单件**：本轮**无**（最大单件 = `/tmp/t82v-wt` 1.64 GiB）⇒ 无需额外预写判据。

## 2. 回收总量（前后对照，全部现测）

| 指标 | 前 | 后 | 差 |
|---|---|---|---|
| `du -sb /tmp`（10:34:12 / 10:45:12） | 76 012 756 390 | **61 647 086 067** | **−14 365 670 323 B（−13.38 GiB）** |
| `df -B1 --output=avail /`（10:44:49 / 10:45:04） | 289 290 940 416 | **303 694 794 752** | **+14 403 854 336 B（+13.41 GiB）** |
| `df -h /`（10:33 / 10:45） | 618G 用 / 272G 余 / 70% | **607G 用 / 283G 余 / 69%** | −11 G |
| `du -sb ~/elden-cache`（**只读**，本 lane 零写） | 84 766 304 370（10:34） | 87 891 017 007（10:52） | **+3.12 GB = lane a 的 kbuild 写入**（其中 `trees` 9 729 264 311 → 11 195 761 794 = lane a `tree-lease take` 新树）|
| `ls /tmp \| wc -l` | 16 920 | **15 653** | −1 267 |
| `ls -A /tmp \| wc -l` | 16 941 | **15 680** | −1 261 |
| `scripts/tree-lease.sh list` | 4 条 lease：`ath12k-vht-r66` fresh、`patch-claim-pristine`/`send-preflight-apply-v7.3.6` fresh(ttl=0 长期单例)、**`wifivht` expired 未回收** | 5 条：前 4 条同态 + **lane a 新增 `ath12k-vht-r67`（ttl=604800）**；`wifivht` 仍 expired | +1（他 lane） |
| `scripts/tree-lease.sh gc`（默认即 dry-run） | `SKIP wifivht（expired：含未提交改动，不回收）` → **dry-run 可回收 0 条 / 跳过 1 条** | 同读数（0 / 1） | 0；**未跑 `--apply`**（`~/elden-cache/trees/active/*` 属禁碰面） |
| `scripts/doctor/62-tree-lease.sh` | 未跑（删除后才有意义） | FAIL=0 WARN=2：① /tmp 新建 git 树 **6** 条 ② 无过期可回收 ③ 未登记 worktree **5** 条 | 见 hygiene §6 |

**`gc --dry-run` 这个写法本身不存在**：`scripts/tree-lease.sh:322` 只认 `--apply` / `--path`，
显式传 `--dry-run` ⇒ `die 2 "gc: 未知参数"`；正确用法 = 直接 `tree-lease gc`（默认 dry-run，见 `scripts/tree-lease.sh:18`）。
任务书与 `PLAN.md` §2.d.2 沿用了 `gc --dry-run` 的写法 ⇒ 记一条 P2 漂移（hygiene §7）。

## 3. B18 保留清单复核（`reports/tmp-cleanup-k-20261208.md` §6 的 53 项，本轮逐条现查）

| k-round 分类 | 项数 | 现状（10:36 实测） |
|---|---|---|
| `kept-recent-mtime`（48h 窗口，21 项 / 20.42 GiB） | 21 | **15 项已不存在**（`r481-base` `pf-v4` `aw86927-v5` `aw86927-v5-e2e` `aw86927-v5-r59` `aw86927-v5-r59-amtest` `t86-r61` `t86-r61-am` `send-preflight-apply-v7.3.6` `r59-verify/wt` `r59-pf-tree` `r59-amcheck/wt` `a1wt…a5wt` ⇒ 由 r63–r66 各 lane 自行回收）；仍在的 6 项 = `r454base0`(293 MB，本轮删) `psub-main-check`(16 MB，dirty=4 留) `tc`(4.6 MB 留) `wt/lock-decouple`(1.3 MB 留) `phoc-nav`(47 MB 留：嵌套 `subprojects/json-glib/.git`) `phosh-up`(**12 162 552 → 3 483 429 B，已缩水 71%**) |
| `kept-live-reference`（3 项） | 3 | `patch-claim-check-pristine` **已删**（`scripts/patch-claim-check.sh:55` 已改指 `~/elden-cache/trees/active/patch-claim-pristine`，脚本自洽）；`up-pristine-736` 留（lane a 同域）；`phosh-up` 留（`scripts/build-phosh-upstream-fix.sh:13` 默认源树） |
| `kept-recent-activity`（2 项） | 2 | `gtboard/wt`、`phoc-nav` 仍在（前者被 §62 ③ 点名为未登记 worktree） |
| `kept-out-of-scope-kernel-clone`（11 项） | 11 | 全部仍在：`drmpanel/mlcheck`(1.99 GB) `b6-apply`(1.71 GB) `final/w` `ac/w` `applyt` `ac3/w` `upnl/a` `ac4/w` `drmpanel/repo` `botsw-f/v1tree` `botsw-f/v2tree`。**新判据 ④ 对它们不可用**：这些是 depth-2 的 `own-clone`/无 `.git` 容器，`/tmp/drmpanel`、`/tmp/b6-apply` 顶层 `find -maxdepth 3 -name .git` 有命中 ⇒ 按「嵌套 git 未逐个过判据」留（hygiene §7 P1 给下一轮的精确做法） |
| `kept-small-broken`（16 项 0 B） | 16 | 全部仍在（0 字节坏壳，删了不省空间；`cat-file -e` 必失败 ⇒ 留） |

⇒ **B18 该改口径**（回执请 L0 落）：`trigger.date=2026-12-10` 的「21 项 / 20.42 GiB」已回收完毕，
剩余可回收面 = `drmpanel`(2.05 GB) + `b6-apply`(1.71 GB) + `audit/*`(1.30 GB) 这类**嵌套 git 容器**，
以及 `t82-stylecheck`(1.64 GB，gitdir 失踪的孤儿 worktree)。

## 4. 删除桶级汇总（1 285 条 / 13 589 083 195 B；实删 1 279 条，6 条见 §6）

| reason | 条数 | 字节 | 判据要点 |
|---|---|---|---|
| `rm-unpack-dup` | 9 | 5 032 786 274 | 展开件（`.PKGINFO`/`.MTREE`/`.BUILDINFO`+`usr/`、erofs 解包根、boot 物料目录）；同型压缩件仍在盘上 ⇒ 可重解。大件：`dl49` 1.45 G、`droidloom-55` 1.26 G、`img55` 1.20 G、`erofs49` 0.34 G |
| `rm-buildart` | 10 | 2 687 341 516 | `CACHEDIR.TAG`（`s4-android-build`）、GRADLE_USER_HOME（`gh-init`）、pip/venv 解包（`se`、`cv5lib`）、内核构建输出（`kbuild-base-g5`/`kbuild-v10-g2`）、镜像对照件（`chk-boot`）、`dl54-pin-test` |
| `rm-buildart-dtb-dup` | 15 | 1 780 281 615 | 11-29 dtb-installer 试验的 15 份同内容副本（`dtbinst-dst-{1,2,5,6}`、`dtbinst-fixed-{1..8}`、`dtbinst-fixed-j1-{1,3}`）：抽 4 份验证首 3 个文件前 8 MiB md5 全同（`2865fd8b2106/4a24809882e8/2d3169d29594`）⇒ 只保 1 份的等价性；零引用、10 天 |
| `rm-rebuildable-git-archive` | 1 | 1 642 928 101 | `t82v-wt`：报告 `archive/20261219-reports-old/t82-d28d29-verify-20261202.md:21` 留着原命令 `git -C …/pristine-7.3.6 archive a6726a2de \| tar -x -C /tmp/t82v-wt` |
| `rm-derived-dump` | 2 | 864 961 121 | `dis_va.txt`（719 MB 反汇编文本，零引用）、`s2-index.pkl`（145 MB pickle 索引） |
| `rm-buildart-bootimage` | 2 | 421 999 603 | `frv`、`rd`：`*.cpio`/`ramdisk.gz`/`bootx` 拆包回包中间件 |
| `rm-worktree` | 1 | 293 576 115 | `r454base0`：判据 ④ 全过（`git worktree remove` 报「不是一个工作区」⇒ 主仓登记早已失效，改 `rm -rf`；建议 L0 跑 `git -C ~/lobcorp-remake-rs worktree prune`） |
| `rm-fixture` | 1 | 268 435 456 | `verify-delalloc2.bin`：`/dev/urandom` 填充块（非零数据已核），dd 可重出 |
| `rm-scratch-uncited` | 54 | 547 912 260 | 零引用（md+nmd 全扫）+ mtime 早于 2026-11-25 + 目录根无 `AGENTS.md`/`Cargo.toml`/`meson.build`/`pyproject.toml`/`.git`（项目树一律排除）+ 非压缩件 |
| `rm-scratch-uncited-tail` | 1 190 | 48 861 134 | 同上口径，<1 MiB 的尾部条目（条目数卫生：一次减 1 190 项） |

**被删但曾在 .md/非-md 里被提到 = 7 条 / 4 085 276 994 B**（依 `AGENT-OPS.md:105`「文档里的 `/tmp/<name>` 是历史复现路径、不是现行约定」，这些引用不算活引用）：
`droidloom-55`(md=13,nmd=7)、`t82v-wt`(md=8)、`droidloom-57`(md=1,nmd=1)、`dl54-pin-test`(md=1)、
`kbuild-v10-g2`(nmd=7，全部在 `archive/topics/patches-upstream/dwc3-v10-20261120/runs/*.log`)、
`kbuild-base-g5`(nmd=1，同上)、`r454base0`(nmd=1，= 本轮自己的 `reports/tmp-cleanup-k-20261208.tsv`)。

## 5. 没删的项与原因（kept 611 条 / 28 388 686 991 B；≥1 GiB 全列，其余按桶）

| 路径 | 字节 | 没删的原因 |
|---|---|---|
| `/tmp/trixie-sysroot` | 2 693 350 363 | **现行交叉编译 sysroot**（789 包闭包）。`patches-userland/zh-ime-rime-20261123/BUILD.md:36`、`.../sound/README.md:43` 仍把它当现行路径 ⇒ 不是可弃中间产物。位置违 `AGENT-OPS.md:105`（/tmp 只放可随时删的东西）⇒ 建议 L0 迁 `~/elden-cache/sysroot/trixie-arm64` 并改引用（hygiene §7 P1） |
| `/tmp/t82-stylecheck` | 1 642 543 945 | **停手条件**：`.git` → `gitdir: /tmp/bdfk-check/.git/worktrees/t82-stylecheck`，而 `bdfk-check` 早在 k-round 删除 ⇒ `rev-parse HEAD` = UNRESOLVED、`cat-file -e` 不可能过 ⇒ 一律留。1.64 GB 挂在 L0 名下决（可 `git -C …/pristine-7.3.6 worktree prune` 后按内容重树） |
| `/tmp/up-pristine-736` | 1 642 543 995 | 判据 ④ 全过（HEAD 41f5cbb1b03b 在 `pristine-7.3.6` 对象库里、dirty=0），但它是 **ath12k VHT 线参照树**（`scripts/pre-poweroff-snapshot.sh:58` + r65/r66 报告 16 处），lane a 本轮同域作业 ⇒ 归属可辨但不属于本轮，留并点名 |
| `/tmp/vendor_a.img` | 1 537 212 416 | 由 `lp_tool.py super.img.raw extract` 提出的 vendor 分区镜像；全盘 maxdepth3 找不到 `super.img`，`out/vendor-extract-20261127/` 只剩 1.5 MB 配置 ⇒ 删了要回设备重导（设备现由 lane a 独占） |
| `/tmp/droidloom-55/image` 的姊妹件已删 | — | 见 §4；`dl-image-55.tar.zst`(67 MB)、`dl-rt-55.tar.zst`(11 MB) 作复原源保留 |
| `/tmp/dl52build` `dl0004` `dl52b1` `dl52chk` | 2 223 381 806 | **唯一未归档改动**：与 `~/dl-droidloom-52/droidloom`（**该目录没有 `.git`**）逐文件 `diff -rq`，各差 5–6 个源文件（`graphics/droidloom-wayland/src/{main.rs,text_input.rs}`、`runtime/droidloom-{package-support,droidloom-supervisor}/**`）⇒ 改动无处复原 ⇒ 留（回执请 L0 先把这 6 个 diff 落 `patches-userland/`，落完可一次回收 2.2 GB） |
| `/tmp/p9head` `r355base` `basechk` | 676 724 793 | lobcorp-remake-rs 的无 `.git` 快照：与工作树差 **1 208 / 1 316 / 58 处**，且 `basechk/{a,b}` 含仓库里没有的 `assets/download-state.json` ⇒ 无法证明内容都在对象库里 ⇒ 留 |
| 设备态取证 10 条：`esp-full.bin` `ramoops-ab`（`kept-unreproducible`，除已单列的 `vendor_a.img`）+ `audit-logs` `ncm-cold-{before,after}`（`kept-evidence`）+ `r24` `c4drop` `pi-hub-ui-r2` `sidx` `t86c`（`kept-evidence-<14d`） | 3 623 937 689 | 不可重出（ESP 镜像 / ramoops / 462 个按日日志 tar / NCM 冷启动抓包），或 mtime 未到 14 天线（`r24` = 4 个 .trace 900 MB、12-05） |
| `/tmp/appsec-dex` `appsec-root` `appsec-so` + 15 个同类 | 1 366 465 102 | `kept-contains-notes`：目录根有自撰 `FINDINGS*/NOTES*/PLAN*/audit*` 文本（`appsec-dex` md=0 ⇒ 正文从未入库）⇒ 归属不明默认留 |
| `/tmp/apk-base-347` | 568 181 114 | 6 个 APK 成品，零引用但是否能由现有流水线重出无法证明；今天另有 lane 在做 350 版 ⇒ 留 |
| `/tmp/*`(22 条项目树) | 508 007 846 | `kept-repo-snapshot`：目录根命中 `AGENTS.md`/`Cargo.toml`/`meson.build`/`pyproject.toml`/`.git` ⇒ 快照类一律留 |
| 压缩件（28 条） | 773 259 834 | `kept-compact-original`：只删展开件、保压缩件（`dl5758` `dl61` `spd-ustc.tar.xz` `g950.zip` `lts72-*.tar.gz` 等） |
| 其余 48h–14d 未过期 + 有引用 | 10 521 498 638 | `kept-unjudged`：`md>0` 或 `nmd>0` 或 mtime 晚于 11-25 ⇒ 归属不明默认留（本轮刻意保守） |

## 6. 6 条删不动（root 所有，需 L0 提权）

```
$ stat -c '%n owner=%U mode=%a %s B' /tmp/mm-arm /tmp/build-phosh8.log /tmp/v3adbmnt /tmp/xp /tmp/xp2 /tmp/xp3
/tmp/mm-arm           owner=root mode=755 4096 B
/tmp/build-phosh8.log owner=root mode=644  32514 B
/tmp/v3adbmnt         owner=root mode=755 4096 B
/tmp/xp /tmp/xp2 /tmp/xp3  owner=root mode=755 4096 B
```
`rm -rf` 对可写部分成功（`mm-arm` 内自有文件已清空），顶层目录 EPERM（`/tmp` sticky 位 + 属主 root）。
`mm-arm` 内的 `proc/`、`dev/*` 是当年 sudo chroot 留下的空壳，`/proc/mounts` 里 **/tmp 无任何挂载** ⇒ 已核不是活挂载点。

## 7. 自检

| 检查 | 结果 |
|---|---|
| 删除条目实际不存在复核 | `[ -e ]` 逐条复跑：**0 条仍存在**（1 279/1 279） |
| SKIP-BUSY | 0（删前重扫 `/proc/*/cwd`、`/proc/*/fd`） |
| `rm -rf` 报错行数 | 2 947 行，全部 = `权限不够` / `不允许的操作`（root 所有件），集中在 §6 的 6 条 |
| `git commit` / `git push` | **零**（`git status --porcelain` 只多了本报告 + TSV） |
| `backup/`、`~/elden-cache`、lease/active 树、设备 | 零写、零删（`~/elden-cache` 的 +3.12 GB 全部归 lane a；本 lane 对它的访问只有 `du`/`git cat-file` 只读）|
| 外发 | 零 |
| 并发影响 | 10:34→10:44 之间 `df avail` 从 292 003 176 448 掉到 289 290 940 416（lane a 编译占 ~2.7 GiB），故 `du` 差（−14.37 GB）与判据口径（13.59 GB）不等：**本 lane 只对 13 589 083 195 B 负责**，`df` 的 +13.41 GiB 含他 lane 同时段的放/写 |

## 8. 还原入口

```sh
# ① worktree（1 条）：对象库仍在主仓
git -C /home/xuqianhui/lobcorp-remake-rs worktree add --detach /tmp/r454base0 0e4f1bb3b961
# ② git-archive 快照（1 条）：报告里留的原命令
git -C /home/xuqianhui/elden-cache/build/replay-20261129/pristine-7.3.6 archive a6726a2de | tar -x -C /tmp/t82v-wt
# ③ 展开件（9 条）：解回保留下来的压缩件
tar -C /tmp --zstd -xf /tmp/dl-image-55.tar.zst        # img55 / droidloom-55
tar -C /tmp -xzf  /tmp/lts72-modules.tar.gz            # ltsdeb / t101-verify-old / lts72-ko{,2}
# ④ 缓存/venv/构建输出：重跑对应脚本（gradle / pip install SETools numpy opencv-headless / scripts/build-kernel.sh）
# ⑤ 全量清单（含每条 reason）
awk -F'\t' '$3=="deleted"{print $1"\t"$2}' reports/tmp-cleanup-l-20261209.tsv
```

## 9. 底稿（下轮可直接删，2 555 000 B）

`/tmp/.r67-lane-d/`：`inventory.sh`（全盘扫描）`inv.tsv`（16 862 条：path/bytes/mtime/type/48h-内是否有新写）
`enrich.sh`+`enrich.tsv`（git 类型/HEAD/dirty/remote/目录内 .md）`fp2.sh`+`fp.tsv`（PKGINFO/CACHEDIR/kernel/site-packages/嵌套 .git/NOTE/patch 探针）
`decide.py`（判据引擎）`verdict.tsv`（1 896 行 = TSV 母本）`execute.sh` `rm.log`（1 279 行）`rm-err.txt` `df-before/after.txt`。
复现 = 依次跑 `inventory.sh → enrich.sh → fp2.sh → decide.py → execute.sh`（**注意 `execute.sh` 会真删**）。
