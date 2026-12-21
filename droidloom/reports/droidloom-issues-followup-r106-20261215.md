# droidloom 上游 issue 现查与反馈 · 第一百零六轮 lane E（2026-12-15）

> 任务书 = `.pi/plans/2026-12-15-r106/PLAN.md` lane E ②。仓库 = `github.com/denialwm/droidloom`；账号 = `xiaquwan1001`（`gh auth status` 现查 keyring）。
> 全部现查为 `gh api` / `gh search` GET（原始输出 = `reports/artifacts/droidloom-r106-20261215/gh/`）。
> 外发 **1 条**（新 issue **#130**）；其余关注项逐条判「不动」。证据等级：[实测] = 命令原始输出。

## 0 结论表

| 项 | 现查读数（2026-12-15T03:2x–03:5xZ） | 判 |
|---|---|---|
| 最新 release / tags / main | `v0.1.0-66`（`2026-12-12T16:57:07Z`）；tags 最大 `v0.1.0-66`（`fbf986d`）；`main` = `fbf986d`「Package release 66」（`2026-12-12T16:47:15Z`）；`v0.1.0-66` 之后无新 tag/release | **无新代次**；设备在役 = 66（齐平） |
| `#119` 相机枚举 | `open` / comments=**1**（唯一 = 我方 `7649240748` @ `2026-12-12T09:35:14Z`） | **不动**（上游零回复；按口径不催） |
| `#121` 传感器通道 | `open` / comments=**1**（唯一 = 我方 `7673623129` @ `2026-12-13T13:58:54Z`） | **不动**（零回复，25 h） |
| `#106` Debian/arm64 打包 | `open` / comments=**1**（唯一 = 我方 `7457230175` @ `2026-12-06T12:15:50Z`） | **不动**（自 12-06 零回复；T110 `#21` 维持 keep） |
| `#111` start-limit | **`closed`** `2026-12-12T15:28:02Z`；1 评论 = `synthia-si[bot]`(7654319777)「Fixed in release 65. `droidloomctl start` (and restart) now clears the failed and start-limit state…」 | **不动**（已收口）；顺带取证：修在 66 里（`git grep reset-failed v0.1.0-65/66 -- runtime/…/droidloomctl.rs:763`；设备 `/usr/bin/droidloomctl` `strings \| grep -c reset-failed` = **1**） |
| `#112` aarch64 base | **`closed`** `2026-12-12T15:28:25Z`；1 评论 = bot(7654329036)「This is by design. Each build compares the base images' SHA-256 with the published `aarch64/base.json`…」 | **不动**（by design 收口；aarch64 base 仍 0.1.0-49 的现态不变，仅不再是 open 项） |
| 新回复 / 需我方回应 | open 共 **25** 条（`gh-issues-open.txt`，2026-12-15T03:2xZ 现查）；我方 3 条 open 均只有我方自己的评论；其余 open 的新评论/新 issue（#122–#129 等）非我方条目、无点名 | **无** |
| 本轮外发 | **新 issue #130**（音频面：`opControlAudio` 静音 + 前景/显示电源口径提问）——见 §3 | **新开 1 条** |

## 1 现查原始读数（命令 + 摘要；全量在 `reports/artifacts/droidloom-r106-20261215/gh/`）

```sh
timeout -k 10 90 gh api 'repos/denialwm/droidloom/releases?per_page=10' --jq '.[]|"\(.tag_name)\t\(.published_at)"'
#   v0.1.0-66 2026-12-12T16:57:07Z / -65 15:27:16Z / -64 2026-12-10T01:23:58Z / -63 … / packages
timeout -k 10 90 gh api 'repos/denialwm/droidloom/tags?per_page=20' --jq '.[]|"\(.name)\t\(.commit.sha[0:7])"'
#   v0.1.0-66 fbf986d … packages 9fc40dd
timeout -k 10 90 gh api repos/denialwm/droidloom/commits/main --jq '"\(.sha[0:7])\t\(.commit.committer.date)\t\(.commit.message|split("\n")[0])"'
#   fbf986d  2026-12-12T16:47:15Z  Package release 66
timeout -k 10 120 gh api 'repos/denialwm/droidloom/issues?state=open&per_page=100'   # 24 条
timeout -k 10 90 gh api repos/denialwm/droidloom/issues/{119,121,106,111,112}        # 见 §0 表
timeout -k 10 120 gh api repos/denialwm/droidloom/issues/{119,121,106,111,112}/comments
```

关注 issue 逐条元数据（`gh-watchlist.txt`）：

```
#119  open   comments=1 created=2026-12-11T09:47:49Z updated=2026-12-12T09:35:14Z closed=- user=sf467
#121  open   comments=1 created=2026-12-12T10:40:32Z updated=2026-12-13T13:58:54Z closed=- user=xiaquwan1001
#106  open   comments=1 created=2026-12-06T04:22:36Z updated=2026-12-06T12:15:50Z closed=- user=RasheedAZ
#111  closed comments=1 created=2026-12-08T00:38:49Z updated=2026-12-12T15:28:02Z closed=2026-12-12T15:28:02Z user=xiaquwan1001
#112  closed comments=1 created=2026-12-08T00:38:52Z updated=2026-12-12T15:28:25Z closed=2026-12-12T15:28:25Z user=xiaquwan1001
```

评论明细（`gh-watchlist-comments.txt`）：

```
#119  id=7649240748 xiaquwan1001 2026-12-12T09:35:14Z  「I hit this on a desktop-Linux host …」（我方 r89）
#121  id=7673623129 xiaquwan1001 2026-12-13T13:58:54Z  「Update after building a prototype …」（我方 r94）
#106  id=7457230175 xiaquwan1001 2026-12-06T12:15:50Z  「The Ubuntu/Debian packages in `dist/distros` …」（我方 r36）
#111  id=7654319777 synthia-si[bot] 2026-12-12T15:28:01Z 「Fixed in release 65. `droidloomctl start` (and restart) now clears …」
#112  id=7654329036 synthia-si[bot] 2026-12-12T15:28:24Z 「This is by design. Each build compares the base images' SHA-256 …」
```

**12-12T15:27–15:28Z 是一批机器人收盘**：#100/#110/#111/#112/#113/#114/#116/#117/#109/#105/#95/#101/#67/#107/#118/#120 等在 `15:27:56–15:28:25Z` 被同一 bot 评论后 closed —— 与 `v0.1.0-65/66` 发布同刻（65 `15:27:16Z`、66 `16:57:07Z`）。我方三条（#111/#112 收口；#106 仍 open）。

## 2 逐条判词（回帖 / 新开 / 不动）

| 项 | 判 | 依据 | 下一步 |
|---|---|---|---|
| `#119` | **不动** | 我方评论后 3 天零回复；问题本身是 feature request + 我方原型证据，无新信息可补（r95 传感器原型不能挪来当相机数据面） | 等上游回；若回则按 T110 口径回帖（同轮 ≤1 条） |
| `#121` | **不动** | 我方 12-13 56 行跟评后 25 h 零回复；无新证据（本轮音频线不涉传感器） | 同上 |
| `#106` | **不动** | 9 天零回复；`packaging/debian/` 仍无（T110 #21 维持 keep） | 同上 |
| `#111` | **不动**（已收口，只做本机复核） | bot 判「Fixed in release 65」；本机 66 现查：`v0.1.0-65/66` 源码 `runtime/droidloom-supervisor/src/bin/droidloomctl.rs:763` 有 `--user reset-failed`；设备 `/usr/bin/droidloomctl` 命中该串 1 次 | 不再回帖（无需向已关闭项补确认；若下轮有 start-limit 复现再回） |
| `#112` | **不动**（已收口 by design） | bot 说明 build 比对 `aarch64/base.json` SHA；aarch64 base 仍 0.1.0-49（r96 记录），但已不再是待跟项 | 若 base 换代则回到 T110 #22 复核 |
| 新（`#130`） | **新开 1 条** | 本轮功能面产出：音频输出面「图级通、PCM 级被 `opControlAudio` 静音」+ 问 host 已映射窗口时 cell 前台/显示电源同步口径；查重 0 命中（§3） | 等回复 |

## 3 外发记录（issue #130）

| 项 | 读数 |
|---|---|
| URL | <https://github.com/denialwm/droidloom/issues/130> |
| 标题 | `Cell playback reaches the host playback stream but the player is muted by OP_CONTROL_AUDIO` |
| 发出时间 | `2026-12-15T03:53:58Z`（本地 11:53:58 +08） |
| 账号 / 状态 | `xiaquwan1001` / `open` / `comments=0` |
| 命令 | `timeout -k 10 90 gh issue create -R denialwm/droidloom --title '…' --body-file out/droidloom-r106-20261215/issue-draft-audio-mute.md`（RC=0，一次，无重试） |
| 原件 | `out/droidloom-r106-20261215/issue-draft-audio-mute.md`（28 行 / 1836 B / sha256 `e956b1f2301794414a0b3788268dfbc3395f0a0fe4727f6a43c62b373b2f0e55`） |
| 回读 | `gh api …/issues/130 --jq .body` vs 原件：`diff` 仅尾部多 1 个空行；服务端 `.body\|length` = **1836** = 原件字节数 ⇒ 实质逐字一致 |
| 台账 | `patches-userland/droidloom-func-20261215/SENT.md` |

**发前查重（state 不限，含 closed）**：`gh search issues -R denialwm/droidloom <q>`（`gh-search-dup.txt`）——
`muted`=0、`opControlAudio`=0、`OP_CONTROL_AUDIO`=0、`audio muted`=0、`audio silent`=0；`audio` 命中 12 条（#106/#116/#59/#114/#35/#68/#54/#118/#9/#1/#105/#17）无一涉及「播放器被 opControlAudio 静音」；
`playback` 命中 4 条为 #68/#72/#59/#35（MPRIS/音量/云流黑屏）；`ringtone` 1 条 = #35。投递后按 `--state open|closed` 复核：`muted`/`opControlAudio`/`CONTROL_AUDIO` 各 1 命中 = #130 自身。
结论：**不是重复**，无既有 issue 覆盖此读数。

**三条硬线自查（机器）** —— `bash out/droidloom-r106-20261215/hardline-check.sh <file>`（输出落 `reports/artifacts/droidloom-r106-20261215/issue/hardline-{draft,readback}.txt`）：

| 硬线 | 检查项 | 命中数（原件 / 回读件） |
|---|---|---|
| ① 无本机私有信息 | `xuqianhui` / `/home/` / `TB322FC|TB322` / `elden` / `Y700|y700` / `SM8750` / `Lenovo|Legion|legion|拯救者` / 内部编号 `r1xx|h49|h50|r87|r88|T1xx|lane [A-E]` / 延迟目测词 | **0 / 0**（九项逐项 0） |
| ② AI 披露行 | `AI assistance|with AI|Assisted-by` | **1 / 1**（末行 `Note: this investigation was carried out by me with AI assistance; the readings above are mine and reproducible.`） |
| ③ 只写直接相关 | 人工判（机器只记行数/字节） | 28 行 / 1836 B；只写：起播命令 → broker 日志行 → `pw-dump` 节点/link → `logcat` 帧数 → monitor rms 0 → `dumpsys audio` `mutedState:opControlAudio` → `mWakefulness=Asleep`/`mCurrentFocus=null` 与宿主 toplevel 在屏 → appops 覆盖无效 → 问句。无其它无关工作、无产品/平台特例表述 |
| 总 | `RESULT: PASS`（`H1 hits total = 0 ; H2 = 1`） | PASS |

## 4 未做 / 边界

- 未回帖到任何既有 issue（#119/#121/#106 零回复不催；#111/#112 已 closed 收口，无点名要我方回应）。
- 未投 PR（本轮无补丁候选；`patches-userland/droidloom-func-20261215/` 是本机判据，不是上游补丁）。
- 未动 `TASKS/**`、`versions/**`、`INDEX.md`（台账由父会话并入）。
- 回复监控：本轮范围止于发帖 + 回读；答复留待下一轮跟读（`#130` 评论数变化、`#119/#121/#106` 是否有新 reply）。
