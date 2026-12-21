# H48 上游口径复核（r88，2026-12-12）—— 四路现查：最新代次 = `v0.1.0-64`

> 起因：用户 2026-12-12 说「H48 要更新，上游已经到 7.0」。
> **口径澄清（同日，父代理转达用户原话）：「上游已经到 7.0」是打字错误，真实口径 =「跟上上游最新即可」。**
> 故本文不再追「7.0」这个字面对象，四路现查照做，**结论按「最新 = ?」表述**；「7.0」的追查过程仅作沿革留档（§1.5）。
> 纪律：主机侧只读、**零设备**、外部命令一律 `timeout -k`；未动 `versions/vk-*` 大表、未 commit。

## §0 结论表

| 项 | 读数（2026-12-12 本轮现查） |
|---|---|
| ① droidloom releases | 共 **6** 条；**最新 = `v0.1.0-64`，`2026-12-10T01:23:58Z`**（此前 `v0.1.0-63` = 2026-12-04T16:08:08Z；`packages` = 2026-09-11T13:09:20Z） |
| ② droidloom tags / 分支头 | tags 只 6 个 ref：`packages` + `v0.1.0-60…64`；64 = `67eff7a8a3…e04f890c`；`main` HEAD = `67eff7a8a`（= release 64 的提交）；`pushed_at` = `2026-12-10T01:23:57Z`；branches 只 `main` / `nixos` |
| ③ packages 资产（aarch64 各件最大代次） | 255 asset；**image 64 / runtime 64 / source 64 / base 49 / gapps 49**；`droidloom-base-0.1.0-49-aarch64.pkg.tar.zst` **仍是 aarch64 base 唯一件**（`#112` 现态成立）；全表无 `-65…-99` |
| ④ Linux 上游 tag | 主线（torvalds）最新 = **`v7.4-rc6`**（`c189fca9…`）；stable 最新 = **`v7.3.8`**（`53df84e4…`）；本仓在役 `vk206` = 7.4-rc6 ⇒ **内核面已在上游最新之上，不是「跟最新」的待办** |
| **最新代次判词** | **最新 = droidloom `v0.1.0-64`（2026-12-10T01:23:58Z，`67eff7a`）** —— releases / tags / packages 三路一致；aarch64 base 仍 49 |
| 对 H48 的意义 | **用户口径「跟最新」⇒ 目标就是 64 ⇒ H48 的 64 上机/取证仍然有效**，理由从「64 已发布」换成「跟最新」，结论不变 |
| 建议动作 | **建议执行 64 取证**（用户已给「跟最新」原则；仍等你一句「升」或「取证跑一次」才上机）；**不派生 70 脚本**（最新即 64，无件可派生） |

## §1 四路原始输出

### 路 1 — droidloom releases

```
$ timeout -k 10 60 gh api 'repos/denialwm/droidloom/releases?per_page=20' --jq '.[]|"\(.tag_name)\t\(.published_at)"'
v0.1.0-64	2026-12-10T01:23:58Z
v0.1.0-63	2026-12-04T16:08:08Z
v0.1.0-62	2026-12-04T13:32:23Z
v0.1.0-61	2026-12-04T12:22:51Z
v0.1.0-60	2026-12-04T10:39:23Z
packages	2026-09-11T13:09:20Z

$ ... releases?per_page=100 --jq 'length'
6
```

⇒ releases 总数 = 6（`per_page=100` 复验，不是分页截断）；**最新 = 64，2026-12-10T01:23:58Z**。

### 路 2 — droidloom tags（+ 仓库/分支元数据）

```
$ timeout -k 10 60 git ls-remote --tags https://github.com/denialwm/droidloom
9fc40dd3e0792fb37f9e07f0e490cbef9152c3c1	refs/tags/packages
6918dba4750048a7a4d65bfd61353fb9d6c6e09a	refs/tags/v0.1.0-60
9fbeeea0678be66013f186f14d36624068246ffa	refs/tags/v0.1.0-61
da5bf358bbc79151f953e75cfbb91fb1eaa45b48	refs/tags/v0.1.0-62
708779dbbbc729502261c829978820ca839e6c52	refs/tags/v0.1.0-63
67eff7a8a3c99cbfef3a8e220198a644e04f890c	refs/tags/v0.1.0-64

$ gh api repos/denialwm/droidloom --jq '{default_branch,pushed_at,updated_at}'
{"default_branch":"main","pushed_at":"2026-12-10T01:23:57Z","updated_at":"2026-12-12T08:25:33Z"}

$ gh api 'repos/denialwm/droidloom/branches?per_page=30' --jq '.[]|"\(.name)\t\(.commit.sha[0:9])"'
main	67eff7a8a
nixos	fe43f2d28

$ gh api 'repos/denialwm/droidloom/commits?per_page=8' --jq '.[]|"\(.sha[0:9])\t\(.commit.committer.date)\t\(.commit.message|split("\n")[0])"'
67eff7a8a	2026-12-10T01:11:21Z	Package release 64
9f3803671	2026-12-10T00:20:35Z	text input: forward Android capitalization hints and surrounding text
1e7988088	2026-12-09T21:51:33Z	text input: tell the host when an Android field takes several lines
9938091d5	2026-12-05T14:47:19Z	Keep the Droidloom network joined when the host starts offline
708779dbb	2026-12-04T15:56:55Z	Package release 63
```

**判**：**最新 tag = `v0.1.0-64`**；`main` HEAD 就是「Package release 64」这条提交，仓库 `pushed_at` 停在 `2026-12-10T01:23:57Z`（= 64 发布那一分钟）⇒ **12-10 之后上游零 push**（`updated_at 2026-12-12T08:25:33Z` 只是元数据更新，不是提交）。

### 路 3 — packages release 的资产真源（255 个 asset）

```
$ timeout -k 10 120 gh api 'repos/denialwm/droidloom/releases/tags/packages' --paginate --jq '.assets[].name' > /tmp/pk-assets.txt
$ wc -l /tmp/pk-assets.txt
255

$ grep aarch64 /tmp/pk-assets.txt | sed -E 's/^droidloom-([a-z]+)-.*/\1/' | sort | uniq -c
      1 base
      1 gapps
     38 image
     38 runtime
```

（`source` 件**不带 arch 后缀**，故不在 `grep aarch64` 内；见下。）

各件**最大代次**（分量跨全部架构；`sed` 抽最后一段数字后 `sort -n | tail -1`）：

```
$ for c in base image runtime source gapps; do echo -n "$c: "; \
    grep -E "^droidloom-$c[-_]" /tmp/pk-assets.txt | \
    sed -E 's/.*-([0-9]+)(-[a-z0-9_]+)?\.(pkg\.tar\.zst|tar\.gz|rpm|deb)$/\1/' | sort -n | tail -1; done
base: 62
image: 64
runtime: 64
source: 64
gapps: 62
```

上表是**跨架构**最大值；按 aarch64 拆开（题面要求的读数）：

| 件（aarch64） | 最大代次 | 证据 |
|---|---|---|
| `droidloom-base-*-aarch64.pkg.tar.zst` | **49**（**唯一一件**） | `grep base /tmp/pk-assets.txt` ⇒ aarch64 只有 `droidloom-base-0.1.0-49-aarch64.pkg.tar.zst`；x86_64 两代 = `-49`/`-62`（deb/rpm 同） |
| `droidloom-image-*-aarch64.pkg.tar.zst` | **64** | 38 件 = `0.1.0-27` … `0.1.0-64` |
| `droidloom-runtime-*-aarch64.pkg.tar.zst` | **64** | 38 件 = `0.1.0-27` … `0.1.0-64` |
| `droidloom-source-*.tar.gz`（无 arch） | **64** | 45 件，`0.1.0-19` 起，止 `droidloom-source-0.1.0-64.tar.gz` |
| `droidloom-gapps-*`（aarch64） | **49** | 唯一 = `droidloom-gapps-4.9.20260513-49-aarch64.pkg.tar.zst`；x86_64 有 `-49`/`-62` |

「有没有比 64 更新的东西」直接查（0 命中）：

```
$ grep -E '\-0\.1\.0-(6[5-9]|[7-9][0-9])' /tmp/pk-assets.txt
(空)

$ gh api 'repos/denialwm/droidloom/releases/tags/packages' --jq '{tag,published,updated,assets:(.assets|length)}'
{"tag":"packages","published":"2026-09-11T13:09:20Z","updated":"2026-12-10T01:23:47Z","assets":255}
```

**判**：`packages` release 最后一次资产更新 = `2026-12-10T01:23:47Z`（release 64 发布前 11 秒，同一批次）。
**aarch64 base 仍是 `0.1.0-49` ⇒ 上游 `#112` 现态仍成立**（issue `#112` 亦仍 `open`，见下）。

### 路 4 — Linux 上游 tag（内核面是否也要「跟最新」）

```
$ timeout -k 10 90 git ls-remote --tags https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git | tail
...
c189fca927b9daba4e8520239454e925e27c1b85	refs/tags/v7.4-rc6
292ac9b693fa0ccb541abb54c60a8507507ce364	refs/tags/v7.4-rc6^{}

$ timeout -k 10 120 git ls-remote --tags .../stable/linux.git 'refs/tags/v7.4*' 'refs/tags/v7.3.*'   # 去 ^{} 行
53df84e4449b39a4d2c77931ef3da4e1743832e8	refs/tags/v7.3.8
bc71431221f5ba8bb33918399552636e059c2c45	refs/tags/v7.4-rc1
...
c189fca927b9daba4e8520239454e925e27c1b85	refs/tags/v7.4-rc6
```

对照本仓现役基线口径（`versions/vk-registry.tsv`，只读）：

- `vk202` = **stable 7.3.8**；`vk205`/`vk206` = **mainline 7.4-rc6**（UTS `7.4.0-rc6-debug-vk189-suspend-rustbinder-g06781135fc2d`）。
- ⇒ **内核面本仓已在上游最新之上**（主线 rc6 就是最新 tag；stable 侧 7.3.8 也是最新），**不构成「跟最新」的 H48 待办**。

### §1.5 沿革 — 「7.0」字面追查（口径澄清前的过程，留档备查）

口径澄清前，为不顺着猜测写，曾把「7.0」当可核对象逐面查。读数如下（**结论：四路无 7.0**，但这已不是本轮判词）：

| 候选 | 读数 |
|---|---|
| droidloom `0.1.0-70` | 无 —— releases / tags / 255 asset 三面均无 `-65…-99`，`main` HEAD 即 64 |
| droidloom `v7.0` | 无 —— tags 只有 `packages` + `v0.1.0-60…64`；README 无版本串、`packaging/` 无 pkgver 7.0 |
| Linux 7.0 | tag 存在（`3131ff5a`），但主线最新 `v7.4-rc6`、stable 最新 `v7.3.8` ⇒ 是「已过」不是「已到」 |
| 别的 | 仓库内 0 处「7.0」字样；唯一字面接近的现役串 = T113 的 LiteGapps `17.0`（arm64 gapps 现止 `-49`） |

⇒ 与父代理转达的「打字错误 / 口径 = 跟上上游最新即可」一致，本轮判词按 §0 表述。

### §1 附 — issue 现查（只读，用于 `#112` 判词）

```
$ gh api 'repos/denialwm/droidloom/issues?state=all&per_page=100&sort=updated&direction=desc' --jq '.[]|"\(.number)\t\(.state)\t\(.updated_at[0:10])\t\(.title)"'
120	open	2026-12-11	Keep Droidloom's Android session running at a reported 0% while the host is still powered
119	open	2026-12-11	[Feature Request] Support Host Camera Forwarding on Desktop Linux
118	open	2026-12-10	Android container EPOLLWAKEUP on NETLINK and CAP_WAKE_ALARM RTC alarms abort/wake host s2idle suspend
112	open	2026-12-08	aarch64 droidloom-base is still 0.1.0-49 while x86_64 has 0.1.0-62
```

⇒ `#112` **仍 open**；issue 号段最新到 `#120`（2026-12-11），无任何版本号「7.0」相关条目。

## §2 台账改动清单（改前 → 改后逐句）

### §2.1 `TASKS/HUMAN.md` — H48 行

| 句 | 改前 | 改后（2026-12-12 r88 现查，口径 = 跟最新） |
|---|---|---|
| 动作名 | 「**是否执行** droidloom v0.1.0-64 上机升级」 | 「**执行** droidloom v0.1.0-64 上机升级/取证」（用户已给「跟最新」原则） |
| 代次读数 | 「64 已发布（`67eff7a`，2026-12-10）」 | 「**最新代次 = `v0.1.0-64`**（`67eff7a`，`2026-12-10T01:23:58Z`）」+ **三条依据命令**（releases 6 条 / `ls-remote --tags` 止 64 且 `main` HEAD = `67eff7a8a`、`pushed_at 2026-12-10T01:23:57Z` / 255 asset 的 aarch64 最大代次），并写明「**『跟最新』的目标就是 64，H48 的 64 上机/取证因此仍然有效**（理由从「64 已发布」换成「跟最新」）」 |
| `#112` 判词 | 「`#112`（aarch64 base 停 `0.1.0-49`）**现态仍成立**」 | 保留并**补齐证据**：「aarch64 base 唯一件 = `0.1.0-49`，x86_64 已到 `0.1.0-62`；issue `#112` 仍 `open`」 |
| 推荐/建议 | 「**我的推荐 = 暂不升（等 base ≥50）**」+「若你要的是『取证』而不是『升级』…」 | 「**我的建议 = 执行 64 取证**（用户已给「跟最新」原则；仍等你一句「升」或「取证跑一次」才上机）」+「取证形态产出 = 64+base49 是否同样卡 property service（`#112` 直接证据）；升级后对照 = r87 五项基线」 |
| 件 | 「三门 rc=0，**未上机**」 | 追加「**最新即 64 ⇒ 不派生 65/70 新代次脚本**」；指针列补 `reports/h48-upstream-refresh-r88-20261212.md` |
| 触发（判据列） | 「你一句「升」或「取证跑一次」」 | **保持两项**（不再有「7.0 指什么」——口径已澄清）；补「取证形态产出」与「升级后对照」两句 |
| 新增说明行（插在「升级前基线」之前） | — | 新增 `> **H48 复核（2026-12-12 r88 lane，四路现查，零设备）**`：口径 = 跟最新（并注明「7.0」经父代理同日转达确认为**打字错误**、不作字面对象追）+ 四路读数 + 「**『跟最新』的目标 = 64，H48 的 64 上机/取证仍有效**」+「建议 = 执行 64 取证」 |

### §2.2 `TASKS/next/T110.md` — 新增一节（追加在文末，不动既有行）

新增 `## ★2026-12-12 第八十八轮（r88 lane）：四路现查 —— 最新代次 = v0.1.0-64（用户口径「跟上上游最新即可」）`：

- 开头写明口径（含「7.0」= 打字错误、经父代理转达）；
- 四路命令 + 结果逐条（releases 6 条时间、tags 6 个 ref + `pushed_at`/分支、255 asset 与 aarch64 各件最大代次、kernel 主线/stable 最新 tag）；
- **最新代次判词**：releases / tags / packages 三路一致 = 64；内核面已在最新之上；
- 「**『跟最新』的目标 = 64，H48 的 64 上机/取证仍有效**」；建议 = 执行 64 取证；
- 「台账判词不变（retire 0 / keep 7 / unknown 0）」+「未派生 65/70 脚本」（64 脚本未动，`--selftest` 现跑仍 **13/13 PASS**）；
- 下一触发条件 = 「上游出现 >`v0.1.0-64` 的 release/tag」（届时应派 65+ 脚本）。

### §2.3 `TASKS/next/T113.md` — 顶部一行口径（不动正文）

改前：`> 立项 2026-12-09（第六十九轮 lane g 收口）。前置读数 = …` 后直接是 `| 项 | 内容 |` 表。
改后：同一引用块内**只加一行**：

> **口径（2026-12-12 用户裁）：PI 暂不做** —— 本文件正文保留作沿革与「将来重启时的第一步」，不作为现役工单；重启条件 = 用户重新下裁。

（正文五段 + 表格一字未改。）

## §3 升级脚本与本机 readiness

**最新代次就是 64 ⇒ 按纪律不派生 `scripts/droidloom-70-upgrade.sh`，`scripts/droidloom-64-upgrade.sh` 一字未改**
（派生一个针对不存在代次的脚本 = 把猜测写进台账）。

| 判据 | 读数 |
|---|---|
| 64 脚本现状 | `RELEASE=64`（`scripts/droidloom-64-upgrade.sh:102`）；`--selftest` 本轮复跑 **13/13 PASS**、rc=0（只读复跑，未改文件） |
| 派生 65+ 的前置 | **缺**：无 >64 的 tag/release/asset ⇒ 无源码树可复核（T110 #8 `held`、#9 `key_target` 的 0 命中判定必须在新代次源码树上重做）；触发条件已写进 T110 |
| 真要派生时的做法（下一轮照做即可） | 复制 64 脚本 → 只改代次标识五处（`RELEASE=`、`PKG_DIR=/tmp/droidloom-<N>`、备份 `droidloom-backup-<N>-*`、`LOCK_FILE=/run/lock/droidloom-<N>-upgrade.lock`、`PHASE_LOG=/root/droidloom-<N>-phase.log`）+ 头部加「新代次相对 64 的相关面」段（`git diff v0.1.0-64..v0.1.0-<N>` 现取），然后 `sh -n` / `--check` / `--selftest` 三门须 rc=0 |
| 本机 readiness（上机前置，与代次无关） | 已解：vk206（Rust binder）在役、`/dev/binderfs` 五金件齐、cell ready（`reports/t130-rust-binder-r4-20261212.md`）；升级前功能基线 = `reports/g2-func-r87-20261212.md`（274 服务 / `am start -W` 143 ms / DRM·相机·传感器 0 / GApps 未装） |
| 结论（升/不升，二值） | **升（取证形态）** —— 目标代次 = 64；理由 = 用户「跟最新」原则 + `#112` 的直接证据只有上机才能取到。**仍等用户一句「升」或「取证跑一次」**（上机需用户逐次放行，本轮零设备） |

**待上机 runbook（仅在用户放行「升」或「取证跑一次」时执行；本轮零设备、未跑）**

1. 取设备锁 + 记录现役档 = release 61（`droidloomctl status` + 三件 sha）；
2. `scripts/droidloom-61-stage.sh` 一类的 recipe 把 64 物料 scp 到 `/tmp/droidloom-64/`，主机件 sha 与 release 资产对账；
3. `sh droidloom-64-upgrade.sh --apply`（`READY_TIMEOUT_S` 默认 180；判据 rc=1 自动回滚到 55）；
4. 判据：cell ready 主信号（journal `Android is ready`）**且** adb；随后按 r87 基线五项逐条重取（274 服务 / `am start -W` / 输入 / 图形 / 音频 + DRM·相机·传感器）；
5. 取证价值：直接回答上游 `#112` —— 64+base49 是否同样卡 `waiting for Android's property service`；
6. 回滚：脚本 `--rollback`（含 cell.json 恢复），回滚后核三件 sha + cell ready 回升级前读数；全程单变量。

## §4 未验 / 待用户一句的清单

1. **待用户一句（唯一动作项）**：「升」或「取证跑一次」—— 二者都指向 64（= 最新），本轮建议 = 取证形态。
2. **口径已澄清，不再需要追问**：「7.0」= 打字错误（用户原话经父代理 2026-12-12 转达），真实口径 =「跟上上游最新即可」；字面追查过程留在 §1.5 备查。
3. **未验（本轮刻意不做）**：任何设备侧读数（零设备，H48 上机读数须放行后取）；`~/src/droidloom` 本地克隆是否陈旧（本轮走 `git ls-remote` 远端直查 + `gh api` 两路互证，本地克隆不影响判词）。
4. **未做（等裁）**：上机升级/取证；派生 65+ 脚本（无件，已写触发条件）；PI（用户已裁「暂不做」，已在 `TASKS/next/T113.md` 顶部记一行）。
5. **沿革口径未改**：`reports/droidloom-64-prep-20261212.md` 与 `TASKS/next/T110.md` 既有各轮记录保持原样（历史事实），本轮只追加。
