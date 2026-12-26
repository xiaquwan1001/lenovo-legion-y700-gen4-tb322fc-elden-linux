# SENT — droidloom issue #130（cell 播放被 `opControlAudio` 静音；音频输出面跟进）

| 项 | 值 |
|---|---|
| 投递日期时间（UTC） | `2026-12-15T03:53:58Z`（`created_at`；本地 2026-12-15 11:53:58 +08） |
| 目标 | `denialwm/droidloom` → **新 issue #130** <https://github.com/denialwm/droidloom/issues/130> |
| 标题 | `Cell playback reaches the host playback stream but the player is muted by OP_CONTROL_AUDIO` |
| 形态 | **新 issue（提问型）**：报「图级/日志级通、PCM 级静音」的读数，问「宿主已映射窗口时 Android 前台/显示电源的同步口径」 |
| 账号 | `xiaquwan1001` |
| 正文原件 | `out/droidloom-r106-20261215/issue-draft-audio-mute.md`（28 行 / 1836 B） |
| 正文 sha256 | `e956b1f2301794414a0b3788268dfbc3395f0a0fe4727f6a43c62b373b2f0e55`（1836 B / 28 行） |
| 服务端回读 | `gh api repos/denialwm/droidloom/issues/130 --jq .body` 与原件**仅差一个尾部空行**（`diff` = `26a27` 之后多一空行）；服务端 `length` = **1836** = 原件字节数 |
| 发前查重 | `gh search issues -R denialwm/droidloom`：`muted`=0、`opControlAudio`=0、`OP_CONTROL_AUDIO`=0、`audio muted`=0、`audio silent`=0（`out/droidloom-r106-20261215/gh-search-dup.txt`）；`--state open/closed` 复核同（投递后 `muted`/`opControlAudio`/`CONTROL_AUDIO` 各 1 命中 = #130 自身） |
| 硬线自查 | `bash out/droidloom-r106-20261215/hardline-check.sh out/droidloom-r106-20261215/issue-draft-audio-mute.md` → **H1 hits total = 0；H2 = 1；RESULT: PASS**（回读件同 PASS） |
| AI 披露行 | 末行：`Note: this investigation was carried out by me with AI assistance; the readings above are mine and reproducible.` |
| 关联 | 读数与判据 = `reports/droidloom-func-r106-20261215.md`；判据脚本 = 本目录 `check-audio-output.sh` |

## 我方立场 / 诚实边界（防下游读大）

- **已实测**：宿主 broker 日志 `Playback 48000/2 PCM16, four shared buffers, generation <id>, burst_position=true`；`pw-dump` 出 `droidloom.playback.<gen>` 节点 + 2 条 link 接 speaker sink；cell `logcat` `AudioTrack: stop(6): called with 162432 frames delivered`。
- **未证实**：宿主 sink monitor PCM `rms=0.00 peak=0`；cell `dumpsys audio` 播放器 `mutedState:opControlAudio`。
- **未定因**：`cmd appops set [--uid] … CONTROL_AUDIO allow` / `TAKE_AUDIO_FOCUS allow` 均未解除；`mWakefulness=Asleep` + `mCurrentFocus=null` 而宿主 toplevel 在屏 —— 是「host 窗口可见 → cell 前台/显示电源」这条同步的口径问题（issue 里问的就是这条）。
- 本轮**未**改任何设备配置常驻项（appops 已复原 `foreground`）。

## 复跑 / 回读命令

```sh
timeout -k 20 120 gh api repos/denialwm/droidloom/issues/130 --jq '"#\(.number) \(.state) \(.created_at) comments=\(.comments)"'
timeout -k 20 120 gh api repos/denialwm/droidloom/issues/130 --jq .body | diff - out/droidloom-r106-20261215/issue-draft-audio-mute.md
```

## 2026-12-21 回复 #130（作者称不可复现）

- 回复 comment：`7912576868` <https://github.com/denialwm/droidloom/issues/130#issuecomment-7912576868>（`2026-12-21T12:51:34Z`，1148 字符 / 8 行；`upstream-gate check --kind reply` rc=0，attach `#130`）。
- 复核结论见 `droidloom/audio/reports/droidloom-issue130-followup-20261221.md`：屏亮 + AudioPreview 前台时 `mutedState:none`、sink monitor rms=121.74/137.39；r106 未记录 DPMS/wlopm 是最小方法缺口，原静音读数与「显示休眠/非前台加固」一致。
