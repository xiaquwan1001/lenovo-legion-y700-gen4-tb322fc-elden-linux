# G1-39 根治面：`tcp_mtu_probing=1` 能在确定性 PMTU 黑洞下自愈（2026-12-06）

> 结论先看 §0；装置与原始读数 §1–§2；落地与未验 §3–§4。
> 实验脚本 = `scripts/net-mtu-blackhole-lab.sh`（`--self-test` 5/5 离线断言），产物 = `out/net-mtu-lab-final/`。

## 0. 结论

1. **现场条件搬进设备复现成功**：三个 netns（`cl` 1500 / `rt` 转发 + 出向 1400 + **丢 ICMP frag-needed** / `sv` 1500）下，
   1428 B 的 DF 帧**静默丢**、1300 B 通 ⇒ 黑洞条件 = 真（`setup` 里 `sanity=blackhole` 自检，不通过就不出臂表）。
2. **三臂读数（同一拓扑，只改 client netns 的 sysctl 与 TLS 曲线）**：

   | 臂 | `tcp_mtu_probing` | 曲线 | ClientHello | 读数 | 含义 |
   |---|---|---|---|---|---|
   | A | 0 | 默认（`X25519MLKEM768`） | **1468 B** | **hang**（rc=124，跑满 25 s 时间盒） | 复现现场死锁 |
   | B | 0 | `-groups X25519` | **234 B** | **ok**（rc=0，0 s） | **阴性对照**：A 的因是**包大小**，不是黑洞拓扑本身 |
   | C | 1 | 默认（同 A） | **1468 B** | **ok**（rc=0，3 s） | 根治面成立：内核 MTU 探测自己爬出来了 |

3. ⇒ `G1-39` 的「已缓解未根治」多了一条**根治**判据：`net.ipv4.tcp_mtu_probing=1`（mode 2 不行——它等 ICMP 黑洞信号，
   而本现场上游把 `frag-needed` 吞掉了）。已落设备（运行时 + `/etc/sysctl.d/99-elden-mtu-probing.conf` 持久化，§3）。

## 1. 装置（为什么这么搭）

```
cl(1500) ──┐                    ┌── sv(1500)
           └─ rt: ip_forward=1 ──┘
              出向 veth 1400，且 nft 丢弃 icmp type 3 code 4（frag-needed）
```

- **服务端接口必须 1500**：第一版把 `sv` 也设成 1400，结果服务端在 SYN-ACK 里就广告 MSS 1348 ⇒ 客户端根本不会发大段，
  黑洞测不出来（实测 `ss -tin` 里 `mss:1348`）。现场是「服务器不知道热点上游只有 1400」，所以 `sv` 必须 1500。
- **证书换 ECDSA P-256**：RSA 2048 的 ServerHello+Certificate 单条 record 就 > 1400 ⇒ **回程**也撞黑洞，
  于是 B 臂（小 ClientHello）照样 hang —— 那是混入的第二个变量，不是判据。换 ECDSA 后 `ServerHello` record = 1210 B（`04ba`），
  回程不越界，A/B 之间只剩「ClientHello 大小」这一个差异。
- **每臂一个 s_server 端口**（9443/9444/9445）：`openssl s_server` 是**串行**服务；A 臂那条「只握手不发数据」的连接
  会把后面几臂堵在 backlog 里 —— 这是第一版 B 臂「假 hang」的真因（不是 MTU）。
- **黑洞规则在 `rt` 里、不在宿主真网卡上**：nft 规则只活在 `mtulab-rt` 命名空间，全程不碰设备真实 `wlan0`/路由。

## 2. 原始读数

`out/net-mtu-lab-final/lab.log`（全文）+ `arms.tsv`：

```
A	0	hang	1468	25
B	0	ok	234	0
C	1	ok	1468	3
```

```
setup=ok forward=1 cl_mtu=1500 rt_egress_mtu=1400 sv_mtu=1500 server_ready=1
sanity=blackhole（1428 B 静默丢、1300 B 通；ICMP frag-needed 不可见）
ARM=A probing=0 groups=default port=9443 ch_len=1468 rc=124 dur=25s verdict=hang
ARM=B probing=0 groups=-groups X25519 port=9444 ch_len=234 rc=0 dur=0s verdict=ok
ARM=C probing=1 groups=default port=9445 ch_len=1468 rc=0 dur=3s verdict=ok
```

C 臂耗时 3–7 s（三次独立跑分别 3 s / 6 s / 7 s）的耗时 = 首次 RTO 后 MTU 探测把 MSS 降下来所需的时间；
`arm-C.log` 里能看到 ClientHello 重传与握手最终完成。B 臂 0 s = 一次就过（无重传）。
`--self-test`（离线，不连设备）覆盖：ClientHello 长度解析（正/反样本）、verdict 三态分类器（**rc=0 但没有
`Verify return code: 0 (ok)` 不判 ok**）、臂表自洽、payload `dash -n`。

## 3. 落地（设备，零破坏）

| 项 | 值 / 路径 | 判据 |
|---|---|---|
| 运行时 | `sysctl -w net.ipv4.tcp_mtu_probing=1` | `cat /proc/sys/net/ipv4/tcp_mtu_probing` = 1 |
| 持久化 | `/etc/sysctl.d/99-elden-mtu-probing.conf`（4 行，含依据指针） | 文件在；`sysctl -a` 取到 1 |
| 自愈脚本 | `scripts/net-selfheal.sh` 新增 `ensure_mtu_probing()`（`--check` 只报告、默认打补丁），已 `put` 到设备 `/usr/local/sbin/net-selfheal.sh`（sha `25e7dafeb9b5…`，6370 B） | `net-selfheal.sh --check` 不再报 `tcp_mtu_probing` |

`net-selfheal.sh --check` 现态：`problems=1`，剩的那条 = `wlan0 MTU=1500 > 1400`。
**这是既有设计的历史口径**（`WIFI_MTU=1400` 是给手机热点写的），校园 wifi 上它本就该是 1500 ⇒ 不计 FAIL，也不在本轮改。

## 4. 未验 / 未决（诚实边界）

- **真实热点的 `git fd.o` 失败率没测**：设备现在连的是校园 wifi（`114.214.224.32/21`，MTU 1500 且路径正常），
  现场黑洞不可再现。G1-39 的验收行「git fd.o 失败率 <15%」本轮**没有新读数**，只有本轮机制级判据。
- **未决（需一次决策，非本轮）**：既然 `tcp_mtu_probing=1` 能自愈，`wlan0 mtu 1400` 这个规避是否降级为「仅热点」？
  现在它的代价是所有 wifi 都被压到 1400（MSS 少 60 B）。改动面 = `net-selfheal.sh` 的 `ensure_pmtu` 判据（识别热点 BSSID/网关），
  不在本轮范围。
- 未动设备真实网卡、未重启、未改 boot 与槽位。

## 5. 回退

- 设备：`rm /etc/sysctl.d/99-elden-mtu-probing.conf && sysctl -w net.ipv4.tcp_mtu_probing=0`；
  脚本回退 = 用 git 上一版 `scripts/net-selfheal.sh`（旧件 4816 B）重新 `put` 到 `/usr/local/sbin/net-selfheal.sh`。
- 宿主：删 `out/net-mtu-lab*` 即净；实验室每轮自行 `teardown` 三个 `mtulab-*` netns（`--keep` 才保留）。
