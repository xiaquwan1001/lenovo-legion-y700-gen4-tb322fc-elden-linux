# 双 DM 修复后首次重启复验（lane d）— 2026-12-05 06:0x

> 目标：验证 2026-12-04 23:2x–23:3x 做的「gdm 四名 mask + `display-manager.service` 指回 greetd」
> 能否**跨重启**成立。那个 boot（23:11 起、`boot_id` 以 `6d3404d2` 开头）在修复落盘**之前**就跑过
> gdm greeter（`gdm-greeter` 命中 84 次、`gnome-session-shutdown` 40 次）⇒ 修复从未经受过重启检验。
>
> 手段 = **零写盘 + 一次 `reboot`**：不改设备配置、不刷任何槽、不动内核。全部原始读数落
> `reports/d-reboot-20261205/`（18 份）。真因与本轮 mask 的逐条命令见
> `archive/20261219-reports-old/dual-dm-gdm-greetd-20261204.md`、`PITFALLS #836`。

## 0. 一句话结论

**修复跨重启成立。** 新 `boot_id` = `c9260ac5-b051-429f-8a31-d9b4df81c9ba`（pre 为
`6d3404d2-e8ad-492e-b152-0a177154f330`，已变）；本 boot 内 `gdm-greeter` / `gnome-session-shutdown`
/ `gdm` 进程 **全 0**、`display-manager.service` = `alias → greetd.service`、`phoc`/`phosh` 在、
`card0-DSI-1` = `connected`、`systemctl --failed` = 0、内核仍是 b 槽生产件
`7.3.6-debug-vk189-suspend-ga6726a2def8f`；70 s 观察窗内 110 次真实采样无一次 gdm 复活/churn。

## 1. 事务与锁

| 项 | 读数 |
|---|---|
| 设备锁 | `scripts/device-lock.sh`（`/tmp/elden-device-root_192_168_7_1.lock`，每块都打印 `[lock] acquired`）；整段操作逐块持锁，块内 `device-ctl`/`device-regression`/`check-doctor` 走同一把锁（`DEVICE_LOCK_HELD` 继承，与 `lib-device-lock.sh` 同一路径口径） |
| 为什么不用 `device-job.sh` | 本轮 spec 只含 3 个动作（pre/reboot/post）+ 一段观察窗，`device-job` 会把 journal 落到 `out/device-jobs/`，越出本轮「只写两份报告产物」的写盘约束 ⇒ 按任务给的次序退到 `device-lock.sh`，逐步日志直接落证据目录 |
| ssh 目标 | `root@192.168.7.1`（`BatchMode=yes`、`ConnectTimeout=10`；与 gate 用的 `elden-root` 同一 HostName/User） |
| 写盘面 | 仅 `reports/device-reboot-verify-20261205.md` 与 `reports/d-reboot-20261205/`（回归/device-ctl 日志用 `DEVICE_REGRESSION_OUT`、`DEVICE_CTL_OUT` 重定向进证据目录）；设备侧只做了 `reboot` |

## 2. pre / post 对照

| 项 | pre（旧 boot） | post（新 boot） |
|---|---|---|
| 采到时刻 | 2026-12-05T06:05:22+08:00 | 2026-12-05T06:07:18+08:00（末次断言） |
| **`boot_id`** | `6d3404d2-e8ad-492e-b152-0a177154f330` | **`c9260ac5-b051-429f-8a31-d9b4df81c9ba`**（已变 ✅） |
| 开机时刻 / uptime | 2026-12-04 23:12:39 · 24762 s | 2026-12-05 06:05:19 · 89 s |
| `uname -r` | `7.3.6-debug-vk189-suspend-ga6726a2def8f` | **同**（b 槽生产件未被替换 ✅） |
| `slot_suffix` | `androidboot.slot_suffix=_b` | 同（`_b`） |
| `journalctl -b \| grep -c gdm-greeter` | **84** | **0** ✅ |
| `journalctl -b \| grep -c gnome-session-shutdown` | **40** | **0** ✅ |
| `systemctl is-enabled display-manager.service` | `alias` | `alias` ✅ |
| `display-manager.service` 解析 | `greetd.service` | `greetd.service` ✅ |
| `pgrep -c gdm` | 0 | **0** ✅ |
| `pgrep -cx phoc` / `phosh` | 1 / 1 | **1 / 1** ✅ |
| `card0-DSI-1/status` | `connected` | **`connected`** ✅ |
| `systemctl --failed` 行数 | 0 | **0** ✅ |
| `is-system-running` | `running` | `running` |

（pre 快照里 `gdm_proc=0` 后面多一行 `0` 是我写采样命令时 `pgrep -c gdm || echo 0` 的双打印瑕疵：
`pgrep -c` 无命中时既打印 0 又返回 1 ⇒ 多一次 echo。读数本身没错，见 `pre-state.txt` 原样。）

`journalctl --list-boots` 在 post 侧给出 `-1 6d3404d2…` / `0 c9260ac5…`，两代 boot 都留档，
旧 boot 的 84/40 仍在 `-1` 里可复查。

## 3. 四类 journal 计数（本 boot 全 0）

| 类别 | 判据 | 读数 |
|---|---|---|
| greeter 会话抖动 | `journalctl -b \| grep -c gdm-greeter` | **0**（修复前 84） |
| GNOME 会话销毁 | `journalctl -b \| grep -c gnome-session-shutdown` | **0**（修复前 40） |
| gdm 相关任意行 | `journalctl -b \| grep -Eic gdm` | **0** |
| 近 10 s 抖动 | `journalctl -b --since -10s \| grep -c gdm-greeter` | 观察窗内每次采样均 **0** |

本 boot 的 DM 相关日志只有 greetd 一条链（`boot-journal-dm-lines.txt` 全 7 行）：

```
06:05:28 seatd[777]: Created VT-bound seat seat0
06:05:29 systemd-logind[1201]: New seat seat0.
06:05:29 systemd[1]: Started greetd.service - Greeter daemon.
06:05:29 greetd[1297]: pam_unix(greetd:session): session opened for user xuqianhui1001(uid=1001) by (uid=0)
06:05:30 seatd[777]: Added client 7 to seat0 / Opened client 7 on seat0
```

⇒ seat0/tty7 只有一个 owner（greetd），**没有再出现「两个 DM 抢 seat0」的形态**。

## 4. DM 解析（mask 的四名 + alias 目标）

```
gdm.service              LoadState=masked ActiveState=inactive FragmentPath=/etc/systemd/system/gdm.service
gdm3.service             LoadState=masked ActiveState=inactive FragmentPath=/etc/systemd/system/gdm3.service
greetd.service           LoadState=loaded ActiveState=active   UnitFileState=enabled
display-manager.service  →  Id=greetd.service（alias 解析后）UnitFileState=enabled
/etc/systemd/system/gdm.service  -> /dev/null      （12月4日 23:27）
/etc/systemd/system/gdm3.service -> /dev/null      （12月4日 23:25）
/etc/systemd/system/display-manager.service -> /usr/lib/systemd/system/greetd.service （12月4日 23:24）
multi-user.target.wants/greetd.service -> …（11月25日 13:56；wants 里无 gdm）
```

`systemctl show -p Id display-manager.service` 直接返回 `greetd.service` —— 即 `is-enabled` 的
`alias` 读数不是空别名，目标确实是 greetd。**四个名字（`gdm` / `gdm.service` / `gdm3` /
`gdm3.service`）在重启后仍是 `masked` + `inactive`**，与 23:27 落盘状态一致。

## 5. 60 s 观察窗（真实采样，不是 sleep 凑数）

- 起点 = SSH 回来那一刻（`boot-ready-epoch.txt`），终点 = 距起点 **70 s**（`observation-window.txt`：
  `observation_window_s=70 samples=110`）。
- 每一轮都是一次**真实 ssh + 真跑 `journalctl`**（`gdm-greeter` 总数、`gnome-session-shutdown` 总数、
  近 10 s 命中、`pgrep -c gdm`、`phoc`/`phosh` 计数、DSI 状态、`--failed` 行数、`is-system-running`、
  登录会话数），原始 110 组读数全在 `observation-60s.log`（38 KB）。
- 窗内**一次都没有**出现非 0 的 gdm 活动（对全文件 grep 四类非 0 模式，结果「无」）；
  `phoc`/`phosh` 恒 1/1，`dsi` 恒 `connected`，`failed` 恒 0，`is_system_running` 从 `starting` 走到 `running`。

判定：**无 gdm 复活、无会话 churn、无 VT/seat 抢占复发**。

## 6. 回归与医生读数

**`scripts/device-regression.sh --quick`** → `== 8 PASS / 0 FAIL / 2 SKIP ==`（rc=0）
（日志 `device-regression-quick.txt`；逐项原始输出 + 截图在 `regression/20261205-060612/`）

| 项 | 读数 |
|---|---|
| ssh / session | up（0s）/ `phoc=1 phosh=1 phosh-osk-stevia=1` |
| failed-units | 0 |
| windows | SKIP（0 个 toplevel：刚进桌面无窗） |
| screenshot | `grab.png` 110141 B（合成器出帧） |
| topbar-color | (2400,20) = (0,0,0)，标定「有窗口态」tol 16 ✅ |
| a11y | phosh 动作节点 206 ≥ 5 |
| audio | Sink 含 Speaker ✅ |
| lock-state | `state=no` |
| ui-row | SKIP（`--ui` 才跑） |

**`scripts/check-doctor.sh --only 47`（单一 DM 门）→ FAIL=0 WARN=0，9 条判据全 `[ok]`**
（`doctor-47.txt`）：ALL 含 §47 / services.tsv 登记 greetd 且未登记 gdm / `display-manager ⇒ greetd` /
`gdm`+`gdm3` = masked / `gdm3 进程 = 0` / `phoc = 1` / 90 s 内无抖动。

**`scripts/check-doctor.sh --only 46`（设备部署门）** 跑了两次，差异是本轮唯一需要解释的读数：

| 时刻 | 汇总 | 明细 |
|---|---|---|
| uptime 21 s | **FAIL=1 WARN=2** | `[FAIL] wifi-ipv4：wlan0 IPv4 = 无` |
| uptime 89 s | **FAIL=0 WARN=2** | `[ok] wifi-ipv4：wlan0 IPv4 = 114.214.224.32/21` |

⇒ 首跑的 FAIL 是**开机 21 s、DHCP 尚未拿到地址**的时序假阳性（同一 boot 内复跑即绿），与本轮 DM
主题无关；不是回归。其余判据两次都绿：UTS/模块树 1505 个 `.ko`/vermagic 一致/vk200 ≥ 期望/
音频 Speaker+Mic/fastrpc-adsp/qrtr svc400/video 19/`SMR mask out of range` = 0/**`card0-DSI-1` = connected**/hci0。
存量 WARN 两条：UTS 命中 vk199+vk200（同提交）、hci0 `Powered: no`（蓝牙栈未上电）。

## 7. 回滚命令块（如需恢复「gdm3 当 DM」）

按 2026-12-04 的实测口径：**真名是 `gdm.service`**，`gdm3.service` 只是 Debian 侧别名符号链接，
只 unmask/enable `gdm3` 是**无效**的（那是 12-04 第一次尝试失败的原因）。完整回滚：

```sh
# 1) 解开四个名字的 mask（gdm / gdm3 各自的服务名与 .service 名）
systemctl unmask gdm.service gdm3.service

# 2) display-manager 别名改回 gdm3（用 gdm.service 为真身，gdm3.service 已随 unmask 恢复成符号链接）
rm -f /etc/systemd/system/display-manager.service
ln -sf /usr/lib/systemd/system/gdm.service /etc/systemd/system/display-manager.service

# 3) 重新启用 gdm3
systemctl enable gdm3.service gdm.service
systemctl daemon-reload

# 4) 复核（期望：gdm/gdm3 = enabled、display-manager = alias→gdm.service）
systemctl is-enabled gdm.service gdm3.service display-manager.service
readlink -f /etc/systemd/system/display-manager.service

# 5) 回滚后必须重启才算数（本轮的教训就是「不重启 = 没验证」），重启后再看：
#    journalctl -b | grep -c gdm-greeter     # 回滚后预期 > 0（gdm 重新接管）
#    pgrep -cx phoc                          # 预期 0（桌面由 gdm 起 GNOME 而非 phosh）
```

回滚会**重新引入** 12-04 记录的抖动（每 1–2 s 一建一拆 greeter），除非同时修 gdm3 侧的 seat0 配置；
如只想「恢复可回退能力但仍不让 gdm 抢 DM」，只做第 1 步（unmask）不动别名即可。

## 8. 需人工项（我不自证）

1. **锁屏出现/消失的手感** —— 本轮只有机器判据（`lock-state=no`、session 数、journal 计数），
   「屏幕是不是真的不再自己黑一下/退一次」只能人看。请在接下来几小时正常使用中留意：
   进锁屏 → 亮屏 → 是否还有「闪一下回到登录/桌面」的抖动。
2. **真手指交互** —— `a11y` 206 个动作节点、`grab.png` 110 KB 只证「合成器出帧 + AT-SPI 树在」，
   不证触控/手势/来电式唤醒正常；触摸手感与手指点击请人验。
3. **长时间稳定性** —— 本轮窗只有 70 s（+uptime 89 s）。抖动在 12-04 是「启动早期」形态，
   若它其实有「跑几小时后复发」的分支，只有连续在机使用能抓到；建议下一轮 lane 复验时把
   `journalctl -b | grep -c gdm-greeter` 当成固定读数带上。

## 9. 证据清单（`reports/d-reboot-20261205/`，18 项）

```
pre-state.txt                 pre 全量快照（boot_id/uptime/四类计数/DM/进程/DSI/failed）
pre-boot-id.txt               pre boot_id = 6d3404d2-e8ad-492e-b152-0a177154f330
reboot.log                    reboot 发出时刻 / ssh 回来耗时 37 s / 新 boot_id
post-boot-id.txt              post boot_id = c9260ac5-b051-429f-8a31-d9b4df81c9ba
boot-ready-epoch.txt          观察窗起点（epoch）
post-state-early.txt          uptime 21 s 快照
post-state-late.txt           uptime 28 s 快照（观察窗中段）
post-state-final.txt          uptime 89 s 末次断言（含 wlan0 IPv4、systemctl show Id）
dm-resolve.txt                四个 DM 单元的 systemctl show + /etc/systemd/system 链接 + /dev/null mask 证据
boot-journal-dm-lines.txt     本 boot 全部 DM/seat 相关日志（7 行，只有 greetd）
device-regression-quick.txt   --quick 汇总与逐项
regression/20261205-060612/    回归逐项日志 + grab.png
doctor-46.txt                 首跑（uptime 21 s，wifi-ipv4 FAIL）
doctor-46-final.txt           复跑（uptime 89 s，FAIL=0）
doctor-47.txt                 单一 DM 门 9 条全 ok
observation-60s.log           70 s 窗内 110 次真实采样的原始输出（38 KB）
observation-window.txt        observation_window_s=70 samples=110
device-ctl/                   本轮 device-ctl 调用的 cmd.log
```
