# 第六十七轮一页（2026-12-09）—— P40 热点挂起 + 4 lane 收口

> 过程与判据全文 = `TASKS/sessions/2026-12-09-第六十七轮.md`；lane 表与逐 lane 门 = `.pi/plans/2026-12-09-第六十七轮/{PLAN.md,gate.sh}`。
> 本页只给「数字 + 路径 + 下一步」，一句话一行。

## 0. 一屏读数

| # | 项 | 读数 | 来源 |
|---|---|---|---|
| 1 | lane 收口 | a/b/c/d 全收；`gate.sh --all` = PASS=22 FAIL=0 SKIP=1（SKIP = 频率台账未记 reply-loic，因未发） | `gate.sh --all` |
| 2 | ath12k | `0002` +24/−18、checkpatch **0E/0W/0C(118)**；整核 `-vk202-ath12k` rc=0、Image.gz **21087524 B** | `logs/ath12k-r67-build.log`、`reports/ath12k-vht-ab-r67-20261209.md` |
| 3 | 降级判据 | **SKIP-需 P40 窗口**（`mode 0x0a` 与三行链路判据均未测；主机无无线网卡 ⇒ 造不出 VHT-only AP） | 同上 §判据三态 |
| 4 | 设备 | 零写盘 `fastboot boot`，收尾已回 **vk200**（`uname -r` = `7.3.6-debug-vk189-suspend-ga6726a2def8f`）、`slot b` Active/Successful=1 | `reports/trials/20261209T024549Z-*` |
| 5 | 板 DTS v13 | 1 枚（4 行 `&iris{okay}`）；G1 1/1、G2 0E/0W、G4 **净增 0**（4 条与基线同）、阴性对照 4→11 判红 | `reports/elden-dts-v13-prep-r67-20261209.md` |
| 6 | /tmp 回收 | 实删 **1279 项 / 13.59 GB**（76 012 756 390 → 61 647 086 067 B；`df /` avail +13.41 GiB） | `reports/tmp-cleanup-l-20261209.md` |
| 7 | 外发 | **0 封实发**（B19 频门 rc=1）；4 个新日期逐日 `--check` 实测 rc=0 | `reports/comm-lane-r67-20261209.md` |
| 8 | 门禁 | `check-doctor` **全量 FAIL=0 / WARN=19**（19 条全部为已登记豁免：源树不可核 1 簇、vk 例外账、云盘归档 109 件、divert/白名单 5 条未到期、§62 在用树 11 条等）；`check-doc-assets` rc=0（2126/0/49）；`docs-health` 0 FAIL；孤儿报告 5 → **0**（reports/README 重生成 + NEXT §4 指针）；HISTORY 补到 HEAD | 本轮输出 |

## 1. 下一步（按顺序）

1. **2026-12-10 UTC：发 B19（回 Loic）** —— 逐条命令 = `out/mail-20261209/RUNBOOK-20261209.md` §C；当日先重跑 `send-rate --check`（今天 rc=1 的原因是三键被 tplg 占用）。
2. **P40 窗口**：等用户宣布手机空闲 ⇒ 按 `patches/local/ath12k-vht-only-20261208/TESTPLAN.md` 跑三行判据（PSK 只从 `~/.config/elden/p40-hotspot.psk` 取）。
3. **2026-12-21：投 v13**（ledger `B21`）—— 投前 `gate-upstream-dtbs.sh` + `send-preflight` + `send-approval` 三道照跑。
4. rescan 饿死问题（lane a §4 定因）修法二选：挪 `ath12k-rescan.service` 出 `multi-user.target` 排序，或 ath12k 返回 `-EPROBE_DEFER`；改了要上机验（设备窗）。
