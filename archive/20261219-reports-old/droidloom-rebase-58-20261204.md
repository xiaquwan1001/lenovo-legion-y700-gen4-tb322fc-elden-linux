# droidloom 本地 rebase 到上游最新（58）+ `#74`/`#79`/`#58` 回复备料 — 2026-12-04（lane H）

- **性质**：主机侧（`~/src/droidloom` + 本仓）。**零外发**（`gh` 只读 API、无 `git push`、无评论）、**零设备写入**（未 ssh 平板、未 adb 写）。
- **任务原话**：「把本地 droidloom rebase 到上游最新，作者在问我们的 issue」。
- **结论一句话**：上游已从 author 说的 **57** 走到 **58**（`250fe9d`，2026-12-03T21:23Z 发件）；本地改动 6 条 → **保住 3 条、退役 5 条（其中 4 条上游已含）**，
  新分支 **`elden-rebase-58`**（`250fe9d` + 3 个 `local:` 提交，零冲突）编出 3 件 aarch64 件，`max GLIBC 2.39 ≤ 设备 2.41`，补丁痕迹在二进制里逐条可查；
  **未发 issue 评论**：等 L0 在 58 上拿到设备读数（§5 的复测协议）。

---

## §0 一页读数

| 项 | 值（命令见下） |
|---|---|
| 上游 `origin/main` HEAD | **`250fe9d`「Package release 58」**（2026-12-03T21:23Z） |
| 上游 release 形态 | **单一滚动 release** `tagName=packages`（`name = "Droidloom pacman packages"`，2026-09-11 建）；**没有** `0.1.0-55` 这类 git tag（`git tag -l` 只有 `packages`），版本只看资产名 |
| 最新资产版本 | `droidloom-runtime-0.1.0-**58**-aarch64`（11 519 827 B，`sha256:a4e8f1cb…54f03`）、`droidloom-image-0.1.0-**58**-aarch64`（68 520 372 B）、`droidloom-source-0.1.0-**58**.tar.gz`；`base` 仍是 `-49`（唯一一枚，54→58 未重发） |
| 设备现役 | `0.1.0-55`（`/usr/share/droidloom/package.json`，见 `archive/20261219-reports-old/droidloom-55-upgrade-20261203.md`） |
| `0.1.0-55 → origin/main` | **80 个提交**（`77244e8`→`250fe9d`） |
| rebase 分支 | **`elden-rebase-58`** = `250fe9d` + `bb87c30`（resolver lease）`90f3877`（text input）`493b8f5`（key routing） |
| 本地改动处置 | **保住 3 / 退役 5**（4 条「上游已含」：`63d0443` `e22c6ff` `55ceff2` `d6a695d`；1 条实验阴性不承接） |
| 出件 | `out/droidloom-58/runtime-bins/` 3 件（`droidloom-supervisor` `116bf3b6…`、`droidloomd` `15ff1d32…`、`droidloom-wayland` `53e3ed16…`）+ `SHA256SUMS` + `ARCH.txt` |
| 补丁集 | `patches/local/droidloom-58/`（`0001/0002/0003` + README，每条带退役判据） |
| 未做 | 上机（设备面 = L0 独占）、issue 回帖（等设备读数）、`droidloom-58-upgrade.sh`（L0 按 §5 派生） |

### 0.1 「57 还是 58」的处置

author 的 12-03T09:3xZ 三条回帖都说「release 57」；但同日 **21:23Z 上游已发 58**，且 58 是 57 的**严格超集**
（57 = `24ad42d`，58 = 57 + 7 个提交，含 `d6a695d` 的 stop 语义重写；`63d0443`/`e22c6ff`/`55ceff2` 都在 57 里故也在 58 里）。
任务的原话是「rebase 到上游最新」⇒ 基线取 **58**；复测在 58 上做等价于在 57 上做（58 只多 7 条，无 55→58 的 ABI/协议变更，见 §4.3），
报告与上机包里两条路径都写清楚（58 = 默认；若要严格复现 author 的 57，资产仍在，一条命令切换）。

---

## §1 上游现状（全部命令 + 读数）

```console
$ timeout -k 10 180 git -C ~/src/droidloom fetch --all --tags
   572e1c5..250fe9d  main       -> origin/main
 * [新标签]          packages   -> packages
（fork 侧：feat/fedora-desktop、main、pr/camera-blob-write、pr/wayland-toplevel-icon 新分支；pr/fedora-rpm-packaging 前进 9c4ca80..0e2fd8d）

$ git -C ~/src/droidloom log --oneline -1 origin/main
250fe9d Package release 58

$ git -C ~/src/droidloom rev-list --left-right --count origin/main...fork/main
133	180        # 左 = origin 独有 133，右 = fork（github.com/oodzchen/droidloom）独有 180
$ git -C ~/src/droidloom rev-list --left-right --count origin/main...main
132	1          # 本地 main = 老 origin/main(572e1c5) + 我方 1 个未推提交 3908d66「docs(agents): …」

$ git -C ~/src/droidloom log --oneline 77244e8..origin/main | wc -l     # 77244e8 = "Package release 55"
80
```

版本锚点（`git log --grep="Package release N$"`）：**55 = `77244e8`、56 = `d955ce2`、57 = `24ad42d`、58 = `250fe9d`**。
`0.1.0-55 → origin/main` 80 条里与本 lane 直接相关的：

| 提交 | 内容 | 对我们的意义 |
|---|---|---|
| `63d0443` | Composer: the display extent follows the latest configure（credited 我方 `#79`） | T73 补丁 **上游已含** ⇒ 退役 |
| `e22c6ff` | package-support: Find runuser in /usr/sbin too | D24 004 **上游已含** ⇒ 退役 |
| `55ceff2` | SystemUI joins a disabled Droidloom network again at each start（`Fixes #48`） | 001 WifiProvisioning **上游已含** ⇒ 退役 |
| `e5f284a` | Presenter: editing keys and modifiers go by symbol | 与我方 key 路由补丁**不同层**（它改码值来源，我们改收件任务），不冲突 |
| `d6a695d` | supervisor: stop Android PID 1 with SIGKILL instead of waiting 10 s on uncaught SIGTERM | 002（去 `--forward-signals`）**上游已含**（另一条路）⇒ 退役 |
| `51919a5` | Android's display takes the density of the largest output | 与我方 per-app 窗口诉求相邻，不动 |
| `122d4e7` | A task follows the last size its window asked for | 直接命中我方 D3/`#83` 现象（task bounds 跟随窗口），**必须写进 `#58`/`#83` 回复但不能说成我们的**。 |

---

## §2 本地改动逐条处置（四列：改动 / 上游是否已含 / 处置 / 判据）

真源（都读过，不只看一处）：`archive/20261219-reports-old/droidloom-local-patches-20261127.md`、`archive/20261219-reports-old/droidloom-upgrade-52-763-20261128.md`、
`archive/20261219-reports-old/droidloom-52-wayland-t38-rebuild-20261129.md`、`archive/20261219-reports-old/droidloom-54-rebuild-20261129.md`（= 54 期「6 条全承接」的定版清单）、
`archive/20261219-reports-old/droidloom-55-upgrade-20261203.md`、`reports/droidloom-55-prep-20261202.md`、`archive/20261219-reports-old/droidloom-osk-backspace-20261129.md`、
`archive/20261219-reports-old/droidloom-rotation-20261130.md`、`patches/local/droidloom-local-2026112{7,8}`、`patches/local/droidloom-local-20261130`、
`patches/local/droidloom-r1-mounts-20261130`、`scripts/droidloom-5{4,5}-upgrade.sh`、`scripts/build-droidloom-userland-crates.sh`、`PITFALLS` #768/#776/#788。

**在役补丁的物理真源不是 git 分支**：本地 `main` 只有 1 个文档提交；实际的 6 条补丁活在工作树
`build/droidloom-54-src`（`git diff --stat` = 7 files `+298/−49`，与 55 期发到设备的 host-bins 同源）。这一条本身写进 §7 的坑。

| # | 改动（文件） | 上游 58 是否已含 | 处置 | 判据 |
|---|---|---|---|---|
| 1 | **0001 T38**：`text_input.rs` 在宿主表面仍 `entered` 时抑制 `zwp_text_input_v3.disable()`（`held`），并在 `show_request` 前进时强制 `enable()` | **否**（58 该文件自 54 零改动；`git grep -n 'held: bool' origin/main -- graphics/droidloom-wayland/src/text_input.rs` 无） | **保住** → `90f3877` | `cargo test -p droidloom-wayland` 的 `t38_withholds_disable_while_entered_and_holds_state` 过；`TextInput::update` 符号 0x37c→0x3c0 |
| 2 | **0002b T43b**：`desired` 不要求 `Some(editor.task)==focused_task`，改 `is_none_or(…)`（宿主 OSK 是 layer 表面，会吃住键盘焦点） | **否**（58 第 243 行仍是 `Some(editor.task) == focused_task`） | **保住** → 同上 `90f3877` | 同上符号尺寸 + 设备判据：鼠标/手指点输入框出键盘（`#74` 复测的阴性对照） |
| 3 | **0004 T43c/T55 键路由**：`key_target() = focused.or(text_input.entered)`，三个键盘回调改用它（触摸换窗口后键仍投给触摸的那个任务） | **否**（58 无 `key_target`；`e5f284a` 只改码值来源） | **保住** → `493b8f5` | `press_key/repeat_key/release_key` 符号 0x2ec→0x300 / 0x1e4→0x1f8 / 0x1e0→0x1f4，`enter`/`leave`/`update_keymap` 尺寸不变 |
| 4 | **003 host resolvers in lease**：`development_network.rs` + `dhcp_responder.rs`，DNS 从硬编码换成「宿主 resolver + 公共兜底」，`Lease.dns` 改 `Resolvers`（≤4） | **否**（两文件自 49 零提交；author 在 `#58` 明确「host resolvers in the lease … on our list」） | **保住** → `bb87c30` | `strings droidloomd \| grep -c /run/systemd/resolve/resolv.conf`：上游官方件 **0**、我方 **1**；`nm` 出现 `dhcp_responder::Resolvers::new`；两个新单测过 |
| 5 | **002 去 `--forward-signals` + `sys.powerctl shutdown` 停止序列**（`development.rs`） | **上游已含** `d6a695d`（release 58）：`--kill-child=KILL` + `PDEATHSIG(SIGKILL)` + 对 PID 1 发 SIGKILL，带根用户单测 | **退役**（淘汰我方实现；语义差保留为 `#58` 的一条建议，见 §6） | 退役后 `strings droidloomd \| grep -c forward-signals` 仍 = 0（上游已删）且 stop 不再等 10 s；判据 = 上游单测 `stop_namespace_owner_terminates_pid1_without_waiting_on_uncaught_sigterm`（**宿主禁 user namespace 时本就失败**，见 §4.4） |
| 6 | **004 runuser 双路径**（`droidloom-package-support/main.rs`） | **上游已含** `e22c6ff`（release 57） | **退役** | `strings /usr/lib/droidloom/droidloom-package-helper \| grep -c /usr/sbin/runuser`：58 官方包内件 **1**（55 期是 0，所以才要带补丁件） |
| 7 | **T73/D24-0001 旋转**：`composer-aidl/denial.rs` 合成 extent 跟随最新 configure | **上游已含** `63d0443`（release 57，credited `xiaquwan1001`） | **退役** | `git grep -n 'set_android_display_extent' origin/main -- graphics/droidloom-composer-aidl/src/denial.rs` 命中，且断言改为 `*extent = Some(...)` |
| 8 | **001 WifiProvisioning 自愈**（Java，镜像侧） | **上游已含** `55ceff2`（`Fixes #48`） | **退役**（我方那条从未上机：需 Soong 重编，本机无 AOSP 树） | `git grep -n 'rejoin' origin/main -- android/framework/droidloom-systemui/src/com/android/systemui/wifi/WifiProvisioning.java` 命中 |
| 9 | **r1-mounts O1/O2/O3**（mounts 文本清洗，`development.rs`） | 无 | **不承接**（一次性实验，判据阴性 = AppSealing 照杀，设备已回滚） | 见 `patches/local/droidloom-r1-mounts-20261130/README.md`；本轮不动 |
| 10 | **per-app 窗口覆写**：`~xuqianhui1001/.config/droidloom/window-policy-v1.json`（小红书 `1902x3039`） | 不适用（**设备侧配置，不是源码补丁**） | **保留**（rebase 不影响；58 的 runtime 不覆盖 `~/.config`） | 升级后 `runuser -u xuqianhui1001 -- cat ~/.config/droidloom/window-policy-v1.json` 仍有 `applications` 项；重启 cell 后窗口 configure = `1902x3039`（`WAYLAND_DEBUG=1` 见 `xdg_toplevel.configure`） |
| 11 | **nft DNS 重定向 + captive-portal 探针**：宿主独立表 `ip dl_dns_redirect`（`droidloom-cell-net.service`）+ cell 内三条 `captive_portal_*_url` | 不适用（**宿主 unit + cell settings，不是源码补丁**） | **保留**（独立于 droidloom 包；但 003 落地后 nft 表可退役，见判据） | `nft list ruleset \| grep -c dl_dns_redirect` = 1；`dumpsys connectivity` = `IS_VALIDATED`；**003 生效后可验证是否还需要该表**：cell 内 `ip route` 有默认 ⇒ 停 `droidloom-cell-net.service` 后 `dumpsys connectivity` 仍 VALIDATED 则整件退役 |
| 12 | **T55 OSK 退格 vk 私有顺序码 174** | 不适用（**phosh-osk-stub 的补丁**，`0006-osk-stub-backspace-via-input-method` + `pos-vk-driver` 显式键码；droidloom 侧只留 #3 的键路由） | **保留（不属于本仓 lane）** | `archive/20261219-reports-old/t55-fix-b-stevia-evdev-20261203.md`：`us 布局：KEY_BACKSPACE 174→14`；droidloom 侧判据 = `#3` 的键路由，不是 174 |
| 13 | **D24 004 判据**（升级脚本判据 8：`strings helper \| grep /usr/sbin/runuser`） | 判据本身仍有效，但**对象变了**：58 官方 helper 自带 004 | **改写** → 58 脚本的判据 8 改「helper 来自 58 官方包（sha 对齐）」而非「含 /usr/sbin/runuser」 | `grep -c /usr/sbin/runuser <58 包内 helper>` = 1 ⇒ 留着也不假红，但已无区分力；改为 sha 判据才防「装错代次」（`PITFALLS #776`） |

**处置汇总：保住 3 条（#1/#2 合 1 个提交 + #3 + #4 = 3 个提交）、退役 5 条（#5/#6/#7/#8 + #9 不承接）、改写 1 条（#13）。**

---

## §3 rebase 怎么做（冲突逐个裁决）

分支与提交：

```console
$ git -C ~/src/droidloom checkout -b elden-rebase-58 origin/main        # 250fe9d
$ git -C ~/src/droidloom log --oneline -4 elden-rebase-58
493b8f5 local: route keys to the task whose surface holds the text input
90f3877 local: keep the host text input enabled while Android restarts its IME
bb87c30 local: lease the host's resolvers to the cell
250fe9d Package release 58
$ git -C ~/src/droidloom diff --stat origin/main..elden-rebase-58
 graphics/droidloom-wayland/src/main.rs                  | 14 +++-
 graphics/droidloom-wayland/src/text_input.rs            | 69 +++++++++++++++++++-
 runtime/droidloom-supervisor/src/development_network.rs | 89 +++++++++++++++++++---
 runtime/droidloom-supervisor/src/dhcp_responder.rs      | 79 +++++++++++++++----
 4 files changed, 212 insertions(+), 39 deletions(-)

（可复现：三个补丁从 `patches/local/droidloom-58/` 在 `250fe9d` 上 `git am` 全部干净应用，产物树 `diff` 与分支逐字一致 —— 已在 `git worktree` 里实测。）
```

**没有一处 `git checkout --theirs`，没有一个 hunk 被静默丢弃。** 逐处裁决：

| 文件 | 上游 55→58 改动量 | 处置 | 理由 |
|---|---|---|---|
| `text_input.rs` | **0 提交** | 直接继承 54 期补丁态（与 58 基线逐字同源） | 无需冲突裁决 |
| `development_network.rs` / `dhcp_responder.rs` | **0 提交** | 同上 | 同上 |
| `main.rs`（键路由） | **17 提交 / 495+/47−** | **手放 3 处调用点 + 1 个新函数**（不机械 apply） | 三处 `if let Some(object) = self.focused` 的结构在 58 仍在（`press_key:3652`、`repeat_key:3680`、`release_key:3708`），但上下文（帧 lane、present 时间戳）全变；机械 apply 会 3 个 hunk 全冲突且容易把激活令牌那段一起改掉 |
| `main.rs` 的 `self.activation.input(serial, data.seat(), surface)` | 同上 | **保持用 `self.focused`**（不动） | 它决定「给哪个表面激活令牌」，与「键投给哪个任务」是两件事；54 期口径一致 |
| `development.rs`（002） | **1 提交 / 114+/37−（`d6a695d` 重写了整个 `stop()`）** | **整条退役，不做 hunk 裁决** | 上游用 SIGKILL 路修同一缺陷；强行保留我方 `sys.powerctl shutdown` 会与上游新 `stop_namespace_owner()` 双写同一函数 |
| `denial.rs`（T73） | 5 提交 / 139+/27−（`63d0443` 重组函数名 + 移 extent 到 `set_android_display_extent`） | **整条退役** | 上游已含同一行修法并加了 `gles.rs` 侧配套 |
| `package-support/main.rs`（004） | 1 提交（`e22c6ff` = 我方补丁本身） | **整条退役** | 逐字同义 |
| `WifiProvisioning.java`（001） | `55ceff2` 重写该类 | **整条退役** | 上游方案在同一个类里，且我们从未编出过上机件 |

**替代方案（未采用）与其代价**：若坚持「保留 002 的干净关机（`sys.powerctl shutdown` 让 Android sync）」，须
`merge` 而非 rebase：58 的 `stop()` 已被重写，merge 后要在一个函数里并存两条停止路径并处理 `--kill-child=KILL` 与我方
`unshare --forward-signals` 的互斥 ⇒ 每个后续 release 都要重解一次；而收益只是「关机前 sync」。
代价对比结论：**不值得**，改为在 `#58` 里作为建议提给上游（§6）。

---

## §4 构建与产物

### 4.1 纪律

```console
$ pi-load --brief          # LOAD OK | 28核 load 3.43/8.69/8.63 busy=6% mem可用=64% | 建议 -j16
$ build-slot take y700-elden:droidloom-rebase --jobs 8
take: 只拿到 -j6（申请 8，余量 6）
TAKE id=090850-2456193-y700-elden_droidloom-rebase -j6      # 收工已 drop
```

纯 Rust，按口径取 `-j6`（实际 `cargo -j6`）。**未在平板上编**（交叉编，trixie arm64 sysroot；工具链/环境沿用
`scripts/build-droidloom-userland-crates.sh` 的既有口径：`aarch64-linux-gnu-gcc --sysroot=out/sysroot-trixie-arm64` + `PKG_CONFIG_*` 指向该 sysroot）。

```console
$ cargo build --release --locked --target aarch64-unknown-linux-gnu -j6 \
      -p droidloom-supervisor -p droidloom-wayland
   Finished `release` profile [optimized] target(s) in 32.12s
```

### 4.2 产物（`out/droidloom-58/runtime-bins/`）

| 件 | 大小 | sha256 | 架构 | max GLIBC | 相对上游 58 官方件 |
|---|---|---|---|---|---|
| `droidloom-supervisor` | 3 170 712 B | `116bf3b6b39aac7ca18a13895c52380998ab368d92ed8f37f09da88334bc7ce3` | ELF 64-bit LSB pie, ARM aarch64 | `GLIBC_2.39` | 补丁件（resolver lease） |
| `droidloomd` | 6 121 224 B | `15ff1d32607961dfce15ef3daf37a4389398a1ea22188ded4d9570e83bf2e228` | 同上 | `GLIBC_2.39` | 补丁件（resolver lease） |
| `droidloom-wayland` | 8 892 792 B | `53e3ed169af153559ddeb40209655cf3afd4058ab77103926f0227704982ffeb` | 同上 | `GLIBC_2.39` | 补丁件（text input + 键路由） |

`SHA256SUMS` / `ARCH.txt` 在同目录。上游 58 官方件对照（`out/droidloom-58-upstream/`，从 release 包解出）：
`droidloom-supervisor` 2 417 792 B、`droidloomd` 5 531 352 B、`droidloom-wayland` 8 189 800 B；
runtime 包本体 `sha256:a4e8f1cb7cc36f9d930634b0b68209743a019b5a4ef57eb9303a4286d0c54f03`（与 GitHub API `digest` 一致，`aria2c -x16 -s16 -k1M` 下载）。

### 4.3 兼容性判据（设备 Debian 13 / glibc 2.41 / wayland 1.23.1）

- `objdump -T | grep -o 'GLIBC_[0-9.]*' | sort -Vu | tail -1` = **2.39** × 3 件 ⇒ ≤ 2.41 ✅。
- `readelf -d` NEEDED 集合：`droidloom-supervisor`/`droidloomd` 与上游**逐条相同**；`droidloom-wayland` 我方比上游**少一条
  `libwayland-server.so.0`**（`nm -D --undefined-only | grep -c ' wl_'` = **0** 两边都是 0 ⇒ 该条是上游链接器保留的未用依赖，
  我方 `--as-needed` 丢掉）。同型差量在 51 期就存在且设备实测可用（`droidloom-wayland` 我方 7 955 888 B vs 上游 7 234 400 B，
  `archive/20261219-reports-old/droidloom-local-patches-20261127.md` §上机验收记录）⇒ **不是本轮新风险**，但 L0 上机时仍是第一判据（§5 判据 1/6/7）。
- 协议代次：`graphics/droidloom-input-protocol` 的 `PROTOCOL_MAJOR = 9`（52→54 抬过，55 起就是 9），58 未再变；宿主件与 58 runtime（Android 侧）
  同代 ⇒ 不触发 `PITFALLS #776` 的 `native input wire ABI 8 != 9`。
- 不稳定名单外的件（`droidloom-audio` / `droidloom-devices` / `droidloom-gpu-server` / `droidloom-doctor` / `droidloom-applications`）
  **未重编**：58 源码对它们零补丁，直接用官方包件。

### 4.4 测试（`cargo test --release`，宿主基因 ×86_64）

| crate | 结果 | 备注 |
|---|---|---|
| `droidloom-wayland` | **117 passed / 0 failed / 2 ignored** + 集成 8 passed | 含补丁自带 `text_input::tests::t38_withholds_disable_while_entered_and_holds_state` |
| `droidloom-supervisor` | **148 passed / 2 failed / 1 ignored** | 含补丁自带 `host_resolvers_are_the_ipv4_servers_the_cell_can_reach`、`a_lease_lists_each_resolver_once_and_at_most_four` |
| `droidloom-supervisor`（**纯净 `250fe9d` 对照**，`git worktree` + 独立 `CARGO_TARGET_DIR`） | 146 passed / **同样这 2 个 failed** / 1 ignored | ⇒ 失败与补丁无关：`physical_input_hotplug_cannot_create_nodes`、`stop_namespace_owner_terminates_pid1_without_waiting_on_uncaught_sigterm` 都需要 `unshare --user`，本宿主禁用（`PITFALLS` 同类记录：54 期报告 §3 已记「唯一 1 失败 = 宿主 unshare --user 被禁」） |

### 4.5 「补丁真的进了二进制」判据（不是靠源码 diff 自证）

见 `patches/local/droidloom-58/README.md` §3 的完整 `nm -S` 读数：只有预期函数尺寸变了（`press_key`/`repeat_key`/`release_key`
/`TextInput::update`），`enter`/`leave`/`update_keymap` 不变；`Resolvers::new` 符号只在我方树；`resolv.conf` 字符串上游 0 / 我方 1。

---

## §5 给 L0 的上机验收包（我不上机，设备面 L0 独占）

**「零写盘」定义**：不改分区/boot/AVB、不 `fastboot`、不重建镜像；只替换 `/usr` 下的包文件（runtime + image + 3 件宿主二进制 + `package.json`），
全程先备份、任一判据失败整批回滚（与 `scripts/droidloom-55-upgrade.sh` 同形态）。**base 包不动**：`packages` release 里唯一一枚 base 资产是 `droidloom-base-0.1.0-49-*`（54→58 未重发），设备现役 base 就是它；L0 若在 §5.2 第 2 步后看到 `pacman`/依赖提示缺 base，再按 §5.1 同法下 `base-0.1.0-49-aarch64` 补装（本轮未下、未核 sha，故不写进主路径）。

### 5.1 物料准备（宿主侧，按口径下载）

```bash
OUT=~/dl58 && mkdir -p $OUT && cd $OUT
timeout -k 10 900 aria2c -x16 -s16 -k1M -o image.tar.zst \
  https://github.com/denialwm/droidloom/releases/download/packages/droidloom-image-0.1.0-58-aarch64.pkg.tar.zst
timeout -k 10 900 aria2c -x16 -s16 -k1M -o runtime.tar.zst \
  https://github.com/denialwm/droidloom/releases/download/packages/droidloom-runtime-0.1.0-58-aarch64.pkg.tar.zst
sha256sum *.zst
# 期望（GitHub API digest 现查值）：
#   runtime  11 519 827 B  a4e8f1cb7cc36f9d930634b0b68209743a019b5a4ef57eb9303a4286d0c54f03
#   image    68 520 372 B  cff17644e38b40563d0ebe2fa27257ee08e5d896193b8dedb94dc0c1fd7f9242
mkdir -p runtime image && bsdtar -xf runtime.tar.zst -C runtime && bsdtar -xf image.tar.zst -C image
# 我方 3 件（本仓产物，已核 sha）
cp -a /home/xuqianhui/y700-elden/out/droidloom-58/runtime-bins/{droidloom-supervisor,droidloomd,droidloom-wayland} $OUT/
(cd $OUT && sha256sum -c /home/xuqianhui/y700-elden/out/droidloom-58/runtime-bins/SHA256SUMS)
rsync -a $OUT/ root@192.168.7.1:/tmp/droidloom-58/
```

### 5.2 设备上（root，一条条可回退）

```sh
# 0) 前置：备份（一次打包，回滚只需一条）
ts=$(date +%Y%m%d-%H%M%S); B=/root/droidloom-backup-58-$ts; mkdir -p $B
cp -a /usr/lib/droidloom/runtime /usr/lib/droidloom/images /usr/share/droidloom/package.json $B/
cp -a /usr/lib/droidloom/droidloom-package-helper $B/ 2>/dev/null || true
cp -a /usr/bin/droidloom-supervisor /usr/bin/droidloomd /usr/bin/droidloom-wayland $B/
sha256sum $B/* > $B/SHA256SUMS 2>/dev/null || true

# 1) 停（先 cell 后 daemon）
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus systemctl --user stop droidloom.service
systemctl stop droidloomd.service

# 2) 装 58 官方 runtime+image（保持 55 脚本的「整目录替换」口径）
rm -rf /usr/lib/droidloom/runtime
cp -a /tmp/droidloom-58/runtime/usr/lib/droidloom/. /usr/lib/droidloom/
cp -a /tmp/droidloom-58/image/usr/lib/droidloom/.  /usr/lib/droidloom/
cp -a /tmp/droidloom-58/runtime/usr/share/droidloom/package.json /usr/share/droidloom/package.json

# 3) 盖我方 3 件（顺序无关；三件必须同批，PITFALLS #776 的代次一致性）
install -m755 /tmp/droidloom-58/droidloom-supervisor /usr/bin/droidloom-supervisor
install -m755 /tmp/droidloom-58/droidloomd           /usr/bin/droidloomd
install -m755 /tmp/droidloom-58/droidloom-wayland    /usr/bin/droidloom-wayland

# 4) 起
systemctl start droidloomd.service
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus systemctl --user start droidloom.service
sleep 25
```

判据集（沿用 55 脚本八条，**判据 8 改写**见 §2 #13）：

```sh
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus droidloomctl status     # 1) 含 ready
adb devices                                                                    # 2) 10.177.0.2:5555  device
journalctl -u droidloomd -n 40 -o cat; runuser -u xuqianhui1001 -- env … journalctl --user -u droidloom.service -n 40 -o cat | grep -E 'ABI [0-9]+ != |panicked'   # 3) 无命中
systemctl --failed --no-legend                                                 # 4) 空
grep -o '"release": [0-9]*' /usr/share/droidloom/package.json                  # 5) "release": 58
ps -eo comm | grep -cE '^droidloom-wayla'                                      # 6) = 1（15 字符截断，别用 -x）
runuser -u xuqianhui1001 -- env … grim /tmp/c.ppm && wc -c </tmp/c.ppm         # 7) > 60000
strings /usr/lib/droidloom/droidloom-package-helper | grep -c /usr/sbin/runuser # 8) = 1（58 官方件自带；再对齐 sha 防错代次）
# 附加（本 lane 特有，必须采）
droidloomctl applications | tail -1                                            # = listed 17 Android applications
strings /usr/bin/droidloomd | grep -c /run/systemd/resolve/resolv.conf          # = 1（我们的 lease 补丁在位）
runuser -u xuqianhui1001 -- env … droidloomctl logs -n 300 > /tmp/dl58-logs.txt # 给 #74/#79 回复用
```

回滚一条：`rm -rf /usr/lib/droidloom/runtime /usr/lib/droidloom/images && cp -a $B/runtime $B/images /usr/lib/droidloom/ && cp -a $B/package.json $B/droidloom-package-helper* /usr/lib/droidloom/ && install -m755 $B/droidloom-supervisor $B/droidloomd $B/droidloom-wayland /usr/bin/` + 重启两个 unit。

**会话重启后复跑**：`ssh` 重连（或重启 greetd / 重新登录）后再跑判据 1/2/5/6/7 —— 55 期就是靠这一步抓到自启问题的。

### 5.3 `#74` 复测协议（tap + key 两段 `WAYLAND_DEBUG=1`）

author 的原话：*"a `WAYLAND_DEBUG=1` capture of the tap and the key would show which surface phoc gives the key to."*

```sh
# A) 打开 wayland 调试（不落盘、可撤：写进 user manager 环境，只影响之后启动的 unit）
runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1001/bus systemctl --user set-environment WAYLAND_DEBUG=1
# 停 cell → 起 cell（新的 droidloom-wayland 进程才带 WAYLAND_DEBUG）
… systemctl --user stop droidloom.service; … systemctl --user start droidloom.service; sleep 25

# B) 抓两段（宿主侧同时录，从 ssh 端重定向到本机文件）
… journalctl --user -u droidloom.service -f -o cat > /root/dl58-wayland-debug.log &
# B1「tap 段」：真手指点小红书号段输入框（一次 tap）
# B2「key 段」：点宿主 OSK 的 ⌫（一次）
#    ⚠ 注入触摸打不到 OSK 层表面（PITFALLS #761/#769）⇒ 必须真手指；对照组用 ydotool key 14:1 14:0

# C) 收
… journalctl --user -u droidloom.service --since '-5 min' -o cat > /tmp/dl58-tap-key.log
grep -nE 'zwp_text_input_v3@[0-9]+\.(enable|disable|commit|set_surrounding_text)|wl_keyboard@[0-9]+\.(enter|leave|key)' /tmp/dl58-tap-key.log
… droidloomctl logs -n 300 > /tmp/dl58-ctl-logs.txt
adb -s 10.177.0.2:5555 shell 'dumpsys input | head -80'   > /tmp/dl58-dumpsys-input.txt
adb -s 10.177.0.2:5555 shell 'dumpsys window displays | head -40' > /tmp/dl58-dumpsys-displays.txt
adb -s 10.177.0.2:5555 shell 'uiautomator dump /sdcard/u.xml && cat /sdcard/u.xml' > /tmp/dl58-ui.xml   # 号段框内容
# D) 撤调试
… systemctl --user unset-environment WAYLAND_DEBUG=1
```

**PASS / FAIL 读数（写死，避免事后解释）**：

| 判据 | PASS | FAIL |
|---|---|---|
| tap 段 | tap 后出现 `<- zwp_text_input_v3@N.enter (wl_surface@M)` 且随后 `-> zwp_text_input_v3@N.enable` + `.commit`；`droidloomctl logs` 有 `text-input editor=Some(… focused_task=…)` | 只有 `enter` 没有 `enable`（= `#65`/`focused_task` 层，挂在我们的 0002b），或连 `enter` 都没有（tap 没打到应用表面） |
| key 段 | `wl_keyboard@K.key (serial, time, **14**, 1)` —— 14 = evdev `KEY_BACKSPACE`；同段**没有** 174；`uiautomator dump` 里号段框字符数 **−1** | key 码是 **174**（osk-stub 未修那条）／`wl_keyboard.enter` 落在**别的 surface**（phoc 焦点问题，author 说的那半）／键收到了但 `uiautomator` 不变（Android 侧丢弃） |
| 对照 | `ydotool key 14:1 14:0` 仍能删一位（物理键盘通道未回归） | 物理通道也失效 ⇒ 问题在更下游（droidloom/Android），不是 OSK |

抓包**必须两段分开标记时间点**（`date` 打点），否则 journal 里 tap 与 key 混在一起无法归因。

### 5.4 `#79` 复测（author 要的三样）

1. **拉伸截图**：`grim` 前后各一张（旋转前/后），`wlr-randr` 记录 transform；判据 = 旋转后 Android 画面是否**仍非等比**（58 已含 `63d0443`，但 author 说该 GLES pass 只画 bootstrap display ⇒ 预期仍是「画面拉伸与否由 phoc 是否给 maximized 窗口发 configure 决定」）。
2. `droidloomctl logs -n 300`（旋转窗口内）。
3. 旋转时刻的 `WAYLAND_DEBUG=1` presenter 段（`xdg_toplevel.configure` 的 width/height 是否变化 + `wl_output` 旋转事件）。
   附 `dumpsys window displays` 旋转前后（Android 侧是否已翻转）。

---

## §6 issue 侧：作者在问什么 → 我们回什么 → 缺哪条证据（**本轮不发帖**）

**未发帖：等 release 58（= 57 超集）设备实测读数。** 发帖由 L0 在拿到 §5 的读数后执行；
三份回复都必须含：**AI 披露句**（"Written with AI assistance; the author reviewed every line, the measurements and decisions are ours."）+
**逐条引用对方原话** + **可复现命令/原始读数**（项目规则 §外发硬线；本轮只备料）。

### `#74`「Host OSK keys are dropped…」

| 作者在问什么 | 我们回什么 | 缺哪条证据 |
|---|---|---|
| *"Could you retest on release 57? If backspace still goes nowhere, a `WAYLAND_DEBUG=1` capture of the tap and the key would show which surface phoc gives the key to."* | ① 我们已 rebase 到 **58**（57 的严格超集，`63d0443`/`e22c6ff` 都在），复测读数 = §5.3 的 tap/key 两段原文；② 我方本地补丁里**确有一条**改键路由（`key_target() = focused.or(text_input.entered)`），它把键投给「`zwp_text_input_v3.enter` 的那个 surface」——如果 58 上仍需它，说明 phoc 的 `wl_keyboard.enter` 确实没跟着触摸走，这条**可以**作为 phoc 侧报告的实证（不是 droidloom 的锅）；③ 若 58 上**不需要**它也能退格，我们当场退役该补丁并在 issue 里写明 | tap 段 + key 段 `WAYLAND_DEBUG=1` 原文（键码 14 vs 174、`enter` 落在哪个 surface）、`uiautomator dump` 前后字符数、对照 `ydotool key 14:1` |

### `#79`「Rotation stretches composited display…」

| 作者在问什么 | 我们回什么 | 缺哪条证据 |
|---|---|---|
| *"we took your change (`63d0443`, credited), in release 57 … Could you post a screenshot of the stretch on phoc, with `droidloomctl logs -n 300` and `WAYLAND_DEBUG=1` output of the presenter around the rotation?"* | ① 确认 `63d0443` 已在 58 生效（我们从源码核对：`set_android_display_extent` + `*extent = Some(...)`）；② 接受他的解释（该 GLES pass 只画 bootstrap display），并把**我方 54 期的残余现象**重新归类：旋转后已开窗口保持旧 bounds = **phoc 不给 maximized 窗口发 configure**（他说的那半），不是 composer extent；③ 附我方 `dumpsys window displays` 旋转前后 + `grim` 两张 + presenter 段 `xdg_toplevel.configure` 原文 | 截图 2 张、`droidloomctl logs -n 300`、旋转时刻 `WAYLAND_DEBUG=1` 段、`wlr-randr` transform；**并且**需要一次「phoc 上 maximized 窗口在旋转后是否收到 configure」的判定（PASS = 收到新 `configure` 仍拉伸 ⇒ 另有原因；FAIL = 没收到 ⇒ 归 phoc） |

### `#58`（六项清单）

| 作者在问什么 | 我们回什么 | 缺哪条证据 |
|---|---|---|
| *"We took the `runuser` path fix (`e22c6ff` …), in release 57. The others need a device and some thought each: stop without `--forward-signals` …, host resolvers in the lease, start on launch/install, ready = user 0 unlocked, the APK desktop entry and hiding loop devices."* | 逐项对账：① **runuser** = 我们确认 58 生效（`strings helper \| grep /usr/sbin/runuser` = 1）⇒ 我方本地 004 退役；② **stop without `--forward-signals`** = 你们 58 的 `d6a695d` 已经修了（SIGKILL 路，带单测），我方本地方案（`sys.powerctl shutdown` 干净关机，~0.33 s，Android 会 sync）**降级为建议**：如果愿意在 `stop()` 里先 poweroff 再 SIGKILL 兜底，可省一次 fsync 风险；③ **host resolvers in the lease** = 我方本地补丁（`Resolvers` 1..=4，宿主 resolver 优先 + 公共兜底，跳过 loopback stub）在 58 上实测读数随附；④ 其余三项（start on launch/install、ready = user 0 unlocked、APK desktop entry / 隐藏 loop 设备）我们暂无新数据，不硬答 | ② 的「stop 是否仍需 10 s」实测（`time systemctl --user stop droidloom.service`）；③ 的 `dumpsys connectivity` DNS 列表 + 停 `droidloom-cell-net.service` 后仍 VALIDATED 的读数；④ 需要各自一次设备实验，本轮**不做** |

---

## §7 未做 / 卡点 / 越界

**未做（如实）**
1. **上机**：设备面 = L0 独占，本轮零 ssh 写、零 adb 写。因此「补丁在 58 上真的保住」的证据强度 = **源码 + 二进制符号 + 宿主单测**，不是设备读数（§4.5 已把边界写清）。
2. **issue 回帖**：硬禁。三条回复要点已备（§6），等 §5 读数。
3. **`droidloom-58-upgrade.sh` 未写**：任务是「上机步骤写进报告」，脚本派生属设备面（L0）。派生时要改两处：判据 8 改 sha 判据；`host-bins` 只装 3 件（不再含 `droidloom-package-helper`）。
4. **T55 的 OSK 174 那条**不在本仓（phosh-osk-stub lane），本轮只引用其结论，不重测。
5. **`droidloomctl logs` 的实际参数形态**未在主机核实（`droidloomctl --help` 需设备/构建产物运行；本机只有 aarch64 件）——§5 里的 `droidloomctl logs -n 300` 是按 author 原话写的，L0 若发现参数不同按 `--help` 调整。

**卡点**
- 唯一「不能在本轮闭环」的判据是**设备读数**（上机 + `WAYLAND_DEBUG` 抓包），这是任务边界的必然结果，不是能力缺口。
- `~/src/droidloom` 的本地 `main` 落后 132 个提交（从未跟随上游）。本轮**不动 `main`**（避免把设备在役血统搅乱），新分支与 `main` 无共同工作树冲突；若以后要「一条线」，建议 `main` 直接 fast-forward 到 `elden-rebase-58` 并在设备验证后打 tag。

**越界件：无。** 未碰 `scripts/bot-review-check.py`、`scripts/send-approval.sh`、`patches/upstream/rebase-20261204/`、`reports/d10-monitor-*`、`reports/t100-*`、`reports/bot-review-*`、`reports/drm-misc-next-*`、`TASKS/{UPSTREAM,G1,G2}.md`；未跑 `scripts/vk-identity.py`；未 `git push`、未发任何 `gh` 写 API、未发信。

**本轮新增/改动文件**
- `archive/20261219-reports-old/droidloom-rebase-58-20261204.md`（本文件）
- `patches/local/droidloom-58/{README.md,0001…,0002…,0003…}`
- `out/droidloom-58/runtime-bins/{droidloom-supervisor,droidloomd,droidloom-wayland,SHA256SUMS,ARCH.txt}`
- `out/droidloom-58-upstream/`（上游 58 runtime 包 + 解包对照件，只读参照）
- `~/src/droidloom` 分支 `elden-rebase-58`（3 个 `local:` 提交；`main` 未动；工作区 clean）
