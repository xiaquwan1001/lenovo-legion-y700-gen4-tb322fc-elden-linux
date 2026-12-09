# ath12k-rescan.service 时序修正 — 落件说明（r68 lane b，2026-12-09）

## 1. 为什么（实证链 + 一个重要的落件形态修正）

r67（`reports/ath12k-vht-ab-r67-20261209.md` §3）在 vk202 上逐条时间戳实证：

```
fastboot RAM 冷起 → SSC 加速度计不出流 → elden-sensorproxy-sync（oneshot,
TimeoutStartSec=240）恒跑满 240 s 超时 → multi-user.target +240 s 才 active
→ ath12k-rescan.service（After=multi-user.target）被拖到 +240 s 才跑。
持久 vk200 上 SSC 10–20 s 出流、sync 成功，rescan +23 s —— 差异只在时序。
```

r68 对照轮（同镜像 `fastboot boot`，drop-in 不在位）复现：rescan start = **+249 s**（单调钟），
与 multi-user.target active 逐微秒重合。

**落件形态修正（r68 实证，比派工单假设多走一步）**：
派工单原定 drop-in 形态（`After=` 空赋值重置 + `After=systemd-udevd.service`）在设备
systemd 262 上实测**无效**——依赖列表（After= 等）不能经 drop-in 重置：装
`10-order.conf` + daemon-reload 后 `systemctl show -p After` 仍含 multi-user.target，
饥饿排序原样保留。因此：

- 「去掉 After=multi-user.target」**必须整件替换主 unit 文件** → `ath12k-rescan.service`（本目录）；
- `10-order.conf`（drop-in，只加 ExecStartPre）保留，用于「主 unit 已是修正版、只补 ExecStartPre」
  的场景；**整件与 drop-in 勿同时安装**（ExecStartPre×2 = sleep 40，apply.sh 会拦）。

## 2. 修法内容（相对原版仅两处差异）

原版（设备 `/etc/systemd/system/ath12k-rescan.service`，sha256 `b98af27f…25100`）：

```
After=multi-user.target
```

修正版（本目录 `ath12k-rescan.service`）：

```
After=systemd-udevd.service
ExecStartPre=/bin/sleep 20        # [Service] 内新增
```

Description / Type=oneshot / ExecStart / WantedBy / enable symlink 逐字未动。

**不采用（本轮只写取舍）**：根治 = ath12k 内核内 `-EPROBE_DEFER` 整轮重探
（PITFALLS #35 F3，`out/boot-elden-f3-defer.img` 形态已验证过），彻底去掉用户态重试依赖。
不实现的原因：内核补丁 + 重编镜像超出本轮「最小改」范围，且 unit 时序修法已把
rescan 拉回 +9 s（下表）；F3 路线留作后续镜像换代时并入。

## 3. 上机验证（r68 实测，同一镜像 `out/ath12k-r67/boot-elden-vk202-ath12k.img` 零写盘）

| 轮 | 修法在位形态 | rescan start（单调钟） | rescan finish | wlan0 | verify |
|---|---|---|---|---|---|
| 对照 | 无（原 unit） | **+249.0 s** | +252 s | +252 s 后取到 `114.214.230.81/21` | — |
| 修法 | 修正版整件 | **+9.3 s** | +32.7 s（含 ExecStartPre sleep 20） | +185 s 首读已有 `114.214.230.81/21`（实际更早，wifi 在 sync 还挂着时就恢复了） | rc=0 |

修法轮 `systemctl show -p After` = `basic.target systemd-udevd.service system.slice
systemd-journald.socket sysinit.target`（multi-user.target 已不在）；multi-user.target
在读数时点（+185 s）尚未 active（sync 仍在跑它的 240 s 超时）——wifi 恢复与传感器同步
彻底解耦，正是修法目的。逐条原始读数 = `reports/ath12k-rescan-r68-20261209.md`。

## 4. 回退（rollback）

- 工具：`./apply.sh`（默认 dry-run / `--apply <TARGET_ROOT>` / `--rollback <TARGET_ROOT>`）；
  本脚本 **只操作显式给出的 staging/挂载根，不调用 ssh/fastboot、不做真机持久写**。
- 真机回退（r68 实测走完）：
  `cp /root/ath12k-rescan-dropin-backup-20261209/ath12k-rescan.service.orig
  /etc/systemd/system/ath12k-rescan.service` + 删
  `/etc/systemd/system/ath12k-rescan.service.d/`（如存在）+ `systemctl daemon-reload`。
- 回滚判据：① `ls /etc/systemd/system/ath12k-rescan.service.d/` 为空（或目录不存在）；
  ② 主 unit sha256 = `/root/ath12k-rescan-dropin-backup-20261209/MANIFEST.sha256` 里
  `ath12k-rescan.service.orig` 的值；③ `systemctl cat ath12k-rescan.service` 不再显示
  drop-in 段/修正内容；④ `systemd-analyze verify ath12k-rescan.service` 0 error。
  （r68 收尾四条全绿，见报告 §4。）

## 5. 已知边界

- `droidloom-cell-net.service` 仍 `After=multi-user.target ath12k-rescan.service`：
  出网探针照旧等 multi-user（本修法不改变它，无回归面）。
- 固定 `sleep 20` 是保守值；vk200 持久启动上 rescan 由 +23 s 变为 +~25 s（sleep 20 + 原节奏），
  持久态行为基本不变。
- 修法只动「rescan 何时跑」；fastboot 冷起上 SSC 不出流（sync 240 s 超时）依旧存在，
  只是不再拖累 wifi。传感器侧属另一条线（D16 boot race）。
