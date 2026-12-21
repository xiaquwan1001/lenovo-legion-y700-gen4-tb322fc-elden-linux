# droidloom 上游跟读 + T110 台账复核 · 第六十九轮（2026-12-09，零设备、零外发、零写盘到 ~/src）

> lane c（`.pi/plans/2026-12-09-第六十九轮/PLAN.md` §2 c）。**只读**：`gh api`（GET）+ 本地 `~/.src/droidloom` 的 `git grep/ls-tree/rev-list`（未 `fetch`、未 checkout、未改工作区）。
> 分级：**[实测]** = 本机命令原始输出；**[静态]** = 源码/仓库事实；**[未取证]** = 本轮拿不到（原因写明）。
> 原始读数：`out/droidloom-r69/gh-releases.txt`、`gh-issues.txt`、`gh-issues-open.txt`、`gh-issues-new-since-r49.txt`、`git-upstream-refs.txt`、`t110-keep-recheck.txt`、`NETWORK-FAILURES.txt`。

## 0. 一句话结论（有没有可动作项）

**没有「外发 / 代次升级」意义上的可动作项**：上游零推进（最新 release 与 `origin/main` 都是 `v0.1.0-63` / `708779d`，`v0.1.0-63..origin/main` = **0**），`#106` 自 2026-12-06T12:15Z 我方那条起 **零回复**，T110 七条 keep **全维持 keep**（retire 0 / keep 7 / unknown 0）。
**唯一增量 = 跟读面**：`≥12-07` 新开 6 条 issue（`#110`–`#115`），其中 **`#112`「aarch64 `droidloom-base` 仍停在 `0.1.0-49`」与我方 57+ 复测阻塞同源**，但那是**我方账号 12-08 自己提的**（零回复），按 D10 口径不催 ⇒ 触发条件不变。

---

## 1. 上游代次现查（2026-12-09T04:51Z 起）

| 项 | 读数 | 命令 |
|---|---|---|
| 最新 release | **`Droidloom 0.1.0-63`（`Latest`，`2026-12-04T16:08:08Z`）**，其后 `-62 -61 -60 packages` | `timeout -k 5 60 gh release list -R denialwm/droidloom -L 5` |
| **是否高于 `v0.1.0-63`** | **否**。tag 端点返回的最新 5 个：`v0.1.0-63 708779d / -62 da5bf35 / -61 9fbeeea / -60 6918dba / packages 9fc40dd` | `gh api 'repos/denialwm/droidloom/tags?per_page=10'` |
| `origin/main` 头 | **`708779d`「Package release 63」（committer date `2026-12-04T15:56:55Z`）** | `gh api repos/denialwm/droidloom/commits/main` |
| `v0.1.0-63` → `origin/main` 的距离 | **0 提交**（两者同一 sha） | 本地 `git rev-list --count v0.1.0-63..origin/main` = 0；且 `git rev-parse origin/main` = `708779d` = 远端现查 sha |
| 本地 ref 是否过时 | 否 —— 远端 `commits/main` 的 sha 与本地 `origin/main` **逐字相同**，故本轮**不 fetch**（对 `~/src/droidloom` 零写入） | 同上两条对比 |
| 本机 `main` 领先 | **1 条**（`3908d66 docs(agents): …`）；落后上游 `main..origin/main` = 160 | `git log --oneline origin/main..main` |

**判词**：`release`/`tag` 面 → **无新代次，无逐 tag 变更摘要可写**（这就是读数）。

## 2. 指定 issue 现查（state / 评论数 / 最后更新）

| issue | state | comments | created | updated | 判词影响 |
|---|---|---|---|---|---|
| `#106`（Debian/arm64 打包） | **open** | **1**（唯一一条 = 我方 `xiaquwan1001` `2026-12-06T12:15:50Z`） | 12-06T04:22Z | 12-06T12:15Z | **零新回复**；T110 `#21` 维持 keep（上游 `packaging/` 仍无 `debian/`） |
| `#100`（mainline `adreno` GPU 驱动识别） | **open** | **0** | 12-05T11:46Z | 12-05T11:46Z | 零评论（r49 立项「下轮跟读」，本轮仍无可跟读内容） |
| `#74`（宿主 OSK 键被丢） | **closed** | **3** | 11-29T02:36Z | 12-04T12:38Z | 维持「上游已拒」；T110 `#9` keep |
| `#79`（旋转后拉伸） | **closed** | **4** | 11-30T01:05Z | 12-04T12:23Z | 已由 `63d0443` 收口；本轮把它变成**可复跑判据**（见 `droidloom-rotation-criteria-r69-20261209.md`） |
| `#65`（text input / showSoftInput） | **closed** | **4** | 11-27T14:01Z | 11-28T22:25Z | 52 收口但 `b30e8d8` 不触 `text_input.rs`；T110 `#8` keep |

命令：`gh api repos/denialwm/droidloom/issues/<n> --jq '"#\(.number)\t\(.state)\tcomments=\(.comments)…"'`；`#106` 评论逐条 `…/issues/106/comments`。

### 2.1 `≥12-07` 新增 issue（对照 r49 的「截至 #109」清单）

`gh api 'repos/denialwm/droidloom/issues?state=open&per_page=100'` ⇒ **open 共 34 条**；r49 已清点到 `#109`，本轮新增 **6 条**：

| issue | created | 作者 | 标题（截断） | 与我方关系 |
|---|---|---|---|---|
| `#110` | 12-07T12:38Z | `x-legion` | ANR dialog 抢焦点但宿主无窗口 | 与 `#9` 键路由同族（**旁证**，不改判词） |
| `#111` | 12-08T00:38:49Z | `xiaquwan1001`（**我方账号**） | 一次失败启动即把 `droidloom.service` 卡进 `start-limit-hit` | 我方已提；**0 评论** |
| `#112` | 12-08T00:38:52Z | `xiaquwan1001`（**我方账号**） | **aarch64 `droidloom-base` 仍 0.1.0-49，x86_64 已 0.1.0-62** | **与设备 lane 的 57+ 复测阻塞同源**（`#67` 的边界）；**0 评论** |
| `#113` | 12-08T03:39Z | `SemBuilds` | `NoNewPrivileges` 挡 nvidia-modprobe ⇒ GPU 单元 start-limit | 他人（Arch/NVIDIA），不涉 aarch64 |
| `#114` | 12-08T03:39Z | `SemBuilds` | cell 持有 GPU socket inode，重启 socket 断所有客户端 | 他人；属「重启 cell 才好」类，与我方 T73 的 recovery 口径相关但不同因 |
| `#115` | 12-08T09:53Z | `EvilBorsch` | OnePlus Pad 3 四项发现（2 评论） | 他人；`eb/main` 分支形态，未见旋转/text-input 项 |

- `#111`/`#112` 的提交方：仓内 `reports/`、`TASKS/next/` 对 `issues/11[12]` **0 命中**（`grep -rn 'issues/11[12]'` = 0）⇒ **谁在哪个会话提交的：未取证**；仅能确认内容形态是我方口径（AI 披露行 + 本机 TB322FC / `7.3.6-debug-vk189…` 读数）。
- 「text input / key routing / packaging」三类新开命中 = **0**（`#110` 是焦点不是路由；`#112` 是 base 代次不是 `debian/`）。

### 2.2 本轮读不到的上游接口（如实记）

| 接口 | 状态 | 替代读数 |
|---|---|---|
| `releases/tags/packages`（核 `#112` 的 aarch64 base 是否已更新） | **未取证**：TLS EOF，重试 3+2 次全失败（含一次 `proxyconnect tcp: dial tcp 127.0.0.1:7890 refused`） | 无等价读数；`#112` 仍是 12-08 的单方面陈述 ⇒ **不据此下任何「base 已更新」的结论** |
| `compare/v0.1.0-63...main`（`ahead_by`） | **未取证**（同因） | 本地 `rev-list --count` = 0 + 两端 sha 相同 ⇒ 0 提交（[实测]+[静态]，非 API 读数） |
| `pulls?state=open` | **未取证**（TLS handshake timeout） | r49 记「该仓 `pulls` 历来 404」；本轮不主张 |

详见 `out/droidloom-r69/NETWORK-FAILURES.txt`。

## 3. T110 七条 keep 逐条复核（判词现算，非旧读数）

上游树 = `~/.src/droidloom` 的 `origin/main` = `708779d`（= 远端现查 sha，见 §1）。

| T110 # | 件 | 本轮判 | 现查证据（命令 ⇒ 读数） |
|---|---|---|---|
| #8 | `patches/local/droidloom-58/0002` text-input **`held`** | **keep** | `git grep -c 'held: bool' origin/main -- graphics/droidloom-wayland/src/text_input.rs` ⇒ **0 行**；`'self\.held'` ⇒ **0**；`main` 分支同样 **0/0**。且上游语义还在原处：`update()` 仍 `Some(editor.task) == focused_task`（`text_input.rs:243`，`git show origin/main:… \| grep -c` = 1）、`resource.disable()`（`:267`）**无 held 守卫**。**`text_input.rs` 在 `v0.1.0-61` 与 `origin/main` 之间 `git diff --stat` 为空** ⇒ 61→63 一字未动 |
| #9 | `…/0003` 键路由 **`key_target`** | **keep** | `git grep -c key_target` @ `origin/main` / `v0.1.0-63` / `v0.1.0-61` / `main` ⇒ **全 0（rc=1）**。`#74` 仍 closed 且维持「已拒」 |
| #18 | `scripts/droidloom-61-upgrade.sh` 我方件段 | **keep** | [静态] 脚本 `:36-40` 现文 = 「用我们带 2 条 local 提交的 3 件覆盖（droidloomd / droidloom-wayland / droidloom-supervisor；两条 = text_input 的 held、key_target 键路由；resolvers 那条已退役 = 上游 8fea479）」——与 §3 的 #8/#9 读数一致，无漂移 |
| #19 | `scripts/droidloom-supervisor-repro.sh` | **keep** | [静态] `:132-137` 有「r1-mounts 补丁不在 ⇒ `skip: r1-mounts retired (T110 #17)`」分支（不恒 warn），无需动 |
| #20 | 构建/部署夹具（`build-droidloom-userland-crates.sh`、`sysroot-add-droidloom-deps.sh`、`droidloom-{54,55,57,58,59}-upgrade.sh`、`droidloom-58-vendor-only.sh`） | **keep** | [静态] 8 个脚本全部在位（`ls` 命中 8/8）；无新代次 ⇒ 55 仍是回滚目标 |
| #21 | `packaging/debian/*` + `droidloom-cell.desktop`（**上游候选**） | **keep** | [静态] `git ls-tree -r --name-only origin/main -- packaging/ \| grep -c debian` ⇒ **0**；`packaging/` 子目录 = `arch fedora nixos systemd compat home ime tests …`（无 `debian`）；`#106` open/零回复 |
| #22 | `~/src/droidloom` 本地 `main` = `3908d66` | **keep** | [实测] `git rev-list --count origin/main..main` = **1**（`3908d66 docs(agents): …`），未 push |

**计数：retire 0 / keep 7 / unknown 0** —— 与 r36/r49 基线一致。自动退役判据（`held`/`key_target` 两绿 ⇒ keep 降 retire）**本轮不成立**（两条都仍缺）。

> 说明：`git grep held`（裸词）在整树有 156 命中（`v0.1.0-63` / `origin/main`），但**限到 `text_input.rs` 后为 0**；T110 的判据本来就写作「`text_input.rs` 里无 `held`」，本轮改用更严的标识符（`held: bool` / `self.held`）复核，结论相同。144 行差别的成因 = 裸词在 `layers.rs`/`input.rs` 的注释里，与 T110 #8 无关。

## 4. 与旋转判据的关系（本轮唯一「产品化」动作）

`#79` 已 closed 但设备侧现象仍可复现（`archive/20261219-reports-old/droidloom-7479-device-20261204.md` §3：旋转后 `xdg_toplevel.configure` 计数 = 0）。本轮把它的读法固化成 `scripts/droidloom-rotation-check.sh`（`--check` / `--selftest` / `--template`），判据口径与「如何复跑」见 **`reports/droidloom-rotation-criteria-r69-20261209.md`**；自测 `PASS=12 FAIL=0`（含造坏 3 例 + 真读数样本必须判红）。

## 5. 下一动作（≤2，全部零外发）

1. **继续等**（触发条件不变）：上游发布 **`> v0.1.0-63`**，或 **`#106`/`#111`/`#112` 任一条出现人类回复** ⇒ 届时按 T110 §纪律「回帖不新开」处理。
2. **跟读 `#112`**：若上游补发 aarch64 `droidloom-base`，设备 lane 的「57/58/59 起不来（卡 property service）」边界即被解除，`#67` 的排除表可以出增补——**本轮不下载任何 `>1 GiB` 镜像、不上机**。（`releases/tags/packages` 本轮读不到，见 §2.2。）

## 纪律自检

零设备读写、零外发（全部 `gh` 均为 GET：`release list` / `tags` / `commits/main` / `issues` / `issues/comments`）、零 `git commit`/`push`、未 `fetch` 也未改 `~/src/droidloom` 工作区；未触碰 `TASKS/**`、`INDEX.md`、`PITFALLS/**`。缺失读数一律标 [未取证]，未用社区传言补位。
