# 串口 / ramoops 取证通道 — 盘点 + 落地（2026-12-19）

> 目的：为「hexagonrpcd attach 硬崩面 #692」及 panic 取证做前置——确认/补齐串口、pstore(ramoops)、kdump 三条通道。
> 边界：**没有** enable/start/unmask `hexagonrpcd*` / `elden-sensorspd`，**没有**重启/挂起/刷 boot/GPT/EDL/fastboot。
> 设备：`root@192.168.7.1` @ `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（SSH 经 USB-NCM）。
> 原始证据：`reports/artifacts/forensic-channel-20261219/`。产线工具：`forensic/scripts/forensic-channel.sh`（本轮新增）。
> 设备时钟比宿主慢约 25 min（本次实测：host 21:45 时 device 报 21:20）——**对时一律用内核 uptime + 宿主 `serial open/closed` 时间戳**。

## 0. 一页读数（结论先行）

| 通道 | 状态 | 判据读数（本轮实测） |
|---|---|---|
| **宿主串口 logger** | ✅ 已通（早已在役，本轮只验证+补工作流） | `elden-serial-logger.service` enabled/active 6 h；`serial-fanout.sh` + `cat /dev/ttyACM0`；日志 `/var/log/elden-serial/ttyACM0.log` 1.28 MB 新鲜；doctor §49 **13/13 ok**；`--arm` 端到端 token 命中 |
| **pstore/blk（UFS `pstoreblk`）** | ✅ 已通（跨复位 console+pmsg 绿；panic 仍红，由 kdump 接替） | backend `attached /dev/disk/by-partlabel/pstoreblk (8388608)`；`/sys/fs/pstore` 挂载 rw；`/var/log/pstore` 3 份归档；`printf token > /dev/pmsg0` → `dd pstoreblk` 读回 **3 个 token** |
| **kdump（panic→崩溃内核→落盘）** | ✅ 已装载（**本轮补上缺失的 `makedumpfile`**） | `kexec_crash_loaded=1`；`crash_size=805306368` B（cmdline `crashkernel=640M`）；`/var/lib/kdump` Image 65 364 480 B + initrd 1 052 305 B；`makedumpfile=/usr/bin/makedumpfile`；`/var/crash` 在位；`--failed=0` |
| **ramoops（DT reserved-memory @0xc2000000）** | ⛔ **按设计禁用**（不启用、无补丁） | DT `status="disabled"`；`CONFIG_PSTORE_RAM=y` 在；硬件事实 = 该 4 MiB 物理区跨复位 **34.1 % 字节被改坏**（`ramoops-panic-20261214.md`）⇒ 判「不值得动 DT/config」 |
| 需要 DT/config 改动？ | **不需要** | 配置已到位（`PSTORE=y/ZONE=m/BLK=m`、`KEXEC_FILE=y`、`PANIC_ON_OOPS=y`、ramoops 节点已被禁）——缺的只是设备侧用户态件（已补 makedumpfile） |

**★ 顺带发现（改结论的事）**：`reports/device-capability-restore-20261219.md` §3 的「当前无有效崩溃日志」**不成立**——
21:23 事故的现场**两条通道都采到了**（串口切片 + pstore console 归档），内容指向 **ADSP（传感器 DSP）`qsh_process`/`sns_registry_4` fatal crash**，**不是 APSS 内核 panic/oops**。详见 §4。

## 1. 只读盘点（现态原读数）

```
# 设备 cmdline（截）
console=ttyGS0,115200 console=tty0 loglevel=8 ignore_loglevel printk.devkmsg=on panic=15 ... crashkernel=640M
# ↑ 无 log_buf_len= 项（默认）；console 指向 ttyGS0（USB gadget）+ tty0
# /proc/device-tree/reserved-memory/ramoops@c2000000
reg=0xc2000000 0x400000  record-size=0x100000  console-size=0x200000  pmsg-size=0x100000  no-map  status="disabled"
# /sys/fs/pstore  挂载 none pstore rw,nosuid,nodev,noexec,relatime；文件 0 个（开机已归档并 unlink）
# /var/log/pstore 3 份：20261217-235541 (234345 B) / 20261219-190853 (85767 B) / 20261219-210002 (127818 B, 1395 行)
# dmesg
pstore_zone: registered pstore_blk as backend for kmsg(Oops,panic_write) pmsg console
pstore_blk: attached /dev/disk/by-partlabel/pstoreblk (8388608) (no dedicated panic_write!)
# /proc/config.gz
CONFIG_PSTORE=y  CONFIG_PSTORE_RAM=y  CONFIG_PSTORE_COMPRESS=y  CONFIG_PSTORE_CONSOLE=y  CONFIG_PSTORE_PMSG=y
CONFIG_PSTORE_ZONE=m  CONFIG_PSTORE_BLK=m  CONFIG_PSTORE_BLK_KMSG_SIZE=256  _PMSG_SIZE=1024  _CONSOLE_SIZE=2048
CONFIG_PANIC_ON_OOPS=y  CONFIG_MAGIC_SYSRQ=y  CONFIG_KEXEC_FILE=y  # CONFIG_KEXEC is not set
# 服务
pstore-catch enabled(oneshot) / kdump-load enabled(oneshot) / elden-sensorspd **disabled** / systemctl --failed = 0
# 串口（宿主侧）
/dev/ttyACM0 -> usb-Lenovo_TB322FC_mainline_HA2EXB0E-if02（设备 console 口；if04 = ttyACM1）
设备侧 /dev/ttyGS0 在；/sys/class/tty/console/active = "ttyGS0 tty0"
```

**缺口（盘点得到的）**：① 没有「起窗口 → 切窗口」的固定入口（唯一缺的服务缺口，本轮补 `forensic/scripts/forensic-channel.sh`）；
② **kdump 落盘链断一环**：设备上 `/usr/bin/makedumpfile` **不在**（`kdump-load.sh --status` 报 `makedumpfile: 缺`、`落盘目录: 缺`）
⇒ panic 后 initrd 会走 `ERROR: /usr/bin/makedumpfile 不在根上`，只留 `.init-*.log`，拿不到 dmesg/vmcore。本轮已装包补齐（§2）。
③ ramoops 不是缺口（设计上已由 pstore/blk + kdump 取代）。

## 2. 本轮落地（设备写 + 可回退）

| 动作 | 读数 / 验证 | 回退路径 |
|---|---|---|
| 新增 `forensic/scripts/forensic-channel.sh`（`--check` / `--arm <label>` / `--collect <label>`） | `bash -n` OK；`--check` → **VERDICT: PASS**；`--arm`/`--collect` 自测落地（§3） | `rm forensic/scripts/forensic-channel.sh`（纯新增，无调用点） |
| 设备装包 `apt-get install -y makedumpfile`（连带 `crash 9.0.3+~16.3-1`） | 1:1.8.0-1（138 kB，走宿主代理 192.168.7.9:7890）；`/usr/bin/makedumpfile` 在；`--status` 复跑 `makedumpfile: /usr/bin/makedumpfile`、`落盘目录: /var/crash` | `apt-get remove -y makedumpfile crash`（无法解析时 `--fix-broken`） |
| `mkdir -p /var/crash`（0755） | `ls -ld` 在；`--status` 落盘目录不再「缺」；`--failed=0` 未变 | `rmdir /var/crash`（空目录） |
| pmsg 写读自检（`printf token > /dev/pmsg0` ×3） | UFS 分区 `dd` 读回 3 个 token（§3）；**残留**：pmsg zone 里躺着 3×26 B 自检记录，下次开机 `pstore-catch` 会归档成 `*-pmsg-pstore_blk-0` 并 unlink——**会看到它，不是崩溃证据**（token 前缀 `elden-pstore-probe-`） | 下次开机归档后 `rm /sys/fs/pstore/pmsg-pstore_blk-0` 即 erase（或留它自灭） |
| 探测中曾 `umount /sys/fs/pstore` 做重挂测试 | 已 `mount -t pstore pstore /sys/fs/pstore` 并 `remount,nosuid,nodev,noexec` 复原；`findmnt` 现 = `rw,nosuid,nodev,noexec,relatime`（与改前逐字一致）；pstore 是视图 fs，不丢数据 | 无需回退（状态已复原） |

> 设备侧**未改**：boot 分区/GPT/dtbo/vbmeta/内核 cmdline、任何 service 的 enable/start 状态、任何 `hexagonrpcd*` / `elden-sensorspd`。

## 3. 判据：怎么证明每条通道「已通」（全部可复现）

### 3.1 串口（宿主常驻 logger）

```bash
bash scripts/doctor/49-serial-evidence.sh            # 期望：A1..A5 全 ok（实测 13/13）
systemctl is-active elden-serial-logger              # active
tail -c 2000 /var/log/elden-serial/ttyACM0.log       # 有内核行（[  …][T…] ...）
grep -cE '^\[[ ]*0\.000000\]|Linux version [0-9]' /var/log/elden-serial/ttyACM0.log   # 跨过启动 ⇒ >0
# 端到端（设备写一行内核日志，看它是否从 console 送到宿主日志）
forensic/scripts/forensic-channel.sh --arm selftest-20261219  # 实测 token 命中（切片 72 B，含 token 行）
```
实测输出（`reports/artifacts/forensic-channel-20261219/{check,arm2,collect2}.log`）：

```
  [ok]   serial: elden-serial-logger.service active
  [ok]   serial: 日志新鲜 …/ttyACM0.log (1283462 B, 26s 前)  [ok] serial-fanout.sh 进程在
  [ok]   serial: 最近一次开流之后采到过内核启动头
[arm] label=selftest2-20261219 token=elden-forensic-arm-selftest2-20261219-1797688473
serial_slice_bytes=72  serial_arm_token_hits=1  serial_panic_hits=0  serial_boot_headers=0
```

### 3.2 pstore/blk（UFS `pstoreblk` 8 MiB）

```bash
# a) backend 挂上了 + 归档在长（只读）
forensic/scripts/forensic-channel.sh --check
#   实测：[ok] pstore: 挂载 ok / backend=/dev/disk/by-partlabel/pstoreblk / attached 命中 1 次 / 归档 3 份
# b) 写路径实测（同 boot 内不重启 ⇒ 不看 /sys/fs/pstore，直读分区字节）
ssh $TAB 'printf %s elden-pstore-probe-$(date +%s) > /dev/pmsg0;
          dd if=/dev/disk/by-partlabel/pstoreblk bs=1M count=8 iflag=fullblock 2>/dev/null |
            grep -ao "elden-pstore-probe-[0-9]*" | sort -u'
#   实测输出了 1797686542 / 1797686619 / 1797686692 三个 token（分区 8 MiB 非零字节 2 097 243）
# c) 跨复位读回（历史实测，真源 = reports/pstore-blk-partition-20261214.md §0）
#   pmsg: 写 mark → systemctl reboot ⇒ /sys/fs/dmesg-pmsg-pstore_blk-0 逐字一致
#   console: 每次开机导出上一 boot console（218 KiB~234 KiB），落 /var/log/pstore/
```

判据 caveat（实测得到的机制）：`/sys/fs/pstore` 的**文件清单是挂载时列举的**（`fill_super` → recovery），
同一 boot 里往 `/dev/pmsg0` 写**不会**立刻在 `/sys/fs/pstore` 显形（实测写了 3 次、重挂 0 文件；
分区字节 `dd` 能读到）⇒ 同 boot 自检请用 `dd` 判据，别用 `ls /sys/fs/pstore` 误判「写不进去」。

### 3.3 kdump（panic 现场落盘）

```bash
IMAGE=out/kernel-r102/obj/arch/arm64/boot/Image forensic/scripts/kdump-load.sh --status
```
实测（`reports/artifacts/forensic-channel-20261219/kdump-status.txt`）：

```
crashkernel 预留: 805306368 B  (cmdline: 1 项)    崩溃内核已装载: 1
/var/lib/kdump/Image-7.4.0-…-g0c176e8fd5eb (65364480) + initrd-kdump.cpio.gz (1052305)
makedumpfile: /usr/bin/makedumpfile      落盘目录: /var/crash      已有 dump 件: 0 个（本 boot 无 panic，正常）
```

**未做的**：`echo c > /proc/sysrq-trigger` 真注入 panic 验落盘 = **重启级动作**，本轮明文禁止 ⇒ 属「需用户批准窗口」。
（历史实测判据真源 = `reports/kdump-panic-capture-20261214.md`：dmesg 227 877~228 862 B / vmcore 189 661 128 B。）

### 3.4 ramoops（按设计禁用，不建通道）

- DT 节点在、`status="disabled"`、`CONFIG_PSTORE_RAM=y`——**本项无改动、无补丁草案**。
- 依据（实测，已在库）：`reports/ramoops-panic-20261214.md` —— 该 4 MiB 物理区跨复位 **44 723 / 131 072 B 错（34.1 %）、57 506 bit 错、首坏字节偏移 1**；
  每次复位都是 ABL 冷启动（`ddr_init=1 cold boot`）⇒ ramoops 物理区不保内容；跨复位持久取证已改由 UFS `pstoreblk` 承担。
- 若将来要「panic 时刻的原生 ramoops 记录」：要么自研 UFS `panic_write`（上游没有，工程量级），要么保持现况走 kdump。
  **结论：不写 boot_b、不动 DT/config。**

## 4. ★ 21:23 事故现场：证据其实已采到（改报告 §3 的结论）

`reports/device-capability-restore-20261219.md` §3 写「当前无有效崩溃日志」——按本轮只读复核，**应为「已采到，且不是 APSS panic」**：

1. **宿主串口日志**（`/var/log/elden-serial/ttyACM0.log` 行 12220–12760，切片已固化到
   `reports/artifacts/forensic-channel-20261219/incident-2123-serial-slice.log`，541 行）：
   ```
   [ 7071.367466][T114515] PDM: service 'qsh_process' crash: 'EX:qsh_process:0x4:sns_registry_4:0x74:PC=0xb228cdf8:LR=0'
   [ 7071.380183][  T131] qcom_q6v5_pas 6800000.remoteproc: fatal error received: err_qdi.c:1215:EX:qsh_process:…PC=0xb228cdf8:LR=0xb20bc958
   [ 7071.380249][  T131] remoteproc remoteproc0: crash detected in adsp: type fatal error
   [ 7071.380368][T162730] remoteproc0: handling crash #1 in adsp
   [ 7071.380385][T162730] remoteproc remoteproc0: recovering adsp
   [ 7071.384561] ucsi_glink …: failed to send UCSI write request: -5   ← USB/glink 开始掉
   ===== serial closed /dev/ttyACM0 (rc=0) 2026-12-19T21:24:37+08:00 =====
   ===== serial open  /dev/ttyACM0       2026-12-19T21:25:18+08:00 =====  → 内核启动头
   ```
   **全段 `Kernel panic` / `Unable to handle` / `Oops` 命中 0**（唯一 `grep -iE 'panic|oops'` 命中是
   `pstore_zone: registered … kmsg(Oops,panic_write)` 这条注册行，假阳性）；无 `systemd-shutdown` 行 ⇒ abrupt 类复位。
2. **设备 pstore/blk 跨复位 console 归档**（UFS 持久，不依赖宿主）：`/var/log/pstore/20261219-210002-console-pstore_blk-0`
   （127 818 B / 1395 行；副本 `…/device-2123-console-pstore_blk-0.txt`）尾段与串口逐行一致，止于 uptime 7071.44。
   （device 时钟 21:00 = host 21:25 的启动 ⇒ 这份归档的**上一 boot** 就是出事那次 boot。）
3. **`journalctl -b -1`** 尾部只有 sshd 会话、无 panic 行；但 21:23:18–21:23:39 记到 `elden-sensorspd.service` 三次启动失败：
   `/usr/local/bin/hexagonrpcd-patched: error while loading shared libraries: libhexagonrpc.so.0.5: cannot open shared object file`
   → `start-limit-hit`（与 `device-capability-restore` §3「已部署 libhexagonrpc.so.0.5」**对不上**，留给 #692 调查核）。
4. 事故 13 s 前（uptime 7061.6 s）仍是常规 `invalid ipcrouter packet`；ADSP fatal error 发生在 `serial closed` 前 ~1 s。
   ⇒ **归因方向**：ADSP 侧 `qsh_process`/`sns_registry_4` 硬崩（PC=0xb228cdf8）把 glink/USB 带下去 ⇒ 宿主看到 SSH 断；
   不是 APSS 内核 panic（所以 kdump/pstore kmsg 无 dump 件是**一致的**，不是通道失灵）。

## 5. 固定流程：下次复现「先起记录再操作」

> 前提：串口 logger 已 enabled 常驻（宿主重启自恢复）。**不需要**再手工 `cat /dev/ttyACM0`（会分食端口、且非 dialout 不可读）。
> 需要交互式敲串口时只用 `device/scripts/serial-console.sh`（tail/send/attach，它会先停 logger 再独占、用完恢复）。

```bash
# 0) 窗口前门（只读；期望 VERDICT: PASS）
forensic/scripts/forensic-channel.sh --check

# 1) 起窗口（★做风险操作前必跑：写一行内核标记做端到端实证 + 记宿主日志 offset）
forensic/scripts/forensic-channel.sh --arm sensorspd-r1
#    → out/forensics/sensorspd-r1.arm（label/armed_at/offset/token）

# 2) 做那件风险操作（设备写一律在 device-lock 内、fastboot 类命令逐条跑）
device/scripts/device-lock.sh ssh root@192.168.7.1 'systemctl start elden-sensorspd'   # ← 仅在用户裁定的窗口里

# 3) 出事/复现后切窗口（事后必跑）
forensic/scripts/forensic-channel.sh --collect sensorspd-r1
#    → out/forensics/sensorspd-r1/{serial-slice.log,device-state.txt,
#                                  device-last-console-pstore.txt,summary.txt}

# 4) 读判据
cat   out/forensics/sensorspd-r1/summary.txt
grep -niE 'panic|Oops|Unable to handle|qsh_process|crash detected|remoteproc' \
      out/forensics/sensorspd-r1/serial-slice.log | tail -30
ls -la out/forensics/sensorspd-r1/   # 设备侧 /var/log/pstore、/var/crash、kexec 读数都在 device-state.txt
```

判读约定（写在脚本里）：
- 复位若真发生：`serial-slice.log` 里应有 `serial closed` → `serial open` + 新内核启动头；`device-last-console-pstore.txt` 给的是**上一 boot** console（跨复位 UFS 归档）。
- `serial_panic_hits=0` 且 `/var/crash` 无新 `dmesg-kdump-*` ⇒ **不是 APSS panic**（看 ADSP/remoteproc 行、看 `serial closed` 前最后 30 行）。
- 若是 APSS panic：`/var/crash/dmesg-kdump-<ts>.txt`（+ `vmcore-kdump-<ts>`）应出现，`device-state.txt` 的 `-- /var/crash` 段会列到。
- 宿主日志按 `hourly/maxsize 100M/copytruncate/rotate 4` 轮转；跨过轮转时 `--collect` 会写 `### NOTE: 已轮转` 并把当前文件全文收进切片（旧内容在 `.1`）。

## 6. 未通项 / 需上机或用户操作

1. **kdump panic 真落盘**：需 `echo c > /proc/sysrq-trigger`（重启级，46 s 回来）——**本轮禁做**，需用户批准窗口；装载与落盘链已就绪（`loaded=1` / `makedumpfile` 在 / `/var/crash` 在）。
2. **ramoops**：不启用（物理区不可靠）；若用户坚持要 ramoops，需自研 UFS `panic_write`（新工作量，不在本单）。
3. **pstore/blk panic 记录**：机制红（`psblk_generic_blk_write` 在 IRQs-off 时 `-EBUSY`）；已被 kdump 接替，不重复投入。
4. **传感器复现本身**：不在本单（`elden-sensorspd` / `elden-sensorproxy-sync` 保持 disabled；复启前须过 §5 流程 + 用户裁决）。
5. **SSOT 指针**：本报告需由总管从 `TASKS/`（T134/#692 相关行）或 `DEVICE/` 链到（子代理不写 SSOT）。
   `forensic/scripts/forensic-channel.sh` 未挂 check-doctor 门（当前 `--fast` FAIL=0 WARN=1 为既有项）。

## 7. 改动文件 / git 状态

- 新增：`forensic/scripts/forensic-channel.sh`（可执行，+x）；`forensic/reports/forensic-channel-serial-ramoops-20261219.md`；`reports/artifacts/forensic-channel-20261219/*`（18 件：盘点/自检/事故现场）。
- 忽略区：`out/forensics/{selftest,selftest2}-20261219*`（`out/*` 在 `.gitignore`）。
- 设备侧持久改动（不在仓库 diff）：`apt-get install makedumpfile`(+`crash`)、`mkdir /var/crash`、pstoreblk pmsg 区 3 条自检记录、2 行 `/dev/kmsg` 标记。
- **未 commit**（留给总管收口 + 补 SSOT 指针）。

## 8. 复现 / 回退速查

```bash
# 复核本轮结论（只读）
forensic/scripts/forensic-channel.sh --check
bash scripts/doctor/49-serial-evidence.sh | tail -14
IMAGE=out/kernel-r102/obj/arch/arm64/boot/Image forensic/scripts/kdump-load.sh --status
# 回退设备侧改动
ssh $TAB 'apt-get remove -y makedumpfile crash; rmdir /var/crash 2>/dev/null; rmdir /var/crash'
ssh $TAB 'rm -f /sys/fs/pstore/pmsg-pstore_blk-0'   # 下次开机归档后再删（erase）
# 回退仓库侧
rm forensic/scripts/forensic-channel.sh forensic/reports/forensic-channel-serial-ramoops-20261219.md
```
