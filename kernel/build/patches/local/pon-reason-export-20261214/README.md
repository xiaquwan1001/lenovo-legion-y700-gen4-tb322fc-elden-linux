# pon-reason-export-20261214 — PON 复位原因导出（T134 第①件，本地件）

**用途**：让「整机为什么被复位」在**下一次复位后的第一个内核**里就能读出来 —— 在 `drivers/input/misc/pm8941-pwrkey.c`
的 probe 里**一次性**读全 PMIC PON 的 reason / warm-reset / fault 寄存器族，打一行机器可解析的 `dev_info`，并把同一份快照
导出到 `/sys/kernel/debug/qcom_pon/reason`。

**基底**：`v7.4-base` + 18 枚本地件，HEAD `06781135f`（在役内核线）。补丁是**纯新增**：无 ABI 改动、无 Kconfig、无 DT。

## 序列

| 补丁 | 命中 | 说明 |
|---|---|---|
| `0001-Input-pm8941-pwrkey-export-the-PON-reset-reason-elde.patch` | `drivers/input/misc/pm8941-pwrkey.c` | probe 一次性读 PON reason 族 → `elden: pon reason1=… pmic=<seq>:<bits>` + debugfs 只读缓存 |

应用：

```bash
git -C <v7.4-base 工作区> apply --check patches/local/pon-reason-export-20261214/0001-*.patch   # rc=0
git -C <v7.4-base 工作区> apply         patches/local/pon-reason-export-20261214/0001-*.patch
```

## 为什么必须有（背景）

2026-12-13 夜三次硬复位（E1 23:35:36 / E2 23:57:31 / E3 00:45:03 CST）的共同形态是「用户态日志写到死前 4–10 s、然后零痕迹熄火」，
AP 侧无 panic/oops（`tainted=0`）、pstore 空。唯一留下来的证据是 ABL 的 `PM: Reset by PSHOLD` + `Reset Type: Hard Reset`
（`out/reboot-inv-20261214/raw/abl-log-current-boot.txt`），它能排掉「长按电源键」和「PMIC 故障」，但**分不开**
「长按 / AP 挂死或 ps-hold / PMIC 看门狗 / PMIC 掉轨」。

主线**完全没有 PON reason 出口**：`drivers/power/reset/qcom-pon.c` 只往 `PON_SOFT_RB_SPARE` 写 reboot-mode magic，从不读 reason 寄存器；
用户态也读不到（`CONFIG_REGMAP_ALLOW_WRITE_DEBUGFS` 未开，`/sys/kernel/debug/regmap/*/registers` 只吐缓存）——
这两条都是 `archive/20261219-reports-old/pmic-pon-reset-reason-20261127.md` 的实测结论。

## ⚠ 两条必须记住的风险

1. **reason 寄存器是 read-to-clear**：第一次读就把证据消费掉。所以本补丁只在 probe 里读一次（`cached` 标志 + mutex 保护，
   因为 `pwrkey` 和 `resin` 两个子设备都会 probe），debugfs 的 read 回调**只吐缓存**，任何回读都会让下一次判据失效。
   改这个文件时**不要**在 `show()` 里加 `regmap_read`。
2. **寄存器偏移/位定义来自下游**：主线树里没有任何副本（`git grep PON_REASON` 在 `drivers/ include/ arch/` = 0 命中）。
   本补丁用的是下游 `qpnp-power-on.c` 的 `PON_OFFSET()` 布局（GEN1 `0x08/0x0a/0x0c`，GEN2/GEN3 `0xc0/0xc2/0xc5`，另加
   `0xc7/0xc8/0xc9/0xca`），与 `archive/20261219-reports-old/pmic-pon-reset-reason-20261127.md` §2 的表一致。**别凭记忆改这些数**。
   若第一次上机看到全 0 / `pmic=…:unknown`，先怀疑「引导链已把 reason 读走」（ABL 有 `boot_smem_store_pon_status`），
   而不是「没有复位原因」。

## 读数形状

```
dmesg | grep 'elden: pon'
  elden: pon reason1=0x82 reason2=0x2 reason3=0x1 warm_reset=0x2 fault1=0x0 fault2=0x0 pmic=poff:ps-hold
  elden: pon regs base=0x1300 subtype=0x9 layout=gen23 s3_reset=0x0 rt_sts=0x0 err=0
cat /sys/kernel/debug/qcom_pon/reason
  reason1=0x82
  reason2=0x2
  ...
  pmic=poff:ps-hold
  read_to_clear=cached-in-probe
```

`reason1/2/3` = `PON_REASON1`（开机源）/ `POFF_REASON1`（关机原因位）/ `PON_OFF_REASON`（序列选择子）。`pmic=` 的 `<seq>`
是 `poff` / `fault` / `s3`，`<bits>` 是**置位原因逐个词**、`+` 连接（如 `poff:ps-hold`、`fault:uvlo`、`poff:kpd-long`）。

## 证据 / 门

`reports/pon-reason-export-20261214.md`（§2 门读数，逐条原值）与 `out/kernel-r97/gate.{sh,log}`：

```bash
bash out/kernel-r97/gate.sh --selftest     # 守卫自测（缺串必红）
bash out/kernel-r97/gate.sh --with-dtbs    # G1..G6
```

## 本件不是上游件

本地取证用，**没有**按上游格式分条（无 `Signed-off-by` 链、无 AI 披露），也未提交上游 —— 主线 PON 正在被 SPMI sub-device 系列重写
（见 `archive/20261219-reports-old/pmic-pon-reset-reason-20261127.md` §4）。要上游化请另立 lane，按「叶驱动模块化 / 通用 `power_on_reason` ABI」方向做。
