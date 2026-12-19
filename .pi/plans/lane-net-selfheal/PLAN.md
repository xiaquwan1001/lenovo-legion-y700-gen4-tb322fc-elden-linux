# PLAN: lane-net-selfheal — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §3 行 `G1-39`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

PMTU 黑洞：手机热点广播 MTU 1500、上游实际 1400 且无 ICMP frag-needed；OpenSSL 3.5 的 `X25519MLKEM768` 把 ClientHello 撑到 1423 B 必然拆段
⇒ 满 MSS 首段被丢 + 无限重传死锁；**2026-12-06 根治面已验（设备 netns 三臂 A/B/C）**：
`net.ipv4.tcp_mtu_probing=1` 在确定性黑洞下自愈（A=probing 0 + 1468 B ⇒ hang 25 s；B=probing 0 + `-groups X25519` 234 B ⇒ ok（阴性对照）；
C=probing 1 + 1468 B ⇒ ok 3 s）⇒ 已落设备（运行时 + `/etc/sysctl.d/99-elden-mtu-probing.conf` + `net-selfheal.sh` 新增 `ensure_mtu_probing`）。

## 2. 开放项清单

- ① **未验**：真实热点的 `git fd.o` 失败率（设备现连校园 wifi，现场不可再现）。源：`TASKS/G1.md` G1-39 行状态列末段。
- ② **未决**：`wlan0 mtu 1400` 是否降级为「仅热点」（现役是常设 1400）。源：同行同一段。
- ③ 已落地的持久化面维持：`ensure_mtu_probing()`、`ensure_nm_dispatcher()`（`net-selfheal.sh` 的 `--check` 计入）、`net-selfheal.service`。源：G1-39 行 + 2026-12-06 第三十六轮 ★ 段。
- ④ 黑洞对称时的服务端侧事实（记录项，不是可改项）：TLS1.3 + `X25519MLKEM768` 服务端首飞 1856 B ⇒ 只改客户端不够，两端都 `=2` 才 10/10。源：同 ★ 段③。
- ⑤ 触发面维护：`net-selfheal.service`（源 `packaging/elden-userland/out/units/systemd/`）+ `NM dispatcher.d`；冷启动注故障态验证为回归判据。源：G1-39 行状态列。

## 3. 判据

- 自愈门：`bash scripts/net-selfheal.sh --check` → rc=0。
- 冷重启门：mtu=1400、`/etc/ca-certificates.conf` 与 bundle 非空、`curl` 200；`git fd.o` 失败率 <15%（源：G1-39 行「验收」列）。
- 根治点读数：`tcp_retries1=3` ⇒ 3.0 s 后 `tcp_mtu_probing()`；实测 3.101–3.124 s 恢复（公式吻合）。
- 三臂复现：`bash scripts/net-mtu-blackhole-lab.sh`（A/B/C 三臂，同 MTU 下 MLKEM 80% vs `X25519` 98%，各 40 次）。
- 选择档：`tcp_mtu_probing=1` 每连接多 3.1 s；`=2` 6–8 ms 且确定性黑洞下 10/10 过（现役取值以设备实读为准）。

## 4. 指针

- 源：`TASKS/G1.md` G1-39 行（L39）+「★2026-12-06 第三十六轮（根治面判定 + 当场修掉持久化缺陷）」段。
- 报告：`reports/g1-39-tcp-mtu-probing-20261206.md`、`reports/g1-39-pmtu-rootcause-r36-20261206.md`、`archive/20261219-reports-old/net-https-mtu-rootcause-20261018.md`；
  `PITFALLS/sessions/49-设备网络HTTPS全废与PMTU黑洞.md`（#340–#342）。
- 件：`scripts/net-selfheal.sh`、`scripts/net-mtu-blackhole-lab.sh`、`packaging/elden-userland/out/units/systemd/net-selfheal.service`、
  `/etc/sysctl.d/99-elden-mtu-probing.conf`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §3（G1-39 行）。

需人片 → `TASKS/HUMAN.md`（待裁决组）：一次计划内重启验持久化（报告 §3 G1-39 行 ＋C 片 = 现有 **H14**）。
