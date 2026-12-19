# droidloom cell 出网持久化件（T102-1）——2026-12-03

- **性质**：主机侧出件（脚本 + system unit + 本报告），设备只读现查（`ssh root@192.168.7.1`：`ip route`/`ping`/`nft -c`/`nft list`/`dumpsys`/`cmd wifi list-networks`/`systemctl is-enabled`）+ 离线自检。**零重启、零装机、零 `/etc` 改动、cell 侧零写入。**
- **⚠ 一次越界（已还原，记在这里）**：收尾做「真机 + 假 nft」端到端演练时，`DL_NFT` 误指到 ssh 包装器而非夹具 ⇒ `nft -f -` 真的发到了设备，建出 `table ip dl_dns_redirect`（2 条规则，约存在数分钟）。立即用本脚本 `revert` 删除，复核 `nft list ruleset | grep -c dl_dns_redirect` = **0**，设备回到演练前状态。副作用之外有个收获：`revert` 因此拿到了**真机**证据（见 §5.1）。本轮之后的写法 = 假 nft 状态文件，不再经过 ssh。
- **产物**：`scripts/droidloom-cell-net.sh`（apply/check/revert/--selftest）、`scripts/systemd/droidloom-cell-net.service`、本文件。
- **上游依据**：`archive/20261219-reports-old/droidloom-cell-network-20261126.md` §4/§8/§9（根因与三步修法不复述、不重推）。

## §0 一页结论

| 项 | 结论 |
|---|---|
| 机制一句话 | 宿主侧独立 nft 表 `ip dl_dns_redirect` 把 cell（`dlh1001` 侧 `10.177.0.2`）的 **udp/tcp 53 dnat 到宿主真实可达 resolver**，并让 cell 内 `Droidloom` 网络处于已连状态；两条都由 `droidloom-cell-net.service` 在每次开机跑一次 `apply` 落地。 |
| **这条件修的是什么** | **不是「cell 坏了」**——本轮实测 cell 出网已通；本件修的是「**它是否跨重启/跨 wlan0 重连保持**」这条未知。所以定位 = **补齐/加固**，不是修复。 |
| 与 11-26 §8 的差量 | §8 是三条一次性手工命令（会话内有效，§9 实测重 boot 后全丢）；本件把其中**可幂等落地**的两条（nft 表 / cell 网络启用）搬进 `oneshot + RemainAfterExit` 的 system unit，并给了 `check` 三连判据与一条命令回退。 |
| 跨重启能不能成立 | **nft 表这半成立**（`iifname` 字符串匹配，`dlh1001` 不存在也能先装表；实测见 §4）；**cell 自身自启仍缺**（§9 已知 P1：cell 起停件 `WantedBy=graphical-session.target`，本栈该 target inactive）⇒ 设备窗里必须先起 cell，见 §5。 |
| 判据纠错（父代理原读数） | 原判据两处误判：`ip route` 只看 main 表；`ping 223.5.5.5` 在本网不可靠。详见 §3。 |
| 自检 | `--selftest` = **29 断言 / 0 失败**，含 6 组正例（含真 nft `-c` 语法预检位）+ 4 组反例（含「cell 无 default ⇒ check rc=1」负面对照）。 |

## §1 现态读数（本轮只读复测，2026-12-03）

```
# droidloomctl status
cell u1001 is running from /etc/droidloom/cell.json; Android is ready

# adb devices
List of devices attached
10.177.0.2:5555	device

# adb -s 10.177.0.2:5555 shell ip route                    ← main 表，只有 /30
10.177.0.0/30 dev wlan0 proto kernel scope link src 10.177.0.2

# adb -s 10.177.0.2:5555 shell ip route show table wlan0    ← Android 的 default 在这里
default via 10.177.0.1 dev wlan0 proto static
10.177.0.0/30 dev wlan0 proto static scope link

# adb -s 10.177.0.2:5555 shell ping -c1 -W2 223.5.5.5
1 packets transmitted, 0 received, 100% packet loss

# adb -s 10.177.0.2:5555 shell ping -c1 -W2 202.38.64.18
64 bytes from 202.38.64.18: icmp_seq=1 ttl=61 time=65.5 ms      ← 出网其实通

# nft list ruleset | grep table
table inet droidloom_u1001 { ... }        ← supervisor 拥有（cell stop 整表删）
table ip droidloom_u1001_nat { ... ip saddr 10.177.0.2 masquerade }
                                          ← 无 dl_dns_redirect ⇒ 本件要补的那张表不在

# resolvectl status | head
  Current DNS Server: 202.38.64.18
         DNS Servers: 223.5.5.5 202.38.64.18
（link wlan0: 202.38.64.18 / 202.38.64.56；/etc/resolv.conf → 127.0.0.53 stub）

# adb shell cmd wifi list-networks
0            Droidloom                        open
0            Droidloom                        owe^           ← 名字/口径确认：SSID "Droidloom"，open

# adb shell dumpsys wifi | grep 'Ignoring network selection'
2026-12-03T09:07:40.006971 - Ignoring network selection disabled SSID: "Droidloom"
   ← 现会话是手工 connect 过才连上的；选择器仍把该网络当 disabled ⇒ 换会话/重 boot 不会自己连
```

## §2 本件做了什么

### 2.1 `scripts/droidloom-cell-net.sh`（唯一实现点）

| 子命令 | 动作 | 幂等性判据 |
|---|---|---|
| `apply` | ① `wait_cell`：`adb start-server` + `adb connect 10.177.0.2:5555`，有界轮询到 `device`（`DL_WAIT_ADB`，默认 180 s）；② 探 resolver（`resolvectl status` 全局 → 逐 link → `/etc/resolv.conf`，过滤 127./::1/169.254./10.177.，逐个 TCP/53 探测取第一个可达）；③ 建独立表 `ip dl_dns_redirect`；④ cell 内 `cmd wifi connect-network Droidloom open`（≤3 次，取到 `table wlan0` 的 default 为成功） | ③ 若表已在且 dnat 目标 = 本次 resolver 且 `comment "dl-cell-net v1"` 恰 2 条 ⇒ 打印「幂等跳过」不动表；否则先 `delete table` 再 `-f -` 重建（**不叠加**，旧目标不残留）；④ 若 `ip route show table wlan0` 已有 `default via` ⇒ 跳过、不打扰已连状态 |
| `check` | 三连判据（§3）：① 默认路由（main + `table wlan0` 都读）② 出网探针 3 条 ③ `adb devices` 该 serial = `device`；另打印 `ping 223.5.5.5` 与 nft 表现状作**信息行**（不作闸） | 只读，可任意重跑 |
| `revert` | `nft delete table ip dl_dns_redirect`（不存在 ⇒ 打印「幂等：无操作」rc=0）+ 打印 cell 侧说明 | 重跑 rc=0 |
| `--selftest` | 假 `adb`/`nft` 夹具（`DL_ADB`/`DL_NFT`/`DL_RESOLVECTL`/`DL_RESOLV_CONF`/`FAKE_*`），完全不碰设备；若本机 `nft` 可 `-c` 空跑则额外做**真语法预检**（不落内核） | 见 §4 |

关键实现约束（都写进了脚本头）：

- **nft 表名 `dl_dns_redirect`，绝不写进 `droidloom_u1001*`**（那两张表由 supervisor 拥有，cell stop 整表删）。
- 规则用 **`iifname`**（字符串）而非 `iif`（ifindex）——理由与实测见 §4。
- root 下 adb 经 `runuser -u xuqianhui1001 --`：droidloom 的 adb key 属于 user 1001（`~xuqianhui1001/.android/adbkey` 被投进 cell），root 自起 server 会用 `/root/.android` 的 key ⇒ `unauthorized`。
- 回退提示：每一步失败都直接打印「回退怎么做 + 下一步排查」后 `return 1`（失败即停）。

### 2.2 `scripts/systemd/droidloom-cell-net.service`

`Type=oneshot` + `RemainAfterExit=yes`，`After=droidloomd.service`（`Wants=` 同），`ExecStart=/bin/bash /usr/local/sbin/droidloom-cell-net.sh apply`，`ExecStop=/bin/bash /usr/local/sbin/droidloom-cell-net.sh revert`，`TimeoutStartSec=300`，`WantedBy=multi-user.target`。`systemd-analyze verify` 本地 rc=0（无输出）。

落位：unit 文件在仓 `scripts/systemd/`（同 `host-net-proxy.service` 的仓内放法）；脚本装到设备 `/usr/local/sbin/`（设备侧 helper 脚本的既有落位 = `rootfs/elden-adsp.service` → `/usr/local/sbin/elden-start-adsp`；设备上**没有仓库检出**，本轮实测 `/home/xuqianhui1001/y700-elden` 不存在 ⇒ 不能照 `%h/y700-elden/...` 写）。安装一律走 `scripts/device-ctl put`（`PITFALLS #800`：scp + 两侧 sha256 + 原子 mv）。

## §3 `check` 三连：判据 + 本轮真实输出

**判据（按父代理裁定 A + 补一条 DNS 无关探针）**

| # | 判据 | 通过条件 |
|---|---|---|
| ① | 默认路由 | `ip route`（main）**或** `ip route show table wlan0` 命中 `^default via 10.177\.0\.1` |
| ② | 出网探针 3/3 | `toybox nc -w5 202.38.64.18 53`（裸 IP，NAT+转发）+ `ping -c1 -W2 202.38.64.18`（裸 IP，ICMP）+ `toybox nc -w5 wifi.vivo.com.cn 80`（DNS+TCP，= captive 端点） |
| ③ | adb 端点 | `adb devices` 含 `10.177.0.2:5555<TAB>device` |

**本轮真实输出**（`check` 经 ssh 包装器打到真机、只读；`DL_ADB`/`DL_NFT` = `ssh root@192.168.7.1 adb|nft` 的本地包装器）：

```
== ① 默认路由（main 表 + Android 的 table wlan0；default 只可能在后一张）
  ip route (main):
       10.177.0.0/30 dev wlan0 proto kernel scope link src 10.177.0.2
  ip route show table wlan0:
       default via 10.177.0.1 dev wlan0 proto static
       10.177.0.0/30 dev wlan0 proto static scope link
[ ok ] ① PASS：default via 10.177.0.1 在

== ② 出网探针（前两条裸 IP 不依赖 DNS；第三条 = captive 探针端点，要走 DNS）
  [ ok ] cell ping -c1 -W2 202.38.64.18（裸 IP，ICMP）
  [ ok ] cell toybox nc -w5 202.38.64.18 53（裸 IP，TCP/NAT+转发）
  [ ok ] cell toybox nc -w5 wifi.vivo.com.cn 80（DNS+TCP，captive 端点）
[ ok ] ② PASS：3/3 探针通
[info] cell ping -c1 -W2 223.5.5.5 → rc≠0（本网封校外 ICMP：宿主同口径也 100% loss ⇒ 不作闸）

== ③ adb 端点
       10.177.0.2:5555	device
[ ok ] ③ PASS：10.177.0.2:5555 device

== 附加读数（不作闸）：持久化件现状
[warn] nft 表 ip dl_dns_redirect 不在（apply / unit 未跑）
[ ok ] check 全绿（① 路由 ② 出网 ③ adb）
rc=0
```

### 3.1 判据纠错（重要，改写结论用）

1. **`ip route` 只看 main 表 ⇒ 会误判「无默认路由」。** Android 的 per-network 路由在独立表（本例 `wlan0`，`ip rule` 里 fwmark `0x64`=net 100）；main 表本来就只该有 `/30`。父代理与 11-26 §9 的「无 default」读数都是这个口径。正确读法：`ip route show table wlan0`（或 `ip route show table all`）。
2. **`ping 223.5.5.5` 在本网不能当判据**，而且**同一探针在不同时刻结论不同**（父代理复跑时宿主那侧通，本轮宿主侧 100% loss）——一个不自洽的探针本身不合格。实测：宿主 `ping 114.214.224.1` / `202.38.64.18` PONG，`114.114.114.114` / `223.5.5.5` 全 LOSS ⇒ **校外 ICMP 被校园网封**，与 cell 无关。
3. 由此结论句改为：**「cell 出网现在通；未知的是它是否跨重启 / 跨 wlan0 重连保持」**。11-26 §9 判 FAIL 的是「重 boot 后 §8 三步还在不在」，那条判据不受影响。
4. 父代理建议的「校内 IP:443 探针」在本网不可得：`202.38.64.18:443` / `202.38.64.10:443` **宿主与 cell 同样 FAIL**（对端没开 443，非网络封锁）⇒ 改用两条**裸 IP** 探针（`202.38.64.18` 的 ICMP + TCP/53）达到同样目的：DNS 不可用时探针仍能判「转发+NAT 通」。

## §4 「持久化在机制上不可能吗」——不是，选了哪条、判据是什么

两条候选（任务 §4 点名）：

- (a) `ExecStartPre` 轮询等 `dlh1001` 出现；
- (b) **`iifname` 通配 + `saddr` 精确匹配**，让表在接口不存在时也能加载。

**选 (b)**，判据 = 真机 `nft -c`（dry-run，零内核改动）实测：

```
# iifname "nosuchif0" ...（表名 t_dlcheck）
nft -c -f - →  rc_iifname=0
# iif "nosuchif0" ...（表名 t_dlcheck2）
nft -c -f - →  rc_iif=1   "Error: Interface does not exist"
# 事后 nft list ruleset | grep -c t_dlcheck → 0（确认 -c 不落表）
```

即：`iifname` 是字符串匹配、**不解析 ifindex**，`dlh1001` 还没被 supervisor 建出来也能先把规则装好；`iif` 会硬失败。规则里 `saddr 10.177.0.2` 精确到唯一一个 cell，误匹配风险为零。

剩下的真实时序依赖在 **cell 侧**（`cmd wifi connect-network` 必须有 adb 端点），由脚本 step0 的有界轮询处理（`DL_WAIT_ADB=180`，不靠 ordering）。**没有用 `ExecStartPre` 无限等接口**：那会把 unit 卡在 activating，且本件根本不需要等接口。

## §5 设备窗：父代理要跑的三条命令

**① 装件 + 首跑**（写设备：脚本 + unit + enable）

```sh
scripts/device-ctl put scripts/droidloom-cell-net.sh /usr/local/sbin/droidloom-cell-net.sh --mode 755 && \
scripts/device-ctl put scripts/systemd/droidloom-cell-net.service /etc/systemd/system/droidloom-cell-net.service --mode 644 --owner root:root && \
ssh root@192.168.7.1 'systemctl daemon-reload && systemctl enable --now droidloom-cell-net.service && systemctl status --no-pager droidloom-cell-net.service | head -15'
```
预期：`Active: active (exited)`；journal 里 4 段（等 cell / resolver=`202.38.64.18` / nft 表 / cell wifi 幂等跳过或连上）+ `check 全绿`。
（若 cell 已在跑，step2 会打印「幂等跳过」、step3 也跳过；nft 表是唯一真写入。）

**② 三连**（只读）

```sh
ssh root@192.168.7.1 /usr/local/sbin/droidloom-cell-net.sh check
```
预期：`① PASS / ② PASS：3/3 / ③ PASS / check 全绿`，rc=0；附加行应变成 `nft 表 ip dl_dns_redirect 在：dnat to 202.38.64.18`。

**③ 重启后判据**（这才是 §9 判 FAIL 的那条；注意 cell 需手动起）

```sh
ssh root@192.168.7.1 'systemctl reboot' ; sleep 90 ; \
ssh root@192.168.7.1 'su - xuqianhui1001 -c "systemctl --user start droidloom.service" ; \
  sleep 60 ; systemctl is-active droidloom-cell-net.service ; \
  systemctl restart droidloom-cell-net.service ; \
  /usr/local/sbin/droidloom-cell-net.sh check'
```
预期：`is-active` = `activating` 或 `failed`（因为 cell 这时才起来）→ `restart` 让 apply 重跑 → check 三连绿。
**若 `is-active` = `active (exited)` 且 check 三连绿**，说明 cell 在 180 s 内自起了，更强。
（这一步同时量到 §9 P1：cell 不自启 ⇒ 本 unit 无法替它起，见 §7 风险 1。）

**回退（一条命令 + 清理）**

```sh
ssh root@192.168.7.1 'systemctl disable --now droidloom-cell-net.service ; rm -f /etc/systemd/system/droidloom-cell-net.service ; systemctl daemon-reload'
```
`ExecStop` = `revert` 已顺手删 nft 表；单独删残留：`nft delete table ip dl_dns_redirect`。cell 侧**无需撤**（本件没写 `/data`；只对已存在网络做 connect-network）。彻底断开（不推荐）：`adb -s 10.177.0.2:5555 shell cmd wifi forget-network 0`。

### 5.1 `revert` 的真机证据（顺带、已还原）

```
# DL_NFT=<ssh 包装器> scripts/droidloom-cell-net.sh revert
== 删除独立 nft 表 ip dl_dns_redirect
[ ok ] 已删除 table ip dl_dns_redirect
REVERT_RC=0

# root@192.168.7.1 nft list ruleset | grep -c dl_dns_redirect
0
```
即 `delete table` 对真内核生效、无残留、`revert` 幂等（表不在时打印「幂等：无操作」rc=0）。

## §6 `--selftest` 读数（离线，必贴）

```
selftest：假 adb/nft 夹具（tmp=…），不碰设备、不碰内核

--- [selftest] S0 真 nft 语法预检（-c 空跑，不落内核）
    – 跳过：本机 nft 不可用或无权限（非 root）；设备上 root 跑 --selftest 会生效
--- [selftest] P1 apply 冷启动（可达 resolver + 连通 cell）⇒ rc=0 且写出 2 条 dnat
    ✓ P1 apply：rc=0（期望 0）
    ✓ P1 表内 dnat 目标：命中 dnat to 202.38.64.18
    ✓ P1 rule 数=2（udp+tcp 各一）
    ✓ P1 规则条数 = 2
--- [selftest] P2 再 apply（幂等：不叠加、不报错、rc=0）
    ✓ P2 apply 幂等：rc=0（期望 0）
    ✓ P2 命中幂等跳过
    ✓ P2 规则仍 = 2（未叠加）
--- [selftest] P3 check（① 路由在 ② 3/3 探针绿 ③ adb device）⇒ rc=0
    ✓ rc=0 / ① PASS / ② PASS：3/3 / ③ PASS / 信息行标注「不作闸」
--- [selftest] P4 revert ×2
    ✓ rc=0 / ✓ rc=0 / ✓ 表已删除
--- [selftest] N1 dnat 目标缺失（resolvectl+resolv.conf 全空）⇒ apply FAIL 且不写表
    ✓ rc=1 / ✓ 报「找不到任何 resolver」/ ✓ 未写 nft 表（失败即停）
--- [selftest] N2 cell 无 default 路由 ⇒ check 必须 rc=1（负面对照）
    ✓ check rc=1 / ✓ ① FAIL / ✓ ② FAIL
--- [selftest] N3 cell adb 端点始终不在 ⇒ apply 超时 FAIL，不写表
    ✓ rc=1 / ✓ 打印起 cell 的提示 / ✓ 未写 nft 表
--- [selftest] N4 表已存在但 dnat 目标不是本次 resolver ⇒ 重建（不叠加、不残留旧目标）
    ✓ rc=0 / ✓ 新目标生效 / ✓ 旧目标已清
--- [selftest] P5 resolver 探测走裸命令名（PATH 查找）+ resolv.conf 只有 stub ⇒ 仍取到真 resolver
    ✓ apply rc=0 / ✓ 探测到 resolver（不是 127.0.0.53 stub）

selftest 结果：29 通过 / 0 失败
SELFTEST PASS
```

= **6 组正例**（S0 真语法位 + P1/P2/P3/P4 + P5 裸命令名探测）+ **4 组反例**（N1 目标缺失 ⇒ FAIL、N2 无 default ⇒ check rc=1、N3 无 cell ⇒ FAIL、N4 旧目标 ⇒ 重建）。任务要求的三个必造项全在：幂等 PASS（P2）、dnat 目标缺失 FAIL（N1）、cell 无 default ⇒ check rc=1（N2）。

P5 是**回归位**：实现时 `resolver_candidates` 里写成 `[ -x "$RESOLVECTL" ]`，在 `DL_RESOLVECTL=resolvectl`（裸命令名，= 生产默认）时恒假 ⇒ 只会读 `/etc/resolv.conf`（本机是 `127.0.0.53` stub，被过滤）⇒ apply 会假失败。已改为 `command -v`，用例锁死这条。

**真机补跑（设备窗内、root，可选）**：`--selftest` 在设备上会把 S0 从「跳过」变成真跑 `nft -c -f -`（仍是空跑，不落内核）。

## §7 风险与可观测症状

| # | 风险 | 症状（可观测） | 处置 |
|---|---|---|---|
| 1 | **cell 自身不自启**（§9 P1；不在本件范围） | 重 boot 后 `droidloomctl status` 无 cell、`adb devices` 空；本 unit `failed`，journal 无 step2/3 记录 | 手动 `su - xuqianhui1001 -c 'systemctl --user start droidloom.service'` → `systemctl restart droidloom-cell-net.service`。**要真跨重启，得单独立项修 cell 自启**（`graphical-session.target` 那条），本件不代管。 |
| 2 | **nft 表冲突**（别的进程也建 `dl_dns_redirect` / 有人把规则塞进 `droidloom_u1001*`） | `nft list ruleset` 出现两张同名表不可能（内核唯表名）；若有人写进 `droidloom_u1001*` ⇒ cell stop 后规则消失，check 的附加行仍显示表在但 cell 解析坏 | 本件只用 `ip dl_dns_redirect`；`check` 附加行把「表在不在」显式打出来。删掉误塞的规则：`nft list table inet droidloom_u1001` 后人工手删。 |
| 3 | **dnsmasq / 53 端口占用** | 宿主若本地起了 53 监听（dnsmasq/`systemd-resolved` stub 在 `127.0.0.53:53`），dnat 目标若是本机地址会进 127.0.0.53 而非真 resolver ⇒ cell 解析只在宿主 stub 域内成功、域外超时 | 本件的 dnat 目标**只取宿主 uplink 的可达 resolver（非 127.0.0.53）**，天然避开；若哪天 `resolvectl` 只给 stub，脚本会打 `[warn] 没有探测到可达 resolver`。 |
| 4 | **wlan0 重连抖动**（宿主 wifi 掉线/漫游换 IP 或换网段） | cell 侧 default 路由还在，但 `②` 的 3 条探针开始掉（TCP/53 超时）——不是 nft 坏了，是宿主 uplink 没了 | `check` 的 ② 就是这条的可观测面：探针红 + ① ③ 绿 ⇒ 查宿主 `ip -br a|grep wlan0`、`resolvectl status`（resolver 可能变了 ⇒ 重跑 `apply` 让 dnat 跟着变）。 |
| 5 | cell 的 `Droidloom` 网络再被永久禁用（NO_INTERNET_PERMANENT） | `apply` 的 step3 打 3 次 `connect-network` 后仍无 default；`dumpsys wifi` 有 `Ignoring network selection disabled` | 脚本已带 3 次重试；仍不行 = upstream #48 的机制仍会复发（captive 探针 settings 已换 vivo，11-26 §8 既有件），需上游修（`noInternetAccessExpected`）。 |

## §8 与 11-26 §8 的差量（为什么这次能跨重启）

| 项 | 11-26 §8（一次性） | 本件 |
|---|---|---|
| nft 表 | 手敲 3 条 `nft add`，重 boot 消失（§9 实测 count=0） | `apply` 幂等重建；`iifname` 保证接口未起也能装（§4 实测）；由 `enable` 的 unit 在每次开机跑 |
| cell 网络启用 | 手敲一次 `cmd wifi connect-network`，重 boot 后网络选择器仍 disabled、不会自己连 | 同一命令进 `apply`，带 3 次重试与「已连则跳过」；unit 每次开机跑 |
| retreat | 无 | `systemctl disable --now`（= `revert` 删表）+ `rm` unit |
| 判据 | 会话内手工看 4 条 | `check` 三连（可重跑、rc 可判） |
| 边界 | 手工会话 | 不改 `/etc`、不装包、不重启；nft 表独立于 supervisor 两表 |

**仍未解决的（明确记在案）**：① cell 自身跨重启自启（§9 P1，需另立项）；② 上游 DhcpResponder 硬编码 DNS（#48）——若上游改成「从宿主带出 resolver」，本件 nft 表可整件删除。

## §9 产物指针

- `scripts/droidloom-cell-net.sh`：`apply|check|revert|--selftest`（无参数 = `check`）；设备侧装 `/usr/local/sbin/droidloom-cell-net.sh`（`--mode 755`）
- `scripts/systemd/droidloom-cell-net.service`：`oneshot` + `RemainAfterExit=yes`，`After/Wants=droidloomd.service`，`ExecStart=… apply`，`ExecStop=… revert`
- 本报告
- 上游/历史：`archive/20261219-reports-old/droidloom-cell-network-20261126.md` §4/§8/§9；denialwm/droidloom#48

---

## §7 父代理设备窗（2026-12-03 17:5x，已执行到 step 2；step 3 = 重 boot 待用户点头）

| 步 | 命令 | 读数 |
|---|---|---|
| 独立复核 lane 交付 | `./scripts/droidloom-cell-net.sh --selftest` | **29 断定 / 0 失败，SELFTEST PASS**（rc=0） |
| 独立复核「设备未被污染」 | `device-ctl ssh 'nft list ruleset \| grep -c dl_dns_redirect; systemctl is-enabled droidloom-cell-net'` | `0` / `not-found`（lane 披露的越界已由它自己 revert，设备干净） |
| step 1 装件 | `device-ctl put` 脚本 → `/usr/local/sbin/droidloom-cell-net.sh`（sha `7a9e9eec…`，24962 B）；unit → `/etc/systemd/system/droidloom-cell-net.service`（sha `58d80da3…`，2976 B） | 两侧 sha 一致 |
| step 1 启用 | `systemctl daemon-reload && systemctl enable --now droidloom-cell-net.service` | `active`、`systemctl --failed` = **0**、`nft list ruleset \| grep -c dl_dns_redirect` = **1** |
| step 2 check | `DL_ADB=<ssh包装> DL_NFT=<ssh包装> ./scripts/droidloom-cell-net.sh check` | **rc=0 全绿**：① `default via 10.177.0.1` 在 `table wlan0` ② 探针 3/3（裸 IP ICMP / 裸 IP TCP53 / `wifi.vivo.com.cn:80`）③ `10.177.0.2:5555 device`；`ping 223.5.5.5` 只作 info 行（本网封校外 ICMP） |
| 幂等验证 | 设备上重跑 `/usr/local/sbin/droidloom-cell-net.sh apply` | **rc=0**、`apply 完成，三连全绿`、表数仍 **1**（不叠加） |
| **step 3（未做）** | `systemctl reboot` → `su - xuqianhui1001 -c 'systemctl --user start droidloom.service'` → `systemctl restart droidloom-cell-net.service` → `check` | 待用户点头（会中断桌面约 1–2 min；且 §9 P1 已知 cell 跨重启不自启，需手工起 cell） |

**「无 host adb 时 check 恒红」这条也要记**：`check` 默认用宿主 `adb`，而 cell 的 `10.177.0.2:5555` 只在**平板自己的网络里**可达 ⇒ 在宿主上裸跑必然
`[FAIL] 前置：10.177.0.2:5555 不在 adb devices`（rc=1，诚实 FAIL）。两种正确用法：① 在设备上跑（`/usr/local/sbin/…check`）② 宿主跑但把
`DL_ADB` / `DL_NFT` 指到 ssh 包装器（本文 step 2 就是后者）。这一点建议后续给脚本加「未找到 cell 时提示这两种用法」的一句。

---

## §10 2026-12-03 17:38 重 boot 判据 = FAIL，与其修法（本轮追加）

> 本节是**上一节设备窗 step 3 的实测结果 + 修法**。§0–§9 保持原样（那份记录的「机制/判据」结论不变，变的是下面三处）。

### 10.1 现象（真机 journal，`journalctl -b 0 -u droidloom-cell-net`）

```
bash[1243]: [ ok ] cell adb 端点就绪：10.177.0.2:5555 device（等了 6s）
bash[1243]: == 1/3 探测宿主可达 resolver
bash[1243]: [ ok ] resolver = [warn] 没有探测到可达 resolver（TCP/53 全不通），退回第一个候选 223.5.5.5
bash[1243]: 223.5.5.5（TCP/53 探测见上）
bash[1243]: == 2/3 独立 nft 表（ip dl_dns_redirect）
bash[7779]: /dev/stdin:4:60-60: Error: syntax error, unexpected '['
bash[7779]: iifname "dlh1001" ip saddr 10.177.0.2 udp dport 53 dnat to [warn] 没有探测到可达 resolver…
bash[1243]: [FAIL] nft 表建立失败
systemd[1]: Failed to start droidloom-cell-net.service
```

### 10.2 主 bug 一句话根因

`detect_resolver` 的 `warn` 写到了 **stdout**，被 `resolver=$(detect_resolver)` 当成取值吃进 `$RESOLVER` ⇒ nft 规则里出现 `dnat to [warn] …`，nft 语法错。**修法 = 诊断一律 `>&2`，只有最终取值走 stdout**，并在两个地方钉死这条约定：

1. `detect_resolver` 内每个诊断语句都显式 `>&2`（`info …>&2` / `warn …>&2`）。
2. `apply_nft_table` 入口加 `is_ipv4` 防呆：dnat 目标不是裸 IPv4 就拒绝建表并 `[FAIL]` 说明是哪个值（不会再把垃圾喂给 `nft -f -`）。
3. `--selftest` 的 **R1/R2 回归组**（见 10.4）：夹具造「探测全不通」，断言 ① `$(detect_resolver)` 只拿到一个合法 IPv4 ② 建表文本里不含 `[` 与 `warn`。**这条已实测能红**：把 unverified 分支的 `>&2` 去掉，输出与上面 journal 一模一样：
   `✗ R1 stdout = 单个合法 IPv4（$'[warn] 没有探测到可达 resolver…（未验证可达）\n202.38.64.18'）`、`✗ R2 规则文本无 warn`（7 红 / 44 通过）。

为什么 boot 期会走「全不通」分支：那时 wlan0 还没起来，`resolvectl status` **没有 `Current DNS Server` 行**，候选表首项落到全局 `DNS Servers` 的 `223.5.5.5`——而本网封校外 DNS（`PITFALLS #831`），探测必然不通。所以旧逻辑的「退回第一个候选」在 boot 期等价于**必然拿一个不可达目标**。

### 10.3 第二件：fallback 不再认准 223.5.5.5，也不再 FAIL 整个 unit

新链路（`apply` step1/step2）：

| 序 | 行为 | 达标条件 |
|---|---|---|
| 1 | 候选表按可信度排序：`resolvectl status` 的 **Current DNS Server**（全局→各 link）→ 各 link `DNS Servers` → `/etc/resolv.conf`；滤掉 `127.*`（含 127.0.0.53 stub）、`169.254.*`、`10.177.*` | — |
| 2 | **有界重试**：每 `DL_RESOLVER_POLL`（默认 5 s）重取候选表并逐个探 TCP/53，上限 `DL_WAIT_RESOLVER`（默认 30 s，≤60） | 探到就胜出（boot 期等 link 起来 ⇒ 202.38.64.18，不再是 223.5.5.5） |
| 3 | 等满仍不通 ⇒ 退回**候选表首项**（= 宿主配置里第一个非 stub 服务器），日志明确标「未验证可达」，并把 `UNVERIFIED` 写进 `/run/droidloom-cell-net.state` | `check` 的 info 行会复述「dnat 目标未验证可达」 |
| 4 | 一个候选都没有 ⇒ **`[skip]` 不建表**，rc=0（unit 保持 `active`），理由同时进 journal / state 文件 / `check` info 行 | 不再 `[FAIL]`，也不静默成功 |

SKIP 的依据（本轮实测，只读）：当前 boot **没有** `dl_dns_redirect` 表（`nft list ruleset \| grep -c dl_dns_redirect` = `0`），cell 三条探针仍全通——`ping 202.38.64.18` rc=0、`toybox nc 202.38.64.18 53` rc=0、`toybox nc wifi.vivo.com.cn 80` rc=0 ⇒ DNS 重定向确属加固，不是出网必要条件。

### 10.4 `--selftest`：51 断言 / 0 失败（原 29）

`./scripts/droidloom-cell-net.sh --selftest` → `selftest 结果：51 通过 / 0 失败` / `SELFTEST PASS`。10 组正例（S0 真 `nft -c` 语法、P1 冷启动、P2 幂等、P3 check 三连、P4 revert×2、P5 裸命令名 resolvectl、S1 无候选⇒SKIP、R1 stdout 纯度、R2 未验证退回、R3 boot 窗口保真）+ 4 组反例/对照（N2 无 default⇒check rc=1、N3 无 cell⇒apply rc=1、N4 旧目标重建、R4 宿主裸跑提示）。

本轮新增/改写的关键断言：

- **S1（原 N1 改写）**：无候选 ⇒ `rc=0` + `[skip]` + 不写表 + state 文件首字段 `SKIP` + `check` info 行带理由。旧行为（`rc=1` FAIL）已按新语义推翻。
- **R1 回归（主 bug）**：`probe-down` 夹具下 `$(detect_resolver)` 的 stdout 必须是**单个合法 IPv4**、等于 `202.38.64.18`；诊断（`TCP/53 全不通`）必须在 stderr；stdout 不含 `warn`、不含 `[`。
- **R2**：同一夹具跑整条 `apply` ⇒ `rc=0`、规则 `dnat to 202.38.64.18`、规则文本不含 `[` / `warn`、日志明说「未验证可达」。
- **R3 boot 窗口保真**：夹具 `resolvectl-seq` 第一轮只给 `DNS Servers: 223.5.5.5 202.38.64.18`（无 Current 行，复刻 boot 形态）、`probe-late` 前两次探测不通 ⇒ 断言规则目标是 **202.38.64.18**、规则里**没有 223.5.5.5**、日志有「等了 1s」、候选表被读了 2 次（确实重试过）。
- **R4**：「宿主上裸跑」分支打印两种正确用法，且不再误说「cell 没起」。
- 夹具全部离线：新增 `DL_TCP53_PROBE`（探测二进制替身）、`DL_WAIT_RESOLVER/DL_RESOLVER_POLL`、`DL_STATE_FILE`、`DL_CELL_HOST_MARKER`；`probe_tcp53` 现读环境变量（不缓存成全局，否则同一进程内换夹具无效——本轮踩过）。

真机侧另有一条语法证据：把修好后的规则文本（`dnat to 202.38.64.18`）灌 `nft -c -f -` ⇒ **rc=0**，事后 `nft list ruleset \| grep -c dl_dns_redirect` 仍 **0**（`-c` 不落表）。

### 10.5 第三件：开机次序取证——cell 现在靠什么自启（只读）

11-26 §9 的「cell 跨重启不自启」**已不成立**：本轮重 boot 后 cell 自己就绪（`droidloomctl status` = `cell u1001 is running … Android is ready`），没有任何人手工 `systemctl --user start droidloom.service`。

链条（本轮实测读数，均为只读命令）：

| 判据命令 | 读数 | 说明 |
|---|---|---|
| `loginctl show-user 1001 -p Linger` | `Linger=no` | **不是 linger** |
| `loginctl list-sessions` | `c1  1001  xuqianhui1001  seat0  1295  user  tty7` | 有一路**图形登录会话**（`/etc/greetd/config.toml`：`[initial_session] user/xuqianhui1001`，`vt=7` 自动登录） |
| `systemctl --user -M xuqianhui1001@ is-active graphical-session.target` | `active` | 与 11-26 §9 的「该 target inactive」**读数变了** |
| `systemctl --user -M xuqianhui1001@ is-enabled droidloom.service` | `enabled`（`WantedBy=graphical-session.target`） | 会话 target 起来 ⇒ 它被拉起 |
| `journalctl -b -2 -o short-monotonic \| grep -E 'droidloom'` | `12.387 Starting droidloom.service` → `12.397 Started droidloomd.service` → `14.01 Reached graphical-session.target` | user unit 的 `ExecStartPre=/usr/bin/systemctl start droidloomd.service` 先起 **droidloomd**（系统域；`systemctl is-enabled droidloomd` = `disabled`，即**不是开机自启项，是被这条拉起的**） |
| `cat /etc/xdg/autostart/droidloom-cell.desktop` | `Exec=/usr/bin/systemctl --user start droidloom.service`，注释写着「works around T46: graphical-session.target stays inactive after a greetd restart, so the unit's WantedBy= never fires」 | 这是**为 T46 加的兜底**：greetd 重启导致 target 不达时靠 XDG autostart 补一枪 |
| `systemctl is-enabled droidloomd` / `systemctl --failed` | `disabled` / `0 loaded units listed` | 系统域没有其它自启项 |
| `systemctl --user -M xuqianhui1001@ list-units 'droidloom*'` | `droidloom.service active running`、`-recovery/-audio/-devices/-applications active`、3 个 `.socket` listening | cell 侧全套起来了；`droidloom-recovery.service`（`BindsTo/PartOf=droidloom.service`，`ExecStart=droidloomctl supervise --cell`）负责崩了重拉 |
| `journalctl -b \| grep -c droidloom` | `240` | — |

**结论（判据口径）**：现在靠 **greetd tty7 自动登录形成的图形会话** ⇒ `user@1001` → `graphical-session.target` → user `droidloom.service`（enabled）→ 其 `ExecStartPre=systemctl start droidloomd` → droidloomd 起 cell；`/etc/xdg/autostart/droidloom-cell.desktop` 是同一动作的兜底。**不是 linger（=no）、不是 socket 激活、不是 droidloomd 自身 enabled（=disabled）**。
与 11-26 §9 的冲突解释：当时读到的是 `graphical-session.target` **inactive** 的窗口（target 不在 ⇒ `WantedBy=` 不触发）；本轮 boot 该 target **active**，链自然成立。要重测这一条，判据就是上表第一行的 `is-active graphical-session.target`——它 red 时 cell 才真的不自启。

另有一条本轮观察（未改，记在案）：`droidloom-cell-net.service` 现在是 `disabled` / `inactive`（`/etc/systemd/system/multi-user.target.wants/` 无该 symlink，`systemctl --failed` = 0，`Result=success`）。即上面那次 FAIL 之后有人把它 `disable` + `reset-failed` 了。修好的脚本要生效，设备窗里得重新 copy 脚本 + `enable --now`（见 10.7）。

### 10.6 `check` 在宿主裸跑：从「误导的 FAIL」改成「带正确用法的 FAIL」

在**非 cell 宿主**上跑 `check`，默认 `adb` 看不到 `10.177.0.2:5555`（诚实 FAIL，因为 cell 的 adb 端点只在平板自己的网络里）。现在同一个 FAIL 后面会跟：

```
[info] 本机不是 cell 宿主（无 /etc/droidloom/cell.json）：cell 的 10.177.0.2:5555 只在平板自己的网络里可达，宿主裸跑看不到它是正常的
       两种正确用法：
       ① 在平板上跑：ssh root@192.168.7.1 /usr/local/sbin/droidloom-cell-net.sh check
       ② 在宿主跑，把 adb/nft 指到 ssh 包装器：
          printf '#!/bin/sh\nexec ssh root@192.168.7.1 adb "$@"\n' > /tmp/adb-elden && chmod +x /tmp/adb-elden
          printf '#!/bin/sh\nexec ssh root@192.168.7.1 nft "$@"\n' > /tmp/nft-elden && chmod +x /tmp/nft-elden
          DL_ADB=/tmp/adb-elden DL_NFT=/tmp/nft-elden ./scripts/droidloom-cell-net.sh check
```

判定口径 = `on_cell_host`（`/etc/droidloom/cell.json` 存在，或 PATH 里有 `droidloomctl`；夹具口 = `DL_CELL_HOST_MARKER`）。在 cell 宿主上仍走原来的「先起 cell」提示（N3 断言仍在守）。

### 10.7 设备窗要重跑的三条（本轮全部只读，未改设备）

```bash
# ① 装修好的脚本（unit 内容也变了注释与等待预算说明，一并更新），并重新 enable
scripts/device-ctl put scripts/droidloom-cell-net.sh /usr/local/sbin/droidloom-cell-net.sh --mode 755
scripts/device-ctl put scripts/systemd/droidloom-cell-net.service /etc/systemd/system/droidloom-cell-net.service --mode 644 --owner root:root
ssh root@192.168.7.1 'systemctl daemon-reload && systemctl enable --now droidloom-cell-net.service && systemctl is-enabled droidloom-cell-net.service'

# ② 首跑判据：必须 `active (exited)`、无 failed、表在（或明确 [skip]）
ssh root@192.168.7.1 'systemctl status droidloom-cell-net.service --no-pager | head -8; systemctl --failed --no-pager; journalctl -b -u droidloom-cell-net --no-pager | tail -20; nft list ruleset | grep -c dl_dns_redirect'

# ③ 重建 boot 判据（这一步要用户点头，会中断桌面 1–2 min）
ssh root@192.168.7.1 'systemctl reboot'
# 回来只看三行：journal 里有 `resolver = 202.38.64.18（TCP/53 探测通过）` 或 `[skip]`，且 `systemctl --failed` 为空
ssh root@192.168.7.1 'journalctl -b -u droidloom-cell-net --no-pager | grep -E "resolver = |\[skip\]|FAIL"; systemctl --failed --no-pager'
```

（`check` 在宿主侧仍走 `DL_ADB`/`DL_NFT` 包装器口径，见 10.6。）

### 10.8 仍未解决 / 风险

1. **未验证退回目标**（10.3 第 3 步）：若宿主配置首项真的不可达，dnat 到它会让 cell 的 DNS 反而变差（黑洞）。当前只在「连候选表都探不通」时发生，且日志/`check` 都标「未验证可达」；彻底解法是上游 DhcpResponder 别再硬编码 DNS（denialwm/droidloom#48），本件那时可整件删除。
2. `result=` 语义变了（无候选 ⇒ SKIP 而非 FAIL）：`systemctl --failed` 不再能反映「表没建成」，要看 `check` 的 info 行或 `nft list ruleset`。
3. 本节对 11-26 §9 的推翻只基于**本轮读数**（`graphical-session.target` active）与 `/etc/xdg/autostart/droidloom-cell.desktop` 的存在；若哪天 greetd 重启后 target 又不达，兜底是那条 autostart，再失效才回到「不自启」。

---

## §11 2026-12-03 17:5x 二次修：DNS 重定向的真实危害与改为默认不建表

> 本节**追加**在 §1–§9（首版）与 §10（`>&2` 回归修）之后，不改写上面任何结论。
> 触发 = 修好 `>&2` 后**第二次重 boot**，unit 红了且把本来好的 DNS 弄坏。

### 11.1 真机证据（父代理 17:5x 实测，只读 + 一次 `nft delete`，已还原到无表态）

| 判据 | 读数 | 说明 |
|---|---|---|
| `systemctl status droidloom-cell-net` | **failed**，journal `[FAIL] ② FAIL：3/3 探针不通` | unit 自身红了 |
| boot 期 `resolvectl status` | **没有** `Current DNS Server` 行（wlan0 还没起） | ⇒ §10.3 第 3 步的「退回候选首项」被触发 |
| 建的 nft 表 | `iifname "dlh1001" … udp/tcp 53 dnat to 223.5.5.5` | 223.5.5.5 = **本网封校外 DNS**（PITFALLS #831），未验证可达 |
| cell 的 DNS 列表（`dumpsys connectivity` 原文） | `DnsAddresses: [223.5.5.5, 202.38.64.18, 1.1.1.1, 8.8.8.8]` | **netd 本来会自己跳过不通的**（多路退避） |
| 劫持生效后 `check` | 探针 **1/3**（DNS 那条红），域名解析全断 | 表把**所有** 53 流量钉死在单个不可达 resolver ⇒ 失去退路 |
| `nft delete table ip dl_dns_redirect` 之后 | 探针立刻回 **3/3 绿** | ⇒ **该表在当前形态下只有害处** |
| 收尾 | `disable --now` + `reset-failed`，`systemctl --failed` = 0 | 设备回生产态 |

### 11.2 结论（三条，落进脚本）

1. **默认不建 DNS 重定向表**：`apply` 默认只做「有界等 cell adb + 等出网 3/3 + 确保 cell wifi 连着」，**不碰 53**。
   理由（写进脚本头注释与 unit 注释）：cell 的 netd 自带可用 resolver 列表并会自己跳过不通项；把 53 劫持到宿主
   单个 resolver 等于**删掉它的退路**，收益（同一套 DNS）远小于风险（一次错误目标就全断）。要建必须显式 `DL_DNS_REDIRECT=1`。
2. **显式开启也只接受「已验证可达」的目标**：判定 = TCP/53 连得上 **且** 拿到一次 DNS 应答
   （`nslookup -vc`；无 `nslookup` 时用 bash `/dev/tcp` 手发一条 A 查询、要求读回 ≥12 字节且 QR=1）。
   `detect_resolver` 的「等满退回候选首项（未验证）」分支**整条删除**；没有任何可信候选 ⇒ `[skip]` 不建表（rc=0）。
3. **boot 期不许把 unit 弄红**：`apply` 对「cell adb 就绪 + 出网探针」做**有界等待**（`DL_WAIT_EGRESS`，默认 180s，
   poll 5s）；窗口内变绿 ⇒ 正常 `[ ok ]`；超时 ⇒ `[skip]` + `[warn]` + 不建表（表在则删）+ 写
   `/run/droidloom-cell-net.state` + **rc=0**（unit 保持 active，判据归 `check`）。unit 仍 `oneshot + RemainAfterExit`，
   **没有** `Restart=`（避免开机循环重试刷 journal）。

`check` 的附加读数同步改口径：state 首字段 `SKIP` ⇒ 打理由；`OK` ⇒ 打「本轮 OK，默认不建表」；不再有 `UNVERIFIED` 分支。

### 11.3 `--selftest`：76 断言 / 0 失败（首版 29 → 上轮 51 → 本轮 76）

18 组（13 正例 + 5 反例/变体对照：N2 / N3 / N4 / R6 / R7），全部离线（假 adb / 假 nft / 探测替身），`SELFTEST PASS`。
新增/改写的关键断言：

| 组 | 断言 | 反面（把实现改错必红） |
|---|---|---|
| **P1/P2/P4/N4/P5** | 显式 `DL_DNS_REDIRECT=1` + 已验证 resolver ⇒ 表建立/幂等/重建，2 条规则、目标 `202.38.64.18` | 去掉 `DL_DNS_REDIRECT` 门禁或验证 ⇒ 目标/条数不符 |
| **P6（新）** | 默认模式 + 预先存在的表 ⇒ 表**原样保留**（`dnat to 202.38.64.99` 仍在）、日志明说「默认不建」 | 默认路径误删/误改表 ⇒ 红 |
| **S1** | 显式开启但无候选 ⇒ `[skip]` + 不写表 + state `SKIP` + `check` info 行带理由 | — |
| **N3（改语义）** | cell adb 始终不在（`DL_WAIT_EGRESS=2`）⇒ 有界等待后 `[skip]`、**rc=0**、不写表 | 改回 rc=1 ⇒ 红 |
| **R1/R1b** | `detect_resolver` stdout 只允许单个 IPv4；全不通过 ⇒ **rc=1 且 stdout 空**、诊断在 stderr | 去掉 `>&2` ⇒ stdout 混进 `[warn]`（实测红 2 条）；加回兜底 ⇒ rc 0 + 有值（实测红） |
| **R2/R2b** | 全不通过 ⇒ 不建表、rc=0、state `SKIP`；通过时规则文本无 `[`/`warn` | 加回未验证兜底 ⇒ 「仍建了表」红 |
| **R3** | boot 窗口（无 Current DNS Server，首项 223.5.5.5）⇒ 重试等到 link，规则目标 `202.38.64.18`、**无** `223.5.5.5`、候选表被读 2 次 | 去掉重试 ⇒ 红 |
| **R4（新）** | 显式开启 + TCP/53 通但**拿不到 DNS 应答** ⇒ 判不可信、`apply_nft_table` 未被调用（夹具没收到 `nft -f`）、日志无 `dnat to`、rc=0、state `SKIP` | 只验 TCP 不验应答 ⇒ 建表 ⇒ 红 |
| **R5（新）** | boot 形态（探针全红，`DL_WAIT_EGRESS=2`）+ 预置劫持表 ⇒ **rc=0**、`[skip]`、`[warn]`、无 `[FAIL]`、旧表被删、state `SKIP` | `return 0`→`return 1` ⇒ 实测 N3+R5 齐红 |
| **R6（新，回归变体）** | 把「未验证兜底」注入脚本副本（`if probe_tcp53 && dns_answer_ok` → `if true`）⇒ 副本确实写出 `dnat to 223.5.5.5` ⇒ 证明「建表目标 ∈ 已验证集合」这条断言能抓到兜底 | 副本不再写未验证目标 ⇒ 红（= 断言失效告警） |
| **R7（原 R4）** | 宿主裸跑 `check` ⇒ rc=1 且给两种正确用法 | — |

R6 的判据写法：可信集合为空时，规则里出现**任何** dnat 目标都算违例；副本写出 `223.5.5.5` 即为「断言能红」的证据。
实测三处变异（去 `>&2` / 加回兜底 / skip 改 rc=1）分别在 **2 / 13 / 2** 条断言上变红（`76 - 变红数` = 该副本的通过数）。

### 11.4 设备窗三条（全部只读；第一条要 `enable --now`，发前需用户点头）

```bash
# ① 换脚本 + unit（默认不再建表；apply 现在只等出网）
scripts/device-ctl put scripts/droidloom-cell-net.sh /usr/local/sbin/droidloom-cell-net.sh --mode 755
scripts/device-ctl put scripts/systemd/droidloom-cell-net.service /etc/systemd/system/droidloom-cell-net.service --mode 644 --owner root:root
ssh root@192.168.7.1 'systemctl daemon-reload && systemctl enable --now droidloom-cell-net.service && systemctl is-enabled droidloom-cell-net.service'

# ② 首跑判据：active (exited)、日志无 [FAIL]、表不在（默认模式）
ssh root@192.168.7.1 'systemctl status droidloom-cell-net.service --no-pager | head -6; journalctl -b -u droidloom-cell-net --no-pager | tail -15; nft list ruleset | grep -c dl_dns_redirect; systemctl --failed --no-pager'

# ③ 重 boot 判据（需用户点头）：unit 应 active（不是 failed），check 应 3/3 绿且表仍为 0
ssh root@192.168.7.1 'journalctl -b -u droidloom-cell-net --no-pager | grep -E "\[ ok \]|\[skip\]|\[FAIL\]"; systemctl is-active droidloom-cell-net.service; nft list ruleset | grep -c dl_dns_redirect; /usr/local/sbin/droidloom-cell-net.sh check | tail -3'
```

回退一条：`systemctl disable --now droidloom-cell-net.service && rm -f /etc/systemd/system/droidloom-cell-net.service && systemctl daemon-reload`
（`ExecStop=revert` 会删本脚本建的表；默认模式本来就没有表，空操作）。

### 11.5 残余风险

1. **这张表整件是个临时手段**：真解是上游 DhcpResponder 别硬编码 DNS（denialwm/droidloom#48）。在那之前，
   `DL_DNS_REDIRECT=1` 只在「宿主有明确的 Current DNS Server 且验证通过」的场景才有意义；默认关闭是**基于本轮实测**的选择，
   若哪天 cell 的 netd resolver 列表被改成单条不可达地址，这条默认也会失效（届时判据是 `check` ② 的 DNS 探针）。
2. `apply` 现在把「出网就绪」当门：窗口内没就绪就完全不建表、也**不做** `connect-network`（等窗口内做）。
   若 cell 在 180s 后才起来，本 unit 会保持 active 但什么都没做——需要手工 `systemctl restart` 或等下次 boot。
   这是「不刷 journal、不循环重试」的代价。
3. `dns_answer_ok` 的 `nslookup -vc` 依赖宿主有没有 `nslookup`；没有时走 bash `/dev/tcp` 手写 DNS 报文（读 20 字节、认 QR 位）。
   后者在极端 MTU/分片场景下可能误判不可达 ⇒ 结果是 `[skip]`（安全方向），不会误建表。

---

## §12 2026-12-03 18:2x 三次修：宿主 uplink 时序 + DNS 旁路必须进 unit + 日志/诊断

> 本节**追加**在 §1–§9、§10、§11 之后，不改写上面任何结论。§11 的「默认不建表」仍然成立——
> 本节改的是**谁显式启用**（unit 里那行 `Environment=`）与**等待/判据的拆分**。
> 触发 = **第三次重 boot**（18:1x–18:2x 实测，父代理只读 + 一次显式 `DL_DNS_REDIRECT=1 apply`）。

### 12.1 三个新读数（都不推翻 §11，只补缺口）

| 判据 | 读数 | 含义 |
|---|---|---|
| boot 头 ~2 min `ip -br a` | `wlan0 DOWN`（同时 `nmcli device status` 已 `wlan0:wifi:connected:ustcnet`） | **缺的是宿主出口**：`ip_forward=1`、`droidloom_u1001_nat` 有 masquerade、cell 路由都在，但宿主没地址 ⇒ 谁都没有出口 |
| 约 2 min 后 | `wlan0 UP 114.214.224.32/21` | 180 s 窗口正好卡在边界 ⇒ 那一轮走 `[skip]`（active、无红，判据正确但**什么都没做**） |
| cell `dumpsys connectivity` | `DnsAddresses: [223.5.5.5, 202.38.64.18, 1.1.1.1, 8.8.8.8]` | 首项不可达 ⇒ 裸 IP 探针绿、DNS 探针时红时绿（`ping wifi.vivo.com.cn` 先解析成 `43.171.80.199`，`ctl.restart netd` 后 `unknown host`）。**这是 droidloom DhcpResponder 的问题**，本件只能旁路 |
| 手动 `DL_DNS_REDIRECT=1 apply` | 建 `dnat → 202.38.64.18`（已验证那一个）⇒ **探针 3/3 绿**，state = `OK 2026-12-03T18:17:29+08:00 DNS_REDIRECT=202.38.64.18` | 旁路**有效**；但 unit 默认不带这个变量 ⇒ 每次开机 DNS 都靠运气 |

第四个是外观 bug：`wait_cell_egress` 每 5 s 打一行 `[ ok ] cell adb 端点就绪：10.177.0.2:5555 device（等了 20s）`
——真实含义是「本轮 egress 还没绿」，日志骗人（`[ ok ]` 每轮重复）。

### 12.2 四件落地

1. **unit 显式启用旁路**：`Environment=DL_DNS_REDIRECT=1`（**显式启用，不是默认**；脚本内
   「只接受已验证 resolver（TCP/53 + 一次 DNS 应答）、无候选则 skip」的闸继续生效）。不启用 = 每次开机 DNS 靠运气。
2. **拆等待与判据，解循环依赖**（`apply` 的新骨架）：
   - 前置**只 gate 两条裸 IP 探针**：`ping 202.38.64.18`（ICMP）+ `toybox nc 202.38.64.18 53`（TCP/53），**都不依赖 DNS**；
     绿了就进下一步（建 dnat 若启用）。实现 = 新 `egress_ip_probe_count`（返回通过条数 0..2），`wait_cell_egress` 只认 `2/2`。
   - **之后**才跑三连 `check`（含 `wifi.vivo.com.cn:80` 这条 DNS 探针）当**最终判据**；它的红**不算 apply 失败**
     （`rc=0` + state 追加一行 `CHECK…CHECK=red rc=1`，首行 `OK/SKIP` 保持不变）。
   - 理由一句话：拿 DNS 探针当 gate 就是 `DNS 不绿 ⇒ 不建旁路 ⇒ DNS 永远不绿`。
3. **开机时序**：
   - unit 加 `Wants=network-online.target` + `After=network-online.target droidloomd.service`
     （本机 `network-online.target` 等的是 NM，正好遮掉「NM connected 但 `wlan0` 还没 UP」这段）；
   - `DL_WAIT_EGRESS` 默认 **180 → 300 s**（`TimeoutStartSec` 300 → 480 留余量）；
   - 超时 skip 时在 journal **和** state 理由里给**可执行**一行：`systemctl restart droidloom-cell-net`。
4. **日志/诊断**：
   - 等待期只在**状态变化**时打：首次就绪一行 `[ ok ] cell adb 就绪（等了 Ns）`；每轮只打一行
     `[ .. ] 等出网 Ns/300s：裸 IP 探针 x/2`（cell adb 未就绪时打 `…：cell adb 端点 <serial> 未就绪`）；
   - `check` 的 ② 前加**宿主 uplink 诊断**（`ip -br a show wlan0` 首行，只读不作闸）：
     `DOWN` ⇒ `[info] 宿主 uplink 未起（wlan0 DOWN）⇒ 这是 cell 出网红的常见原因（NM 已 connected 但地址还没上，通常再等约 2 分钟）`；
   - `check` 的附加读数会回读 state 的 `CHECK` 行（`apply 收尾判据：CHECK=red rc=1` + `补跑一条：systemctl restart droidloom-cell-net`）。

### 12.3 `--selftest`：92 断言 / 0 失败（29 → 51 → 76 → 92）

新增 **R7 / R7b** 两组（原「宿主裸跑」那组顺延为 **R8**，断言内容未改）：

| 组 | 夹具 | 断言 | 变异必红 |
|---|---|---|---|
| **R7（新）** | `FAKE_ADB_SCENARIO=dnsred` = 裸 IP 两条绿 + `toybox nc wifi.vivo.com.cn 80` 红；`DL_DNS_REDIRECT=1`、`DL_WAIT_EGRESS=2` | ① rc=0；② 日志 `裸 IP 探针 2/2 绿`（前置只 gate 裸 IP）；③ **表被建**且 `dnat to 202.38.64.18`（目标 ∈ 本轮已验证集合），规则里无 `223.5.5.5`；④ 收尾 check 把 DNS 红报成 `② FAIL：1/3`，日志 `不算 apply 失败`；⑤ state 首行 `OK` + 追加行 `^CHECK.*CHECK=red`；⑥ 再跑 `check` 能回读 `apply 收尾判据：CHECK=red` | 把三连当 gate ⇒ ③ 红（表不建） |
| **R7b（新，变异）** | 同上夹具，脚本副本用 `sed` 把等待闸改回 `[ "$pass" = 2 ] && probe_cell "toybox nc … wifi.vivo.com.cn 80 …"` | 副本 rc=0、走 `[skip]`、**不建表**、state 首行 `SKIP` | 副本若也能建表 ⇒ 红（= R7 断言失效告警） |

R7b 就是「把『用三连当 gate』改回去必须红」的机械证据：同一夹具下副本走 skip 分支，R7 的「表被建」断言在副本上必红。
全套命令：`bash scripts/droidloom-cell-net.sh --selftest`（离线；假 adb / 假 nft / 探测与 `ip` 替身，不碰设备）。

### 12.4 回执里的新 unit 关键三行

```
Wants=network-online.target droidloomd.service
After=network-online.target droidloomd.service
Environment=DL_DNS_REDIRECT=1        # 另有一行 Environment=DL_WAIT_EGRESS=300
```

### 12.5 设备窗三条（全部只读；第①条要 `put` + `enable --now`，发前需用户点头）

```bash
# ① 换脚本 + unit（同 §11.4 第①条的命令；unit 多了 network-online 前置与 DL_DNS_REDIRECT=1）
scripts/device-ctl put scripts/droidloom-cell-net.sh /usr/local/sbin/droidloom-cell-net.sh --mode 755
scripts/device-ctl put scripts/systemd/droidloom-cell-net.service /etc/systemd/system/droidloom-cell-net.service --mode 644 --owner root:root
ssh root@192.168.7.1 'systemctl daemon-reload && systemctl restart droidloom-cell-net.service && systemctl status droidloom-cell-net.service --no-pager | head -8'

# ② 首跑判据：active (exited)、日志有 `裸 IP 探针 2/2 绿`、表在且 dnat 目标是 202.38.64.18、state 首行 OK（尾行 CHECK 可能是 red）
ssh root@192.168.7.1 'journalctl -u droidloom-cell-net -n 40 --no-pager | grep -E "\[ ok \]|\[ \.\. \]|\[skip\]|\[FAIL\]"; cat /run/droidloom-cell-net.state; nft list table ip dl_dns_redirect 2>&1 | grep dnat'

# ③ 重 boot 判据（需用户点头，会中断桌面 1–2 min）：wlan0 起来之后 unit 应已 OK，check 应 3/3
ssh root@192.168.7.1 'ip -br a show wlan0; systemctl is-active droidloom-cell-net.service; journalctl -b -u droidloom-cell-net --no-pager | tail -20; /usr/local/sbin/droidloom-cell-net.sh check | tail -6'
```

回退一条：`systemctl disable --now droidloom-cell-net.service && rm -f /etc/systemd/system/droidloom-cell-net.service && systemctl daemon-reload`
（`ExecStop=revert` 会删本脚本建的表；要单独删残留：`nft delete table ip dl_dns_redirect`）。

### 12.6 残余风险（本节新增）

1. **旁路进了 unit 之后，目标质量取决于宿主 resolver 探针**：`202.38.64.18` 是 USTC 校内 resolver，出校/换网（如漫游到别的 SSID）
   时可能不可达 ⇒ 那时 `detect_resolver` 会 `[skip]`（安全方向），cell 回到「netd 自己退避」的原始状态，DNS 仍可能时红。
   真解仍是上游 DhcpResponder 别硬编码 DNS（denialwm/droidloom#48）。
2. **`network-online.target` 只是遮窗口，不是保证**：本机 NM 把 link 标 `connected` 早于拿到地址，`network-online.target`
   在 NetworkManager-wait-online 的判据下可能仍先于 `wlan0 UP` 完成。所以 `DL_WAIT_EGRESS=300` 与「超时 skip + 一行补救」仍是主保险
   （skip 不会把 unit 弄红，代价是那一轮什么都不做，需手工 `systemctl restart droidloom-cell-net`）。
3. **`check` 里的 DNS 探针红 = 已知的 droidloom DhcpResponder 缺口的可见化**，不是本脚本的失败；但 `check` 的 rc 仍是 1，
   任何把 `check` 当门禁的地方（现有脚本没有）要按这条口径读。
