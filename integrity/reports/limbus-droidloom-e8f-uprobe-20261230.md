# Limbus droidloom cell：E8-F 部署窗 + AppSealing 1.122 **20063 判定块** 14 点 uprobe 运行期实测 — 2026-12-30

- 任务：用户已允许继续；**零写（仅临时 tracefs uprobe + 临时 E8-F 部署后回滚）设备窗**，直接观测 `libcovault-appsec.so` 的 20063 判定块（`0x988c4–0x98e18`）在 cell 里逐道门/逐步是否命中，定位 H1 netlink 探针。
- 设备：TB322FC/elden，Linux 槽 `_b`（`device-ctl who`：在线（Linux），kernel `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`）；**boot_id `80558b2c-c7d4-49a3-a333-2b45193de9b7` 全窗未变**；cell adb `10.177.0.2:5555`。
- 设备窗口：2026-12-30 **08:24:12–08:24:52 UTC**（40 s）。整笔持 `device/scripts/device-lock.sh`（`run-window.sh` 自持锁：未持锁时自重入 `device-lock.sh -w 600 bash $0`，`DEVICE_LOCK_HELD=1` 透传；远端全经 `device/scripts/device-ctl ssh/put/get`；设备侧 POSIX sh 整文件 `put` 到 `/tmp` 再 `sh`）。
- 证据根：`integrity/evidence/droidloom-e8f-uprobe-20261230/`（`scripts/` 9、`logs/` 每步原始日志、`device-results/` 回拷（`device-results.tar.gz` sha256 `b53db4202dc8dca4cd51a343e5baea7b95045979b0b1ee8fe543df29805caac1`，45,289 B 解包）、`restore/` 屏态）。
- 边界（全部遵守）：整窗持锁；**只临时换 `/usr/bin/droidloom-supervisor` + `/usr/bin/droidloomd` 两件（先新备份，后已回滚）**；不改 cell.json/GPT/分区/boot/固件；不 fastboot/EDL/切槽；不写不删 `.sealing_reports`（只读哈希 + 只读拷贝新增件）；不 ptrace/Frida/LD_PRELOAD；只 tablet 侧 `adb -s 10.177.0.2:5555`；不 launch ZUXOS；**未 commit/push/外发**。

## 0. 结论（数字先行）

1. **trace：14 个探针全部命中、各 1 次、共 14 条事件，按静态块序严格线性走完整个 20063 块**（`trace-raw.txt`：entries **14/14** 无覆盖，26 行 / 1,641 B；`event-counts.txt`）：

| # | 事件（探针地址） | 计数 | 时序（trace 本地时钟，Thread-3 tid 325562） |
|---|---|---|---|
| 1 | `b63_branch` `0x98078`（`cbz w23,0x988c4` 守卫） | **1** | 11796.863491 [CPU4] |
| 2 | `b63_enter` `0x988c4`（块入口） | **1** | 11796.867816 |
| 3 | `b63_g12pass` `0x988ec`（两全局 >29 已过） | **1** | 11796.867818 |
| 4 | `b63_cpuabi` `0x989e8`（ENV_CPU_ABI 门已过） | **1** | 11796.867820 |
| 5 | `b63_state` `0x98a04`（state[2050]!=1 已过，进 ALL_DEVICE 表） | **1** | 11796.867821 |
| 6 | `b63_nl_socket` `0x9f0a4`（netlink 探针体入口） | **1** | 11796.867830 |
| 7 | `b63_nl_cmn` `0x9f0dc`（`cmn w0,#-1`，socket 形状调用刚返回） | **1** | 11796.867841 |
| 8 | `b63_nl_sockok` `0x9f0e4`（socket ≠ −1，落过 `b.eq`） | **1** | 11796.867842 |
| 9 | `b63_send_ret` `0x98c4c`（`cmp x23,#20`，send/close 后） | **1** | 11796.867872 |
| 10 | `b63_sendne` `0x98c50`（`b.ne 0x98e18` 指令本身被到达） | **1** | 11796.867874 |
| 11 | `b63_send20` `0x98c54`（b.ne 落空 ⇒ **send 返回 20**） | **1** | 11796.867875 |
| 12 | `b63_gate628` `0x98ca8`（`+628` 非 0，进报告段） | **1** | 11796.867876 |
| 13 | `b63_emit` `0x98d04`（`mov w2,#0x4e5f` ErrCode 20063 发射） | **1** | 11796.867878 |
| 14 | `b63_exit` `0x98e18`（块结束，report+alarm/setitimer 后） | **1** | 11796.878111 [CPU2] |

   → **所有门全过：0 处 skip；0 处 `!=20`；0 处阻塞**。块内主序 11796.867816→.867878 = **62 µs**（`branch→enter` 前 4.325 ms 间隔与 `emit→exit` 10.233 ms 间隔见 §3 注）；`b63_sendne` 是「到达 b.ne 指令」的探针（uprobe 在指令执行前触发），其是否跳转由 `b63_send20`=1 判定为**未跳转**。
2. **每道门实测 = 通过（H1..H5 逐条定位）**：
   - **H1 netlink 探针（最可能候选）**：cell **不阻塞**——`b63_nl_socket=1` → `b63_nl_cmn=1` → **`b63_nl_sockok=1`**（socket 非 −1）→ `b63_send_ret=1` → **`b63_send20=1`**（send 返回 20 字节）。⇒ 「cell 侧socket/send 被拒（seccomp/SELinux）」**被运行期否证**；ZUXOS 侧是否拒（H1 的另一半）本窗**未测/仍未证实**，但成为唯一剩余差异类别（H2–H5 在 cell 已确认通过）。
   - **H2 `*0x194024/*0x194020 > 29`**：`b63_g12pass=1` ⇒ **两全局运行期确实 > 29**（静态「初值 −1 会跳整块」的疑点被否证，cell 运行期已写）。
   - **H3 `ENV_CPU_ABI` 豁免**：`b63_cpuabi=1` ⇒ 未命中 `"x86_64"`（门通过；对 ZUXOS arm64 同理）。
   - **H4 `state[2050]=='1'`**：`b63_state=1` ⇒ state[2050] ≠ `'1'`。
   - **H5 ALL_DEVICE 表 / `+628`**：探针体入口 `b63_nl_socket=1` ⇒ ALL_DEVICE 表扫描**未命中**（未走 0x98e18）；`b63_gate628=1` ⇒ **配置字节 `+628` 非 0**（E11-628 面在 cell 已实测）。
3. **20063 确认（三路一致）**：
   - `.hkr` 新建 `2026-12-30PM042432.hkr`（773 B，sha `0d0201ec6b9a0f707679e3338102fabafe3d31b362021ff843e82974556482c9`）：**`Root_Detection=1`、`ErrCode=20063`、`msg$%^[20063] …/#@!/`（尾无 `-1 / 0`）、`hackingDetectedTimeFromLaunch=83`**；同批 `.ro` `ErrCode=20061`、`.str` `ErrCode=-1`。
   - logcat：`appsealing_lines=6`、**`kill_process_lines=1`**、`kill_20063_lines=1`、**`kill_20059_lines=0`**、`limbus_died_lines=1`：`16:24:32.258 E AppSealing: !!!!!!!!!!! Kill Process ..........................[20063]`（t0 `08:24:32.070102Z` + **188 ms**）；`Process … (pid 1455) has died` 16:24:35.314，`Zygote: exited due to signal 14 (Alarm clock)`。
   - 存活：`first_seen_ms=132`、`dead_ms=3627`、`loop_end_ms=3641`、`alive_at_end=0`。
   - **基址佐证**：logcat `ASBA:0xffc81ea00000` = trace 里 `b63_enter (0xffc81ea988c4) − 0x988c4`；`b63_emit (0xffc81ea98d04) = +0x98d04` ⇒ 探针偏移与静态反汇编地址、运行时装载基址三者对齐。
4. **探针布置**：`uprobe_added_count=14 expected=14`（全部 `p:uprobes/b63_*` 注册成功，见 `device-results/capture/uprobe-events.txt`）；探针文件 `/proc/323238/root/data/app/~~JXw5XxtQhLfWNpgBjVrOPA==/com.ProjectMoon.LimbusCompany-NW7RkNN7vIqtgPilJhtYOw==/lib/arm64/libcovault-appsec.so`（inode 598019，1,774,064 B，sha256 `ddc0a18a…f2a4` = 预期）；cell init pid **323238**（E8-F 状态）。
5. **E8-F v3 部署 READY（只换 pair 两件）**：`/usr/bin/droidloom-supervisor` `9ea1173c…efbc` → **`c0d79c58…926c24`**，`/usr/bin/droidloomd` `e11034dd…3c3` → **`d3178ca3…681f6`**（`install -m0755` 读回 = 物料 = 预期）；`droidloom-wayland` `0227461c…410b` 未变；interposer `c4e9e187…d5a944` 未变；`/usr/bin/droidloom*` 10 件 0 零字节；停后 `supervisor_comm_count=0`；**双绿** `primary_green=1`（8 s）+ `ctl_status_ready=1`；`journal_panic_lines=0`、`journal_selinux_lines=0`、`failed_units=0`；**真重启** `true_restart=1`（`system_server` pid `209536→323789`、etimes `4202→6`）；`boot_id`/`cell.json`（`b5b32135…d147`）未变。
6. **回滚干净（ROLLBACK_RESULT=READY + READBACK_RESULT=ROLLBACK_CLEAN）**：新备份 `/root/droidloom-backup-e8f-uprobe-20261230T082412Z`（12 项 = 10 件 + `SHA256SUMS.before` + `cell.json.sha256`；`backup_zero_byte=0`；建时 `-c` 10/10）；`cp -a` 恢复后 **`sha256sum -c SHA256SUMS.before` 10/10 成功**（`restore_sha_check_rc=0`）；在役回读 supervisor `9ea1173c…efbc`、droidloomd `e11034dd…3c3`、wayland `0227461c…410b`、interposer `c4e9e187…d5a944`；双绿（8 s + ctl ready）、`true_restart=1`（`system_server` pid `323789→327202`、etimes `13→6`）、`failed_units=0`、`journal_panic_lines=0`；`boot_id`/`cell.json` 未变；cell 读回 `stat /sys/fs/selinux/load|enforce|selinux` **全 rc=1 ENOENT**、`/selinux_version` rc=1、`mounts_lines=332`、`droidloom=94`、`getenforce=Disabled`。
7. **终态 / 收尾**：`boot_id` 未变；`droidloomctl` = `cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；`/usr/bin/droidloom*` 10 件在役 sha = 备份 sha；`cell.json` `b5b32135…d147`；interposer `c4e9e187…d5a944`；**tracefs 复原** `buffer_size_kb=7 tracing_on=1 kprobe_events_bytes=0 uprobe_events_bytes=0 uprobe_dirs=0 kprobe_dirs=0 trace_bytes=515`（= 窗 3 复原态 / 本窗 preflight 同值）；平板 `/tmp` **`TMP_CLEAN_REMAINING=0`**；屏态 **`screen_teardown=PASS`**（`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`、`verdict=PASS`）；`device-ctl who` 终态在线（Linux）`_b`；`qbootctl -c` = `_b`、`qbootctl -n b` = `SLOT _b: is marked successful`。
8. **`.sealing_reports` 零写零删（只读对账）**：preflight **45** 件 → 启动前 45 → 启动后 **48**（`new=3`：`2026-12-30PM042432.{hkr,ro,str}`，`removed=0`）；基线 45 件前后 sha 逐一相等（`diff` 只出 3 行 `>`）；新增 3 件为 App 自建，本任务仅只读 `sha256sum` + `cp -p` 拷到 evidence。
9. **异常（2 条，均不影响证据）**：① `run-window.sh` 的 `capture_ok=0` 是**宿主侧标记误判**：采集脚本 `exec > "$LOG"` 把 stdout 全写进设备侧日志，所以 `tee` 的 console 里没有 `cell-uprobe-b63 (b63) end` 行；设备侧日志 `cell-uprobe-b63-b63.log` 含完整读数与 end 行，`__STEP_RC=0`，trace/计数/summary 齐全。② 回滚脚本开头的 `backup_sha_check_before` `rc=1` 属**预期**（当时在役是 E8-F pair，故只有 supervisor/droidloomd 两件与备份不符），恢复后 `restore_sha_check_rc=0`（10/10）。
10. **状态总账**：20063 判定块 **cell 侧逐门运行期实测完成（14/14 事件，全门通过，0 skip）**；H1 的「cell 侧 socket/send 被拒」**已否证**，H2–H5 在 cell **已实测通过**；20063 根因（为何 cell 触发而 ZUXOS 不触发）**未解**，剩余可测面 = ZUXOS 侧 netlink 结果（`0x9f0dc` 之后是否 −1）与门 1/2 的双侧运行期值；设备已回滚到原 pair，**不 keep**；零常驻改动（备份目录按约定留在 `/root`）；未 commit/push/外发。

## 1. 探针表（地址已核指令边界：`aarch64-linux-gnu-objdump -d` 14/14 命中）

| 事件 | 偏移 | 静态含义 | 计数 |
|---|---|---|---|
| `b63_branch` | `0x98078` | `cbz w23,0x988c4`（w23 = `[latch+44]&0x10`）；`enter=1` ⇒ 跳转成立 ⇒ w23==0 ⇒ 20059 latch 未被置位 | 1 |
| `b63_enter` | `0x988c4` | 20063 块入口 | 1 |
| `b63_g12pass` | `0x988ec` | 两个 `b.le 0x98e18` 均过（`*0x194024>29` ∧ `*0x194020>29`） | 1 |
| `b63_cpuabi` | `0x989e8` | `ENV_CPU_ABI` 门过（未命中 `"x86_64"`） | 1 |
| `b63_state` | `0x98a04` | `state[2050] != '1'` 过，进入 ALL_DEVICE 表扫描 | 1 |
| `b63_nl_socket` | `0x9f0a4` | ALL_DEVICE 未命中 → 探针体入口（`f(0x10,0x3,0)` 前） | 1 |
| `b63_nl_cmn` | `0x9f0dc` | `cmn w0,#-1`（socket 形状调用已返回） | 1 |
| `b63_nl_sockok` | `0x9f0e4` | `b.eq 0x98e18` 落空 ⇒ socket 返回值 ≠ −1 | 1 |
| `b63_send_ret` | `0x98c4c` | `cmp x23,#0x14`（send/close 后） | 1 |
| `b63_sendne` | `0x98c50` | 到达 `b.ne 0x98e18` 指令（是否跳转见下行） | 1 |
| `b63_send20` | `0x98c54` | b.ne 落空 ⇒ **x23 == 20**（send 返回 20） | 1 |
| `b63_gate628` | `0x98ca8` | `ldrb [x0,#628]; cbz` 落空 ⇒ 配置字节 `+628 ≠ 0` | 1 |
| `b63_emit` | `0x98d04` | `mov w2,#0x4e5f`（ErrCode 20063 唯一发射点） | 1 |
| `b63_exit` | `0x98e18` | 块结束（skip/正常结束共用的汇点） | 1 |

- 缺失的 skip 事件：`b63_exit` 只 1 次且**在 `b63_emit` 之后 10.233 ms** ⇒ 本次走的是「report → alarm(14) → setitimer → 汇点」，**没有任何一次提前 skip**（若在任一门前跳过，`b63_exit` 会先于 `b63_emit` 出现或 `b63_*` 后续为 0）。

## 2. 运行期事件序（`device-results/capture/trace-raw.txt` 原文）

```
        Thread-3-325562  [004] DBZff 11796.863491: b63_branch: (0xffc81ea98078)
        Thread-3-325562  [004] DBZff 11796.867816: b63_enter: (0xffc81ea988c4)
        Thread-3-325562  [004] DBZff 11796.867818: b63_g12pass: (0xffc81ea988ec)
        Thread-3-325562  [004] DBZff 11796.867820: b63_cpuabi: (0xffc81ea989e8)
        Thread-3-325562  [004] DBZff 11796.867821: b63_state: (0xffc81ea98a04)
        Thread-3-325562  [004] DBZff 11796.867830: b63_nl_socket: (0xffc81ea9f0a4)
        Thread-3-325562  [004] DBZff 11796.867841: b63_nl_cmn: (0xffc81ea9f0dc)
        Thread-3-325562  [004] DBZff 11796.867842: b63_nl_sockok: (0xffc81ea9f0e4)
        Thread-3-325562  [004] DBZff 11796.867872: b63_send_ret: (0xffc81ea98c4c)
        Thread-3-325562  [004] DBZff 11796.867874: b63_sendne: (0xffc81ea98c50)
        Thread-3-325562  [004] DBZff 11796.867875: b63_send20: (0xffc81ea98c54)
        Thread-3-325562  [004] DBZff 11796.867876: b63_gate628: (0xffc81ea98ca8)
        Thread-3-325562  [004] DBZff 11796.867878: b63_emit: (0xffc81ea98d04)
        Thread-3-325562  [002] DBZff 11796.878111: b63_exit: (0xffc81ea98e18)
```

- 一次 launch 只 1 次走块（`Thread-3` = AppSealing 判定线程，tid 325562，与 `pids.tsv` 中主进程 325539 的线程表一致）；14 条事件**全来自同一线程**，无其它进程/重复命中。
- `emit→exit` 10.233 ms：与静态后接 `alarm(14)`/alarm-GOT 字节校验/`setitimer` 及 `report()` 落盘（写 `.hkr`）一致；期间 CPU 004→002 迁移。
- `branch→enter` 4.325 ms：静态是 `cbz` 立即跳到 `0x988c4`，间隔原因**未证实**（疑为调度延迟/首次 uprobe 命中开销），不影响门序判定。

## 3. 逐门判定（静态条件 × 运行期事件）

| 门（静态） | 判定事件 | cell 实测 | 结论 |
|---|---|---|---|
| guard `cbz w23`（20059 latch bit 0x10） | branch=1 ∧ enter=1 | **过**（w23==0） | 20059 未发（`kill_20059_lines=0`） |
| `*0x194024>29 ∧ *0x194020>29` | g12pass=1 | **过** | H2：cell 运行期两值 > 29 |
| `ENV_CPU_ABI` 不含 `x86_64` | cpuabi=1 | **过** | H3：未豁免 |
| `state[2050] != '1'` | state=1 | **过** | H4：非 `'1'` |
| ALL_DEVICE 表未命中 | nl_socket=1 | **过**（未命中） | H5-表：cell 表不匹配 |
| `f(0x10,0x3,0) != -1`（socket 形状） | nl_sockok=1 | **过** | **H1-cell：socket 成功，非被拒** |
| send 返回 == 20 | send20=1（sendne 到达但未跳） | **过**（x23==20） | **H1-cell：send 未被拒/未被截断** |
| `+628 != 0` | gate628=1 | **过** | H5-628：字节非 0 |
| 发报 `mov w2,#0x4e5f` | emit=1（+ exit=1 在后） | **命中** | ErrCode 20063 发射 |

→ **20063 在 cell 是「全门通过」的默认结果**：任何单门豁免（H2–H5 或 +628）在 cell 当前值下都不成立；要消除 20063 必须改这些输入之一，或让 20063 前的 netlink 探针像 ZUXOS 那样失败（H1-ZUXOS 面）。

## 4. 阶段读数对照

| 阶段（UTC 08:24:..） | 在役 pair（supervisor / droidloomd） | 双绿 | `true_restart` | boot_id | cell.json | 摘要 |
|---|---|---|---|---|---|---|
| 01-preflight .20 | `9ea1173c…` / `e11034dd…` | ctl ready | — | `80558b2c…` | `b5b32135…` | 10 件 0 零字节；interposer `c4e9e187…`；sealing 45；cell `selinux` 3 stat rc=1；mounts 332 / droidloom 94；`getenforce=Disabled`；`/selinux_version` rc=1；`qbootctl -n b` = successful；tracefs 7/1/0/0 |
| 02-backup .21 | 同上 | — | — | — | — | `/root/droidloom-backup-e8f-uprobe-20261230T082412Z`：12 项，0 零字节，`-c` 10/10 |
| 03-upload-verify .21 | — | — | — | — | — | 物料 sha = 预期（`c0d79c58…` / `d3178ca3…`） |
| 04-deploy .21–.31 | **`c0d79c58…` / `d3178ca3…`** | 8 s + ctl ready | **1**（pid 209536→323789，etimes 4202→6） | 未变 | 未变 | failed 0、journal panic 0、journal selinux 0 |
| 05-uprobe-capture .31–.37 | 同上 | — | — | 未变 | — | **14/14 事件**；`.hkr` 20063 / `Kill Process[20063]` / `kill_20059=0`；`first_seen=132 ms` `dead_ms=3627`；sealing 45→48 |
| 06-rollback .37–.47 | **`9ea1173c…` / `e11034dd…`**（恢复） | 8 s + ctl ready | 1（pid 323789→327202，etimes 13→6） | 未变 | 未变 | `-c` 10/10（`restore_sha_check_rc=0`）；failed 0；panic 0 |
| 06b-cell-readback .47 | 同上 | — | — | — | — | `load/enforce/dir` stat rc=1；`selinux_version` rc=1；mounts 332 / 94；`getenforce=Disabled`；`READBACK_RESULT=ROLLBACK_CLEAN` |
| 06c-tracefs-readback .48 | 同上 | ctl ready | — | 未变 | `b5b32135…` | **7 / 1 / 0 B / 0 B**；uprobe_dirs=0 kprobe_dirs=0 trace_bytes=515；三件 sha = 备份 |
| 08-cleanup .48 | — | — | — | 未变 | — | `rm_rc=0`；`TMP_REMAINING=1`（剩 scripts 目录）→ 08b 删后 **`TMP_CLEAN_REMAINING=0`** |
| 09-teardown .49 | — | — | — | — | — | `screen_teardown=PASS`（`drm_dpms=Off`、`bl_power=4`、`fb_blank=4`） |
| 10-who .52 | — | — | — | — | — | 在线（Linux）`_b` |

- 备注：`01-preflight` 时 `TMP_THIS_WINDOW_REMAINING_PRE=3` 是本窗自己在 00-upload 先建的 `RS`/`MAT`/`WIN` 三个目录（不是残留）。
- logcat 关键行（`device-results/capture/logcat/appsealing-extract.txt`）：
```
16:24:32.098 I ActivityManager: Start proc 1455:com.ProjectMoon.LimbusCompany/u0a105 for top-activity
16:24:32.123 I AppSealing: ASBA:0xffc81ea00000
16:24:32.258 E AppSealing: !!!!!!!!!!! Kill Process ..........................[20063]
16:24:35.314 I ActivityManager: Process com.ProjectMoon.LimbusCompany (pid 1455) has died: fg TOP
16:24:35.317 I Zygote : Process 1455 exited due to signal 14 (Alarm clock)
```
- `.hkr` 关键字段（`device-results/capture/baseline/hkr-ro-fields.txt`）：
```
== 2026-12-30PM042432.hkr size=773 sha=0d0201ec…482c9
Root_Detection$%^1 … ErrCode$%^20063 … msg$%^[20063] Launching the App on rooting device is not allowed. The APP will be closed./#@!/ … hackingDetectedTimeFromLaunch$%^83
```

## 5. 证据索引（`integrity/evidence/droidloom-e8f-uprobe-20261230/`）

| 路径 | 内容 |
|---|---|
| `scripts/{run-window.sh,preflight.sh,backup.sh,deploy-e8f.sh,cell-uprobe-b63.sh,rollback-e8f.sh,cell-readback.sh,tracefs-readback.sh,cleanup.sh}` | 宿主驱动（自持锁）+ 8 个设备侧 POSIX sh（`backup/deploy/rollback/cell-readback` 复用 e8f 窗模板；`preflight` 改为严格只读；`cell-uprobe-b63` 为 14 探针采集） |
| `logs/00-state.txt`、`logs/00-upload.log` … `logs/10-who-final.log`、`logs/EXPECTED-e8f.sha256` | 每步原始日志与 `__STEP_RC` |
| `device-results/preflight.txt`、`backup.log`、`deploy.log`、`rollback.log`、`cell-readback-after-rollback.log`、`tracefs-readback.txt` | 设备侧读数回拷 |
| `device-results/capture/` | `trace-raw.txt`（14 事件）、`event-counts.txt`、`uprobe-events.txt`（14 条注册原文）、`summary.txt`、`launch.txt`、`am-start.txt`、`pids.tsv`、`cell-uprobe-b63-b63.log`（全量设备日志）、`logcat/{logcat-dump.txt,appsealing-extract.txt}`、`baseline/{sealing-before.sha256,sealing-files-before.tsv,hkr-ro-fields.txt}`、`sealing/{sealing-after.sha256,new-paths.txt,removed-paths.txt,files/…}` |
| `device-results/deploy/`、`device-results/rollback/`、`device-results/cell-readback-after-rollback/` | journal/failed/procs、恢复后 sha、cell 读回原文 |
| `restore/screen-teardown-droidloom-e8f-uprobe.txt` | 屏态收尾读数（PASS） |
| `device-results.tar.gz` | 设备侧 tar 原件（sha256 `b53db420…caac1`，45,289 B） |

## 6. 复跑入口

```sh
cd /home/xuqianhui/y700-elden
# 整窗（自持 device-lock；LOCK_WAIT 默认 600；约 40 s）
LOCK_WAIT=600 device/scripts/device-lock.sh -w 600 bash \
  integrity/evidence/droidloom-e8f-uprobe-20261230/scripts/run-window.sh
# 只读复核
device/scripts/device-ctl who
device/scripts/device-lock.sh --status
```

## 7. 未证实 / 边界

1. **ZUXOS 侧 netlink 结果未测**：本窗只测 cell；H1 的「ZUXOS Enforcing/untrusted_app 被拒」仍是**未证实**（cell 侧已否证被拒）。
2. `0x9f0a4/0x98be8/0x98c20` 三处间接 callee 身份（socket/send/close）仍按参数形状**推断**（本窗以「返回值 20 与 `cmn −1` 落空」增加旁证，但未解析 GOT）。
3. `0x194024/0x194020` 的运行期写入者仍**未定位**（本窗只证运行期 > 29）。
4. `branch→enter` 4.325 ms 间隔原因**未证实**（与本块门序无关）。
5. `+628` 的写入点/语义（E11-628）仍**未定位**（本窗只证 cell 该字节非 0）。
6. 20063 之后（`0x98f08` mounts / `0x99110` 二次表扫）未布探针，属 E9/E10 面。
