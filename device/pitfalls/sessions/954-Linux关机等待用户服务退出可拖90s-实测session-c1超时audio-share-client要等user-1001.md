# #954 Linux 关机等待用户服务退出可拖 ~90s：实测 session-c1.scope 超时，audio-share-client 也要等 user@1001

- 现象（用户 2026-12-25 报告）：每次 Linux 关机/重启都要等一堆服务退出，卡很久，点名例如 `audio-share`。
- 本机实测样本（2026-12-25 10:30:37–10:32:08，`journalctl -b -1`）：
  - `10:30:37` 开始 `Stopping session-c1.scope - Session c1 of User xuqianhui1001...`
  - `10:32:07` `session-c1.scope: Stopping timed out. Killing.` → SIGKILL `1682 (gnome-session-i)`；**整整 90 s**。
  - `10:32:07` 才开始 `Stopping user@1001.service - User Manager for UID 1001...`
  - 同一秒才出现 `Stopping audio-share-client.service - Audio Share client...` 与 `Stopped audio-share-client.service`。
  - `10:32:08` `Reached target shutdown.target` / `systemd-shutdown`；整段关机 91 s。
- 进程面：`audio-share-client.service` 是 user unit，主进程 `/usr/bin/as-client 192.168.7.9 65530` + `pw-cat --playback ... -`；`ExecStartPre` 最多轮询 30×1 s 等 `wpctl status` 出现 `Speaker playback`。因此 user@1001 下所有服务退出、`session-c1` 结束与该 unit 的停止顺序耦合，不能只看它 active。
- 判读（本样本）：**直接拖 90 s 的是 `session-c1.scope` 的 stop timeout（gnome-session-i 不响应 SIGTERM，历史同源 #873/#325）；`audio-share-client` 不是 90 s 超时的直接计时器，但它挂在 user@1001 上，user manager 不结束它就不会被 stop**。是否 `as-client`/`pw-cat` 自身也忽略 SIGTERM 或阻塞退出，需单变量复测（先 `systemctl --user stop audio-share-client` 看退出耗时，再停 session）。
- 下次关机前/后检查命令：`journalctl -b -1 --no-pager | grep -nE "Stopping (session-c|user@|audio-share)|Stopping timed out|Reached target shutdown|systemd-shutdown"`；`systemctl --user -M xuqianhui1001@ status audio-share-client.service --no-pager`；设备侧进程用 `ps -eo comm | grep -cx`（不用 `pgrep -x`/`pkill -f`）。
- 待修方向（未做）：给长驻用户服务加 `TimeoutStopSec=`/`KillMode=`/`ExecStop=` 明确退出信号；给 `session-c1.scope` 的 worker 复现并补 drop-in（历史 `elden-reap-session-worker` 只处理部分场景）；确认 `as-client` 收到 SIGTERM 后能关闭 `pw-cat` 子进程；禁止用 `pkill -f` 自匹配。
- 证据：`journalctl -b -1`（2026-12-25 10:14:43–10:32:08，设备 HA2EXB0E）输出行见上；相关历史 `device/pitfalls/sessions/325-droid-juicer与plymouth是死循环且伴随掉电.md`/`#873` 与 `device/pitfalls/sessions/873-*`（session-c1.scope stop 90 s）。
