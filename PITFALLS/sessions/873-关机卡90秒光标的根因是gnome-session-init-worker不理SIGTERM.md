## #873 关机「只剩一个光标的空白屏、卡住」= `gnome-session-init-worker` 不响应 SIGTERM，`session-c1.scope` 要等满 90 s

**用户现象（2026-12-08）**：「重启会卡在某个只剩下一个光标的空白状态，无法关机」——最后只能长按断电。

**取证**（`reports/device-reboot-hang-r63-20261208.md`，boot -1 / -2 / -3 / -4 四轮对比）：

- boot -1：`12:52:12` 进入 shutdown（48 个 loop 设备秒级 unmount）→ `12:52:14` `gnome-session-shutdown.target`
  reached、pipewire/lxc-net/network-online 停完 → **之后 14 s 全静**；`12:52:28/30/41` 三次
  `Power key pressed short` 被丢弃（`HandlePowerKey=suspend` 在 shutdown 中不生效）；`12:52:43` journal 截断
  = 物理长按断电（只在**第 30.19 s**，而默认 stop 超时是 **90 s**）。
- 干净重启的两次（boot -3 / -4）读数：`session-c1.scope: Stopping timed out. Killing.` 后
  `Killing process … (gnome-session-i) with signal SIGKILL`，**scope 停耗时 90.05 s / 90.23 s**，
  SIGKILL 后 **2–4 ms** 就继续关机 ⇒ 那 90 秒纯属等待，提前 KILL 不会破坏收尾。

**判据（怎么复现）**：
```
pgrep -a -f "[g]nome-session-init-worker"            # 常驻：/usr/libexec/gnome-session-init-worker phosh
systemctl show session-c1.scope -p TimeoutStopUSec   # 1min 30s
journalctl -b -3 | grep -E "session-c1.scope.*(timed out|Killing)"
```

**修法（已落，可回滚）**：新增 shutdown 类服务 `elden-reap-session-worker`
（源 = `packaging/elden-userland/services.tsv` 一行 + `files/usr/local/sbin/elden-reap-session-worker.sh`，
经 `tools/render.py` 渲染成 unit，形状照 `elden-powerlog`：`DefaultDependencies=no` + `Before=shutdown.target`）。
脚本等 10 s 宽限（应用 shutdown 通常已完），仍存活就 `pkill -KILL -f '[g]nome-session-init-worker'`
（字符组防自匹配）。判据：`elden-reap-session-worker.sh --check` 现在命中唯一 PID
（线上实测 1794），不杀；`systemctl is-enabled` = enabled，`poweroff.target.wants/` 有链接。

**待人工**：完整验收要**一次真重启**（串口 reader 必须在场，否则看不到尾段）：
`journalctl -b -1 | grep -c "session-c1.scope: Stopping timed out"` 应为 **0**，
且关机墙钟从 ~90 s 降到 <15 s。

**关联更正**：`PITFALLS #829` 里那句「这一版吃不下 `systemctl reboot`（关机卡在 `user-runtime-dir@0.service`
+ droidloom 的 lxcfs/surfaceflinger 收尾）」**归因错了** —— 实测 `user@0`/`user-runtime-dir@0` 224–540 ms 停完、
`droidloomd` 82 ms、`lxcfs` 47 ms、`lxc-monitord` 1 ms、cell 的 49 条 loop unmount 全在 1 s 内；
真卡点是本条的 session init worker。
