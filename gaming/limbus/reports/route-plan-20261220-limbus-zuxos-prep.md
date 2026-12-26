# 路线 6：原厂安卓 ZUXOS + root 捕获 Limbus 反作弊探测信号 —— 纯主机侧备料与门序设计（2026-12-20）

> 性质：**纯主机侧备料与门序设计**。本轮**零设备动作**：未 ssh / 未 adb / 未 fastboot / 未 EDL(qdl) / 未 device-lock / 未 launch / 未重启 / 未写任何设备文件；未外发、未推送。
> 写面 = 本文件（+ 本地中文标题 commit，不 push）。**未改** `scripts/`、`patches-userland/`、`TASKS/`、既有 `reports/limbus-*`。
> 证据分级：**[实测-本轮]**（本仓主机命令输出，见 §4）/ **[既有实证]**（复用本仓与设备主仓既有报告判词，不重推）/
> **[设计-待上机]**（本轮落盘的门序/方案，尚未在设备执行）/ **[未证实]**（证据不足，不得当结论）。
> 只读参考：设备主仓 `reports/android-line-history-retrospective-20261219.md`、`reports/android-line-history-followup-20261220.md`、
> `reports/android-aslot-rawdump-rootcause-20261218.md`、`reports/android-clean-boot-route-20261219.md`、`reports/android-line-gate-drafts-20261219.md`、
> `reports/limbus-rootcap-*`、`TASKS/HUMAN.md`（H57）、`TASKS/next/T57.md`。本仓材料：`README.md`、`TRAJECTORY.md`、`reports/limbus-*`、
> `scripts/limbus-rootcap/**`、`patches-userland/limbus-rootcap-*/**`。

---

## 0. 结论（一页）

1. **捕获套件的主机侧备料是齐的，但从未在真机跑过** [既有实证 + 实测-本轮]：本仓 `scripts/limbus-rootcap/` 6 个脚本自测 6/6 PASS（89/89 检查项）；
   r121 设备补包自测 14/14 + 21/21；r127 分类器自测 22/22；三份设备包 `sha256sum -c` = 20/20、4/4、2/2；离线 `--plan` rc=0。
   但 **R1–R4（含 U3/U4/U5 运行期采样）一次都没有执行**——原因不是套件缺件，而是**目标环境（可启动的原厂 ZUXOS a 槽）从未进过桌面**。
2. **原厂 ZUXOS 侧当前有两道独立门槛（不是 root 问题）**：
   - 门槛 A：**原厂 ROM 包内 `com.android.ondevicepersonalization.capex` 损坏**（deflate 流全零段 = rawprogram 14 扇区空洞 → apexd 不挂载 → BOOTCLASSPATH 50 vs 51 → zygote `NoClassDefFoundError` 循环，卡开机动画）[既有实证，设备主仓 rawdump 报告 §4/§6]；
   - 门槛 B：`metadata` 根 inode 损坏（r121 a 槽启动写坏）与 `vbmeta_system_a` hashtree 尺寸不匹配（原厂按 11.25 GiB 算 vs 机上是 5296 MiB slim super）[既有实证]。
   2026-12-18 的 E-I（换入完好 capex 5 段）**写入/读回成功但启动结果未取得**（观测只到 +14 s，无 `post/result.txt`）；`sys.boot_completed=1` 在 a 槽**从未取得过** [既有实证]。
3. **12-19 只读复核给出的盘面与「已复位」记载矛盾** [既有实证，设备主仓 clean-boot 路线报告 §2.3]：盘上 capex 5 段 sha = `e-i/rb/`（看似完好 GSI 件），
   ≠ `e-i/pre/`；super 上 20 KiB debug adb 补丁 5/5 块仍在；`vbmeta_a` = 自签 flags=1；`boot_a` = 原厂 Android boot；`boot_b` 未动；`misc` 全 0；当前 Linux 在 `_b`。
   ⇒ **a 槽现在能不能进桌面 = 未知**，只能靠「最后一次做」的单发带观测尝试去测；**本轮不预设、不写入**。
4. **门序铁律（本报告核心）= 上机必须最后做**：主机备料（G0）→ 只读现态与风险对账（G1）→ E-I capex 判定与处置（G2）→
   super/userdata 写盘风险闸（G3）→ 备份充分性闸（G4）→ fastboot/EDL 通道闸（G5）→ **单发 a 槽启动尝试（G6，唯一写面 = 槽激活位）** →
   桌面稳定 → **root 刷入（G7）** → root 目标只读取证（G8）→ Limbus 基线 + ftrace + 内存 dump 捕获（G9）→ 可选单变量注入（G10，须逐项批准）。
   任一「失败即停阈值」命中就停手上报，**不追写第二发、不自行 `setenforce 0`、不整包线刷、不 `fastboot -w`、不复用 `fastboot --set-active`**。
5. **本轮的静态判词**：路线 6 在**主机侧已具备执行条件**，但在**设备侧被门槛 A/B 与盘面未知项挡住**；下一步的**第一个实质动作必须是一次只读现态对账（G1）**，
   而不是刷写。任何写操作（E-I 重写、槽激活、root 刷入、APK 安装）都需要父/用户裁定 + 备份 + 读回判据。

---

## 1. 现有 rootcap 捕获套件能力 / 不足汇总

### 1.1 清单与自测（[实测-本轮]，本仓）

| 组件 | 位置 | 能力（可检点） | 本轮实测 |
|---|---|---|---|
| `device-ftrace-rootcap.sh` | `scripts/limbus-rootcap/`、`patches-userland/limbus-rootcap-20261215/` | kprobe + uprobe + syscall-enter 布点；`--plan/--place/--anchor/--cleanup`；环形缓冲硬上限 4096 KiB/CPU（默认 2048，`PITFALLS #843`）；窗口 `0.2 ≤ start < end ≤ 2.8`；`--cleanup` 打印 `TRACE_CLEANED` | 自测 19/19 PASS |
| `device-mem-dump.sh` | 同上 | 非 ptrace `/proc/<pid>/mem`（page 对齐 `dd`）；`/proc/<pid>/{status,environ,maps,mounts,mountstats,cmdline}` 快照；`TracerPid==0` 判据；`.sealing_reports` 只读全枚举 + 拷出；dump 上限 256 MiB | 自测 17/17 PASS |
| `host-r1-readonly.sh` | `scripts/limbus-rootcap/` | R1 只读基线；serial 自动认领唯一本机（不按 SN 区分）；他人机 forbidden 必 RED；无本机在线 → `BLOCKED` rc=3 | 自测 18/18 PASS |
| `host-parse-trace.py` | 同上 | trace → in_window(0…+0.2 s) / dump_window(+0.2…+2.8 s) / out_of_window / non_app 分桶 TSV；坏行/空集 RED | 自测 16/16 PASS |
| `host-diff-props.py` | 同上 | 属性读取集 diff（T57 droidloom 13 键基线 vs 捕获集） | 自测 12/12 PASS |
| `host-scan-memory-strings.py` | 同上 | 内存 strings 35 关键词（prop 11 / root 12 / detection 12）；`CLEAN`/`HITS`/`RED` | 自测 7/7 PASS |
| `device-preflight.sh` | `patches-userland/limbus-rootcap-r121-20261217/` | R3/R4 只读前置门；`--probe-write` 写探针测 SELinux 对 tracefs 的可写性 | 自测 14/14 PASS |
| `device-window-sampler.sh` | 同上 | 设备侧窗内采样 `--run`（等 pid → snapshot → dump-mem）；`--family-tids`；`--wait-death`；`WINDOW_OK/WINDOW_MISSED(rc4)/SAMPLE_RED(rc5)` | 自测 21/21 PASS |
| `probes-stock-r121.spec` | 同上 | 用 stock 259 真值偏移的 kprobe+uprobe 探针说明书（kprobe 参数位已修为 `+0($arg2)`） | 离线 `--plan` rc=0（本仓实测） |
| `host-u345-classify.py` | `patches-userland/limbus-rootcap-r127-20261217/` | U3 environ / U4 内核面 / U5 mountstats 分类器（空/畸形必 RED） | 自测 22/22 PASS |

汇总数字：`run-selftests.sh` = **6/6 脚本 PASS**（19+17+18+16+12+7 = **89/89**）；设备包 `sha256sum -c` = **20/20 / 4/4 / 2/2**；设备侧 sh 语法 `sh -n` 全 OK。
设备主仓另有 r121 `RUNBOOK.md`、`runblocks/r{0..4}.sh`（`bash -n` 5/5 OK）与 r127 `u345-sample-blocks.sh`、stock 259 基线真值表（S01–S13）与 libc 偏移。

### 1.2 按检测面看能力

| 面 | 套件怎么抓 | 关键读数/判据 | 证据 |
|---|---|---|---|
| **root 需求** | 设备侧脚本依赖 `su`（root）；host-r1 现查 `su -c id` | `su -c id` = uid 0；KSU Manager 点屏授权；SELinux 写/读权限未验证 | r108 §2、r109 §4、r121 §4 |
| **ftrace kprobe** | `do_sys_openat2` / `do_faccessat` / `vfs_statx`（备选 `__arm64_sys_*`）+ syscall enable | 判定进程族完整文件读取集 + 时间戳；in-window(0…+200 ms) 分桶；kprobe 参数位 `+0($arg2)`（r121 修正） | r121 §2/§6、r127 §1 |
| **ftrace uprobe** | bionic `__system_property_{find,get,read_callback,read,foreach,find_nth,serial}` 7 入口 | stock 259 libc sha `62aaee6b…c970`，7 偏移 `find 0x8cf20 / get 0x8cf6c / read_callback 0x8cf50 / read 0x8cf34 / foreach 0x8d01c / find_nth 0x8d008 / serial 0x8cfc4`；与 droidloom 版（`0x9e230/0x9e290`，libc sha `ca50882f…`）**不可混用**；上机门 = libc sha 比对 + `--from-libc` 重算 | r121 §2、r127 §2 |
| **`/proc/self/mounts` / `mountstats`** | 快照（`/proc/<pid>/mounts`、`mountstats`）+ kprobe 读路径；分类器 U5 | 判定线程读 `mounts` ×6、`mountstats` ×4；mounts **文本**面已被 R1（92→31 仍杀）排除；`mountstats` 内容（U5）**从未测** | r109 §2、r127 §3 |
| **`/proc/self/environ`** | 快照 `snapshot/environ` + U3 分类器 | 13 键/KEY=VALUE 判定；cell 未采过；stock 真值品牌串全 0；stock 目标预期 CLEAN；单变量 R5e 需 hook（自曝高） | r127 §3 |
| **`/proc/modules` / `kallsyms` / `/sys/module`** | `u345-sample-blocks.sh U4`（零写、免 launch） | cell 侧已关闭（品牌串 0、地址零化、`/sys/module` ENOENT）；stock root 目标预期 HIT（KSU/SUSFS 模块名/符号） | r108 §4、r116 §4、r127 §3 |
| **SIGALRM 看门狗 / 时间窗** | 不直接抓，用时间轴约束 | 判定 +47–132 ms（`hackingDetectedTimeFromLaunch` 36–89 ms）；读取线程 +~0.10 s 起；内存 dump 窗 **+0.2…+2.8 s**；`signal(14)+alarm` 杀于 **+3.1–3.9 s**；完整 `.hkr` 落盘延迟 ~60 s | r108 §3.2、r127 §4、r106 §1 |
| **`.sealing_reports`** | `device-mem-dump.sh --enumerate-sealing` 只读全枚举 + 拷出 | 464/466 件仅 `.hkr/.str/.ro/.so.hkr/requestExit.ext/working`，无点名检测项；**实体永远只读**（app 自己 `inotify_init1/add_watch` mask 0xfff，写/删会自曝）；最新完整 `.hkr` 要等 ~60 s | r108 §2、r116 §2 |
| **内存 dump（非 ptrace）** | `/proc/<pid>/mem` 选区读 + `host-scan-memory-strings.py` | 选区含 `libcovault-appsec.so` / `base.apk` / `[anon:`（sealed dex）；**`TracerPid` 必须 = 0**（非零样本作废）；总字节 ≤ 256 MiB | r109 §2、r121 §3 |
| **分类/复跑面** | `host-parse-trace.py` / `host-diff-props.py` / `host-u345-classify.py` | 阳性对照（黑名单包应翻 1）与阴性对照（只改无效项仍 kill）都可套用 | r127 §3/§4 |

### 1.3 不足与未验证点（必须一起读）

1. **主机自测 ≠ 设备实跑**：89+35+22 项都是合成夹具/坏值必红自测；设备侧 `mksh/toybox awk/sed/dd` 的实际行为以 G8 的 4 个设备侧 `--self-test` 为准 [r121 §7]。
2. **真实设备读数全缺**：R1–R4、U3/U4/U5 全部未执行；stock root 目标上 `su` 是否被自动授权、`/sys/kernel/tracing` 是否由 init 挂好、SELinux 是否允许写 tracefs 与读 `/proc/<pid>/mem` 均**未取证**。
3. **SIGALRM 与 `.hkr` 落盘**：套件抓的是窗内 trace + dump，不抓超时看门狗本身；`Root_Detection` 要在 launch 后 ~60 s 才能从完整 `.hkr` 读到；`hackingDetectedTimeFromLaunch` 字段可作辅助判据。
4. **r121 已知坑已修但需实机确认**：`--app-match LimbusCompany` 在 stock 上会漏（comm 截断成 `com.ProjectMoon`）；`pidof` 不可靠换 `/proc/*/comm` 扫描；`sys_enter_*` 行格式不兼容须先 `grep rcap_`；`--app-pid` 需显式传 [r121 §6]。
5. **`host-parse-trace.py` 自身不改**（白名单禁改），靠调用侧过滤参数规避；这是已知限制不是缺陷。
6. **APK 来源不在本仓**：仓内无 `*limbus*.apk`；设备主仓 `out/limbus-howto-20261205/{base.apk,split.arm64_v8a.apk}` 有记录（sha `32cbf497…d22da` / `ce2c8ca3…f4f4e8aa`，版本 `1.118.0`），但**是否允许用该 APK 安装属于待裁定项** [r121 §0.7/§5]。
7. **根隐藏栈现状未现查**：`/data/adb/modules` 里是否有 Shamiko/PIF/Zygisk 等，需 G8 只读现查；外证提示 KernelSU 上同款游戏可能被检出 [r108 §5、r109 §0]。
8. **调试补丁污染面**：super 上 20 KiB debug adb 补丁（system_a/vendor_a `build.prop` + vendor_a `init.qcom.usb.rc` 强制 `sys.usb.config adb`）已在盘面 5/5 块 [设备主仓 clean-boot 路线 §2.2]；
   它让 `+32 s` 有 adb 通道，但**改了 build.prop 与 USB 配置**，可能进入 anti-cheat 检测面 ⇒ 是否在捕获前回写 pre（`debug-patch/pre/` 可回写）需父/用户裁定。
9. **设备环境现状须重读**：12-19 读过一次，到 12-20 之间设备侧有新活动（Linux 根/包数变化等）；门序第一步必须是**重新只读对账**，不得直接引用 12-19 值当现态。
10. **五条 E 门仍未接线**：设备主仓五条 E 门（GPT-COVERAGE / BACKUP-SUFFICIENCY / RC-PROPAGATION / POST-STATE / HIGHRISK-REGISTRY）自测 47 cases 绿、生产接线 0，仍 plan-only [设备主仓 followup 20261220 §2] ⇒ 本门序 §3 是**人工执行的最小等价**，没有机械拦截力。

---

## 2. 原厂 ZUXOS root 后捕获 anti-cheat 信号的最小方案

### 2.1 目标环境与 root 前提

**目标**：本机平板 a 槽的原厂 ZUXOS（Android 16，`ro.build.type=user`、`ro.build.tags=release-keys`、`ro.secure=1`、`ro.debuggable=0`、`ro.adb.secure=1`；
`ro.build.flavor=qssi_64-user`；`ro.build.display.id` 含 `ZUXOS_1.5.10.259`；真值见 r127 §2 S01–S03，完整指纹值按白名单不复制到本仓）上装 root 套件 → 装 Limbus `1.118.0` → 采集 AppSealing 2.35.1.0 的探测信号。

**root 套件（主机侧已备，从未上机）** [r108 §0/§1]：`out/android-root-20261119/{init_boot_ksu.img, vbmeta_a_root.img, revert/*}`，`SHA256SUMS` 8/8 OK；
KSU-Next v3.4.2 LKM；`vbmeta_a_root.img` 为自签 testkey、Flags=1、Rollback=0。

**上机所需 root 权限前提（按顺序，任一不满足即停）**：

| # | 前提 | 判据 / 检查 | 不满足怎么办 |
|---|---|---|---|
| P1 | a 槽能启动到桌面并稳定 | `sys.boot_completed=1`、有 `system_server`、`init.svc.zygote` 非 restarting、屏幕进桌面（人看） | 停在 G6，先解决门槛 A/B，不上 root |
| P2 | 槽位与锁态 | `qbootctl -a` = `_a`；`unlocked=yes`；`boot_a` byte6 的 UNBOOTABLE 位（0x80）未置 | 先修槽属性（只读/授权写），不刷 root |
| P3 | 刷前备份齐 | `init_boot_a` 原厂件 + 当前 `vbmeta_a` + `boot_a`/`boot_b`/`vbmeta_system_a`/LUN4 GPT 双表/`misc` head4k 均有本体备份 + sha | 缺备份即停（E-BACKUP-SUFFICIENCY 人工等价） |
| P4 | root 通道可用 | `su -c id` = uid 0；KSU Manager 屏上授权 shell | 屏上点授权；仍不行停手上报 |
| P5 | 内核/属性核验 | `ro.boot.veritymode=disabled`、`verifiedbootstate=orange`；`getenforce`；libc sha = `62aaee6b…c970` | libc sha 不符 → 拉回该 libc 用 `--from-libc` 重算 spec，**不得沿用旧偏移** |
| P6 | tracefs 与内存读权限 | `device-preflight.sh`（3 控制文件 + 3 syscall enable + `available_filter_functions`）+ `--probe-write`；`mem-access-probe` | 任一门被 SELinux 拒 → **停手上报**；**不自行 `setenforce 0`**（会改检测面） |
| P7 | APK 与解析门 | Limbus 已装或获准 `INSTALL_APK=1`（先核 sha）；`resolve-activity` 可解析 `.LimbusCompanyActivity` | 未装且未获准 → 停在 `APK_NOT_INSTALLED`（不静默安装） |
| P8 | 环形缓冲 | `buffer_size_kb` 每 CPU ≤ 65536，默认 2048、硬上限 4096（`PITFALLS #843`） | 超限 `--plan` 即 RED，停 |

**注意（内外都适用）**：NeoZygisk #110 外证称同款游戏在 KernelSU 下被检出、Magisk+enforce denylist 可过；该根因是报告者猜测，未获维护者确认 [r108 §5/§6]。
⇒ **R2 基线可能 FAIL**（`Root_Detection=1` / `Kill Process` 出现），这**不是实验失败**：如实记录；即使基线 FAIL，R3/R4 抓到的读取集/内存串仍可作「root 检测**阳性**样本」，但**不得用于归因 droidloom 差异**。

### 2.2 最小捕获方案（四段，全部在 G7 之后）

> 统一时间线：launch → +47–132 ms 判定 → +~0.10 s 判定线程读 → **+0.2…+2.8 s dump 窗** → +3.1–3.9 s `signal(14)+alarm` 杀 → **~+60 s 完整 `.hkr` 落盘**。
> 统一判据（成功基线，三判据组）：`Root_Detection=0` ∧ `logcat E AppSealing: Kill Process` 计数 = 0 ∧ 存活 > 60 s；阴性对照 = 只改无效项仍应被杀（证明判据没被吞）[r69 §2、r127 §4]。

- **S0 部署与身份闸（R0）**：`device-lock` 持锁 → 推设备包到 `/tmp/limbus-rootcap` → 4 个设备侧 `--self-test`（19/17/14/21）全 rc=0 → 身份闸：`model` 匹配 ∧ `slot_suffix=_a`（不符 rc=4）→ `display.id` 含 `ZUXOS_1.5.10.259` 警告级复核。
- **S1 只读基线（R1 + U4）**：`su -c id` uid0；`getprop` 基线；`getenforce`；`ls /data/adb/modules` 现查根隐藏栈；`pm list packages`（Limbus 是否已装、有无黑名单包）；`uo` 内核面 U4（`/proc/modules`+`kallsyms`+`/sys/module`，预期 KSU/SUSFS HIT）；tracefs/libc/buffer 门。**零写、零 launch**。
- **S2 基线 launch（R2，阴性对照 B1）**：`resolve-activity` 可解析 → `logcat -c` → `monkey/am start` → 设备侧 `--wait-death 85` 观察存活 → 计 `Kill Process` 次数 → 等 ~60 s 读完整 `.hkr`（`Root_Detection`/`ErrCode`/`hackingDetectedTimeFromLaunch`）→ 只读枚举 `.sealing_reports`。最小写 = 仅安装 APK（若获准）与 `pm clear`。
- **S3 ftrace 读取集（R3）**：`PREFLIGHT_OK` + `WRITE_PROBE_OK` → `device-ftrace-rootcap.sh --cleanup` → `--place probes-stock.spec`（按设备 libc sha 校对/重算）→ `--anchor` → launch → `sleep 4` → `tracing_on=0` + 读 `trace` → `--cleanup`（`TRACE_CLEANED`）→ 主机 `grep -E 'rcap_'` 后 `host-parse-trace.py`（显式 `--app-match 'com\.ProjectMoon|LimbusCompany|AppSealing'` + `--app-pid <tids>`）→ `host-diff-props.py`。判据：`verdict=OK` ∧ `in_window>0` ∧ `non_app>0` ∧ `kprobe_events`/`uprobe_events` 字节 0 ∧ `tracing_on=0`。
- **S4 内存 dump + 报告全枚举 + U3/U5（R4）**：`.sealing_reports` 只读全枚举（问句：2.35.1.0 有无明文详细报告/裸 `<pkg>` 文件）；launch 后设备侧 `device-window-sampler.sh --run`（等 pid → snapshot → `/proc/<pid>/mem` dump）；判据：sampler rc=0 ∧ `WINDOW_OK`（≤2.8 s）∧ `TracerPid=0` ∧ regions 非空（≤256 MiB）∧ U3/U5 分类器输出有 verdict ∧ 前后枚举**只新增不删改**。`TracerPid≠0` → 样本作废 rc=5。
- **S5（可选，R5a–R5f，须逐项父/用户批准）**：必须先有 PASS-baseline。单变量清单 = `resetprop` 单键（props）/ 单条 `mount --bind`（mounts）/ 单处 mountstats 源字段（U5）/ 单个黑名单包（阳性对照：`bin.mt.plus`、Lucky Patcher、`com.droidloom.*`）/ environ（需 hook，自曝高）/ `/proc/modules` 只读对照。每条：注入 → `Root_Detection` 0→1 ∧ Kill 出现 ∧ 存活变短 → 撤销回 0。

### 2.3 备份 / 回滚清单

| 对象 | 何时备份 | 备份形态 | 回滚方式 | 判据 |
|---|---|---|---|---|
| LUN0 / LUN4 GPT 主备双表 | 每次写前 | EDL 或设备侧 `dd`（LUN 表头 + 条目区；`gpt-preflight.py`/canonical 护栏脚本） | 写回 pre 双表；`linux-gpt-apply.sh --lun 4` 需 24576 B 切片（整件会 rc=2） | 读回 sha = pre |
| `misc` head 4 KiB | 写前 | `dd bs=4096 count=1` | 写回 pre（全 0 件 `ad7facb2…`） | 读回 sha = pre |
| `super` 5 段（E-I capex 写面） | 写前（若需重写） | `e-i/pre/` 5 段 + 原厂 super 分片对照 | 写回 `e-i/pre/` 5 段，读回 5/5 | sha = pre |
| `super` debug 补丁 5 块 | 若决定回写 | `debug-patch/pre/` 5 块 | 写回 pre 5 块 | sha = pre |
| `init_boot_a` / `vbmeta_a` | root 刷入前 | 本体文件（`init_boot_a` 原厂 `e8206b81…`、`vbmeta_a` 当前 `419e01ac…`）+ sha | `revert/init_boot_a_259stock.img` + `revert/vbmeta_a_259stock.img`（另一把 `vbmeta_a_flags1_selfsigned_20261118.img`） | 读回 sha 逐字节一致 |
| `boot_a` / `boot_b` | 写前 | 本体 sha 记录（`boot_b` 是 Linux 生命线，**永不写**） | 不写 `boot_b`；`boot_a` 原厂件 `b428a31d…` | sha = pre |
| 槽激活位 | G6 写前 | LUN4 GPT 双表备份 | `qbootctl -s b` 或写回 pre LUN4 双表 | `qbootctl -a=_b` ∧ LUN4 hdr+entries sha = pre |
| 设备 `/tmp/limbus-rootcap` | 每轮结束 | — | `rm -rf /tmp/limbus-rootcap` | 目录不存在 |
| APK（若我方新装） | S2 结束 | — | `adb uninstall com.ProjectMoon.LimbusCompany` | `pm list packages` 无该包 |

### 2.4 不可恢复 / 高危风险清单（按历史事故）

| # | 风险 | 机制/证据 | 可恢复性 | 规避 / 失败即停 |
|---|---|---|---|---|
| R1 | **覆写 Linux 根 `linux17`**（历史 3 次） | 原厂线刷/`fastboot -w`/`patch0.xml` 把 `userdata` 扩到盘尾吞掉 `linux17`，并被 mke2fs 元数据覆盖；主机无 193 GiB 备份能力 | **不可恢复**（历史三次均只能重建） | **禁止**整包原厂线刷、`fastboot -w`、`t2-stock-lun45.sh`、`patch0/patch*.xml`、写 LUN0 GPT；任何脚本提议写 LUN0 → 直接拒绝 |
| R2 | **LUN4 type GUID 半完成态砖**（历史 2 次） | `fastboot --set-active` 搬 type GUID 中途失败；`ValidateSlotGuids: BootableSlot _b does not have valid guids` 后掉 fastboot | 需 EDL 写回 pre 双表才可救；若 EDL 也失败 = 砖 | **禁用 `fastboot --set-active`**；槽切换首选 `qbootctl -s a` 且只单发；出现 `ValidateSlotGuids`/GUID 与 active 位不一致 → 停 + EDL 写回 pre |
| R3 | **`boot_b` 被写坏** | `boot_b` = Linux 生命线内核件（sha `d7265948…`）；写坏则无 SSH/NCM/TTY 盲态 | 需 EDL + 主机备份件才可能救 | 任何写计划里 `boot_b` 一律不在写集；写前覆盖预测必须显示 `boot_b` 不在范围内 |
| R4 | **super 写坏 / capex 写错段** | E-I 5 段写面 1588 块；写错 LBA 或中途断电 → super 结构/文件系统损坏 | 有 `e-i/pre/` 5 段可回写；但 super 很大、整包重建需 15.6 GB 原厂件 | 写前备份 5 段 + 读回 5/5；`EI_PATCH_READBACK_OK` 不成立 → 不得 reset/继续 |
| R5 | **`metadata` / `userdata` 被格式/写坏** | r121 a 槽启动写坏 `metadata`（`df4843e3→a4a7b81a`）；recovery 双清作用域 = metadata+userdata，**仅在双轨 GPT 下安全** | metadata 可从原厂重建；userdata 数据丢失；若 GPT 变原厂表，userdata 会吞 `linux17` | 不做非授权 wipe；wipe 前必须确认 GPT 形态与 `recovery.fstab`；不做 `fastboot -w` |
| R6 | **ABL USB 栈挂死 / EDL 掉线** | `fastboot getvar all | head` 截断响应致 ABL 不响应 OUT（`PITFALLS #584`）；`qdl reset` 返回 `Command aborted` 后 USB 消失（12-19 #949） | 需用户长按电源 10–15 s 物理复位 | 永不 `fastboot getvar all | head`；`qdl reset` aborted = 立即停手请用户物理操作 |
| R7 | **物理复位 / 看屏依赖** | a 槽尝试期 USB 零枚举（12-18 实测），屏幕是唯一判据 | 需人在场 | 观测窗内必须有人在屏旁；窗口结束未见 USB/桌面 → 判黑盒失败，不追写 |
| R8 | **归档件被原地改写** | `fsck.f2fs -l` 会改镜像且硬链接一坏坏两（`PITFALLS #513`） | 不可恢复 | `out/`/`backup/` 归档 `.img` **只读**；需检查先 `cp` 副本 |
| R9 | **SELinux 阻断 tracefs / mem 读** | 未知（r121 列为新增机上门） | 可恢复（停手） | 写探针/内存探针失败 → 停手上报；**不自行 `setenforce 0`**（改变被检测面，毁掉样本意义） |
| R10 | **root 隐藏被检出 / anti-cheat 杀** | NeoZygisk #110 外证：KSU 被同款游戏检出；Magisk+denylist 可过（未确认） | 非不可恢复 | R2 FAIL 如实记录；先调 root 隐藏（需批准）再谈单变量；不得在 FAIL 基线上做归因 |
| R11 | **`.sealing_reports` 被写/删自曝** | app 自己 `inotify_init1/add_watch` mask 0xfff（r24 实测） | 不可逆（污染样本） | 永远只读 copy out；枚举前后比 sha 集合 |

---

## 3. 门序：上机必须最后做（G0→G10）

> 总原则：**主机侧全做完 → 设备只读 → 写前备份+覆盖预测 → 单发 → 写后读回判据 → 失败即停**。
> 每条门给「动作 / 通过判据 / 失败即停阈值 / 回滚 / 物理或用户项」。任何设备动作都在 `scripts/device-lock.sh` 持锁窗内、外部 `timeout -k`、**禁 `| tee` 吞 rc**（用 `set -o pipefail` 或 `PIPESTATUS`）。

### G0 主机侧备料（本轮可完成，零设备）

| 项 | 内容 |
|---|---|
| 动作 | 本报告落盘；跑套件自测、设备包 sha、设备侧 sh 语法、离线 `--plan`、红线检查；复核设备主仓 runblocks/runbook 只读语法 |
| 通过判据 | 套件 6/6（89/89）；r121 14/14+21/21；r127 22/22；三包 20/20、4/4、2/2；`--plan` rc=0；`python3 tools/redline-check.py` rc=0（读数见 §4） |
| 失败即停 | 任一自测/sha 不符 → 停在主机，不进入 G1 |
| 回滚 / 物理项 | 无 |

### G1 只读现态与风险对账（设备只读；G6 前必做）

| 项 | 内容 |
|---|---|
| 动作 | `device-lock` 持锁 → 只读 SSH / 只读查询：`qbootctl -a`；`boot_a`/`boot_b`/`vbmeta_a`/`vbmeta_system_a`/`init_boot_a`/`vendor_boot_a`/`metadata`/`rawdump` sha；LUN0/LUN4 GPT hdr+entries sha；`misc` head4k；`super` head512k + debug 5 块 + E-I 5 段 sha（对 `e-i/pre`、`e-i/rb`）；`/proc/cmdline` 槽位；`systemctl --failed`；`df`；`dpkg` 包数；droidloom 件清点；`boot_a` byte6 槽属性；`lsusb` 与 `adb devices`/`fastboot devices` 现状 |
| 通过判据 | 读数完整落盘；与「12-19 基线表」逐项比对并显式列出**差异**（差异不是失败，但必须解释）；槽 = `_b`；Linux 在机、`failed=0`；`misc` 全 0；`boot_b` sha = `d7265948…`；无未授权改动 |
| 失败即停 | 任一读不出；`boot_b` 不符；`failed>0`；LUN4/LUN0 GPT 与已知基线不一致且无法解释 → 停，先取证；**零写** |
| 回滚 / 物理项 | 无；若 SSH 不通 → 需用户看屏/物理复位（见 §3.11） |

### G2 E-I capex 问题判定与处置（先判定，能不写就不写）

| 项 | 内容 |
|---|---|
| 动作 | ① 读回 super 5 段（LUN0 4K LBA 303496×2 / 336269×1 / 344850×1576 / 3219848×1 / 3243699×8，共 1588 块 = 6,504,448 B）sha，与 `e-i/pre/`、`e-i/rb/`、原厂 super 分片三方比对；② 只读抽 `com.android.ondevicepersonalization.capex`（`android-super.py extract` 或等价的只读解包）做 `zipfile.testzip()` / 解压验证；③ 若 capex 已是完好件 → **本门不写盘**；若仍是损坏件 → 需批准后执行 E-I 重写（EDL 写 5 段，pre 备份先另存，写后 5/5 读回） |
| 通过判据 | capex 完好（5 段 = `e-i/rb` 且解包/`testzip` 通过）→ 无需写；或 E-I 重写读回 5/5 = 目标件 |
| 失败即停 | 5 段 sha 与 `pre`/`rb`/原厂三方都不符；解包失败；备份缺失/空间不足；`EI_PATCH_READBACK_OK` 不成立；写中途 reset/掉线 → 停手上报（不连续追写） |
| 回滚 | 写回 `e-i/pre/` 5 段 + 读回；GPT/misc 不动 |
| 物理/用户项 | 若需 E-I 重写：**父/用户批准**（super 写盘 + EDL）；用户进 fastboot/EDL 按键；观测期可能需看屏 |

### G3 super / userdata / LUN0 写盘风险闸（默认全禁）

| 项 | 内容 |
|---|---|
| 动作 | 任何写计划先列「目标 LBA 区间 / 目标分区」并与 allowlist 对账（E-GPT-COVERAGE 人工等价）；本路线默认写集仅允许：G2 的 capex 5 段（如确需）、G6 的槽激活位、G7 的 `init_boot_a`/`vbmeta_a`（如 root） |
| 通过判据 | 写集 ⊆ 允许集；`boot_b`、LUN0 GPT、`userdata`、`linux17`、原厂 `patch0` 均不在写集；`major` 分区大小/边界未变 |
| 失败即停 | 任何计划触及 LUN0 GPT / `userdata` / `patch0` / `fastboot -w` / 整包线刷；任何计划写 `boot_b`；任何计划改 `linux17` 边界 → **直接拒绝** |
| 回滚 | 按 G4 备份 |
| 物理/用户项 | 若确需写 super/metadata/userdata（非默认）→ 必须 **用户逐项裁定** + G4 备份 + 写后判据 |

### G4 备份充分性闸 + GPT/boot_a/boot_b 备份

| 项 | 内容 |
|---|---|
| 动作 | 产出备份 manifest（`partition<TAB>path<TAB>bytes<TAB>sha256`）：LUN0/LUN4 GPT 双表、`misc` head4k、`boot_a`/`boot_b`/`vbmeta_a`/`vbmeta_system_a`/`init_boot_a`/`vendor_boot_a`、`super` E-I pre 5 段（若写 super）、debug-patch pre 5 块（若回写）、`rawdump` 只读副本（可选）；核对主机可用空间 |
| 通过判据 | 每个「将被覆盖/删除」的分区都有**本体**备份且字节数 ≥ 分区大小、sha 匹配（或带理由/批准人的显式 waiver）；GPT 表本体双表齐；`linux17`/`userdata` 不写入则无需本体备份但必须在写集声明中列明「不覆盖」 |
| 失败即停 | 只备份了 GPT 表而计划写分区本体；备份 sha 不符；容量不足却计划继续；manifest 缺字段 → 停 |
| 回滚 | 备份即回滚源；回滚后逐字节读回校验 |
| 物理/用户项 | 若出现「大分区无本体备份」的硬冲突 → 停手，用户裁定（`linux17` 193 GiB 在主机侧放不下是历史事实） |

### G5 fastboot / EDL 通道闸

| 项 | 内容 |
|---|---|
| 动作 | 查 `fastboot devices` / `lsusb` / `adb devices`；若需 EDL：只用 `fastboot oem edl`（fastboot 通时不直接上 EDL）；确认物理按键路径（音量上+电源进 fastboot） |
| 通过判据 | 设备在 fastboot 列表可见且 `adb devices` 无本机（或按当前形态）；EDL 入口出现 `05c6:9008`；通道命令全部 `timeout -k` 包装 |
| 失败即停 | `fastboot devices` 空 ≤150 s → 停，请用户物理进 fastboot；**永不 `fastboot getvar all | head`**；`qdl reset` 返回 `Command aborted` 致 USB 消失 → 立即停手请用户长按电源 10–15 s |
| 回滚 | 物理复位；EDL 掉线 = 停手上报 |
| 物理/用户项 | 按键进 fastboot/EDL；长按电源 10–15 s 断电再开机；全程有人看屏 |

### G6 单发 a 槽 stock ZUXOS 启动尝试（**第一个实质写面，也是本轮路线的关键判决**）

| 项 | 内容 |
|---|---|
| 前置 | G1–G5 全过；用户批准「槽激活位写 + 窗口期 SSH/NCM 断线 + 需看屏」；当前写面仅限：**槽激活位**（首选 `qbootctl -s a`，**禁用 `fastboot --set-active`**）；若 capex 已完好（G2）则**不写 super/metadata/userdata**；若决定回写 debug 补丁，则需单独批准并走 G2/G4 流程 |
| 动作 | ① 写前再记 LUN4 GPT 双表 + `misc` + `boot_a`/`boot_b` 属性；② `qbootctl -s a`（单发）→ 核 `qbootctl -a=_a` ∧ LUN4 type GUID 未变；③ `reboot`；④ 主机循环观测 ≤600 s：每 4–12 s 查 `adb devices`、`lsusb` 计数（`18d1/05c6/17ef`）；出现 adb（期望 **+32 s**，因 debug 补丁在位）→ `getprop sys.boot_completed`、`init.svc.zygote`、`ps -A | grep system_server`、`logcat -d -b all` 落盘；⑤ 屏幕人看是否进桌面；⑥ 回回落 `_b` 或保持 a |
| 通过判据 | `adb devices` 见本机 device **且** `sys.boot_completed=1` **且** `system_server` 进程存在 **且** `init.svc.zygote` 非反复 restarting **且** 屏幕进桌面（人证） |
| 失败即停 | 600 s 内既无 adb 也无 USB 枚举 → 判黑盒失败，**不追加写盘**；见 `18d1:d00d`（掉回 fastboot）→ 停手上报；logcat 见 `NoClassDefFoundError` / `System zygote died` / `Hash device is too small` / `Failed to read root inode` → 记录后停；`ValidateSlotGuids` → 停 + 回滚 pre GPT |
| 回滚 | 正常：ABL 消费 `boot_a` retry 后自动回落 `_b`（~60–69 s；r128 为 9 连崩后回落）；或 `qbootctl -s b`；或写回 pre LUN4 GPT 双表 + `misc` 保持全 0；**回滚后逐条核干净度基线**（`qbootctl -a=_b`、`boot_b` sha、`boot_a` byte6、LUN0/LUN4 GPT sha、`failed=0`） |
| 物理/用户项 | **必需**：用户全程看屏（动画/向导/黑屏/logo）；若 300 s 未回 SSH/600 s 无枚举 → 用户长按电源 10–15 s 断电 → 电源键开机；若需 fastboot → 音量上+电源；用户裁决是否保持 a（建议回 `_b`，Linux 是生命线） |

### G7 root 刷入闸（R8；只在 G6 通过且桌面稳定后）

| 项 | 内容 |
|---|---|
| 前置 | G6 通过（`sys.boot_completed=1` 持续稳定，建议观察 ≥5 min 且无重启）；用户批准 root 刷写；`init_boot_a`/`vbmeta_a` 原厂备份齐（G4） |
| 动作 | 进 fastboot/EDL（按 G5）；核 `current-slot=a`、`slot-unbootable:a=no`、`unlocked=yes`、`boot_a` byte6 不含 0x80、`model` 匹配；刷 `out/android-root-20261119/init_boot_ksu.img` + `vbmeta_a_root.img`（sha 与 `SHA256SUMS` 核对 8/8）；读回验证；reset |
| 通过判据 | 读回逐字节一致；启动后 `ro.boot.veritymode=disabled`；`verifiedbootstate=orange`；KSU Manager 显示工作中（人看屏）；`su -c id` = `uid=0, gid=0` |
| 失败即停 | 槽位不是 a / `unlocked` 不是 yes / `boot_a` UNBOOTABLE 位被置 / 任一件 sha 不符 / 读回不一致 / 启动后进不了系统或 KSU 不工作 → 停；不连续试第二发 |
| 回滚 | 刷回 `revert/init_boot_a_259stock.img` + `revert/vbmeta_a_259stock.img`（或 `vbmeta_a_flags1_selfsigned_20261118.img`），读回 sha 逐字节核；切回 `_b` 回 Linux |
| 物理/用户项 | 用户 fastboot/EDL 按键；**KSU Manager 屏上点授权**；用户看屏确认桌面与 root 状态 |

### G8 root 目标只读取证（R0 复跑 + R1 + U4；零 launch）

| 项 | 内容 |
|---|---|
| 前置 | G7 通过；device-lock；推 `patches-userland/limbus-rootcap-20261215/` + r121 包到 `/tmp/limbus-rootcap` |
| 动作 | ① 4 个设备侧 `--self-test`（19/17/14/21）全 rc=0；② 身份闸：`slot_suffix=_a` ∧ `model` 匹配 ∧ `display.id` 含 `ZUXOS_1.5.10.259`；③ `host-r1-readonly.sh --log …`（只读命令清单）；④ `device-preflight.sh`（tracefs 文件/符号 + buffer ≤65536 + `--probe-write`）；⑤ 内存读探针；⑥ libc sha 比对（须 = `62aaee6b…c970`；不符则 `adb pull` → `--from-libc` 重算 spec）；⑦ U4 内核面采样 + `host-u345-classify.py u4-kernel` |
| 通过判据 | `su -c id`=uid0；4 个 selftest 全 rc=0；`PREFLIGHT_OK`；`WRITE_PROBE_OK`；mem-access 可读；libc sha 相符（或已重算）；`/data/adb/modules` 与已装包读数落盘；U4 verdict 落盘（预期 HIT = KSU/SUSFS，非失败） |
| 失败即停 | `su` 被拒或 KSU 未授权；tracefs 写探针失败；mem-access 失败；libc sha 不符且无重算条件；**BLOCKED rc=3**（无本机在线）→ 停手上报；不自行 `setenforce 0` |
| 回滚 | 无（只读）；收尾删 `/tmp/limbus-rootcap` |
| 物理/用户项 | 如需屏上点 KSU 授权/USB 调试授权 → 用户操作；APK 来源裁定（若未装） |

### G9 Limbus 捕获（R2 → R3 → R4 → U3/U5）

| 项 | 内容 |
|---|---|
| 前置 | G8 通过；APK 已装或批准 `INSTALL_APK=1`（先核 sha）；`resolve-activity` 可解析；device-lock |
| 动作 | 见 §2.2 S2–S4：基线 launch → ftrace → 内存 dump + sealing 枚举 + U3/U5；每步日志落主机 artifacts |
| 通过判据 | R2：三判据组读数落盘（PASS 或 FAIL 如实记，附 `hackTime`）；R3：`PREFLIGHT_OK` ∧ `WRITE_PROBE_OK` ∧ `verdict=OK` ∧ `in_window>0` ∧ `non_app>0` ∧ `TRACE_CLEANED` ∧ kprobe/uprobe=0 ∧ `tracing_on=0`；R4：sampler rc=0 ∧ `WINDOW_OK` ∧ `TracerPid=0` ∧ regions 非空（≤256 MiB）∧ U3/U5 verdict ∧ 枚举集合只增不删改 |
| 失败即停 | `APK_NOT_INSTALLED`（默认停）；`resolve-activity` 不可解析；`WINDOW_MISSED` rc=4；`SAMPLE_RED` rc=5；`TracerPid≠0` → 样本作废；sealing 枚举出现删除/修改 → 停；任一 RED → 停手上报，不追采第二发（除非父会话裁定） |
| 回滚 | `--cleanup` 清探针/缓冲回 16387；`rm -rf /tmp/limbus-rootcap`；若我方新装 APK → `adb uninstall`；`.sealing_reports` 不动 |
| 物理/用户项 | 无（除 APK 裁定） |

### G10 可选：单变量注入（R5a–R5f）与 droidloom 环境修（R6）

- **R5a–R5f 全部需父/用户逐项批准**，且必须先有 R2 PASS-baseline；每项单变量 + 撤销回基线 + 阴性对照。
- **R6（droidloom 环境修）** 只在 R5 给出点位后、且父/用户批准下做；本路线（原厂 ZUXOS root 捕获）**不包含** R6。
- 若 R2 FAIL（KSU 被检出），先按批准步骤调 root 隐藏（SUSFS 规则/隐藏管理器包/关 USB 调试/是否换组合），**不直接进入单变量归因**。

### 3.11 物理动作 / 需用户项汇总

| # | 时机 | 物理动作/用户项 | 为什么 agent 做不了 |
|---|---|---|---|
| U1 | G2/G5/G6/G7 前 | 批准写操作（E-I 重写、槽激活、root 刷入、APK 安装） | 破坏性写/越界项必须人类裁定 |
| U2 | G5/G7 | 按键进 fastboot（音量上+电源）/ EDL | 物理按键 |
| U3 | G6 全程 | 看屏区分「动画卡住 / 开机向导 / 黑屏 / 桌面」 | 无屏幕通道 |
| U4 | G6 回落后（300 s 未回 SSH / 600 s 无枚举 / `qdl reset aborted` / ABL USB 栈挂死） | 长按电源 10–15 s 断电 → 电源键开机 | 物理复位 |
| U5 | G7/G8 | KSU Manager 屏上授权 shell；USB 调试「允许」弹窗 | 屏上点按 |
| U6 |（若需）G6 前 | 恢复双清 `Wipe data/factory reset`（作用域 metadata+userdata） | recovery 菜单需手指/看屏 |
| U7 | 任何时点 | 对「KSU 下可能过不了检测」的接受与止损裁定（是否继续调 root 隐藏、是否放弃路线 6） | 产品/路线决策 |

---

## 4. 当前可先在主机完成的脚本 / 静态验证与下一步

### 4.1 本轮已跑的主机验证（[实测-本轮]）

| 项 | 命令（本仓） | 结果 |
|---|---|---|
| rootcap 套件自测 | `sh scripts/limbus-rootcap/run-selftests.sh /tmp/limbus-selftest-gaming` | **OVERALL PASS**；6/6 脚本；检查项 19+17+18+16+12+7 = **89/89** PASS |
| r121 设备脚本自测 | `sh patches-userland/limbus-rootcap-r121-20261217/device-preflight.sh --self-test`；`device-window-sampler.sh --self-test` | **14/14**、**21/21** PASS（rc=0） |
| r127 分类器自测 | `python3 patches-userland/limbus-rootcap-r127-20261217/host-u345-classify.py --self-test` | **22/22** PASS（rc=0） |
| 设备包完整性 | 三包各自 `sha256sum -c SHA256SUMS` | **20/20 / 4/4 / 2/2** OK（rc=0） |
| 设备侧脚本语法 | 对 `device-*.sh`、`host-r1-readonly.sh` 跑 `sh -n` | 全部 OK |
| 离线探针计划 | `TRACE_ROOT=/tmp/no-such-trace-root BUF_KB=2048 sh scripts/limbus-rootcap/device-ftrace-rootcap.sh --plan patches-userland/limbus-rootcap-r121-20261217/probes-stock-r121.spec` | rc=0；输出 uprobe stock 偏移（`find 0x8cf20 … read_callback 0x8cf50 …`），未创建 TRACE_ROOT |
| 设备主仓 runblocks 语法（只读） | `bash -n` `out/limbus-rootcap-r121-20261217/runblocks/*.sh` 与 `out/limbus-rootcap-r127-20261217/u345-sample-blocks.sh` | 全部 OK |
| 红线 ratchet | `python3 tools/redline-check.py` | **REDLINE OK: 80 files / 371 hits <= frozen baseline (80 allowlisted paths)**，rc=0 |

> 说明：套件 89/89 是本仓实测；r121/r127 的数字与报告一致（本仓实测复现）；设备主仓五条 E 门 47 cases 自测与其 `cpg` 41/41 登记见设备主仓 followup 20261220 §2（本轮**未重跑**，只读引用）。

### 4.2 还能在主机侧做完的（零设备、无需新决策）

1. **APK 来源与 sha 核对（只读）**：在设备主仓确认 `out/limbus-howto-20261205/{base.apk,split.arm64_v8a.apk}` 在位、sha 与 `40-apk-sha.txt` 一致；把「是否允许安装」列为待裁定（U 项）。本仓无 APK，不复制。
2. **stock 基线真值表复核（只读）**：复核 r127 S01–S13 中 `system/vendor build.prop`、`recovery.fstab`、libc 7 偏移与 sha（`62aaee6b…c970`）；把「预期基线属性读取集/差异表」作为 R3 的对照模板。
3. **探针 spec 的两种分支预演**：① libc sha = `62aaee6b…c970` 用 r121 spec；② 不符时用 `--from-libc` 重算流程（脚本在设备主仓 `out/limbus-rootcap-r121-20261217/fetch-stock-libc-offsets.sh`）做 host 侧 dry-run 演练，确保上机不因偏移不符卡住。
4. **门序执行单/回执模板**：把 §3 G0–G9 的判据转成「每门一行的 receipt 表」（通过/失败/读数/sha），供上机时逐门粘贴；等价于设备主仓 E 门的人工最小版。
5. **设备侧 `--self-test` 预期输出对照**：把 4 个设备脚本的预期 `SELFTEST result=PASS total=…` 行与退出码写成检查表，便于 G8 现场一眼判。
6. **阴性对照/阳性对照设计定稿**：S5 的阳性对照（`bin.mt.plus` / Lucky Patcher / `com.droidloom.*` 单个包）与阴性对照（只改无效项仍 kill）写成逐条判据；**不做任何执行**。
7. **红线/仓内一致性**：新报告不含受限机型/来源标识；`python3 tools/redline-check.py` rc=0；本仓不含 `out/` 大件，不新增 untracked。

### 4.3 下一步清单（按序，上机最后做）

1. **（主机）** 完成 §4.2 的 1–6（只读/模板），不碰设备。
2. **（等待用户裁定 U1/U7）** 确认是否走「G6 单发 a 槽启动尝试」、是否批准槽激活位写、是否接受窗口期断线/看屏/物理复位；确认 APK 来源；确认 debug adb 补丁保留还是回写 pre。
3. **（上机第一步，只读）** 执行 **G1**：`device-lock` + 只读现态对账，落盘全量读数并 diff 12-19 基线。
4. **（上机）** 执行 **G2**（判定 capex，能不写不写）；若需 E-I 重写 → 走 G3/G4 + 用户批准。
5. **（上机）** 执行 **G5 → G6 单发启动尝试**；任一停手阈值命中即停并回去取证（`rawdump` 只读解析可作后验证据通道）。
6. **G6 通过后**：G7（root 刷入）→ G8（只读基线 + 门）→ G9（R2/R3/R4 + U3/U4/U5 捕获）。
7. **有 PASS-baseline 后**：再按逐项批准做 G10 单变量注入；否则如实记录 FAIL-baseline（root 检测阳性样本）并回报父会话。

---

## 5. 矛盾 / 未证实 / 待裁清单（不静默消解）

1. **capex 盘面矛盾**：12-19 只读读数 = `e-i/rb`（完好 GSI 件），与「12-18 §7 已复位回 pre + 17:14 原厂全量线刷」的记载矛盾；成因**未证实**。⇒ G2 必须现场重读，不能沿用任一说法。
2. **a 槽能否进桌面**：E-I 只观测到 +14 s、无 result；`sys.boot_completed=1` 在 a 槽**从未取得**。⇒ G6 是首次带完整观测的尝试。
3. **`metadata` 现值来源**：12-19 读数 `0aa4d38c…`（既非原厂重建件也非 r121 写坏件），谁格式化的未定。
4. **debug adb 补丁的检测面影响**：5/5 块在盘面（改 build.prop 与 USB 配置）；是否在 Limbus 捕获前回写 pre 未定，属待裁。
5. **KSU 被检出风险**：外证 NeoZygisk #110 的根因是报告者猜测，未被维护者确认；本机 a 槽真机上 Limbus 能否通过**无任何记录**。
6. **SELinux 对 tracefs 写 / `/proc/<pid>/mem` 读**：完全未取证（最可能卡点，已列 G8 机上门）。
7. **APK 安装许可**：仓内 APK 来源已有记录，但是否允许在本机 a 槽安装需父/用户裁定。
8. **本报告不改 SSOT**：`TASKS/`（设备主仓）与既有报告不写；门序若被采纳由父会话收口。

---

## 6. 复现（主机只读，零设备动作）

```sh
cd /home/xuqianhui/projects/armlinux-gaming

# 1) rootcap 套件全量自测（89/89）
sh scripts/limbus-rootcap/run-selftests.sh /tmp/limbus-selftest-gaming

# 2) r121 / r127 设备侧脚本与分类器自测
sh patches-userland/limbus-rootcap-r121-20261217/device-preflight.sh --self-test        # 14/14
sh patches-userland/limbus-rootcap-r121-20261217/device-window-sampler.sh --self-test   # 21/21
python3 patches-userland/limbus-rootcap-r127-20261217/host-u345-classify.py --self-test # 22/22

# 3) 设备包 sha 核验
( cd patches-userland/limbus-rootcap-20261215 && sha256sum -c SHA256SUMS )               # 20/20
( cd patches-userland/limbus-rootcap-r121-20261217 && sha256sum -c SHA256SUMS )          # 4/4
( cd patches-userland/limbus-rootcap-r127-20261217 && sha256sum -c SHA256SUMS )          # 2/2

# 4) 离线探针计划（不写设备、不创建 TRACE_ROOT）
TRACE_ROOT=/tmp/no-such-trace-root BUF_KB=2048 \
  sh scripts/limbus-rootcap/device-ftrace-rootcap.sh --plan \
  patches-userland/limbus-rootcap-r121-20261217/probes-stock-r121.spec

# 5) 设备侧脚本语法
for f in scripts/limbus-rootcap/device-*.sh scripts/limbus-rootcap/host-r1-readonly.sh \
         patches-userland/limbus-rootcap-20261215/device-*.sh \
         patches-userland/limbus-rootcap-r121-20261217/device-*.sh; do sh -n "$f" || echo "FAIL $f"; done

# 6) 红线 ratchet
python3 tools/redline-check.py   # REDLINE OK: 80 files / 371 hits <= frozen baseline ... rc=0
```

**本轮显式未做**：任何 ssh / adb / fastboot / EDL(qdl) / device-lock / launch / 重启 / 写设备 / 改镜像；未外发/未推送；未改 `TASKS/**`、`scripts/**`、`patches-userland/**`、既有 `reports/limbus-*`。
