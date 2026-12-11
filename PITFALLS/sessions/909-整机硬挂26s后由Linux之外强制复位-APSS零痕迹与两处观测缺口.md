# #909 整机硬挂 ≈26 s 后由 Linux 之外强制复位：APSS 侧**注定零痕迹**，别拿「串口没 panic」当结论

- **日期**：2026-12-11 22:44:50（vk205 `7.4.0-rc6-debug-vk189-suspend-g06781135fc2d`，uptime 12 h 35 m）
- **现象（用户目视）**：平板侧通过 SSH 跑 pi agent 时，**屏幕亮着、图像静止、全部卡住**，约 26 s 后自动复位回来。
- **判据（照抄可用，三件一起才是这条）**：
  1. **没有一个「死点」标记**：串口 relay（`/var/log/elden-serial/ttyACM0.log`，本机在役 `elden-serial-logger`）
     在复位前后**通道活着**（同窗口有 getty 输出），但 `panic|Oops|BUG|watchdog bark` **0 行**；
     `journalctl -b -1` **0 条 shutdown 序列**；新 boot `btime` 与 `serial closed` 差 ~15 s ⇒ 复位窗口 ≈ 25 s。
  2. **死点两侧都能定到秒**：最后一次落盘的**用户态**痕迹（本例 = 设备侧 pi 会话文件 mtime `22:44:50`）
     与最后一条 journal（`22:44:47.463`）几乎同一秒；主机侧又有两个夹子把窗口卡死：
     NCM TX 队列 5 s 超时首次报在 `22:45:04.96`（⇒ 设备停止发数据不晚于 22:44:59）、
     `usb 1-7: USB disconnect` 在 **`22:45:16.54`（= SoC 真正复位）**。⇒ **硬挂 ≈26 s**，且 **USB/PHY 仍发 SOF**
     （主机到最后一刻才看到断开）⇒ 是 **AP 侧先死、外围电域后由固件复位**，不是整块电域瞬间掉电。
  3. **可观测性缺口（不核这两条，就没有资格说「查不到原因」）**：
     - `ramoops record_size=0`（只有 `console_size`/`pmsg_size` 各 2 MiB）⇒ panic 类连 dmesg 都不落盘；
     - `watchdog: NMI not fully supported` + **`watchdog: Hard watchdog permanently disabled`**
       ⇒ 全 CPU 硬挂既不 bark、也不留 backtrace；能复位整机的那一路**不在 Linux 里**（固件/PMIC 看门狗或安全监控）。
- **结论口径**：这类事件的「谁复位的」与「为什么挂」**不能由 APSS 日志回答**（同 #737 的实测）。能做的只有：
  ① 改 DTS 补 `ramoops record_size`（只救 panic/Oops，**救不了硬挂**，别把门装扮成「已能抓」）；
  ② 外部独立采集（DSP ramdump / 硬件采集器）；（3）可复现实验缩小范围（USB-C 插拔/静置对照，每循环记 `boot_id`）。
- **明确排除过的**（口径可复用）：OOM/thrash（内核 `out of memory|oom-kill|hung_task|blocked for more than` 0 命中）、
  热/电当场异常（死前 21 min 采样 70 %/4.310 V/41.3 °C/Charging，无 trip）、DSP 显式断言
  （`crash detected|PDM:|fatal error|Unhandled context|SSR` 0 命中，但**排不掉静默路径**）、仓库侧脚本原语
  （22:30–22:45 无 `device-ctl` 调用、无 droidloom apply）。
- **同族**：#737（ADSP 一停/一错就静默硬复位）、#855（cell teardown 伴随 abrupt、零标记）、#859（色带后整机复位，6 组对照 0 复现）。
  本条新增的**唯一定量**：硬挂时长 ≈26 s、同内核当天两次（另一次 uptime 99 s）。
- **PON 原因不是区分器（新，带控制组）**：重启后立刻读 ABL 日志（logfs / `UEFILOG1.TXT`，环形区保留 ~10 次开机，入口 `scripts/abl-log.sh`）：
  本次 `PM: Reset by PSHOLD / Reset Type: Hard Reset / PON by SYSOK`，而**今天的正常刷写重启也是同一组**
  （控制组 = 一次手动开关机：`Reset Type: Shutdown / PON by PWR key DEB`）。⇒ ① PSHOLD/Hard Reset **不能**用来判「abrupt」；
  ② 但它能**排掉供电面**（10 块 VBAT 3.9–4.4 V 全健康，无 UVLO/PON 故障），并证明复位是 **AP 子系统内部复位逻辑
  （TZ/AOP/固件侧狗 handler）硬拉低 PS_HOLD**，不是按键、不是掉电。⇒ 以后每次零标记复位后，**先 dd logfs 再重启**（每次重启冲掉一块）。
- **旁挂（不是死因，但要修）**：`iio-sensor-proxy` 以 ~50 Hz 往 journald 刷行（`journalctl --disk-usage` = 3 G）；
  同一 boot 内 `ydotoold virtual device` 重建 **262 次**（共 277 个 `/devices/virtual/input`）⇒ 输入面泄漏待查。
- **本轮已落地**：设备 `/etc/sysctl.d/99-evidence.conf` 改成 `watchdog_thresh=5` + `softlockup_all_cpu_backtrace=1`
  （阈值 20 s → 10 s，比 26 s 的固件复位早 16 s；回滚 = 清空该文件 + 改回 10/0）。
- **复位者的指向（新）**：ABL 日志每块有 `Hyp version: 1` 且加载了 **`pvmfw_b`** ⇒ **Gunyah/pKVM 在引导链里**；
  厂商 vendor_boot 的 DT 里有 `/hypervisor/qcom,gh-watchdog`，且 mainline `kodiak.dtsi` 把 APSS wdt 标为
  `status = "reserved"; /* Owned by Gunyah hyp */` ⇒ 拉低 PS_HOLD 的狗**很可能在 Hyp 侧**。⇒ **不要**去补 qcom_wdt 节点
  （两边抢狗），正确做法 = 把自己的检测器提到 hyp 复位之前（即上面那条）。
- 取证与排除全文：`reports/abrupt-reset-20261211-2244.md`（原始件 `reports/artifacts/abrupt-reset-20261211-2244/`）。
