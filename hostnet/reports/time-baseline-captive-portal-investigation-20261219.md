# elden-time-baseline.service 阻塞 boot：机理、实测与修法调查（2026-12-20 只读）

> 角色：researcher（**只读**：设备侧全部 `ssh ... timeout` 只读查询，未 `start/stop/enable/disable`、未 reboot、未改任何文件；仓内只读；**只新增本报告**，未改脚本/unit/文档，未 commit）。
> 设备：TB322FC/elden，`root@192.168.7.1`；仓 `/home/xuqianhui/y700-elden`。
> 关联件：`hostnet/scripts/elden-time-baseline.sh`、`hostnet/scripts/time-sync.sh`、`rootfs/debian/units-extra/elden-time-baseline.service`、`packaging/elden-userland/out/units/systemd/time-sync.service`、`rootfs/debian/daily-baseline.sh`、`rootfs/debian/stage.sh`、`scripts/denial-rootfs-build.sh`、`phosh/scripts/deploy-desktop-shell.sh`、`reports/sensorproxy-sync-boot-policy-20261219.md`（§5.3 P2 已点名为既有 boot 耗时大户）。

---

## 0. 结论（数字先行）

1. **直接机理（直接证据）**：`elden-time-baseline.service` 是 `Type=oneshot` + `WantedBy=multi-user.target`。设备 `systemctl show` 实测它带 `Before=multi-user.target`；`graphical.target` 又 `Requires=multi-user.target` + `After=multi-user.target`。因此 **multi-user/graphical 的 start job 必须等该 oneshot 退出**。boot `-1`（12-19 21:00）：21:00:03 Start → 21:02:44 被 `status=15/TERM` 杀（手工 stop，161 s）→ **同一秒** 21:02:44 `Reached target multi-user.target`、21:02:45 `graphical.target`；boot `0`（12-19 22:00）：22:00:01 Start → 22:03:21 `exit 0`（200 s）→ **同一秒** 22:03:21 两个 target 达成（critical-chain：multi-user `@3min 21.515s`、graphical `@3min 21.559s`；blame 头名 `3min 20.007s elden-time-baseline.service`）。**因果链闭合：它确实在阻塞 boot。**
2. **为什么一跑就是 200 s（直接证据 + 代码解释）**：`elden-time-baseline.sh:128-136` 与 `time-sync.sh:15-16` 共用 `/run/time-sync.lock`，前者 `flock -w 200` 等锁；`time-sync.service` 是 `Type=simple`，从启动起**持有该锁直到脚本结束**。boot `0` 实测 `time-sync.service` 22:00:01 → 22:22:38（**22m37s**，`/run/time-sync.log`：路由 19 s 后就位，随后 **12 次 × (90 s `timeout 90 chronyd -q` + 20 s sleep) = 1320 s**）。baseline 等满 200 s 后写日志 `time-sync.sh 仍持锁（>200 s）→ 让位 exit 0` 退出，从而解阻塞；`time-sync` 自己还要继续跑 19 分钟（到 22:22:38 才 `systemctl start chronyd` 收尾）。
3. **captive portal 为什么让「离线短路」失效**：两脚本的离线判据都是**只看 DNS**（`time-sync.sh:49 getent hosts ntp.aliyun.com`；`elden-time-baseline.sh:155 getent hosts deb.debian.org`）。captive portal 下 DNS 往往可解析（当前实测 `deb.debian.org`→`2a04:4e42:7b::644`、`ntp.aliyun.com`→`203.107.6.88`），于是 `time-sync` 不提前 break，仍跑满 12×110 s；baseline 若拿到锁（锁空闲时）则会等满 60×3 s=180 s，然后因 `getent` 成功而 `exit 1` → **既阻塞 180 s 又进 `--failed`**（boot `-2` 21:20:31→21:23:31 实测：锁空闲、DNS 通、NTP 不通 → 恰好 180 s 后 `status=1/FAILURE`）。
4. **当前态不是 captive portal，但仍然「DNS/HTTP 通、NTP 不通」**：只读实测（02:30 UTC）：默认路由 `via 202.141.187.1 dev wlan0`；`curl http://mirrors.ustc.edu.cn/debian/` = **200** 无跳转；但 `chronyc tracking` = Stratum 0 / Leap status **Not synchronised**，`chronyc sources` 8 行全部 `Reach 0`；`systemctl show NTPSynchronized=no`、NTP service active、chrony.service 已 active 12 h（22:22:38 起）；`systemctl --failed` = **0**。⇒ **「NTPSynchronized=no」在当前网络是常态，任何以「等 NTP 同步/不同步即 failed」为判据的修法都会继续误伤**；且这条件并非 captive portal 专属（UDP/123 被拦也会这样）。
5. **推荐修法（本轮只出报告，不落仓）**：**unit 改 `Type=simple`（沿用 sensorproxy 先例，立即解除 boot 关键路径）** + **脚本侧把共享锁等待从 `-w 200` 改为 `-n`/立即让位** + **在线判据从 DNS 改「真实外网/captive 探测」，NTPSynchronized 超时不再 `exit 1`** + **`time-sync.sh` 加重试挂钟上限/captive 检测/HTTP Date 提前兜底（两份副本同步）**。只改 unit 就能把 boot 阻塞 200 s → 0；只改脚本无法保证不阻塞（仍受 oneshot 事务约束）。真机冷启验证必做（captive、DNS 通但 UDP/123 不通、完全离线 三场景）。

---

## 1. 代码与 unit 机理（静态取证）

| 位置 | 读数（直接证据） | 作用/后果 |
|---|---|---|
| `hostnet/scripts/elden-time-baseline.sh:128-136` | `exec 9>/run/time-sync.lock`；`flock -w 200 9` 失败 → `log "time-sync.sh 仍持锁（>200 s）→ 让位 exit 0"` → `exit 0` | 与 `time-sync.sh` 共用同一锁；最长阻塞 **200 s**；让位只在 200 s 后发生 |
| `hostnet/scripts/elden-time-baseline.sh:139-145` | `timedatectl set-ntp true`，失败退 `systemctl enable --now chrony.service` | 拿到锁后才执行；会启/停 chrony，故必须与 `time-sync` 互斥（注释 125-126 记 2026-12-18 抢 pid 事故） |
| `hostnet/scripts/elden-time-baseline.sh:146-159` | 60 次 × `sleep 3` 等 `NTPSynchronized=yes`（**180 s**）；超时后 `timeout 5 getent hosts deb.debian.org`：解析失败 exit 0，成功 exit 1 | DNS-only 在线判据；captive 下判成「外网可达」→ exit 1；完全离线才 exit 0 |
| `hostnet/scripts/time-sync.sh:15-16` | `exec 9>/run/time-sync.lock`；`flock -n 9 || exit 0` | **持锁跨整段脚本**（不是只持 chronyd 段） |
| `hostnet/scripts/time-sync.sh:22-28` | 180×0.5 s=**90 s** 等默认路由 | boot `-2` 实测含等待约 23m46（19:08:53→19:32:39） |
| `hostnet/scripts/time-sync.sh:43-54` | `while try<12`：`timeout 90 chronyd -q "pool ntp.aliyun.com iburst"`，失败后 `getent hosts ntp.aliyun.com` 失败才 break，否则 `sleep 20` | 最坏 **12×110 s = 1320 s（22 min）**；DNS 通就继续空转；boot `0` 逐条日志 14:00:23→14:22:03 每轮恰好 90 s |
| `hostnet/scripts/time-sync.sh:59-66` | NTP 全败才 `timeout 15 curl -fsSI http://mirrors.ustc.edu.cn/debian/` 取 `Date:` → `date -u -s` | 兜底发生在 **~22 min 之后**；boot `0` `/run/time-sync.log` **没有 `http-date step` 行**（结果为空；见 §4 缺证） |
| `hostnet/scripts/time-sync.sh:71-74` | `systemctl start chronyd || true`，未运行则裸起 `chronyd` | boot `0` 22:22:38 chrony.service 起来并保持 active |
| `rootfs/debian/units-extra/elden-time-baseline.service`（设备 sha `b4cb4295…` = 仓内逐字节一致；装在 `/usr/lib/systemd/system`） | `After=network-online.target chrony.service`(:8)、`ConditionPathExists=/usr/sbin/chronyd`(:10)、`Type=oneshot`(:13)、`TimeoutStartSec=300`(:16)、`WantedBy=multi-user.target`(:19) | `WantedBy` 使 target 默认 `Before`（设备实测 `Before=multi-user.target`）；oneshot 的 start job 到 ExecStart 退出才算完；最坏 200+180=380 s > 300 s，还会被 timeout 杀成 failed |
| `packaging/elden-userland/out/units/systemd/time-sync.service`（设备 sha `15ff1485…` 一致） | `After=NetworkManager.service`、`Type=simple`、`Restart=no`、`WantedBy=multi-user.target`；由 `services.tsv:41 time-sync ours longrun` 经 render.py 生成 | simple 的 start job fork 即完成 ⇒ **它自己不在 boot 关键路径**，只是长跑并持锁 22 min |
| `rootfs/debian/daily-baseline.sh:466-477`；`hostnet/scripts/elden-time-baseline.sh:91-103` | 只查「unit 在位 + multi-user.target.wants 链接在」 | 不查 Type/行为；改 Type=simple 不会让这两处 MISS；**若改 timer 则会 MISS** |
| `rootfs/debian/stage.sh:102-136` | 装 `units-extra/*.service`；按各单元 `WantedBy=` 自动建 wants 链接；`*.timer` 自动建 `timers.target.wants` | 改 timer 时构建侧自动支持，但 `denial-rootfs-build.sh:284` 的 enable 名单需加 timer |
| `scripts/denial-rootfs-build.sh:127,234-235,284` | 装 baseline 脚本；构建时后台补跑 `time-sync.sh`；按名 enable `elden-time-baseline.service` 等 | 改名/timer 化要同步此脚本 |
| `phosh/scripts/deploy-desktop-shell.sh:179-187,254-256` | 只对照/重装 `time-sync.sh`（sha 比对），路由到后 `setsid time-sync.sh &`；**不检查也不部署 baseline** | baseline 修复落设备需单独 scp + daemon-reload；time-sync 改动可走现有 deploy 路径 |
| `scripts/doctor/22-desktop-chain.py:11-15,43` | 锚定 `packaging/elden-userland/files/usr/local/sbin/time-sync.sh` 的 `stop chronyd`/HTTP Date 兜底存在 | 改 time-sync 时须保住这两锚点，否则 doctor 红 |
| `scripts/check-userland-mirror.sh:51` | 白名单 `time-sync.sh`：`files/` ↔ `scripts/` 已裁定设备为准，现 sha 两处均 `b6d30ce5…` 一致 | time-sync 改动必须**同时**改 `hostnet/scripts/time-sync.sh` 与 `packaging/elden-userland/files/usr/local/sbin/time-sync.sh` |
| PITFALLS | #299（`sessions/43`：冷起时钟 1970 → HTTPS 全废）；#679（`sessions/315`：首启 logo 72 s 正常，勿误判）；#681–#685（`sessions/317`，其中 #684 RTC 只读+冷起「镜像构建日」、time-sync 三修：stop chronyd / 12×20 判退出码 / HTTP Date 兜底 + flock；#685 usb0 无默认网关）；#689（`sessions/321`）；#691（`sessions/323`：droid-juicer/plymouth 卡启动队列）；#732/#772/#773（`sessions/365,609`：oneshot/unit 启动队列同类坑） | 注：任务书写的「#317/#323」若指 sessions 号，对应 #681–#685 / #691；PITFALLS 表内 #317/#323 分别是 Waydroid/camera AE，与本无关。**#684 的 12×20 设计与「判据用 chronyd 退出码」正是本次长跑的来源**，其「离线 break」只覆盖 DNS 不通 |

---

## 2. 设备只读实测（2026-12-20 02:2x–02:3x UTC；设备=宿主同刻）

**boot 列表**（`journalctl --list-boots`）：`-2` 12-19 19:08:53→21:24:11；`-1` 12-19 21:00:02→22:58:39；`0` 12-19 22:00:00→12-20 10:29:24；此前 `-3/-4` 12-17。

| boot | elden-time-baseline | time-sync | multi-user / graphical | 判读 |
|---|---|---|---|---|
| `0` `02815c24…` | Start 22:00:01 → Finished **22:03:21**（200 s；`Result=success`，`ExecMainStatus=0`）；`/run/elden-time-baseline.log` 唯一行 `14:03:21Z … 让位 exit 0`；blame **3min 20.007s** | 22:00:01 → `Deactivated successfully` **22:22:38**（**1357 s = 22m37**） | 均 **22:03:21**（critical-chain multi-user `@3min 21.515s`、graphical `@3min 21.559s`） | 200 s 锁等待直接决定 boot；time-sync 尾巴不在关键路径但持锁 22m |
| `-1` `a80f063f…` | Start 21:00:03 → **21:02:44** `Main process exited, code=killed, status=15/TERM`，`Failed with result 'signal'`（161 s） | 21:00:03 → 21:22:40（**22m37**） | multi-user **21:02:44**、graphical **21:02:45**（杀后同秒） | 手工 stop/TERM 是解阻塞动作；直接因果 |
| `-2` `e743ff30…` | 19:08:54 `203/EXEC`（脚本未装）；21:19:47→21:20:31 TERM（44 s）；**21:20:31→21:23:31 exit 1 `status=1/FAILURE`（180 s）** | 19:08:53 → 19:32:39（**23m46**，含路由等待） | — | 锁空闲 + DNS 通 + NTP 不通 = 等满 180 s 且 failed（证明只改锁不够） |

**当前态（boot 0）**：`systemctl --failed` = 0；`elden-time-baseline.service` `inactive/dead` `Result=success`；`time-sync.service` `inactive/dead` `Type=simple`；unit 路径 `/usr/lib/systemd/system/elden-time-baseline.service`，wants 链接在 `multi-user.target.wants/`（与 time-sync、chrony、sensorproxy 同列）；`timedatectl show`：`NTP=yes CanNTP=yes NTPSynchronized=no TimeUSec=Sun 2026-12-20 10:29:49 CST RTCTimeUSec=Sun 1970-01-04 18:47:19 UTC`；`chronyc tracking`：`Reference ID 00000000`、`Stratum 0`、`Leap status: Not synchronised`；`chronyc sources`：8 源全 `Reach 0`（含 IPv4/IPv6 pool 源）；`chrony.service active (running) since 22:22:38`；`ip route`：`default via 202.141.187.1 dev wlan0 ... metric 600`；`getent hosts deb.debian.org`→`2a04:4e42:7b::644`、`ntp.aliyun.com`→`203.107.6.88`；`curl -sS -o /dev/null -w '%{http_code} %{redirect_url}' --max-time 5 http://mirrors.ustc.edu.cn/debian/` → `200 `（**现非 captive portal**）。

**时钟异常（并存事实，勿混为同一因）**：当前设备系统时钟与宿主一致（02:30 UTC = 10:30 CST）；`/proc/uptime` 39984.88 s（11h06m）与 `/proc/stat btime=1797693848`（=2026-12-19 15:24:08 UTC）一致，但 journal boot 起点是 14:00:00 UTC（22:00 CST）⇒ journal 在 **22:30:42→23:55:01 发生 +5059 s（+1h24m19s）一次性跳变**；`/run/time-sync.log` 时间戳全在跳变前（`14:22:23Z after step: tries=12 ntp_ok=1`），**无 `http-date step` 行**；`fake-hwclock.data`= `2026-12-20 02:00:01`（10:00 CST 保存），fake-hwclock service 现 inactive；RTC 固定 `1970-01-04`（#684 已知）。⇒ 本次修正**不是** time-sync 的 HTTP Date 兜底完成（至少无日志证据），来源未在调查面内查明，记为缺证。

---

## 3. 候选方案逐条评估（≥4）

| 方案 | boot 队列影响 | 与 time-sync 互斥 | 门/脚本影响面 | 回滚 | 需真重启验证 | 评估 |
|---|---|---|---|---|---|---|
| **A. unit 改 `Type=simple`**（sensorproxy 先例；可加 `RuntimeMaxSec=300` 挂钟封顶） | oneshot start job 在 fork 即完成 ⇒ **multi-user/graphical 不再等它**；200 s/180 s 阻塞→0（后台仍跑完） | 不变（仍靠共享锁 + 脚本让位；simple 不改变脚本行为） | 极小：unit 1 处；`daily-baseline.sh`/`--check` 只查在位+enable 仍绿；deploy 无 baseline 检查；无 doctor 锚点 | 1 行改回 + `daemon-reload` + 重放 unit | 是 | **推荐主项**：最小面、已被同类坑验证（`reports/sensorproxy-sync-boot-policy-20261219.md`）；代价：`systemctl start` 立即返回（当前无门依赖同步等待）、unit 会显示 active 数分钟（非 failed） |
| **B. timer 化**（service 去 `WantedBy=multi-user.target`，加 `*.timer` `OnBootSec=`） | timer 不在 multi-user 事务 ⇒ boot 阻塞 0；启动后延迟跑 | 不变（仍需锁/让位） | 中：`stage.sh` 自动支持 timer wants，但 `denial-rootfs-build.sh:284` 要加 timer；`daily-baseline.sh:473` 与 `--check:98` 查 `multi-user.target.wants/elden-time-baseline.service` 会 MISS，需同步改 2 处判据 | 删 timer + 还原 unit + 改回判据（3 文件） | 是 | 可行替代；比 A 多 2-3 处判据改动；适合希望「开机后重试」语义时。不建议本单首选 |
| **C. 改脚本：flock `-w 200`→`-n`/短等待 + captive 真实探测（HTTP 状态/重定向，不只 DNS）+ NTP 超时不 exit 1** | 锁被占时阻塞 200 s→**~0**（立即让位）；**但仅此不能消除锁空闲时的 180 s 等待**（`Type=oneshot` 仍卡 target，captive 下仍 180 s，只是不再 failed） | 保留共享锁，让位更快，不破坏互斥 | 中：`hostnet/scripts/elden-time-baseline.sh`；若改 `time-sync.sh` 要双副本 + 保 doctor 锚点 + 镜像门 sha | git revert 脚本 + 重装；time-sync 走 deploy sha 推回 | 是 | **必须做但单独不够**；需与 A 组合才能把最坏 boot 阻塞归零 |
| **D. 调 `After/WantedBy` 依赖**（去掉 `WantedBy=multi-user.target` 或改目标） | 去 `WantedBy` 即不随 boot 起（需别的触发）；改 `WantedBy=graphical.target` 仍阻塞 graphical；加 `After=multi-user.target` 会与 target 默认 `Before` 成 ordering cycle，systemd 自行断边不可控 | 不解决锁 | 中：`daily-baseline.sh`/`--check`/`stage.sh`/`denial-rootfs-build.sh` 都要跟着改 | 还原 unit + 判据 | 是 | **不推荐单独用**；systemd 的正规「boot 后跑」方式是 timer（B）或 start job 不等（A） |
| **E. 重划分锁职责**：baseline `flock -n` 且检测 `systemctl is-active time-sync.service` 即让位；time-sync 只在实际 chronyd 调用段持锁/释放等待段 | baseline 不再等 time-sync 全程；若 time-sync 在 sleep 释放锁，baseline 可能插入抢 chronyd（2026-12-18 事故）⇒ 必须配「time-sync active 即让位」或独立锁 | **关键风险点**：两脚本都 stop/start chronyd；仅缩短 time-sync 持锁而不让 baseline 识别它 active，会重新引入 pid 抢占 | 中：两脚本 | git revert + 重装 | 是 | 作为 C 的互斥细化：**推荐「baseline 见 time-sync active/持锁即 exit 0」**，别让 time-sync 中途放锁 |
| **F. 同步改 `time-sync.sh` 挂钟预算**：12 次→挂钟上限（如 ≤120 s）、`chronyd -q` 超时 90→15-20 s、captive 探测（302/重定向/非预期体）提前 break、HTTP Date 兜底提前并校验 Date 合理性、末尾仍 `systemctl start chronyd` | 自身不在关键路径（simple），但 22m37→~2m；**注意：若只缩 time-sync 而 baseline 仍 oneshot，锁在 ~120 s 释放后 baseline 会接着等 180 s（布尔 300 s 撞 TimeoutStartSec）⇒ boot 反而可能更慢/被杀**，必须与 A 或 B 同做 | 保留 flock 语义，持锁时段变短；互斥仍成立 | 中：两副本 + doctor 锚点（`stop chronyd`/HTTP Date）+ 镜像门；`deploy-desktop-shell.sh:179-187` 可同步 | git revert + deploy 重推 sha | 是 | **推荐配套项**：修复 22 min 空转与 captive 误判根因；必须与 A 同时落，不能单独落 |

---

## 4. 推荐与落地建议

**推荐组合（下一轮实施，本轮不落）**：
1. **P0 unit**：`elden-time-baseline.service` `Type=oneshot` → `Type=simple`（参考 sensorproxy 先例；`TimeoutStartSec` 对 simple 无意义，改 `RuntimeMaxSec=300` 作挂钟封顶；保留 `After=network-online.target chrony.service`、`ConditionPathExists=/usr/sbin/chronyd`、`WantedBy=multi-user.target` 兼容现有 enable 判据）。
2. **P1 baseline 脚本**：`flock -w 200` → `flock -n`（或 `-w 5`），拿不到锁/`systemctl is-active time-sync.service` 即 **立即让位 exit 0**；超时不再 `exit 1`（改 `exit 0` + 日志，或 unit 加 `SuccessExitStatus=1`）；在线判据从 `getent hosts deb.debian.org` 改为 captive-aware HTTP（如取状态码/redirect/期望内容；DNS 解析成功一律不再当作「外网可达」）；脚本自带总挂钟 deadline。
3. **P1 `time-sync.sh`（两副本同步）**：总重试按挂钟封顶（如 ≤120 s）；captive 探测（HTTP 302/跳转/异常体 → 停止 NTP 重试）；`chronyd -q` 超时缩到 15-20 s；HTTP Date 兜底尽早执行并校验 `Date` 可解析、时间合理（避免 captive 假 Date）；保持 `stop chronyd` 与 HTTP Date 兜底（doctor 锚点）；末尾 `systemctl start chronyd`。
4. **验证**：仓内 `sh -n`/Docker dash/busybox 解析、`systemd-analyze verify`（staging）、QEMU 冒烟；**真机冷启必做**：至少三场景（① captive portal 网络；② 当前这类 DNS/HTTP 通但 UDP/123 不通；③ 完全离线），验 `journalctl -b -u elden-time-baseline -u time-sync`、`Reached target multi-user/graphical` 时刻应 ≈ 基准（不被这两个 unit 顶掉）、`systemctl --failed=0`、`date` 与 `/run/time-sync.log`。冷启会中断当前会话/设备现态，需批准。
5. **回滚**：`git revert` 对应 unit/脚本 → `bash phosh/scripts/deploy-desktop-shell.sh` 推 `time-sync.sh` sha；unit 设备侧 scp 后 `systemctl daemon-reload`；baseline 当前无 deploy 路径，需手工 scp `/usr/lib/systemd/system/` + `/usr/local/sbin/`。
6. **本轮处置结论**：按任务硬约束与只读要求，**本轮只出本报告**；修复面小且已有 sensorproxy 先例，**建议下一轮落仓内修复并获批冷启验证**，不建议在只读调查轮顺手改。

---

## 5. 矛盾 / 缺证（显式记录，不静默消解）

- **HTTP Date 兜底在 boot 0 是否成功无证据**：`/run/time-sync.log` 有 `after step: (tries=12 ntp_ok=1)` 但**无 `http-date step` 行**，`/var/log/time-sync.log` 为 0 字节；系统时钟却在后来正确。`journalctl` 记录 22:30:42→23:55:01 有 +5059 s 跳变，期间无 `systemd-timedated`/`date` 相关日志可解释（**来源不明**，非本调查面）。当前 `curl` 200 而当时可能 captive/其它，无法回放。
- **captive portal 现场不可复现**：本轮探测时 `mirrors.ustc.edu.cn` 返回 200、无跳转 ⇒ 当前非 captive；boot `-1` 的 captive 判定依赖上一轮记录与 `time-sync` 12 次全败。**需要下一轮在 captive 条件下复验**。
- **`NTPSynchronized=no` 与「NTP service active」并存**：chrony active 12 h 但 8 源全 `Reach 0`、Stratum 0；说明当前网络阻 UDP/123（或源不可达），不是 chrony 没启。`timedated`/systemd 判据与 chrony 实际状态不一致的细节（`org.freedesktop.timedate1` 是否只反映一次成功同步）未进一步取证。
- **「设备/宿主时钟异常」**：本轮实测宿主与设备同为 `2026-12-20 10:30 CST`，一致；异常点是 RTC=1970、journal 起点假钟与 +5059 s 跳变。若父会话看到的是另一时刻的不一致，属时变现象，建议下轮复测时另记。
- 任务书候选 PITFALLS 编号（#317/#323）与 PITFALLS 表内编号存在语义差（见 §1 末），本报告按实际文件内容引用，未按编号臆断。

---

## 6. 证据指针

| 项 | 路径/读数 |
|---|---|
| 报告 | `hostnet/reports/time-baseline-captive-portal-investigation-20261219.md`（本件；实际落盘路径以运行时 artifact 为准） |
| 脚本真源 | `hostnet/scripts/elden-time-baseline.sh`（sha `3082e594…`，设备 `/usr/local/sbin/` 同 sha） |
| time-sync | `hostnet/scripts/time-sync.sh` = `packaging/elden-userland/files/usr/local/sbin/time-sync.sh`（均 sha `b6d30ce5…`，设备同 sha） |
| unit 真源 | `rootfs/debian/units-extra/elden-time-baseline.service`（sha `b4cb4295…`，设备 `/usr/lib/systemd/system/` 同 sha） |
| time-sync unit | `packaging/elden-userland/out/units/systemd/time-sync.service`（sha `15ff1485…`，设备同 sha；源自 `services.tsv:41`） |
| 设备读数 | boot `0`/`-1`/`-2` journal（`-o short-iso`）、`/run/time-sync.log`、`/run/elden-time-baseline.log`、`systemctl show`、`systemd-analyze blame/critical-chain`、`timedatectl show`、`chronyc tracking/sources`、`ip route`、`getent`、`curl`（均只读、`timeout` 包裹） |
| 先例/关联 | `reports/sensorproxy-sync-boot-policy-20261219.md` §0/§2/§5.3 P2/§8；`PITFALLS/sessions/317-minbase根到桌面五个静默失败.md`（#681–#685）；`PITFALLS/sessions/43-*.md`（#299）、`315-*.md`（#679）、`323-*.md`（#691） |
| 门/构建 | `rootfs/debian/daily-baseline.sh:466-477`、`rootfs/debian/stage.sh:102-136`、`scripts/denial-rootfs-build.sh:127,234,284`、`phosh/scripts/deploy-desktop-shell.sh:179-187,254-256`、`scripts/doctor/22-desktop-chain.py:11-15,43`、`scripts/check-userland-mirror.sh:51` |

**本轮改动**：只新增本报告文件（artifact 路径）。未改 `scripts/`、`rootfs/`、`packaging/`、`reports/` 其它文件、`PITFALLS/`、`TASKS/`、`INDEX.md`；未 commit；设备侧零改动（无 start/stop/enable/disable/reboot/sudo）；未触碰 P40。


---

## 7. 落实与上机验证（2026-12-20 10:3x–10:4x CST，父会话）

> 调查轮结论已落地：按 §4 推荐组合的**最小闭环**改仓内 3 件 + 部署到设备 + 冷启实测。
> 证据目录：`reports/artifacts/time-baseline-fix-20261220/`（`pre-reboot.txt` / `reboot-cmd.txt` / `post-reboot.txt` / `deploy-check-2.log`）。

### 7.1 改动（仓内 + 设备侧已部署）

| 件 | 旧 sha256 | 新 sha256 | 改动 |
|---|---|---|---|
| `rootfs/debian/units-extra/elden-time-baseline.service` | `b4cb4295…` | `6dee7385e0351f977cc5814e56232a0ae70ded086b5ef3bb09c27b63340d4ef9` | `Type=oneshot`→`Type=simple`；去 `TimeoutStartSec=300`，加 `RuntimeMaxSec=300`（`systemctl show` 实测 `RuntimeMaxUSec=5min`）；保留 `After=network-online.target chrony.service`、`ConditionPathExists=/usr/sbin/chronyd`、`WantedBy=multi-user.target` |
| `hostnet/scripts/elden-time-baseline.sh` | `3082e594…` | `91f80596457fc28c34abb51ba919c0a04d1e7754b661dead69091263a6827a3d` | 共享锁 `flock -w 200`→`flock -n`（拿不到锁立即让位 exit 0）；NTP 等满 180 s 超时由「DNS 可解析→exit 1」改为**只记录、恒 exit 0**（离线/captive/UDP123 被拦都不再进 `--failed`） |
| `hostnet/scripts/time-sync.sh` + `packaging/elden-userland/files/usr/local/sbin/time-sync.sh`（两副本同 sha） | `b6d30ce5…` | `ce2aa16a131d1b4ef8573b999b9fa8b3ece68e79b6ad9cea0b659c466ab956cc` | NTP 重试加挂钟上限 **120 s**（每轮 `timeout 20` + `sleep 5`，最多 12 次）；保住 doctor §22 锚点（`systemctl stop chronyd` / `flock` / `date -u -s`）与离线/HTTP Date 兜底 |

设备落位：`/usr/local/sbin/elden-time-baseline.sh`、`/usr/local/sbin/time-sync.sh`（mode 755）、`/usr/lib/systemd/system/elden-time-baseline.service`（mode 644，root:root）→ `systemctl daemon-reload`；`systemd-analyze verify` rc=0。

### 7.2 冷启实测（`sync; systemctl reboot`，boot_id `02815c24…` → `ac2dfcd2…`）

| 判据 | 改前（上一 boot 0） | 改后（本次 boot） |
|---|---|---|
| SSH 回线 | — | **33 s**（10:39:11 起 → 10:39:44 前可取 ssh） |
| `multi-user.target` / `graphical.target` | 均 **22:03:21**（被 time-baseline 顶到 200 s 后才达成） | 均 **10:39:51**；`graphical.target reached after 31.454s in userspace`；`Startup finished in 8.817s (kernel) + 31.466s (userspace) = 40.284s` |
| `elden-time-baseline.service` | 22:00:01→22:03:21 等锁 200 s | `Type=simple` / `SubState=dead` / `Result=success` / `ExecMainStatus=0`；10:39:21 Started → 同秒 Deactivated；日志 `time-sync.sh 正持锁 → 立即让位 exit 0` |
| `time-sync.service` | 跑了 **22m37s**（12×110 s） | Started 10:39:21 → **Deactivated 10:42:04**（**163 s**，tries=5；后 `chrony.service` active）；锁已释放 |
| `systemd-analyze blame` | 头名 `3min 20.007s elden-time-baseline.service` | 头名 `17.569s ath12k-retry.service`；**无** time-baseline / time-sync 行（前 10） |
| `systemctl --failed` | 0（手停后） | **0** |
| 传感器安全态 | sensorspd disabled/inactive、sync enabled/inactive | 不变：`elden-sensorspd=disabled/inactive`、`elden-sensorproxy-sync=enabled/inactive(dead/success)`、`iio-sensor-proxy=active`（无 attach 时按预期无三属性） |
| `NTPSynchronized` | no | **no**（当前网络 DNS/HTTP 通但 chrony 8 源 Reach 0 的常态）；不再因此 failed |

验证后复跑 `bash phosh/scripts/deploy-desktop-shell.sh --check`：**rc=0，MISS=0，WARN=1**（唯一 WARN = sensorspd disabled 安全态），§26 `--selftest` 绿（106 通过 / 0 失败）。

### 7.3 回滚（一条命令级）

旧件均在 git（旧 sha 见上表）；仓内 `git revert` 对应改动后重跑 `bash phosh/scripts/deploy-desktop-shell.sh` 推回 `time-sync.sh`，unit/baseline 脚本用 `device/scripts/device-ctl put` 推回旧版本（旧 unit sha `b4cb4295…`、baseline `3082e594…`、time-sync `b6d30ce5…`）并 `systemctl daemon-reload`。

### 7.4 残余/未做

- `phosh/scripts/deploy-desktop-shell.sh` 仍不部署 `elden-time-baseline.service`/脚本（只检查 time-sync sha）；本轮按报告 §4 手工 `device-ctl put` 落位。重建根依赖 `rootfs/debian/stage.sh` + `denial-rootfs-build.sh`（已自动跟随仓内件）；下次部署建议把 baseline 两件也接进 deploy 脚本（另立小单）。
- 只做了「DNS/HTTP 通但 NTP 不通」条件下的一次重启，captive portal 和完全离线未上机。[2027-01-01 断网与锁竞争回放](time-baseline-offline-20270101.md)否定了“两者都快退”的推测：抢锁失败才立即让位；持锁时两个脚本都不识别 captive，`time-sync` 重试段也可能超过 120 秒。
- RIME `screen-keyboard-enabled` 冷启后又变回 false（本轮 10:39 冷启后 `deploy --check` 报 RIME MISS=1，手工 `gsettings set … true` 后复检 MISS=0）——新发现，与 time-baseline 无关，留作后续排查（dconf 持久化/会话启动覆盖）。
