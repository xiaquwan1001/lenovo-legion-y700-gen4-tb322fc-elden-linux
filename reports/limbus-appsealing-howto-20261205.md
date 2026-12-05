# limbus 反作弊「如何通过」：把判定依据从猜键变成读出它实际读什么（2026-12-05 r22 lane a）

> 问题域 = AppSealing（covault / `libcovault-appsec.so`，Inka 英卡，2.35.1.0）在 droidloom cell 里把 Limbus
> 判成 rooted device（`Root_Detection=1` / `ErrCode 20059` / `Kill Process [20059]`，存活 ~4 s）。
> 本轮 = 静态清单 + 动态 uprobe 取证 + 单变量实测。**结论是清单与阴性证据，不是「成功达成」**；
> 所有路线除已测阴性者外一律**未验证**，对「能否通过」**不承诺**（取证判定，见 `RESOURCES/README.md` §1.3）。

## §1 静态清单（主机侧只读）

来源（AppSealing 引擎库）：`out/limbus-howto-20261205/split.arm64_v8a.apk` → `lib/arm64-v8a/libcovault-appsec.so`
（1 774 064 B，sha256 见 `40-apk-sha.txt`）；base.apk 32 089 880 B 同批拉取。
工具 = `strings -a -t x` / `strings -a -el -t x` / `readelf -SW`；原始输出 = `appsealing-strings.txt`（7 270 行）、
`appsealing-strings-16le.txt`。**关键事实：.rodata（vaddr 0x14cdc0，62 896 B）里检测字符串几乎全部运行时解密**，
明文只有下表这些；属性键名（`ro.product.*` 等）、su/magisk 路径黑名单在静态面**一个都看不到**——
这就是此前 5 键单变量只能瞎猜的结构性原因，动态面（§2）因此成为本轮主证据。

| 字符串 | 库内偏移（file off=vaddr） | 用途判据 |
|---|---|---|
| `/proc/self/maps` | 0x14ce68 | 模块/注入扫描（读自身 maps 找非官方映射） |
| `ptrace` | 0x3dbe | 反调试符号引用 |
| `ro.build.version.sdk=` | 0x14d060 | 版本拼接（日志/上报格式串） |
| `/system/build.prop` | 0x14d078 | 直接读 build.prop 文本 |
| `/proc/%d/cmdline`、`/proc/%d/task/%d/comm`、`/proc/%d/task`、`/proc/self/task` | 0x14d180/198/1b0、0x1545c8 | 线程枚举（找 Thread-3 型判定线程） |
| `%lx-%lx r`（maps 行解析）、`.maps`、`{"maps":[`、`maps` | 0x14ce58、0x1545f8、0x154b78/88 | maps 内容 JSON 化上报 |
| `/proc/%d/maps` | 0x155ac8 | 同上（按 pid） |
| `libcovault-appsec.so`、`%s/sealed%d.dex/.obk/.ovk`、`%s/appsealing.dex` | 0x14d0c8、0x154458/498、0x154e00 | 自完整性（sealed payload 校验） |
| `.symtab`/`.gnu_debugdata`/`__dl__Z…dlopen`/`__loader_dlopen` | 0x14cde0 起 | 链接器/hook 痕迹扫描 |
| `Launching the App on rooting device is not allowed…` | 0x14d7f8 | **ErrCode 20059 的用户文案（root 判定入口确认）** |
| `Launching the APP on Android emulator is not allowed…` | 0x14da18 | 模拟器判定入口 |
| `USB debugging mode has been detected…` / `Developer Options…` | 0x14db90/dc30 | USB 调试/开发者选项（均已被 T57 证伪为非判据） |
| `Vulnerable environment detected…`、`[Clone-app environment]`、`[Payment bypass environment]` | 0x14d888–9d8 | 其它判定族（本轮不在判据链上） |
| `.sealing_reports` / `.sealing_reports_info` | 0x157780/b8 | `.hkr` 取证件写入点 |
| `Covault-appsec.so hash check duration time : %ldms` | 0x155fa0 | 自哈希校验日志 |

dex 侧（`classes.dex`）：`covault-appsec`/`covault-intelli`/`doPreload, failed to load appsec so`/`ErrCode`；
`assets/sealed1/2.dex` 静态无明文（加密 payload）。`readelf -sW` 确认 1 774 064 B、`.text` 0x17130 起。

## §2 动态读取集（设备窗，uprobe，**本轮主证据**）

方法：cell bionic libc = `/apex/com.android.runtime/lib64/bionic/libc.so`（zygote root 视图提取，`20-cell-libc-symbols.txt`）；
`readelf -sW` 取 `__system_property_find` @ **0x9e230**、`__system_property_get` @ **0x9e290**。
`/sys/kernel/tracing/uprobe_events` 两条 `p:` 探针（`key=+0(%x0):string`），limbus launch 前后 ~12–14 s，
ring buffer 原文 = `uprobe-props.txt`（391 行，filter `key~"ro.*"`）、`uprobe-nonro-props.txt`（3 731 行，filter `key!~"ro.*"`）。
**AppSealing 判定线程 = `Thread-3`**（与 T57 kprobe 取证同一命名），其属性读全集（两窗一致，判定窗口 ~0.10 s 起、
+3.3 s（SIGALRM 看门狗）与 +10.5 s 各重跑一代，与 T57 报告的判定节拍吻合）：

| 属性键 | Thread-3 读取次数/代 | 本机现值（`getprop-candidates.txt`） | 状态 |
|---|---|---|---|
| `ro.package.name` | 6 | **空** | 非判据（空值无法携带「像 root」的信息） |
| `ro.build.product` | 6 | `droidloom` | 已单变量测（= `ro.product.device` 实验）**阴性** |
| `ro.build.fingerprint` | 6 | `Lenovo/aosp_cf_arm64_only_phone/…` | 三段单变量测（brand/flavor 派生/device）**全阴性** |
| `ro.bootimage.build.fingerprint` | 4–6 | **空** | 非判据 |
| `ro.kernel.titan` | 2–3 | **空** | 非判据（经典 `ro.kernel.*` 模拟器键，空 = 干净） |
| `ro.build.version.incremental` | 2–3 | `15885347`（AOSP Cuttlefish build ID） | **本轮单变量实测，阴性**（§3） |
| `init.svc.su_daemon` / `init.svc.daemonsu` | 2 | 不存在（find 空） | SuperSU 痕迹键，本机干净 |
| `supolicy.loaded` / `sukernel.daemonsu.launch` | 2 | 不存在 | 同上 |
| `persist.sys.timezone` | 2 | `GMT` | 环境指纹，非 root 判据 |
| `log.tag.AppSealing` / `persist.log.tag.AppSealing` | 2 | 空 | 调试开关 |
| `dalvik.vm.allow_profile_code` | 6 | 空 | ART 面 |

⇒ **Thread-3 的属性读取集里没有任何一个键在本机取到「可疑值」**：root 痕迹键全空、模拟器键全空；
有非默认值的只剩 fingerprint 家族与 incremental，而 fingerprint 家族四个单变量已全阴性、incremental 本轮实测阴性。

取证边界（如实登记）：uprobe 只覆盖 `__system_property_find/get` 两个入口的**属性面**；Thread-3 的文件读取面
（`/proc/self/mounts`×6、`/proc/self/mountstats`×4、su 六连 stat、`/proc/self/maps`）由 T57 kprobe 取证覆盖，
本轮未重复。`$comm` 过滤语法本机内核不支持（EINVAL，`30-uprobe-attempts.txt` 有原文），改用 key 正/反 glob 两窗。
**用后清理：`uprobe_events` 清空、`tracing_on=0`，`TRACE_CLEANED`**（`31-trace-cleanup.txt`）。

## §3 单变量实测：`ro.build.version.incremental`（**阴性**）

改动 = `app_properties.rs::release_properties()` 一处（droidloom-supervisor，`patches-userland/droidloom-appsealing-identity-20261205/app_properties-r22-incremental.diff`）：
把该键统一改写为 `2026120500`（app_properties 生成 `android-properties/0.prop` bind 到 `/system/build.prop`——
**第一次尝试改 development.rs 的 system/build.prop 直挂被 droidloom 自己的 android-properties bind 覆盖、键未变、判无效**，证据 `e23-*`）。
前置门 `resolve-activity` = `.LimbusCompanyActivity` 通过（`f00-`/`f22-`）；**可见变化 = 2 个属性键（非严格单变量，如实登记）**：`ro.build.version.incremental` 与由它派生的 `ro.build.fingerprint` 第 4 段（`f23-getprop-diff.txt` 里 6 行 diff = 这两键各一对，另一条 `reboot,vold-failed,…` 是重启导致的 bootreason 记录）。
编译复现性双向核实（基线树重编 = 在役 sha `0f175d5c…`、改动树 = `3bec0d5a…`）。

| 判据 | 读数 | 件 |
|---|---|---|
| `Root_Detection` | **1**（未翻 0） | `f30-incremental-hkr.txt` |
| `ErrCode` | 20059 | 同上 |
| `Kill Process` 计数 | 3（基线 2–3，同型） | `f30-incremental-launch.txt` |
| 存活 | **3.93 s**（基线 3.96 s） | 同上 |
| 阴性对照（回滚后） | `Root_Detection=1` / 3.94 s ⇒ 判据没被吞 | `f50-negative-control-*.txt` |

回滚已核实：`/usr/bin/droidloom-supervisor` sha 回 `0f175d5c…`（`f43-`/`f60-final-state.txt`）、`getprop` 回 15885347、cell `Android is ready`。
**结论：ro.build.version.incremental 不是判据。至此类目下 Thread-3 属性读取集的每一个非空值键都已被单变量否证。**

## §4 通过路线（对账：静态清单 ∩ 动态读取集 ∩ 现值）

判定链现状（T57 + 本轮合并）：Thread-3（launch +0.10 s 起，SIGALRM 看门狗 +3.13 s 重跑）依次读
**文件面**（mounts/mountstats/su 路径/maps，kprobe 已取证）+ **属性面**（§2 表）→ 结论写入 `.hkr`（23 键，判据本身不落盘）→ 自挂 SIGALRM 杀进程。
属性面全阴性 + mounts 面 R1 阴性 + libbinder 内容面不可测（cell 不 ready）之后，剩余可判据面只剩
**maps 内容**（`/proc/self/maps` 是库内明文确认的读取对象；第十八轮只看过 `grep -c droidloom`=0，**未看过 maps 全文里其它可疑模块/路径**）与
**未观测面**（bind/connect、其它 syscall）。

| # | 检测点 | 当前值 | 目标值 | 改哪里 | 判据 | 状态/风险 | 回滚 |
|---|---|---|---|---|---|---|---|
| R1 | `ro.build.version.incremental` | 2026120500（实验时）→ 已回 15885347 | 非账 | app_properties.rs 一处 | `.hkr` 翻 0 | **已测：阴性** | supervisor sha `0f175d5c`，已核 |
| R2 | maps 内容（非 droidloom 品牌串） | 未取全文 | — | 无改动（先只读取证：launch 抢跑 dump `/proc/<pid>/maps` 全文，对照引擎在找什么） | `.hkr` 翻 0 | **未验证**；只读取证零风险 | 零改动（只读） |
| R3 | 属性面组合值（fingerprint 全串一次性 brand+product+device+incremental 同改） | aosp_cf 系 | 正常 OEM 样 | identity.rs+app_properties.rs | 同上 | **未验证**；已知风险 = 六键同改会致 PM 层 launcher 不可解析（T57 记录），必须先修 PM 面；单键已全阴性，组合通过概率不承诺 | supervisor 逐字节回 `0f175d5c` |
| R4 | `DROIDLOOM_CELL`/`u:r:droidloom_unconfined:s0`（libbinder 内容） | 在 | 中性 | droidloom 源码改串+全部消费点后重编镜像 | 同上 | **未验证**；上一轮证明文件级等长替换必致 cell 不 ready，且本轮裁决「不重编 cell 镜像」 ⇒ 本轮不可做 | 需重编镜像，超本轮边界 |
| R5 | 非 uprobe/kprobe 覆盖面（bind/connect、/dev 节点、socket 名） | 未观测 | — | — | — | 未验证；需新一轮 syscall 取证 | 零改动 |

**没有任何一条路线在本轮声称「成功达成」**；R1 已实测为阴性，R2 是下一件最便宜且零风险的动作（只读）。

## §5 硬线与收尾

- 设备锁窗（`device-lock` flock，`scripts/lib-device-lock.sh`）：**18:29:05–18:33:12**（第一次尝试+判定）与
  **18:36:40–18:40:50**（修正后实测），两窗均整笔持锁、`LOCK_WAIT=1800`；动态取证窗（uprobe 三次）在 18:22:34 起的同一持锁会话内。
- 零分区/零槽位写入；无 `pm clear`、无 app 重装、不写 image；`adb -s 10.177.0.2:5555`；未触碰 `MDX5T…`（P40pro 他人机）。
- 设备终态：supervisor/droidloomd sha 双件回在役值、`getprop` 回基线、cell `Android is ready`（`f60-final-state.txt`）。
- **marker：`/tmp/elden-r22-laneA.done` 已 touch（18:41）**，lane c 可起。
- tracefs 已清理：`uprobe_events` 空、`tracing_on=0`、`TRACE_CLEANED`（`31-trace-cleanup.txt`）。
- 不改 `TASKS/**`/`INDEX.md`/`AGENTS.md`；不 commit/push；零外发。

## §6 gate 输出

（gate 复跑输出见本文件末尾追加段。）

## §7 gate 复跑输出（收口时逐字贴回）

```
== lane a ==
  ok:   A1 报告契约（静态/动态/路线/判据/Root_Detection/诚实/回滚/锁）
  ok:   A2 静态 strings 原件落盘
  ok:   A3 uprobe 日志含属性键读数
  ok:   A4 证据件 77（≥6）
  ok:   A5 未声称已通过（诚实口径）
  ok:   A6 marker /tmp/elden-r22-laneA.done 在位（lane c 可起）
  ok:   X 阴性对照（a）：桩报告判红
== gate rc=0 ==
```

## §8 L0 复核（父代理，2026-12-05T10:5xZ）

| 锚点 | 独立复核结果 |
|---|---|
| gate | `bash .../gate.sh --lane a` 独立重跑 **rc=0**；另做变异测试（在报告正文插一句「我们已通过 AppSealing 校验」而无 `Root_Detection=0`/阴性对照/存活>60 s）⇒ **A5 判红**，门有牙 |
| 静态清单 | `out/limbus-howto-20261205/appsealing-strings.txt` 在（77 件证据之一）；抽核 `sealed%d.dex`、`/proc/self/maps`、`ptrace` 三串命中 |
| 动态读数 | `uprobe-props.txt` 有 `ro.*` 键名；报告 §2 的 6 个 `ro.*` + 7 个非 ro 键与件一致；`31-trace-cleanup.txt` 有 `TRACE_CLEANED` |
| 单变量实证 | **修正一处**：初稿写「可见键变化 1（严格单变量）」不成立 —— `f23-getprop-diff.txt` 实为 **2 个属性键**（`ro.build.version.incremental` + 派生 `ro.build.fingerprint` 第 4 段），已在 §3 改口。结论不变且更强：**两键同时变仍 `Root_Detection=1`** ⇒ incremental 面否证 |
| 回滚 | `f43-rollback-sha.txt` = `0f175d5c…`（与在役一致）；`f50` 阴性对照 `Root_Detection=1` / 3.94 s ⇒ 判据未被吞 |
| 锁窗与 marker | 报告 §5 记 18:29–18:33 / 18:36–18:40 两窗；`/tmp/elden-r22-laneA.done` 在位（18:41） |

**判读（本轮真正的新增，非「通过」）**：AppSealing 的检测串与属性键**运行时解密**，静态面只剩 ~17 条明文；动态 uprobe 抓到判定线程每代固定读 **6 个 `ro.*` + 7 个非 ro 键**，其中非空值键到本轮结束已**全部单变量否证**。⇒ 剩下唯一未覆盖的是「读到的值全干净、仍判 root」的那部分判据面（maps 内容 / 未观测 syscall / 非属性通道），已在 §4 R2/R5 列出并标未验证。
