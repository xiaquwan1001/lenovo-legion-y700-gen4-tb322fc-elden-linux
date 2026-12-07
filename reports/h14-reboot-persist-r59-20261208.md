# H14 上机：一次计划内重启验 G1-39 持久化面（第五十九轮 lane B）

**结论**：三条判据在真重启后**逐条成立**（`mtu 1400` / `net-selfheal.sh --check` rc=0 / dispatcher 在且 sha 不变），
`boot_id` 换了、`uptime` 重新开始，设备 94 s 回到 Linux。**无失败项**；唯一的 SKIP 是 droidloom `release=61`
专属判据（本机二进制不带 release 串，见 §6），**非必需项，已按 SKIP 记录，不记为 PASS**。

- 执行者：worker（lane B，独占设备窗）
- 设备：TB322FC/elden（`root@192.168.7.1`，USB-NCM）
- 内核：`7.3.6-debug-vk189-suspend-ga6726a2def8f`（重启前后**同串**）
- 宿主时钟：`2026-12-07 23:06:16 CST`（重启前）→ `2026-12-07 23:12:24 CST`（收尾读数）。
  **如实记录**：宿主与设备时钟都报 **12-07**，本报告文件名按轮次口径写 `20261208`（本轮 PLAN 命名）。
- 零外发；设备侧**零配置改动**（只有重启本身；另有一次**瞬时** `ip link set wlan0 mtu 1500` 的因果测试，
  见 §4，做完当场被 dispatcher 拉回 1400，未写任何文件）。

---

## 0. 判据对照总表

| # | 判据（R36 §8） | 重启前 | 重启后 | 判定 |
|---|---|---|---|---|
| 1 | `ip -o link show wlan0` 见 `mtu 1400` | `mtu 1400` | `mtu 1400` | **PASS** |
| 2 | `/usr/local/sbin/net-selfheal.sh --check` rc=0 | `problems=0`，rc=0 | `problems=0`，rc=0 | **PASS** |
| 3 | `/etc/NetworkManager/dispatcher.d/50-net-selfheal` 存在 | 在，408 B，`d39bd754…0381a51` | 在，408 B，`d39bd754…0381a51`（**同 sha**） | **PASS** |
| 4 | `boot_id` 必须变 | `0e9da951-8b0b-49b1-abe1-4cdfd100bafe` | `838755cd-7121-46fb-a456-985dca4c7332` | **PASS（不同）** |
| 5 | `uptime` 必须重新开始 | `99418.42 s`（≈27.6 h） | `18.61 s` → 收尾 `261.15 s` | **PASS（归零）** |
| 6 | 设备回到 Linux（`who` 在线） | 在线 | 在线，`wait-ssh` 94 s 回连 | **PASS** |

判据 1–3 **重启前就已经成立**（不是重启后凑出来的）：上一轮 R36 的修复（`ensure_nm_dispatcher()`）在重启前已上机，
本轮验的是它**是否跨真重启仍生效**。

---

## 1. 重启前现态

```
$ timeout -k 10 60 scripts/device-ctl who
本机平板（TB322FC/elden）
  ssh 目标 : root@192.168.7.1（USB-NCM；不通先 sudo scripts/ncm-host-up.sh）
  状态     : 在线（Linux）  内核=7.3.6-debug-vk189-suspend-ga6726a2def8f  host=elden
adb 侧（⚠ 这些都不是本机平板，禁止任何写操作）
  MDX5T20730009849  device  = P40pro（他人机；DEVICE/README §1.1 已登记）
```

（`MDX5T…` = 他人机 P40pro，本轮**零写操作**，仅出现在 `who` 的输出里。）

### 1.1 三条判据 + uptime/boot_id（原始命令 + 原始输出）

```
$ timeout -k 10 60 scripts/device-ctl ssh '...（见下）...'
== uname
7.3.6-debug-vk189-suspend-ga6726a2def8f
== mtu
5: wlan0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1400 qdisc noqueue state UP mode DORMANT group default qlen 1000\    link/ether 02:00:82:b2:f8:3a brd ff:ff:ff:ff:ff:ff permaddr 00:03:7f:12:b8:f3
== uptime
99418.42 784946.74
== boot_id
0e9da951-8b0b-49b1-abe1-4cdfd100bafe
== selfheal
[net-selfheal] ca bundle OK: 118 certs, 178673 bytes
[net-selfheal] done, problems=0
selfheal_rc=0
== disp ls
-rwxr-xr-x 1 root root 408 12月 6日 20:42 /etc/NetworkManager/dispatcher.d/50-net-selfheal
== disp sha
d39bd75419cf52db2988c612f09e4e2f89f54671a0d7f5fccdfe6f0302381a51  /etc/NetworkManager/dispatcher.d/50-net-selfheal
== selfheal sha
a350b3427e8f57d5620d56e3ec91863613453febf376fb43548fab09967224cf  /usr/local/sbin/net-selfheal.sh
```

宿主侧同源件对比（只读）：

```
$ sha256sum scripts/net-selfheal.sh
a350b3427e8f57d5620d56e3ec91863613453febf376fb43548fab09967224cf  scripts/net-selfheal.sh
```

⇒ 设备 `/usr/local/sbin/net-selfheal.sh` 与仓内 `scripts/net-selfheal.sh` **同 sha**（7899 B），与 R36 §8 记的值一致。

### 1.2 重启前批处理检查（未通过就停的条件）

```
$ timeout -k 10 60 scripts/device-ctl ps 'python3'
python3
python3
$ timeout -k 10 60 scripts/device-ctl ssh 'ps -eo pid=,etime=,args= | grep -E "[p]ython3|[s]tress|[f]fmpeg"'
    739  1-03:36:37 /usr/bin/python3 /usr/share/kysdk/kysdk-base/conf2-system.py
    771  1-03:36:37 python3 /usr/bin/waydroid container start
 691390    11:24:49 python3 /usr/local/bin/elden-vosk-bridge
 692386    11:24:48 /usr/bin/python3 /usr/local/bin/elden-unblank
 692411    11:24:48 /usr/bin/python3 /usr/share/kysdk/kysdk-base/conf2-session.py
```

判读：命中项**全是常驻服务/会话进程**（`etime` = 11 h ~ 1 d3 h，不是批处理），无 `stress`、无 `ffmpeg`、无我方脚本。
⇒ 判定**无在跑的设备侧批处理**，可以重启。重启会同时也把这几个常驻件重起一遍（重启后复查：全部回来，见 §5.4）。

### 1.3 顺带：droidloom 现态（非必需项）

```
$ timeout -k 10 60 scripts/device-ctl ssh 'droidloomctl -V; droidloomctl status | tail -3; systemctl is-active droidloom droidloom-cell-net'
droidloomctl 0.1.0
cell u1001 is running from /etc/droidloom/cell.json; Android is ready
inactive
active
```

---

## 2. 重启与回连过程

```
$ date '+%F %T %Z'
2026-12-07 23:06:16 CST

$ timeout -k 30 120 scripts/device-ctl ssh 'nohup sh -c "sleep 1; reboot" >/dev/null 2>&1 & echo reboot_queued'
[lock] acquired（1 pid=440316）
reboot_queued
rc=0

$ timeout -k 30 300 scripts/device-ctl wait-ssh 240; echo "wait_rc=$?"
[lock] acquired（1 pid=440553）
ssh up（94s，root@192.168.7.1）
wait_rc=0

$ date '+%F %T %Z'
2026-12-07 23:08:19 CST
```

- `reboot` 用 `nohup … &` 起，避免 ssh 断连信号把 `reboot` 一起带走（**第一次调用就在 1 s 后断连是预期**）。
- **回连一次成功**（94 s，无重试、无 `ncm-host-up.sh` 干预）。设备时间轴：`net-selfheal.service` 于
  `12月 07 23:06:18` 起，`23:06:38` 收尾 ⇒ 重启动作确实发生在 23:06:17 附近，`wait-ssh` 的 94 s 与 journal 对得上。

### 2.1 回连后 `who` 复核

```
$ timeout -k 10 60 scripts/device-ctl who
本机平板（TB322FC/elden）
  ssh 目标 : root@192.168.7.1（USB-NCM；不通先 sudo scripts/ncm-host-up.sh）
  状态     : 在线（Linux）  内核=7.3.6-debug-vk189-suspend-ga6726a2def8f  host=elden
adb 侧（⚠ 这些都不是本机平板，禁止任何写操作）
  MDX5T20730009849  device  = P40pro（他人机；DEVICE/README §1.1 已登记）
```

---

## 3. 重启后读数（原始）

### 3.1 刚回连（uptime 18.61 s）—— wlan0 还没被 NM 拉起来

```
$ timeout -k 10 60 scripts/device-ctl ssh '...'
== uname
7.3.6-debug-vk189-suspend-ga6726a2def8f
== mtu
== uptime
Device "wlan0" does not exist.
18.61 106.74
== boot_id
838755cd-7121-46fb-a456-985dca4c7332
```

`boot_id` 已换成 `838755cd-…`，`uptime` 已归零（18.61 s）。**wlan0 此刻不存在**（`Device "wlan0" does not exist.`）——
这是正常的启动时序，不是失败；见 §3.2 的轮询。

### 3.2 轮询 wlan0 出现（每 20 s 一次，6 次）

```
$ for i in 1..6; do ssh 'ip -o link show wlan0 | grep -o "mtu [0-9]*"; cat /proc/uptime'; sleep 20; done
t1: 30.06 168.49          ← wlan0 仍不存在（grep 无输出，只剩 uptime）
t2: mtu 1400 50.81 327.98  ← wlan0 在 uptime≈40 s 前起来，且**直接是 1400**
t3: mtu 1400 71.53 489.49
t4: mtu 1400 92.28 651.45
t5: mtu 1400 113.06 814.13
t6: mtu 1400 133.80 976.75
```

### 3.3 三条判据终读数（uptime 165.37 s）

```
$ timeout -k 10 60 scripts/device-ctl ssh '...'
== uptime
165.37 1224.85
== boot_id
838755cd-7121-46fb-a456-985dca4c7332
== mtu
5: wlan0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1400 qdisc noqueue state UP mode DORMANT group default qlen 1000\    link/ether 02:00:82:b2:f8:3a brd ff:ff:ff:ff:ff:ff permaddr 00:03:7f:12:48:95
== selfheal
[net-selfheal] ca bundle OK: 118 certs, 178673 bytes
[net-selfheal] done, problems=0
selfheal_rc=0
== disp
-rwxr-xr-x 1 root root 408 12月 6日 20:42 /etc/NetworkManager/dispatcher.d/50-net-selfheal
d39bd75419cf52db2988c612f09e4e2f89f54671a0d7f5fccdfe6f0302381a51  /etc/NetworkManager/dispatcher.d/50-net-selfheal
a350b3427e8f57d5620d56e3ec91863613453febf376fb43548fab09967224cf  /usr/local/sbin/net-selfheal.sh
== nm
active
0
```

⇒ 判据 1/2/3 全部成立，且 dispatcher 与 selfheal 两件的 **sha 与重启前一模一样**（不是重启时被重写/重装）。

---

## 4. 因果归因：1400 是 dispatcher 拉的，不是碰巧

### 4.1 本轮 journal：`net-selfheal.service` 这次**又没赶上 wlan0**（R36 的根因复现）

```
$ timeout -k 10 60 scripts/device-ctl ssh 'journalctl -b -u net-selfheal --no-pager -n 20'
12月 07 23:06:18 elden systemd[1]: Starting net-selfheal.service - HTTPS trust chain + PMTU self-heal after wlan0 is up...
12月 07 23:06:38 elden net-selfheal.pre[1265]: elden: net-selfheal: wlan 未在 20 s 内拿到 IPv4，照常执行（不阻断启动）
12月 07 23:06:38 elden net-selfheal.sh[6876]: [net-selfheal] ca bundle OK: 118 certs, 178673 bytes
12月 07 23:06:38 elden net-selfheal.sh[6876]: [net-selfheal] done, problems=0
12月 07 23:06:38 elden systemd[1]: net-selfheal.service: Deactivated successfully.
12月 07 23:06:38 elden systemd[1]: Finished net-selfheal.service - HTTPS trust chain + PMTU self-heal after wlan0 is up.
```

service 在 `23:06:38` 就跑完了，而 wlan0 到 uptime≈40 s（≈`23:06:58`）才存在 ⇒ 那次 `ensure_pmtu()` 依旧看不到 UP 的 wlan0。
**boot 顺序竞态没被修掉、也修不掉**；1400 只能是 **NM dispatcher 在 wlan0 up/dhcp4-change 时补上的**。

旁证：设备上**没有任何静态 MTU 配置**——1400 不可能来自 NM 连接配置或 udev：

```
$ timeout -k 10 60 scripts/device-ctl ssh 'grep -rn "mtu" /etc/NetworkManager/ | grep -v dispatcher.d; grep -rln "mtu" /etc/udev/rules.d/'
（无输出）
$ nmcli -t -f NAME,DEVICE con show --active
ustcnet:wlan0
lo:lo
lxcbr0:lxcbr0
```

### 4.2 重启后现场重做一次因果测试（瞬时，非配置改动）

```
$ ssh 'ip link set wlan0 mtu 1500; …; /etc/NetworkManager/dispatcher.d/50-net-selfheal wlan0 up; …'
mtu 1400                              ← 起点
mtu 1500                              ← 人为打坏
disp_rc=0
mtu 1400                              ← dispatcher 把 MTU 拉回
disp_eth_rc=0                         ← 非 wlan 事件
mtu 1400                              ← 不动，仍 1400
```

⇒ 重启后 dispatcher **仍然是活的、仍然在做该做的事**。测试只改运行时 MTU（`ip link set`），
**未写任何设备文件**，且做完状态立即回到 1400（上方 `--check` rc=0 是测试后取的）。

### 4.3 dispatcher 内容（重启前后同件，读一次留档）

```
$ ssh 'cat /etc/NetworkManager/dispatcher.d/50-net-selfheal'
#!/bin/sh
# elden (TB322FC) — G1-39：wlan 起来/换网后重跑自愈（否则 boot 顺序会让 MTU 停在 1500）
# 生成者 = scripts/net-selfheal.sh（幂等），判据 = net-selfheal.sh --check rc=0
case "$1:$2" in
wlan*:up|wlan*:dhcp4-change|wlan*:connectivity-change) ;;
*) exit 0 ;;
esac
[ -x "/usr/local/sbin/net-selfheal.sh" ] || exit 0
exec "/usr/local/sbin/net-selfheal.sh" >/dev/null 2>&1
```

---

## 5. 重启后的其它现场（如实，含非判据项）

### 5.1 出网

```
$ nmcli networking connectivity
full
$ ip route show default
default via 114.214.224.1 dev wlan0 proto dhcp src 114.214.224.32 metric 600
$ timeout -k 5 8 curl -sS -o /dev/null -w "http=%{http_code} time=%{time_total}\n" https://www.baidu.com
http=200 time=0.181654
```

- `ping -c 2 -W 3 223.5.5.5` → `2 packets transmitted, 0 received, 100% packet loss`。
  **如实记**：ICMP 全丢，但同时刻 HTTPS 200 + `connectivity=full` ⇒ 判定为**上游 ICMP 策略丢包**，不是出网故障
  （本轮不追这条，超出 H14 范围）。
- `wlan0 … mode DORMANT` 是 client 站在未跑流量时的正常态（重启前后一致），非异常。

### 5.2 常驻服务重启后回来了

```
$ ps -eo pid=,etime=,args= | grep -E "[p]ython3|[s]tress|[f]fmpeg"
   1056       03:02 /usr/bin/python3 /usr/share/kysdk/kysdk-base/conf2-system.py
   1092       03:02 python3 /usr/bin/waydroid container start
   1747       03:01 python3 /usr/local/bin/elden-vosk-bridge
   2695       03:00 /usr/bin/python3 /usr/local/bin/elden-unblank
   2713       03:00 /usr/bin/python3 /usr/share/kysdk/kysdk-base/conf2-session.py
```

同五个 comm/args，`etime` ≈ 3 min（= 本 boot）⇒ 重启前那批常驻件**全部自启回来了**，没有被重启留在死态。

### 5.3 内核串不变

重启前后 `uname -r` 都是 `7.3.6-debug-vk189-suspend-ga6726a2def8f` ⇒ 这次是**同一内核的 warm reboot**，
持久化面没有换内核变量干扰（判据因此干净）。

### 5.4 观察项（非判据、未定位）：wlan0 的 `permaddr` 两次 boot 不同

| | `link/ether` | `permaddr` |
|---|---|---|
| 重启前 | `02:00:82:b2:f8:3a` | `00:03:7f:12:b8:f3` |
| 重启后 | `02:00:82:b2:f8:3a` | `00:03:7f:12:48:95` |

`link/ether`（实际用的 MAC）两次一致；`permaddr`（驱动报的出厂 MAC）变了。**如实记录、未定位**：
可能来自 WCN7861 侧 `perm_addr` 的来源（NV/DT `local-mac-address`/随机化）在不同 boot 取到不同值。
不影响本轮任何判据（MTU 判据不依赖 MAC），但**若要做 MAC 稳定性面**，这是一条新线索。**本轮不动设备、不修。**

---

## 6. 非必需项：droidloom 61 第二次跨重启 —— **SKIP（附原因）**

任务里写明「非必需、不阻塞」。本机**无法用低成本手段确认 `release=61` 这条判据**，故记 **SKIP**，不写 PASS：

```
$ droidloomctl -V
droidloomctl 0.1.0                      ← 二进制只报 crate 版本，不含 release 串（61/62/63）
$ droidloomctl --help | head -8
Commands: install backup restore update start stop restart status wait logs crashes launch applications dpi gpu window-mode
                                        ← 无 version/adb/diff-recipe 子命令（`droidloomctl version` / `droidloomctl adb` 都报 unrecognized subcommand）
$ ls -l /usr/bin/droidloomctl; dpkg -l | grep -i droidloom
-rwxr-xr-x 1 root root 1905064 12月 6日 16:55 /usr/bin/droidloomctl      ← 非 dpkg 包（无版本行）
$ ls /usr/share/doc/droidloom/
README.md                                ← 无 changelog，release tag 推不出来
```

能做且已做的**最小跨重启读数**（重启前后同值，仅作留档，**不声称满足 61 判据**）：

| 读数 | 重启前 | 重启后 |
|---|---|---|
| `droidloomctl -V` | `0.1.0` | `0.1.0` |
| `droidloomctl status` | `cell u1001 is running from /etc/droidloom/cell.json; Android is ready` | 同句 |
| `/etc/droidloom/cell.json` sha256 | `5f79410938f4b0487ef4d24cf0dad655bc5fe9073faeec01b69e606c620c0438`（8240 B，12月6日 16:55） | **同 sha、同大小、同 mtime** |
| `systemctl is-active droidloom / droidloom-cell-net` | `inactive` / `active` | `inactive` / `active` |
| `NRestarts` (droidloom-cell-net) | `0` | `0` |

⇒ 「cell.json 内容跨重启不变」「cell 出网件 self-start 后 `NRestarts=0`」这两条**成立**；
但 `release=61`+`adb=1`+`diff-recipe rc=0` 那套判据**本轮未取**，理由如上。

---

## 7. 边界与合规自查

- **零外发**：本 lane 无任何邮件/issue/PR/MR 动作。
- **设备配置零改动**：不装/删包、不写 `/etc`、不跑 `pm clear`/重装；唯一改动 = **重启本身**；
  另有一次**运行时** `ip link set wlan0 mtu 1500`（§4.2），当场被 dispatcher 拉回 1400，**未落盘**。
- **`MDX5T…`（P40pro 他人机）零写操作**：本轮未跑任何 adb 写命令（adb 仅出现在 `device-ctl who` 的输出里）。
- **设备侧命令**一律套 `timeout -k`；设备侧脚本/单行命令均为 POSIX sh。
- **未 `git commit` / `git push`**；仓内只新增本报告一个文件。

## 8. 回退

无。本 lane 不改仓内产物、不改设备配置；报告若要撤，删本文件即可（设备侧判据都是只读读数）。

## 9. 遗留

1. `permaddr` 跨 boot 变化（§5.4）—— 未定位；若做 MAC 稳定性面，从这里起。
2. `net-selfheal.service` 与 NM 的 boot 顺序竞态是**结构性**的（§4.1），靠 dispatcher 兜底已足够；
   不必再改 service 顺序（改也改不彻底）。
3. ICMP 到 `223.5.5.5` 全丢 / HTTPS 正常（§5.1）—— 未追，非本轮判据。

## 10. 自查门禁

```
$ bash '.pi/plans/2026-12-08-第五十九轮/gate.sh' --lane b
=== lane b: H14 重启持久化
  [ok]   B1 报告在盘
  [ok]   B2 记了 mtu 1400 读数
  [ok]   B3 记了 selfheal --check
  [ok]   B4 记了 dispatcher 文件
  [ok]   B5 记了重启后回连

== gate rc=0
```

最后一行 = `== gate rc=0`（`GATE_RC=0`）。
