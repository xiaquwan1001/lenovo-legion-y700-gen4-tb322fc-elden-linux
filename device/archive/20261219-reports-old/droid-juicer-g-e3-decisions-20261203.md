# 两项裁决落地：droid-juicer 固件分区职责 / G-E3 固件许可路线（2026-12-03 22:0xZ）

> 用户指令：droid-juicer「根据 Linux 内核规范、职责决定」；G-E3「选择最现实可行的道路」。
> 前置核验 = `archive/20261219-reports-old/outbound-review-20261203.md` §3/§4（reviewer 不代裁这两件）。

## 1. droid-juicer `lenovo,elden.toml` → 采纳 `!46` 口径

| 判据 | 事实 | 命令 |
|---|---|---|
| 落位名由驱动写死 | `ath12k/hw.h:97-101` 定义 `amss.bin`/`m3.bin`/`aux_ucode.bin`/`regdb.bin`；`pci.c:1859` `MODULE_FIRMWARE(.../PEACH/hw2.0/*)` | `grep -n 'ATH12K_\(AMSS\|M3\|AUX_UC\|REGDB\)' build/daily/drivers/net/wireless/ath/ath12k/hw.h` |
| 摄像头 VPU 名 | `iris_platform_vpu3x.c:48` `.fwname = "qcom/vpu/vpu35_p4.mbn"` | 同文件 `sed -n '/iris_vpu35_p4_gen2_desc/,/};/p'` |
| 源分区职责 | 原厂 `vendor_a` 清单 4269 条**无** PEACH 件；PEACH 在 `modem`（NON-HLOS），BT 在 `bluetooth` | `grep -iE 'amss\|bdwlan\|phy_ucode' out/android-min-avb-20261118/inv-vendor_a.tsv` → 空 |
| vpu 改名是同一文件 | 设备 `/lib/firmware/qcom/vpu/vpu35_p4.mbn` 与 `backup/fw/vendor/firmware/vpu35_4v.mbn` md5 均 `cec2092a2fdffa2122c1c151eb5b1a99` | `md5sum` 两侧 + `ssh root@192.168.7.1 md5sum …` |
| 设备侧落位与驱动一致 | `/lib/firmware/ath12k/PEACH/hw2.0/` 8 件 = `amss.bin aux_ucode.bin board-2.bin board.bin m3.bin qdss_trace_config.bin regdb.bin tmel.bin` | `ssh … ls` |

⇒ 结论：`!46`（`modem`/`bluetooth` 源 + rename 到驱动名 + GPU/传感器条目）正确；本目录 12-03 早先的「`vendor` + 原名直取」不成立。

**已执行**（外发，报备）：
- 合流真实缺口 1 条：`vendor/firmware/vpu35_4v.mbn` → `qcom/vpu/vpu35_p4.mbn`（`iris` 消费，此前 `!46` 未覆盖）。
- `git push --force-with-lease` 到既有分支 `configs/lenovo-elden`：`ea9fe3d..b8795b9`（fast-forward，**未新开 MR**）。
- `!46` 更新说明 note `4387231095`；MR 现 `opened` / 2 commits / 1 note / `updated_at 2026-12-03T13:57:37Z`。
- 仓内件同步：`patches-userland/droid-juicer-elden-20261203/lenovo,elden.toml`（= `b8795b9` 同一份，`tomllib` 9 组/20 件/2 folders）+ README 改为裁决记录。

**回滚**：`git reset --hard ea9fe3d5` + `push --force-with-lease`；或关闭 `!46`；仓内 `git checkout -- patches-userland/droid-juicer-elden-20261203/`。

## 2. G-E3 固件可再分发性 → 不发厂商函，走「驱动可选 firmware-name + distro 包」

| 路线 | 现实性判定 |
|---|---|
| ① 向联想/Novatek 发许可函 | **不做**：`linux-firmware` WHENCE 触屏固件 0 条（无先例可套）、回信周期与法律面不可控、且不阻塞任何在飞投递 |
| ② 进发行版 `firmware-nonfree` | **做（配套）**：253952 B 固件放本地 distro 包，设备已由该路径供件 |
| ③ 驱动 `firmware-name` 可选、用户自备 | **主路径**：上游第 7 枚（no-flash 固件下载）已按 Konrad 裁定 (b) 走此形状 ⇒ 上游合入**不依赖**本案裁决 |

- 台账已改：`TASKS/UPSTREAM.md` G-E3 行末「另需用户裁决（向联想/Novatek 发函）」→ 上述裁决记录（唯一匹配处替换）。
- **不产出外发稿件**（避免再造一份未发送件）；若将来要发函，只需一条 ≤1200 字符询问信 + 固件 sha256 + 可再分发性三问。

## 3. 剩余开放

1. `!46` 等维护者回；若要求来源可核，补一份 live unit 的 `modem` 分区清单（本机当前跑 Linux，需切 Android 回读，属设备窗）。
2. 触屏固件若要走 linux-firmware，唯一现实前置 = 厂商书面授权（用户级外部动作），当前不立项。
