## #790 语音输入链两个静默坑：`wl-copy --paste-once` 立即退出（wl-clipboard 2.2.1）；`su -l` 给的 `WAYLAND_DISPLAY` 是 `wayland-1` 而 socket 是 `wayland-0`

**日期**：2026-11-30（T58 语音输入 lane 实测，父代理收录）

### ① `wl-copy --paste-once` 在本机（wl-clipboard 2.2.1）等于「写完就退」，谁也没法粘贴

- **现象**：`wl-copy --paste-once < text` 之后立刻 `wl-paste` 读不到内容，`ydotool key` 发 Ctrl+V 也贴不出；脚本看起来「跑完了」但用户看不到任何字。
- **根因/判据**：2.2.1 的 `--paste-once` 语义是「服务一次粘贴后退出」，而它在**没有消费者**时会立即退出（剪贴板随之清空）。判据命令：
  ```sh
  printf 'abc' | wl-copy --paste-once; sleep 1; wl-paste      # 空
  printf 'abc' | wl-copy;            sleep 1; wl-paste      # abc
  ```
- **正解**：用普通 `wl-copy` + 用完 `wl-copy --clear`（本仓 `tools/voice-stt/voice-stt.sh` 已按此实现）；或换 `wl-clipboard` ≥ 2.2.2 再评估。

### ② `su -l <user>` 下 `WAYLAND_DISPLAY=wayland-1`，但实际 socket 是 `wayland-0`

- **现象**：以 `su -l xuqianhui1001 -c '…grim/wl-copy…'` 跑 Wayland 客户端时报连不上 display；`ls /run/user/1001/` 里只有 `wayland-0`。
- **根因**：登录环境的 profile 里写死了 `wayland-1`（多实例遗留），而 phoc 现在导出的是 `wayland-0`。
- **正解/判据**：脚本里**显式覆盖** `WAYLAND_DISPLAY=wayland-0`（本仓脚本已这么做）；判据 = `ls /run/user/1001/wayland-*` 与 `XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 grim /tmp/x.png` 能出图。别改用户 profile（会影响真实会话）。

**指针**：`tools/voice-stt/voice-stt.sh`、`archive/20261219-reports-old/voice-input-e2e-20261130.md`、`TASKS/next/T58.md`。
