# r127 lane D · ANDROID-BOOT-RECOVERY 回执

## 1. 结论（一行）

a 槽 r121 确认跑的是**原厂 `recovery.img` ramdisk**（`prop.default`/`recovery.fstab` sha 与解包件逐字节相同）；recovery `adb shell` 在 user build 上是**结构性死路**（机上策略缺 `adbd self:process setcurrent`，`selinux_setprocattr("current")` 第一步 EACCES → `shell_service.cpp:380` LOG(FATAL)），而落 recovery 不是 BCB 污染也不是 retry 被消费的失败重启（`slot-retry-count:a` 起机后仍 =7），最可能是 `fastboot --set-active=a` 触发的 ABL 走 recovery 路径；下一步首选 = 起机后 `adb reboot edl` + EDL 只读 `misc` 头 4 KiB/`logfs` seg0 一次性判 G1/G2。

## 2. 产物（绝对路径）

- 报告：`/home/xuqianhui/y700-elden/reports/android-boot-recovery-r127-20261217.md`
- 日志：
  - `/home/xuqianhui/y700-elden/reports/artifacts/r127/ANDROID-BOOT-RECOVERY/01-unpack.log`
  - `/home/xuqianhui/y700-elden/reports/artifacts/r127/ANDROID-BOOT-RECOVERY/02-sepol-probe.log`
  - `/home/xuqianhui/y700-elden/reports/artifacts/r127/ANDROID-BOOT-RECOVERY/03-r121-consistency.log`
  - `/home/xuqianhui/y700-elden/reports/artifacts/r127/ANDROID-BOOT-RECOVERY/receipt.md`（本件）
- 解包/探针（`/home/xuqianhui/y700-elden/out/android-boot-r127-20261217/`）：
  - `unpack_images.py`、`unpack/{headers.txt,recovery_stock.ramdisk.cpio,init_boot_stock.ramdisk.cpio,init_boot_ksu.ramdisk.cpio,vendor_boot_stock.ramdisk.cpio}`
  - `x/recovery_stock/`（490 项）、`x/init_boot_stock/`（18 项）、`x/init_boot_ksu/`（20 项）、`x/vendor_boot_stock/`（1 项）
  - `sepol_probe.c`、`sepol_probe`（ELF，宿主 libsepol 3.9 静态库）

## 3. 关键数字 + 复现命令

| 数字/结论 | 值 | 复现命令 |
|---|---|---|
| 拉回 `/default.prop` == recovery ramdisk `prop.default` | `62208f81c84e08c3b0528e3f27d6fb3742c944077043abfe8c61599e999f010c` | `sha256sum out/android-boot-r127-20261217/x/recovery_stock/prop.default backup/android-aslot-root-r121-20261217/post-a-recovery/pull/_default.prop` |
| 拉回 `/etc/recovery.fstab` == ramdisk `system/etc/recovery.fstab` | `f33724894d7814c0dc8837a10418feebb235a0d6ec7bbe20ddbe68f0e894bec6`（3 件同 sha） | 同 `03-r121-consistency.log` §[1] |
| recovery.img 结构 | `kernel_size=0 ramdisk_size=16034315` @0x1000 → 35069184 B cpio | `python3 out/android-boot-r127-20261217/unpack_images.py` |
| 机上 recovery 策略 | vers=30, mls=1, types=3575, classes=106, avtab 76908 条 | `./out/android-boot-r127-20261217/sepol_probe out/android-boot-r127-20261217/x/recovery_stock/sepolicy adbd adbd process` |
| `adbd→adbd:process` | 无 `setcurrent`、无 `dyntransition` | 同上（输出 12 个权限名） |
| `adbd→shell:process` | 有 `dyntransition/transition`（recovery_only 已编入） | 同上（把 tgt 换 `shell`） |
| `adbd→su:process` | NO allow | 同上（把 tgt 换 `su`） |
| 失败根因行 | `shell_service.cpp:380` LOG(FATAL)；内核 `hooks.c:6517` SETCURRENT | AOSP android15-release / GKI android15-6.6 源码（fetch 命令见下） |
| 9 次 shell 尝试 | 195 B × 9，pid 484…516 递增（adbd 子进程 abort） | `03-r121-consistency.log` §[6] |
| retry 未消费 | 起机后 `slot-retry-count:a: 7`、`slot-unbootable:a: no` | `grep -n "slot-" reports/artifacts/android-r121-20261217/{n1-setactive-flash-gpt,recover-linux}.log` |
| `+35 s` 到 recovery | `n1-setactive-flash-gpt.log:151`（`11:50:23`） | `sed -n 151p` |
| `/proc/mounts` 行数 | 17 行，无 `/data` `/metadata` `/system` `/vendor` | `03-r121-consistency.log` §[4] |
| 解包/编译/探针 | 无网络（除 AOSP 源抓取） | `python3 out/android-boot-r127-20261217/unpack_images.py`；`gcc -O2 -o out/android-boot-r127-20261217/sepol_probe out/android-boot-r127-20261217/sepol_probe.c /usr/lib/x86_64-linux-gnu/libsepol.a` |
| AOSP 源抓取（代理） | 3 个文件 | `http_proxy=http://127.0.0.1:7890 curl -sS "https://android.googlesource.com/platform/system/sepolicy/+/refs/heads/android15-release/private/adbd.te?format=TEXT" \| base64 -d`；同法取 `packages/modules/adb/+/…/daemon/shell_service.cpp`、`kernel/common/+/refs/heads/android15-6.6/security/selinux/hooks.c`、`system/sepolicy/+/…/Android.bp` |

## 4. 未决 + 待裁

1. **G1/G2/G3 未判**：ABL 为什么选 `recovery_a`（`--set-active` 触发 / init 失败 panic 后回落 / ABL 切换确认路径）。r121 的 BCB 与 logfs seg0 都没拿到（`adb reboot bootloader` 覆盖 + shell 不可用）。**待裁**：下一设备窗批不批 E-A（`--set-active=a` + EDL 只读 misc/logfs；写面 = GPT attr + 可选 `flash misc` 4 KiB 零）。
2. **`adb reboot edl` 在 recovery 是否可用**未知（r121 只验证过 `adb reboot bootloader` 可用；adbd uid 2000 下 reboot 服务为何能成也未解释——若它靠 `sys.powerctl`/init 属正常，`reboot edl` 可能被同一路径支持也可能不支持）。若不支持 ⇒ A4 的 EDL 读要改为「先 `adb reboot bootloader` 后立刻 `fastboot oem edl`，接受 BCB 被覆盖（`bootonce-bootloader`）只读 logfs seg0」，或**需人按键**进 BL/EDL。
3. **E-D（H6b，写 userdata/metadata）** 需父会话明确批准 + 人按键（H57/E2 边界）；且 `userdata` 无全分区备份（不可逆），批准文本须写明接受格式化。
4. **「改 `recovery_a` ramdisk 造 shell」路线**只在降级节登记，未设计（要过 `vbmeta_a` 的 recovery chain descriptor `8fcb864f`，属新写面）。
5. r110 报告 §0.1 的 GUID 错行仍在（白名单外未改）；建议父会话台账收口时改。
6. 本 lane 零设备动作、零 git commit/push、未改 TASKS/INDEX/PITFALLS/versions/AGENTS.md；工作区新增只在本 lane 白名单三处。
