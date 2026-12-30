# droidloom 上游跟读 · 2026-12-28（release 67 → 74 现查）

> 任务单 = `t-20261228-21374d`（`[droidloom][host] 跟进上游：最新 release/issues 只读现查与差异评估`），
> 上一轮基线 = `droidloom/reports/droidloom-upstream-follow-r127-20261217.md`（2026-12-17 现查，`v0.1.0-67` 齐平）与 `droidloom/local-patches/reports/droidloom-67-land-r128-20261217.md`（设备在役 67）。
> **零外发**（未评论/未开 issue/未发 PR）、**零设备动作**（未 ssh/adb/fastboot/qdl）、**零 git commit/push**、未改历史报告、未改 `TASKS/INDEX/PITFALLS/versions/AGENTS.md`。
> 现查时间窗 = **2026-12-28T02:39Z – 02:44Z**（UTC）；外部命令均 `timeout -k 5 …`；网络走环境既有 `https_proxy=http://127.0.0.1:7890`。
> 凭据：`GH_TOKEN` 本次从 `~/.config/pi-auto/tokens.env` 现读（`set -a; source …; set +a`，只报 `len=40`），**未打印、未落盘**。
> 证据分级：[实测] = 本机命令原始输出；原始文件在 `droidloom/reports/artifacts/droidloom-follow-20261228/`。

## 0 结论（先数字）

| 项 | 本轮读数 | 判 |
|---|---|---|
| 上游最新 release | **`v0.1.0-74`**，published **2026-12-25T19:17:08Z**（比上轮 `v0.1.0-67` **多 7 个代次**：68/69/70/71/72/73/74） | 有更新 |
| 最新 tag | `v0.1.0-74 = 268b2283bc575a732fab3a76ed8c04ce3167b0fd`；tags 最大 74（`tags.txt`） | — |
| `main` HEAD | **`268b228`「Package release 74」**，committer date `2026-12-25T18:45:59Z` ⇒ `v0.1.0-74..main = 0` | 齐平 |
| 设备在役 | **67**（r128：`APPLY_RC=0` / 8/8 PASS；本轮零设备动作，未复核） | 落后 7 代 |
| 67→74 源码距离 | **61 commits / 184 files / +33 547 −1 431** | 大增量 |
| keep 面 @74 | `text_input.rs` 的 `held` = **0 命中**（且 67..74 **无提交**触及该文件）；`key_target` 全树 = **0**；`packaging/` 无 `debian/`（**0**）；aarch64 `droidloom-base` **仍 0.1.0-49** | **四件 keep 全部仍成立** |
| 重打预检 | `droidloom-67/{0002,0003}` 对 `v0.1.0-74` 干净树 `git apply --check` = **rc=0 / rc=0**，按序 apply = **rc=0** | **无手工冲突** |
| 我方 4 条 open issue | `#119` **closed**（12-21，release 68 相机 portal）、`#130` **closed**（12-23，判 Android 侧）、`#106` **仍 open 零回复 22 天**、`#121` **仍 open 零回复 15 天** | 2 条被上游收口 |
| `#136` | **closed 2026-12-21T16:19:13Z**，bot 回复「release 68 lets an app keep running while its window is hidden」 | 已被 68 收口 |
| 本轮外发 | **0** | 无触发 |
| 新 taskboard 跟进单 | **`t-20261228-11afa9`**（draft，key `droidloom-upstream:release-74-upgrade-decision`）：67→74 升级裁决 | 待裁 |

## 1 上游现查表（时间 / URL / 命令 / 数字）

URL = `https://github.com/denialwm/droidloom`（API = `https://api.github.com/repos/denialwm/droidloom`，经 `gh api`）。

| 项 | 读数 | 命令（原始输出文件） |
|---|---|---|
| 仓元数据 | `default_branch=main`、`pushed_at=2026-12-25T19:17:08Z`、`updated_at=2026-12-28T00:16:58Z`、`open_issues_count=41`、`forks_count=64` | `gh api repos/denialwm/droidloom` → `repo-meta.json` |
| 最新 10 条 release | `v0.1.0-74` 12-25T19:17:08Z / `-73` 12-24T21:59:02Z / `-72` 12-24T14:25:00Z / `-71` 12-23T20:09:25Z / `-70` 12-23T13:56:04Z / `-69` 12-21T16:57:12Z / `-68` 12-21T16:10:16Z / `-67` 12-17T09:51:14Z / `-66` 12-12T16:57:07Z / `-65` 12-12T15:27:16Z | `gh api 'repos/denialwm/droidloom/releases?per_page=10' --jq '.[]\|"\(.tag_name)\t\(.published_at)\t\(.id)"'` → `releases.txt` |
| 最新 tag | `v0.1.0-74 = 268b228…`；`-73 = e5746b5`；`-72 = cfb6deb`；`-71 = d2ceea0`；`-70 = 00fef68`；`-69 = dcbf7c0`；`-68 = a973af7`；`-67 = 7fc42b5` | `gh api 'repos/denialwm/droidloom/tags?per_page=30'` → `tags.txt` |
| `main` HEAD | `268b2283bc575a732fab3a76ed8c04ce3167b0fd`「Package release 74」`2026-12-25T18:45:59Z` | `gh api repos/denialwm/droidloom/commits/main` → `main-head.json` |
| 68–74 release 正文 | 已逐条取全文（`git` 侧交叉核对 commit 标题） | `gh api repos/denialwm/droidloom/releases/tags/v0.1.0-{68..74}` → `releases-68-74-bodies.txt` |
| 裸镜像 | `git clone --bare https://github.com/denialwm/droidloom.git` → `out/droidloom-follow-20261228/upstream.git`（`.gitignore` 已忽略 `/out/`）；`git fetch --tags` rc=0；14 个 `v0.1.0-*` tag 在本地 | `out/droidloom-follow-20261228/upstream.git`（**未**在任何本地源树 fetch，本轮不存在 `~/src/droidloom`） |
| 仓库体积 | `size=5 645 KB`（api） | 同上 |

### 1.1 68→74 release 说明要点（与我方关系）

| release | published | 说明条目（节选） | 与我方 |
|---|---|---|---|
| **68** | 12-21T16:10Z | 「Android apps use the host's webcams through the Camera portal (**droidloom#119**)」；「droidloom-wayland: say when a hidden window keeps running」；「An app can keep running while its window is hidden」；「Codec2 … move to droidloom-c2」；「Pens reach Android as a stylus」；「Sign the pacman repository」；widgets 一大组；gui（GPUI） | **直接收口 #119 与 #136**；输入面是 stylus，不触 key routing |
| 69 | 12-21T16:57Z | 「droidloom-runtime depends on **droidloom-gui**」「Releases ship droidloom-gui for both architectures」 | 升级包袱：新包 |
| 70 | 12-23T13:56Z | 双栏点击（#175）、ARM64 硬解 <128x128（#180）、镜像自带 WebView（#183）、`share_user_folders`（#178） | 无 |
| 71 | 12-23T20:09Z | 音频延迟不增长、PipeWire 512 frames（#186）、openSUSE（#131） | 无（非我方 #130） |
| 72 | 12-24T14:25Z | Android 构建源文件、损坏 app 列表不删数据 | 无 |
| 73 | 12-24T21:59Z | ARM64 readlink（#64）、frame lanes、`framework: fix OSK auto-open, multi-window reporting, and overlay hiding`（`adbbd1e`） | OSK 修复在 **framework 侧**（`HostInputMethod`/`EditorVisibility`/`DroidloomTaskBackend`），**未触** `graphics/droidloom-wayland/src/text_input.rs` |
| 74 | 12-25T19:17Z | `framework: show and activate host-hidden tasks on external activity starts`（`a2d060c`） | 与 #136/keep_running 同族；不触 keep 面 |

## 2 与 `v0.1.0-67` 的差异（`7fc42b5` → `268b228`）

命令（原始输出 `diff-67-74.txt`、`keep-surface-74.txt`）：

```sh
git -C out/droidloom-follow-20261228/upstream.git log --oneline v0.1.0-67..v0.1.0-74   # 61 行
git -C … diff --shortstat v0.1.0-67 v0.1.0-74                                          # 184 files changed, 33547 insertions(+), 1431 deletions(-)
git -C … diff --numstat v0.1.0-67 v0.1.0-74
```

### 2.1 变更面（按目录，按体量排序）

| 区域 | 文件 | +/− |
|---|---|---|
| `gui/`（新增，GPUI 窗口） | 14 | +9 595 / −0 |
| `android/media` | 25 | +6 681 / −681 |
| `runtime/` | 33 | +5 368 / −169 |
| `android/framework` | 34 | +5 222 / −184 |
| `graphics/droidloom-wayland` | 13 | +3 986 / −94 |
| `android/surfaceflinger` | 1 | +472 / −0 |
| `android/inputflinger` | 3 | +447 / −2 |
| `tools/` | 12 | +381 / −46 |
| `docs/` | 9 | +252 / −54 |
| `graphics/droidloom-input-protocol` | 1 | +266 / −5 |
| `android/{camera,aosp-patches,device,selinux-compat,gpu}` | 22 | 其余 |
| `packaging/` | 7 | +30 / −5 |
| 顶层（`Android.bp`/`install.sh`/`README.md`/`.github`/`Cargo.lock`/`THIRD_PARTY.md`/`assets`） | 7 | 小 |

`graphics/droidloom-wayland` 13 个文件：`widgets.rs +2323`（新）、`tablet.rs +518`（新）、`keep_running.rs +95`（新）、`main.rs +366`、`input.rs +118/−4`（**stylus 路由**）、`layers.rs/notifications/title_bar/density/activation/gpu_layouts` 小改，**`text_input.rs` 不在其中**。

### 2.2 keep 面四条逐条核对（对 `v0.1.0-74`）

| 判据 | 74 读数 | 判 |
|---|---|---|
| `git log --oneline v0.1.0-67..v0.1.0-74 -- graphics/droidloom-wayland/src/text_input.rs` | **空**（0 提交） | #8 keep 面未动 |
| `git grep -n held v0.1.0-74 -- graphics/droidloom-wayland/src/text_input.rs` | **rc=1（0 命中）** | #8 仍 keep |
| `git grep -n key_target v0.1.0-74`（全树） | **rc=1（0 命中）** | #9 仍 keep |
| `git ls-tree -r --name-only v0.1.0-74 -- packaging \| grep -i debian` | **rc=1（0 命中）**；`packaging/` 顶层 = `arch cell-spec-* compat environment.d fedora home ime install-* licenses location nixos org.droidloom.confirm-credential.policy systemd tests verify-bundle` | #21 仍 keep（上游候选） |
| `gh api …/releases/tags/packages` 的 aarch64 base | **只有 `droidloom-base-0.1.0-49-aarch64.pkg.tar.zst`**（903 293 629 B，sha256 `40712a6e…9473`） | base 仍 49（同 #112 by design） |

旁注（不改变 keep 判词）：`docs/contracts/text-input-v1.md` 67..74 **有改**（+11/−6）——把「panel dismissal」段改写成「`onStartInput` 不开键盘，等 `onShowInputRequested`；同任务内同步切焦点保持面板、切任务/结束输入清可见性」。这是**文档契约随 framework（73 的 `adbbd1e`）更新**，落在 Android 侧 headless IME，**不涉** `graphics/droidloom-wayland/src/text_input.rs` 的 `held` 形态；`#74`（键路由）判词仍为「已拒/keep」。

### 2.3 重打预检（若决定升 74）

```sh
W=out/droidloom-follow-20261228/preflight-74/src        # git archive v0.1.0-74 | tar -x
git apply --check droidloom/local-patches/patches/droidloom-67/0002-*.patch   # rc=0
git apply --check droidloom/local-patches/patches/droidloom-67/0003-*.patch   # rc=0
git apply 0002 && git apply 0003                                              # rc=0 / rc=0
# git diff --stat: main.rs 14 (+12/−2) / text_input.rs 65 (+63/−2)
```

原始输出 `preflight-74.txt`。⇒ 74 上重打**无手工冲突**（`main.rs` 多了 366 行仅产生 hunk 偏移）。

### 2.4 升级包袱（67 脚本要改的点，供下一轮派生 `droidloom-74-upgrade.sh`）

| 面 | 67 | 74 | 处理 |
|---|---|---|---|
| 包依赖 | `depends=(droidloom-image glibc …)` | **`depends=(droidloom-image droidloom-gui …)`**（69 起） | 单独装包路径须**一并装 `droidloom-gui-0.1.0-74-aarch64`**（9 418 443 B，sha256 `3c244074…4275`） |
| `packaging/install-runtime` 必需件 | 无 polkit 项 | 新增 `usr/share/polkit-1/actions/org.droidloom.confirm-credential.policy`（required 检查 + `install -D`） | 备份/装后非空不变量要覆盖该路径（系统路径，不在 `/usr/bin`） |
| `/usr/bin` 二进制名单 | 8 个（`droidloomd ctl applications audio gpu-server devices supervisor wayland`，`install-runtime` 的 for 循环口径） | **逐字相同 8 个** | 口径不变；r128 设备侧记 `/usr/bin/droidloom*` **10 件**（差额来自非 runtime 安装件/gui 侧），下轮上机前现核 |
| image / 服务面 | 276 framework 服务（67 实测） | 68 起新增 widgets/keep_running/camera portal 面，未实测 | 上机窗口现核 `systemctl --failed`=0 + 八判据 |
| 仓库签名 | 无 | 68 起「Sign the pacman repository with the APT and DNF key」 | 我方升级走下载 tarball，不依赖 pacman 仓库签名；仅登记 |
| 重打 | `patches/local/droidloom-67/` | 若升需新建 `patches/local/droidloom-74/` | 预检已 rc=0 |

**判词**：74 是**功能增量**（gui / widgets / stylus / camera portal / keep-running / 首启尺寸 / 音频 quantum / OSK framework 修复），**不是判据面修复**；设备在役 67 无已知缺陷压力，但错过 7 代功能（含 #119 相机 portal、#136 keep-running）。是否升 = **待裁**（已建草稿单 `t-20261228-11afa9`）。

## 3 issue 现查

### 3.1 我方 4 条 open（逐条判词）

| issue | 上轮（12-17） | 本轮（12-28） | 判词 | 证据 |
|---|---|---|---|---|
| `#106` Debian/arm64 打包 | open / c=1（我方）/ updated 12-06 | **open / c=1 / updated 2026-12-06T12:15:50Z**（未变） | **零回复（22 天）；不催**；74 仍无 `packaging/debian/`、38 条 `.deb` 全 amd64（**arm64 deb = 0**） | `watchlist-issues.tsv`、`packages-assets.txt` |
| `#119` 相机转发 | open / c=1（我方 12-12） | **closed 2026-12-21T16:18:57Z / c=2**；新增 `synthia-si[bot]` `7918771603`：「Release 68 brings host webcams to desktops … Camera portal … BGRx, NV12, I420, YUY2, UYVY, MJPEG … cameras off until you turn them on（`~/.config/droidloom/camera-v1.json`）」 | **上游已实现并收口**（68）；`runtime/droidloom-devices/src/webcam.rs`、`gui/src/droidloom.rs` 在 74 在位 | `comment-119-last.md`；`git grep -ln camera-v1 v0.1.0-74` |
| `#121` 传感器 HAL/端点 | open / c=1（我方 12-13） | **open / c=1 / updated 2026-12-13T13:58:54Z**（未变） | **零回复（15 天）；不催**；74 树 `git grep -n android.hardware.sensors v0.1.0-74` rc=1、`git grep -n '"sensors"' v0.1.0-74` rc=1、`git log v0.1.0-67..v0.1.0-74` 无 sensor 提交 ⇒ 上游仍未做 | `watchlist-issues.tsv` + 本表命令（[实测]） |
| `#130` 音频 `opControlAudio` 静音 | open / c=0 | **closed 2026-12-23T15:10:16Z / c=3**；我方 12-21 复测（`7912576868`）→ bot `7997656369`：「With the display on, the player is not muted … The silence came from Android itself: it mutes players without a media foreground service while the display is off. Closing this, as there is nothing to fix in Droidloom here.」 | **上游判「非 Droidloom 缺陷」收口**；已由下游追访覆盖（`droidloom/audio/reports/droidloom-issue130-followup-20261221.md`、`droidloom-audio-check-criterion-20261227.md`），本轮不再起动作 | `comment-130-last.md` |

### 3.2 `#136`（xdg_toplevel suspended）与 68 说明交集

| 项 | 读数 |
|---|---|
| 状态 | **closed 2026-12-21T16:19:13Z**，c=1，作者 `pioner14`（12-16 开） |
| 收口评论 | `synthia-si[bot]` `7918780906`：「Release 68 lets an app keep running while its window is hidden … The choice is per app … `echo '{"packages": ["PACKAGE.NAME"]}' \| sudo tee /var/lib/droidloom/users/$(id -u)/keep-running-v1.json` … On Denial, minimizing a window or locking the screen still stops the app, as before.」 |
| 与 68 说明交集 | ✅ 完全对应 68 的两条条目（「droidloom-wayland: say when a hidden window keeps running」+「An app can keep running while its window is hidden」）；74 树在位 `runtime/droidloom-supervisor/src/keep_running.rs`、`runtime/droidloom-contracts/src/keep_running.rs`、`graphics/droidloom-wayland/src/keep_running.rs` |
| 对我方影响 | 旁证类，**不触** `text_input.rs`/`key_target`，不改 T110 #8/#9/#19 判词；我方 `droidloom-supervisor-repro.sh` 的 r1-mounts skip 分支不受影响；若升 74 可顺带验 keep-running 新开关（非本轮任务） |

### 3.3 其余历史关注项（无新证据）

`#112` closed（by design，base 仍 49）/ `#74` closed（「We're not taking the patch」）/ `#65` closed（52 confirmed fixed）/ `#111` closed —— 四条第 1 轮读数逐字未变（`watchlist-issues.tsv`）。

### 3.4 全局 issue 扫描（since 2026-12-16，89 条；`issues-since-1216.tsv`）

- 总量：**202 条 issue（open 41 / closed 161）**，**open PR = 0**（search API；与 `open_issues_count=41` 一致）。
- `involves:xiaquwan1001` 命中 **13 条**，**全部是历史条目**（#48/#65/#67/#69/#74/#75/#79/#106/#111/#112/#119/#121/#130），**无新点名**。
- 12-16 之后新开且与我方可能有交集（仅登记，不外发）：

| issue | state | c | created | 标题/主题 | 与我方关系 |
|---|---|---|---|---|---|
| `#194` | open | 0 | 12-25 | Android apps get mouse input as a mouse, not a finger | **输入家族**（指针语义，非键路由） |
| `#196` | open | 0 | 12-25 | WhatsApp's phone number entry ignores touch: fingers carry no touchscreen device (patch included) | **输入家族**（touch device 分类；旁证） |
| `#179` | open | 0 | 12-21 | droidloom-wayland: add option to hide tablet tool cursor over Android windows | stylus/指针面（68 新一代跟进） |
| `#187` | open | 0 | 12-24 | Host Wayland clipboard wiped ~13 ms after every copy（`ClipboardBridge` echo loop） | 无 |
| `#188` | open | 0 | 12-24 | Droidloom materializes 256 empty loop devices … leaves them behind | 无 |
| `#201` | open | 0 | 12-27 | Camera frame conversion holds one core, ~6 fps (Pixel 5a, patch) | 相机（68 portal 之后的新面） |
| `#203` | open | 1 | 12-27 | SM8845 Adreno 829：SurfaceFlinger abort + gpu faults | 无（他机型） |
| `#195` | open | 0 | 12-25 | Adreno 740: Vulkan GPU hangs on 0.1.0-73 | 无（他机型） |
| `#204/#202/#200/#199/#198/#197/#193/#192/#191/#190/#189/#185/#184/#181` 等 | open | — | 12-21…12-27 | gui/density、gcc-libs、flicker、oomd、LocalSend、NixOS .desktop、GNOME busy cursor、VPN 等 | 无 |
| `#137` closed（Windows Support）、`#134` closed、`#133` open（Render） | — | — | — | 上轮已见 | 无 |

- 新开条目里**无一条**点名我方、**无一条**要求我方回应；按 T110 纪律（同仓每轮 ≤1 外发、不催）本轮 **0 外发**。

## 4 本轮外发 / 发送状态

| 项 | 读数 |
|---|---|
| 外发 | **0 条**（无 comment / 无 issue / 无 PR） |
| 判断依据 | 我方 4 条：`#106/#121` 零回复（无新触发），`#119/#130` 已 closed（`#130` 的 closed 由下游报告已覆盖，`#119` 已由上游实现）；`#136` 已 closed；新 issue 无点名 ⇒ 不满足任一回帖触发；`#130` 的 closed 无「评论重开」必要（bot 已写明「若在屏亮+应用在前台复现请回复重开」，我方 12-21 复测即屏亮且已回帖） |
| `out/github-*` | 未创建（无发送 ⇒ 无 SENT.md） |
| 草稿 | 无新草稿（本轮无需发） |

## 5 taskboard

| 项 | 读数 |
|---|---|
| 本任务 | `t-20261228-21374d`：`claim`（token `3a99ea72…`，ttl 4h）→ 完成 `done --gate pass` |
| 新建跟进单 | **`t-20261228-11afa9`**（state `new`，**draft**，level p1/priority 2，**idempotent key `droidloom-upstream:release-74-upgrade-decision`**）：`[droidloom][decision] 上游 v0.1.0-74 现查：设备 67→74 差 7 代 / 61 commits，重打预检已过，待裁是否升级`。幂等已复验（同 key 不同 payload 报 `idem-conflict`，同 payload 复用既有单） |
| 建单理由 | 出现**新 release 7 个代次**与**重打预检已过**这两条可执行前提，但「是否升 74」属用户/父会话裁决（r127 已记「待裁」），故只建草稿单承接裁决与后续派生，不自动派 worker |
| 未建单的项 | `#106/#121` 零回复 → 无新动作，**不建单**（原有 issue 就是跟踪载体）；`#119/#130/#136` 已 closed 且 `#130` 已有下游追访报告 → **不建单**；`#119` 对应的下游相机桩 `droidloom/camera/patches/droidloom-camera-stub-20261212` 是否 retire 属 T110 台账判词（本轮不改台账，写进 §6 判据） |

## 6 下一步 + 判据

1. **升 74 的裁决（主）**：`t-20261228-11afa9`。若裁「升」⇒ 下一轮：派生 `droidloom/scripts/droidloom-74-upgrade.sh`（自 67 逐字派生）+ 处理 §2.4 两点（`droidloom-gui` 包、polkit policy 路径）+ 重打到 `droidloom/local-patches/patches/droidloom-74/`（预检已 rc=0）+ 设备窗口上机。
   验收判据：`release=74`、`systemctl --failed`=0、`droidloomctl status` ready、八判据 8/8、helper `runuser` 判据在位、`PITFALLS #913` 三处仍在、`/usr/bin/droidloom*` 非空无 0 字节（含新 gui 件现核）。
2. **等回复触发（零成本）**：`#106`（c=1）、`#121`（c=1）任一出现维护者回复（评论数 > 1 或出现非 `xiaquwan1001` 评论）⇒ 下一轮回帖（同仓每轮 ≤1；发前查重 + AI 披露 + 每条论断可复现）。
3. **T110 台账复核点（下一轮做，不在本轮）**：
   - `#21`（Debian 打包）keep 判据：若上游出现 `packaging/debian/` 或 packages release 出现 `arm64/aarch64` 的 `.deb`（本轮 `grep '\.deb' | grep -icE 'arm64|aarch64'` = **0**）⇒ retire 候选。
   - 相机桩 `droidloom/camera/patches/droidloom-camera-stub-20261212`（#119 的落点）：上游 68 已实现 host webcam portal ⇒ **retire 候选**（判据：`git grep -ln camera-v1 v0.1.0-74` 非空 + `#119` closed；已满足，待台账收口）。
   - `#8/#9`（`text_input.rs held` / `key_target`）：70 判据仍 `git grep` rc=1 ⇒ **keep 不变**。
4. **跟读 `#136` 后续**：已 closed；若 68 之后出现 `keep_running`/`suspended` 相关新 issue 或 75 说明再次触及 ⇒ 回看 T110 #9/#19 是否受影响（本轮无）。

## 7 限制

- **零设备动作**：设备在役 `release=67` 取自 `droidloom/local-patches/reports/droidloom-67-land-r128-20261217.md`（12-17/18 上机实测），**本轮未 ssh/adb 重新测**；若期间设备已变（并发 lane），本报告不覆盖。
- **74 未构建、未上机**：只用 `git apply --check`/apply 验证两件 local 补丁可重放；未编译 74 的 `droidloom-wayland`/`droidloom-supervisor`/`droidloomd`/`droidloom-gui`，未跑 `cargo test`，未验 74 的 widget/stylus/camera portal 在 aarch64 设备的运行时行为。
- **issue / release 读数是 2026-12-28T02:39–02:44Z 窗口快照**；`issues-since-1216.tsv` 为 `state=all&sort=updated&since=2026-12-16 external` 的 89 行，非全量（全量计数 202 open 41 来自 search API）。
- **镜像位置**：`out/droidloom-follow-20261228/upstream.git`（裸克隆，`/out/` 已 gitignore；本轮不存在 `~/src/droidloom`，未在其内 fetch/checkout）；预检树 `out/droidloom-follow-20261228/preflight-74/src`。
- **凭据**：`GH_TOKEN` 只经 `source ~/.config/pi-auto/tokens.env` 现读进进程环境，未 echo/未写入任何文件/未进报告。
- **未改 SSOT**：`TASKS/**`、`INDEX.md`、`PITFALLS/**`、`upstream/versions/upstream-watch.tsv`、`AGENTS.md`、`droidloom/local-patches/**` 均未触碰；未 `git commit`/`push`。
