# Limbus droidloom cell 20059：E1 `/sys/module` 暴露 + E2 app environ 宿主泄漏清理（设备窗口：单变量臂 + 回滚阴性对照）— 2026-12-28

- 任务：taskboard `t-20261228-a01c26`（`[device] Limbus E1/E2 单变量上机实验+回滚阴性对照`）
- 来源/批准：`integrity/reports/limbus-droidloom-e1-e2-host-prep-20261228.md` §5–§6（步骤/回滚/三判据/风险表）、`integrity/reports/limbus-droidloom-e0a-e0b-20261228.md`；用户已批准 E1/E2 上机单变量实验。
- 设备：TB322FC/elden，Linux 槽 `_b`（`device-ctl who`：在线（Linux），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，host `elden`，active `_b ✓ Linux 槽（dtbo_b 假件）`）；**boot_id `d7658960-3b5c-4985-b248-4c4c5b516419` 全窗未变（preflight / 两臂 / 两次回滚 / final / cleanup 全部同值）**。
- 设备窗口：2026-12-28 06:52:13–06:53:59 UTC（主窗）+ 06:55:34 UTC（夹具 `/tmp/fixture-*` 补清），整笔持 `device/scripts/device-lock.sh`（`-w 900` 整窗单次持锁，`DEVICE_LOCK_HELD=1` 嵌套透传 `device-ctl`/teardown）；远端调用全部经 `device/scripts/device-ctl ssh/put/get`；设备侧脚本 POSIX sh 整文件 `put` 到 `/tmp` 再 `sh`。
- 边界（全部遵守）：**零外发、零 git push/commit/stage**；不写 GPT/分区/boot/固件，不 fastboot/EDL，不切槽；**不写不删 `.sealing_reports`**（只读拷贝 + 前后 sha 对账；新增文件均由 App 自建）；不 ptrace/Frida/LD_PRELOAD；不改 `/etc/droidloom/cell.json`；未回滚/改写他人产物与历史证据。
- 证据根：`integrity/evidence/droidloom-e1e2-20261228-device/`（`scripts/` 宿主驱动+设备侧脚本，`logs/` 每步原始日志，`device-results/` 设备侧读数回拷，`restore/` 屏态收尾）。

## 0. 结论（数字先行）

1. **E1 单变量臂已上机（只换同源 pair `e1/`：supervisor `22376319…4fde` + droidloomd `e95a532f…35cd`，droidloom-wayland 不动）**：
   - 行为读回**命中设计**：cell shell 与 app 命名空间均见 `/sys/module` — `stat_rc=0`、**1362 项**（= 宿主 `ls /sys/module | wc -l` **1362**）；`loop_max_part=0`（= 宿主 0）；mount 行 `droidloom-u1001 /sys/module sysfs ro,nosuid,nodev,noexec,relatime 0 0`；`test -w /sys/module` rc=1；`/sys` 6 项 → 7 项（+`module`）；**app mounts 340 → 341**（+1；shell 命名空间 332 → 333，droidloom 行 94 → 95）；app 视角 `/proc/<pid>/root/sys/module` `stat_rc=0`、`module_count=1362`、mounts 341。
   - 启动/窗口：`droidloomctl`/journal **双绿**（journal 主信号 11 s），`true_restart=1`（system_server pid 2207447→2340992，etimes 4640→8），`failed_units=0`，journal `panicked/ABI N !=` **0**、`/sys/module` 行 **0**，logcat `/sys/module` 报错 **0**，`boot_id` 未变，`cell.json` sha 未变（`b5b32135…d147`）。
   - **三判据仍红（E1 阴性）**：`.hkr Root_Detection=1` / `ErrCode=20059` / `hackingDetectedTimeFromLaunch=71`（App 自建新件 `2026-12-28PM025247.hkr` sha `6319e358…4029`）；logcat `Kill Process` 行 **1**（`Kill Process …[20059]` **1**，14:52:47.070 ≈ t0+0.11 s）；存活 **<60 s**（主进程 pid 1477 首见 69 ms，`has died` 14:52:50.117 ≈ t0+3.2 s，uid 10105 清空 6695 ms，`alive_at_60s=0`）。
   - **判读**：只读暴露 `/sys/module` 单变量**不足以**触发 20059；E1 候选 `未证实`（阴性）。因 E1 阴性，prep §5.1 阴性对照 b（无关目录 bind 对照臂，区分 mounts +1 行混淆）**不需投/未上机**；R2 混淆未成立。
2. **E2 单变量臂已上机（只换同源 pair `e2/`：supervisor `ebff69a7…c80a` + droidloomd `29296038…0d8f`，droidloom-wayland 不动）**：
   - 行为读回**命中设计**：app `environ` **40 → 21 项**（实测 21 项，2000 ms 快照 sha `fe480b9f…3f40`）；**消失 19 项** = 8 宿主/systemd（`INVOCATION_ID`、`JOURNAL_STREAM`、`MEMORY_PRESSURE_WATCH`、`MEMORY_PRESSURE_WRITE`、`RUNTIME_DIRECTORY`、`SYSTEMD_EXEC_PID`、`USER`、`XDG_DATA_DIRS`）+ 11 宿主 locale（`LANG`、`LANGUAGE`、`LC_ADDRESS/IDENTIFICATION/MEASUREMENT/MONETARY/NAME/NUMERIC/PAPER/TELEPHONE/TIME`）；**保留 21 项** = 19 Android 标准 + **`DROIDLOOM_CELL=1`** + **`LD_PRELOAD=/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`**（PATH 保持原值；app maps hwasan 3 段不变）。单变量成立：`/sys/module` 仍 ENOENT（`stat_rc=1`）、app mounts 340 不变、shell mounts 332 不变、droidloom 行 94 不变。
   - 启动/窗口：**双绿**（journal 主信号 11 s），`true_restart=1`（system_server pid 2345389→2349895，etimes 16→9），`failed_units=0`，journal `panicked/ABI N !=` **0**，`boot_id` 未变，`cell.json` sha 未变。
   - **三判据仍红（E2 阴性）**：`.hkr Root_Detection=1` / `ErrCode=20059` / `hackingDetectedTimeFromLaunch=80`（App 自建新件 `2026-12-28PM025327.hkr` sha `c322eb61…970a`）；logcat `Kill Process` 行 **1**（`Kill Process …[20059]` **1**，14:53:27.647 ≈ t0+0.2 s）；存活 **<60 s**（主进程 pid 1479 首见 69 ms，`has died` 14:53:30.716 ≈ t0+3.26 s，uid 10105 清空 6730 ms，`alive_at_60s=0`）。
   - **判读**：清 19 项宿主泄漏变量（保留 `DROIDLOOM_CELL`/`LD_PRELOAD`）单变量**不足以**触发 20059；E2 候选组 `未证实`（阴性）。`DROIDLOOM_CELL`/`LD_PRELOAD`/其余候选仍 `未证实`；E2-B1（init.rc 删 export）/E2-B2（zygote/framework/image）/E2-B3（换 preload 路径）均 `未上机/未部署`（需另行批准）。
3. **阴性对照（判据有牙 / 窗口未污染）**：本窗共 **5 次 launch**（E1 臂前基线、E1 臂、E1 回滚后基线、E2 臂、E2 回滚后基线）**全部** `Root_Detection=1` / `ErrCode=20059` / `Kill Process=1 [20059]` / `alive_at_60s=0`，uid 清空 6696–6734 ms，`Emulator_Detection` 空；回滚后基线两次（`PM025307.hkr` `7a0f66be…`、`PM025348.hkr` `fc61b55d…`）与臂前基线（`PM025226.hkr` `ead55b6b…`）同向 ⇒ 判据稳定、两臂阴性非假阴性。
4. **回滚与收尾读回全绿**：备份 `/root/droidloom-backup-e1e2-20261228T065213Z`（12 项 = 10 件 `droidloom*` + `SHA256SUMS.before` + `cell.json.sha256`；0 个 0 字节；`sha256sum -c` 10/10 成功）；两臂 rollback 均 `ROLLBACK_RESULT=READY`（恢复后 `sha256sum -c` **10/10 成功**，在役三件 sha 回读 `9ea1173c…` / `e11034dd…` / `0227461c…`）；最终读回 `release="release": 74`、`cell u1001 is running from /etc/droidloom/cell.json; Android is ready`、`/usr/bin/droidloom*` **10 件、0 零字节**、`systemctl --failed` **0**、`/etc/droidloom/cell.json` sha `b5b32135…` 未变、`adb 10.177.0.2:5555 device`、Limbus `1.122.0`（versionCode 514）在位。
5. **`.sealing_reports` 零写零删**：窗口开始 9 件既有文件前后 sha **逐一相等**（`AM031127.hkr 930e6b33…`、`AM031138.ro 33b2e024…`、`PM015221.hkr 66d34915…`、`PM015221.ro 7183bff7…`、`PM015221.str db09cf99…`、`PM015232.ro 8d3f45f2…`、`PM015232.so.hkr 24993d3f…`、`requestExit.ext 6e340b9c…`、`working e3b0c442…`），`removed_sealing_files=0`；5 次 launch 各由 App 自建 3 件（`PM025226/PM025247/PM025307/PM025327/PM025348` 的 `.hkr/.ro/.str`，共 +15 件）未被本任务写入/删除（只读拷贝取内容）。**注**：e0b 报告中的 `AM031138.so.hkr`（sha `e36c4d2b…`）在本次窗口 preflight（06:52:25Z）**之前**已不在目录（非本任务所为，来源不明，仅记录）。
6. **清理/屏态**：平板 `/tmp` 本任务文件（`/tmp/e1e2-*`、`/tmp/droidloom-e1e2`、teardown 夹具 `/tmp/fixture-screen-teardown.sh`、`/tmp/fixture-readback-restore.sh`）全删并读回 `REMAINING=0`；屏态 `fixture-screen-teardown.sh --mode blank` → **`screen_teardown=PASS`**（`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`、`verdict=PASS`）；`device-ctl who` 收尾 `_b` 在线（Linux）；boot_id 未变。
7. **状态总账**：20059 根因 **未解**；E1（`/sys/module` 可见性）与 E2（清 19 宿主泄漏变量）参与 20059 **未证实**（两臂均阴性）；E2-B1/B2/B3、属性组 E3、无关目录 bind 对照臂 **未上机 / 未部署**；本轮除设备窗口内临时替换并已回滚的 pair 外，零常驻改动（备份目录保留在设备 `/root`）。

## 1. 实验矩阵与逐臂读数（数字对照）

| # | 阶段（UTC） | 在役 pair（supervisor / droidloomd） | cell ready（主信号+ctl） | `true_restart` | app environ | app mounts | `/sys/module`(app) | `.hkr` Root_Detection / ErrCode | logcat Kill Process[20059] | 存活（uid 清空 / alive@60s） | 判 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 06:52:26 baseline-pre-e1 | `9ea1173c…` / `e11034dd…`（在役 74） | ready | — | 40 | 340 | ENOENT / 0 | 1 / 20059（`hackingDetected=70`，`PM025226.hkr`） | 1 / 1 | 6716 ms / 0 | 基线（阳性） |
| 2 | 06:52:47 **E1 臂** | `22376319…` / `e95a532f…` | 双绿 11 s | 1 | 40 | **341** | **present / 1362** | 1 / 20059（`71`，`PM025247.hkr`） | 1 / 1 | 6695 ms / 0 | **E1 阴性** |
| 3 | 06:53:07 baseline-post-e1 | 回滚在役 74 | 双绿 11 s | 1 | 40 | 340 | ENOENT / 0 | 1 / 20059（`81`，`PM025307.hkr`） | 1 / 1 | 6734 ms / 0 | 阴性对照 |
| 4 | 06:53:27 **E2 臂** | `ebff69a7…` / `29296038…` | 双绿 11 s | 1 | **21** | 340 | ENOENT / 0 | 1 / 20059（`80`，`PM025327.hkr`） | 1 / 1 | 6730 ms / 0 | **E2 阴性** |
| 5 | 06:53:48 baseline-post-e2 | 回滚在役 74 | 双绿 11 s | 1 | 40 | 340 | ENOENT / 0 | 1 / 20059（`82`，`PM025348.hkr`） | 1 / 1 | 6696 ms / 0 | 阴性对照（收尾） |

- 5 次 launch 均 `am start` rc=0（`t0` 见各 `launch-t0-utc.txt`），主进程均 ~69–70 ms 首见、~3.2 s 被 `has died`（signal 14 Alarm clock，与 e0b 同形）、uid 10105 清空 6.7 s；`Emulator_Detection=` 空、`KERNEL_VER` 全同。

## 2. 每臂窗口步骤与读回证据（按 prep §5 逐项）

### 2.1 公共窗口（§5.0）

| 步 | 读数 | 证据 |
|---|---|---|
| 现态 | boot_id `d7658960…`；`release="release": 74`；cell ready；`systemctl --failed` 0；`/usr/bin/droidloom*` 10 件 0 零字节；在役 sha `9ea1173c…`/`e11034dd…`/`0227461c…`；`cell.json` `b5b32135…d147`（非 0 字节）；adb `10.177.0.2:5555 device`；Limbus 1.122.0/514 | `logs/01-preflight.log` |
| 备份（先于任何写，#913） | `/root/droidloom-backup-e1e2-20261228T065213Z`：12 项、0 零字节、`sha256sum -c` **10/10 成功**；`cell.json.sha256` 记录 | `logs/02-backup.log` |
| 物料 | 17 次 `put`（9 脚本 + e1/e2 两对 + `SHA256SUMS` + resident74 兜底两件+其 SHA）；全部两侧 sha 一致（`device-ctl put` 内置校验） | `logs/00-upload.log` |
| 停止 | `usys stop droidloom.service` rc=0、`systemctl stop droidloomd.service` rc=0；`ps -eo comm | grep -c '^droidloom-super'` = **0**（comm 15 字符截断口径） | `logs/04-e1-deploy.log`、`logs/08-e2-deploy.log` |
| 替换 pair | `install -m0755` 两件；**立即** `test -s` + sha 读回逐字节等于物料（E1 `22376319…`/`e95a532f…`；E2 `ebff69a7…`/`29296038…`）；其他 8 件未动、wayland sha 仍 `0227461c…`；10 件 0 零字节 | 同上 |
| 启动（真停启 #920） | `systemctl start droidloomd.service` + `runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 … systemctl --user start droidloom.service`（两臂 rc=0）；**双绿**：journal 主信号 11 s + `droidloomctl status` ready（两臂均同）；`true_restart=1`；journal `panicked/ABI N !=` 0、`/sys/module` 0；`systemctl --failed` 0 | 同上 |
| 不变项 | `boot_id` 未变、`cell.json` sha 未变（两臂） | 同上 |

### 2.2 E1 行为读回（§5.1；`logs/04-e1-deploy.log` cell probe + `device-results/e1-capture/app/*-2000/app-view.txt`）

| 项 | 宿主 | cell shell（uid 2000） | app 命名空间 |
|---|---|---|---|
| `/sys/module` | 1362 项 | `stat_rc=0`、`ls_rc=0`、**1362** 项、`/sys` = `block bus class dev devices fs module`（6→**7**） | `stat_rc=0`、**1362** 项 |
| `/sys/module/loop/parameters/max_part` | `0` | `0` | — |
| mounts 行数 | — | **333**（基线臂 332，+1）；droidloom 行 **95**（基线 94，+1） | **341**（基线 340，+1） |
| `/sys/module` mount 行 | — | `droidloom-u1001 /sys/module sysfs ro,nosuid,nodev,noexec,relatime 0 0` | 同 |
| 只读性 | — | `test -w /sys/module` rc=1（未做写实验）；mount opts 含 `ro,nosuid,nodev,noexec` | — |
| `/proc/modules` | — | 52 行 | 52 行 |
| init.rc 7 处 `/sys/module` 访问副作用 | — | journal `/sys/module` 行 0、logcat `sys/module` 报错 0；cell ready 双绿（R1 未触发） | — |

> 口径说明：e0b 报的 340 行 = app 命名空间 mounts；cell shell 自身命名空间现态为 332 行（e0b 的 shell 对照读的是 app cell pid 的 `/proc/<pid>/mounts`），两者均在同臂 +1（shell 332→333、app 340→341），delta 一致。
> 附注：E1 与 E2 两臂 logcat 各 6 行 `libprocessgroup: set_timerslack_ns write failed: Read-only file system`（基线臂 3 行；与 `/sys/module` 无关、非 E1 特有，仅记录）。

### 2.3 E2 行为读回（§5.2；`device-results/e2-capture/app/<pid>-{200,500,1000,1500,2000}/`）

- `environ`：`2000 ms` 快照 **21 项**（`environ.txt` / `environ.vars`），40→21 命中预期；五时点 `environ` sha 一致（与 e0b 同法）。
- 消失 19 项（逐一 `comm -23` 基线 vars vs E2 vars）：`INVOCATION_ID`、`JOURNAL_STREAM`、`LANG`、`LANGUAGE`、`LC_ADDRESS`、`LC_IDENTIFICATION`、`LC_MEASUREMENT`、`LC_MONETARY`、`LC_NAME`、`LC_NUMERIC`、`LC_PAPER`、`LC_TELEPHONE`、`LC_TIME`、`MEMORY_PRESSURE_WATCH`、`MEMORY_PRESSURE_WRITE`、`RUNTIME_DIRECTORY`、`SYSTEMD_EXEC_PID`、`USER`、`XDG_DATA_DIRS`；新增 0 项。
- 保留 21 项：`ANDROID_ART_ROOT`、`ANDROID_ASSETS`、`ANDROID_BOOTLOGO`、`ANDROID_DATA`、`ANDROID_I18N_ROOT`、`ANDROID_ROOT`、`ANDROID_SOCKET_usap_pool_primary`、`ANDROID_SOCKET_zygote`、`ANDROID_STORAGE`、`ANDROID_TZDATA_ROOT`、`ASEC_MOUNTPOINT`、`BOOTCLASSPATH`、`DEX2OATBOOTCLASSPATH`、`DOWNLOAD_CACHE`、**`DROIDLOOM_CELL`**、`EXTERNAL_STORAGE`、**`LD_PRELOAD`**、`LOOP_MOUNTPOINT`、`PATH`、`STANDALONE_SYSTEMSERVER_JARS`、`SYSTEMSERVERCLASSPATH`；值抽检：`DROIDLOOM_CELL=1`、`LD_PRELOAD=/system/lib64/bootstrap/libclang_rt.hwasan-aarch64-android.so`、`PATH=/product/bin:/apex/com.android.runtime/bin:/apex/com.android.art/bin:/apex/com.android.virt/bin:/system_ext/bin:/system/bin:/system/xbin:/odm/bin:/vendor/bin:/vendor/xbin`。
- maps：`libclang_rt.hwasan` **3 段**（2000 ms 快照，与基线/e0b 同）；services/cell 无异常（双绿 + `failed_units=0` + journal panic 0）。
- 单变量控制：`/sys/module` 仍 `stat_rc=1`、0 项；app mounts 340、shell mounts 332、droidloom 行 94 均不变。

### 2.4 回滚与阴性对照（§5.3）

- `rollback.sh`：先 `usys stop` + `systemctl stop droidloomd`（`supervisor_comm_count=0`）→ `cp -a` 备份全量 `/usr/bin/droidloom*` 回 `/usr/bin/` → `sha256sum -c` **10/10 成功** → 在役三件 sha `9ea1173c…`/`e11034dd…`/`0227461c…` → 物理启动 + 双绿（11 s）→ `true_restart=1` → `boot_id`/`cell.json` sha 未变、`release=74`、`failed_units=0`、journal panic 0 → `ROLLBACK_RESULT=READY`（两次均同）。
  - 注：回滚前 `backup_sha_check_before` 故意列出 2 项不匹配（`droidloom-supervisor`、`droidloomd` = 当时在役的 arm pair 与备份不同），证明替换已生效；恢复后 10/10 成功。
- 阴性对照 launch：回滚 E1 后（06:53:07）与回滚 E2 后（06:53:48）各复跑 Limbus 1.122.0 一次，均 `Root_Detection=1/20059` + `Kill Process` 1 条 + `alive_at_60s=0`（见 §1 表 #3/#5）⇒ 判据有牙、窗口未污染。

### 2.5 证据边界与 `.sealing_reports` 对账（§5.3 + R11）

- 前 9 件既有文件 sha 在 preflight / 每次 capture before / 每次 capture after / final readback 全部一致；`removed_sealing_files=0`（5 次 capture 全部 0）。
- 每次 launch 新增 3 件由 App 自建（未删留设备）：`PM025226`、`PM025247`、`PM025307`、`PM025327`、`PM025348` 各 `.hkr/.ro/.str`；拷贝件与原件 sha 一致（`sealing-copies.sha256`）；内容只读取样在 `baseline/sealing-new-contents.txt` 与 `baseline/hkr-ro-fields.txt`。
- 本任务对 `.sealing_reports` **零写零删**。

## 3. 风险表对照（prep §6 逐项落点）

| # | 风险 | 本轮实测/处置 |
|---|---|---|
| R1 | E1 init.rc `/sys/module` 访问失败致 cell 不 ready | **未触发**：cell ready 双绿 11 s、`failed_units=0`、journal panic 0、logcat `sys/module` 报错 0；只读 bind 下 ENOENT→EROFS 未造成 fatal |
| R2 | E1 mounts +1 行与候选 #9 混淆 | 实测 +1 行（app 340→341、shell 332→333）；因 E1 阴性（仍 20059），无关目录 bind 对照臂**不需投/未上机** |
| R3 | 只读暴露宿主 `/sys/module` 元数据 | 只读 + `ro,nosuid,nodev,noexec`；`test -w` rc=1；无写实验；模块名与已有 `/proc/modules` 52 行同源 |
| R4 | 宿主 `/sys/module` 缺失 fail-loud | 宿主 1362 项存在；未触发 |
| R5 | `env_clear` 摘掉 Android 需要变量致 cell 不 ready | **未触发**：双绿 11 s、`failed_units=0`、journal panic 0；app 21 项中 `DROIDLOOM_CELL`/`LD_PRELOAD`/19 Android 标准全保留 |
| R6 | 不清 `DROIDLOOM_CELL`/`LD_PRELOAD` ⇒ 若由它俩触发则 E2 预期阴性 | 已确认边界：E2 阴性**不排除**二者；E2-B1/B2/B3 仍 **未上机/未部署**（需另批） |
| R7 | 19 项成组修改（阳性后需拆 systemd 8 vs locale 11） | E2 阴性，**不需拆臂**；该组单独不足以触发 |
| R8 | 只换 supervisor 不换 droidloomd（#630） | 两臂均同源 pair 两件同批换 + sha 读回；wayland 不动 |
| R9 | 重启假成功（#920/#854） | 只用桌面属主 user unit 真停启；journal + ctl 双绿；`true_restart=1`（system_server pid/etimes 双向证）；每步复读 `cell.json` sha 非 0 且未变 |
| R10 | 重建件 vs 在役件 sha 不同 | 两臂部署=同源 pair（`SHA256SUMS` 核对），在役 74 从备份逐字节恢复（sha 回读 = 在役 74） |
| R11 | 误触 `.sealing_reports` | 只读拷贝 + 前后 sha 对账：9 件既有文件全等、0 removed；本任务零写零删 |

## 4. 状态分档（只用 未解 / 未证实 / 未上机 / 未部署）

- **未解**：droidloom cell Limbus `1.122.0` `Root_Detection=1/20059` 根因。
- **未证实**：
  - E1（只读暴露 `/sys/module`）——本轮上机为**阴性**（三判据仍红），该单变量不足以触发 20059；`/sys/module` 可见性参与 20059 **未证实**。
  - E2（清 19 项宿主泄漏环境变量，保留 `DROIDLOOM_CELL`/`LD_PRELOAD`）——本轮上机为**阴性**，该组单独不足以触发 20059；`DROIDLOOM_CELL`/`LD_PRELOAD`/其余候选（E2-B1/B2/B3、属性组 E3、其余低优先面）**未证实**。
  - 附：`AM031138.so.hkr` 在窗口前已不在 `.sealing_reports`（非本任务，来源**未证实**）。
- **未上机**：E2-B1（init.rc 删 `export DROIDLOOM_CELL`，高风险）、E2-B2（zygote/framework/image 侧单变量）、E2-B3（换 `LD_PRELOAD` 路径）、属性组 E3（6 键一致性）、E1 无关目录 bind 对照臂（因 E1 阴性不需投）；QEMU 对照（本窗为单变量 supervisor 挂载/环境非烧写/引导链，按用户批准 §5 直接上机，QEMU 对照未跑）。
- **未部署**：两臂 pair 仅在窗口内临时替换并已逐字节回滚；零常驻配置改动（未改 `/etc/droidloom/cell.json`、未动镜像/内核/槽位/固件/分区/GPT、未 push）；设备 `/root/droidloom-backup-e1e2-20261228T065213Z` 备份保留；`.sealing_reports` 新增 15 件由 App 自建未删（本任务零写删）。

## 5. 证据索引（`integrity/evidence/droidloom-e1e2-20261228-device/`）

| 路径 | 内容 |
|---|---|
| `scripts/run-window.sh` | 宿主驱动（整窗在 `device-lock.sh -w 900` 下单次持锁运行；含 step 封装、材料上传、每臂/回滚/对照/收尾与 taskboard heartbeat） |
| `scripts/{preflight,backup,deploy-arm,rollback,capture-launch,cell-probe,final-readback,cleanup}.sh` | 设备侧 POSIX sh 脚本（`put` 到 `/tmp/e1e2-scripts` 再 `sh`；`sh -n` 全过） |
| `logs/00-upload.log`、`01-preflight.log`、`02-backup.log`、`04-e1-deploy.log`、`06-rollback-e1.log`、`08-e2-deploy.log`、`10-rollback-e2.log`、`12-final-readback.log`、`13b/13c-cleanup*.log`、`14-screen-teardown.log`、`15-who-final.log`、`16-tmp-fixture-cleanup.log` | 每步原始日志（capture 步骤自身日志在设备侧 `capture-<tag>.log`，已随结果回拷） |
| `device-results/{baseline-pre-e1,e1-capture,baseline-post-e1,e2-capture,baseline-post-e2}/` | 每臂设备侧结果：`launch.txt`、`alive-samples.txt`、`am-start.txt`、`logcat/{logcat-dump.txt,appsealing-extract.txt}`、`app/<hostpid>-{200,500,1000,1500,2000}/`（`environ(.txt/.vars/.count)`、`mounts`、`mountstats`、`maps`、`status`、`cmdline`、`app-view.txt`、`meta.txt`）、`sealing/{sealing-before/after.sha256,new-paths.txt,removed-paths.txt,files/…,sealing-copies.sha256}`、`baseline/{sealing-dir-before/after.txt,sealing-new-contents.txt,hkr-ro-fields.txt}`、`summary.txt` |
| `device-results/{e1-deploy,e2-deploy,rollback-e1,rollback-e2}/` | 部署/回滚读数（cell-probe、journal-after-start.id、systemctl-failed、procs-after-start、usr_bin_after_restore.sha256） |
| `device-results.tar.gz` | 设备侧原始结果归档（回拷后本地解包；设备侧已删） |
| `restore/screen-teardown-droidloom-e1e2.txt` | 屏态收尾读回（`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`、`verdict=PASS`） |

### 5.1 最小复现

```sh
cd /home/xuqianhui/y700-elden
# 整窗（单次持锁；约 1.5 min）：preflight→backup→baseline→E1→rollback→baseline→E2→rollback→baseline→final→tar/get→cleanup→teardown→who
device/scripts/device-lock.sh -w 900 bash integrity/evidence/droidloom-e1e2-20261228-device/scripts/run-window.sh
# 单步手动（示例）：E1 部署
S_TIMEOUT=300 device/scripts/device-ctl ssh "sh /tmp/e1e2-scripts/deploy-arm.sh e1 /tmp/droidloom-e1e2/e1 /tmp/droidloom-e1e2/SHA256SUMS /root/droidloom-backup-e1e2-<TS> /tmp/e1e2-20261228/e1-deploy"
```
