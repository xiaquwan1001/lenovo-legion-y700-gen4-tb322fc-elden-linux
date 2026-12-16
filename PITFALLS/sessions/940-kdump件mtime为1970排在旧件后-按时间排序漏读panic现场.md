# #940 kdump 落盘件 mtime 停在 1970（crash kernel 时钟未同步）⇒ 按时间排序会漏读 panic 现场，把内核 panic 误判成「APSS 零痕迹硬复位」

**日期**：2026-12-16（平板侧 agent 复判 12-15 夜间两次复位；主机侧复核归档）

## 事实

- 设备 `kdump` 在 crash kernel 里跑 makedumpfile，crash kernel 没做校时（RTC/系统时钟未同步）⇒ `/var/crash/dmesg-kdump-*.txt`
  与 `vmcore-kdump-*` 的 mtime 全是 **1970-01-29/30**（文件名里也是 `19700129T…`，来自 crash kernel 当前墙钟）。
- 而 `/var/crash/` 里还有 12-10 的旧件和 12-14 人工注入 panic 的件（文件名同为 1970，但大小/顺序不同）。前几轮调查用
  `ls -lt /var/crash | head` 或按「新增件」判断，结果 1970 件沉底 ⇒ 结论写成「kdump 已装载但 `/var/crash` 无新 dump / APSS 无 panic」。
- 实际两份现场在盘上：`dmesg-kdump-19700129T003925Z.txt`（uptime 20010 s ↔ 12-15 00:10 boot）与
  `dmesg-kdump-19700130T002647Z.txt`（uptime 5745 s ↔ 12-15 23:58 boot），栈完全相同（THP 首次清零触碰 ADSP remote heap → external abort）。
- 另外 `panic=15` 自动重启后外观与「硬复位」一致（powerlog 无 CLEAN-STOP、ABL `PM: Reset by PSHOLD` + `Hard Reset` 与计划重启同形），
  只看这些二值会把它归到「固件/PS_HOLD 硬复位」。

## 判据 / 纪律

- 查 kdump 新件：**不要按 mtime 取最新**；逐个 `dmesg-kdump-*.txt` 读其中 uptime 与 `Comm:`（或对 vmcore 取 `CRASHTIME`/boot_id），
  与 `journalctl --list-boots`/`btime` 对账。命令例：
  ```sh
  for f in /var/crash/dmesg-kdump-*.txt; do
    printf '%s  ' "$f"; grep -a -m1 'Internal error' "$f"
  done
  ```
- 正常时钟恢复后文件名/mtime 才可信；`makedumpfile --dump-dmesg` 的 shell 日志（`.dmesg-*.log` / `.meta`）也同属 crash kernel 时钟。
- 「无 CLEAN-STOP / ABL PSHOLD / pstore 空」只能排除用户态干净关机，**不能**排除内核 panic（panic 后 `reboot -f` 仍走固件硬复位）。

**指针**：`reports/abrupt-reset-adsp-remote-heap-thp-20261216.md` · `TASKS/next/T134.md`（2026-12-16 节） · `TASKS/next/T137.md` · `PITFALLS #926/#929`
