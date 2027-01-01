# Limbus droidloom cell `Root_Detection=1/20059`：根因候选面静态深挖与下一轮单变量实验（2026-12-28）

- 任务：taskboard `t-20261228-fc7bdc`（host-only 静态深挖；承接 `t-20261228-446d55`、`t-20261228-56f6c3`、`t-20261226-223d8b`）
- 来源：`integrity/reports/limbus-droidloom-run-1.122.0-20261228.md`、`integrity/reports/limbus-droidloom-c1-c4-single-var-20261228.md`、`integrity/reports/limbus-droidloom-surface-probe-20261227.md`、`integrity/reports/limbus-risk-control-zuxos-20261225.md`、`integrity/evidence/droidloom-limbus-run-20261228/`、`integrity/evidence/zuxos-risk-20261225/`、`integrity/evidence/droidloom-surface-20261227/`、`integrity/evidence/droidloom-c14-20261228/`；历史取证 `gaming/limbus/reports/` 与 `gaming/external/projects/armlinux-gaming/reports/`（引文只读）
- 边界：**零设备动作**（未运行 `device-ctl`/`ssh`/`adb`/`fastboot`/`droidloomctl`，未 launch，未重启 cell/主机）；**零外发**（无 push/MR/comment/邮件）；**不改产品/机型特例**；**未写/删 `.sealing_reports`**；APK 仅只读解包到 `/tmp/limbus-static-20261228`（不修改 `device/out/limbus-*` 原件）；未改他人产物/历史证据；**未部署任何设备改动**。
- 新增可复跑静态证据脚本：`integrity/scripts/appsealing-static-evidence.py`（纯 host、离线、只读；产物 `integrity/evidence/appsealing-static-20261228/{summary.json,early-batch.tsv,unprobed-early-paths.tsv}`）。

## 0. 结论（数字先行）

1. **本次静态复核的 AppSealing 库（Limbus 1.122.0，AppSealing 2.35.1.0）与 1.118.0 基线不是同一个二进制**：`libcovault-appsec.so` 两版同为 1,774,064 B，但 sha256 由基线 `eded729f…8b9c` 变为 `ddc0a18a…f2a4`；同 section 布局下 `.text` 有 **99,446 B**、`.rodata` 有 **1,020 B** 差异；`assets/AppSealing/*` 21 件全部重加密（`si` 194,933→207,725 B、`hr` 7,776→7,904 B；`sealed1/2.dex` 大小也变）。⇒ 历史 1.118.0 的读取集/顺序不能直接外推到 1.122.0（状态：**未证实**）。
2. **`20059` 仍是本地编译期常量，且锚点未漂移**：`.so` 内 `mov w2, #0x4e5b` 唯一出现在文件偏移 **`0x977fc`**（编码 `62 cb 89 52`）；明文锚点 `Launching the App on rooting device is not allowed` @`0x14d7f8`、`Root_Detection` @`0x157848`、`hackingDetectedTimeFromLaunch` @`0x157b50`、`KERNEL_VER` @`0x1578d8`、模拟器文案 @`0x14da18` 全部在位（与 r49 同偏移）。**已实证**。
3. **`81 ms` 与 1.122.0 在 ZUXOS 的「第一代首批扫描」时间窗重合**：12-25b ftrace（同版 1.122.0）app 家族首批路径/属性事件在 **t0+0.07952 s…+0.08098 s**（根路径扫描末条 +0.08036 s、线程 `status` 扫描末条 +0.08098 s）；cell 1.122.0 的 `.hkr` 写 `hackingDetectedTimeFromLaunch=81`。⇒ cell 的 20059 发生在 launch 后第一代检查（~0.08 s 级），**不需要**用历史晚窗 `+5.57 s / +10.38 s` 的重复 magisk/su 扫描来解释；ZUXOS 同样执行第一代扫描（且之后还重复两代），但不触发。**已实证（两侧时间和操作序列）/ 推断（触发点就在该首批或更早）**。
4. **静态新增一个 host 可验证的检测分支**：`libcovault-appsec.so` 导入 `getenv`/`access`/`environ`；反汇编在函数 `0x90f18–0x924bc` 内、`bl getenv@plt` @`0x91f98` 前一串立即数字符构造 `"PATH"`，随后读 `getenv("PATH")`、按 `:` 拆目录、构造 `"%s/su"`（立即数 `% s / s u` @`0x9203c–0x92048`），逐目录 `access("<dir>/su", 0)`；任一击中把状态置 4（`0x920a4–0x921a8`）。⇒ **PATH 目录下的 `su` 是明文可验证的 root 检查点**；但 ZUXOS 的 `/system/bin/su` 存在且 ZUXOS 存活，说明「PATH 里找到 su」单独不足以触发 20059（或 KSU 对 app uid 隐藏/该状态位非 kill 位）——**未证实**。
5. **探针覆盖缺口比 12-27 报告结论更窄的「已排除」**：12-25b 首批共出现 **161** 个唯一路径；12-27 `device-droidloom-surface-probe.sh` 的 `ROOT_PATHS`（31 项）/`EMU_PATHS`（38 项）只覆盖一部分，**97 个首批路径从未被该探针检查**，其中 **29 个 root/hook 相关路径**（含 `/system/lib/libsupol.so`、`/system/lib64/libsupol.so`、`/system/etc/init.d/99SuperSUDaemon`、`/magisk/xposed/system/lib/*`、`/dev/.magisk.unblock`、`/dev/.su.d`、`/data/adb/magisk_simple`、`/system/xbin/{sugote,sugote-mksh,.tmpsu,daemonsu}`、`/subin`、`/subin/daemonsu`、`/su/bin/*`、`/su/xbin/su` 等）和 `56` 个 `/sys|/system|/data|/storage|/dev` 类模拟器/环境路径（含 `/sys/module/vboxsf/{srcversion,notes,coresize,sections,uevent}`、`/sys/bus/pci/drivers/vboxguest/{bind,uevent,unbind}` 等）。⇒ 现有 `root_paths=0/31`、`emulator_paths=OK` 不能当作全量排除（状态：**未证实**）。
6. **`/sys/module` 在 cell 侧是已登记但当前轮未复测的强差异面**：历史同 cell 证据（`gaming/limbus/reports/limbus-evidence-r108-20261215.md`、`limbus-u124-r116-20261216.md`）记 cell `/sys/module` = **ENOENT**、`/sys` 仅剩 `block bus class dev devices fs`、`/sys/class` 1 项；ZUXOS 有 `/sys/module`（宿主 1362 项，非 root 侧 499 模块行）。1.122.0 ftrace 首批在 +0.079839 s **`openat2("//sys/module")`**（目录）随后才做 `/sys/module/redfinger_audio`、`/sys/module/vboxsf/*` 等 `faccess`。当前 cell（12-27/12-28 证据）**未复测** `/sys/module` 是否仍 ENOENT；这是下一轮零写只读检查的第一优先项（**未证实 / 需批准只读设备窗**）。
7. **C2 seccomp 旧对照口径需修正**：ZUXOS 1.122.0 **app 进程** `/proc/28481/status` 快照为 `TracerPid: 0`、`Seccomp: 2`、`Seccomp_filters: 1`（`device/out/limbus-rootcap-20261225b/r3r4/r4b-out/snapshot/status`），与 cell `/init`/shell 的 `Seccomp: 2 / 1` 同值；此前「ZUXOS shell Seccomp=0 vs cell shell Seccomp=2」不是 app 对 app 的对照 ⇒ C2 作为差异面的支持度降级（**未证实**，低优先）。
8. **属性面**：首批读的 6 个身份键（`ro.build.version.incremental`、`ro.build.fingerprint`×2、`ro.bootimage.build.fingerprint`×2、`ro.kernel.titan`、`ro.package.name`×2、`ro.build.product`×2，10 次 get）在历史轮均已逐键单变量阴性（r19/r20/r22/r30）；但 **cell 与 ZUXOS 是整组值不同**（见 §3 矩阵），组合/一致性判断从未测过（C3 已证 cell.json `android_file_overrides` 改 `/product/etc/build.prop` 会被 supervisor 的 `android-product.prop` 盖住；要改须补丁/重建 supervisor 身份生成，属**需批准**）。
9. **`/data`/mounts/SELinux/内核串/包名/environ**：R1（mounts 文本 92→31 仍 kill，且该轮三改含 PATH 去 `/system/xbin`）已把 mounts 文本与 PATH 组合排除，但 `mountstats` 内容（U5）与 app `environ`（U3）**仍未在 cell 上实测**；1.122.0 ZUXOS ~15.9 s 全窗 **0 次** app 读 `/proc/self/environ`、`/proc/self/mounts`、`/proc/self/mountstats`、`/proc/self/maps`、`/system/build.prop`（与 1.118.0 时代 cell kprobe 读到 mounts/maps 不同），⇒ 在 1.122.0 上这四类「文件读取」作为首批触发点的支持度进一步下降，但 `environ` 的 libc 内存枚举（`environ` 符号导入）仍不能排除（**未证实**）。
10. **状态总账**：根因 **未解**；上述候选均 **未证实**；下一轮上机实验 **未上机 / 未部署 / 需批准**（零设备动作本轮）；历史单键阴性结论 **已实证**（只读引用，不重推）。

---

## 1. 宿主静态复跑（可复跑命令与读数）

```sh
cd /home/xuqianhui/y700-elden
python3 -m py_compile integrity/scripts/appsealing-static-evidence.py
python3 integrity/scripts/appsealing-static-evidence.py
# 输出：
# so_sha256=ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4 size=1774064
# const_20059={'pattern_le_hex': '62cb8952', 'offsets': ['0x977fc'], 'count': 1}
# early_batch=[0.07952, 0.080981] root_last=0.080362 status_last=0.080981
# early_paths=161 root_paths=55 unprobed=97 hkr_hacktime=81
# OK (rc=0)
```

产物（新目录，不改既有证据）：

| 件 | 内容 |
|---|---|
| `integrity/evidence/appsealing-static-20261228/summary.json` | APK/so 哈希与差异、二进制锚点、明文命中/缺席、导入符号、PATH 检查反汇编定位、资产哈希、ZUXOS 首批统计、cell `.hkr` 字段、断言结果（`assertions_failed: []`） |
| `integrity/evidence/appsealing-static-20261228/early-batch.tsv` | ZUXOS 12-25b app 家族 `t0+0.079..+0.0812 s` 原始事件（时间/线程/pid/probe/path 或 key） |
| `integrity/evidence/appsealing-static-20261228/unprobed-early-paths.tsv` | 首批 161 路径中未被 12-27 探针 `ROOT_PATHS ∪ EMU_PATHS` 覆盖的 97 条 |

### 1.1 静态事实表（[已实证]）

| 项 | 读数 | 证据 |
|---|---|---|
| APK 哈希（与 `manifest-20261228.txt` 核对一致） | base `27ebaf49…39df` 34,559,864 B；split `a37db600…4c18` 70,592,496 B | `summary.json:apk_hashes` |
| `libcovault-appsec.so`（1.122.0） | 1,774,064 B sha256 `ddc0a18a4d33e0de4a287fa2a2fce9359ac8de767cb36cbc2b522ac6e819f2a4` | `summary.json:static_so` |
| 基线（1.118.0）`libcovault-appsec.so` | 1,774,064 B sha256 `eded729f357aa270198b4d7a4abce228559a64d95a3278f0bc53d6f69f8d8b9c`；`.text` diff 99,446 B、`.rodata` diff 1,020 B | 同上 `static_so.baseline` |
| `20059` 指令 | `0x977fc: mov w2, #0x4e5b`（唯一；小端字节 `62cb8952`） | 同上 `const_20059` |
| 明文锚点 | rooting 文案 `0x14d7f8`；`Root_Detection` `0x157848`；`hackingDetectedTimeFromLaunch` `0x157b50`；`KERNEL_VER` `0x1578d8`；emulator 文案 `0x14da18` | 同上 `rodata_anchors` |
| 明文**有** | `/proc/self/maps` ×1、`/system/build.prop` ×1 | 同上 `plaintext_string_hits` |
| 明文**无**（运行期解密/密文载荷） | `/proc/self/environ`、`LD_PRELOAD`、`DROIDLOOM_CELL`、6 个 `ro.*` 身份键、`/proc/modules`、`/sys/module`、`/proc/self/mounts`、`/proc/self/mountstats`、`seccomp`、`SELinux`、`getenforce`、`/proc/self/status` 均 0 命中 | 同上 |
| 导入符号 | `getenv`、`environ`、`access`、`dlopen`、`dlsym` 在；`uname`、`__system_property_get/find` 不在导入表 | 同上 `imports_present` |
| PATH→`%s/su` 分支 | `getenv@plt=0x17000`；唯一直接调用 `bl getenv@plt` @`0x91f98`，前置 12 指令立即数字符恰为 `PATH`；`%s/su` 立即数字符组 @`0x9203c–0x92048`；循环 `access()` @`0x920a4–0x921a8`（函数 FDE `0x90f18–0x924bc`） | 同上 `path_check_disasm` |
| dex 明文字面 | `classes.dex`：`/system/app/Superuser.apk` @`0x911bf`、`/system/xbin/su` @`0x911da`（`classes2.dex` 无） | 同上 `dex_literals` |
| AppSealing 载荷 | `assets/AppSealing/*` 21 件，熵约 7.6–8.0（加密）；`si` 207,725 B、`hr` 7,904 B、`di` 87,936 B；`assets/sealed1.dex` 76,624 B、`sealed2.dex` 1,252,038 B（1.118 为 76,620 / 1,119,018） | 同上 `appsealing_assets` |

> 口径：`/proc/modules`、`/sys/module`、`/proc/self/mounts`、`/proc/self/mountstats`、`/proc/self/environ` 在 `.so` 明文无字面**不等于**运行期不读（路径可运行时解密）；`/proc/modules`、`/sys/module`、root/emulator 路径在 12-25b ftrace 中被实际观测到（见 §2）。
> 说明：`path_check_disasm` 只读反汇编定位，不执行；`getenv` 仅这一处直接调用；`environ` 有 `GLOB_DAT` 导入但在明文指令里未扫到直接 GOT 引用（可能经运行期解密指针/未使用），故 environ 候选只能标「未证实」。

---

## 2. 81 ms 时间线对齐：为什么 cell 更早触发 / 是否不同检测

### 2.1 ZUXOS 12-25b（同版 Limbus 1.122.0、存活）第一代首批实测序列

来源：`device/out/limbus-rootcap-20261225b/r3r4/11-trace-rcap-norm.txt`（539,375 行，t0=`6670.818788`，app 家族 87 个 pid；kprobe/uprobe = `openat2`/`faccess`/`pget`/`pfind`/`preadcb`/`pserial`）。首批窗口 **+0.07952…+0.08098 s**：

| 序 | 相对时间 (s) | 事件 | 计数/读数 |
|---|---|---|---|
| 1 | +0.079413 | `Thread-3`（pid 28542）属性 get：`ro.build.version.incremental`(1) → `ro.build.fingerprint`(2) → `ro.bootimage.build.fingerprint`(2) → `ro.kernel.titan`(1) → `ro.package.name`(2) → `ro.build.product`(2) | **10 次 / 6 键**，末次 +0.079607 |
| 2 | +0.079775…+0.080047 | 模拟器/VM 路径 `faccess` + 目录 `openat2("//system/priv-app")`、`openat2("//sys/module")`：houdini、andy、bst/BlueStacks、ldmnq/LDPlayer、memu、nox、`/dev/qemu_pipe`、redfinger、remixos、tiantianVM、vbox（`/sys/module/vboxsf/*`、`/sys/bus/pci/drivers/vboxguest/*`、`/sys/devices/virtual/misc/vbox*`、`/proc/irq/20/vboxguest` 等） | 79 个非 root/非 proc 路径中的大部分（首批唯一路径合计 161） |
| 3 | +0.080049…+0.080106 | `Thread-3` `openat2("/proc/modules")` **×9**（57 µs 内 9 次，同一线程） | 9 次打开；检查哪些模块名在明文/密文不可见 |
| 4 | +0.080271…+0.080362 | `Thread-3` root/hook 路径 `faccess` 一轮（43 条严格 root-path + libsupol/suhide 等，合计 55 条 root/hook 相关） | 末条 +0.080362 |
| 5 | +0.080632…+0.080981 | 另一线程 `n.LimbusCompany`（pid 28532）枚举 `/proc/<pid>/task` 并对每个线程 `openat2("/proc/<pid>/status")` | 21 个 `status` 打开，末条 +0.080981（查 `TracerPid`/线程名） |
| 对照 | +5.4178 / +5.5192 / +5.572 / +10.381 | `/system/etc/hosts` 26 次；`/proc/self/fd`；晚窗 root-path 第二轮/第三轮（Thread-4） | 晚窗重复扫描在 ZUXOS **存活**情况下也照常发生 |

### 2.2 cell 12-28（同版 1.122.0、被杀）读数

- logcat：t0=`03:11:27.450Z`；`AppSealing: BUILD VERSION : 2.35.1.0` +0.057 s；`Initiate AppSealing Security : ARM64` t0+0.069 s；**`Kill Process [20059]` t0+0.186 s**（距 Initiate +0.117 s）。
- `.hkr`（`2026-12-28AM031127.hkr`，779 B）：`Root_Detection=1`、`ErrCode=20059`、`hackingDetectedTimeFromLaunch=81`、`Emulator_Detection=`（空）、`KERNEL_VER=7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`。
- 历史 cell 同向读数：r26 `.hkr` hackTime 47–89 ms（6 份，含 81 ms）；r28 基线 82 ms；r36 基线 81/86 ms（改 `CONFIG_LOCALVERSION` 的 A 臂 86 ms、B 臂 81 ms，两臂均 kill）——cell 一直是 launch 后 ~0.05–0.09 s 首代判死。

### 2.3 对齐结论（区分事实与推断）

- **已实证**：ZUXOS 同版 1.122.0 在 +0.0794–+0.0810 s 确实执行「属性 6 键 → 模拟器/VM 路径 → `/proc/modules`×9 → root/hook 路径 → 线程 `status`」首批；cell `.hkr` 自计时 `81 ms` 落在同一量级/同一窗口。ZUXOS 晚窗 `+5.572/+10.381 s` 的 magisk/su 重扫是在存活状态下也会发生的重复代，**不是** cell 更早触发的原因。
- **推断（中-高）**：cell 的 `Root_Detection=1` 在**第一代**（首批窗口或其之前的状态读取）就已成立；`+5.5 s/+10.4 s` 历史 rootcap 观测是后续重复扫描，与 cell 早触发属于不同代。
- **未证实/边界**：
  1. cell 12-28 run **没有 ftrace**；上述对齐是「ZUXOS 同版时间轴 ↔ cell `.hkr` 自计时」的跨设备时间对齐，不是 cell 同设备逐事件序列；r28 也记过 trace 单调时钟与 `.hkr` 自计时的轴差异。
  2. 1.118.0 与 1.122.0 的 `.so` 已有 99,446 B `.text` 差异；1.118.0 时代 cell kprobe 曾见 `mounts/mountstats`→su→`/proc/self/maps`（t57 R0/r24），而 1.122.0 ZUXOS ~15.9 s 全窗 app 对 `mounts/mountstats/maps/environ/build.prop` 的读取是 **0 次**（kprobe `openat2` 面；`cat` 读 `/proc/28481/mountstats` 属非 app 采样器）。两者差异可能来自库版本变化、执行分支或探针口径；**不可直接搬用旧读取集定因**。
  3. cell 的 `.hkr` `81 ms` 与 logcat 的 `Initiate → Kill` +117 ms 不同轴（不同起点/看门狗延迟）；只取量级与首批窗口对齐，不做毫秒级归属。

---

## 3. cell vs ZUXOS 存活差异对照矩阵

（ZUXOS = 12-25 真机 a 槽 ZUXOS 1.5.10.259 + KSU-Next root，Limbus 1.122.0 存活 25 s/70 s、Kill=0；cell = Linux 槽 droidloom release 67 cell u1001，Limbus 1.122.0 被 20059 杀。**No. 1–12 为已读面；No. 13–15 为覆盖缺口/未取证面**。）

| # | 面 | ZUXOS 存活基线 | droidloom cell（12-27/12-28） | 支持/反对证据 | 可证伪性评级 | 状态 |
|---|---|---|---|---|---|---|
| 1 | 首批属性 6 键 | `fingerprint`=`Lenovo/TB322FC_PRC/TB322FC:16/BQ2A.250610.001-BP2A.250605.031.A3/ZUXOS_1.5.10.259_260611_PRC:user/release-keys`；`bootimage`=同上非空；`incremental`=`TB322FC_CN_OPEN_USER_Q00041.1_W_ZUXOS_1.5.10.259_ST_260611`；`build.product`=`qssi_64`；`flavor`=`qssi_64-user`；`product.name`=`TB322FC_PRC`；`kernel.titan`/`package.name` 空 | `fingerprint`=`Lenovo/droidloom_elden/elden:17/CP2A.260605.016/15885347:user/release-keys`；`bootimage` **空**；`incremental`=`15885347`；`build.product`=`elden`；`flavor`=`droidloom_elden-user`；`product.name`=`droidloom_elden`；`kernel.titan`/`package.name` 空 | **反对单键作案**：6 键逐键单变量全阴性（r19/r20/r22/r30；含 bootimage 存在性 r30）；**支持组合/一致性**：两组整包值不同，组合从未测（C3 cell.json 层不可达） | **中**：要再改须补丁/重建 supervisor 身份生成；单键重复无信息量 | 单键已阴性 / 组合未证实 |
| 2 | PATH 目录 `su` 检查（静态分支） | `/proc/self/environ` PATH 含 `/system/bin`、`/system/xbin` 等；`/system/bin/su` 作为 root 文件存在（shell 视角）；Limbus 存活 | supervisor 注入 `PATH=/system/bin:/system/xbin:/vendor/bin:/vendor/xbin`；探针确认 `/system/bin/su`、`/system/xbin/su` 不存在；`/vendor/bin/su`、`/vendor/xbin/su` **未探针** | **反对作为唯一判据**：ZUXOS 有 `/system/bin/su` 且存活（KSU 对 app uid 的 `access()` 返回值未取证）；**支持需补测**：cell `/vendor/*/su` 存否未测；R1 三改束含 O2 去 `/system/xbin` 仍 kill ⇒ 至少「PATH 去 xbin」不足以翻绿 | **高**：纯只读 `ls /vendor/bin/su /vendor/xbin/su` 即可；app-side access 值需 snapshot/实验 | 已实证（静态分支）/ 未证实（是否参与 20059） |
| 3 | root/hook 路径清单（55 项首批） | 43 条严格 root 路径 + libsupol/suhide 等共 55 项首批 `faccess`（+0.080271–0.080362），结果未记录返回值 | 12-27 探针只查 31 项（其中 29 项首批路径未覆盖：`libsupol.so`、xposed 4 件、`magiskhide/magiskpolicy`、`sugote*`、`.tmpsu`、`/dev/.su.d`、`/dev/.magisk.unblock`、`/data/adb/magisk_simple`、`supersu-1.apk`、`99SuperSUDaemon` 等）；已查项均 absent | 无证据表明 29 项中存在；但「已全部排除」的证据不足 | **高**：零写只读扩展探针一次可闭合 | 未证实 |
| 4 | 模拟器/VM 路径（79 项首批） | 79 项 `faccess` + `//system/priv-app`、`//sys/module` 目录 open（结果未记录）；模拟器字段 `.hkr` 空 | 12-27 探针 `EMU_PATHS` 38 项全 absent；56 个首批 `/sys|/system|/data|/storage` 路径未覆盖（如 `/sys/module/vboxsf/{srcversion,notes,coresize,sections,uevent}`、`vboxguest/{dev,power,uevent}`、`redfinger_*`、`com.bignox.appcenter` profile 等） | 未发现存在的证据；覆盖不全 | **高**：零写只读扩展探针 | 未证实 |
| 5 | `/sys/module` 可见性 | `/sys/module` 存在（宿主 1362 项；ZUXOS shell 可见模块列表） | 历史同 cell：`/sys/module` = **ENOENT**，`/sys` 仅 `block bus class dev devices fs`，`/sys/class` 1 项（r108/r116）；当前 cell 12-27/12-28 **未复测** | **支持**：AppSealing 首批确实 `openat2("//sys/module")`（+0.079839）且随后探测 `/sys/module/...`；cell 缺失是结构异常；**未证实**：当前内核 7.4.0 下是否仍 ENOENT 未测，且不知缺失是否被判定为 root | **高**：先只读 `ls -ld /sys/module; ls /sys`；若 ENOENT，再做单变量暴露 | 未证实（当前态）/ 需批准只读复核 |
| 6 | `/proc/modules` 内容 | 499 行；含 `kernelsu`、无 `vbox/goldfish/ranchu`；shell `Seccomp=0` | 52 行（宿主同名同序、地址零化）；含 `qcom_iris`、`qcom_camss`、`fuse` 等；无 ksu/vbox/goldfish/qemu（探针 grep 6 token）；`Seccomp=2` | **反对**：ZUXOS 暴露 `kernelsu` 仍存活；cell 更「干净」却杀；`/proc/modules` 9 次 open 的 9 个目标模块名运行时解密未知 | **中**：只能完整导出差集与只读比对；改模块需内核 | 未证实 |
| 7 | app `environ`（U3） | 快照 `/proc/28481/environ` 无 `DROIDLOOM_CELL`/`LD_PRELOAD`；PATH 标准 | cell app 进程 environ **从未采样**；supervisor 源码确以 `.env("DROIDLOOM_CELL","1")`、`.env("LD_PRELOAD", ANDROID_SELINUX_COMPAT_PRELOAD)` 起 `/init`（`droidloom/external/src/.../development.rs:943–950`）；12-27 探针只在 shell 看（无命中，不能代表 app） | **支持**：cell init env 注入是源码实证，且 `.so` 导入 `environ`；**反对/削弱**：1.122.0 ZUXOS 全窗 0 次 app open `/proc/self/environ`；明文仅发现 `getenv("PATH")`，未发现 `getenv("LD_PRELOAD")`；`/proc/self/environ` 字面无明文 | **中**：只读 app snapshot 可先定性（U3 首次）；去 env 单变量需 supervisor/framework 改动（可能崩 zygote） | 未证实 |
| 8 | app `maps` 内容 | 快照 maps 3457 行（正常 AOSP + 应用）；12-25b 全窗 app 0 次 open maps | 历史 1.118 cell kprobe：maps 38 次、openat 19 次；历史 maps 内容面只判「不可判定」；cell maps 含 `DroidloomFrameworkDisplayOverlay.apk`/idmap 3 行（大小写敏感漏检 pitfall #840） | 1.122.0 ZUXOS 未见 maps 读；历史 cell 有读但版本不同 | **低-中**：maps 内容难单变量（改 libbinder 等超边界；overlay 文件可只读对照） | 未证实 |
| 9 | mounts / mountstats（C4/U5） | 164 行 mounts，含 `seclabel`、`/dev/block/dm-*`；12-25b 全窗 app 0 次 open mounts/mountstats | 332 行 mounts；可见 `/dev/loop0` erofs、`/dev/sda17` ext4 rw `/data`，无 seclabel；R1 把文本 92→31 仍 kill；`mountstats` 内容从未中性化/实测（U5） | **反对文本匹配**（R1 阴性，尽管 R1 是三改束）；**未测** mountstats 内容；1.122 首批无读取证据 | **低-中**：mountstats 内核生成，不可伪造；只能减 bind 源 | 部分已阴性 / 未证实 |
| 10 | SELinux（C1） | Enforcing，selinuxfs 挂载 | Disabled；无 `/sys/fs/selinux`；宿主内核 `CONFIG_LSM` 无 selinux、无 `CONFIG_SECURITY_SELINUX` | **反对**：t57 R0 两轮 trace 对 `/sys/fs/selinux/*`、`/proc/self/attr/*` 命中 0；`.so` 明文 `SELinux/getenforce` 0 命中 | **低**：需重编含 SELinux 的宿主内核 + policy + cmdline，成本/边界高 | 已阴性（文件读面）/ 未证实（其他 syscall 面） |
| 11 | seccomp（C2） | **app 进程** `Seccomp: 2 / Seccomp_filters: 1`（snapshot/status） | cell `/init`/shell `Seccomp: 2 / 1`；app 进程未单独采 | **反对**：修正口径后两侧 app 级应为同值（cell app 继承自 Android init）；旧报告拿 ZUXOS shell=0 对比不成立 | **低**：需 cell app status 才严格；单变量要补丁 `droidloom-android-init` | 未证实（低优先） |
| 12 | 内核 uname / KERNEL_VER | `6.6.118-android15-8`（ZUXOS 1.122 存活） | `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`；`.hkr` 自报同值 | **反对单变量后缀**：r36 A/B 改 `CONFIG_LOCALVERSION=-generic` 仍 kill（A 臂 86 ms，KERNEL_VER 已读新值）；**未测**平台串/数值段（但需整核改动） | **低**：改整核版本号成本高、判决价值低 | 部分已阴性 / 未证实 |
| 13 | 包名 / `//system/priv-app` 目录 | 无 droidloom 包；`/system/priv-app` 目录存在 | 5 个 `org.droidloom.*`/`com.android.droidloom.*` 包；`//system/priv-app` 被首批 `openat2`；实际已装包 135（无 GMS/Vending） | **反对**：AppSealing 包名/工具命中通常是 `Abusing tool`/`Clone-app` 等不同 ErrCode；`.hkr` 明确是 `Root_Detection=1/20059`；**未证实** 是否存在 droidloom 关键字匹配 root 位 | **高**：阳性对照可在 ZUXOS 单包注入（需批准 + 切槽） | 未证实 |
| 14 | `/proc/<tid>/status` 线程扫描（21 次） | 28532 扫描 ZUXOS 自有进程线程；`TracerPid=0` | cell TracerPid=0（shell 探针）；app 进程 status 未采样 | 无差异证据 | **中**：只读 snapshot 可对照 | 未证实 |
| 15 | `libbinder.so` 品牌串 / cell 运行形态 | 原厂 `libbinder` 无 droidloom 串 | cell libbinder 含 `DROIDLOOM_CELL`/`u:r:droidloom_unconfined:s0`（r23 等长替换致 cell 不 ready，已回滚） | 无法用等长替换单测；静态 `.so` 未发现明文读 libbinder 内容 | **低**：须重建镜像（超边界/需裁定） | 未证实 |

---

## 4. 下一轮可上机单变量实验清单（优先级排序）

> 统一纪律：每项都需设备批准/`device-lock`；单变量一次只动一项；改前备份 + sha256 登记，改后读回，回滚逐字节核对；cell 重启就绪判据 = 新 cell init pid + `adb sys.boot_completed=1` + `droidloomctl status` ready；`.sealing_reports` 永远只读不写删；三判据 = `.hkr Root_Detection=0` ∧ logcat `Kill Process=0` ∧ 进程存活 >60 s；**阴性对照** = 回滚/基线复跑仍 `Root_Detection=1/20059`（判据未被吞）。当前 cell 已安装 Limbus 1.122.0（`integrity/reports/limbus-droidloom-run-1.122.0-20261228.md` §0.1）；每轮前先取当日基线 launch。**以下全部未上机/未部署/需批准。**

| 优先 | 编号/实验 | 改什么（是否重建） | 前置 | 判据/读数 | 阴性对照 | 回滚 | 风险 | 物理/批准门槛 |
|---|---|---|---|---|---|---|---|---|
| **P0** | **E0a 只读探针补洞（零写）** | 不改设备：扩展只读探针覆盖 §3 的 97 条未覆盖路径（含 29 root 路径、`/vendor/bin/su`、`/vendor/xbin/su`、`/sys/module` 根及子路径、`/sys` 目录树、`/system/lib*/libsupol.so`、`/system/etc/init.d/99SuperSUDaemon`、`/data/adb/magisk_simple`、`/dev/.su.d`）；只读 `ls /sys/module` 与 `ls /sys`；读 cell app 不存在时先只查 shell 面 | 设备在线 Linux `_b`；`device-ctl who` 在线；cell ready；`device-lock`；脚本落平板 `/tmp` 跑完删 | 输出每路径 `present/absent`、`/sys/module` 是否存在/项数、`/vendor/*/su` 是否存在；若任一 root/emu 路径 present 或 `/sys/module` ENOENT 仍在 → 得到高价值单变量候选 | 不需要（零写）；可对已知 absent 的 `/system/bin/su` 反查探针有牙 | 无（只读；/tmp 清理） | 低 | 需用户批准一次只读设备会话（ssh/adb/平板 `/tmp` 临时件） |
| **P0** | **E0b cell app 进程快照（只读，1 次 launch）** | 不改配置：launch Limbus 1.122.0 后在 +0.2…+2.0 s 读取 `/proc/<pid>/{environ,mounts,mountstats,maps,status}`、`/proc/modules` 与 `/sys/module` 目录视图（只读 copy 到平板 `/tmp` 再取回）；`.sealing_reports` 只读 | E0a 后；Limbus 1.122.0 已装；`device-lock`；**不 ptrace/Frida/LD_PRELOAD** | 锁定 U3（app environ 是否含 `DROIDLOOM_CELL=1`/`LD_PRELOAD`）、U5（mountstats 内容）、maps 内容、app `Seccomp` 值、`/sys/module` 在 app 视图是否 ENOENT；同时记录一次基线三判据 | 下一次基线 launch 复跑仍 20059 | 无写（仅 app 自建 `.sealing_reports` 只读；不写不删） | 低-中（launch 本身即基线行为，无系统改动） | 需用户批准 launch + 设备只读窗（仍属上机） |
| **P1** | **E1 `/sys/module` 可见性单变量**（仅当 E0a 确认当前 cell `/sys/module` ENOENT） | 单变量改动：cell 命名空间内暴露 `/sys/module`（改 `droidloom-supervisor` 的 `/sys` 挂载编排或加一条只读 bind `/sys/module`；需 release 67 源码/在役件可复现修复 + 重编 `droidloom-supervisor`，**非内核**） | E0a 确认 ENOENT；无 E0b 污染；supervisor 在役 sha 备份；源码树可复现（release 67）；用户批准换件/重启 cell | 读回：`ls /sys/module` 出现（项数与宿主一致）；三判据（`.hkr Root_Detection=0`、Kill=0、存活>60 s） | 回滚 supervisor 旧件 + cell 重启后复跑仍 20059；且只改无关 mount 的阴性对照仍 kill | `install` 旧 `/usr/bin/droidloom-supervisor`（备份 sha）→ `systemctl --user restart` → cell ready + 属性/挂载回读 | 中（cell 入口二进制；改错挂载可能 cell 不 ready；必须先在 QEMU/只读 dry-run 或保留旧件） | 需用户批准：替换 supervisor 二进制 + 重启 cell（无 fastboot/EDM；非物理槽操作） |
| **P1** | **E2 app environ 干净化单变量**（仅当 E0b 显示 app environ 含 `DROIDLOOM_CELL` 或 `LD_PRELOAD`） | 单变量：仅对 app/zygote 摘除 `LD_PRELOAD` 或 `DROIDLOOM_CELL`（`development.rs` 一行 → 重编 `droidloom-supervisor`；若 `LD_PRELOAD` 必须全局给框架，则需 framework/zygote `unsetenv`，属重建 image ⇒ 另需用户裁定，不做在首选内） | E0b 证实 app environ 命中；supervisor 可复现；备份 sha；cell 重启批准 | 读回 app environ 对应变量消失；三判据 | 回滚旧件后基线仍 20059；阴性对照可只改一个无害 env | 同上（supervisor 旧件 + 重启 + 读回 environ/判据） | 中-高（`DROIDLOOM_CELL` 被 12+ 处 AOSP/droidloom 补丁消费，删/改可致 cell 不 ready；`LD_PRELOAD` 影响 SELinux interposer） | 需用户批准：改 supervisor 二进制 + cell 重启；若需改 framework/image ⇒ **另行批准（超本轮边界）** |
| **P2** | **E3 属性组一致性单变量（identity bundle）** | 单变量（整组视为一个变量，因 6 键单键已全阴性）：补丁 release 67 supervisor 的 `app_properties`/identity 生成，把 6 键一次性改成同一零售机一致身份（含 `ro.bootimage.build.fingerprint` 非空、with `ro.build.product`/favor/name/device 一致）；需重编 supervisor | 以上 P0/P1 阴性；supervisor 可复现；**前置门** `cmd package resolve-activity --brief com.ProjectMoon.LimbusCompany` 可解析（六键同改历史上打断 PM） | 读回 6 键按预期变化；三判据；PM 解析仍正常 | 回滚后基线 20059；或只改无关键（如 `ro.debuggable` 类）应仍 kill | supervisor 旧件 sha + 重启 + getprop 全表回基线 | **高**：历史 6 键同改曾导致 PM 层 launcher 不可解析；改动影响所有 cell 应用 | 需用户批准：改 supervisor/属性生成 + cell 重启 + 接受 PM 功能风险 |
| **P2** | **E4 PATH 单键复核（可选）** | 若 E0a 发现 `/vendor/bin/su` 或 `/vendor/xbin/su` 存在（或恢复 `/system/xbin` PATH），单变量把 PATH 改为不含该目录（supervisor 一行） | E0a 发现命中；否则不做（ZUXOS 有 `/system/bin/su` 仍存活 + R1 三改束含 O2 阴性 ⇒ 期望低） | PATH 读回变化；三判据 | 回滚旧件 + 基线仍 20059 | 同上 | 低-中 | 需用户批准：改 supervisor + cell 重启 |
| **P3** | **E5 内核 SELinux/LSM 启用** | 内核重配 `CONFIG_SECURITY_SELINUX=y` + `CONFIG_LSM` 加 selinux + 策略，重建 boot/镜像 | 前项全阴性；用户重新裁定；内核重建许可证；QEMU 先验；备份 boot | `getenforce=Enforcing` + `/sys/fs/selinux` 在；三判据 | 回滚旧 boot + `boot_id` 核对；阴性对照旧内核仍 20059 | 旧 boot 镜像 + 模块树回滚 | 高（全局内核/启动风险；t57 R0 文件读面已阴性，期望低） | **需用户批准内核重建 + boot 刷写/物理槽操作** |
| **P3** | **E6 包名阳性对照（ZUXOS，不用于 cell）** | 在 ZUXOS 装一个占位包（`org.droidloom.test` 或 `bin.mt.plus`）观察是否翻 1 | 需切到 Android a 槽/或另机；用户批准；卸载干净 | 若翻 1 则记录对应 ErrCode（预期非 20059）；若不翻 1 则包名面排除 | 卸载后仍存活 | `adb uninstall` | 中（改槽/包管理） | **需用户批准切槽/上机 + 装包** |

**建议执行顺序**：`E0a → E0b →（据 E0a/E0b 分支）E1（/sys/module 若 ENOENT）→ E2（若 app environ 脏）→ E3（属性组）→ 其他不投`。每一步先取当日基线三判据；若 E0a/E0b 证实某个零写即可闭合的面（如 29 条 root 路径全 absent、environ 干净、`/sys/module` 存在），则把对应候选降级并**不投**其改写实验。

---

## 5. 已实证 / 推断 / 未证实 / 未上机 / 需批准 分档

| 分档 | 内容 |
|---|---|
| **已实证** | 1.122.0 APK 哈希与 manifest 一致；`.so` sha `ddc0a18a…`、与 1.118 基线不同（`.text` 99,446 B diff）；`20059` 常量唯一在 `0x977fc`；明文锚点/文案/导入符号/加密资产读数；`getenv("PATH")→access("%s/su")` 静态分支；ZUXOS 12-25b 首批时序 +0.0794–+0.0810 s（161 路径、9 次 `/proc/modules`、21 次 `status`）；cell `.hkr` `Root_Detection=1/ErrCode=20059/hackTime=81` 与历史单键阴性结论（引用）；12-27 探针只覆盖 31 root 路径/38 emu 路径，97 条首批路径未覆盖；ZUXOS app snapshot `Seccomp=2/1` |
| **推断** | cell 的 20059 判定发生在第一代（~0.08 s 级），不是 `+5.5/+10.4 s` 晚窗重扫；首批读集里「属性组 / root+emu 路径未覆盖项 / `/sys/module` 缺失 / `/proc/modules` 9 次检查」是最可能的方向；PATH-su 分支可能是辅助/计数而非充分判据（因 ZUXOS 有 `/system/bin/su` 仍存活，且 R1 含 PATH 改动仍 kill） |
| **未证实** | 20059 的实际触发判据；29 条未探针 root 路径/56 条 emu 路径在 cell 是否存在；当前 cell（7.4.0-rc6 内核）`/sys/module` 是否仍 ENOENT；ZUXOS KSU 下 app 对 `/system/bin/su` 的 `access()` 返回值；cell app 进程 environ 是否含 `DROIDLOOM_CELL`/`LD_PRELOAD`（U3）；mountstats 内容（U5）；maps 内容语义；`/proc/modules` 9 次检查的 9 个目标名；属性组是否做组合/一致性判定；1.118 与 1.122 读取集差异的归因 |
| **未上机** | 本任务全部（零设备动作）；E0a/E0b/E1–E6 均未上机、未执行 |
| **未部署** | 本任务未改任何设备/内核/镜像/supervisor/cell.json/.sealing_reports；所有改动仅为 host 报告/脚本/证据（未 commit） |
| **需批准** | 任何设备访问窗（E0a 只读、E0b launch）；替换 `/usr/bin/droidloom-supervisor` + cell 重启（E1/E2/E3/E4）；内核重编与 boot 刷写/切槽（E5）；ZUXOS 切槽/装包（E6）；若 E2 需要改 android framework/image，另需用户重新裁定；任何外发（本任务零外发） |

---

## 6. 复现与证据索引

```sh
cd /home/xuqianhui/y700-elden
python3 integrity/scripts/appsealing-static-evidence.py
# → 重新生成 integrity/evidence/appsealing-static-20261228/{summary.json,early-batch.tsv,unprobed-early-paths.tsv}
# 只读依赖：
#   device/out/limbus-from-vivo-20261225/apk/{base.apk,split_config.arm64_v8a.apk}
#   device/out/limbus-howto-20261205/split.arm64_v8a.apk（仅作跨版本对比；缺失时脚本不失败，记 baseline.present=false）
#   device/out/limbus-rootcap-20261225b/r3r4/11-trace-rcap-norm.txt
#   integrity/evidence/zuxos-risk-20261225/probe-20261225b/summary.json
#   integrity/patches/limbus-risk-droidloom-20261225/device-droidloom-surface-probe.sh
```

引用的既有证据（只读，不改）：
- `integrity/evidence/droidloom-limbus-run-20261228/com_ProjectMoon_LimbusCompany/2026-12-28AM031127.hkr`（cell `.hkr`）
- `integrity/evidence/droidloom-limbus-run-20261228/tablet-tmp/logcat-dump.txt`（cell logcat 行 37/40/45 等）
- `integrity/evidence/zuxos-risk-20261225/collect/props.txt`、`modules.txt`、`proc-status.txt`、`checks.tsv`
- `device/out/limbus-rootcap-20261225b/r3r4/{11-trace-rcap-norm.txt,summary.json,r4b-out/snapshot/status}`（ZUXOS 12-25b 原始 trace 与 app 快照）
- `integrity/evidence/droidloom-surface-20261227/surface.tsv`、`extra-checks.txt`
- `integrity/evidence/droidloom-c14-20261228/survey-20261228.txt`
- `gaming/limbus/reports/limbus-evidence-r108-20261215.md`、`limbus-u124-r116-20261216.md`（cell `/sys/module` ENOENT 与 `/proc/modules` 52 行）
- 历史单键报告（只读引用，不重推）：`gaming/external/projects/armlinux-gaming/reports/limbus-appsealing-howto-20261205.md`、`limbus-singlekey-r28-20261206.md`、`limbus-singlekey-bootimage-r30-20261206.md`、`limbus-r36-localversion-ab-20261206.md`、`limbus-keys3-20261205.md`、`limbus-appsealing-static-r49-20261208.md`、`limbus-appsealing-root-bypass-20261202.md`
- 历史 cell 负证：`device/archive/20261219-reports-old/t57-r0-selinux-refuted-20261130.md`、`t57-r1-mounts-20261130.md`

> 附注（给接手人）：脚本默认基线路径是 `device/out/limbus-howto-20261205/split.arm64_v8a.apk`，若该旧件不在盘上，脚本会记录 `baseline.present=false` 而不失败；本次运行基线在位且交叉核对通过。
