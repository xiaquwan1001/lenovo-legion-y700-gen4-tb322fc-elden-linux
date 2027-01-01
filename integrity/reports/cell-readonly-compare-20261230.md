# cell 只读对照窗：APK sha / Seccomp / seccomp_policy / libc sha（2026-12-30）

- 任务：taskboard `t-20261230-252db4`（`[integrity][device] cell 只读对照窗`，attempt 1），来源 `t-20261230-63a8e7`（ZUXOS 只读窗 `integrity/reports/limbus-zuxos-readonly-window-20261230.md`）缺的另一半。
- 设备：本机平板 TB322FC/elden（`root@192.168.7.1`，窗口前后 `device-ctl who` = 在线（Linux）`_b`）；cell 容器只经平板侧 `adb -s 10.177.0.2:5555` 访问（cell 为 droidloom 容器，`ro.build.fingerprint=Lenovo/droidloom_elden/elden:17/CP2A.260605.016/15885347:user/release-keys`）。
- 窗口时间：`2026-12-30T12:05:04Z`–`12:06:00Z`（两段脚本均包在 `device/scripts/device-lock.sh` 内，整窗持锁）。
- 边界：全部遵守 —— 零 slot 切换（当前 `_b` 原样）、零 app launch/force-stop（`ps` 已无 Limbus 进程即记 none）、零写/删/读 `.sealing_reports`、零 fastboot/EDL/GPT/配置改动、未碰 P40（`MDX5T20730009849` 仅在 `device-ctl who` 的 adb 列表 label 里出现，未发命令）、未碰 vivo、未碰 ZUXOS adb（`HA2EXB0E` 未调用）、未 commit/push/stage。
- 证据根：`integrity/evidence/cell-readonly-compare-20261230/`（`logs/` 7 份步骤日志、`raw/` 派生表与 libc 拷贝、`effects/` 屏态快照、`scripts/` 3 个脚本）。

---

## 0. 数字结论

1. **APK 三件全部 same（cell == ZUXOS），「同 app」前提 APK 面已证**：`raw/apk-compare.tsv` 3 行齐、size 与 sha256 逐项相等（verdict 全 `same`）：`base.apk` 34,559,864 B `27ebaf49…439df`；`split_UnityDataAssetPack.apk` 1,450,719,451 B `36bb68e0…84114c`；`split_config.arm64_v8a.apk` 70,592,496 B `a37db600…7d4c18`。三项都在 `pm path` 给出的 `/data/app/~~JXw5XxtQhLfWNpgBjVrOPA==/com.ProjectMoon.LimbusCompany-NW7RkNN7vIqtgPilJhtYOw==/` 下可读（mode 644 uid 1000）。
2. **cell app Seccomp**：本窗现态 **无 Limbus 进程**（`ps_limbus_lines=0`，未为此 launch）⇒ `proc_seccomp=none`；引用既有 cell 证据 `droidloom-e1e2-20261228-device/device-results/baseline-pre-e1/app/2338241-1000/status`（sha256 `243621d3…cb3e69b`，2026-12-28T06:52:27Z，pid 2338241，NeoNSpid 6538，u0_a105=10105）：**`Seccomp: 2`、`Seccomp_filters: 1`** ⇒ 与 ZUXOS 同名主进程（pid 6512）同值（C3 的「同状态」仍只是状态位同值，filter 内容不可读，**未证实**）。
3. **cell `/system/etc/seccomp_policy`：6 个文件（ZUXOS 7 个，缺 `gppservice.policy`）**：
   - 逐字节同：`code_coverage.arm.policy`（68 B `c3e34b9e…73da7e`）、`code_coverage.arm64.policy`（70 B `a78bd4d8…e7f94aa`）；
   - 不同：`crash_dump.arm.policy` 786 B vs 559 B、`crash_dump.arm64.policy` 829 B vs 600 B、`mediacodec.policy` 1294 B vs 1281 B、`mediaextractor.policy` 1718 B vs 1280 B（见 `raw/seccomp-policy-compare.tsv`）；
   - **socket/AF_NETLINK 行：cell 目录 0 行**（`grep -rn -E 'socket|AF_NETLINK|netlink'` rc=1）；ZUXOS 唯一 socket 行在 `gppservice.policy:55 socket: arg0 == AF_UNIX`（该文件 cell 不存在）⇒ **两侧都无 AF_NETLINK 放行**；app 自身 filter 程序内容仍不可读（**未证实**）。
4. **cell libc**：`/system/lib64/libc.so -> /apex/com.android.runtime/lib64/bionic/libc.so`，**1,362,528 B**，sha256 **`ca50882f8f3dd01821378d529740096f177f272f68bcb701759c727d50bcdae6`**（`/apex/com.android.runtime@1/…/libc.so` 同 sha），GNU BuildId `8b777b63cf5939692d106d72a1396cf4`；已拷到 `raw/cell-libc.so`（1,362,528 B ≤ 2 MB，本地 sha 复核一致）。`hwasan/libc.so` 1,698,672 B `ab4e87f2…e92edc`（另记）。**ZUXOS 侧 libc sha256 未采集（本窗不限 ZUXOS）⇒ 双侧 libc 同一性未证实**；旁证：ZUXOS 自身 logcat backtrace（`zuxos-b63-uprobe-20261230`）报 libc BuildId `85a1677149dd58c9bc79f641cb77adea` ≠ cell `8b777b63…`（仅提示，不作 sha 判据）。
5. **cell 身份**：sdk **37** / release **17**（ZUXOS sdk 36 / release 16）⇒ **两侧系统版本不同**（重要混杂因子）；model `Lenovo Legion Y700 Gen4`、manufacturer `Lenovo`、cpu.abi `arm64-v8a`、name `droidloom_elden`、`sys.boot_completed=1`、`pm path` versionName **1.122.0** versionCode 514 targetSdk 36 minSdk 26（与 ZUXOS 同 app 版本）；**`getenforce=Disabled`**（ZUXOS `Enforcing`）；`adb shell id` = `uid=2000(shell)`；cell/平板同 boot_id `dda35772-6c70-4930-b2bf-7624f6572377`（比 11:32Z ZUXOS 窗的 `d89290a3…` 变了 ⇒ 两窗之间设备重启过，cell uptime 642 s）。
6. **cell app 数据路径可读性**：`/data/data/com.ProjectMoon.LimbusCompany` 仅可 `ls -ld`（drwx------ u0_a105，`ls`/`find` 均 **Permission denied**，未绕过）；`/sdcard/Android/data/com.ProjectMoon.LimbusCompany/` 可列（cache/、files/{Unity,il2cpp}；无 `*kill*` 名；`files/.sealing_reports` 探测返回 `Invalid argument`，未见该目录名）。**未读/未写/未删 `.sealing_reports`**。
7. **收尾硬断言全过**：锁 `free`（两段锁包装退出后复检）；`device-ctl who` = 在线（Linux）`_b`；平板 `/tmp` 条目 17→17（本窗名 residue 0；唯一工具临时件 `/tmp/fixture-readback-restore.sh` 已清）；cell `/data/local/tmp/cell-readonly*`=0；屏态进入=退出（`drm_dpms=On bl_power=0 fb_blank=4`，未改）；未 commit/push。

---

## 1. 命令与时间线

| UTC | 步骤（`logs/`） | 结果 |
|---|---|---|
| 12:05:04 | `device-lock.sh bash scripts/run-window.sh` | acquired（holder pid 654433） |
| 12:05:04–05 | `00-preflight`（`device-ctl who`） | 在线（Linux）`_b` |
| 12:05:05–06 | `00b-preflight-extra` | 锁 BUSY（holder=本窗）；平板 `/tmp` 17 项（无本窗名）；屏态 `drm_dpms=On bl_power=0 actual_brightness=1024 fb_blank=4`（`effects/screen-status-pre.txt`） |
| 12:05:06–08 | `01-capture`：`ssh root@192.168.7.1 'sh -s' < scripts/cell-readonly.sh` | rc=0；6 节全部采集（`logs/01-capture.log`）；`adb devices` 只有 `10.177.0.2:5555 device`，无需 connect |
| 12:05:08 | `02-libc-copy`：`ssh … "adb -s 10.177.0.2:5555 exec-out cat /apex/com.android.runtime/lib64/bionic/libc.so"` | rc=0；`raw/cell-libc.so` 1,362,528 B，sha 与设备侧一致 |
| 12:05:08–10 | `03-postcheck` | who 在线 `_b`；`/tmp` 18 项（+1 为屏态适配器上传的 `fixture-readback-restore.sh`）；屏态同 pre；锁仍 BUSY；boot_id 同 |
| 12:05:59–12:06:00 | `device-lock.sh bash scripts/finish-window.sh` | acquired（pid 6547xx）；`04-ext-listing`（cell 外置目录只读列目录 + `/data/local/tmp/cell-readonly*`=0）；`05-cleanup-tool-tmp`（删 `fixture-readback-restore.sh`，`/tmp` 回 17 项、本窗名 0）；`06-final-who`（who 在线 `_b`；boot_id 同；屏态同） |
| 12:06:00 | 锁包装退出后 `device-lock.sh --status` | **free** |

关键命令（完整在 `logs/01-capture.log`）：
- `adb -s 10.177.0.2:5555 shell "pm path com.ProjectMoon.LimbusCompany"` → 3 条 `package:` 路径（base / split_UnityDataAssetPack / split_config.arm64_v8a）。
- `adb … shell "stat -c %s <path>"` 与 `sha256sum <path>`（base 1 s、config <1 s、Unity 1.45 GB <1 s —— cell 是同一台主机上的容器文件系统，读很快；均 rc=0）。
- `adb … shell "ps -A | grep LimbusCompany"` → 0 行。
- `adb … shell "ls -l /system/etc/seccomp_policy; cat <每个文件>; grep -rn -E 'socket|AF_NETLINK|netlink' …"`。
- `adb … shell "ls -l /system/lib64/libc.so; ls -l /apex/com.android.runtime/lib64/bionic/libc.so; find /apex -name libc.so; sha256sum …"`。
- `adb … shell "ls -ld /data/data/<pkg>; ls -la /data/data/<pkg>; ls -la /data/data/<pkg>/files; find /data/data/<pkg> -maxdepth 2 -iname '*kill*'"` 与 `/sdcard/Android/data/<pkg>` 只读列目录。

---

## 2. `raw/apk-compare.tsv`（逐项对照）

```
path	size_zuxos	size_cell	sha256_zuxos	sha256_cell	verdict
base.apk	34559864	34559864	27ebaf490ddf2a7f3b68744afbdbc957ae698d208d12a170787b1947d6a439df	27ebaf490ddf2a7f3b68744afbdbc957ae698d208d12a170787b1947d6a439df	same
split_UnityDataAssetPack.apk	1450719451	1450719451	36bb68e0b6a80bb063e2fd5454c23339c230319492a7a711dd4d9ba62d84114c	36bb68e0b6a80bb063e2fd5454c23339c230319492a7a711dd4d9ba62d84114c	same
split_config.arm64_v8a.apk	70592496	70592496	a37db6006e3055071b39c6ae8f503bca43651d4d8fbc4f2f838b6662837d4c18	a37db6006e3055071b39c6ae8f503bca43651d4d8fbc4f2f838b6662837d4c18	same
```

（ZUXOS 侧值来源：`integrity/evidence/zuxos-readonly-20261230/pull/manifest.tsv`；cell 侧：本窗 `logs/01-capture.log` §2。）

---

## 3. seccomp_policy 对照（`raw/seccomp-policy-compare.tsv`）

- cell 目录 6 文件：`code_coverage.arm{,.arm64}`（same）、`crash_dump.arm`（786 B `5eb837e1…9a9a`）、`crash_dump.arm64`（829 B `ffee1620…ee62`）、`mediacodec`（1294 B `5c952743…c71d`）、`mediaextractor`（1718 B `bb4304ca…c1e4`）；`gppservice.policy` **cell-missing**。
- cell `crash_dump.arm/arm64` 内容比 ZUXOS 版多出若干 syscall（arm 版含 `getrandom/getpid/getppid/gettid/ppoll/pipe2/openat/dup/close/lseek/getdents64/faccessat/readlinkat/recvmsg/recvfrom/setsockopt/sysinfo/uname/process_vm_readv/tgkill/rt_sigprocmask/rt_sigaction/rt_tgsigqueueinfo/madvise/munmap/getuid32/fstat64/geteuid32/getgid32/getegid32/getgroups32`，无任何 `socket`/`netlink` 规则行）；ZUXOS 对应文件更短（559/600 B）。
- `mediacodec`/`mediaextractor` cell 版用 `@include /apex/com.android.media/etc/seccomp_policy/{crash_dump.arm64,code_coverage.arm64}.policy`（ZUXOS 版 `@include /system/etc/seccomp_policy/...`）——与两侧系统版本差（17 vs 16）一致。
- **socket/AF_NETLINK**：cell 0 行；ZUXOS 仅 `gppservice.policy:55 socket: arg0 == AF_UNIX`（无 AF_NETLINK）。⇒ 两侧都无 AF_NETLINK 放行；**app 专用 seccomp filter 内容本身仍不可读**（需 root，**未证实**）。

---

## 4. libc（`raw/libc-info.txt` + `raw/cell-libc.so`）

- cell：`/system/lib64/libc.so` 是符号链接 → `/apex/com.android.runtime/lib64/bionic/libc.so`，1,362,528 B，sha256 `ca50882f8f3dd01821378d529740096f177f272f68bcb701759c727d50bcdae6`，BuildId `8b777b63cf5939692d106d72a1396cf4`（`file`：ELF aarch64 shared object for Android 37）。
- `/apex/com.android.runtime@1/lib64/bionic/libc.so` 同 sha；`hwasan/libc.so`（两处）1,698,672 B `ab4e87f2d47a8113a4cade29d1baca3c32cbd2910be806496257430545e92edc`。
- 拷贝件 `raw/cell-libc.so`（≤2 MB 门槛内，1362528 B，sha 复核同）。
- **ZUXOS 侧 libc sha256 未采集**（本窗设备范围仅 cell）⇒ 双侧 libc sha 同一性**未证实**；旁证 BuildId 不一致（ZUXOS logcat backtrace `85a16771…` vs cell `8b777b63…`）。

---

## 5. Seccomp 状态与 AppSealing 数据路径

- cell 现态：`ps -A | grep LimbusCompany` = 0 行 ⇒ `proc_seccomp=none`（未 launch、未 force-stop 任何进程）。
- 引用既有证据（`raw/cell-seccomp-citation.txt`，源文件 sha256 `243621d33e11f6c0079170a985ab4d3fa46fbb166ac7ff644b50e7c12cb3e69b`）：`Name: n.LimbusCompany / Pid: 2338241 / Uid: 10105 / Seccomp: 2 / Seccomp_filters: 1`（2026-12-28T06:52:27Z，droidloom-e1e2 baseline-pre-e1）。
- 与 ZUXOS 侧 pid 6512 `Seccomp: 2 / Seccomp_filters: 1` 同值；仍不能替代 filter 内容对照（**未证实**）。
- AppSealing 数据路径：`/data/data/com.ProjectMoon.LimbusCompany`（drwx------ u0_a105）`ls`/`find` 均 `Permission denied`（**denied**，未绕过）；`/sdcard/Android/data/com.ProjectMoon.LimbusCompany/` 可列：`cache/UnityShaderCache`、`files/{Unity,il2cpp}`，无 `*kill*` 名，`.sealing_reports` 名不在可见列表且探测返回 `Invalid argument`。未读取/写入/删除 `.sealing_reports`。

---

## 6. 边界与收尾硬断言（逐条）

1. **持锁**：两段均 `device/scripts/device-lock.sh bash …` 包裹；窗口内 `--status` = BUSY holder=本窗（`logs/00b-preflight-extra.log`）；收尾（两段均退出后）`--status` = **free**。
2. **slot 零切换 / 无 launch**：未调用 `slot-switch.sh`/`fastboot`/`am start`/`am force-stop`；`device-ctl who` 前后均「在线（Linux）active槽 `_b`」。
3. **只碰 cell（adb -s 10.177.0.2:5555）**：脚本内 ADB 常量唯一；未调用 `HA2EXB0E`、未碰 P40（`MDX5T20730009849` 仅 label 出现）、未碰 vivo。
4. **未写删 `.sealing_reports`**：全程未读写删该目录（仅在 app 外置存储探测目录名，返回 Invalid argument）。
5. **`/tmp` 0 新增残留**：平板 `/tmp` 17 项（pre）→ 18（post，`+fixture-readback-restore.sh`）→ 17（清后）；本窗名 `/tmp/cell-readonly-compare*`、`/tmp/cell-ro-*` 恒 0；cell `/data/local/tmp/cell-readonly*`=0（`raw/final-state.txt`）。
6. **屏态未改**：进入 `drm_dpms=On bl_power=0 actual_brightness=1024 fb_blank=4`，退出逐字段相同（`effects/screen-status-pre.txt`/`-post.txt`）；说明：进入时**非 blank**（设备在两窗之间重启过，boot_id 由 `d89290a3…` 变 `dda35772…`），按「不改屏态」保持原样并记录。
7. **原件不覆盖**：新目录 `integrity/evidence/cell-readonly-compare-20261230/`；未动既有证据/报告/脚本。
8. **零 git 动作**：未 commit/push/stage。

---

## 7. 未证实 / 仍缺项 / ERRATA

- **未证实**：app 自身 seccomp filter 实际规则（两侧都只有 `Seccomp:2/filters:1` 状态位与系统 policy 目录）；ZUXOS 侧 libc sha256（本窗未采，仅 logcat BuildId 旁证不同）；cell `gppservice.policy` 缺失的系统原因（未查 APEX/系统镜像来源）。
- **已证但对齐混杂**：APK 三件双向 `same` ⇒ 「同 app 同版本 1.122.0」成立；但两侧 **Android 版本不同**（cell 17/sdk 37 vs ZUXOS 16/sdk 36，`getenforce` Disabled vs Enforcing，libc BuildId 不同），C3/C1 对照时须显式带此混杂因子。
- **denied 项**：`/data/data/com.ProjectMoon.LimbusCompany`（及 `files/`、`find *kill*`）→ Permission denied（未绕过）。
- **ERRATA**：`functions.ls /sdcard/.../files/.sealing_reports` 返回 `Invalid argument`（FUSE/sdcardfs 对不存在路径的报错形态），故「未见该目录名」而非「确认不存在」；`ls /data/data/<pkg>/files` 同报 `Invalid argument`（因父目录无权访问）。
- 后续建议（不在本窗动作）：若需 ZUXOS libc sha 对照，另开 ZUXOS 只读小窗按同一命令口径取 `/apex/com.android.runtime/lib64/bionic/libc.so` size+sha256。
