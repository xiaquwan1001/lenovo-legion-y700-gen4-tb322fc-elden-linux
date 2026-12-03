# #832 自定义 boot 期 unit 若「挂在 multi-user.target 上 + 长等网络」⇒ 与 ath12k-rescan 互锁，wifi 永远起不来

**日期**：2026-12-03（T102 cell 出网持久化件第 4 次重 boot 判据）
**类别**：systemd 开机时序 / 自建 unit 的隐性依赖

## 事实（同一台机、同一天、连续四次重 boot）

自建的 `droidloom-cell-net.service`（`Type=oneshot`、`RemainAfterExit`、`WantedBy=multi-user.target`、内部最多等 300 s 出网）在某次重 boot 后：

```
systemctl list-jobs
  JOB UNIT                          TYPE  STATE
  1   graphical.target              start waiting
  2   multi-user.target             start waiting
  ...
  134 droidloom-cell-net.service    start running      ← 在等出网
  156 ath12k-rescan.service         start waiting      ← 本可以让 wifi 回来
ip -br a show wlan0   →  Device "wlan0" does not exist.
dmesg | grep ath12k   →  ath12k_wifi7_pci 0000:01:00.0: failed to power up :-110 …
systemctl status ath12k-rescan → inactive (dead)，journal 本轮 0 条
```

手工 `systemctl stop droidloom-cell-net` 后 **20 s 内** `wlan0 UP 114.214.224.32/21` ⇒ 互锁坐实。

## 为什么

- 本机 wifi 的既有兜底件 `ath12k-rescan.service` 用的是 **`After=multi-user.target`**（开机首探 `-110` 后 rebind PCI 让 wlan0 出现）。
- 自建 unit 被 `multi-user.target` `Wants` 拉起，且**内部长等**（300 s）⇒ `multi-user.target` 迟迟不到达。
- `multi-user.target` 不到达 ⇒ `ath12k-rescan` 永不启动 ⇒ wlan0 永不出现 ⇒ 出网探针永远红 ⇒ **正反馈死锁**。
- 换成 `Wants/After=network-online.target` 也不救：wifi 完全缺失时 `network-online.target` 永远不会满足。

## 判据口径（自建 boot 期 unit 的四条硬规则）

- **不许在 `multi-user.target` 的启动路径上长等网络**（>10 s 就要重新设计）；要么改成 timer（`OnBootSec=`），要么照 `ath12k-rescan` 的形态 **`After=multi-user.target`**。
- 依赖「网络/接口就绪」的 unit，必须显式 `Wants=` 并 `After=` 那个**让接口出现的** unit（本机 = `ath12k-rescan.service`），而不是 `network-online.target`。
- 排障一条命令：`systemctl list-jobs | grep -E "waiting|running"` —— 若网络类 unit 在 `running` 而硬件恢复件在 `waiting`，就是本坑。
- 阴性对照：把自建 unit `stop` 掉，看接口是否 20 s 内出现（出现即证明是互锁，而不是硬件坏）。

## 相关

- 同一天同一件的另外三层坑：`#831`（`ip route` main 表 / ICMP 探针不适格）、resolver 日志污染变量（`$(detect_resolver)` 吃进 `[warn]`）、把 53 劫持到不可达 resolver 反而弄死 DNS。
- 最终形态（`scripts/systemd/droidloom-cell-net.service`）：`After=multi-user.target ath12k-rescan.service droidloomd.service` + `Wants=ath12k-rescan.service`，
  `DL_WAIT_EGRESS=300`，显式 `DL_DNS_REDIRECT=1`；重 boot 后 `state = OK … CHECK=green`、`check` 三连绿（trial `20261203T103534Z-t102-cellnet-persist-20261203`）。
