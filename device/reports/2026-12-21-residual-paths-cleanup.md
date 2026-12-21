# 2026-12-21 分仓遗留旧路径与产物噪声收口（第三批）

**结论**：复核列出的 9 项全部收口——2 个被误移出的服役脚本（`tree-lease.sh` / `trial.sh`）已从 `~/backup/y700-meta-20261221/scripts/` 恢复进主题 `scripts/` 并改好调用方；仓库根旧路径（`$ROOT/reports/*`、`$ROOT/patches/upstream`、`$ROOT/.githooks`）与 2 处功能性断链已改对；11 个误入库的 kbuild `.cmd` 产物清出索引并加 `.gitignore` 规则；缓存台账迁到 `kernel/*` 新布局，`device/scripts/cache-audit.sh --check` 实测 **PASS**（20 条已核对，cache zone = 5 项）。附带修掉上一轮批量改写引入的 2 处 `$out`→`$device/out` 变量破坏与 2 处功能性断链（`gesture-apk-flows-selftest.sh` 177/177 PASS）。本轮收口后经复核又补了 **2 条 P1 + 1 条 P2**（§15）：3 个漏改旧根脚本（`"$ROOT"/backup` / `"$ROOT"/logs` 引号提前闭合写法）与 `cross-project-gate` 侧 5 个发信链实件路径已同步到分仓布局；复核口径（见 §12）下旧根残留 **29 → 10 → 6**，余 6 行均无害（上游内核树/退役 SKIP 分支/注释，逐条见 §12），功能性残留 0。

## 1. `tree-lease.sh`（备份有原件 → 恢复）

- 原件：`~/backup/y700-meta-20261221/scripts/tree-lease.sh`（511 行，自带 `--selftest` 1 正控 + 5 阴控）。
- 语义复核：一次性内核/worktree 的「地契」登记簿（take/renew/release/list/gc，状态根 `~/y700-elden/kernel/cache/trees`）。仍被 5 处构建/上游门当租约与回收用，**未退役**。
- 处理：**恢复进 `kernel/build/scripts/tree-lease.sh`**（可执行位保留；默认 `TREES_ROOT` 改为 `$HOME/y700-elden/kernel/cache/trees`，头注 `~/elden-cache`→`kernel/cache`、报告路径改 `device/archive/2026-12-21-decisions/tmp-tree-policy-20261208.md`）。
- 5 处调用方：

| 调用方 | 前 | 后 |
|---|---|---|
| `device/scripts/rambuild.sh:37`（+ :23 注释） | `$ROOT/scripts/tree-lease.sh` | `$ROOT/kernel/build/scripts/tree-lease.sh` |
| `kernel/upstream/scripts/gate-board-dts-pure-upstream.sh:94`（+ :284 提示） | `$ROOT/scripts/tree-lease.sh` | `$ROOT/kernel/build/scripts/tree-lease.sh` |
| `kernel/upstream/scripts/gate-upstream-dtbs.sh:60`（+ :224 提示） | `$ROOT/scripts/tree-lease.sh` | `$ROOT/kernel/build/scripts/tree-lease.sh` |
| `kernel/build/scripts/patch-claim-check.sh:57` | `$(dirname "$SELF")/tree-lease.sh` | **不改**（恢复后同目录，表达式即对） |
| `kernel/upstream/scripts/check-series-selfcontained.sh:36`（+ :61 提示） | `$(dirname "$SELF")/tree-lease.sh` | `$(cd "$(dirname "$SELF")/../../build/scripts" && pwd)/tree-lease.sh` |

- 验证：`tree-lease.sh --selftest` **6/6 通过**；`patch-claim-check.sh --self-test`（12 例 OK）；`check-series-selfcontained.sh --self-test` **SELF-TEST: PASS**（该自检实际走 take/release，验出路径解析正确）。

## 2. `trial.sh`（备份有原件 → 恢复）

- 原件：`~/backup/y700-meta-20261221/scripts/trial.sh`（498 行，设备实验闸门 + record + selftest）。
- 处理：**恢复进 `device/scripts/trial.sh`**；内部 `ROOT` 改 `dirname "$0"/../..`（= 仓库根），下方 `$ROOT/scripts/*` 全改到新址：
  - `device/scripts/{odirect-sha.py, device-regression.sh, lib-device-lock.sh, lib-fastboot.sh, device-ctl}`
  - `kernel/uefi/scripts/uefi-a-slot-prepare.sh`、`kernel/display/scripts/q28-devprobe.sh`
  - 默认 `OUT=$ROOT/device/out`、`TDIR=$ROOT/device/reports/trials`；usage 文字同步。
- 调用方 **4 处**（报告只列 3 处，第 4 处是 `kernel/power/scripts/sleep-sweep.sh:45` 的 `TS="$(dirname "$0")/trial.sh"`，目录里没有它 ⇒ 健康门静默形同虚设）：

| 调用方 | 处理 |
|---|---|
| `device/scripts/n5b-vk64-death-rate.sh:407` | `$ROOT/device/scripts/trial.sh`（record 默认落 `device/reports/trials`，与既有件一致） |
| `kernel/display/scripts/q28-por-rounds.sh:121` | `$ROOT/device/scripts/trial.sh` + `TRIALS_DIR="$TDIR"`（保持 `kernel/display/reports/trials`） |
| `kernel/uefi/scripts/uefi-flashed-trial.sh:224` | `$ROOT/device/scripts/trial.sh gate`（只 gate，不落 record） |
| `kernel/power/scripts/sleep-sweep.sh:45` | 改指 `device/scripts/trial.sh`；缺件时照原样打 ⚠ 告警（不静默假成功） |

- 验证：`device/scripts/trial.sh selftest` **全 PASS**。

## 3. `$ROOT/reports/*` 失效（报告列 4 处，实测 **11 处 + 1 处 `$ROOT"/out/`**，5 个文件）

| 文件 | 行 | 前 → 后 |
|---|---|---|
| `kernel/display/scripts/q28-por-rounds.sh` | 28, 82, 88, 141, 143（+ 头注 4 行） | `reports/{trials,artifacts}` → `kernel/display/reports/{trials,artifacts}`（`TDIR`/`OUT_REL`/`Q32_REL`/汇总） |
| `kernel/uefi/scripts/uefi-build-variant.sh` | 22 | `ART=$ROOT/reports/artifacts` → `$ROOT/kernel/uefi/reports/artifacts` |
| `kernel/uefi/scripts/uefi-flashed-trial.sh` | 78 | `OUTDIR` → `$ROOT/kernel/uefi/reports/artifacts/uefi-flashed-...` |
| `kernel/uefi/scripts/uefi-r21-sbstop-ladder.sh` | 79 | `OUTDIR` → `$ROOT/kernel/uefi/reports/artifacts/...` |
| `kernel/uefi/scripts/uefi-r21-p7-ladder.sh` | 156,161,205 | `reports/artifacts` → `kernel/uefi/reports/artifacts`（+:208 `"$ROOT"/out/r21-sbstop-p*` → `"$ROOT"/device/out/...`） |
| `device/scripts/t2-stock-lun45.sh` | 24（+ :7 注释） | 绝对旧路径 → `/home/xuqianhui/y700-elden/device/reports/artifacts/bl-stuck-20261118/flash`（实存） |

## 4. `$ROOT/patches/upstream`（`upstream-blob-drift.sh:64`）

- 分仓后系列已拆到 18 个 `<topic>/drafts/` 根（`<topic>/drafts/<系列>/` 与 `<topic>/drafts/upstream/<系列>/` 两层）。
- 改法：`SERIES_ROOT` 单路径 → 多根 `series_roots()`（默认发现 `$ROOT/*/drafts` 与 `$ROOT/kernel/*/drafts`；`SERIES_ROOTS` 可覆盖；标注改相对仓库根，仓外用 basename）；`collect_series` 逐根扫 depth 1-2 并去重，一个都没找到则 `die_env`（不静默绿）。usage 文字同步。
- 验证：`--self-test` **三断言全中（0/1/2）**；干跑 `--check --tree local:<本地树>@master --max-seconds 8` 实测认出 **18 个系列根**（标签形如 `kernel/audio/drafts/aw88461-20261201-v3`）。

## 5. `$ROOT/.githooks`（`vk-alloc.sh:32-35`）

- 核实：分仓提交 `995ed7f3e8` 已 `D .githooks/{pre-commit,commit-msg}`（备份在 `~/backup/y700-meta-20261221/.githooks/`）；`pre-commit` 依赖的 `scripts/check-doctor.sh` 也已移出 ⇒ **钩子链路整体退役**。本机 `core.hooksPath=.githooks` 指空目录（git 静默不加载）。
- 改法：`vk-alloc.sh cmd_install` 缺 `.githooks` 时**明确打印 `SKIP hooks`（rc 仍 0，不假成功、不把 hooksPath 改指空目录）**，并若发现悬空 `core.hooksPath` 则点名建议 `--unset`；目录真存在时保留原行为。本机已 `git config --unset core.hooksPath`（无 hooks 可载，行为等价）。
- 验证：`bash device/scripts/vk-alloc.sh install` 实测输出 SKIP 行与悬空告警。

## 6. 被跟踪 kbuild `.cmd` 噪声（报告 9 个，实测 **11 个**）

- `device/scripts/ramoops-forensics/.pstore_{pat,probe}.{ko,mod,mod.o,o}.cmd`（8）
- `kernel/build/scripts/ramoops-forensics/{..module-common.o.cmd,.Module.symvers.cmd,.modules.order.cmd}`（3）
- 处理：`git rm --cached` + 删盘（11 个）；`.gitignore` 「通用」区加 `*.cmd`（已有 `*.o`/`*.ko`），防再入库。
- 同两目录里仍跟踪的构建副产（`.ko/.o/.mod/.mod.c/Module.symvers/modules.order`）**未动**（超出本轮「.cmd 噪声」范围，留待判）。

## 7. 缓存台账失效 → `cache-audit.sh --check` 实测 PASS

- 修前实测 15 行 FAIL：14 条「台账登记但磁盘不存在」+ `.pi/sessions/` 1 条「台账说在仓库内，实际是软链」。
- 台账 `kernel/build/versions/cache-ledger.tsv` 19 行 path/physical 迁到新布局：
  `build/`→`kernel/cache/build/`；`geekidos-linux`/`Y700-elden-linux`/`external`→`kernel/cache/src/*`；`dl-cam/`→`kernel/camera/dl-cam/`；`out/*`（4 行）→`device/out/*`；`backup/`→`device/backup/`；`bootslot-b/`→`device/bootslot-b/`；`assets/`→`device/assets/`；`reports/`→`device/reports/`；`reports/artifacts/`→`device/reports/artifacts/`；`logs/`→`device/logs/`；`runs/`→`device/runs/`；`wt/`→`device/wt/`。物理列从 `~/elden-cache/*` 改「仓库内」（已非软链）；`.pi/sessions/` physical 写 `~/backup/y700-meta-20261221/.pi/sessions`（真软链目标）。
- `device/scripts/cache-audit.sh`：判定 `'~/y700-elden/kernel/cache/'*` 改为 `'~/'*`（`~` 物理根通吃软链比对），头注「判据」行改 `device/scripts/cache-audit.sh`。
- `device/versions/layout.tsv` 的 5 行 `zone=cache` 同步改到新路径（`cache-audit` 反向核对用）；其余行仍是分仓前内容（该文件已无别的读取方，未在本轮重排）。
- `~/elden-cache` 兼容软链仍在（→ `/home/xuqianhui/y700-elden/kernel/cache`）；脚本内只写 `~/y700-elden/kernel/cache`。
- **实测**：`bash device/scripts/cache-audit.sh --check` → `PASS: 缓存台账一致（20 条已核对；cache zone = 5 项）`（rc=0）。

## 8. 其它功能性旧路径（逐条）

| 文件 | 前 | 后 | 说明 |
|---|---|---|---|
| `device/scripts/flash-b.sh:55` | `./scripts/sign-boot-b.sh` | `./device/scripts/sign-boot-b.sh` | 脚本先 `cd` 到仓库根，固定相对路径即对 |
| `waydroid/scripts/waydroid-haptics-bake-vendor.sh:39` | `"$OLDPWD/scripts/...py" \|\| ...` | 只留 `waydroid/scripts/waydroid-haptics-bake-patch.py` | 上一轮改后 `$OLDPWD` 那半本就试错 |
| `phosh/scripts/build-phosh-arm64.sh:25,80` | `$REPO/patches-userland/upstream/0001-monitor-keep-power-save-state-consistent.patch`（件已不在） | `PATCH` 默认 = `phosh/drafts/phosh-2005-review-20261218`（系列目录，现形 2 枚），支持单文件或目录按名序 apply | 原单枚补丁已被 MR!2005 重写取代（`:11` 注释也改） |
| `device/scripts/devlogs.sh:53-63` | `"$device/out/..."`（未定义变量，set -u 下崩） | `"$out/..."`（局部变量） | **上一轮批量改写 `out/`→`device/out/` 误伤 `$out`**；同一提交引入 |
| `kernel/uefi/scripts/uefi-r21-p7-ladder.sh:190-191` | `$device/out/build.log`、`[ -f "$device/out/SM8750_EFI.fd" ]`（未定义，set -u 下崩） | `$out/build.log`、`[ -f "$out/SM8750_EFI.fd" ]` | 同上，上一轮改写误伤 |
| `ime/scripts/deploy-zh-ime.sh:21` | `$HERE/../patches-userland/zh-ime` | `$HERE/../patches/zh-ime` | 断链（`ime/patches/zh-ime` 实存） |
| `phosh/scripts/gesture-apk-flows-selftest.sh:18` | `$HERE/../tools/apk-install/apk_install.py`（`phosh/tools` 不存在，自检直接 exit 2） | `$HERE/../../device/scripts/tools/apk-install/apk_install.py` | 改后自检 **177/177 PASS** |
| `kernel/power/scripts/pre-poweroff-snapshot.sh:35,44` | `mkdir -p logs`；`for pat in reports/*-r65-*.md`（旧根） | `mkdir -p device/logs`；`*/reports/*-r65-*.md` / `*.tsv` | 一次性 r65 快照脚本的 glob 改跨主题 |

- **保留不改**（判定为非功能）：498 个受跟踪 `*/scripts/**` `.sh/.py`（26 个 `*/scripts` 目录）里旧式词仍存在的是注释/usage/echo 文案、上游内核 `scripts/{checkpatch.pl,get_maintainer.pl,kconfig,dtc}` 语境、`lane-scope-check.py`/`style-calibration.py` 自测夹具路径、`TASKS/` 历史提示（`c0-android-evidence.sh:94` echo）、`apply-kernel-fragment.sh:73`（`cd $K` 后的上游内核树 `./scripts/kconfig/merge_config.sh`）。
- `vk-alloc.sh:39` 的 `$ROOT/.githooks/commit-msg` 保留在 `if [ -d "$ROOT/.githooks" ]` 分支内（显式 SKIP 语义，不是默认路径）。

## 9. `~/bin/elden-apply-recipe`

- 核实：写死 `~/y700-elden/build/uefi-woa-prep/repos/7-mu-lenovo`（目标在删软链前即不存在；`uefi-woa-prep` 整棵树已不在 `kernel/cache/build`）；仓库内**无调用方**（仅上轮报告提及）。
- 处理：改 `REPO=${UEFI_REPO:-$ROOT/kernel/cache/build/uefi-woa-prep/repos/7-mu-lenovo}` + 缺 `.git` 时**明确报错退出 2**（不再静默 `cd` 失败继续）。实测：`elden-apply-recipe /dev/null` → `elden-apply-recipe: UEFI 树不在盘：...`，rc=2。

## 10. 数字汇总

| 项 | 前 | 后 |
|---|---:|---:|
| `tree-lease.sh` 引用（全仓） | 5 处调用、脚本不在盘 | 脚本恢复（511 行），5 处全可解析 |
| `trial.sh` 引用 | 4 处调用、脚本不在盘 | 脚本恢复（498 行），4 处全可解析 |
| `$ROOT/reports/*` 失效 | 11 行 / 5 文件（+`$ROOT"/out/` 1） | 0 |
| `$ROOT/patches/upstream` | 1（断链） | 0（多根自动发现 18 个 drafts 根） |
| `$ROOT/.githooks` 引用 | 4 行（指空目录） | 0（显式 SKIP 分支；悬空配置已 unset） |
| 跟踪的 `.cmd` 产物 | 11 | 0（+ `.gitignore` `*.cmd`） |
| `cache-audit --check` FAIL 行 | 15 | **0（PASS）** |
| 本轮改动文件 | — | **38 个**（25 M + 11 D + 2 A；含新恢复 2 脚本） |
| 语法检查（改动 .sh） | — | **24/24 通过，0 错**（实测 `3c86ff067e` 改动 .sh 共 24 个） |

## 11. 验证

| 命令 | 结果 |
|---|---|
| `bash kernel/build/scripts/tree-lease.sh --selftest` | 6/6 通过（1 正控 + 5 阴控） |
| `bash device/scripts/trial.sh selftest` | PASS（record/index/probe/regression/旧 schema 全部） |
| `bash kernel/build/scripts/patch-claim-check.sh --self-test` | self-test: all 12 cases OK |
| `bash kernel/upstream/scripts/check-series-selfcontained.sh --self-test` | SELF-TEST: PASS（实走 tree-lease take/release） |
| `bash kernel/upstream/scripts/upstream-blob-drift.sh --self-test` | 三断言全中（rc=0/1/2） |
| `bash kernel/upstream/scripts/upstream-blob-drift.sh --check --tree local:<本地树>@master --max-seconds 8`（干跑） | 认出 18 个 drafts 根、标签正确 |
| `bash device/scripts/cache-audit.sh --check` | `PASS: 缓存台账一致（20 条已核对；cache zone = 5 项）` |
| `bash device/scripts/vk-alloc.sh install` | 打印 `SKIP hooks …` + 悬空告警（不假成功） |
| `bash phosh/scripts/gesture-apk-flows-selftest.sh` | 177/177 PASS（修复后） |
| `bash device/scripts/env-build-slot-selftest.sh` | 16/16 PASS（回归） |
| `bash -n` 24 个改动 `.sh`（`3c86ff067e`） | 24/24 通过，0 错 |

## 12. 剩余功能性旧路径引用计数

扫描面：26 个在役 `*/scripts` 目录下受跟踪 `.sh/.py` **498 个**（`git ls-files '*/scripts/*.sh' '*/scripts/*.py'`）。口径正则：`\$\{?(ROOT|REPO|OLDPWD)\}?"?\s*/` 或 `(?<![/\w])\./` 后跟旧根词表（scripts|reports|patches/upstream|patches-userland|\.githooks|out|logs|runs|wt|assets|backup），排除 `#` 注释行。

- **功能性旧根路径**（`$ROOT/$REPO/$OLDPWD` 或 `./` 开头的旧根 `scripts|reports|patches/upstream|patches-userland|.githooks|out|logs|runs|wt|assets|backup`，含引号提前闭合变体 `"$ROOT"/backup`，或裸 `patches-userland/`；非注释行；扫描面 = 在役 25 个 `*/scripts` 目录下受跟踪 `.sh/.py`，软链指向仓外者不重复计）：**复核实测 28 行 → 收口后 8 行 → 本轮 P1-A 修后 4 行**（三次实测：`a1e2e61fd8` 28 行；`bda81f0df7` 8 行；本轮工作树 4 行）。
  - 收口后遗留的 8 行中，**4 行是漏网功能性残留**（本轮 P1-A 已修，见 §15）：
    `device/scripts/pack-cloud-backup.sh:39`、`kernel/storage/scripts/f2fs-migrate.sh:107`、`phosh/scripts/ux-probe-timer.sh:90,96`。
  - 余下 **4 行无害**，逐条判定（本轮修后仅剩这 4 行）：
    1. `device/scripts/vk-alloc.sh:39` — `$ROOT/.githooks/commit-msg`，在 `if [ -d "$ROOT/.githooks" ]` 显式 SKIP 分支内（非默认路径）；
    2. `device/scripts/apply-kernel-fragment.sh:73` — `cd "$K"` 后的**上游内核树** `./scripts/kconfig/merge_config.sh`（非仓库根）；
    3. `kernel/upstream/scripts/style-calibration.py:6` — 文档字符串；
    4. `waydroid/scripts/waydroid-haptics-bake-patch.py:4` — 文档字符串。
- 裸旧词行数（`(^|[^/alnum._-])<词>`，全行 / 非注释行；口径与上轮报告不同，不直接对比）：

| 词 | 前（全部/非注释） | 后（全部/非注释） |
|---|---:|---:|
| `scripts/` | 64 / 29 | 56 / 22 |
| `patches/` | 23 / 9 | 21 / 7 |
| `TASKS/` | 18 / 7 | 16 / 5 |
| `patches-userland/` | 6 / 2 | 6 / 2 |

## 13. 残余（**既存失效，非本轮分仓引入**，未改）

- `kernel/uefi/scripts/uefi-build-variant.sh:20` 的 `REPO` 默认 `~/y700-elden/kernel/cache/build/uefi-woa-prep/repos/7-mu-lenovo`（= UEFI 树；整棵 `uefi-woa-prep` 已不在盘；路径形式已是规范落点）。
- `kernel/audio/scripts/audio-tplg/build.sh:7` 的 `REPO=$HERE/../../stock-src/audioreach-topology`（`stock-src` 从未在库，分仓前即如此）。
- `device/scripts/fix-ab-mark-successful.sh:197` 的设备侧单元源候选 `${ELDEN_REPO:-/nonexistent}/rootfs/...`（既有回退，未动）。
- `kernel/build/scripts/ramoops-forensics` 与 `device/scripts/ramoops-forensics` 仍跟踪的 `.ko/.o/.mod/.mod.c/Module.symvers/modules.order`（只清 `.cmd`，未跨出本轮范围）。
- 未动：`.pi/sessions`（软链指向 backup）与 `~/.config/pi-hub`；`device/versions/layout.tsv` 除 cache 区外的历史行；`~/backup/y700-meta-20261221` 原件只读。

## 14. 提交与推送

- 主提交：`refactor(cleanup): 收口分仓遗留旧路径与产物噪声`（下见 `git show --stat`）。
- 报告提交：`docs(reports): 落盘分仓遗留旧路径与产物噪声收口报告`。
- 同轮推送 `github`（`xiaquwan1001/lenovo-legion-y700-gen4-tb322fc-elden-linux`）与 `origin`（`git.ustc.edu.cn:xqh/y700-elden`）的 `main`，无 force、无 `--no-verify`。（推送结果见本轮回执/提交注记。）


## 15. 复核补丁（P1-A / P1-B / P2，2026-12-21）

### P1-A：3 个漏改旧根路径（引号提前闭合写法）

| 文件 | 行 | 前 → 后 |
|---|---|---|
| `device/scripts/pack-cloud-backup.sh` | 39 | `"$ROOT"/backup/*+*/` → `"$ROOT"/device/backup/*+*/` |
| `kernel/storage/scripts/f2fs-migrate.sh` | 107 | `"$ROOT"/backup/*/gpt-20261025/*.bin` → `"$ROOT"/device/backup/*/gpt-20261025/*.bin` |
| `phosh/scripts/ux-probe-timer.sh` | 90, 96 | `"$ROOT"/logs/ux-ticks/*.txt` → `"$ROOT"/device/logs/ux-ticks/*.txt` |

- 全量重扫（复核口径，见 §12）：`a1e2e61fd8` 29 → `bda81f0df7` 10 → 本轮修后 **6**（余 6 行均无害：apply-kernel-fragment.sh:73 上游内核树、vk-alloc.sh:35-44 退役 SKIP 分支）。
- 语法：3 个脚本 `bash -n` **3/3 通过**。
- 干跑证据：
  - `bash device/scripts/pack-cloud-backup.sh --list` → rc=0，清单列出 `device/backup/HA2EXB0E-16+512/*`（匹配 15 行：`unique`/`pre-unlock`/`c0-baseline`/`current-259`/`stock`/boot 备份/gpt 等），无「没找到任何 device/backup/<SN>-<容量档>/ 目录」告警。
  - `bash phosh/scripts/ux-probe-timer.sh status` → rc=0，`== 最近留档 ==` 读到 `device/logs/ux-ticks/` 下 3 份最新 `.txt`（与 `ls -1t device/logs/ux-ticks/*.txt` 一致）。
  - `f2fs-migrate.sh` 目标核对：`device/backup/HA2EXB0E-16+512/gpt-20261025/{main0,backup0}.bin` 实存。

### P1-B：发信链脚本在分仓布局下硬失败（`cross-project-gate` 真件）

- 仓内 `kernel/upstream/scripts/send/{preflight,approval,gate,selftest,rate}.{sh,py}` 等是软链 → 真件在 `/home/xuqianhui/cross-project-gate/projects/y700/scripts/send/`；本轮在 cross-project-gate **本地提交 `fa5fc5f`**（`fix(y700): 发信链脚本同步分仓新布局路径`，该仓无 remote），**5 个文件**改动（39 insertions / 35 deletions）：
  - `preflight.sh`：`CLAIM_CHECK`→`kernel/build/scripts/patch-claim-check.sh`；`RCPT_CHECK`/`MSG_STYLE`/`CLEAN_CHECK`/`DRIFT_CHECK`/`SUB_CHECK`/`DUP_CHECK`→`kernel/upstream/scripts/*`；`TREE_LEASE`→`kernel/build/scripts/tree-lease.sh`；`RECEIPT_DIR`→`device/reports/artifacts/send-preflight`；自测夹具 `S`/`S5`/`S7` 与 send-gate receipt 目录跟随新布局。
  - `approval.sh`：`LEDGER`→`kernel/upstream/versions/send-approvals.tsv`；申请单输出→`device/out/mail-<UTC日期>/`；receipt 搜索→`device/reports/artifacts/send-{preflight,gate}`；自测夹具同步。
  - `gate.sh`：`GATE_RECEIPT_DIR`→`device/reports/artifacts/send-gate`（含 `logs/`）；`SEND_LOG_LEDGER`→`kernel/upstream/versions/send-log.tsv`。
  - `selftest.sh`：真台账 sha 基线→`kernel/upstream/versions/{send-log,send-approvals}.tsv`；夹具 receipt/sent 日志→`device/reports/artifacts/send-gate/`。
  - `rate.py`（额外同类修复）：默认台账→`kernel/upstream/versions/{send-log,send-log-overrides}.tsv`（否则 G8 频率门读空台账恒绿）；`mail-rcpt-check.py` 回退路径→`y700-elden/kernel/upstream/scripts/`；`discover_logs` 的 `--backfill` 扫描模式改为 `<topic>/drafts/**` + `*/archive/topics/patches-upstream/**` + `device/out/mail-*`（自测夹具同步）。
- 实测（全部只读/干跑，未发信、未写真实 approval 台账）：
  - `bash kernel/upstream/scripts/send/preflight.sh --series kernel/audio/drafts/aw88461-20261201-v3 --no-rcpt` → **rc=0**，末行 `PREFLIGHT_OK aw88461-20261201-v3 ...`（G1/G2/G3/G5/G6/G8/G9/G10/G11 全跑；G8 backfill 从新布局日志认出 36 条未记事件，dry-run 不落盘）。
  - `bash kernel/upstream/scripts/send/preflight.sh --self-test` → **8/8 + G11 6/6，rc=0**。
  - `bash kernel/upstream/scripts/send/selftest.sh` → **pass=20 fail=0，rc=0**（本地 SMTP sink，真台账 sha256 前后未变）。
  - `bash kernel/upstream/scripts/send/approval.sh --selftest` → **pass=11 fail=0，rc=0**。
  - `python3 kernel/upstream/scripts/send/rate.py --self-test` → **PASS=47 FAIL=0，rc=0**。
  - `bash kernel/upstream/scripts/send/gate.sh status --series kernel/audio/drafts/aw88461-v2-20261220` → rc=0（读到新台账 `family:aw88461-followup` 记录并按节奏层报 PACE-BLOCKED）。
  - `bash kernel/upstream/scripts/send/gate.sh check --series kernel/audio/drafts/aw88461-v2-20261220` → rc=1（预期：该系列 2026-12-20 已发，节奏层拒；receipt 正常写到 `device/reports/artifacts/send-gate/`）。
- 副产物清理：上述验证产生的 `device/reports/artifacts/send-preflight/{aw88461-*,selftest-*}-20261221T07*`（含 `-crossgate-*.json`）、`device/reports/artifacts/send-gate/` 已删除，`device/reports/artifacts/send-preflight/latest.json` 已 `git checkout` 复原；`device/reports/artifacts/send-preflight` 文件数回到 174。
- 已知残余（**未改**）：真实批准台账 `kernel/upstream/versions/send-approvals.tsv` 里既有行的 artifacts 列仍是分仓前相对路径（如 `patches/upstream/aw88461-v2-20261220/series/...`），故对已发系列 `approval --status` 会报 `stale / 投出件缺失`；这是历史数据，不属本轮路径修复范围，重发前需重新 `request/approve`。

### P2：报告数字勘误

- 语法计数：22/22 → **24/24**（实测 `3c86ff067e` 改动 `.sh` 共 24 个，全过）。
- 旧根残留计数：27→4 → 按复核口径实测 **29 → 10**，本轮 P1-A 修后 **6**（均无害，见 §12）。
- 删除不实结论「真·功能性残留 = 0」，改为上列实测与逐条判定。
