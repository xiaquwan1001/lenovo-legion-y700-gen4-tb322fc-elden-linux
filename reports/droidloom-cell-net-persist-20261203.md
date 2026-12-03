# droidloom cell 出网持久化件（T102-1）——2026-12-03

- **性质**：主机侧出件（脚本 + system unit + 本报告），设备只读现查（`ssh root@192.168.7.1`：`ip route`/`ping`/`nft -c`/`nft list`/`dumpsys`/`cmd wifi list-networks`/`systemctl is-enabled`）+ 离线自检。**零重启、零装机、零 `/etc` 改动、cell 侧零写入。**
- **⚠ 一次越界（已还原，记在这里）**：收尾做「真机 + 假 nft」端到端演练时，`DL_NFT` 误指到 ssh 包装器而非夹具 ⇒ `nft -f -` 真的发到了设备，建出 `table ip dl_dns_redirect`（2 条规则，约存在数分钟）。立即用本脚本 `revert` 删除，复核 `nft list ruleset | grep -c dl_dns_redirect` = **0**，设备回到演练前状态。副作用之外有个收获：`revert` 因此拿到了**真机**证据（见 §5.1）。本轮之后的写法 = 假 nft 状态文件，不再经过 ssh。
- **产物**：`scripts/droidloom-cell-net.sh`（apply/check/revert/--selftest）、`scripts/systemd/droidloom-cell-net.service`、本文件。
- **上游依据**：`reports/droidloom-cell-network-20261126.md` §4/§8/§9（根因与三步修法不复述、不重推）。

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
- 上游/历史：`reports/droidloom-cell-network-20261126.md` §4/§8/§9；denialwm/droidloom#48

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
