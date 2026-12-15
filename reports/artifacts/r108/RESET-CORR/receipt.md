# r108 lane A · RESET-CORR · 回执

## 1. 结论：**PASS（有界）**

- 交付物齐：硬复位×宿主电源/USB/充电/ hub/计划任务 对账表（15 行硬复位，12-11 09:00 → 12-15 13:43）、逐假设判词（H-A..H-I）、新线索 H10（fstrim）与单变量检验、lane B 埋点字段清单（10 项）、未取证边界（8 条）、当前 boot 无新硬复位读数。
- 结论口径不变：**「硬复位、APSS 零痕迹，复位方在固件/安全域侧」**。本轮新增的确定性结论 = **宿主关机/USB VBUS 缺位不是硬复位的必要或充分条件**（8/15 硬复位在宿主开机 + USB 在位 + 充电态；12-12→12-13 整夜宿主关机且 0 复位）；E1/E2/E3 的宿主状态已补齐（三次全在宿主关机后 5m57s / 27m48s / 1h15m18s，与 R4 的 41m31s 同形）。
- **未证实**：①「谁」拉低 PS_HOLD（结构性盲）；② fstrim 12-14 00:44:38 → E3（22 s）是否因果（仅 1/15 命中，需单变量实验）；③ E1/E2/E3 与 H3/H4/H5 的 VBUS 撤/角色切换/充电态（当时无 pstore/blk、device journal 已轮转）只能推断；④ H1–H11 的「非计划」属性不可证。
- 期间设备状态变化（**非本 lane 动作**，只读观察到）：13:31:48–13:32:03 lane B 做了一次计划内重启（`CLEAN-STOP 2026-12-15 13:32:03 uptime=13948 boot_id=c298aa27-…`）→ 现役 boot `49f3360c`（13:31:47 起），**非硬复位**。

## 2. 产物路径

- 报告：`reports/reboot-r108-correlation-20261215.md`
- 对账表（TSV）：`out/reboot-r108-correlation/hard-reset-correlation.tsv`
- 原始读数：`out/reboot-r108-correlation/{01..08}-device-readonly.{sh,out}`、`10-host-facts.txt`（镜像：`reports/artifacts/reboot-r108-correlation/`）
- 本回执：`reports/artifacts/r108/RESET-CORR/receipt.md`
- 写面外零改动（未改 `TASKS/**`、`versions/**`；未 git commit；未写设备）

## 3. 关键数字

| 项 | 读数 |
|---|---|
| 12-11 起硬复位（无 `CLEAN-STOP` 的死亡 boot） | **15 次**（H1–H11 + E1/E2/E3 + R4） |
| 宿主 UP : OFF | **8 : 7**（H1/H2/H6/H7/H8/H9/H10/H11 对 H3/H4/H5/E1/E2/E3/R4） |
| 夜间（23:35–01:31）复位 | **7 次，7/7 在宿主关机窗**（与「宿主 OFF」100 % 共线） |
| 宿主关机时刻（journal 末条） | 12-11 23:58:02 / 12-12 23:58:27 / 12-13 23:29:38 / 12-14 23:29:18；次日 06:00:0x 自动开机；`last -x` 4/4 记 `crash` |
| E1/E2/E3 宿主关机后延迟 | **5m57s / 27m48s / 1h15m18s**（R4 = 41m31s） |
| VBUS 撤 → 复位 延迟全集 | 5.9 / 17.1 / 27.8 / 41.5 / 57.9 / 75.3 / 92.9 min（无聚类） |
| 宿主 OFF 且无复位的整夜 | 12-12 23:58:27→12-13 06:00:05（boot `8392ff4f` 存活 56 545 s） |
| 宿主 UP 时「AP 静默→复位」间隙 | 8–43 s（7/8 在 USB 掉线前 5–30 s 见 `NETDEV WATCHDOG`） |
| 宿主 UP 时最后 healthd | 全部 `chg=u`、st=2、73–95 %、3941–4433 mV（如 18:45:01 `l=84 v=4208 c=38000 chg=u`） |
| R4 VBUS 撤实测 | 23:29:43.733 `healthd st 2→3` → 23:29:44.097 `xhci-hcd` 注册（pstore console `up=17541.74`） |
| 计划任务命中（±60 s） | **1/15**：`fstrim.service` 12-14 00:44:38 → E3（22 s）；`night-agents` 12-12 两轮 00:32:00→00:40:19 / 00:57:37→01:12:52（距 H4/H5 15m50s/18m04s） |
| 当前 boot | `49f3360c-428c-4b45-8cc9-e7d0d1c10fb2`，`btime 1797312738`（13:32:18），`uptime 653.28 @13:43:11`，`journalctl -b 0` unclean = **0**，`systemctl --failed` 空，pstore 最新 `20261215-133148`，ABL 最新 `1797312697-49f3360c.img`；上一 boot `c298aa27` 有 `CLEAN-STOP 2026-12-15 13:32:03`（计划内，lane B） |
| 设备定时器 | `fstrim.timer` LAST 2026-12-14 00:44:38；`stamp-fstrim.timer` mtime 12-14 00:44；root = `/dev/sda17 ext4`（无 `discard`） |

## 4. 复现命令

```sh
cd /home/xuqianhui/y700-elden
# 宿主侧（只读）
journalctl --list-boots --no-pager | tail -6
last -x | head -8
for b in -4 -3 -2 -1; do journalctl -b $b -n 2 --no-pager -o short-iso; done
for b in -4 -3 -2 -1; do journalctl -b $b -k --no-pager -o short-iso \
  | grep -E 'usb 1-7: (USB disconnect|new high-speed)|1-7:1.0 enx.*NETDEV'; done
for f in /var/log/elden-serial/ttyACM0.log.{4.gz,3.gz,2.gz}; do zcat $f \
  | grep -aE '===== serial (closed|open)'; done
# 设备侧（串行，只读；与 out/reboot-r108-correlation/*.sh 同文）
scripts/device-lock.sh -w 600 timeout -k 10 120 bash -c \
  'ssh -o BatchMode=yes -o ConnectTimeout=10 root@192.168.7.1 "cat /proc/sys/kernel/random/boot_id; grep btime /proc/stat; cat /proc/uptime; grep ^CLEAN-STOP /root/powerlog.txt | tail -6; ls -la /var/log/pstore/ | tail -5; systemctl list-timers --all --no-pager | grep -i fstrim"'
```
（全部原始输出与脚本：`out/reboot-r108-correlation/`；完整逐项命令↔产物映射见报告 §1。）
