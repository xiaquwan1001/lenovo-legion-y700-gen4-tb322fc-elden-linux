# 回执 — r121 lane B · ANDROID-ASLOT-ROOT（2026-12-17）

## 1. 结论

- **总体：FAIL**（目标「root Android `_a` 在线」未达成：a 槽起后落入 **recovery**，无 root shell，R1/R2 未执行）。
- **分项**：
  - 开工备份 / SHA256SUMS 8/8 / EDL 写前备份：**PASS**。
  - **N1 修正：PASS**——`fastboot --set-active=a` 搬 GUID 后实测 `boot_a.type=20117f86… ≠ abl_a.type=bd6928a1…`；
    `boot_a` 属性修为 `0x7f(active+successful+retry=7)`；`linux-gpt-apply` 写回读回（主 `f1ecf913…`/备 `7bf18d7f…`）与设备端 sha256 均一致。
  - a 槽起机：**走到 recovery（非回落 Linux）**——`qdl reset` 后 +35 s `adb devices`=`HA2EXB0E recovery`（`18d1:d001`）；
    但 recovery 的 adbd 无法 spawn shell（`shell_service.cpp:380 Could not set SELinux context for subprocess` → adbd SIGABRT），
    `getprop`/`/proc/cmdline`/`/tmp/recovery.log`/`su` 全部不可得；落 recovery 的原因**未证实**（疑似 H6b `/data` 挂载失败，未取证）。
  - 回退/收尾：**PASS**——按 pre 备份还原 LUN4 GPT（与 pre 逐字节一致 `0e112a0c…`/`75aeb89e…`）、刷回原厂 `vbmeta_a`/`init_boot_a`、
    清 `misc` 头 4 KiB；设备现 **Linux `_b` 在线**（`qbootctl -a=_b`，`androidboot.slot_suffix=_b`）。
- **残留**：`metadata` 整分区 sha 由 `df4843e3…` 变为 `a4a7b81a…`（a 槽 Android 启动期间由设备侧写入，非本 lane 主机写；头 8 KiB 未变；pre 无整分区备份故无法还原）。

## 2. 产物路径

- 报告：`reports/android-aslot-root-r121-20261217.md`
- 回执：`reports/artifacts/r121/ANDROID-ASLOT-ROOT/receipt.md`
- 脚本：`out/android-aslot-root-r121-20261217/{01-baseline-pre.sh,02-ksu-backup.sh,03-n1-setactive-flash-gpt.sh,04-recovery-capture.sh,05-recover-linux.sh,patch-boota-attr.py}`
- 原始日志：`reports/artifacts/android-r121-20261217/{baseline-pre.log,ksu-backup.log,n1-setactive-flash-gpt.log,recovery-capture.log,recover-linux.log,restore-verify.log}`
- 备份：`backup/android-aslot-root-r121-20261217/{pre,post-a-recovery,post-a-linux,final,restore}/**`
- EDL 写前备份：`backup/android-root-20261119/pre/20261217-114533/{vbmeta_a.bin,init_boot_a.bin,SHA256SUMS.txt}`
- N1 中间件/读回：`out/android-aslot-root-r121-20261217/n1-gpt/**`；还原件：`out/android-aslot-root-r121-20261217/restore/**`

## 3. 关键数字

- 套件校验：`out/android-root-20261119/SHA256SUMS` → **8/8 OK**（`vbmeta_a_root.img`=`5d93ba43…`、`init_boot_ksu.img`=`e30ce75d…`）。
- pre 基线：Linux `_b`，boot_id `c9325821-…`；LUN4 `boot_a=abl_a=77036cd4…`（a 非法）/`boot_b=20117f86…`、`abl_b=bd6928a1…`；
  pre GPT 主 `0e112a0c…`/备 `75aeb89e…`；`boot_a byte6=0x22`、`boot_b 0x7f`；`boot_a b428a31d…`、`boot_b d7265948…`、`vbmeta_a 55929c15…`、`init_boot_a e8206b81…`、`misc-head4k ad7facb2…`、`super-head512k 67ff7604…`。
- EDL 写前备份：`vbmeta_a=55929c15…`(65536 B)、`init_boot_a=e8206b81…`(8388608 B)。
- N1：`--set-active=a` → `current-slot: a`、`slot-retry-count:a 4→7`、`slot-unbootable:a=no`；
  EDL 现读 `boot_a.type=20117f86… ≠ abl_a.type=bd6928a1…`（equal=False）、`byte6 boot_a 0x3f`、`boot_b 0x7a`；
  补属性后 `boot_a 0x7f` / `boot_b 0x78`；写入件 `lun4-n1_main.bin=f1ecf913…`、`lun4-n1_backup.bin=7bf18d7f…`，读回与设备 sha **一致**；写前旧表 `5776b54e…`/`cfc8b147…`。
- 起 a：`qdl reset` → **+35 s** `adb devices`=`HA2EXB0E recovery`；recovery boot_id `a4232661-…`；
  pull 可得 `/default.prop`（ZUXOS 1.5.10.259，`ro.debuggable=0`、`ro.secure=1`）、`/proc/mounts`（无 `/data` `/metadata` `/system` 挂载）、`/etc/recovery.fstab`、`/sys/fs/selinux/enforce=1`；
  shell/exec-out 全部因 adbd SELinux context 失败并 SIGABRT。
- 回退：revert `vbmeta_a=55929c15…`、`init_boot_a=e8206b81…`；`--set-active=b`；pre GPT 写回读回一致 `e896ade2…`/`75aeb89e…`；
  清 `misc` 头 4 KiB → `ad7facb2…`（整 1 MiB `ca6dc3b6…`=pre）。
- 收尾：Linux `_b` 在线，boot_id `4168e773-…`，`androidboot.slot_suffix=_b`，`qbootctl -a=_b`（`_a 0/0/1`、`_b 1/1/1`）；
  final GPT 与 pre 逐字节一致；`boot_a=b428a31d…`、`boot_b=d7265948…`、`vbmeta_a=55929c15…`、`init_boot_a=e8206b81…`、`super-head512k=67ff7604…`；
  `metadata` 整分区 `df4843e3…→a4a7b81a…`（头 8 KiB `1ba82221…` 未变）；`systemctl --failed` 空。

## 4. 复现命令

```sh
cd /home/xuqianhui/y700-elden
# 0) 只读基线 + 套件校验
(cd out/android-root-20261119 && sha256sum -c SHA256SUMS)
timeout -k 10 180 bash scripts/device-lock.sh -w 1800 bash out/android-aslot-root-r121-20261217/01-baseline-pre.sh
# 1) 软进 fastboot + EDL 写前备份（active=b，reset 后自动回 Linux b）
timeout -k 10 600 bash scripts/device-lock.sh -w 1800 bash out/android-aslot-root-r121-20261217/02-ksu-backup.sh
# 2) N1（set-active=a 搬 GUID）+ 刷 vbmeta_a/init_boot_a + EDL 核 GUID + 补成功位 + 写回读回 + 起 a 观测 120s
timeout -k 15 900 bash scripts/device-lock.sh -w 1800 bash out/android-aslot-root-r121-20261217/03-n1-setactive-flash-gpt.sh
# 3)（若落 recovery）当场只读取证
timeout -k 10 300 bash scripts/device-lock.sh -w 1800 bash out/android-aslot-root-r121-20261217/04-recovery-capture.sh
# 4) 回退到开工态 Linux b（revert 分区 + set-active=b + 写回 pre GPT + 清 misc 头 4KiB）
timeout -k 15 900 bash scripts/device-lock.sh -w 1800 bash out/android-aslot-root-r121-20261217/05-recover-linux.sh
# 5) 回退后核对：qbootctl -a / slot-attr show / LUN4 GPT 与 pre cmp
```
