# r108 独立复核（REVIEW-R108-AD）回执 — 2026-12-15

## 1. 结论

**Merge verdict：OK with notes**（四 lane 均 PASS，三条 P2 建议同轮订正/归类；无 BLOCK/P0/P1）。

- **lane A RESET-CORR：PASS（有 2 条 P2）** —— 15 行对账表（16 行含表头 / 12 字段）、宿主 UP:OFF=8:7、宿主 4 次关机全 `crash`、USB 复位时刻、当前 boot 无新复位（unclean=0）、fstrim 仅 1/15 全部独立重跑一致；另把 15 个死亡 boot 在设备 `/var/log/dmesg-<id>-*.txt` 各命中 1 件、12 个 probe-visible 死亡时刻的 `up=` 逐字对上。
  - **P2 A-1**：「15 次（无 CLEAN-STOP 的死亡 boot）」口径写宽 —— 设备 `probe.log` + `powerlog.txt` 显示 12-14 白天另有 9 条无 CLEAN-STOP 的 boot 终止（12:17/13:32/13:38/14:53/15:10/15:15/15:24/15:31/15:36，加已注的 18:35）未列表/未脚注。结论不变（计入后 UP:OFF 18:7，加强原判）。最小修 = 改判据措辞 + 脚注清单。
  - **P2 A-2**：TSV `uptime_s` 与 `boot_start`/`soc_reset`/`probe up=` 不自洽，H6 `81a8c65c` 写 17730 而实为 ~18817（probe 末条 `14:28:56 up=18785`）；H1/H2/H10 有 6/54/13 s 级小偏差。最小修 = 统一用 `up=` 并脚注口径。
- **lane B RESET-INSTRUMENT：PASS（无 finding）** —— 5 个设备件 sha 与宿主 staging **逐字相同**、`elden-hb` active+enabled、`systemctl --failed` 空、最新 pstore console `grep -ac 'elden-hb up='` = **8** 且末 3 行为 `systemd-shutdown`、ABL `*.img` = **20** 且最新 `1797312697-49f3360c.img`、`hub-tick.timer` active 且日志续写到 23 行、4 件基线 unit sha 未变、回滚与「下次怎么读」命令在报告 §4/§5。
- **lane C LIMBUS-ROOTCAP：PASS（无 finding）** —— `sha256sum -c SHA256SUMS` 独立复跑 **8/8 OK**；env 5 环境 / methods 7 方法 / experiment 14 项（R0–R8 全覆盖）；环境/方法/闭环/未取证边界四门齐，证据分级与 6 条矛盾登记如实。
- **lane D LIMBUS-EVIDENCE0：PASS（无 finding）** —— 464 件（120 `.hkr` 23 键 `Root_Detection=1`/`ErrCode=20059`；120 `.str` 21 键；221 `.ro` `20061`=120×23 键 + 101×3 键；1 `.so.hkr`；1 `requestExit.ext` 1 B；1 `working` 0 B）、msg 去重 3 种、`pm list packages` 139 / `-3` 7、严格 token 命中 0、`observable-candidates.tsv` 20 行 × 8 字段、`tracer_scan total_status_files=90 nonzero=0`、cell `/proc/modules` 52 行、`/proc/kallsyms` 320578 行、cell `/sys/module` ENOENT vs 宿主 1362、4 个探针 `[lock] acquired` 在盘；写面未越界。
- **P2 S-1（写面/归因，需父会话确认）**：`git status` 里 3 件 `M` 不属于 A–D 任何白名单 —— `versions/bot-review-sent-mids.tsv`（13:30:39，diff 全为 `camss-20261209`/`m4-camss-v2-20261031` 行）与 `patches/upstream/m8-mdss-v8-20261213/v8-000{0,1}-*.patch`（13:50:08/13:50:22，cover letter `Date: Tue, 15 Dec 2026 13:41:00 +0800`、改 29 platform schema 的 `maxItems/minItems`），同窗还有 `reports/artifacts/mdss-krzysztof/`（13:53）新目录；13:57 再查又出现 `patches/upstream/m8-mdss-v8-20261213/{GATES.md,BASELINE.tsv,README.md,SEND.sh}`（`M`/`??`）与 `reports/m8-krzysztof-r108-20261215.md` ⇒ 归因为**同轮并行 mdss/camss 线**（仍在推进），非四 lane 越界；提交前请父会话分别归属、勿并入 r108 四 lane 提交说明。

**未证实（复核方边界）**：lane C 的外证抓取（GitHub 原文，需网络）；lane B 部署脚本不重跑（会写设备，按边界只核 staging↔设备 sha 与日志）；lane A 的 E1–E3/H3–H5 设备 journal 段已轮转（报告 §8 已自列未取证边界）。

## 2. 产物路径

- 复核报告：`reports/review-r108-20261215.md`
- 本回执：`reports/artifacts/review-r108/receipt.md`
- 本轮**唯一**写入 = 以上两件；未改任何 A–D 产物、未改 `TASKS/**`/`versions/**`/`patches/**`、未 git commit、未写设备（8 次 `device-lock.sh -w 300` 只读 ssh）。

## 3. 关键数字（本轮复核实测）

| 项 | 复核读数 |
|---|---|
| A 对账表 | 16 行 / 15 硬复位 / 每行 12 字段；`host_state` UP 8 : OFF 7 |
| A 宿主 | `--list-boots` 4 次关机 12-11 23:58:02 / 12-12 23:58:27 / 12-13 23:29:38 / 12-14 23:29:18；`last -x` 4/4 `crash`；`NETDEV WATCHDOG` 在 H6/H8/H9/H10/H11 复现 |
| A 设备 | boot_id `49f3360c-428c-4b45-8cc9-e7d0d1c10fb2`、`btime 1797312738`、`uptime 1160.29 @13:51:38`、`journalctl -b 0` unclean=**0**、`--failed` 空；`CLEAN-STOP` 计 **129**（13:27 时 128）；fstrim.timer LAST `2026-12-14 00:44:38` |
| A 15 个死亡 boot | `/var/log/dmesg-<boot8>-*.txt` 全部各 1 件；probe `up=` 回落 12/12 与 TSV `up=` 逐字一致（含 R4 `00:10:49 up=20007`、E3 `00:44:56 up=2784`） |
| A 未计入的 unclean（P2 A-1） | 12-14 白天 10 处（12:17:01、13:32:45、13:38:23、14:53:37、15:10:23、15:15:25、15:24:24、15:31:34、15:36:06、18:35:23）对不上 12 条 12-14 CLEAN-STOP |
| B sha | `elden-hb.sh cc287290…`、`elden-hb.service eb63c003…`、`hub-tick.sh 789f452a…`、`hub-tick.service 6ce31aa9…`、`hub-tick.timer 881f9d7a…`（设备 = staging）；基线 `fd7193a2…`/`12bc85c6…`/`85b2a54e…`/`5e455a19…` 未变 |
| B 设备 | `is-active=active` `is-enabled=enabled`、`--failed` 空、`dmesg` 心跳 `up=1131/1141/1151`（10.005 s）、pstore console 心跳 **8** 条 + 末 3 行 `systemd-shutdown`、ABL img **20**（最新 `1797312697-49f3360c.img`）、`hub-tick.timer` active、`hub-tick.log` **23** 行 |
| C | `sha256sum -c SHA256SUMS` **8/8 OK**；env 6 行(5 环境) / methods 8 行(7 方法) / experiment 15 行(14 项，R0–R8) |
| D | extracted 464 件（tar 466 条）；120/120/221/1/1/1；`pm` 139 / `-3` 7；严格 token 命中 **0**；`observable-candidates.tsv` 20 行×8 字段；`total_status_files=90 nonzero=0`；`/proc/modules` 52；`/proc/kallsyms` 320578；宿主 `/sys/module` 1362 |
| 写面 | 3 件 `M`（mdss patches ×2 + versions/bot-review-sent-mids.tsv）经 mtime/内容归因 = 并行 mdss/camss 线（P2 S-1），A–D 白名单零越界 |

## 4. 复现命令

```bash
cd /home/xuqianhui/y700-elden
# 锚点：产物与写面
ls -la --time-style=full-iso reports/{reboot-r108-correlation,reboot-r108-instrument,limbus-rootcap-plan,limbus-evidence-r108}-2026*.md \
  out/reboot-r108-correlation out/reboot-r108-instrument out/limbus-rootcap out/limbus-r108 reports/artifacts/r108/*/receipt.md
timeout -k 5 60 git status --short ; timeout -k 5 30 git diff --stat
timeout -k 5 30 git diff -- versions/bot-review-sent-mids.tsv | head -20

# lane A（宿主只读）
awk -F'\t' 'NR>1{print NF}' out/reboot-r108-correlation/hard-reset-correlation.tsv | sort | uniq -c
timeout -k 5 60 journalctl --list-boots --no-pager | tail -6
timeout -k 5 30 last -x | head -12
for b in -4 -3 -2 -1; do timeout -k 5 120 journalctl -b $b -k --no-pager -o short-iso | grep -E 'usb 1-7: USB disconnect|NETDEV WATCHDOG'; done

# 设备只读（每次套：timeout -k 10 300 scripts/device-lock.sh -w 300 ssh -o BatchMode=yes root@192.168.7.1 '<cmd>'）
#   A: cat /proc/sys/kernel/random/boot_id; grep btime /proc/stat; cat /proc/uptime
#      journalctl -b 0 | grep -c "corrupted or uncleanly"; systemctl list-timers --all | grep -i fstrim
#      grep -c "^CLEAN-STOP" /root/powerlog.txt
#      grep -ao '^[0-9-]* [0-9:]* up=[0-9]*' /var/log/elden-probe/probe.log | awk '{split($3,a,"=");u=a[2]+0;if(u<prev-100)print prevline" -> "$0;prev=u;prevline=$0}'
#      for b in <15 个 death_boot8>; do ls /var/log/dmesg-$b-*.txt | wc -l; done
#   B: systemctl is-active elden-hb.service; systemctl is-enabled elden-hb.service; systemctl --failed --no-pager
#      dmesg | grep elden-hb | tail -3
#      f=$(ls -1t /var/log/pstore/*-console-pstore_blk-0|head -1); grep -ac 'elden-hb up=' "$f"; tail -3 "$f"
#      ls -1 /var/log/elden-abl/*.img | wc -l; ls -1t /var/log/elden-abl/*.img | head -2
#      sha256sum /usr/local/sbin/elden-hb.sh /etc/systemd/system/elden-hb.service \
#        /home/xuqianhui1001/.local/bin/hub-tick.sh /home/xuqianhui1001/.config/systemd/user/hub-tick.{service,timer}
#      sha256sum /etc/systemd/system/{elden-probe,pstore-catch,abl-dump}.service /usr/local/sbin/pstore-catch.sh
#      su -s /bin/sh xuqianhui1001 -c 'XDG_RUNTIME_DIR=/run/user/1001 systemctl --user is-active hub-tick.timer'
#      tail -5 /home/xuqianhui1001/.pi/hub-tick.log

# lane C
( cd out/android-root-20261119 && timeout -k 5 60 sha256sum -c SHA256SUMS )
wc -l out/limbus-rootcap/{env-inventory,methods-matrix,experiment-matrix}.tsv
sha256sum out/reboot-r108-instrument/staging/*

# lane D
find out/limbus-r108/extracted -type f | wc -l
timeout -k 5 30 tar tzf out/limbus-r108/sealing_reports.tar.gz | wc -l
wc -l out/limbus-r108/pm-list-packages*.txt out/limbus-r108/observable-candidates.tsv
grep -a -n 'total_status_files\|No such file' out/limbus-r108/step5-U6-tracerpid-cell.log out/limbus-r108/step4-U4-cell.log
grep -a -n '320578\|1362' out/limbus-r108/step4-U4-cell.log out/limbus-r108/step4-U4-host.log
grep -a -n 'lock\] acquired' out/limbus-r108/probe*-run.log
# 扩展名/键集/Root_Detection/msg 复算脚本见 reports/review-r108-20261215.md §7
```
