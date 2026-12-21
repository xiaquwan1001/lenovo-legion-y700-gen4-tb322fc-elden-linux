# #837 刚重启就立刻跑 doctor §46 ⇒ `wifi-ipv4` 假红（DHCP 未落，89 s 后自愈）

> 发现：2026-12-05 06:0x（第十五轮 lane d 重启复验）。取证：`reports/device-reboot-verify-20261205.md` §5、
> `reports/d-reboot-20261205/`。门本体：`scripts/check-device-deployed.py:244`（`add('wifi-ipv4', …)`）、
> 子门 `scripts/doctor/46-device-deployed.py`。

## 现象

设备 `reboot` 回来、SSH 一通（uptime **21 s**）就顺手跑 `check-doctor.sh --only 46`：

```
[FAIL] wifi-ipv4  `ip -4 addr show wlan0` 无 IPv4
```

同一台机器 **uptime 89 s** 复跑同一门 ⇒ `FAIL=0`，`wlan0` 拿到 `114.214.224.32/21`。
两次之间没有任何配置改动，只是 DHCP 走完。

## 成因

`wifi-ipv4` 的判据是「`ip -4 addr show wlan0` 有 `inet`」——**状态量**，而不是「关联已建立」。
本机 `wlan0` 接口由 `ath12k-rescan` 兜底件在 `multi-user.target` 之后拉起（见 #832），
接口出现与 DHCP 落址之间有秒级到十几秒的窗口；`reboot` 后立刻跑门正好落在窗口里。

## 规则

- **§46（以及任何含 `wifi-ipv4`/网络址类判据的门）不得在 boot 早期判红**：判据要么带重试
  （两次间隔 ≥15 s），要么先等 `lib-boot-ready.sh` 的 boot-ready 闸门（`BOOT_READY_MIN_UPTIME`），
  并把「未到 ready」表达成 SKIP/warn 而不是 FAIL。
- 看到 §46 单条 `wifi-ipv4` FAIL 时，**先看 `uptime`**：< 90 s 直接判时序假阳性、复跑一次再下结论；
  不要据此怀疑 wifi 驱动/固件回归。
- 反例边界：若 90 s 后仍无 IPv4，那是真缺陷（回到 #832 的互锁判据）。

## 落点（2026-12-05 已修，台账 `D10` = done）

- `scripts/check-device-deployed.py`：探针内置**一次 15 s 重试**（首探有址时不 sleep）；
  重试后仍无址且 `uptime < 90`（`WIFI_GRACE_UPTIME`）⇒ 该判据记 **SKIP 不判红** + warning；
  `uptime ≥ 90 s` 仍无址 ⇒ 照旧 FAIL（真缺陷不被掩护）。
- 反作弊：`scripts/doctor/46-device-deployed.py --selftest` **9 → 12 条**（新增：早期无址 ⇒ 不红且点名 #837 /
  uptime 200 s 无址 ⇒ 红到 `wifi-ipv4` / 首探无址 + 重试有址 ⇒ 绿）。
- 真机复跑：`check-device-deployed.py` PASS（vk200，`114.214.224.32/21`）、`check-doctor --only 46` FAIL=0。
