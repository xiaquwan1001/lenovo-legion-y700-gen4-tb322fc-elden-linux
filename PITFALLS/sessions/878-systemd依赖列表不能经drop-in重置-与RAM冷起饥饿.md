## #878 systemd 依赖列表（`After=`）**不能经 drop-in 重置**；RAM 冷起上 `After=multi-user.target` 的服务会被 `TimeoutStartSec=240` 的传感器同步拖到 +4 min

**日期**：2026-12-09（第六十八轮 lane b，ath12k-rescan 饥饿修复的上机实测）
**类别**：systemd 开机时序 / drop-in 语义 / fastboot RAM 启动

## 事实

- **①** **drop-in 改不掉主 unit 的 `After=`**。派工单假设「写
   `/etc/systemd/system/ath12k-rescan.service.d/10-order.conf`，内含 `After=`（空）+ `After=systemd-udevd.service`
   即可清掉主 unit 的 `After=multi-user.target`」——设备 systemd 262 实测**无效**：

   ```
   $ systemctl show -p After ath12k-rescan.service
   After=… multi-user.target …          # 装了 drop-in 之后仍然含 multi-user.target
   ```
   空赋值只重置 **drop-in 自身已贡献**的条目，主 unit 文件里的依赖原样保留。要「去掉某个 `After=`」
   必须**整件替换主 unit 文件**（或在主 unit 里删掉那一行）。`ExecStartPre=` 这类单值/追加项可以走 drop-in。

- **②** **饥饿链（复现 r67）**：`fastboot boot` RAM 冷起时 SSC 不出流 ⇒ `elden-sensorproxy-sync.service`
   （`Type=oneshot`, `TimeoutStartSec=240`）跑满 240 s 才失败 ⇒ `multi-user.target` 此刻才 active ⇒
   `ath12k-rescan.service`（`After=multi-user.target`）被拖到 +248.97 s（单调钟；与 multi-user active 逐微秒重合）。
   持久启动上 sync 20 s 内成功、rescan +23 s，所以**只有 RAM 冷起/传感器异常时才看得见**。

- **③** **修法实测**（同一镜像，零写盘两轮）：主 unit 改 `After=systemd-udevd.service` + `ExecStartPre=/bin/sleep 20`
   ⇒ rescan start **+9.3 s**（缩到 1/27），`wlan0` 在 sync 仍挂着 240 s 超时时已 `UP` 取址；
   `systemd-analyze verify` rc=0。落件 = `patches/local/ath12k-vht-only-20261208/systemd/`
   （整件 unit + apply.sh 默认 dry-run；`10-order.conf` 只保留给「主 unit 已修正、只补 sleep」场景，
   **整件与 drop-in 勿叠加**，否则 `ExecStartPre` 两次 = sleep 40）。

## 判据（一分钟自查）

```sh
# ① 想确认 drop-in 是否真改掉了排序：看合并后的值，不要看文件内容
systemctl show -p After <unit> | tr ' ' '\n' | grep -E 'multi-user|udevd'
# ② 怀疑饥饿：单调钟比 wall clock 可靠（RAM 起会 NTP 阶跃）
systemctl show -p ActiveEnterTimestampMonotonic multi-user.target <unit>
# ③ 对照：撤销改动后同一镜像必须复现 +240 s 级延迟，否则不叫修好
```

## 相关

- #832（自建 boot 期 unit 长等网络 ⇒ 与 ath12k-rescan 互锁）
- #44（ath12k 首探 MHI `-110` 与 `-EPROBE_DEFER` 根治形态）
- 报告 `reports/ath12k-rescan-r68-20261209.md`；落件 `patches/local/ath12k-vht-only-20261208/systemd/`
