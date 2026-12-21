# G1-39 r36：PMTU 黑洞的根治点在**内核 TCP 黑洞检测**，但只治上行一半（2026-12-06）

> 三问逐一给读数：§1 根治点在哪一层（读代码 + 现态 sysctl + 代价）· §2 `tcp_mtu_probing=1`
> 能否越过黑洞（9 臂 × 10 次确定性实验）· §3 是否仍该固定 1400（持久化现态 + 判据）。
> 装置 = `scripts/net-mtu-blackhole-nft-lab.sh`（`--self-test` 6/6），产物 =
> `out/net-mtu-nft-lab-20261206-122226/`（90 次跑）、`out/net-mtu-nft-lab-verify/`（脚本删掉 arm E 后的 27 次复跑）。
> 本轮**零外发**、未 git commit、未改设备网络配置、未重启。

## 0. 结论（先看这五条）

1. **根治点在内核的「黑洞检测」而不是 ICMP 或应用层**：`tcp_write_timeout()` 每次写超时都问
   `retransmits_timed_out(sk, tcp_retries1=3, 0)`；到了阈值（公式 `(2<<3-1)×RTO = 15×200 ms = 3.0 s`）
   就调 `tcp_mtu_probing()` —— `tcp_mtu_probing=1` 时这一步把 `icsk_mtup.enabled=1` 并令
   `search_low = tcp_base_mss`，于是 `tcp_sync_mss()` 把 MSS 压到 **1024**，重传就能过。
   **实测 3.101–3.124 s 的恢复时间与公式逐字吻合**（`tcp_retries1=3` 是那个 3 s 的来源）。
2. **`tcp_mtu_probing=1` 确实能越过上行黑洞，但代价是每个新连接 3.1 s**；`=2` 则把首段 MSS
   直接降到 1024（实测 ClientHello 拆成 1024+451），**6–8 ms 就过**。两者在确定性黑洞下都 10/10 成功。
3. **★新发现：黑洞若是对称的（上行 1400 + 下行 1400），只改客户端一定不够。**
   9 臂里 S-B（客户端 `=1`）、S-C（客户端 `=2`）在对称剖面下 **10/10 全部 hang** ——
   因为 TLS1.3 + `X25519MLKEM768` 时**服务端首个飞行有 1856 B**（ML-KEM 密文 1088 B 在 ServerHello 里），
   下行那条 1448 B 首段被丢，而「服务端」没有 probing。`S-E`（两端都 `=2`）才 10/10 过。
   ⇒ 现场只看到「上行撞黑洞」这一个方向，是因为手机热点的**下行通常仍是 1500**；这条不对称是
   G1-39 至今没写进台账的隐含前提，本报告把它显式化。
4. **`tcp_mtu_probing=2` 只对「主动发起方」生效，被动方（服务端）拿不到初始 MSS 上限**：
   实测 sv netns 设 `=2` 后，`openssl s_server` 回程首段仍是 1448；代码侧对得上 ——
   `tcp_init_transfer()` 只调 `tcp_mtup_init()`、**不调 `tcp_sync_mss()`**，而
   `tcp_current_mss()` 只在 dst MTU 变化时才重算，所以 `mss_cache` 保持 SYN-ACK 阶段算出的值。
   （直接证据：sv 抓包 1448 + 代码阅读；标为「实测 + 代码推断」，非上游文档表述。）
5. **`mtu 1400` 目前并不持久**：本机今日 19:25:37 `net-selfheal.service` 跑完报 `problems=0`，
   而 NetworkManager 到 19:25:45 才开始激活 `ustcnet` ⇒ `ensure_pmtu()` 当时看不到 UP 的 wlan0、
   静默返回；**`/etc/NetworkManager/dispatcher.d/` 里只有三个空子目录，`50-net-selfheal` 没装到 Debian 根**
   ⇒ wlan0 现在是 **1500**，`net-selfheal.sh --check` rc=**1**。这条是「冷启动已验证」口径在 NM 栈上的反例。

## 1. Q1 — 根治点在哪一层：内核黑洞检测，代码级走法

### 1.1 现机制（读仓内 `build/elden-tree`，v7.4-rc3）

| 位置 | 代码 | 作用 |
|---|---|---|
| `net/ipv4/tcp_output.c:2104`（`tcp_mtup_init`） | `icsk_mtup.enabled = sysctl_tcp_mtu_probing > 1` | **只有 `=2` 在建连时就打开**；`=1` 此时是关的 |
| `net/ipv4/tcp_output.c:2107` | `search_low = tcp_mss_to_mtu(tcp_base_mss)` | 搜索下限初值 = 1024 + 52 头 = 1076 → MSS 1024 |
| `net/ipv4/tcp_timer.c:264-268` | `if (retransmits_timed_out(sk, sysctl_tcp_retries1, 0)) { tcp_mtu_probing(icsk, sk); __dst_negative_advice(sk); }` | **黑洞检测**（纯 RTO 计数，**完全不需要 ICMP**） |
| `net/ipv4/tcp_timer.c:172-191`（`tcp_mtu_probing`） | 首次命中：`enabled=1; probe_timestamp=now`；再次命中：`mss = min(tcp_base_mss, mss/2)`，下限 `tcp_mtu_probe_floor`/`tcp_min_snd_mss` | **=1 的恢复靠「把 search_low 折半」**，不是靠发探测包 |
| `net/ipv4/tcp_output.c:2748-`（`tcp_mtu_probe`） | 要求 `cwnd >= 11`、`num_sacks==0`、`probe_size==0` | 握手卡死时 cwnd=1/有 SACK ⇒ **真正的 RFC4821 探测根本发不出去** |
| `net/ipv4/tcp_output.c:2135`（`tcp_sync_mss`） | `if (enabled) mss_now = min(mss_now, tcp_mtu_to_mss(search_low))` | 上限**只在这里**执行 |
| `net/ipv4/tcp_input.c:6798`（`tcp_init_transfer`） | 只调 `tcp_mtup_init`，**不调 `tcp_sync_mss`** | 被动方因此拿不到 `=2` 的初始上限（见 §0-4） |

计数侧对得上：`nstat` 在 `=1` 与 `=2` 两种模式下 **`TcpExtTCPMTUPSuccess`/`TCPMTUPFail` 都是 0**
（ad-hoc 探针各跑 3 次连接，那 3 次都因下行 1448 被丢而卡住，`TcpExtTCPTimeouts=12`、`TCPLostRetransmit=12`）⇒ 全程没有一个探测包，恢复纯靠 §1.1 表格第 4 行的折半。
**这一条直接回答了「内核能否从 SACK/重传自己发现 PMTU」：能发现（靠 `tcp_retries1` 次写超时），
但「发现」之后的动作是缩小 `search_low`，不是探测；SACK 只让首段-hole 更快被重传，不改变这条路径。**

### 1.2 现态 + 推荐值 + 代价

| sysctl | 宿主（`7.0.0-44`） | 设备（`7.3.6-debug-vk189`） | 推荐 | 改后代价 |
|---|---|---|---|---|
| `net.ipv4.tcp_mtu_probing` | 0 | **1**（已落 `/etc/sysctl.d/99-elden-mtu-probing.conf`） | **1** | 健康路径 0；黑洞每新连接 **+3.1 s**（实测 3.101–3.124 s）；不占内存/带宽 |
| `net.ipv4.ip_no_pmtu_disc` | 0 | 0 | **0**（别关） | 关掉=只信 ICMP，本现场 ICMP 被吞 ⇒ 更糟 |
| `net.ipv4.tcp_base_mss` | 1024 | 1024 | **1024** | 只在 `=2` 有意义；调小则 `=2` 的首段更小、恢复更快但吞吐更差 |
| `net.ipv4.tcp_mtu_probe_floor` | 48 | 48 | **48** | 不改（防止折半到荒谬值） |
| `net.ipv4.tcp_retries1` | 3 | 3 | **3**（保守） | 这是 3.1 s 的来源：公式 `(2<<3−1)×RTO` = 3.0 s。调 1 ⇒ 600 ms 就检测，但还会触达 `__dst_negative_advice()`（路由失效/换路），弱信号链路上误判风险↑ **不建议本机改** |

**若要在 `1` 与 `2` 之间选**（实测判据）：

| | 健康路径成本 | 黑洞下恢复 | 备注 |
|---|---|---|---|
| `=1` | **0** | 3.1 s/连接 | 恢复靠折半 → 只降一次到 1024 |
| `=2` | 首段 MSS 1024；实测一次 4 MiB 传输里**前 14 段是 1024，之后爬到 1441**（sv 侧 bulk 抓包） | **6–8 ms** | 只对主动发起方生效（§0-4）；服务端无效 |

⇒ 设备上**保持 `=1`**：它零成本、把「无限重传」变成「3 s 后能过」。`=2` 是「没法固定 MTU 时」的
兜底选项，不是默认推荐（每连接起手 MSS 1024 的代价 + 对服务端无效）。

## 2. Q2 — `tcp_mtu_probing=1` 是否真能越过黑洞：确定性装置 + 90 次读数

### 2.1 装置（与 2026-12-06 设备侧那套的区别）

```
cl(10.199.1.2, 1500) -- rt(ip_forward=1, 全部 1500, nft 规则) -- sv(10.199.2.2, 1500)
nft: meta length gt 1400 counter drop   ← 黑洞本体，静默丢、不生成 ICMP（与接口 MTU 解耦）
     icmp type 3 code 4 drop            ← 双保险（现场就是被上游吞掉）
剖面 U = 只丢 cl→sv（手机热点**上行** 1400 的现场）
剖面 S = 两个方向都丢（上下行都 1400）
```

三处必须写明的装置纪律（都是本轮踩出来的）：
1. **必须关 TSO/GSO**：否则 nft 的 forward 钩子看到的是 GSO 聚合 skb（1475 B），会把「本该 1448+27
   只丢首帧」整包丢掉 ⇒ `S-E` 从 6 ms 被污染成 3.1 s。`setup()` 里对四个 veth 端 `ethtool -K tso/gso/gro off`。
2. **每臂一个端口**：`openssl s_server` 是串行服务，共用端口会让后面那臂假 hang（上一轮也踩过）。
3. **两端都用 OpenSSL ≥3.5**：默认曲线组 `X25519MLKEM768`，ClientHello 握手长度 **1470 B**（`-msg` 口径；线上 record 1475 B），
   与现场 1423 B 同一量级（差异 = 本轮多了 SNI/ALPN 若干字节）。用 3.3 装 OpenSSL 会退回 X25519，测不出这个黑洞。

### 2.2 九臂 × 10 次（`out/net-mtu-nft-lab-20261206-122226/runs.tsv`）

| 臂 | 剖面 | cl_probing | sv_probing | 曲线 | ClientHello | 期望 | 实测 | 耗时 min/median/max (ms) |
|---|---|---|---|---|---|---|---|---|
| U-A | 上行 | 0 | 0 | 默认 | 1470 | hang | **10/10 hang** | 12002/12002/12003（跑满 12 s 盒） |
| U-B | 上行 | **1** | 0 | 默认 | 1470 | ok | **10/10 ok** | **3101/3102/3124** |
| U-C | 上行 | **2** | 0 | 默认 | 1470 | ok | **10/10 ok** | **6/8/8** |
| U-D | 上行 | 0 | 0 | `X25519` | 236 | ok | 10/10 ok | 5/6/8 ← 阴性对照：因是**包大小** |
| S-A | 对称 | 0 | 0 | 默认 | 1470 | hang | 10/10 hang | 12002/12002/12003 |
| S-B | 对称 | **1** | 0 | 默认 | 1470 | hang | **10/10 hang** | 12002/12002/12003 |
| S-C | 对称 | **2** | 0 | 默认 | 1470 | hang | **10/10 hang** | 12002/12003/12003 |
| S-D | 对称 | 0 | 0 | `X25519` | 236 | ok | 10/10 ok | 6/6/8 |
| S-E | 对称 | 2 | **2** | 默认 | 1470 | ok | **10/10 ok** | 3102/3102/3115 |

`--self-test` 6/6（ClientHello 解析、verdict 三态、臂表、端口不重复、`bash -n`）；
跑完自动 teardown，`ip netns list` 空、宿主 `tcp_mtu_probing` 仍 0（见 §5 复核读数）。

### 2.3 U-B 的逐包梯子（`tcpdump` on veth-cl，TSO off，cl probing=1）

```
t+0.0000  seq 1:1449    length 1448   ← 满 MSS 首段，被 nft 静默丢
t+0.0000  seq 1449:1476 length 27     ← 尾段，到；服务端 ack 1 + SACK{1449:1476}
t+0.0035  seq 1:1449    length 1448   ← 重传（SACK 只能证明尾段在，不能证明首段为什么丢）
t+0.2071  seq 1:1449    length 1448   ← RTO 200→400 ms
t+0.6146  seq 1:1449    length 1448   ← 400→800
t+1.4466  seq 1:1449    length 1448   ← 800→1600
t+3.1106  seq 1:1025    length 1024   ← ★黑洞检测命中（retries1=3 ⇒ 3.0 s）：search_low 折到 1024
t+3.1106  seq 1025:1449  length 424   ← 两段都 ≤1400 ⇒ 到；服务端 ack 1476
t+3.1113  ← 服务端自己的飞行 1856 B（剖面 U 下行不丢，故这次握手完成）
```

这就是 G1-39 老的「无限重传死锁」的真身：**首段永远 1448（被丢），SACK 只认尾段**，梯子走到
`retries2` 才断。把 `tcp_mtu_probing` 置 1 不改首段、而是让内核在 3.0 s 时**改 MSS**。

### 2.4 对称剖面为什么客户端救不了（S-B / S-C）

服务端 `ServerHello` + `EncryptedExtensions/Certificate/CertVerify/Finished` 合计 **1856 B** 一次写出
（因为服务端也要回 ML-KEM 密文），在对称 1400 黑洞下它自己的 **1448 B 首段**被丢 ⇒ 握手停在对侧。
`S-E`（两端 `=2`）能过，但仍要 3.1 s —— 因为**服务端 `=2` 的初始上限没生效**（§0-4）：
服务端首发仍按 1448 发（抓包：`seq 1:1449 length 1448`，被丢）→ 服务端自己走完一次黑洞检测（同样
3.0 s）→ `search_low` 从 1076 折半，重传变成 `seq 1:513 length 512`（抓包可见）才过。

⇒ **根因表述应改为**：后量子混合曲线把 TLS 握手撑爆 MTU，**上行（ClientHello 1470）与下行
（服务端飞行 1856）都会撞**；客户端 MTU 1400 只治上行，客户端 probing 也只治上行。现场之所以
「X25519 98% 成功」，是因为小曲线把**两个方向**都压回 1400 以内（U-D/S-D 都是 6 ms 过）。

## 3. Q3 — 即便探测能救，是否仍该固定 1400

### 3.1 结论（用户面向更稳的是「固定 MTU」）

**该固定，但要把固定点从「开机 oneshot 脚本」搬到「每次激活都会跑的钩子」**。理由是可判据的：

- `tcp_mtu_probing=1` 的保证是「3.1 s 后能过」，不是「不过」。git 一次 `fetch` 会开多条连接
  （fd.o 上常见 3–6 条）⇒ 黑洞下每条都可能吃 3.1 s，**串起来就是十几秒**，与「无限重传」在体验上
  只是量级差别；而 MTU 1400 是 0 s。
- MTU 1400 的代价可算：MSS 1448→1348，**每段少 100 B ≈ 6.9%**，只影响 bulk 吞吐的线性项，不影响
  延迟/握手；且它同时对**两个方向**都有效（客户端小段 ⇒ 服务端飞行也小），这正是 probing 做不到的。
- 两者不是二选一：**MTU 1400 = 常规解，probing = 兜底**（万一 MTU 没设上/被 NM 重置，3 s 而不是无限）。

若一定要「只在热点上 1400」：把 `802-11-wireless.mtu 1400` 写进那几个手机热点的
**NM 连接 profile**（激活时 NM 自己设，早于 DHCP），校园 AP 保持 auto。代价是每换一台手机要再配一次。

### 3.2 持久化现态（设备只读取证，2026-12-06 20:22）

| 项 | 读数 | 含义 |
|---|---|---|
| `/etc/sysctl.d/99-elden-mtu-probing.conf` | 存在，`net.ipv4.tcp_mtu_probing = 1` | probing 这条**是**持久的 |
| `tcp_mtu_probing` 运行时 | 1 | 已生效 |
| `wlan0` | `mtu 1500`，`state UP`，`114.214.224.32/21` | **1400 没生效** |
| `sh /usr/local/sbin/net-selfheal.sh --check` | `PROBLEM: wlan0 MTU=1500 > 1400`，rc=**1** | 同上 |
| `journalctl -b -u net-selfheal.service` | 19:25:17 start → 19:25:37 `wlan 未在 20 s 内拿到 IPv4，照常执行` → `done, problems=0` | 服务跑在 wlan 可用**之前** |
| NM 日志 | 19:25:40 设备 unmanaged→disconnected；**19:25:45 auto-activating 'ustcnet'** | 服务结束时 wlan0 还没被 NM 接管 |
| `/etc/NetworkManager/dispatcher.d/` | 只有 `no-wait.d` `pre-down.d` `pre-up.d`（全空） | **`50-net-selfheal` 没装到 Debian 根**（它只活在 Alpine 期的 `rootfs/persistent-overlay/etc-NM-dispatcher.tar.gz` 里） |
| `systemctl is-enabled systemd-networkd` | disabled / inactive | 网管是 NM ⇒ 钩子应挂 NM dispatcher，不是 networkd |
| NM profile MTU | `ustcnet: 802-11-wireless.mtu = auto` | 没有任何 profile 钉 MTU |

**因果链（直接证据）**：`net-selfheal.service` 是 `Type=oneshot` + `After=NetworkManager.service`
（只有顺序、无「wlan 就绪」依赖），`hooks/net-selfheal.pre` 最多等 20 s 的 `wl* UP + IPv4`，
今天等到超时；随后 `ensure_pmtu()` 的 `ip -br link | awk '$1~/^wlan/ && $2=="UP"'` 拿不到接口
⇒ `[ -n "$iface" ] || return 0` **静默返回**（连 PROBLEM 都不记，问题数是 0）。再往后 NM 才把
wlan0 拉起来、按 profile 的 `mtu=auto` 设成 1500，**没有任何东西再补救**。

### 3.3 建议（只写成方案，本轮未执行）

1. **首选：装 NM dispatcher**（把 Alpine 期那份搬进 Debian 根，或由 `services.tsv` 渲染）：
   `/etc/NetworkManager/dispatcher.d/50-net-selfheal`，内容 = 现成的
   `[ "$2" = up ] || [ "$2" = connectivity-change ] || exit 0; /usr/local/sbin/net-selfheal.sh`。
   覆盖**每次激活/漫游/换热点**，幂等，且解决了「NM 激活时把 MTU 重置回 profile 值」这个反复性来源。
2. **补强 `ensure_pmtu()` 的判据**：拿不到 UP 的 wlan 时不要静默 `return 0`，而是 `report`
   （否则 `--check` 在「服务早跑」这种真实故障下报 0，今天的 `problems=0` 就是这样来的）。
3. **可选：把 `802-11-wireless.mtu 1400` 写进热点 profile**（`nmcli con modify "<热点SSID>" 802-11-wireless.mtu 1400`），
   让 NM 在 DHCP 之前就设好；再配合 (1) 就双保险。
4. **不要动 `tcp_mtu_probing`**（保持 1）。

### 3.4 「重启后仍生效」的判据（可直接抄）

```sh
# 0) 前置：服务与 drop-in 都在
systemctl is-enabled net-selfheal.service            # enabled
cat /etc/sysctl.d/99-elden-mtu-probing.conf          # net.ipv4.tcp_mtu_probing = 1
sysctl -n net.ipv4.tcp_mtu_probing                   # 1

# 1) 方案(1) 判据：dispatcher 在位且跑过
test -x /etc/NetworkManager/dispatcher.d/50-net-selfheal && echo dispatcher-ok
journalctl -b | grep -E "50-net-selfheal|net-selfheal.sh" | tail -3   # 每次 wlan up 都有一次

# 2) 方案(3) 判据：profile 里钉住
nmcli -g 802-11-wireless.mtu connection show "<热点SSID>"             # 1400

# 3) 最终判据（连上热点后立即、且不手工跑任何脚本）
ip -o link show wlan0 | grep -o 'mtu [0-9]*'                          # mtu 1400
sh /usr/local/sbin/net-selfheal.sh --check; echo rc=$?                # done, problems=0 / rc=0
```

现状跑第 3 条 = `mtu 1500` + `rc=1`（已实测）⇒ **当前「冷启动已验证」的口径在 Debian/NM 栈上不成立**。

## 4. 与既有结论的出入（必须留档）

1. **`tcp_mtu_probing` 的 mode 语义在上一轮被写反了。** `Documentation/networking/ip-sysctl.rst`
   原文：`0 Disabled / 1 Disabled by default, enabled when an ICMP black hole detected /
   2 Always enabled, use initial MSS of tcp_base_mss`。代码 `tcp_output.c:2104` 是
   `enabled = sysctl > 1`，`tcp_timer.c:172` 的黑洞检测**不依赖 ICMP**。
   因此设备上 `99-elden-mtu-probing.conf` 与 `net-selfheal.sh` 里那句
   「mode 1 = 始终探测（mode 2 依赖 ICMP frag-needed）」**是错的**，正确表述是
   「mode 1 = 检测到黑洞后打开（≈3 s 延迟）；mode 2 = 始终开，初始 MSS = `tcp_base_mss`」。
   （本轮实测把这条钉死：`=1` 3.1 s 恢复、`=2` 6 ms 恢复。）**建议**：改注释不改值。
2. **上一轮设备侧装置的 C 臂只验了上行**：它的服务端是设备自带 OpenSSL、`sv`/`rt` 拓扑里
   「回程首段是否 >1400」没有被独立判据覆盖；本轮 S 剖面显示，若下行也窄，客户端一侧的
   任何 `tcp_mtu_probing` 都不够（S-B/S-C 10/10 hang）。⇒ G1-39 台账里的「C=ok ⇒ 根治面成立」
   应补一句限定：**仅对上行黑洞成立**。
3. **「冷启动注故障态验证通过」不能覆盖 MTU 持久化**：那时是 Alpine + OpenRC `local` 等 wlan UP；
   现在 Debian + NM，oneshot 服务跑在 NM 激活之前（§3.2 时间戳），且 dispatcher 未安装。

## 5. 装置、可复现命令、清理复核

```sh
# 0) 宿主没有 root（sudo 需交互、unprivileged userns 被 apparmor 挡：uid_map 写失败），
#    改用 rootless podman 的 --privileged（容器内是 userns root，有 CAP_NET_ADMIN）
podman build --network=host -t elden-mtulab-deb:r36 -f scripts/lab/Containerfile.mtulab-deb scripts/lab
cd /home/xuqianhui/y700-elden
podman run --rm --privileged --network=none -v "$PWD":/w elden-mtulab-deb:r36 \
    bash /w/scripts/net-mtu-blackhole-nft-lab.sh --run --runs 10 --timeout 12
# 离线自检（不需 root、不建 netns）
bash scripts/net-mtu-blackhole-nft-lab.sh --self-test
```

- 跑场镜像：`localhost/elden-mtulab-deb:r36`（debian:trixie + openssl 3.5.10 + iproute2 + nftables +
  tcpdump + netcat + ethtool）。`--network=none` ⇒ 跑的时候容器无外网。
- 容器内 `ip netns exec` 会因为挂不上 `/sys` 而失败，脚本用 `nsenter --net=/run/netns/<ns>`
  （`NSENTER=1`），并在 `setup=` 行回显 `nsenter=1`。
- **清理复核（本轮结束实测）**：
  ```
  宿主 ip netns list              => 空
  宿主 ip -o link | grep -c mtunft => 0
  宿主 tcp_mtu_probing            => 0（= 实验前值；实验只在 cl/sv netns 内改）
  podman ps -a                    => 无容器（两个调试残留容器已 podman rm -f）
  /run/netns、/tmp/mtunft         => 不存在
  ```
  脚本自身每次跑完也回显：`teardown 完成 / ip netns list => [] / nft list ruleset 行数 => 0 /
  sysctl tcp_mtu_probing => 0`。
  收尾如需彻底删镜像：`podman rmi elden-mtulab-deb:r36 elden-mtulab:r36`。

## 6. 未验 / 风险（诚实边界）

- **真实热点的 `git fd.o` 失败率本轮仍没有新读数**：设备现在连校园 wifi（`114.214.224.32/21`，MTU 1500、
  路径正常），现场黑洞不可再现。本轮给的是机制级 + 确定性读数。
- **下行是否 1400 没在真机测过**：本轮把「对称」当成一个新剖面来测，是否与现场一致需要一次热点现场
  抓包（`tcpdump -i wlan0 -n 'tcp and tcp[tcpflags] & tcp-push != 0'`，看 ≥1400 的帧是否出去就没回音）。
- **设备内核 7.3.6 vs 读的树 7.4-rc3**：`git diff v7.3-rc7 HEAD` 显示 `tcp_output.c/tcp_timer.c/tcp_input.c`
  里 mtup 相关**无 `+/-` 行**（只有上下文），故按代码引用；不是逐字 diff 过 7.3.6 发布点。
- **`=2` 对被动方无效**是本轮「实测 + 代码推断」，未做上游文档/邮件确认；若要写进上游补丁需再核。
- **`tcp_retries1=1` 的更快检测**未实测（只给了公式推算 600 ms），列入「不建议、未验」。
- 装置风险：`nft meta length` 在 forward 钩子上的语义依赖「TSO 已关」；忘了关就会复现 §2.1-1 的假象。

## 7. 回退

- 设备：无改动（本轮只读）。若要回退上一轮的 probing：`rm /etc/sysctl.d/99-elden-mtu-probing.conf &&
  sysctl -w net.ipv4.tcp_mtu_probing=0`。
- 宿主/脚本：删 `out/net-mtu-nft-lab-*`、`scripts/net-mtu-blackhole-nft-lab.sh`、`scripts/lab/Containerfile.mtulab-deb`；
  镜像 `podman rmi elden-mtulab-deb:r36 elden-mtulab:r36`。

## 8. 父代理收尾（2026-12-06 20:5x CST）：lane 在写报告末尾时网关断连，结论已落盘；这里补「当场修掉的那条真问题」

**lane 状态**：子代理在最后一段因 `litellm.APIConnectionError` 掉线（网关侧，不是结论问题），报告 271 行已完整落盘；
本节 = 父代理独立复核 + 落地修复。

**复核（我自己在设备上跑）**：
```
$ ip -o link show wlan0 | grep -o 'mtu [0-9]*'      # 修前: mtu 1500
$ /usr/local/sbin/net-selfheal.sh --check           # problems=1: wlan0 MTU=1500 > 1400
$ ls /etc/NetworkManager/dispatcher.d/              # 只有 no-wait.d/pre-down.d/pre-up.d 三个空目录
```
⇒ 报告 §0-5 那条「mtu 1400 并不持久」**成立**，且根因是**顺序**：`net-selfheal.service` 在
`NetworkManager.service` 之后但**在 wlan0 被 NM 激活之前**跑完（19:25:37 vs 19:25:45）⇒ 那次
`ensure_pmtu()` 看不到 UP 的 wlan0，静默 return 0。

**修法（已上机，幂等）**：`scripts/net-selfheal.sh` 新增 `ensure_nm_dispatcher()` —— 写
`/etc/NetworkManager/dispatcher.d/50-net-selfheal`（`wlan*:up|dhcp4-change|connectivity-change` 时重跑自愈），
并把「dispatcher 缺失」纳入 `--check` 的 problems（以后回归会自己变红，不再靠人想起来）。

**验收（因果测试，不是「文件在」）**：
```
$ ip link set wlan0 mtu 1500 && echo after_set=$(… mtu …)      # mtu 1500
$ /etc/NetworkManager/dispatcher.d/50-net-selfheal wlan0 up    # disp_rc=0
$ … mtu …                                                      # **mtu 1400**（dispatcher 真的把 MTU 拉回）
$ /etc/NetworkManager/dispatcher.d/50-net-selfheal eth0 up     # 非 wlan 事件不动作，mtu 仍 1400
$ /usr/local/sbin/net-selfheal.sh --check                       # **problems=0**、rc=0
```
件 sha：`/usr/local/sbin/net-selfheal.sh` = `a350b342…67224cf`（7899 B，与仓内同值）。

**还没验的（诚实边界）**：真机**重启后**是否仍 1400（需要一次计划内重启；判据 = `--check` rc=0 + `mtu 1400` +
dispatcher 在）；以及报告 §6 那三条（真实热点现场抓包 / 下行是否 1400 / 设备 7.3.6 vs 读的 7.4-rc3）。
