# 2026-12-21 兼容软链清理与服役脚本路径改写（分仓收尾第二批）

**结论**：主题分仓（`995ed7f3e8`）后悬空的仓库外兼容软链与 `~/.config/systemd/user` unit 已清理/重定向；`*/scripts/` 下在役脚本的旧布局路径按实际用途批量改写为新布局，语法检查 0 错、核心入口自检全过；删除 2 个分仓后已死脚本。主提交 `f8d8b0796c`。

## 1. 仓库外/仓库根兼容软链

扫描范围：`~` 下 maxdepth 4（排除 `.cache`/`.local/share`/`.config`/`.rustup`/`.cargo` 等海量目录）、`~/bin`、`~/.local/bin`、`~/.config/systemd/user`、crontab；另查仓库内未跟踪软链。`~/y700-elden/.pi/sessions` 与 `~/.config/pi-hub` 未动。

| 软链 | 处理前目标 | 处理后目标/动作 | 说明 |
|---|---|---|---|
| `~/y700-elden/build` | `/home/xuqianhui/elden-cache/build` | **删除** | 仓库根兼容软链；在役脚本中已无裸 `build/` 调用方（`current-tree` 已改 `kernel/cache/build/...`） |
| `~/y700-elden/kernel/geekidos-linux` | `/home/xuqianhui/elden-cache/src/geekidos-linux` | `cache/src/geekidos-linux` | 解耦 `~/elden-cache`，改指规范目标 |
| `~/y700-elden/kernel/Y700-elden-linux` | `/home/xuqianhui/elden-cache/src/Y700-elden-linux` | `cache/src/Y700-elden-linux` | 同上 |
| `~/y700-elden/kernel/linux` | `geekidos-linux` | 未改（解析到 `kernel/cache/src/geekidos-linux`） | 相对软链本已规范 |
| `~/y700-elden/device/external` | `/home/xuqianhui/elden-cache/src/external` | `../kernel/cache/src/external` | 同上 |
| `~/下载/tb322fc` | `/home/xuqianhui/y700-elden/backup/fw/tb322fc-edl`（断链） | `/home/xuqianhui/y700-elden/device/backup/fw/tb322fc-edl` | 10 个在役脚本/文档路径引用已改新布局；软链保留重定向供历史文档 |
| `~/文档/TB322FC_15.10.259` | `/home/xuqianhui/y700-elden/backup/official-rom-15.10.259`（断链） | `/home/xuqianhui/y700-elden/device/backup/official-rom-15.10.259` | 同上 |
| `~/elden-cache` | `/home/xuqianhui/y700-elden/kernel/cache` | **保留**（已指规范目标） | 13 个在役脚本中的 `~/elden-cache` 引用已改写为 `~/y700-elden/kernel/cache`（共 123 处/扫描时点，含数据白名单）；历史 reports/pitfalls 仍引用旧名，故保留兼容并指向规范目标 |

验证：上述软链 `test -e` 全部 OK、无断链；仓库内 `~/y700-elden/kernel/cache/elden-cache`（cache 自指，gitignore 内）保留。
另：`~/bin/elden-apply-recipe` 写死 `~/y700-elden/build/uefi-woa-prep/repos/7-mu-lenovo`（该目标在删软链前即不存在，属既有失效外部脚本），本轮未改，列入残余。

## 2. systemd user 单元（`~/.config/systemd/user`）

全量 grep `y700-elden|scripts/`：命中 3 个 elden unit（pi-hub drop-in `10-extra-session-dirs.conf` 按要求未动）。

| 单元 | 结论 | 结果 |
|---|---|---|
| `elden-ux-probe.service` | 修复 | Description 改 `phosh/scripts/ux-probe.sh --tick`；ExecStart 改 `/usr/bin/env bash /home/xuqianhui/y700-elden/phosh/scripts/ux-probe.sh --tick`；路径 `test -e` OK；timer enabled |
| `elden-mailbox-cleanup.service` | 修复 | ExecStart = `/home/xuqianhui/y700-elden/device/scripts/mailbox-cleanup-weekly.sh`（路径 `test -e` OK）；timer enabled；脚本内 `mkdir -p logs` 同步改 `device/logs` |
| `elden-host-queue.service` + `.timer` | **淘汰停用** | 脚本 `scripts/host-queue.sh` 已在分仓提交 `995ed7f3e8` 删除（备份于 `~/backup/y700-meta-20261221/scripts/host-queue.sh`）；盘点时 unit 文件已不在 user 目录，`systemctl --user is-enabled elden-host-queue.timer` = `not-found`，不再重建；`timers.target.wants` 无残留 |

已执行 `systemctl --user daemon-reload`；其余 user unit 的 ExecStart 路径抽查存在（`docs-health`/`pi-hub` 等均 OK）。

## 3. 服役脚本路径改写

- 范围：八个主题目录下 `*/scripts/**` 的在役脚本/库（含 `device/scripts`、`kernel/build/scripts`、`phosh/scripts`、`atl/scripts`、各 `kernel/<子系统>/scripts`、`droidloom|gaming|ime|waydroid/scripts`）；排除 `reports/archive/reference/out/cache/patches/versions` 内产物。
- 方法：用分仓映射（`git rename` 11628 条）生成旧→新路径字典批量替换；`ROOT/REPO/REPO_ROOT` 的 `dirname/..` 表达式按文件所在深度统一改为指向仓库根（或 `cd` 同步改）；`env-build.sh` 独立计算仓库根、`current-tree` 指向 `kernel/cache/build/replay-20261129/pristine-7.3.6`，`check-abi-config.sh`/`check-modular-config.sh` 的 current-tree 解析改为 `grep -vE '^[[:space:]]*(#|$)'`（原 sed 在 UTF-8 文本上恒空）。
- 统计：**411 个已跟踪文件被改写**（其中 `.sh/.py` 383 个：307 sh + 76 py；其余为 extensionless 脚本、`.c/.service/.conf/.tsv/.txt` 等 28 个；复核实测 411 M + 2 D = 413），另删除 2 个；改动含 `~/elden-cache`→`kernel/cache`、`~/下载/tb322fc`/`~/文档/TB322FC_15.10.259`→`device/backup/...` 的引用改写。
- 关键入口修复抽查：
  - `device/scripts/env-build.sh`：`ROOT` 默认=仓库根、`KDIR` 默认=`current-tree`→`kernel/cache/build/replay-20261129/pristine-7.3.6`；`env-build-slot-selftest.sh` 16/16 PASS。
  - `kernel/build/scripts/build-kernel.sh`：`ROOT` 仓库根、source `device/scripts/env-build.sh`；`--selftest` 4/4 PASS。
  - `kernel/build/scripts/check-modular-config.sh --self-test`：全部通过；无参门禁 PASS（ABI 27 项一致）。
  - `device/scripts/device-ctl`：`--selftest` 100/100 PASS。
  - `kernel/build/scripts/vk-identity.py --selftest`：全部 PASS（沙箱目录同步到 `device/out`、`kernel/build/versions`、`device/versions/offsite-archives.tsv`）。
  - `kernel/build/scripts/kernel-local-ledger.py --selftest`：5/5 PASS。
  - `phosh/scripts/ux-probe.sh --selftest`：PASS。
  - `kernel/upstream/scripts/{mail-sub-check,mail-rcpt-check,upstream-dup-check,mail-ledger-check,style-calibration}.py` `--selftest`/`--self-test`：全 PASS。
  - `kernel/build/scripts/kbuild-sanity.sh`（tracked 符号链）修复为 `../../../device/scripts/guard/build-sanity.sh`（原相对目标断链）。
  - 核心入口干跑：`iterate.sh`/`mod-loop.sh`/`to-fastboot.sh` 无参打印 usage 正常；`env-build.sh` source 后 `ROOT=/home/xuqianhui/y700-elden`、`KDIR=.../kernel/cache/build/replay-20261129/pristine-7.3.6`。

### 3.1 语法检查

- 383 个改动脚本文件（307 `.sh` `bash -n` + 76 `.py` 内存 `compile()`）**全部 0 错**（复核实测；2 个已删文件跳过）。

## 4. 已淘汰脚本清理

| 删除路径 | 依据 |
|---|---|
| `device/scripts/gate-matrix.py` | 依赖 `scripts/check-doctor.sh` 与 `scripts/doctor/*`（均已在分仓提交移出仓库/归档到 `~/backup/y700-meta-20261221`），无在役调用方（仅 `device/versions/scripts-inventory.tsv` 旧清单与历史报告提及） |
| `device/scripts/static-scan.py` | 作用面写死旧根 `scripts/*.sh` 并生成 `scripts/README.md`；分仓后根 `scripts/` 不存在，无在役调用方（仅历史 pitfall/清单提及） |

## 5. 剩余未改旧路径引用（明账）

在役脚本目录（受跟踪 `*/scripts/**` 的 481 个 `.sh/.py`，排除 archive/backup/out/reference/cache/patches/versions/reports/drafts）静态扫描当前剩余旧式相对路径词：**非注释 139 行 / 全部 247 行**（出现次数 161/72/22/7，统计口径见下；复核独立重跑，原记录 104 处不可复现、已作废）：

| 词 | 处数 | 性质 |
|---|---:|---|
| 裸 `scripts/` | 147 行（非注释 75） | 多为注释/usage 文案、上游内核 `scripts/checkpatch.pl`/`get_maintainer.pl`/`scripts/kconfig` 语境；其中功能性待决：`tree-lease.sh`（5，已随分仓移出到备份）、`trial.sh`（3，已移出）；其余为 check-doctor 等提示文案与上游内核 `scripts/` |
| 裸 `patches/` | 71 行（非注释 52） | usage/文档字符串/白名单说明，及 `upstream-blob-drift.sh` 的 `$ROOT/patches/upstream`（旧根 patches 已分散到各主题 `drafts/`） |
| `TASKS/` | 22 行（非注释 9） | 任务板已移出仓库（`~/backup/y700-meta-20261221/TASKS`），仅历史注释/提示引用 |
| `patches-userland/` | 7 行（非注释 3） | 少数注释/文档字符串（如 `osk-retrigger-probe.sh` 注释、`style-calibration.py` 说明） |

- `~/elden-cache` 在脚本目录内已清零（均改 `~/y700-elden/kernel/cache`）；仓库外兼容软链 `~/elden-cache` 保留并指向 `kernel/cache`。
- 复核补充的既有残留（分仓 `995ed7f3e8` 后即失效、本提交未引入）：`$ROOT/reports/*` 4 处（`kernel/display/scripts/q28-por-rounds.sh:28,143`、`kernel/uefi/scripts/uefi-build-variant.sh:22`、`kernel/uefi/scripts/uefi-flashed-trial.sh:78`）、`$ROOT/.githooks` 3 处（`device/scripts/vk-alloc.sh:32-35`），以及 9 个被跟踪 kbuild `.cmd` 产物被误做 `out/→device/out/` 字符串改写（噪声，建议清理归档）。另复核后已停掉卡在 `secret-tool` 的旧 `elden-mailbox-cleanup.service` 并 `systemctl --user reset-failed` 三个残留 failed 单元，两个 timer 仍 active。
- 待决策：`tree-lease.sh` 被上轮分仓按 meta 移出仓库，但 `device/scripts/rambuild.sh`、`kernel/build/scripts/patch-claim-check.sh`、`kernel/upstream/scripts/check-series-selfcontained.sh`、`gate-board-dts-pure-upstream.sh`、`gate-upstream-dtbs.sh` 仍引用它；本轮不改其语义（未恢复/未删功能），建议下一轮决定「恢复进 `kernel/build/scripts/` 并改指」或「改接 host-budget/dev-lease」。
- 其他：`device/scripts/cache-audit.sh` 与 `kernel/build/versions/cache-ledger.tsv` 仍按旧根软链名（`build/`、`geekidos-linux/` 等）建账，删除根 `build` 软链后需下一轮把台账行迁到 `kernel/*` 新布局；`~/bin/elden-apply-recipe` 指旧 `build/uefi-woa-prep`（目标本已不存在）。

## 6. 提交与推送

- 主提交：`f8d8b0796c` — `refactor(paths): 改写服役脚本路径并清理仓库外兼容软链`（411 files changed, 2 deletions）。
- 报告提交：紧随其后的 `docs(reports): 落盘兼容软链与脚本路径收尾报告`。
- 推送：`github`（`xiaquwan1001/lenovo-legion-y700-gen4-tb322fc-elden-linux`）与 `origin`（`git.ustc.edu.cn:xqh/y700-elden`）双远端 `main`，无 force。
