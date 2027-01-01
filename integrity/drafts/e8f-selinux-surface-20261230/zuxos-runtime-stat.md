# ZUXOS（a 槽 stock 15.10.259）SELinux 文件面**运行态**实测：`stat(/sys/fs/selinux/{load,enforce})` 时间戳 — 2026-12-30

- 目的：闭合 `integrity/reports/limbus-droidloom-e8f-host-20261230.md` §4 P0-1 —— ZUXOS 为何不触发 20059（静态判定块 `0x9734c–0x97740` 的唯一干净出口要求 `load`/`enforce` stat 成功、`st_atime_nsec==st_mtime_nsec`、`st_atime≤2`）。
- 方式：设备窗 `device/scripts/slot-switch.sh a --reboot` → adb（`HA2EXB0E`）**只读** `stat`/`ls`/`cat` → `slot-switch.sh b --reboot` 回 Linux `_b`。零配置写、未 launch Limbus。证据：`integrity/evidence/zuxos-selinux-stat-20261230/raw/`。
- 设备/系统：ZUXOS `Lenovo/TB322FC_PRC/TB322FC:16/BQ2A.250610.001-BP2A.250605.031.A3/ZUXOS_1.5.10.259_260611_PRC:user/release-keys`；kernel `6.6.118-android15-8-g350f378eb496-ab14943902-4k`；`ro.boot.slot_suffix=_a`。

## 0. 数字结论

| 项 | ZUXOS 运行态读数 | 证据文件 |
|---|---|---|
| `/sys/fs/selinux` 挂载 | `selinuxfs /sys/fs/selinux selinuxfs rw,relatime 0 0`；`getenforce=Enforcing`；`cat /sys/fs/selinux/enforce`=`1` | `raw/selinux_mounts.txt`、`getenforce.txt`、`selinux_enforce.txt` |
| `stat("/sys/fs/selinux/load")` | **rc=0**；`mode=0600 root:root`、inode 3、size 0；`Access=Modify=Change = 1970-01-01 08:00:00.267999999 +0800`（UTC epoch **sec=0, nsec=267,999,999**） | `raw/stat_load.txt`、`stat_ld_proc.txt`、`ls_l_fulltime_load.txt` |
| `stat("/sys/fs/selinux/enforce")` | **rc=0**；`mode=0644 root:root`、inode 4；同时间戳 `1970-01-01 08:00:00.267999999 +0800`（**sec=0, nsec=267,999,999**） | `raw/stat_enforce.txt`、`stat_L_enforce.txt` |
| `stat("/sys/fs/selinux")` | rc=0 dir；`Access=2026-06-11 05:15:02.531999999 +0800`，`Modify=Change=1970-01-01 08:00:00.267999999 +0800` | `raw/stat_sys_selinux.txt` |
| `/selinux_version` | **ENOENT**（`stat` rc=1、`ls -ld` rc=1） | `raw/stat_selinux_ver.txt`、`ls_ld_selinux_ver.txt` |
| `read("/sys/fs/selinux/load")`（shell uid） | Permission denied（mode 0600，普通 adb shell 读不到） | `raw/read_load_od.txt` |
| 切回 Linux | `device-ctl who` 在线（Linux）`_b`，新 boot_id `80558b2c-c7d4-49a3-a333-2b45193de9b7`，uptime 30 s；屏态 `drm_dpms=Off bl_power=4 fb_blank=4` | `raw/who-after.txt`、`after-linux-bootid.txt`、`restore/screen-teardown-zuxos-selinux-stat.txt` |

## 1. 直接对应 1.122.0 判定链（`0x9734c–0x97740`）

- `stat(load)` 成功（不是 `0x9f784` 的 `w23=-1`）；
- `st_atime_nsec (267,999,999) == st_mtime_nsec (267,999,999)`（不触发 `0x9f790` 的 `w23=1`）；
- `st_atime_sec = 0`，不在 `[3, 86400]`（不触发 `0x976c8` 的 `w23=2`）→ 进入 `stat(enforce)`；
- `stat(enforce)` 成功且 `st_atime_sec = 0 ≤ 2` → **命中唯一干净出口 `0x97740 → 0x97910`**（不触发 `0x9f79c` 的 `w23=-2` / `0x9f7a0` 的 `w23=3`），不进 `0x9f7a4`，不报 20059。
- ⇒ **ZUXOS 存活不需要假设 `+628` / `ALL_DEVICE` / `state` 门**（这些门是否存在仍未证实，但已非解释所必需）。ZUXOS 与 cell 的决定性差异就是：ZUXOS `stat(load)` 成功且时间戳为「sec=0 且 atime_nsec==mtime_nsec」，cell `stat(load)` 直接 ENOENT。
- **对 E8-F v3 的吻合性**：v3 占位创建 `load`/`enforce`，`atime=mtime=UNIX_EPOCH`（sec=0, nsec=0）。`0 == 0` 满足 `atime_nsec==mtime_nsec`；sec=0 不在 `[3,86400]` 且 `≤2` ⇒ 与 ZUXOS 实测走同一干净出口（nsec 具体值只要两边相等即可，ZUXOS 实测 267,999,999 也说明不必伪造非零 nsec）。
- `/selinux_version` ENOENT 在 ZUXOS 运行态再次实证（与镜像层解析一致），E8-F **不创建**它是对的。

## 2. 遗留说明

- 切回 Linux 时 `slot-switch.sh b --reboot` 末尾报 `❌ boot_b 未确认 BOOT_SUCCESSFUL`（rc=1）：脚本 `mark_successful` 用 `slot-attr.py show` 输出匹配 `boot_b .*succ=1`，但本机 `/usr/local/sbin/slot-attr.py` 因缺 `/usr/local/sbin/partlun.py` 报 FileNotFoundError；前面的 `qbootctl -m b` 实际打印了 `SLOT _b: already marked successful` / `Marked boot successful` 且 `qbootctl -x` 返回 `_b`。⇒ boot_b succ 状态**待复核**（读 `slot-attrs-after.txt` 的 fastboot 视角：切前 `slot_b retry=7 unbootable=no successful=no`；回 Linux 后未再取快照）。
- 该设备窗脚本/草稿由被中止的 `device-lock-zuxos-sample` 子代理在完成取样后停止（用户指示本时段不抢锁；停止时设备已回到 Linux `_b`、屏态已 blank、锁已释放）。
- 设备 `/tmp` 可能有该窗临时脚本残留（未在停止后清理；**未上机核实**），下次持锁窗顺手清。

## 3. 原始证据索引（`integrity/evidence/zuxos-selinux-stat-20261230/`）

`raw/stat_load.txt`、`raw/stat_enforce.txt`、`raw/stat_L_enforce.txt`、`raw/stat_ld_proc.txt`、`raw/stat_sys_selinux.txt`、`raw/stat_selinux_ver.txt`、`raw/ls_l_fulltime_load.txt`、`raw/ls_sys_selinux.txt`、`raw/ls_ld_selinux_ver.txt`、`raw/getenforce.txt`、`raw/selinux_enforce.txt`、`raw/read_load_od.txt`、`raw/selinux_mounts.txt`、`raw/fingerprint.txt`、`raw/proc_version.txt`、`raw/uname_a.txt`、`raw/slot_suffix.txt`、`raw/slot-switch-a.log`、`raw/slot-switch-b.log`、`raw/who-before.txt`、`raw/who-after.txt`、`raw/after-linux-bootid.txt`、`raw/run.log`、`restore/screen-teardown-zuxos-selinux-stat.txt`、`logs/`。
