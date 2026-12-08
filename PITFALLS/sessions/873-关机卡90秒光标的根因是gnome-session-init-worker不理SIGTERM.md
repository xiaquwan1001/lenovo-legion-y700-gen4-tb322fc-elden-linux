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

## 追加（同日 14:30 实测回访：第一版修法**没生效**，根因在时间点而不在杀法）

用户重启后回归：**能正常关机了，但 journal 仍报 `job session-c1.scope/stop 卡住、耗尽 90 s 配额`**。
`journalctl -b -1` 的时序（决定性）：

```
14:28:57 systemd[1]: Stopping session-c1.scope - Session c1 of User xuqianhui1001...
14:28:58 systemd[1487]: Reached target gnome-session-shutdown.target
14:30:27 systemd[1]: session-c1.scope: Stopping timed out. Killing.      ← 90 s 到点
14:30:27 systemd[1]: Stopped session-c1.scope
14:30:28 systemd[1]: Starting elden-reap-session-worker.service …        ← 我们的服务这时才跑
14:30:28 elden-reap-session-worker.sh[93467]: 无需处理（宽限第 0s 已退出）
```

⇒ `WantedBy=poweroff.target` 的服务是在 **scope stop 已经等满 90 s 之后**才被拉起（`Before=shutdown.target`
只保证「先于 shutdown.target 被 reached」，不保证「先于 scope 的 stop job」）。**杀得太晚 = 等于没杀。**

**真修法（已落并实测）**：`/etc/systemd/system.conf` 里 `DefaultTimeoutStopSec=15s`（备份 `.bak-r63-20261208`）。
依据：4 次 boot 共 **694 次停止事件**，除 session scope 外**最长 1 s**（`waydroid-container` 1 s、
`droidloomd` 82 ms、`lxcfs` 47 ms）⇒ 15 s 对谁都够。

**不需要重启的端到端验证（这次做了）**：造一个忽略 SIGTERM 的探针服务
`systemd-run --unit=r63-stop-probe3 bash -c 'trap "" TERM; sleep 200'` + `systemctl stop` 计时：
改前 **90 s**、改后 **15 s**（`Failed with result 'timeout'` + `status=9/KILL`）；
`busctl get-property … DefaultTimeoutStopUSec` = `15000000`；连**已存在**的 `session-c1.scope` 也变成 15 s。

**新坑（差点骗过自己）**：systemd 配置文件**值行后面不能带行内注释** ——
`DefaultTimeoutStopSec=15s   # 说明` 会让整串当值 ⇒ 解析失败 ⇒ **静默回落到 90 s**（`cat-config` 看着像生效、
`busctl` 仍是 90000000）。注释必须单起一行。判据 = `busctl get-property … DefaultTimeoutStopUSec`，
不是 `grep` 配置文件。

**保留**：`elden-reap-session-worker`（shutdown 类）留着当保险 —— 它现在每轮输出「无需处理（宽限第 0s 已退出）」，
零成本；将来若有人把 `DefaultTimeoutStopSec` 改回去，它仍能在 shutdown.target 阶段兜一次（只是晚）。
