# REPOS.md — 上游化子仓库/子树边界（唯一入口）

生成：2026-12-01（lane b1c43a10，全实测）。机检台账 = `versions/repo-boundaries.tsv`，
校验 = `python3 scripts/repo-boundary-check.py --check`（`--update` 可重写 head 列）。
核心事实：**`linux/` 与 `geekidos-linux/` 是同一个树**（前者是后者的 symlink，后者又是
`/home/xuqianhui/elden-cache/src/geekidos-linux` 的 symlink，du 实测 7.7G 只有一份）。

## (a) 内核补丁面

- **pristine 基线**：`build/elden-tree`（→ `~/elden-cache/build/elden-tree`，remote
  `https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git`，detached
  `aebb7274476403040d582c61478df8f4a7bf9cd3`）。**只读**，供 diff 基线；其 worktree：
  `build/g7-tree`、`build/g7a-tree`（同一 HEAD；**2026-12-15 r105 已归档删除**，bundle/脏树在 `backup/cache-r105-20261215/`，账 = `reports/cache-cleanup-r105-20261215.md`）。
- **下游 payload（我方开发树）**：`geekidos-linux/`（= `linux/` symlink，勿再用 `linux/` 引用）。
  remote `gh443 ssh://git@ssh.github.com:443/GEEKiDoS/linux`（另有 mainline/stable/torvalds
  备用 remote），分支 `elden-archive/v7.2-elden`，HEAD `44137cb4e92976dcb9d914c0a581159f616f3c81`。
  **可写（这是发补丁前的工作树）**。判据：`git -C geekidos-linux remote -v; git -C geekidos-linux rev-parse HEAD`。
- **patches/upstream/（118 个系列目录）**：纯文本补丁系列 + SENT.md 台账，对应上树的逐系列
  topic 分支；**可写**，由 `SEND-TEMPLATE.sh`/`send-approval.sh` 消费。谁在用：grep 实测
  reports/ 与 TASKS 内大量引用（见 archive/20261219-reports-old/repo-boundary-map-20261201.md）。
- **内核 worktree（一次性 topic 面，**2026-12-08 已全部回收**）**：
  退役清单（每条含 HEAD sha、dirty.diff、还原命令）= `backup/wt-archive-20261208/<name>/MANIFEST.md`；
  回收动作 = `git -C ~/elden-cache/src/geekidos-linux worktree remove --force` 或 `rm -rf`（无 `.git` 的快照）。
  - `wt/nt36536-20261201`（`13713f7651075`，clean）· `wt/fastrpc-sensorspd-test`（`4da9a8b69fc85`，dirty 2 件已存档）
  - `wt/linux-7.4-rc3`（599M 裸残留）· `wt/linux-gs-7.4-rc3`（17M 裸残留）· `wt/dts-delta-g4-20261206`
  - 仍在用：`build/daily`（`4da9a8b`）—— gitdir 指向同一主仓，构建面不回收；`build/g7b-vk185` 的 prunable 登记已 2026-12-15 prune。
  - 判据（现查）：`git -C ~/elden-cache/src/geekidos-linux worktree list` 不再列出 `wt/` 项；
    边界账 `versions/repo-boundaries.tsv` 已同步（2026-12-15：37 行 / 0 failures）。
- **参考下游树（只读）**：`external/qcom-linux-sdm670-7.3`（Mobian
  `salsa.debian.org/Mobian-team/devices/kernels/qcom-linux.git`，detached `3c1fc08f…`）；
  `build/mobian-mr-20261129/qcom-linux`（指向 `git@salsa.debian.org:xuqianhui/qcom-linux.git`
  我方 fork，但无 checkout，HEAD 解析失败——待复验）。
- **历史 fork（只读留档）**：`Y700-elden-linux` → `~/elden-cache/src/Y700-elden-linux`
  （`github.com/xiaobai-Lethe/Y700-elden-linux`，master `fcfdfba5868a4e621310ecd01cfd81b5cf510400`，28M）。

## (b) 用户态上游面

| 组件 | 源码树 | HEAD（现查） | MR 落点/备注 |
|---|---|---|---|
| phoc | `build/phoc-mr-20261128`（remote `gitlab.gnome.org/World/Phosh/phoc.git`，wip/edge-swipe-back `180951e09a2b308cac793aec587a9dfa2a70d894`） | 同左 | edge-swipe MR 工作区；worktree `build/phoc-baseline-20261129`（`bee85fda…`） |
| phoc（IME 线） | `build/sync-phoc-20261129`（phoc.git，ime-popup-t28 `5cc9041dc3b3a034809b22b0e365d6ae0b8a046a`） | 同左 | sync 面工作区 |
| phosh | `build/sync-phosh-20261129`（phosh.git，`d587ead710b22c3f318df60ac457f44684ae0493`）；同 HEAD 的 `build/phosh-appmenu-20261130-src` | 同左 | appmenu 线 |
| stevia | `build/sync-stevia-20261129`（`gitlab.gnome.org/World/Phosh/stevia.git`，`533a9b33ea405ef471786a99578bc0ff297a6c79`） | 同左 | |
| gmobile | `build/sync-gmobile-20261129`（`gitlab.gnome.org/World/Phosh/gmobile.git`，`ee063f756afe51498801863412762a525fa552e0`） | 同左 | |
| phosh-osk-stub | `build/sync-osk-stub-20261129`（`gitlab.gnome.org/guidog/phosh-osk-stub.git`，`810aba74e86109f08f34af6d32632ac4d6eaaeda`） | 同左 | |
| droidloom | `build/sync-droidloom-20261129` 与 `build/droidloom-54-src`（`github.com/denialwm/droidloom`，main `bb527c6f4d8d615cca2eab7321d3ab73a2db5bc1`） | 同左 | 两处同 HEAD，按 G2 主路线保留 54-src |
| iio-sensor-proxy | **未发现独立源码树**（fastrpc-sensorspd-test 是内核侧 sensor 线） | — | 待立项时再建 |

- 非 git 的 debian 打包/快照（只读、可重建）：`build/phoc-src-0.58.0`、`build/phoc-src-0.59~rc1`、
  `build/phosh-src-0.58.0`、`build/pms-0.55.0`、`build/pms-0.59.0`、`build/pms-0.59.0-dl`、
  `build/droidloom-51-src`、`build/droidloom-52-src`、`build/droidloom-54-pkgs`、`build/phoc046-edge-swipe`
  （master `791b56249308c262bcf695491137de9a2f8bfd6c`，无 origin，是 phoc 打包基）。
- `external/phoc-work/phoc`：**非 git 仓库**（rev-parse 报「不是 Git 仓库」），旧工作残留，可弃。
- `patches-userland/`：用户态补丁 + README，**可写**，与上表各树配套。

## (c) 研究/一次性面

- `wt/t84-rotation-suggest`：**源码快照（无 `.git`）** = `phosh-0.58.0/` 拷贝 + `tests/`（T84 rotation-suggestion 的
  WIP 树）；`scripts/rotate-suggest-test.sh` 硬编码本路径。2026-12-08 回收时整树归档为
  `backup/wt-archive-20261208/t84-rotation-suggest/tree.tar.zst`（1394 项），同日按该件还原回位（14 MB）。
  还原命令：`tar --zstd -xf backup/wt-archive-20261208/t84-rotation-suggest/tree.tar.zst -C wt`。
- `build/mesa-a830-26.1.6`（mesa 交叉构建产物，非 git）、`build/grub-arm64`、`build/uefi-woa-prep`、
  `build/voice-20261129`、`build/replay-20261129`（deb/复现产物）、`build/build`（空）、`build/tools`
  （交叉脚本）：构建产物/工具，**可弃可重建**，删除前按项目规则走 out-archive/bundle 流程。
- `external/`：`alpine-sysroot`、`lc-cross`、`mesa-out`、`aosp-vndk33`（均非 git，构建依赖，
  不可随手删——sysroot/cross 是编译前提）；`ext-repos/{LTBox(LTBox.git main 8f6d141), sunuefi
  (Project-SunUEFI main afe922b), mu-dodge(非 git)}` = 参考仓，**只读**。

## 谁可改 / 谁只读（速查）

- 可写：`geekidos-linux/`、`patches/upstream/*`、`patches-userland/*`、`build/sync-*`、
  `build/phoc-mr-20261128`、`build/droidloom-54-src`、`wt/t84-rotation-suggest`。
- 只读：`build/elden-tree` 及其 worktree、`external/qcom-linux-sdm670-7.3`、`Y700-elden-linux`、
  `external/ext-repos/*`。
- 待确认后删：`wt/linux-7.4-rc3`、`wt/linux-gs-7.4-rc3`、`external/phoc-work`、`build/build`（空）、
  各 `build/*-src` 快照（确认 deb 可重建后）。
