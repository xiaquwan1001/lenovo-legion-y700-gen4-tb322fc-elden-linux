# Limbus × droidloom cell 零改动只读取证（r108 lane D · LIMBUS-EVIDENCE0，2026-12-15）

> **性质：只读证据轮。** 本轮设备动作 = 4 个 `scripts/device-lock.sh -w 300` 持锁窗，全部为
> `ssh elden-root`（平板 Linux 宿主）与 `ssh elden` → `adb -s 10.177.0.2:5555 shell` 只读查询 + `tar -czf -` 读回；
> **未 launch limbus、未重启/停止 cell、未写设备任何文件、未改镜像/内核/补丁、未触碰非本机 adb 设备（10AF5J0FHQ0039G / MDX5T20730009849）**。
> 写面 = `reports/limbus-evidence-r108-20261215.md`、`out/limbus-r108/**`、`reports/artifacts/limbus-r108/**`、
> `reports/artifacts/r108/LIMBUS-EVIDENCE0/receipt.md`；未写 `TASKS/**`、`versions/**`、`patches/**`、其他 lane；未 `git commit`。
> 证据分级：**[实测]**（本轮原始输出，命令与日志见各节 / `out/limbus-r108/`）/ **[既有实证]**（复用 T57/r24/r26/r49/r96 等已有判词，不重推）/ **[未取证]**（不得当结论）。
> **基线复用（明确不重推）**：T57 已 🟢 收口（`TASKS/next/T57.md`）；r96 情报台账（`reports/limbus-intel-r96-20261213.md`）只作线索；
> r106 已只读确认过 `.sealing_reports` 里只有 `.hkr/.ro/.str/.so.hkr/requestExit.ext`（`reports/limbus-cant-run-20261215.md` §1）。
> 本轮按 r96 §5 建议的顺序做 **U1/U2/U4 三条零改动只读 + U6 顺带 + 主机静态候选表**，**回答「明牌在哪」这一批直接证据问题**。

---

## 0. 结论（先给）

| 面 | 本轮判词 | 关键数字 |
|---|---|---|
| **U1 `.sealing_reports` 全枚举** | **关闭：无明文报告、无点名检测项** [实测] | 目录共 **464 件** = 120 `.hkr` + 120 `.str` + 221 `.ro` + 1 `.so.hkr` + 1 `requestExit.ext`(1 B NUL) + 1 `working`(0 B)；全部为 ASCII 文本；`.hkr` 23 键恒定、`.str` 21 键、`.ro` 23 键或 3 键短件；**判词只剩 3 种 msg**（`20059` 拒绝文案 / `/#@!/Error - -3 / 0` / `/#@!/LAUNCH`），无任何检测项名、无 mount/device/suspicious 字段。**附带新查了同级 `.sealing_reports_info/`（r106 未列）**：3 个 18 位纯数字文件（120069 / 19 / ro120071），无内容语义。 |
| **U2 cell 已装包清单** | **关闭：无明牌可疑包** [实测] | `pm list packages` **139** 包 / `-3`（第三方）**7** 包（limbus、trime、fossify keyboard、`com.elden.roundtrip`、`com.android.droidloom.home`、`com.android.droidloom.ime`、`com.xingin.xhs`）；严格 token 粗筛（su/magisk/kernel/root/xposed/frida/hack/lsp/mt/lucky/多开…）**命中 0**；宽子串 12 行全是 AOSP 系统包（media/module/manager/egg/…）。 |
| **U4 cell 内核面可见性 + 品牌串** | **关闭：cell 内 `/proc/modules`、`/proc/kallsyms`、`/sys/module` 无品牌串；且 cell 内核面被大幅遮蔽** [实测] | cell `/proc/modules` 52 行（与宿主同名同序，仅地址列零化 `0x0`）；cell `/proc/kallsyms` 320578 行符号名可见、地址全 `0000000000000000`（宿主同符号真实地址）；cell `/sys/module` = **No such file or directory**（宿主 1362 项）；cell `/sys` 只剩 `block bus class dev devices fs`、`/sys/class` 1 项。品牌 token `droidloom/elden/kernelsu/sukisu`：modules、kallsyms、sys.module **全 0**；`rust` 在 kallsyms 1804 raw 全是内核自带 `__rust__*`/`rust_binder`/`rust_helper`/`*trust*`（去 trust 后 1767，其中 1715 = rust_binder/rust_helper/`_R*`），**非 droidloom 品牌**。 |
| **U6 `TracerPid`（顺带）** | **基线 = 0** [实测] | cell `adb shell` 自身与 init/system_server/adbd/zygote64 均 `TracerPid: 0`；全 cell 扫 `/proc/[0-9]*/status` **90 个文件，非零 TracerPid = 0**；宿主 systemd 亦 0。 |
| **主机静态候选表** | 已出件 [既有实证 + 本轮实测叠层] | `out/limbus-r108/observable-candidates.tsv`（**20 行 P01–P20**），供 lane C 用；不重推 T57/r49 结论。 |

**一句话给「探测点位」线**：在现有 droidloom cell 上，**明牌类（U1 报告文本 / U2 包名 / U4 内核串）三条全部阴性** —— 判定依据仍只在运行时（syscall/内存/密文载荷），
与 r96 情报「AppSealing root 检查 very basic」的说法不矛盾但也不吻合：**我们没有在任何可读静态面（报告、包名、内核符号）踩到显眼的判据**；
下一步单变量候选仍应是 r96 §5 的 **L4（`/proc/self/environ` 取样）** 与 **L5（`mountstats` 内容）**，以及 lane C 的 root-Android 阳性对照（见 §6/§7）。

---

## 1. 设备 / cell 现态与边界证据（[实测]）

- 4 个设备锁窗（`scripts/device-lock.sh -w 300`）：`13:27:49–13:28:00`（探针 1）、`13:28:57–13:28:59`（探针 2）、`13:29:46–13:29:48`（探针 3）、`13:30:57`（探针 4）CST；**设备窗合计 ≈3 min**（≤15 min 上限）。
  锁外只有一次 13:23:43 的 `ssh elden-root 'uptime; hostname; date'` 连通性只读检查（未取任何业务读数，如实登记）。
- 设备：内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06`、uptime 3:48、`systemctl --failed`=0、`boot_id c298aa27-9ff3-4fb8-9177-b9b0c7ccf45e`。
- cell：`droidloomctl status` = `cell u1001 is running from /etc/droidloom/cell.json; Android is ready`；`adb devices` = `10.177.0.2:5555 device`（`product:droidloom_elden model:Lenovo_Legion_Y700_Gen4 device:elden`）；
  cell 内 `sys.boot_completed=1`、`ro.product.name=droidloom_elden`、Android 17、`getenforce=Disabled`、`pidof com.ProjectMoon.LimbusCompany` 空（未 launch 残留 0）。
- 无任何写设备命令；4 个探针脚本全文落盘（`probe.sh` sha256 `580ee157…`、`probe2.sh` `055355b1…`、`probe3.sh` `35530dfc…`、`probe4.sh` `f1a006ae…`），
  每步原始输出 `out/limbus-r108/step*.log`、`probe*-run.log`。唯一设备侧动作 = `ls`/`find`/`cat`/`sha256sum`/`grep`/`od`/`tar -czf -`（只读）、`pm list`、`getprop`、`logcat -d`。

---

## 2. U1：`.sealing_reports` 全枚举（[实测]，**结论：无明文报告、无点名检测项**）

命令（节选；全文见 `out/limbus-r108/probe.sh` / `probe2.sh`）：
```bash
# 宿主侧（平板 Linux 上的 droidloom 用户 1001 存储）
ssh elden-root "ls -laR --time-style=full-iso $REP_ROOT"
ssh elden-root "find $REP_ROOT -type f -printf '%TY-%Tm-%TdT%TH:%TM:%TS %s %p\n' | sort"
ssh elden-root "find $REP_ROOT -type f -print0 | sort -z | xargs -0 -r sha256sum"
ssh elden-root "tar -czf - -C $(dirname $REP_ROOT) .sealing_reports" > out/limbus-r108/sealing_reports.tar.gz
ssh elden-root "timeout -k 5 40 find /var/lib/droidloom/users/1001 -maxdepth 8 -iname '*sealing*'"
# 主机本地（对读回件做 file / 全量解析 / 键值分布）
tar -xzf out/limbus-r108/sealing_reports.tar.gz -C out/limbus-r108/extracted
```

### 2.1 目录全貌（宿主侧存储，cell 内 `/data/data/...` 对 adb shell uid=2000 不可读）

| 项 | 读数 |
|---|---|
| 路径 | `/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports`（`drwx------ 10105:10105`） |
| 子目录 | `com_ProjectMoon_LimbusCompany/`（所有报告件）；根下另有 0 B `working` |
| 文件总数 | **464**（`find` 计数；tar 解包后本地复核同 464） |
| 扩展名 | `.ro` **221**、`.hkr` **120**、`.str` **120**、`.so.hkr` **1**、`.ext`（`requestExit.ext`，内容 = 1 字节 `0x00`）**1**、无扩展 `working`（0 B）**1** |
| 类型 | `file(1)`：全部 `ASCII text, with no line terminators`（除 `working` empty、`requestExit.ext` 1 B NUL）；**无二进制/压缩/加密件** |
| 大小分布 | `.hkr` 752/764/765/770/771/779 B；`.str` 607/619/625/634 B；`.ro` 89/676/688/689/694/695/703 B；`.so.hkr` 164 B |
| 最新件 | `2026-12-15AM031300.{hkr,ro,str}`（mtime 2026-12-15 11:13:00 +0800）+ `2026-12-15AM030939.so.hkr` |
| 其它 sealing 路径（user 1001 / droidloom / /data） | 只多出 **`.sealing_reports_info/`**（见 §2.3）；`/data` 侧无 |

### 2.2 全部 464 件的内容结构（解析 `|*|` 对分隔、`$%^` 键值分隔 —— r49/`limbus-hkr-fields` 的正确口径）

| 件类 | 份数 | 键集 | 关键值（本轮全量计数） |
|---|---|---|---|
| `.hkr` | 120 | **23 键**（createdTime/GUID/SealingID/COREVERSION/PACKAGENAME/Root_Detection/Emulator_Detection/Emulator_ProductName/Emulator_Version/HOUDINI_SYSTEM/KERNEL_VER/reporter/has_as_webview/has_as_react_native/service_version/WIFI_SECURITY_PROTOCOL/dexLoadedTimeFromLaunch/mode/Target/ErrCode/msg/hackingDetectedTimeFromLaunch/instruction_set） | `Root_Detection`=`1` 120/120；`ErrCode`=`20059` 120/120；`Emulator_*`/`HOUDINI_SYSTEM`/`instruction_set` 全 `''`；`COREVERSION`/`service_version`=`2.35.1.0`；`Target`=`SVC`；`mode`=`R`；`msg`=`[20059] Launching the App on rooting device is not allowed. The APP will be closed./#@!/-1 / 0` |
| `.str` | 120 | 21 键（比 `.hkr` 少 `ErrCode`、`hackingDetectedTimeFromLaunch`） | `Root_Detection`=`''`；`msg`=`/#@!/LAUNCH`；中间件（LAUNCH 时刻未判定） |
| `.ro` | 221 | 23 键 **120** 份 + 3 键短件 **101** 份（GUID/ErrCode/msg） | `Root_Detection`=`''`；`ErrCode`=`20061`；`msg`=`/#@!/Error - -3 / 0`（启动早期失败上报） |
| `.so.hkr` | 1 | 3 键（GUID/ErrCode/msg） | `ErrCode`=`20059`，msg 与 `.hkr` 同（精简版） |
| `requestExit.ext` | 1 | — | 1 B `0x00` |
| `working` | 1 | — | 0 B |

- 全字段值扫描（排除 `msg` 外的全部键）：**没有任何字段值命中** `su|magisk|xposed|frida|root|emulator|houdini|hack|mount|debug|ptrace|detect|trace|hook|integrity|safetynet|/proc|/system`（除固定的 `Root_Detection`/`Emulator_*`/`HOUDINI_SYSTEM` 键名与空值）。
- `msg` 全库去重后**只有 3 种**（见上表），没有「检测到了什么」类文本；`hackingDetectedTimeFromLaunch` 本轮 36–89 ms（51 个不同取值，集合见 §2.4 摘要）。
- **回答 r96 的问题「有无明文报告/点名检测项」：没有。** `.sealing_reports` 里只有结论位（`Root_Detection`/`ErrCode`/`msg`/`hackingDetectedTimeFromLaunch`）+ 环境位（`KERNEL_VER`/`Emulator_*` 等），与 T57 字段考古一致并覆盖到全部 464 件、全部扩展名 [实测 vs 既有实证：`archive/20261219-reports-old/limbus-hkr-fields-20261129.md`]。

### 2.3 `.sealing_reports_info/`（r106 没列到；本轮首查）

| 项 | 读数 |
|---|---|
| 路径 | `.../com.ProjectMoon.LimbusCompany/.sealing_reports_info/`（`drwx------`），子目录 `com_ProjectMoon_LimbusCompany/` 为空 |
| 文件 | `120069`、`19`、`ro120071`，各 **18 B**，纯 ASCII 数字（`790956753594319861` / `790956753594319395` / `790956753594319386`），sha256 见 `step2b-sealing_reports_info.log` |
| 判读 | 三个 18 位数字（GUID 尾号对得上对应 `.hkr`/`ro` 的命名？仅记录；无检测项/无文本）→ **无明文检测项**；tar 落 `out/limbus-r108/sealing_reports_info.tar.gz` |

### 2.4 其它只读枚举（同一 app data 下，未见其它报告类件）

- `app_payload_lib/`（mtime 2026-12-15 11:13:00，随 launch 更新）：`0MYWVHFFBNMJ9KZKRPDAZ82S2Q3V7YYN.dex`（194592 B，Dalvik 038，strings 为 billing/coroutines）、
  `1CKW9FRL2D4RXKB4P4EODGXF6GQTE5HF.dex`（3429472 B，含 `com.projectmoon.rawinputdetector` 等 app 自身类；strings 无 covault/AppSealing/检测项名；`ANDROID_DETECTED` 是 Unity/Android 常量）、
  `empty_classes.dex`（2324 B）/`empty_classes.zip`/`empty_classes_*.zip`（1203 B）/`.meta`（31 B：`TJRVWSJ24E8RSLXGV79D3UVSTT8UTHF`）/`sealeh.bdc`（8 B：`6f 21 12 10 cc 70 45 31`）[实测]。
  → 只读拉回 `out/limbus-r108/app_payload_lib.tar.gz`；**未深挖**（不在本轮 lane 范围，列候选给 Lane C）。
- `files/`（60 K：crashlytics open-sessions/report 909 B、firebase、`vkqcache.bin` 32 B）、`shared_prefs/`（4 个 xml，无检测项）、`databases/`（google 测量库）、`cache/`（资源 jar）、`oat/`、`/sdcard/Android/data/<pkg>/`（Unity shader/analytics 缓存）—— 均无第二套报告 [实测]。
- `.sealing_reports` 之外 `find` 无其它 `*sealing*`（`/var/lib/droidloom/users/1001` maxdepth 8、`/var/lib/droidloom` maxdepth 6、`/data` maxdepth 5）[实测]。
- cell 侧：`adb shell` uid=2000；`ls /data/data/com.ProjectMoon.LimbusCompany/` = `Permission denied`（shell 非 root）；`/sdcard/Android/data/<pkg>` 可读（见上）[实测]。**cell 内没有 su/root 可绕过，宿主侧读已覆盖同一数据。**

---

## 3. U2：cell 已装包清单（[实测]，**结论：无明牌可疑包**）

命令：
```bash
ssh elden "ADB_GUARD_TIMEOUT=80 adb -s 10.177.0.2:5555 shell 'pm list packages -f'" > out/limbus-r108/pm-list-packages-f.txt
ssh elden "ADB_GUARD_TIMEOUT=80 adb -s 10.177.0.2:5555 shell 'pm list packages -3'" > out/limbus-r108/pm-list-packages-3.txt
ssh elden "ADB_GUARD_TIMEOUT=80 adb -s 10.177.0.2:5555 shell 'pm list packages'"   > out/limbus-r108/pm-list-packages.txt
```

| 项 | 读数 |
|---|---|
| 总包数 | **139**（`pm list packages` 与 `-f` 各 139 行，stderr 空） |
| 第三方 `-3` | **7** 包：`com.ProjectMoon.LimbusCompany`、`com.osfans.trime`、`org.fossify.keyboard`、`com.elden.roundtrip`、`com.android.droidloom.home`、`com.android.droidloom.ime`、`com.xingin.xhs` |
| 非标准前缀（非 android/com.android/com.google 等） | 8 包 = 5 个用户/测试 app（`com.ProjectMoon.LimbusCompany`、`com.osfans.trime`、`org.fossify.keyboard`、`com.xingin.xhs`、`com.elden.roundtrip`）+ 3 个 `org.droidloom.*` overlay（`framework.display` / `settings` / `wifi`）；另 2 个 droidloom 自有包 `com.android.droidloom.home` / `com.android.droidloom.ime` 前缀属 `com.android` |
| 严格 token 粗筛 | 正则 `(^|[._-])(su|magisk|kernel|kernelsu|root|xposed|frida|hack|lsp|lsposed|parallel|dual|clone|multi|mt|mtmanager|lucky|luckypatcher|patcher|gameguardian|gg|virtual|vmos|island|shizuku|apatch|sukisu|zygisk|riru|edxposed|sandhook|bahan)($|[._-])`（大小写不敏感，对 139 行包名）→ **命中 0** |
| 宽子串粗筛 | `su|magisk|kernel|root|xposed|frida|hack|lsp|parallel|dual|clone|multi|mt|manager|lucky|patcher|gameguardian|gg|virtual|vmos|island|shizuku|apatch|zygisk|riru|edxposed|sandhook|bahan` → **12 行命中，全部为 AOSP 系统包**：`com.android.providers.media.module`、`com.android.modulemetadata`、`com.android.companiondevicemanager`、`com.android.credentialmanager`、`com.android.documentsui`、`com.android.proxyhandler`、`com.android.cellbroadcastreceiver.module`、`com.android.mtp`、`com.android.vpndialogs`、`com.android.storagemanager`、`com.android.egg`、`com.android.hotspot2.osulogin` |
| 判读 | 没有 Magisk/SU/Xposed/Frida/MT/Lucky/GameGuardian/多开/虚拟容器类包；`org.droidloom.*` 与 `com.android.droidloom.*` 是 droidloom 自身框架（home/ime/overlays）；`com.elden.roundtrip` 是本机测试 app；`com.xingin.xhs` 是用户 app。**与 r96 情报 N4（「装 Magisk 管理器包名即判 root」）对不上：我们没装也照样 20059** ⇒ 包名面不是我们的触发项（判据是「cell 无明牌包」而非「包名面永不会判」）。 |

---

## 4. U4：cell 内核面可见性 + 品牌串（[实测]，**结论：无品牌串；cell 内核面被遮蔽**）

命令（cell 经 `acell` base64 → `adb shell sh`；宿主经 `ssh elden-root`）：

| 项 | **cell**（`adb shell`，uid 2000） | **宿主**（平板 Linux `ssh elden-root`） |
|---|---|---|
| `/proc/version` | `Linux version 7.4.0-rc6-debug-vk189-suspend-rustbinder-gecf6cff7cb06 (elden@y700) … #6 SMP PREEMPT Mon Dec 14 14:01:58 CST 2026` | 同串（同一内核） |
| `/proc/cmdline` | `androidboot.hardware=droidloom androidboot.serialno=droidloom androidboot.selinux=permissive androidboot.debuggable=0 androidboot.veritymode=enforcing androidboot.verifiedbootstate=green` | 真实宿主 cmdline（`console=ttyGS0… elden_root=LABEL=linux androidboot.slot_suffix=_b … androidboot.serialno=HA2EXB0E … androidboot.verifiedbootstate=orange …`） |
| `/proc/modules` | **52 行**；`-r--r--r-- root root`；模块名/大小/引用/状态与宿主逐行相同，**仅末列地址全 `0x0000000000000000`**（sha256 `36fb4d30…`） | 52 行；同名同序，**地址为真实 `0xffffc476…`** |
| `/proc/modules` 品牌 token | `droidloom=0 elden=0 kernelsu=0 sukisu=0 rust=0` | 同左，全 0 |
| `/proc/kallsyms` | **320578 行**；`-r--r--r--`；符号名可见，**地址全 `0000000000000000`**（如 `0000000000000000 T _text`） | 320578 行；符号名同，**地址真实**（`ffffc47708a80000 T _text`） |
| `/proc/kallsyms` 品牌 token | `droidloom raw=0`、`elden raw=0`、`kernelsu raw=0`、`sukisu raw=0`；`rust raw=1804` | **完全同值**（1804/0/0/0/0） |
| `rust` 真伪分辨 | 去 `trust` 后 **1767**；其中 `rust_binder|rust_helper|_R*` **1715**（内核自带 Rust binder 驱动与编译器 helper）；样本 `__rust__adddf3`、`_RNvMs3_…11rust_binder…`、`rust_helper_atomic_read` | 同左（同一内核） |
| `/sys/module` | **`ls: /sys/module: No such file or directory`**（cell `/sys` 只剩 `block bus class dev devices fs`；`/sys/class` 仅 1 项） | **1362 项**；品牌 token 全 0（无 droidloom/elden/kernelsu/sukisu/rust 模块名） |
| `kptr_restrict` / `tainted` | `0` / `0` | `0` / `0` |

- 判读：**cell 的 `/proc/modules`、`/proc/kallsyms`、`/sys/module` 都看不到 droidloom/kernelsu/sukisu/elden 品牌串** [实测]（`KERNEL_VER` 里的 `rustbinder` 只出现在 `/proc/version` 和报告 `KERNEL_VER` 字段，是内核版本串不是模块/符号）。
- **新事实（供后续判据/情报对账）**：cell 不仅没有 `/sys/module`，`/proc/kallsyms` 与 `/proc/modules` 的**地址列被显式零化**（宿主同内核不零化）⇒ 这里有一层 droidloom 侧 `/proc` 过滤/遮蔽；`getenforce=Disabled` 下 `shell` 仍不能读 `/data/data/<pkg>`。
- 对照 r96 U4 假说（「`/proc/modules` 全局可读可 grep 出 kernelsu」）：**在 droidloom cell 不成立**（无 kernelsu、无品牌串、地址还归零）；但在真机 root（KSU/SUSFS）上仍值得作为阳性对照重复同一条命令（Lane C）。
- 坑记录：对 `/proc/kallsyms` 裸 `grep -i rust` 会因 `trust/trusted/untrusted` 命中虚高（1804 → 去 trust 1767 → 真 rust 系 1715），后续判据请用 `grep -iE 'rust' | grep -ivE 'trust'`。

---

## 5. U6：`TracerPid` 基线（[实测]，**全 0**）

- cell：`adb shell` 自身 `/proc/self/status` → `TracerPid: 0`；既有进程 `pid=1`(init/`main`)、`system_server`、`adbd`、`zygote64` 均 `TracerPid: 0`；
  **枚举全 cell `/proc/[0-9]*/status`：`total_status_files=90, nonzero=0`**（无任何进程被 trace）[实测：`step5-U6-tracerpid-cell.log`]。
- 宿主（平板 Linux）：`systemd` pid 1 与 shell 自身 `TracerPid: 0` [实测：`step5-U6-tracerpid-host.log`]。
- 判读：与 r96 GitHub RE「`/proc/pid/status` 的 TracerPid」面一致 —— 我们没 attach app，**基线为 0**；若未来在 root Android 上用 Frida/ptrace 注入，这一项会**自曝**（TracerPid≠0），必须先留干净基线。未 launch limbus（按边界）。

---

## 6. 主机静态：可观测点位候选表（供 Lane C；**复用 T57 结论不重推**）

- 真源表：**`out/limbus-r108/observable-candidates.tsv`**（20 行 `P01–P20`，列 = `id / point / observable / cell_state_r108 / expected_on_clean_android / root_android_capture / closed_by / notes`）。
- 输入件（只读本机既有盘）：
  - `out/limbus-howto-20261205/base.apk`（sha256 `32cbf497…`，manifest 字符串池无第三方 `<package>`；`split.arm64_v8a.apk` `ce2c8ca3…`）
  - `out/limbus-static-r49-20261208/`：`00-sha256.txt`（`libcovault-appsec.so` `eded729f…`）、`43-plaintext-paths.tsv`（45 行明文路径）、`45-msg-table.txt`（75 槽位文案）、`44-errcode-switch.txt`、`33-xref-detection-msgs.txt`、`appsealing-assets/`（21 件熵 ≈7.9–8.0）、`dex/`（含 `sealed1/2.dex`）
- 表格覆盖三类点位（每行都带证据指针与「本仓已判词」）：
  1. **运行时读取面**：property 7 入口 uprobe（P01）、`/proc/self/maps`（P02）、`/proc/self/fd` 全表枚举（P03）、ptrace/TracerPid（P04）、inotify 自 watch `.sealing_reports`（P05）、`unshare+mount`（P06）、`mounts/mountstats`（P07）、su 清单 `faccessat`（P08）、`/system/etc/hosts`（P09）、`/system/build.prop`（P10）、`/proc/%d/*`（P11）、`getuid/geteuid`（P12）、目录遍历 `readdir/lstat/readlink`（P13）。
  2. **报告/落盘面（本轮 U1 直接证据叠层）**：`.sealing_reports` 写入（P14）、`.sealing_reports_info`（P15）、`app_payload_lib`（P16）。
  3. **环境明牌面（本轮 U2/U4 直接证据叠层）**：包清单（P17）、内核 modules/kallsyms/sys.module（P18）、assets/加密载荷（P19）、`.hkr` 23 键（P20）。
- **给 Lane C 的重点暗示**（只列不在本轮结论里新增主张）：① 干净 stock Android 上先录 `P01/P02/P03/P07/P14/P18` 六个基线，再做单变量（装包/属性/mount/模块）看 `.hkr Root_Detection` 是否翻 1；② `P19`（内存 dump 解密表）与 `P13`（运行期路径表）是「能拿到点名检测项」的唯一剩余面，且要评估 `P04`（TracerPid 自曝）；③ 本轮 U1/U2/U4 的 read-only 基线可直接作为「droidloom cell 这侧」的对照列。

---

## 7. 下一步单变量候选（按判决价值/成本排序，**本轮均未做**）

| 序 | 候选 | 依据 | 成本/边界 |
|---|---|---|---|
| 1 | **r96 L4：`/proc/self/environ` 取样**（抓 app pid 在判定前读 environ；若有 `DROIDLOOM_*` 做单变量清一个） | r96 U3 未测；r49 静态 `.so` 无 environ 字面但 r24 未单列；本轮 U4 发现 cell 对 `/proc` 有遮蔽层（地址归零）⇒ environ 也可能被改过 | 只读取样 ~10 min（launch 需父代理裁决） |
| 2 | **r96 L5：`mountstats` 内容单变量**（只改一处 mount 的 source 字段，`mounts` 文本不动） | 我们已见 app 读 mountstats ×4；R1 只否证了 mounts 文本；r96 把它列为唯一未测一刀 | 改 cell mount 参数 + 重启 cell，需父代理批准 |
| 3 | **Lane C：root Android 阳性对照**（干净 stock 基线 → 单变量注入 droidloom 痕迹/props/mounts/包名/模块，看 `.hkr` 是否翻 1；干净 stock 上 limbus 是否 `Root_Detection=0` 也要先证） | 用户新线索；本轮 U2/U4 给阴性基线，U1 给报告面结构 | 主机方案由 Lane C 出；root 安卓目标只能来自本机 a 槽（切槽 + 刷 `out/android-root-20261119` KSU 套件；旧记 U1 线缆人项（已按用户 H56 裁定作废），设备等价不按 SN 区分） |
| 4 | **（可选）`app_payload_lib` 深挖**：`sealeh.bdc`（8 B）与 AppSealing 写盘时序 | 本轮首见（r106 未列）；只在 11:13:00 落盘 | 需读 `.dex` 语义/反编译；本轮不做 |
| — | ~~属性面 / mounts 文本 / SELinux / hosts / maps 内容（按名）/ `/data/adb` / USB 调试~~ | T57 已排除（§6 表 `closed_by` 列） | **不再投** |

---

## 8. 复现命令

```bash
cd /home/xuqianhui/y700-elden
# 4 个锁窗探针（各含 `[lock] acquired` 行；原始输出见 out/limbus-r108/step*.log）
timeout -k 10 900 scripts/device-lock.sh -w 600 bash out/limbus-r108/probe.sh  > out/limbus-r108/probe-run.log  2>&1
timeout -k 10 300 scripts/device-lock.sh -w 300 bash out/limbus-r108/probe2.sh > out/limbus-r108/probe2-run.log 2>&1
timeout -k 10 300 scripts/device-lock.sh -w 300 bash out/limbus-r108/probe3.sh > out/limbus-r108/probe3-run.log 2>&1
timeout -k 10 300 scripts/device-lock.sh -w 300 bash out/limbus-r108/probe4.sh > out/limbus-r108/probe4-run.log 2>&1

# 主机本地复核 U1（全量枚举 + 键值分布，不依赖设备）
tar -xzf out/limbus-r108/sealing_reports.tar.gz -C out/limbus-r108/extracted
find out/limbus-r108/extracted -type f | wc -l                       # 464
python3 - <<'EOF'
import os,collections,re
d='out/limbus-r108/extracted/.sealing_reports/com_ProjectMoon_LimbusCompany'
ext=collections.Counter(); msgs=collections.Counter(); roots=collections.Counter()
for f in os.listdir(d):
    p=os.path.join(d,f); b=open(p,'rb').read()
    if b==b'\x00': continue
    s=b.decode('latin1')
    kv=dict(part.split('$%^',1) for part in s.split('|*|') if '$%^' in part)
    e='.so.hkr' if f.endswith('.so.hkr') else '.'+f.rsplit('.',1)[-1]
    ext[e]+=1; msgs[kv.get('msg','')[:60]]+=1; roots[(e,kv.get('Root_Detection','<absent>'))]+=1
print(ext); print(roots); print(msgs.most_common(5))
EOF

# 主机本地复核 U2 粗筛
python3 - <<'EOF'
import re
pkgs=[l.strip().split(':',1)[1] for l in open('out/limbus-r108/pm-list-packages.txt') if l.strip()]
tok=re.compile(r'(^|[._-])(su|magisk|kernel|kernelsu|root|xposed|frida|hack|lsp|lsposed|parallel|dual|clone|multi|mt|mtmanager|lucky|luckypatcher|patcher|gameguardian|gg|virtual|vmos|island|shizuku|apatch|sukisu|zygisk|riru|edxposed|sandhook|bahan)($|[._-])',re.I)
print(len(pkgs), [p for p in pkgs if tok.search(p)])
EOF

# 既有判词指针（不重跑）
#   T57 收口: TASKS/next/T57.md；r49 静态: reports/limbus-appsealing-static-r49-20261208.md
#   r96 情报: reports/limbus-intel-r96-20261213.md；r106 只读: reports/limbus-cant-run-20261215.md
```
