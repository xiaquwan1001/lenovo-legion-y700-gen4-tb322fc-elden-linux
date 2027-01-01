# Limbus droidloom cell 20059：E8-F v3 单变量设备窗（`/sys/fs/selinux/{load,enforce}` epoch-0 只读占位 → 部署/行为读回/fg 三判据/回滚/bg 阴性对照）— 2026-12-30

- 任务：用户已批准上机，执行 **E8-F v3 单变量设备窗**（部署已构建 aarch64 pair → cell 行为读回 → 1 次 Limbus 基线 launch fg 三判据 → 回滚 → bg 阴性对照 → 收尾）。
- 来源/批准：`droidloom/local-patches/patches/droidloom-e8f-20261230/README.md` §3（v3 干净出口口径）、`integrity/reports/limbus-droidloom-e8f-host-20261230.md` §6；用户「可以上机了」。
- 设备：TB322FC/elden，Linux 槽 `_b`（`device-ctl who`：在线（Linux），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，active `_b ✓ Linux 槽`）；**boot_id `80558b2c-c7d4-49a3-a333-2b45193de9b7` 全窗未变**（preflight/deploy/读回/fg/rollback/bg/final/cleanup 全同）。
- 设备窗口：2026-12-30 07:13:51–07:14:38 UTC（核心窗）+ 07:16:53/07:17:00 UTC（tracefs 只读复核 + 终态读数）。整笔持 `device/scripts/device-lock.sh`（`run-window.sh` 自持锁：未持锁时自重入 `device-lock.sh -w 600 bash $0`，`DEVICE_LOCK_HELD=1` 透传 `device-ctl`/teardown；锁 `-w 600` 一次取得，窗口结束释放，终态 `free`）；远端调用全部经 `device/scripts/device-ctl ssh/put/get`；设备侧脚本 POSIX sh 整文件 `put` 到 `/tmp` 再 `sh`。
- 边界（全部遵守）：**零外发、零 git commit/push/stage**；不写 GPT/分区/boot/固件，不 fastboot/EDL，不切槽；**不写不删 `.sealing_reports`**（只读哈希/拷贝 + 前后 sha 对账）；不 ptrace/Frida/LD_PRELOAD；不改 `/etc/droidloom/cell.json`；**只换 `/usr/bin/droidloom-supervisor` + `/usr/bin/droidloomd` 两件（先备份，后已回滚）**；不碰其它 adb 设备（只 tablet 侧 `adb -s 10.177.0.2:5555`）；不 launch ZUXOS；本窗**不用 tracefs**。
- 证据根：`integrity/evidence/droidloom-e8f-device-20261230/`（`scripts/` 9 个脚本，`logs/` 每步原始日志，`device-results/` 设备侧读数回拷（`device-results.tar.gz` sha256 `48c384f1bfe1e9d4f6ce5b0c9e656299966170be055108ee3cca7b9d2fe102fd` 602,030 B 解包），`restore/` 屏态收尾）。

## 0. 结论（数字先行）

1. **部署成功（只换同源 pair 两件）**：`/usr/bin/droidloom-supervisor` `9ea1173c…efbc` → **`c0d79c587f94f2337781d380a516b932613bb41751cbe3b373571a0e1e926c24`**，`/usr/bin/droidloomd` `e11034dd…3c3` → **`d3178ca39643445c489d44120e528fae5ada788b409e672e80cf33a45e2681f6`**（`install -m0755` 读回 = 物料 = 预期，逐字节相等）；`droidloom-wayland` 仍 `0227461c…410b`（未动）；`/usr/lib/droidloom/current/lib64/libdroidloom_selinux_compat.so` 仍 `c4e9e1871e06d98630b4cfb2d8c4bd27a6b91a79a3fca658d2ffce2282d5a944`（部署/回滚/终态同值）；`/usr/bin/droidloom*` 10 件、0 零字节；停止 `supervisor_comm_count=0`；**双绿** `primary_green=1`（9 s）+ `droidloomctl status` ready；`journal_panic_lines=0`、`journal_selinux_lines=0`、`failed_units=0`；**真重启** `system_server` pid `5571→205331`、etimes `7550→6`（`true_restart=1`）；`boot_id` 未变、`cell.json` sha 未变（`b5b32135…d147`）。
2. **cell 行为读回 = 设计形状（READBACK_RESULT=PASS，9/9 项）**（`adb -s 10.177.0.2:5555 shell`，只读，`logs/05-cell-readback.log` + `device-results/cell-readback/` 原始 toybox 输出）：
   - `stat /sys/fs/selinux/load` **rc=0**：`regular empty file`、`0444`、inode 8；`Access: 1970-01-01 08:00:00.000000000 +0800`、`Modify: 1970-01-01 08:00:00.000000000 +0800`（=`%X=0`、`%Y=0`，**epoch 0（sec 0, nsec 0）**；cell 时区 +0800 故显示 08:00，与 ZUXOS 读数同形），`Change: 2026-12-30 15:14:03.155382375 +0800`；`atime==mtime` 字符串相等。
   - `stat /sys/fs/selinux/enforce` **rc=0**：同形（`0444`、inode 9、`1970-01-01 08:00:00.000000000 +0800` ×2、`atime==mtime`）。
   - `stat /sys/fs/selinux` **rc=0** 目录 `0755` inode 7；`ls -l /sys/fs/selinux` = `-r--r--r-- 1 root root 0 1970-01-01 08:00 enforce` / `… load`（仅 2 件）。
   - `mounts_lines=332`（=**本窗 shell 基线 332**，未变）；`droidloom_mount_lines=94`（=基线 94，未变）；`grep ' /sys '` = `/dev/loop0 /sys erofs ro,…` + **`tmpfs /sys tmpfs ro,nosuid,nodev,noexec,relatime,mode=755 0 0`**（仍 ro）。
   - `getenforce` = **`Disabled`**（rc=0）；`ls -l /selinux_version` = **No such file or directory**（rc=1，仍 ENOENT）。
   - **app 命名空间同样可见**（fg 2000 ms 快照 `/proc/207157/root/...`）：`selinux_dir_stat_rc=0`、`load_stat_rc=0`（0444、1970-01-01 08:00:00 +0800）、`enforce_stat_rc=0`、`/sys/fs` = `bpf cgroup fuse selinux`（bg 为 `bpf cgroup fuse`，+1 项）；`/selinux_version` `stat_rc=2`（ENOENT）；**app mounts 仍 340**（未变）。
   - **关于「340」**：任务书写「mounts 行数仍 340」；实测 cell shell 命名空间 `wc -l /proc/self/mounts` 基线是 **332**（与 e1e2 报告同值，droidloom 行 94），**app 命名空间 mounts 是 340**（e1e2 表同栏 340）。两者均 **未变**（332→332 / 340→340）。
3. **fg（E8-F 臂）三判据：仍红（0/3 绿），但 ErrCode 从 20059 → 20063（单变量导致判定链前移，本窗最强结果）**（`logs/06-launch-fg.log`、`device-results/e8f-fg/`）：
   - `.hkr`（App 自建新件 `2026-12-30PM031412.hkr`，774 B，sha `2fba11162016212efa30a1daaa9cb3dfd3bf9d482abac4bb4d58634f705b18aa`）：**`Root_Detection=1`**、**`ErrCode=20063`**（≠20059；**msg 尾部没有 `-1 / 0`**，`msg$%^[20063] Launching the App on rooting device is not allowed. The APP will be closed./#@!/`）、`hackingDetectedTimeFromLaunch=165`、`Emulator_Detection` 空、`KERNEL_VER` 同基线；同批 `.ro`（704 B，sha `61e473e2…e8c1`）仍 `ErrCode=20061 / Error - -3 / 0`；另新建 `.str`。
   - logcat：`appsealing_lines=6`、**`kill_process_lines=1`**（`15:14:12.373 E AppSealing: !!!!!!!!!!! Kill Process ..........................[20063]`，≈ t0 `07:14:11.979Z` +0.39 s）、**`kill_20059_lines=0`**、`limbus_died_lines=1`（`Process … (pid 1491) has died: fg TOP` @15:14:15.424，`Zygote: exited due to signal 14 (Alarm clock)`）。
   - 存活：`first_seen_ms=69`、**`dead_ms=3552`**、`loop_end_ms=3568`、`alive_at_end=0`、**`alive_at_60s=0`**。
   - 三判据逐条：① `Root_Detection=0` → **不满足**（=1）；② `kill_process_lines=0` → **不满足**（=1，但 `kill_20059_lines=0`）；③ `alive_at_60s=1` → **不满足**（0，死 3552 ms）。
   - **判读**：SELinux 文件外观（`/sys/fs/selinux/{load,enforce}` stat 成功 + epoch-0 时间戳）单变量**改变了 20059 判定**：20059 的唯一发射条件消失（`kill_20059_lines=0`，`.hkr` 不再写 `-1 / 0`）⇒ 静态钉死的 `stat("/sys/fs/selinux/load")` 分支即 20059 的门，**E8-F 假设对 20059 得到阳性单变量证据**；但 App 随即落入另一检查并报 **20063** 仍杀进程（`Root_Detection=1`）⇒ AppSealing 对 cell 的 root 判定**未解除**；「E8-F 能修好」为**阴性**（3 判据未绿）。
   - **只读静态指针（未证实，仅定位）**：`/tmp/cov/dis.txt` 中 20063 的发射点 **`0x98d04: mov w2,#0x4e5f`**（紧邻 `0x98cf0: mov w0,#0xc369` 同一 msg 50025，`w3=0,w4=0` 正对「无 `-1 / 0` 参数」），其前驱门是 **`0x98ca0: ldrb w0,[x0,#628]; cbz w0, 0x98e18`**（配置字节 `+628 ≠ 0` 即发 20063）⇒ 下一分叉升为 README R6 的 **E11-628**（`+628` 写入点/`ALL_DEVICE` 表语义），不要把本窗误读为「SELinux 面无关」。
4. **回滚成功（ROLLBACK_RESULT=READY）+ cell 读回恢复 ENOENT（READBACK_RESULT=ROLLBACK_CLEAN）**（`logs/07-rollback.log`、`logs/07b-cell-readback-after-rollback.log`）：
   - 备份 `/root/droidloom-backup-e8f-20261230T071351Z`（12 项 = 10 件 `droidloom*` + `SHA256SUMS.before` + `cell.json.sha256`；`backup_zero_byte=0`；`sha256sum -c` 10/10 成功；保留在设备 `/root`）。
   - 恢复：`cp -a` 全量后 `sha256sum -c SHA256SUMS.before` **10/10 成功**（`restore_sha_check_rc=0`）；在役回读 supervisor `9ea1173c…efbc`、droidloomd `e11034dd…3c3`、wayland `0227461c…410b`；10 件 0 零字节；双绿 `primary_wait_s=8` + ctl ready；`true_restart=1`（pid `205331→209536`，etimes `11→6`）；`failed_units=0`、`journal_panic_lines=0`；`boot_id`/`cell.json` 未变。
   - cell 读回：`stat /sys/fs/selinux/load|enforce|selinux` 全 **rc=1 ENOENT**、`/selinux_version` rc=1、`mounts_lines=332`、`droidloom=94`、`getenforce=Disabled`。
5. **bg（回滚后阴性对照）三判据：仍红，与基线同形（判据有牙 / 窗口未污染）**（`logs/08-launch-bg.log`、`device-results/bg-rollback/`）：
   - `.hkr`（`2026-12-30PM031426.hkr`，779 B，sha `41217e8f…b723`）：**`Root_Detection=1`**、**`ErrCode=20059`**、msg 尾部 **`-1 / 0`**、`hackingDetectedTimeFromLaunch=70`；`.ro` `ErrCode=20061`（sha `434c7dff…b8ff`）。
   - logcat：`kill_process_lines=1`、**`kill_20059_lines=1`**（`15:14:26.932 Kill Process …[20059]`，≈ t0 `07:14:26.749Z` +0.18 s）、`limbus_died_lines=1`。
   - 存活：`first_seen_ms=69`、`dead_ms=6704`、`alive_at_end=0`、`alive_at_60s=0`。
   - app 命名空间：`/sys/fs/selinux` 及两节点 **stat rc=1 ENOENT**、`/sys/fs` = `bpf cgroup fuse`、app mounts 340。
6. **终态/收尾**：`boot_id` `80558b2c-c7d4-49a3-a333-2b45193de9b7`（未变）；`droidloomctl` `cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；`release="release": 74`；`systemctl --failed` 0；`droidloomd.service` active；`/usr/bin/droidloom*` 10 件 0 零字节且在役 sha = 备份 sha；`cell.json` `b5b32135…d147`；adb `10.177.0.2:5555 device`、`sys.boot_completed=1`、Limbus `1.122.0`（versionCode 514）；平板 `/tmp` **`TMP_E8F_REMAINING=0`**（`/tmp/droidloom-e8f-window`、`/tmp/droidloom-e8f-mat`、`/tmp/droidloom-e8f-scripts`、结果 tar 全删；`/tmp/zuxos*` 0）；屏态 **`screen_teardown=PASS`**（`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`）；`device-ctl who` 终态在线（Linux）`_b`；`qbootctl -c` = `_b`、`qbootctl -n b` = **`SLOT _b: is marked successful`**（boot_b succ 已置位，**无需 `-m b`**）；**tracefs 未被本任务改动**（`buffer_size_kb=7`、`tracing_on=1`、`kprobe_events=0 B`、`uprobe_events=0 B`、probe 目录 0/0 —— 与窗 3 复原态 `7/1/0/0` 同）。
7. **`.sealing_reports` 零写零删（精确集合对账）**：preflight **37** 件 → fg 前 37 → fg 后 **40**（new=3：`2026-12-30PM031412.hkr/.ro/.str`；removed=0）→ bg 前 40 → bg 后 **42**（new=2：`2026-12-30PM031426.hkr/.ro`；removed=0）→ final **42**。**基线 37 件前后 sha 逐一相等（common=37、changed=0）**；`removed=0`；新增 5 件全部由 App 自建（本任务只读哈希 + 只读拷贝到 evidence）。**37→42（+5）**。
8. **状态总账**：20059 的 cell 侧门 = `stat("/sys/fs/selinux/load")` 失败 → `0x9f784`，**本窗以单变量部署得到行为学阳性证据**（20059 消失、`-1 / 0` 消失）；E8-F v3 作为「去 root 判定」的修复为**阴性**（20059→20063，`Root_Detection=1`，3 判据 0/3）；20063 分支（`0x98d04`，门 `+628 ≠ 0`）**未证实**（本窗未改该字节）；E8-F 的 `keep` 决策：**不 keep**（已回滚，在役为原 pair）；设备零常驻改动（备份目录保留在 `/root`）；未 commit/push/外发。

## 1. 逐阶段读数（数字对照）

| 阶段（UTC） | 在役 pair（supervisor / droidloomd） | 双绿 | `true_restart` | boot_id | cell.json | 读数摘要 |
|---|---|---|---|---|---|---|
| 01-preflight 07:14:00 | `9ea1173c…` / `e11034dd…`（原 74） | ctl ready | — | `80558b2c…` | `b5b32135…` | shell mounts 332 / droidloom 94；selinux 3 stat rc=1；`getenforce=Disabled`；`/selinux_version` rc=1；sealing 37；interposer `c4e9e187…`；`qbootctl -n b` = marked successful |
| 02-backup 07:14:00 | 同上 | — | — | 同上 | 同上 | `/root/droidloom-backup-e8f-20261230T071351Z`：12 项、0 零字节、`-c` 10/10 |
| 04-deploy 07:14:01–11 | **`c0d79c58…` / `d3178ca3…`**（E8-F v3） | 9 s + ctl ready | **1**（pid 5571→205331，etimes 7550→6） | 未变 | 未变 | readback=预期、wayland 未变、failed 0、journal panic 0、journal selinux 0 |
| 05-cell-readback 07:14:11 | 同上 | — | — | 未变 | 未变 | **PASS**：load/enforce rc=0、0444、atime=mtime epoch 0；dir rc=0；mounts 332/94；`getenforce=Disabled`；`/selinux_version` rc=1 |
| 06-launch-fg 07:14:11–15 | 同上 | — | — | 未变 | 未变 | `Root_Detection=1` / **`ErrCode=20063`** / msg 无 `-1 / 0` / `Kill Process=1[20063]` / `kill_20059=0` / `first_seen=69 ms` / `dead_ms=3552` / `alive_at_60s=0` / app selinux stat rc=0 / app mounts 340 |
| 07-rollback 07:14:16–26 | **`9ea1173c…` / `e11034dd…`**（恢复） | 8 s + ctl ready | 1（pid 205331→209536，etimes 11→6） | 未变 | 未变 | `-c` 10/10；读回三件 sha = 备份；selinux 3 stat rc=1 ENOENT；`ROLLBACK_RESULT=READY` |
| 08-launch-bg 07:14:26–33 | 同上 | — | — | 未变 | 未变 | `Root_Detection=1` / `ErrCode=20059` / msg `-1 / 0` / `Kill Process=1[20059]` / `kill_20059=1` / `first_seen=69 ms` / `dead_ms=6704` / `alive_at_60s=0` |
| 09-final-readback 07:14:33 | 同上 | ctl ready | — | 未变 | 未变 | failed 0；10 件 0 零字节；sealing 42（37 基线不变 + 5 新增）；`TMP_E8F_REMAINING` 见 cleanup；interposer `c4e9e187…` |
| 11-cleanup 07:14:34–36 | — | — | — | 未变 | — | `/tmp/droidloom-e8f-window|mat|tar` 删除（`rm_rc=0`，剩 scripts 目录 1）→ 删 scripts 后 `TMP_CLEAN_REMAINING=0` |
| 12-teardown 07:14:36 | — | — | — | 未变 | — | `screen_teardown=PASS`（`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`、`actual_brightness=1024`，`verdict=PASS`） |
| 13-who 07:14:37 | — | — | — | 未变 | — | 在线（Linux），kernel `7.4.0-rc6…`，active `_b ✓ Linux 槽` |
| 14-tracefs 07:16:53 | — | — | — | 未变 | — | `buffer_size_kb=7 tracing_on=1 kprobe_events_bytes=0 uprobe_events_bytes=0 uprobe/kprobe dirs=0/0 trace_bytes=515`（本窗未用 trace） |
| 15-post-state 07:17:00 | `9ea1173c…` / `e11034dd…` | active | — | 未变 | `b5b32135…` | `TMP_REMAINING=0`；备份目录 12 项在；failed 0；**锁 free** |

## 2. 三判据与 fg/bg 关键字段（原文摘录）

- **fg `.hkr`（`2026-12-30PM031412.hkr`，774 B，sha `2fba1116…b18aa`）**
```
Root_Detection$%^1|*|…|*|ErrCode$%^20063|*|msg$%^[20063] Launching the App on rooting device is not allowed. The APP will be closed./#@!/|*|hackingDetectedTimeFromLaunch$%^165|*|…
```
- **fg 同批 `.ro`（`2026-12-30PM031412.ro`，704 B，sha `61e473e2…d1e8c1`）**：`ErrCode$%^20061|*|msg$%^/#@!/Error - -3 / 0`（与基线 `.ro` 同形）。
- **bg `.hkr`（`2026-12-30PM031426.hkr`，779 B，sha `41217e8f…6b723`）**
```
Root_Detection$%^1|*|…|*|ErrCode$%^20059|*|msg$%^[20059] Launching the App on rooting device is not allowed. The APP will be closed./#@!/-1 / 0|*|hackingDetectedTimeFromLaunch$%^70|*|…
```
- 对比基线（最近一件窗 3 的 `2026-12-30PM125004.so.hkr` 164 B 亦 `20059 / -1 / 0`；37 件基线里 10 份 `.hkr` 全部 `ErrCode=20059 / -1 / 0`）：**fg 是「唯一」一份不带 `-1 / 0` 且 `ErrCode=20063` 的 `.hkr`**。

| 判据 | 阀值 | fg（E8-F v3） | bg（回滚后） |
|---|---|---|---|
| `.hkr Root_Detection` | =0 | `1`（不满足） | `1` |
| `.hkr ErrCode` | ≠20059 | **`20063`**（满足子项） | `20059` |
| `.hkr msg` 尾部参数 | 非 `-1 / 0` | **空**（`/#@!/`） | `-1 / 0` |
| logcat `Kill Process` 行 | =0 | `1`（**20063**） | `1`（**20059**） |
| logcat `Kill Process [20059]` 行 | =0 | **`0`** | `1` |
| `alive_at_60s` / `alive_at_end` | =1 | `0` / `0` | `0` / `0` |
| `first_seen_ms` / `dead_ms` | — | `69` / `3552` | `69` / `6704` |
| app mounts 行 | 不变 | `340`（不变） | `340`（不变） |
| app `/sys/fs/selinux/{load,enforce}` stat | — | `rc=0`（0444、1970-01-01 08:00:00 +0800） | `rc=1`（ENOENT） |
| app environ 项数 / maps hwasan 段 | 不变 | `40` / `3` | `40` / `3` |

## 3. `.sealing_reports` 精确集合对账（只读）

| 时点 | 文件数 | 变化 |
|---|---|---|
| 01-preflight 07:14:00 | **37** | 基线（`working` + `com_ProjectMoon_LimbusCompany/` 36 件） |
| fg 前（capture baseline） | 37 | — |
| fg 后 | **40** | `new=3`：`2026-12-30PM031412.hkr`（774 B，`2fba1116…`）、`.ro`（704 B，`61e473e2…`）、`.str`；`removed=0` |
| bg 前（capture baseline） | 40 | — |
| bg 后 / 09-final-readback | **42** | `new=2`：`2026-12-30PM031426.hkr`（779 B，`41217e8f…`）、`.ro`（434c…）；`removed=0` |
| 基线 37 件前后 | 37/37 | **sha 逐一相等（changed=0、removed=0）** |

- 新增 5 件均为 App 自建（本任务只读 `find -exec sha256sum` + 只读 `cp -p` 到 `device-results/*/sealing/files/`），无写无删；`working` `e3b0c442…`（空）与 `requestExit.ext` `6e340b9c…` 不变。

## 4. 证据索引（`integrity/evidence/droidloom-e8f-device-20261230/`）

| 路径 | 内容 |
|---|---|
| `scripts/{run-window.sh,preflight.sh,backup.sh,cell-readback.sh,deploy-e8f.sh,capture-launch.sh,rollback-e8f.sh,final-readback.sh,cleanup.sh}` | 宿主驱动（自持锁）+ 8 个设备侧 POSIX sh（模板自 e1e2 适配：删 E1 `/sys/module` 项、加 E8-F slinux 读回与 app-view selinux 节点、`journalctl --since @$ST0` 去陈旧 ready、adb 重连） |
| `logs/00-state.txt`、`logs/00-upload.log` … `logs/15-post-state.log` | 每步原始日志与 `__STEP_RC`；`logs/EXPECTED-e8f.sha256` = 预先钉死的预期 pair sha；`logs/01-preflight.log` 含 `device-ctl who` 之外的全部只读读数（preflight 33 KB 含 sealing 37 项原文） |
| `device-results/preflight.txt`、`backup.log`、`deploy.log`、`cell-readback.log`、`cell-readback/`、`cell-readback-after-rollback.log`、`cell-readback-after-rollback/`、`rollback.log`、`final-readback.txt` | 设备侧读数回拷（tar `48c384f1…` 解包） |
| `device-results/cell-readback/{stat-load.txt,stat-enforce.txt,stat-dir.txt,ls-selinux.txt,stat-c-selinux.txt,mounts.txt,mounts-sys.txt,getenforce.txt,selinux-version.txt}` | 部署后 cell 读回原文（toybox 原样） |
| `device-results/e8f-fg/`、`device-results/bg-rollback/` | 两次 launch 全量：`summary.txt`、`launch.txt`、`am-start.txt`、`alive-samples.txt`、`logcat/{logcat-dump.txt,appsealing-extract.txt}`、`baseline/{sealing-before.sha256,hkr-ro-fields.txt,sealing-new-contents.txt}`、`sealing/{sealing-after.sha256,new-paths.txt,removed-paths.txt,files/…}`、`app/<pid>-{200,500,1000,1500,2000}/{meta.txt,environ,environ.vars,mounts,maps,status,cmdline,app-view.txt}` |
| `restore/screen-teardown-droidloom-e8f.txt` | 屏态收尾读数（PASS） |
| `device-results.tar.gz` | 设备侧 tar 原件（sha256 `48c384f1bfe1e9d4f6ce5b0c9e656299966170be055108ee3cca7b9d2fe102fd`，602,030 B） |

## 5. 复跑入口

```sh
cd /home/xuqianhui/y700-elden
# 整窗（自持 device-lock；LOCK_WAIT 默认 600；约 45 s）
LOCK_WAIT=600 device/scripts/device-lock.sh -w 600 bash \
  integrity/evidence/droidloom-e8f-device-20261230/scripts/run-window.sh
# 只读复核
device/scripts/device-ctl who
device/scripts/device-lock.sh --status
```

## 6. 异常/偏差/残留风险

1. **fg 仍是红（3 判据 0/3）**：`Root_Detection=1`、`Kill Process 1 行`、`alive_at_60s=0`；**但** `ErrCode` 20059→**20063**、`kill_20059_lines=0`、msg 无 `-1 / 0`。⇒ 报告口径必须是「E8-F 对 20059 单分支有阳性单变量证据；对 AppSealing root 判定为阴性；20063 为下一分叉」。
2. **20063 静态定位未证实**：只读 `/tmp/cov/dis.txt` 见 `0x98d04: mov w2,#0x4e5f`（前驱 `0x98ca0: ldrb w0,[x0,#628]; cbz → 0x98e18`，msg 50025 同形、`w3=w4=0`）；`+628` 配置字节写入点与语义仍未解（README R6 / E11-628）。本轮**未做**任何 20063 相关改动。
3. **mounts 口径偏差（已核）**：任务书写 340，实测 shell 命名空间 332（droidloom 94）、app 命名空间 340；两者均未变；本窗按实测值是「和基线相等」。
4. **`/tmp/fixture-*.sh`**：`fixture-screen-teardown.sh` 自带的两个夹具脚本（`/tmp/fixture-screen-teardown.sh`、`/tmp/fixture-readback-restore.sh`）在平板 `/tmp` 保留（窗前后均在，非本任务新建/删除）；`/tmp/droidloom-e8f*` 与 `/tmp/zuxos*` 已清零（`TMP_REMAINING=0`）。
5. **tracefs**：本窗未用；复核 `7/1/0/0` 与窗 3 复原态一致（`trace_bytes=515` 为窗 3 遗留环形缓冲，本窗未清）。
6. **未改动项**：`/etc/droidloom/cell.json`、GPT/分区/boot/固件、`droidloom-wayland`、interposer so、其它 8 件 `/usr/bin/droidloom*` 全部未动；设备上保留 `/root/droidloom-backup-e8f-20261230T071351Z` 以便任何后续回滚；未 commit/push/stage。
