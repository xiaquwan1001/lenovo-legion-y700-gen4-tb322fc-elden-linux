# REPOS.md — 上游化子仓库/子树边界（唯一入口）

机检台账 = `versions/repo-boundaries.tsv`，校验 = `python3 scripts/repo-boundary-check.py --check`。
核心事实：**`linux/` 与 `geekidos-linux/` 是同一个树**（前者是后者的 symlink，后者是
`/home/xuqianhui/elden-cache/src/geekidos-linux` 的 symlink，du 实测 7.7G 只有一份）。

> **目录归并**：所有内核补丁/config 实体在 `kernel/patches/`（`patches` 为兼容 symlink）；所有工具脚本在 `scripts/`（`scripts/tools/`、`scripts/probes/`；旧 `tools`/`probes` 为兼容 symlink）。

## (a) 内核补丁面

- **pristine 基线**：`build/elden-tree`（→ `~/elden-cache/build/elden-tree`，remote
  `https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git`）。**只读**，供 diff 基线。
- **下游 payload（我方开发树）**：`geekidos-linux/`（= `linux/` symlink，勿再用 `linux/` 引用）。
  remote `gh443 ssh://git@ssh.github.com:443/GEEKiDoS/linux`（另有 mainline/stable/torvalds
  备用 remote），分支 `elden-archive/v7.2-elden`。**可写（这是发补丁前的工作树）**。
  判据：`git -C geekidos-linux remote -v; git -C geekidos-linux rev-parse HEAD`。
- **patches/upstream/**：纯文本补丁系列 + SENT.md 台账，对应上树的逐系列
  topic 分支；**可写**，由 `SEND-TEMPLATE.sh`/`send-approval.sh` 消费。
- **参考下游树（只读）**：`external/qcom-linux-sdm670-7.3`（Mobian
  `salsa.debian.org/Mobian-team/devices/kernels/qcom-linux.git`）；
  `build/mobian-mr-20261129/qcom-linux`（我方 fork，无 checkout，待复验）。
- **历史 fork（只读留档）**：`Y700-elden-linux` → `~/elden-cache/src/Y700-elden-linux`
  （`github.com/xiaobai-Lethe/Y700-elden-linux`）。

## (b) 用户态上游面

| 组件 | 源码树 | 备注 |
|---|---|---|
| phoc | `build/phoc-mr-20261128`（remote `gitlab.gnome.org/World/Phosh/phoc.git`） | edge-swipe MR 工作区 |
| phoc（IME 线） | `build/sync-phoc-20261129`（phoc.git） | sync 面工作区 |
| phosh | `build/sync-phosh-20261129`（phosh.git）；同 HEAD 的 `build/phosh-appmenu-20261130-src` | appmenu 线 |
| stevia | `build/sync-stevia-20261129`（`gitlab.gnome.org/World/Phosh/stevia.git`） | |
| gmobile | `build/sync-gmobile-20261129`（`gitlab.gnome.org/World/Phosh/gmobile.git`） | |
| phosh-osk-stub | `build/sync-osk-stub-20261129`（`gitlab.gnome.org/guidog/phosh-osk-stub.git`） | |
| droidloom | `build/sync-droidloom-20261129` 与 `build/droidloom-54-src`（`github.com/denialwm/droidloom`） | 两处同 HEAD，按 G2 主路线保留 54-src |
| iio-sensor-proxy | **未发现独立源码树**（fastrpc-sensorspd-test 是内核侧 sensor 线） | 待立项时再建 |

- 非 git 的 debian 打包/快照（只读、可重建）：`build/phoc-src-0.58.0`、`build/phoc-src-0.59~rc1`、
  `build/phosh-src-0.58.0`、`build/pms-0.55.0`、`build/pms-0.59.0`、`build/pms-0.59.0-dl`、
  `build/droidloom-51-src`、`build/droidloom-52-src`、`build/droidloom-54-pkgs`、`build/phoc046-edge-swipe`
  （无 origin，是 phoc 打包基）。
- `patches-userland/`：用户态补丁 + README，**可写**，与上表各树配套。

## (c) 研究/一次性面

- `wt/t84-rotation-suggest`：**源码快照（无 `.git`）** = `phosh-0.58.0/` 拷贝 + `tests/`；
  `scripts/rotate-suggest-test.sh` 硬编码本路径。还原命令见 `backup/wt-archive-20261208/`。
- `build/mesa-a830-26.1.6`、`build/grub-arm64`、`build/uefi-woa-prep`、`build/voice-20261129`、
  `build/replay-20261129`、`build/tools`：构建产物/工具，**可弃可重建**，删除前按项目规则走 out-archive/bundle 流程。
- `external/`：`alpine-sysroot`、`lc-cross`、`mesa-out`、`aosp-vndk33`（均非 git，构建依赖，
  不可随手删——sysroot/cross 是编译前提）；`ext-repos/{LTBox, sunuefi, mu-dodge}` = 参考仓，**只读**。

## 谁可改 / 谁只读（速查）

- 可写：`geekidos-linux/`、`patches/upstream/*`、`patches-userland/*`、`build/sync-*`、
  `build/phoc-mr-20261128`、`build/droidloom-54-src`、`wt/t84-rotation-suggest`。
- 只读：`build/elden-tree`、`external/qcom-linux-sdm670-7.3`、`Y700-elden-linux`、
  `external/ext-repos/*`。
- 待确认后删：`external/phoc-work`、各 `build/*-src` 快照（确认 deb 可重建后）。
