# hostnet/ — 主机侧网络 / 代理 / 时间基线

> **主题边界**：本目录收口「主机（PC）↔ 平板（USB-NCM 192.168.7.0/24）与主机自身出口」这一层：
> 主机出口选择、宿主 NAT、宿主代理暴露给设备、以及 boot 时由 `init`/unit 调用的网络/时间基线脚本
> （真源在 `hostnet/scripts/`，装到设备 `/usr/local/sbin/` 的路径不变）。
> 设备控制/刷写/串口取证仍在 `device/scripts/`；发行版装机面（`init`、unit、MANIFEST）在 `distro/`；
> 容器侧网络代理在 `waydroid/` `droidloom/`。
> 2026-12-25 由 `device/scripts/`、`device/scripts/systemd/`、`waydroid/net/waydroid-proxy/`、
> `device/reports/time-baseline-captive-portal-investigation-20261219.md` 迁入。

## 目录索引

| 路径 | 内容 | 权威入口 |
|---|---|---|
| `scripts/` | 主机侧与设备侧网络/时间脚本（10 个：`host-nat-up.sh` `host-net-proxy.sh` `elden-net.sh` `net-egress.sh` `net-selfheal.sh` `net-up.sh` `net-up-manual.sh` `net-mtu-blackhole-lab.sh` `time-sync.sh` `elden-time-baseline.sh`） | 各脚本头注（`--help` / `--check`） |
| `scripts/systemd/` | 宿主用户级 unit `host-net-proxy.service`（开机自启 + Bettbox 后起自愈） | 该 unit 头注安装步骤 |
| `reports/` | 现行报告：`time-baseline-captive-portal-investigation-20261219.md`（`elden-time-baseline.service` 阻塞 boot 机理、实测与修法） | 报告 `§0` / `§7` |
| `waydroid-proxy/` | Waydroid 容器代理取证件：`blank_screen.rc`（容器默认路由注入的 init.rc 模板）+ 2 张 Play Store 截图（原 `waydroid/net/waydroid-proxy/`） | `waydroid/scripts/waydroid-proxy-setup.sh` |
| `reference/` | 主机侧网络/代理上游或环境对照快照（暂空） | — |
| `pitfalls/` | 本主题踩坑（网络/代理/时间类条目仍可经 `device/scripts/pitfall query` 检索） | — |
| `archive/` | 历史归档（暂空） | — |

## 按问题找入口

- **设备连不上（SSH 生命线）** → `scripts/elden-net.sh`（配宿主 USB-NCM 网卡 IP 192.168.7.2/24；需要 sudo）
- **设备只有 USB、WiFi 断，宿主给 NAT 出口** → `scripts/host-nat-up.sh`（`--check` / `--down`，需 sudo）
- **容器经宿主代理出网（7897 → 127.0.0.1:7890）** → `scripts/host-net-proxy.sh` + `scripts/systemd/host-net-proxy.service`
  （取证：`waydroid/archive/20261219-reports-old/waydroid-proxy-systemd-20261030.md`）
- **主机下载慢/怀疑走错出口（教育网有线 vs 手机热点）** → `scripts/net-egress.sh`（`test|mirrors|all|status|revert`）
- **设备 WiFi 不自愈（CA 信任链 0 字节 / PMTU 黑洞 / MTU 1500）** → `scripts/net-selfheal.sh`（`--check` 只读）
- **设备 boot 起 WiFi / 无 NM 兜底** → `scripts/net-up.sh`、`scripts/net-up-manual.sh`
- **设备冷起时钟 1970（RTC 不可写）** → `scripts/time-sync.sh`（openrc 线）、`scripts/elden-time-baseline.sh`（systemd 线）；
  机理与修法见 `reports/time-baseline-captive-portal-investigation-20261219.md`
- **PMTU 黑洞三臂实验（netns，可离线自检）** → `scripts/net-mtu-blackhole-lab.sh --self-test`

## 使用警告与约束

- `scripts/net-mtu-blackhole-lab.sh` 的 `ROOT` 从仓库根 `../..` 解析（`DEVICE_CTL` = `device/scripts/device-ctl`，
  `OUTROOT` = `device/out`）；设备访问只经 `device/scripts/device-ctl`，只建/删 `mtulab-*` netns。
- `host-nat-up.sh` / `elden-net.sh` 需 root；`host-net-proxy.sh`/unit 跑在宿主用户级（无需 root，可选 `enable-linger`）。
- 设备侧同名脚本的镜像副本在 `distro/packaging/elden-userland/files/usr/local/sbin/`（`net-selfheal.sh`
  `net-up.sh` `net-up-manual.sh` `time-sync.sh`），改任一须两处同步（`verify.sh`/`check-userland-mirror.sh` 口径）。
- `net-egress.sh` 加的是临时路由（重启失效）；背景与持久化讨论见
  `device/archive/topics/NET-EGRESS-PLAN-2026-10-01.md`。

## 旧路径等价

历史文档里出现的下列旧路径等价于本目录同名文件（2026-12-25 迁移前写法）：
`device/scripts/{net-egress.sh,net-mtu-blackhole-lab.sh,net-selfheal.sh,net-up-manual.sh,net-up.sh,host-nat-up.sh,host-net-proxy.sh,elden-net.sh,time-sync.sh,elden-time-baseline.sh}` →
`hostnet/scripts/`；`device/scripts/systemd/host-net-proxy.service` → `hostnet/scripts/systemd/`；
`waydroid/net/waydroid-proxy/` → `hostnet/waydroid-proxy/`；
`device/reports/time-baseline-captive-portal-investigation-20261219.md` → `hostnet/reports/`。

## 收尾屏态终态口径（2026-12-27 增补）

- 根因：2026-12-26 夜夹具收尾后 Linux 显示器留在亮屏过夜 ⇒ 掉电 boot-loop。
- `scripts/net-mtu-blackhole-lab.sh`（设备上三 netns MTU 黑洞 A/B/C 臂）在 cleanup（清 netns/tc/iptables
  之后）统一调 `device/scripts/fixture-screen-teardown.sh --out <OUT>` 熄屏并读回 `drm_dpms=Off`；
  `--self-test`（host-only）显式输出 `screen_teardown=N/A` + 原因。
- 其余 hostnet 脚本（主机 NAT/代理/时间同步；设备侧 `net-selfheal.sh` 不启 GUI/不改屏态）不属
  屏态夹具收尾范围，未加熄屏；若将来纳入长时间设备网络测试，按同一 `fixture-screen-teardown.sh` 入口收尾。
- 状态：`--self-test` 全绿（SELF-TEST PASS）；真机重跑**未上机**。
