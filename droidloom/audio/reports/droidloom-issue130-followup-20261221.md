# droidloom issue #130 跟进：复核作者「无法复现」并回帖（2026-12-21）

> 设备 = 本机平板 `root@192.168.7.1`（当前 `release=67`，sid 官方 phoc 0.59.0-1 / phosh 0.59.0-1+b1）。
> 全部设备动作经 `device/scripts/device-lock.sh`；设备侧脚本整文件 `scp` 到 `/tmp` 再 `sh`。
> 作者回复 = issue #130 comment `7909964240`（2026-12-21）：Denial/Hyprland 侧不能复现；问我们当时屏幕是否灭；说明 Android 16 无前台服务的播放器在息屏时被 `opControlAudio` 静音是预期。

## 0 结论

| 问题 | 实测 | 判读 |
|---|---|---|
| 屏亮 + `AudioPreview` 在前台时是否仍静音 | `mWakefulness=Awake`、`mCurrentFocus=com.android.music/com.android.music.AudioPreview`、`mutedState:none`；Speaker monitor **rms=121.74 / 137.39，peak 1307 / 1463**（屏亮后台开 Settings 时也同：rms=121.74） | **不再静音**，音频链路出 PCM；r106 的 `mutedState:opControlAudio` = Android 播放前台/显示加固，不是 droidloom audio 通路坏 |
| r106 当时是否记了屏状态 | 原始报告与脚本均**未采** `wlopm`/DPMS；`wlrctl toplevel list` 与 composer 截图不能证明面板亮 | 方法缺口；r106 读到 `Asleep`/`mCurrentFocus=null` 与「屏灭/播放器非前台」一致 |
| 本机当前 phoc 侧 caveat | `droidloom-wayland` 启动即打 `Droidloom output-power control retired; waiting for output topology`；`wlopm` 报 `Setting power mode for output 'DSI-1' failed`；`/sys/class/drm/card0-DSI-1/dpms=On`、背光 1024 | 现役 phoc 0.59.0-1（sid 官方件）未带多请求者补丁（`libwlroots` 第二请求者 `send_failed`）；droidloom 当前**收不到** display-power 提示（与 #130 分开的本地打包回退） |
| 回帖 | issue #130 comment `7912576868`（2026-12-21T12:51:34Z，1148 字符，8 行）；发前 `upstream-gate check` rc=0（FAIL=0 WARN=3 SKIP=1） | 已发并回读 |

**一句话**：作者解释成立——屏亮且 `AudioPreview` 为前台 App 时宿主 monitor 有实测 PCM（rms 121–137），r106 的静音读数对应「播放器不在前台/显示休眠」；r106 未记录面板电源状态是最小方法缺口。

## 1 复查命令与读数（设备宿主）

屏状态与 cell 焦点/播放器（原本工作时）：

```
$ ssh root@192.168.7.1 'cat /sys/class/drm/card0-DSI-1/dpms; cat /sys/class/backlight/aw99706-backlight/actual_brightness'
On
1024
$ adb -s 10.177.0.2:5555 shell am start -n com.android.music/.AudioPreview -a android.intent.action.VIEW -d 'content://media/internal/audio/media/170'
Starting: Intent { act=android.intent.action.VIEW ... cmp=com.android.music/.AudioPreview }
$ adb -s 10.177.0.2:5555 shell 'dumpsys power | grep mWakefulness= | head -1; dumpsys window | grep mCurrentFocus | head -1; dumpsys audio | grep "AudioPlaybackConfiguration piid" | tail -1'
  mWakefulness=Awake
  mCurrentFocus=Window{8109356 u0 com.android.music/com.android.music.AudioPreview}
  AudioPlaybackConfiguration piid:88863 ... type:android.media.MediaPlayer u/pid:10060/5749 state:started ... mutedState:none
# host speaker sink monitor (sink 50, 48k/2ch s16)
$ pw-record --target=50 --format s16 --rate 48000 --channels 2 /tmp/r130-A.raw
frames=472064 rms=137.39 peak=1360
```

第二轮（保留 Settings 窗口在屏、屏亮，再起播 AudioPreview）：
`mCurrentFocus=...com.android.music.AudioPreview`、`mutedState:none`、`frames=424960 rms=121.74 peak=1463`。

对照：r106 全部臂（`droidloom/audio/reports/droidloom-func-r106-20261215.md` §4.1）`mutedState:opControlAudio`、`rms=0.00 peak=0`；当时 `am start` 前宿主焦点读数为 Settings，且未读 `wlopm`/DPMS。

`wlopm`/output-power caveat 现查：
```
$ wlopm
DSI-1 off
$ wlopm --off DSI-1
ERROR: Setting power mode for output 'DSI-1' failed.
$ journalctl -b --no-pager | grep "output-power control retired"
droidloom-wayland[...]: Droidloom output-power control retired; waiting for output topology
```
同时 `/sys/class/drm/card0-DSI-1/dpms=On`、`actual_brightness=1024`；`dpkg-query -W phoc` = `0.59.0-1`、无 divert/hold（sid 根切换后未装 fork 件）。

## 2 回帖与门禁

- 草稿 `/tmp/r130-reply.md`（8 行 / 1148 字符）；`upstream-gate probe/dedup/flood + check --kind reply --attach-decision attach:https://github.com/denialwm/droidloom/issues/130` ⇒ rc=0。
- 实发：`gh issue comment 130 -R denialwm/droidloom --body-file /tmp/r130-reply.md` → <https://github.com/denialwm/droidloom/issues/130#issuecomment-7912576868>；`gh api repos/denialwm/droidloom/issues/comments/7912576868` 回读 `user=xiaquwan1001`、`length=1148`、`created_at=2026-12-21T12:51:34Z`。
- 台账：`droidloom/audio/drafts/droidloom-func-20261215/SENT.md` 追加本次回帖记录。

## 3 未做 / 边界

- 未在 r106 原会话条件下重建历史时刻（原会话 boot 日志已滚掉）；只复测当前屏亮/前台与 r106 读数对照。
- 未改设备常驻配置：sink 音量测试中临时设 0.30 并在结束时恢复 `0.00 [MUTED]`；Android 结束播放后 `am force-stop com.android.music`；Settings 窗口恢复。
- 未修当前 phoc 多请求者回退（属另项本地打包事，非上游 #130）。
