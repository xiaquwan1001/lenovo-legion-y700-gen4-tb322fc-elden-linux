# droidloom v0.1.0-64 评审与升级件备料 · 第八十六轮 lane D（2026-12-12，主机侧 / 零设备写 / 零外发）

> lane D（`.pi/plans/2026-12-12-r86/PLAN.md` §lane 表）。**只读外呼** = `gh` GET（全部 `timeout -k`）+ 一次
> `git clone --depth 1` 到 `/tmp/dl64`；**未 fetch、未 checkout、未改写 `~/src/droidloom`**（零写入，见 §0 末行）。
> 判词口径 = `TASKS/next/T110.md` §纪律（`retire`/`keep`/`unknown`，retire 必须带「上游已含 <sha>」或「实验阴性 <报告>」）。
> 触发依据 = `reports/round-80-summary-20261211.md` §3 项 4（「droidloom 64 评审：T110 #8/#9 判据在 64 树重跑 + `#112` base 复核」）。
> 原始读数：`out/droidloom-r86/`（`gh-*.txt`、`gh-packages-names.txt`、`gh-pkg-sizes.txt`、`t110-recheck-64.txt`、`script-gates.txt`、`NETWORK-FAILURES.txt`）。

## 0 一句话结论

**64 已发布（`v0.1.0-64` = `67eff7a`，2026-12-10T01:23:58Z），但 T110 的自动退役判据仍不成立**：
`held`（#8）与 `key_target`（#9）在 64 树双双 **0 命中**，键仍按 `wl_keyboard` 焦点路由 ⇒ **两件都 keep**；
`#112`（aarch64 `droidloom-base` 停 `0.1.0-49`）**现态仍成立**（packages release 里 aarch64 base 最新就是 `-49`）；
升级件已出 `scripts/droidloom-64-upgrade.sh`，`sh -n` / `--check` / `--selftest` 三门 rc=0（13/13），**未上机**。

---

## 1 上游现查读数（2026-12-12T06:0xZ，全部 `gh` GET，rc=0）

| 项 | 读数 | 命令 / 原始文件 |
|---|---|---|
| 最新 release | **`Droidloom 0.1.0-64`（`Latest`，`2026-12-10T01:23:58Z`）**，其后 `-63 -62 -61 -60` + `packages` | `gh release list -R denialwm/droidloom -L 8` → `gh-releases.txt` |
| 最新 tag | `v0.1.0-64` → **`67eff7a`**（`-63 708779d` / `-62 da5bf35` / `-61 9fbeeea` / `-60 6918dba` / `packages 9fc40dd`） | `gh api 'repos/…/tags?per_page=15'` → `gh-tags.txt` |
| `origin/main` 头 | **`67eff7a8a3c99cbfef3a8e220198a644e04f890c`**「Package release 64」，committer `2026-12-10T01:11:21Z` | `gh api repos/…/commits/main` → `gh-main.txt` |
| `v0.1.0-64` → `main` 距离 | **0**（tag sha 与 `commits/main` sha 逐字相同 `67eff7a`） | 同上两条对比（未 fetch，避免改 `~/src`） |
| 64 release 资产 | **`assets=0`**；正文指向 `packages` release（全仓各代次 release 都是 0 资产，包统一在 `packages`） | `gh api …/releases/tags/v0.1.0-64` → `gh-release-64-raw.txt`、`gh-releases-assets.txt` |
| 64 变更正文（3 条） | ① text input: forward Android capitalization hints and surrounding text ② text input: tell the host when an Android field takes several lines ③ Keep the Droidloom network joined when the host starts offline | `gh-release-64-body.md` |
| 仓元数据 | `forks=41 stars=702 default=main pushed=2026-12-10T01:23:57Z` | `gh api repos/denialwm/droidloom` → `gh-repo-meta.txt` |
| `#106`（Debian/arm64 打包） | **open**，`comments=1`（唯一一条 = 我方 `2026-12-06T12:15:50Z`），`updated=2026-12-06T12:15:50Z` ⇒ **仍零回复（第 6 天）** | `gh api …/issues/106` → `gh-issues.txt` |
| `#112`（aarch64 base 停 49） | **open**，`comments=0`，`created=updated=2026-12-08T00:38:52Z`（我方账号）⇒ 零回复、无进展 | 同上 |
| `#110` / `#111` | 均 open、`comments=0`、自 12-07/12-08 起无更新 | 同上 |
| `#74` / `#65` / `#79` / `#100` | `closed/closed/closed/open`；`#74` 仍 3 评论、`updated=2026-12-04T12:38:29Z`（维持「已拒」）；`#65` closed（52 收口，不触 `text_input.rs` 的 held 形态） | 同上 |
| ≥12-10 新 issue | **3 条**：`#118`（12-10，`wt-5783`）Android 容器 `EPOLLWAKEUP`/`CAP_WAKE_ALARM` RTC 闹钟打断宿主 `s2idle`；`#119`（12-11，`sf467`）宿主摄像头转发 feature；`#120`（12-11，`synthia-si[bot]`）宿主仍供电时把会话报成 0% 继续跑 | `gh api 'issues?state=all&since=2026-12-10…'` → `gh-issues-since-1210.txt` |
| ≥12-10 新 PR | **0**（`gh pr list --state all -L 15` 空输出，rc=0） | → `gh-prs.txt` |
| 活跃 fork（`pushed_at` 前 5） | `yigexuanmu/droidloom-nix` 12-12；`EvilBorsch/droidloom` 12-11（分支 `eb/main`）；`Twig6943` 12-08、`Pidbid` 12-08；`oodzchen/droidloom` 12-09 | `gh api 'forks?per_page=30&sort=newest'` → `gh-forks.txt` |
| 我方 fork 现态 | `oodzchen/droidloom` `main` 头 = **`df72bc9`「Package release 42」** ⇒ 与 T110 记的「fork 停在 release 42」**一致**（`pushed_at` 虽为 12-09，头 sha 未动） | `gh api repos/oodzchen/droidloom/commits/main` → `gh-fork-oodzchen.txt` |

**外呼纪律**：全部 gh GET 命令 rc=0，**零失败**（r69 读不到的 `releases/tags/packages` 本轮已读到）。
树只在 `/tmp/dl64`（`--depth 1 --branch v0.1.0-64` + 追加 `--depth 1` fetch `v0.1.0-61` 作对照），`~/src/droidloom` 零写入。

---

## 2 T110 #8 / #9 判据在 64 树重跑（逐条 keep/retire + 证据行）

树 = `/tmp/dl64` @ `67eff7a` = `v0.1.0-64`（自证：`git rev-parse HEAD` 与 `v0.1.0-64^{commit}` 同 sha）。

| # | 件 | 判 | 64 树证据行（命令 ⇒ 读数） | 与 61/63 基线对照 |
|---|---|---|---|---|
| **#8** | `patches/local/droidloom-58/0002` text-input **`held`** | **keep** | `git grep -n held -- graphics/droidloom-wayland/src/text_input.rs` ⇒ **rc=1（0 命中）**；更严的标识符 `held: bool` / `self.held` 各 **rc=1**。上游语义仍在原处：`text_input.rs:276 && Some(editor.task) == focused_task`、`:312 resource.disable()` **无 held 守卫** | 61 期 `text_input.rs` 582 行 ⇒ 64 期 **717 行**（`+198/−63`）；改动 = capitalization hints / surrounding text / 多行 / 新增 `text_input/panel.rs`（`denial-text-input-panel-v1`），**但没有 `held`，也没动聚焦判据** |
| **#9** | `…/0003` 键路由 **`key_target`** | **keep** | `git grep -n key_target`（全树）⇒ **rc=1**；键仍按 `wl_keyboard` 焦点走：`src/main.rs:3705 / 3733 / 3761` 三处 `if let Some(object) = self.focused`（`press_key`/`repeat_key`/`release_key`，函数头 `:3687/:3724/:3752`） | 61 树同样 0 命中；`#74` 仍 closed「已拒」⇒ 不投，只有拿到 ≥61 的「键落旧窗口」`WAYLAND_DEBUG` 才回帖 |
| 自动退役判据 | 「`held`/`key_target` 两绿 ⇒ keep 降 retire」 | **不成立** | 两件均仍红 ⇒ **retire 0 / keep 7 / unknown 0**（与 r36/r49/r69 一致） | — |

**在役件对照（设备侧现役 = `out/droidloom-61/runtime-bins` 三件 aarch64 ELF）**

| 件 | 大小 | sha256 | 符号读数 |
|---|---|---|---|
| `droidloom-wayland` | 9 665 688 B | `8d23fa27…22beb` | `TextInput::update` @ **`0x2aa0f4`**，跨度 **`0x3c0`**（下个符号 `0x2aa4b4`）= T110 记的「在役件 0x3c0（上游 0x37c）」**逐字复现** ⇒ 现役件确实带 #8 补丁 |
| `droidloomd` | 6 165 872 B | `e7b70a7e…7fac9` | — |
| `droidloom-supervisor` | 3 169 384 B | `a14e9b34…81c9f` | — |

**结论（给下一轮的可执行判断）**：64 虽在 text-input 面有实质推进（3 条变更里 2 条属 `#65` 家族），
但「`disable()` 无条件转发 + 只认 focused task」这条链**一字未改** ⇒ 我方 `held` 仍然必需；
因此在 64 上装机时 **host-bins 三件覆盖照旧**，且 `0002` 必须按 64 的 717 行上下文 **rebase**
（`0003` 的三个 hunk 目标 58 期 `@3649/3677/3705` ⇒ 64 期 `@3705/3733/3761`，语义位置未变，冲突面小）。

---

## 3 `#112` 现态复核（aarch64 `droidloom-base` 是否已升）

判据 = `packages` release 的资产名（`.PKGINFO` 面需下载 >900 MB 包，按 r69 纪律**不下载**，见 §5「未取证」）。

| 面 | aarch64 最新 | x86_64 最新 | 读数 |
|---|---|---|---|
| `droidloom-base` | **`0.1.0-49`**（`droidloom-base-0.1.0-49-aarch64.pkg.tar.zst`，**903 293 629 B**） | `0.1.0-62`（pkg/rpm/deb 三代齐全） | **#112 陈述仍成立**：aarch64 base 停在 49，x86_64 已到 62 |
| `droidloom-image` | `0.1.0-64`（68 533 121 B） | `0.1.0-64` | aarch64 image **已到 64** |
| `droidloom-runtime` | `0.1.0-64`（11 964 431 B） | `0.1.0-64` | aarch64 runtime **已到 64** |
| `droidloom-gapps` | `4.9.20260513-49` | `4.9.20260513-62` | 同 base 形态（aarch64 停 49） |

- 纯名读数：`gh api '…/releases/tags/packages'` 的 base 族**只有** `-49-aarch64`、`-49-{x86_64,fedora,amd64.deb}`、`-62-{x86_64,fedora,amd64.deb}` ⇒ **无任何 aarch64 base ≥ 50**。
- 影响面（不变）：aarch64 base 只能取 49 ⇒ 57+ 复测的边界（`#67` 排除表）**未解除**；64 装机在 aarch64 上是「49 base + 64 image/runtime」的混合代，与 61 装机形态同构。

---

## 4 升级件 `scripts/droidloom-64-upgrade.sh`（新；零设备写）

- **建法** = `scripts/droidloom-61-upgrade.sh` **逐字派生**（判据/就绪主信号/三态 rc/单实例锁/阶段标记/cell.json 覆盖项合并/`check_helper_004` 全同），只换代次标识：
  `RELEASE=64`、`PKG_DIR=/tmp/droidloom-64`、`backup=droidloom-backup-64-*`、`LOCK_FILE=/run/lock/droidloom-64-upgrade.lock`、`PHASE_LOG=/root/droidloom-64-phase.log`、日志前缀 `[droidloom-64]`。
- **复用不复制**：`check_helper_004` 双形态判据（形态 A `/usr/sbin/runuser` 绝对路径 / 形态 B `runuser`+`/usr/sbin`）原样沿用；selftest 夹具沿用 `scripts/fake-pkg-droidloom-58/`（`SELFTEST_FIXTURES` 可换目录）。
- 头注释新增 64 段：① 64 树 #8/#9 复核读数与「host-bins 三件覆盖照旧」；② 64 相对 61 的相关面（`text_input.rs +198/−63`、`text_input/panel.rs`、`links.rs`、`main.rs +16`、`keys.rs` 未动）；③ helper 走 **64 官方件**（我方 004 已由上游 `e22c6ff` 收）；④ **未上机**，且 aarch64 base 仍 49。
- `usage()` 行区间由 `2,44p` 收敛到 `2,33p`（只打用法 + 三态 + 可调参数 + selftest env，不再混入沿革段）。

| 门 | 命令 | 读数 |
|---|---|---|
| 语法 | `sh -n scripts/droidloom-64-upgrade.sh` | **rc=0** |
| 离线自测 | `./scripts/droidloom-64-upgrade.sh --selftest` | **13/13 PASS，rc=0**（never_ready / helper_runuser / display_skip / display_pass / tristate / ctl_stale_ready / rollback_restores_celljson / timeout_external / journal_and_ctl_notready / ctl_waiting_journal_ready / primary_adb_boot / cell_override_merge / upgrade_lock） |
| 判据入口 | `./scripts/droidloom-64-upgrade.sh --check` | **rc=0**（宿主侧非设备 ⇒ 按 61 设计自动降级为同一套离线自检） |
| dry-run | `./scripts/droidloom-64-upgrade.sh --dry-run` | **rc=0**；物料检查正确指向 `/tmp/droidloom-64/{runtime,image,host-bins}`（缺 = 只提示不阻塞） |
| 负例 | `./scripts/droidloom-64-upgrade.sh --bogus` | **rc=2**（`usage`，与 61 一致） |

原始输出：`out/droidloom-r86/script-gates.txt`。

---

## 5 未取证 / 边界（如实记，不用社区传言补位）

| 项 | 状态 | 替代读数 |
|---|---|---|
| aarch64 `droidloom-base` 的 `.PKGINFO`（release 代次字段逐字） | **未取证**：包 903 MB，按 r69 纪律不下载大镜像 | 资产名 + 尺寸（§3）已足以判定「aarch64 base 最新 = 49」 |
| 64 与 61 的 `Cargo.toml` 代次 / ABI 8-vs-9 面 | **未取证**（本轮只跑 T110 判据相关文件） | 装机前需按 `archive/20261219-reports-old/droidloom-54-device-window-20261129.md` 复核 ABI，判据 3 会抓 |
| 我方三件 host-bins 在 64 上的**可编译性** | **未取证**（未编译） | 0002 需 rebase（上下文 582→717 行）；0003 冲突面小；**编译未跑，不许当作「可装机」** |

---

## 6 下一步（三行，全部不依赖人）

1. **rebase + 编译**：在 64 树上重打 `0002`（held）→ `out/droidloom-64/runtime-bins/` 三件，`sha256sum` 出对照表；`0003` 只需按 `@3705/3733/3761` 偏移重放。
2. **等装机放行**：`--apply` 需用户逐次放行 + `scripts/device-lock.sh`；先跑 `--dry-run` 核物料三目录，再用 `--check` 记装机前基线。
3. **跟读不变**：`#106`/`#111`/`#112` 任一出现人类回复，或上游发 `> v0.1.0-64`；新增跟读 `#118`（s2idle 被 Android 容器闹钟打断，与我方 suspend 线同源，非本 lane 动作）。

**纪律自检**：零设备读写、零外发（全部 `gh` GET）、零 `git commit`/`push`、未 fetch/未改 `~/src/droidloom`；
未触碰 `TASKS/**`、`INDEX.md`、`DEVICE/**`、`PITFALLS/**`、`RESOURCES/**`、`versions/**`；写面仅 `scripts/droidloom-64-upgrade.sh`、`out/droidloom-r86/**`、本文件。
