# droidloom 上游跟读 + T110 对账 · 第一百二十七轮 lane C（2026-12-17）

> lane C（任务书 = r127 PLAN.md lane C；用户第 3 项「droidloom 检查上游，跟进」）。**零设备动作**（未 ssh/adb/fastboot/qdl/launch/重启）、**零外发**、**零 git commit/push**、未改 `TASKS/INDEX/PITFALLS/versions/AGENTS.md`。
> 上游只读面 = 独立裸仓库镜像 `out/droidloom-r127-20261217/upstream.git`（`git clone --bare --shared ~/src/droidloom` ⇒ alternates 只读引用 `~/src/droidloom/.git/objects`，再 `git fetch --tags https://github.com/denialwm/droidloom.git`）；**对 `~/src/droidloom` 零写入**（未在其内 fetch/checkout）。
> 证据分级：[实测] = 本机命令原始输出，原始文件在 `reports/artifacts/r127/DROIDLOOM-UPSTREAM-FOLLOW/`。现查时间窗 = **2026-12-17T11:10Z – 11:18Z**（UTC）。网络走 `https_proxy=http://127.0.0.1:7890`，外部命令均 `timeout -k 5 …`。

## 0 上游现查表（时间 / URL / 数字）

| 项 | 读数 | 命令（原始输出文件） |
|---|---|---|
| 最新 release | **`v0.1.0-67`**，published **2026-12-17T09:51:14Z**（今日）；其下 `-66 2026-12-12T16:57:07Z` / `-65` / `-64` / `-63 2026-12-04T16:08:08Z` / `-62` / `-61` / `-60` / `packages 2026-09-11T13:09:20Z`（共 9 条） | `gh api 'repos/denialwm/droidloom/releases?per_page=10' --jq '.[]\|"\(.tag_name)\t\(.published_at)"'` → `releases.txt` |
| 最新 tag | **`v0.1.0-67` = `7fc42b5`**（`7fc42b50a3d3395e761d0786dc3d0cc9d4268b0b`）；tags 列表 `v0.1.0-67/66/65/64/63/62/61/60/packages` | `gh api 'repos/denialwm/droidloom/tags?per_page=20'` + `git ls-remote`/fetch 到 `upstream.git` |
| `origin/main` HEAD | **`7fc42b5`「Package release 67」**，committer date `2026-12-17T09:38:25Z`（= `+01:00 10:38:25`）；与 `v0.1.0-67` 同一 sha ⇒ `v0.1.0-67..gh/main = 0` | `gh api repos/denialwm/droidloom/commits/main`；`git -C upstream.git rev-parse v0.1.0-67^{commit} gh/main` |
| 仓元数据 | `default_branch=main`、`pushed_at=2026-12-17T09:51:13Z`、`open_issues_count=32`、`forks_count=50` | `gh api repos/denialwm/droidloom --jq …` |
| release 67 正文变更（2 条） | ① *Android apps get UnifiedPush through the session's distributor* ② *Settings can let an Android app run in the background or not* | `gh api repos/denialwm/droidloom/releases/tags/v0.1.0-67 --jq .body` |
| 66→67 源码距离 | **3 commits**（`80f4038` Settings background / `37ad5e1` UnifiedPush / `7fc42b5` Package release 67）；**15 files, +1190/−5**；`graphics/droidloom-wayland/` 仅 `main.rs +3`（挂 `mod push` + `push::Bridge::start`）与新增 `push/mod.rs +651`；**`text_input.rs` 未动** | `git -C upstream.git log --oneline v0.1.0-66..v0.1.0-67`；`diff --stat` → `diff-66-67.txt` |
| packages release（aarch64 包） | 总资产 **289**；aarch64 **image/runtime 到 67**：`image-67` 69 424 686 B（sha256 `f46a4769…`）、`runtime-67` 12 058 391 B（sha256 `92ffbc8b…`）；对照 `image-66` 69 421 197 B（`96b64134…`）、`runtime-66` 11 997 778 B（`8eb01a80…`） | `gh api 'repos/denialwm/droidloom/releases/tags/packages' --paginate --jq '.assets[]…'` → `assets-66-67.txt` |
| aarch64 `droidloom-base` | **仍只有 `droidloom-base-0.1.0-49-aarch64.pkg.tar.zst`（903 293 629 B）** ⇒ `#112` 的「base 停 49」现态在 67 仍成立（`#112` 已 by design closed） | 同上 → `base-assets.txt` |
| 本地 `~/src/droidloom` | 只读核对：`main = 3908d66`（1 条本机提交，见 T110 #22）；工作分支 `elden-rebase-61 = 4fd8fc3`（= 61 + 2 条 local: `c08be2d` held / `4fd8fc3` key_target）；未 fetch/未 checkout | `git -C ~/src/droidloom rev-parse/log` → `local-tree.txt` |

### 0.1 关注 issue 现查（state / comments / 最后更新；含历史贴文有无维护者回复）

| issue | state | comments | created | updated | 最后一条评论 | 判 |
|---|---|---|---|---|---|---|
| `#106`（Debian/arm64 打包，T110 #21 的落点） | **open** | **1** | 2026-12-06T04:22:36Z | 2026-12-06T12:15:50Z | 我方 `xiaquwan1001` `7457230175`（2026-12-06T12:15:50Z） | **零回复（11 天）**；不催 |
| `#74`（宿主 OSK 键路由，T110 #9） | closed | 3 | 2026-11-29T02:36:46Z | 2026-12-04T12:38:29Z（closed 同刻） | 维护者 bot `synthia-si` `7411720893`：「We're not taking the patch…」 | 维持「已拒」；keep |
| `#65`（text input / showSoftInput，T110 #8 家族） | closed | 4 | 2026-11-27T14:01:51Z | 2026-11-28T22:25:57Z（closed 2026-11-28T17:02:27Z） | 我方 `7246731211`（52 复测 confirmed fixed） | 维持；`held` 形态仍无跟踪 issue；keep |
| `#112`（aarch64 base 停 49） | **closed** | 1 | 2026-12-08T00:38:52Z | 2026-12-12T15:28:25Z | bot `7654329036`：「This is by design…」 | 已 by design 收口；base 仍 49 |
| `#119`（相机转发，我方 12-12 评论） | **open** | **1** | 2026-12-11T09:47:49Z | 2026-12-12T09:35:14Z | 我方 `7649240748`（2026-12-12T09:35:14Z） | **零回复（5 天）**；不催 |
| `#121`（传感器 HAL/端点，我方 12-13 评论） | **open** | **1** | 2026-12-12T10:40:32Z | 2026-12-13T13:58:54Z | 我方 `7673623129`（2026-12-13T13:58:54Z） | **零回复（4 天）**；不催 |
| `#130`（音频 `opControlAudio` 静音，我方 12-15 新开） | **open** | **0** | 2026-12-15T03:53:58Z | 2026-12-15T03:53:58Z | —（无评论） | **零回复（2 天）**；不催 |

- **本项目历史贴文有无维护者回复**：逐条查了 `#106/#119/#121/#130`（我方四条 open）的 `/comments`，**全部只有我方自己（或 0 条）评论，零维护者回复**（原始输出 `watchlist.txt`）；`gh api notifications` 对 denialwm/droidloom **无任何 mention/author 通知**（当前通知全是 pi-*/gopeed 的 CI）。
- 仓全局：**135 条 issue（open 32 / closed 103）**（`issues-all-by-updated.txt`，`state=all&per_page=100 --paginate`）。

### 0.2 12-15 之后新开 / 活跃 issue（非我方条目，无点名）

| issue | state | c | created | 作者 | 标题（摘要） | 与我方关系 |
|---|---|---|---|---|---|---|
| `#131` | open | 1 | 12-15T08:14:12Z | synthia-si[bot] | openSUSE Tumbleweed RPM 404 / libgcc_s1 | 无 |
| `#132` | open | 4 | 12-15T12:08:33Z | WynnCr | Play Store 打开报错 | 无（社区在 #132 内自答：注册 android id） |
| `#133` | open | 0 | 12-15T14:53:16Z | ColdWindScholar | Render seems not work properly | 无 |
| `#134` | **closed** | 1 | 12-16T00:02:47Z | ahmedmbarektorjmene | 用原生 AOSP ART 替换系统镜像 | bot 12-16 收口「this isn't a direction…」 |
| `#135` | open | 0 | 12-16T06:22:55Z | zehuajun | x86_64 镜像缺 Intel Vulkan 驱动 | 无（x86_64） |
| `#136` | open | 0 | 12-16T13:36:28Z | pioner14 | 隐藏 workspace 上 `xdg_toplevel suspended` 被当「送后台」，app 被停 | **旁证**（与 suspend/后台语义同族；不触 `text_input.rs`/`key_target`，不改 T110 判词） |
| `#137` | open | 0 | 12-17T10:01:56Z | AssabTigleG | Windows Support | 无 |

## 1 T110 最新对账（对 `v0.1.0-67` = `7fc42b5` 现算）

### 1.1 自动退役判据（两条 + 已含 6 件的祖先复核）→ **不成立 / 全部 YES**

命令（原始输出 `t110-recheck-67.txt`）：`git -C out/droidloom-r127-20261217/upstream.git …`

| 判据 | 67 读数 | 判 |
|---|---|---|
| `merge-base --is-ancestor {8fea479,55ceff2,d6a695d,e22c6ff,63d0443} v0.1.0-67`（覆盖 T110 #7/#10/#11/#12/#13/#16 六件） | **5/5 YES** | 「上游已含」六件维持 retire |
| `git grep -n held v0.1.0-67 -- graphics/droidloom-wayland/src/text_input.rs` | **rc=1（0 命中）** | #8 **keep** |
| `git grep -n key_target v0.1.0-67`（全树） | **rc=1（0 命中）** | #9 **keep** |
| `git ls-tree -r --name-only v0.1.0-67 -- packaging \| grep -i debian` | **0 命中**（`packaging/` = `arch fedora nixos compat home ime systemd tests …`） | #21 **keep（上游候选）** |
| 裸词风险说明 | `git grep -n held v0.1.0-67`（全树）有大量命中，但**均在 `layers.rs`/`input.rs`/`clock.rs`/SF patch/audio 等处**，`text_input.rs` 内 0（`held_textinput=0` for 64/65/66/67 逐代）；与 T110 #8 无关 | 判词不受裸词干扰 |

### 1.2 台账 22 行逐行判词（本轮对 67 现算；上一轮基线 r36/r49/r69/r96）

| # | 下游件 | 判词 | 本轮依据（对 v0.1.0-67） |
|---|---|---|---|
| 1 | `patches-userland/droidloom-appsealing-identity-20261205` | **retire**（实验阴性） | 入口 `RETIRED.md` 在位（`grep -rl 'RETIRED 2026-12-06'` = 11 文件）；与上游代次无关 |
| 2 | `patches-userland/droidloom-single-key-product-name-20261205` | **retire**（实验阴性） | 同上（该目录 `README.md` 标记） |
| 3 | `…-single-key-fingerprint-brand-20261205` | **retire**（实验阴性） | 同上 |
| 4 | `…-single-key-product-device-20261205` | **retire**（实验阴性） | 同上 |
| 5 | `…-single-key-build-flavor-20261205` | **retire**（实验阴性） | 同上 |
| 6 | `patches-userland/droidloom-single-key-bootimage-20261206` | **retire**（实验阴性） | 同上 |
| 7 | `patches/local/droidloom-58/0001` host resolvers | **retire**（上游已含 `8fea479`） | `merge-base --is-ancestor 8fea479 v0.1.0-67` = **YES** |
| 8 | `patches/local/droidloom-58/0002` text-input `held` | **keep** | `text_input.rs` 的 `held` 在 67 = **0 命中**；`text_input.rs` 在 64/65/66/67 全 0 命中 `held` |
| 9 | `patches/local/droidloom-58/0003` `key_target` | **keep** | `key_target` 全树在 64/65/66/67 = **0 命中**；`#74` closed 维持「不收」 |
| 10 | `patches/local/droidloom-local-20261127/001` wifi provisioning | **retire**（上游已含 `55ceff2`） | ancestor = **YES** |
| 11 | `…/002` 去 `--forward-signals` | **retire**（上游已含 `d6a695d`） | ancestor = **YES** |
| 12 | `…/003` host resolvers | **retire**（上游已含 `8fea479`，与 #7 同件） | ancestor = **YES** |
| 13 | `…/004` runuser `/usr/sbin` | **retire**（上游已含 `e22c6ff`） | ancestor = **YES** |
| 14 | `patches/local/droidloom-local-20261128/{0001,0002,0002b}` | **retire**（逻辑被 #8 rebase 形态取代） | 目录 `README.md` RETIRED 标记在位；非独立资产 |
| 15 | `patches/local/droidloom-local-20261128/0004` | **retire**（被 #9 取代） | 同上 |
| 16 | `patches/local/droidloom-local-20261130/0001` 旋转 extent | **retire**（上游已含 `63d0443`） | ancestor = **YES** |
| 17 | `patches/local/droidloom-r1-mounts-20261130` | **retire**（实验阴性） | 目录 `README.md` RETIRED 标记在位 |
| 18 | `scripts/droidloom-61-upgrade.sh` 我方件段 | **keep** | 脚本在位；夹具不进上游 |
| 19 | `scripts/droidloom-supervisor-repro.sh` | **keep** | 脚本在位；r1-mounts skip 分支仍在 |
| 20 | 构建/部署夹具脚本（`build-droidloom-userland-crates.sh`、`sysroot-add-droidloom-deps.sh`、`droidloom-{54,55,57,58,59}-upgrade.sh`、`droidloom-58-vendor-only.sh`） | **keep** | 现查全在位；`scripts/droidloom-66-upgrade.sh` 为在役代次 |
| 21 | `packaging/debian/droidloom-{base,image,runtime}.*` + `packaging/elden-userland/.../droidloom-cell.desktop` | **keep（上游候选）** | `packaging/` 在 67 **仍无 `debian/`**（0 命中）；`#106` open / 1 comment（我方）/ 零回复 |
| 22 | `~/src/droidloom` 本地 `main = 3908d66` | **keep** | 现查 `main=3908d66`（1 条本机提交，未 push）；纯本机特例不可上游 |

**计数（22 行台账）**：**retire 15 / keep 7 / unknown 0**（与 r36 基线一致；retire 的 15 件 = 「上游已含」6 件（#7/#10/#11/#12/#13/#16）+ 实验阴性/被取代 9 件，两种 retire 不混记）。
**计数（本轮对 67 现算 keep 7 行）**：**retire 0 / keep 7 / unknown 0**（自动退役判据两条都不绿 ⇒ 无判词变化）。
**标记核对**：`grep -rl 'RETIRED 2026-12-06' patches-userland/droidloom-* patches/local/droidloom-*` = **11 个文件**（覆盖 15 个 retire 行；未删任何补丁文件）。

### 1.3 设备在役 release 66 vs 上游最新 67：差多少 / 有无值得升级变更

- **设备在役 = 66**（上一轮 r96 实测：`release=66`、8/8 PASS、`droidloom-wayland` sha256 `8a128a17…`、`droidloomd 1c5d62ba…`、`droidloom-supervisor 3eb1e8c7…` = `out/droidloom-66/runtime-bins/SHA256SUMS`；本轮零设备动作，未重新 ssh 核对）。
- **差 1 个代次 / 3 个提交 / 15 文件 +1190/−5**（`v0.1.0-66..v0.1.0-67`）：
  1. `80f4038` — Settings 面板新增「应用可否后台运行」动作（`control.rs`: `AllowBackground`/`RestrictBackground`、`ApplicationDetails.background/background_fixed`，+26）；
  2. `37ad5e1` — UnifiedPush：`graphics/droidloom-wayland/src/push/mod.rs`（+651）、`main.rs` +3、SystemUI `UnifiedPushBridge.java`（+384）；
  3. `7fc42b5` — Package release 67。
- **不触及我方 keep 面**：`text_input.rs` 未改；`main.rs` 仅在勿触位置加 `mod push`/`push::Bridge::start`；无 `key_target`；`packaging/` 无 `debian/`；aarch64 base 仍 49。
- **67 未包含任何对我方 open issue（#106/#119/#121/#130）的修复**（commit message/body 与 diff 里 0 关联）。
- **重打可行性预检**（在 `out/droidloom-r127-20261217/src-67` 临时树，已删）：`git archive v0.1.0-67` 后
  `git apply --check patches/local/droidloom-66/0002-*.patch` = **rc=0**、`0003-*.patch` = **rc=0**；两件按序 apply = **rc=0**，
  产出 diff 与 66 期同形（`main.rs` 4 hunk 偏移 +1；`text_input.rs` +63/−2 口径）。⇒ 若决定升 67，重打无手工冲突。
- **判读**：67 是**功能增量**（UnifiedPush + 后台限制开关），**不是判据面修复**；对设备在役 66 无缺陷紧迫性。
  是否升 = 取决于既有口径（2026-12-12 用户口径「跟上上游最新即可」）⇒ **待裁**（见 §3/§4）；本 lane 不派生 67 升级脚本、不动设备。

## 2 跟进与发送状态

| 项 | 读数 |
|---|---|
| 本轮外发 | **0 条**（无 issue 评论 / 新 issue / PR） |
| 判断 | 四条我方 open issue（#106/#119/#121/#130）**全部零回复**；`#112` by design closed 无点名；`#74/#65` 已 closed 无新证据；`v0.1.0-67` 无新 debian 证据 ⇒ 不满足「回复 / 待答问题 / #106 新证据」任一触发；按 T110 §纪律（同仓每轮 ≤1、不催）**不发** |
| `out/github-r127*/` | **未创建**（无发送 ⇒ 无 SENT.md） |
| 草稿（标注未发） | `/home/xuqianhui/y700-elden/out/droidloom-r127-20261217/draft-106-not-sent.md`（目标 `#106`；文件头写明 **未发 NOT SENT** 与未发原因）；状态表 = `out/droidloom-r127-20261217/DRAFT-STATUS.md` |
| 草稿自查 | 私有信息词表（`xuqianhui`/`/home/`/`TB322`/`elden`/`Y700`/`SM8750`/`Lenovo`/`Legion`/内部编号）对正文 **0 命中**；AI 披露行 **1**（末行）；断言句均在 67 上可复现（`ls-tree … packaging \| grep -i debian` = 0；assets 名单/大小；`base` 仍 49） |
| 历史外发（仅登记，不动） | `#106` 评论 `7457230175`（2026-12-06T12:15:50Z）；`#119` `7649240748`（12-12）；`#121` `7673623129`（12-13）；`#130` issue（12-15T03:53:58Z）——均仍在，未见删除/编辑 |

## 3 下一动作 + 判据

1. **等回复触发（零成本，优先）**：`#106`（Debian 打包）、`#119`（相机）、`#121`（传感器）、`#130`（音频静音）任一出现维护者回复 ⇒ 下一轮按 T110 口径回帖（同仓每轮 ≤1 条；发前读贡献口径 + `gh search issues --state all` 查重 + AI 披露 + 每条论断可复现）。判据：`gh api repos/denialwm/droidloom/issues/<n> --jq .comments` 大于本轮读数（#106=1 / #119=1 / #121=1 / #130=0）或 `watchlist.txt` 出现非 `xiaquwan1001` 评论。
2. **升 67 的裁决点（待父会话/用户裁）**：若沿用「跟上上游最新即可」口径 ⇒ 下一轮派生 `scripts/droidloom-67-upgrade.sh`（自 66 脚本逐字派生，仅改 `RELEASE/PKG_DIR/备份前缀/lock/phase-log/日志前缀`）+ 重打两件到 `patches/local/droidloom-67/`（预检已 rc=0）+ 设备窗口升级。
   验收判据：`release=67`、`systemctl --failed`=0、`droidloomctl status` ready、八判据 8/8、helper `runuser` 判据在位、`PITFALLS #913` 三处修仍在；若不做 ⇒ 设备继续守 66（无已知缺陷压力）。
3. **跟读 `#136`**（12-16 新开，`xdg_toplevel suspended` 被当送后台）与 67 的 `background` 开关是否有交集：若上游在 67 后修 suspend 语义，回查 T110 #9（键路由）/#19（repro 夹具）是否受影响。判据：`#136` 出现维护者回复或 68 发布说明含 `suspended`/workspace。

## 4 限制

- **零设备动作**：本轮未 ssh/adb，设备在役 `release=66` 与 local 补丁生效状态取自上轮 r96 实测记录（`reports/droidloom-66-land-r96-20261213.md` §0/§4 + `out/droidloom-66/runtime-bins/SHA256SUMS`），不是本轮重新测的；若设备状态在本轮前已变（如并发 lane），本报告不覆盖。
- **`~/src/droidloom` 只读**：未在其内 `fetch --tags`（与 r49/r69 的写法不同）；新对象落在 `out/droidloom-r127-20261217/upstream.git`（裸镜像，alternates 指向 `~/src/droidloom/.git/objects`）。`git -C ~/src/droidloom` 的 `origin/main` 仍是旧值（708779d），勿用它当最新上游。
- **67 未构建、未上机**：只用 `git apply --check`/apply 验证两件 local 补丁可重放；未编译 67 的 `droidloom-wayland`/`droidloom-supervisor`/`droidloomd`，未验证 67 的 `push` 新模块在 aarch64/设备上行为，未跑 `cargo test`。
- **issue 读数为 11:10–11:18Z 窗口快照**；`issues-all-by-updated.txt` 为 `state=all&per_page=100 --paginate` 结果（135 行，open 32 / closed 103，与 repo `open_issues_count=32` 一致）。
- **未投递**：本轮没有写 `SENT.md`、没有建 `out/github-r127*/`、没有 `patches-userland/droidloom-*-20261217/` 目录（未派生 67 补丁集）。草稿仅备料。
- **未改 SSOT**：`TASKS/next/T110.md`、`TASKS/dim/D24.md`、`INDEX.md`、`PITFALLS/**`、`versions/**`、`AGENTS.md` 均未触碰（由父会话收口统一写）。
