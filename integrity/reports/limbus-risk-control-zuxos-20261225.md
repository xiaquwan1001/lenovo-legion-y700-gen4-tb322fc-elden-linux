# Limbus 反作弊探测面整理 + ZUXOS 风控实证 + droidloom 落地清单（2026-12-25）

> 本轮范围：`gaming/` + `Android/` 相关只读分析（2026-12-25 拆分后相关件归 `integrity/`）；设备动作仅在 `device/scripts/device-lock.sh` 持锁窗内执行
> （ZUXOS a 槽：装/跑 SPIC、只读采集、一次 25 s Limbus 基线；未改系统分区/GPT/super/SElinux；未 ptrace/Frida；
> 未写/删 `.sealing_reports`；未碰 vivo/P40；未 commit 设备或 peer 文件）。
> 证据根：`integrity/evidence/zuxos-risk-20261225/`；脚本：`integrity/scripts/limbus-probe-analyze.py`、
> `integrity/scripts/zuxos-risk-probe.sh`、`integrity/patches/limbus-risk-droidloom-20261225/`。

## 0. 结论（数字先行）

1. **12-25b 1.122.0 ftrace 复析补回了上一轮漏掉的早期探测**：用「app 进程自枚举 /proc/<tid> 家族推断」后，
   app 家族从 65,113 行补到 **78,905 行（87 个 tid）**；in-window 247 / dump-window 1,279 / out 77,379。
   - **+0.080 s（in-window）Thread-3 一轮**：**43 条 root 路径 `faccess`**（magisk/su/xposed/suhide/Superuser）
     **+ 76 条模拟器/VM 唯一路径**（BlueStacks/LDPlayer/MuMu/Nox/Redfinger/RemixOS/TianTian/VBox/Andy/
     `libhoudini.so`/`/dev/qemu_pipe`/`/fstab.andy` 等）**+ 9 次 `openat2("/proc/modules")`**、7 次 `/sys/module`
     **+ 11 次属性读取**（`ro.build.fingerprint`、`ro.build.type/product/incremental`、`ro.kernel.titan`、
     `ro.bootimage.build.fingerprint` 等）。
   - **+5.572 s 与 +10.381 s（out-of-window）Thread-4 两轮**：每轮 43 条 root 路径 `faccess`；两轮共 86 次，
     并读 `supolicy.loaded`、`init.svc.daemonsu`、`sukernel.daemonsu.launch`、`init.svc.su_daemon`（各 2 次）。
   - `/system/etc/hosts` 26 次 openat（首 +5.418 s）；`/proc/self/status` 1 次（+10.191 s）。
   - 对照 12-25a（1.118.0 trace）：同样抓到 +5.508/+10.252 s 两轮 root 扫描与 hosts/maps，但**未出现**这轮
     早期 76 条模拟器/VM 扫描；差异是版本还是探针窗口 `[未证实]`。
2. **ZUXOS 风控面只读采集（29 项）**：`RISK` 11 项 = `verifiedbootstate=orange`、`flash.locked=0`、
   `vbmeta.device_state=unlocked`、`veritymode=disabled`、ADB 开、开发选项开、`/system/bin/su` 在、
   `/proc/modules` 有 `kernelsu`、`/data/adb/{ksud,ksu}` 在、KSU-Next Manager 包在、KSU 包命中可疑清单；
   `OK` 项 = `Enforcing`、`ro.build.tags=release-keys`、`ro.build.type=user`、`ro.debuggable=0`、无 SUSFS。
3. **Google 反作弊（Play Integrity）已在 ZUXOS 上拿到真实 verdict**：
   - 初始 `com.android.vending` 是 25,247 B 的 `GooglePlayServicesUpdaterStub.apk`，SPIC 请求返回 `-9 CANNOT_BIND_TO_SERVICE`（BLOCKED）；
   - 按用户批准安装真 Play Store（官方 Google 签名 APK v55.1.15，sha256 `1fd26d3f…ef60`，signer SHA-1 `38918a45…5788`；`adb install -r` 作为 UPDATED_SYSTEM_APP 落到 `/data/app/.../base.apk`，118,334,430 B），
     SPIC v1.4.0 请求成功绑定 `com.android.vending/com.google.android.finsky.integrityservice.IntegrityService`；
   - **原始回包**：`deviceIntegrity.deviceRecognitionVerdict = []`（UI=`NO_INTEGRITY`，**BASIC/DEVICE/STRONG 三档均不满足**）；
     `appIntegrity.appRecognitionVerdict=UNEVALUATED`、`accountDetails.appLicensingVerdict=UNEVALUATED`
     （`integrity/evidence/play-integrity-20261225/pi-after-store2/spic-raw.json`；SPIC 首启还弹了一次「Google Play 商店尝试读取应用列表」，已点允许）；
   - 游戏 APK 的 Firebase App Check 依赖确有 Play Integrity：`shared_prefs` 记录
     `fire-app-check-play-integrity/18.0.0`；但 **Limbus 1.122.0 在 `deviceRecognitionVerdict=[]` 下仍存活 25 s / `Kill Process=0`**（`integrity/evidence/play-integrity-20261225/limbus-baseline-after-store/`）⇒ 该依赖当前不是标题/登录/存活硬门。
4. **本轮 25 s 基线复测**：Limbus 1.122.0 启动后存活（`alive=yes`，2 个进程/线程行），`Kill Process=0`，
   `.sealing_reports` 目录下仍 0 文件（无 `.hkr/.ro/.str`；与 12-25 第二轮一致）。
5. **给 droidloom 的硬结论**：ZUXOS 上 **`/system/bin/su`、`kernelsu` 模块、`ksud`、ADB/开发选项、orange/verity disabled
   全部可见**仍不杀；而 droidloom cell **无 su** 却历史 `Root_Detection=1/20059` 杀。
   ⇒ **不能把「去掉 su/某条 root 路径」当唯一修补点**；下一步必须用新探针把 droidloom 的实际面与 ZUXOS 逐项对照，
   重点新增面 = 早期模拟器/VM 路径扫描、`/proc/modules`+`/sys/module`、`/system/etc/hosts`、属性、`/proc/self/maps`/status。

## 1. 探测内容整理（AppSealing 2.35.1.0，Limbus 1.122.0）

| 探测面 | 本轮读到什么 | 时间线 | 复现/证据 |
|---|---|---|---|
| **legacy root 路径** | 43 条：`/data/adb/.boot_count`、`/system/addon.d/99-magisk.sh`、`/magisk/xposed/...`、`/cache/magisk.log`、`/cache/.disable_magisk`、`/data/adb/magisk*`、`/sbin/magisk*`、`/sbin/su`、`/system/bin/su`、`/system/xbin/su`、`/system/xbin/sugote*`、`/su`、`/subin/*`、`/data/local/{su,bin/su,xbin/su}`、`/data/su`、`/cache/su`、`/dev/su`、`/data/.supersu`、`Superuser.apk`、`suhide` 等 | **+0.080 s（Thread-3，1 轮）**；**+5.572/+10.381 s（Thread-4，2 轮）** | `probe-20261225b/risk-hits.tsv`、`paths.tsv`；`probe-20261225a/` 对照 |
| **模拟器/VM 路径** | 76 条唯一：BlueStacks（`bstsyncfs`/`BstSharedFolder`/`bst_*`/`libGLES_bst.so`/`/.bluestacks.prop`）、LDPlayer（`ldmnq`/`LDAppStore`/`libldutils.so`）、MuMu（`mumu`/`memu`）、Nox（`nox-*`）、Redfinger（`redfinger_*`）、RemixOS（`init.remixos.rc`）、TianTian VM、VBox（`vboxsf`/`vboxguest`/`vboxuser`）、Andy（`fstab.andy`/`ueventd.andy.rc`/`libEGL_andy.so`）、`libhoudini.so`、`/dev/qemu_pipe` | **+0.080 s（Thread-3）** | `probe-20261225b/risk-hits.tsv`/`paths.tsv`（`category=other` 中 `houdini/vbox/redfinger` 等）；12-25a 未抓到（版本/窗口待证） |
| **属性面** | 早期：`ro.build.fingerprint`、`ro.bootimage.build.fingerprint`、`ro.build.version.incremental`、`ro.build.type`、`ro.build.product`、`ro.kernel.titan`、`ro.package.name`；晚窗：`persist.sys.lenovo.is_test_mode`（19×）、`supolicy.loaded`、`init.svc.daemonsu`、`sukernel.daemonsu.launch`、`init.svc.su_daemon`；未见 `ro.boot.veritymode`/`ro.debuggable`/`ro.boot.verifiedbootstate` | +0.079–0.080 s / +5.5–10.4 s | `props.tsv`、`risk-hits.tsv` |
| **内核/模块面** | `openat2("/proc/modules")` **9 次** + `//sys/module`、`/sys/module/vboxsf/*`、`/sys/module/redfinger_audio` 等 | +0.080 s | `probe-20261225b/paths.tsv` |
| **proc/hosts/status** | `/system/etc/hosts` 26 次（+5.418 s 起）；`/proc/self/status` 1 次（+10.191 s）；`/proc/<pid>/task/<tid>/status` 全线程批量（每 tid 多次）；`/proc/self/maps` 在 12-25a 0.72 s 抓到 4 次 | dump/out 窗 | `paths.tsv`、`risk-hits.tsv` |
| **App Check / Firebase 线程** | `Firebase_Backgr` 线程在 12-25a（1.118）`+0.379 s` `faccess(/system/xbin/su,/system/app/Superuser.apk)` 各 4 次；12-25b 同线程读 `firebase` prefs 与 `PersistedInstallation` | 早窗 | `probe-20261225a/risk-hits.tsv`；`firebase-prefs.txt` |
| **内存 strings（既有）** | `libcovault-appsec.so` rw 区：`/proc/self/maps`、`/system/build.prop`、`.sealing_reports`、`Root_Detection`、`hackingDetectedTimeFromLaunch`、`ptrace`、`frida`、`Insufficient memory, Kill Process`；`base.apk`：`/system/xbin/su` | 12-25b R4 定向 dump | `gaming/limbus/reports/limbus-rootcap-complete-20261225.md` |
| **报告面** | 当前 1.122.0+完整资源：启动前后 `.sealing_reports` 均空；12-25 第一轮 1.118.0 无水无资源时有 `.str`+`.ro`（ErrCode **70036** `PackageManager2 size: 1 (RO)`，`Root_Detection` 空），无 `.hkr`；本轮 25 s 基线仍无任何文件 | — | `integrity/evidence/zuxos-risk-20261225/limbus-baseline/` |

**分析口径修正**：上一轮 `host-parse-trace.py` 只按 comm 匹配 app，漏掉切名为 `Thread-3/Thread-4` 的 AppSealing
线程；本轮 `limbus-probe-analyze.py` 增加了 `/proc/<tid>` 家族推断并写入 `summary.json:app_pids_inferred`，
重跑 12-25b 才看到 +0.080 s 的早期整轮 root+模拟器扫描。

## 2. 本轮新增脚本

| 脚本 | 用途 | 自测/验证 |
|---|---|---|
| `integrity/scripts/limbus-probe-analyze.py` | ftrace `rcap_*` → 去噪路径/属性/风险命中 TSV+summary；自动推断 app 家族 tid；支持 `--self-test` | `--self-test` PASS；对 12-25b/12-25a 各跑一次，输出 `integrity/evidence/zuxos-risk-20261225/probe-20261225{b,a}/` |
| `integrity/scripts/zuxos-risk-probe.sh` | `collect`（只读 29 项风控面）、`pi [--install]`（SPIC 请求+UI dump 解析）、`limbus-baseline [秒]`（启动观察） | `bash -n` OK；本机 ZUXOS 实跑 collect/pi/limbus-baseline，证据 `integrity/evidence/zuxos-risk-20261225/{collect,pi?,limbus-baseline}` |
| `integrity/patches/limbus-risk-droidloom-20261225/device-droidloom-surface-probe.sh` | droidloom cell 只读对照探针：覆盖本轮所有新增/既有探测面；TSV 输出 | `sh -n` OK；在 ZUXOS shell 只读试跑输出 40+ 行（root_paths/emulator_paths/props/proc/packages） |

使用入口（设备动作仍须 `device-lock`）：

```sh
SERIAL=HA2EXB0E integrity/scripts/zuxos-risk-probe.sh collect OUTDIR
SERIAL=HA2EXB0E integrity/scripts/zuxos-risk-probe.sh pi --install OUTDIR
SERIAL=HA2EXB0E integrity/scripts/zuxos-risk-probe.sh limbus-baseline 25 OUTDIR
python3 integrity/scripts/limbus-probe-analyze.py TRACE --out-dir OUTDIR
```

## 3. ZUXOS 风控实证（2026-12-25 设备现态）

设备：`HA2EXB0E` / TB322FC / a 槽 ZUXOS 1.5.10.259 / Android 16 / KSU-Next root uid=0（`u:r:ksu:s0`）/
`Enforcing` / `veritymode=disabled` / `verifiedbootstate=orange` / `ro.debuggable=0` / `ro.adb.secure=1`；
无 SUSFS、`/data/adb/modules` 空、无 Shamiko/PIF/Zygisk。

### 3.1 风控检测项（`collect/checks.tsv`）

| 项 | 读数 | 判 |
|---|---|---|
| boot | orange / flash.locked=0 / vbmeta.device_state=unlocked / veritymode=disabled | RISK（但 AppSealing 不杀） |
| build | fingerprint 原厂 ZUXOS；tags=release-keys；type=user；debuggable=0 | OK |
| SELinux | Enforcing | OK |
| ADB/开发选项 | `adb_enabled=1`、`development_settings_enabled=1` | RISK（但 AppSealing 不杀；历史也证伪 USB 调试非触发项） |
| root 可见性 | `/system/bin/su` 在、`/data/adb/ksud`、`/data/adb/ksu`、`/proc/modules` 有 `kernelsu`、`/proc/kallsyms` 有 `[kernelsu]`、Manager `com.rifsxd.ksunext` 在 | RISK（**但 25 s 基线存活、Kill=0**） |
| 进程自检 | `TracerPid=0`、`Seccomp=0` | INFO |
| Google | GMS `25.24.31` 在；原 `com.android.vending` = `GooglePlayServicesUpdaterStub.apk`（25,247 B）→ 本轮已装真 Play Store 55.1.15（`/data/app/.../base.apk`，118,334,430 B，Google 签名）；SPIC 已装 | Play Integrity verdict = `[]`（NO_INTEGRITY） |
| Limbus | 1.122.0（code 514）；共享 prefs 含 `fire-app-check-play-integrity/18.0.0`；`.sealing_reports` 空 | 存活/Kill=0 |

### 3.2 Play Integrity 实测（Google 反作弊检查项）

**前三步（装真 Play Store 前）**：`collect/spic-result.txt` 为 `-9 CANNOT_BIND_TO_SERVICE`；`collect/play-store.txt` 实证
`com.android.vending` = `/product/priv-app/GooglePlayServicesUpdaterStub/GooglePlayServicesUpdaterStub.apk`（25,247 B），
无 `com.google.android.finsky.integrityservice.IntegrityService` ⇒ 此前只是 BLOCKED。

**装真 Play Store 后（本轮新增，用户批准）**：
- 取件与校验：Play Store 55.1.15-24 APK，118,334,430 B，sha256 `1fd26d3f0130014f607b27818376b1c0de0d4177b61c8048ffce08d6d9bcef60`；
  `apksigner` v2/v3 通过，Signer DN `CN=Android, O=Google Inc.`，cert SHA-256 `f0fd6c5b…db83` / SHA-1 `38918a45…5788`；
  package=`com.android.vending` versionCode=85511500。证据 `play-integrity-20261225/playstore.apk.sha256`、`install-attempt2.txt`。
- 安装方式：直接 `adb install -r`（未卸载 stub）成功，成为 `UPDATED_SYSTEM_APP`，真身在 `/data/app/.../com.android.vending.../base.apk`
  （118 MB），保留 privileged 标记与权限；首启弹一次「Google Play 商店尝试读取应用列表」→ 点允许。
- 请求结果：SPIC 成功 `onServiceConnected(com.android.vending/com.google.android.finsky.integrityservice.IntegrityService)` →
  `onRequestIntegrityToken`；UI 显示 Device Integrity=`NO_INTEGRITY`、App=`UNEVALUATED`、Account=`UNEVALUATED`；
  Raw JSON（`pi-after-store2/spic-raw.json`）：
  `deviceIntegrity.deviceRecognitionVerdict = []`、`appIntegrity.appRecognitionVerdict = "UNEVALUATED"`、
  `accountDetails.appLicensingVerdict = "UNEVALUATED"`。
- 判读：**三档 BASIC/DEVICE/STRONG 全不满足**（不是 BLOCKED）；影响面候选 = `boot.verifiedbootstate=orange` /
  `flash.locked=0` / `veritymode=disabled` / `vbmeta_a` 自签 / KSU root；未做单变量，不能归因到某一项。
- 对 Limbus 的意义：在真 Play Store 已装且在位、PI verdict=[] 的情况下，Limbus 1.122.0 25 s 基线仍 `alive=yes`/`Kill Process=0`/
  `.sealing_reports` 空（`limbus-baseline-after-store/`）；它仍绑 GMS（logcat 见 `PersistentApiService`/Measurement 绑定），
  但 **PI 失败不构成标题/存活硬阻断**。droidloom 不必先追 PI/GMS，先解决 AppSealing 的 `Root_Detection=1/20059`。

## 4. 用于 Linux 分区 droidloom 跑 Limbus 的落地清单

1. **先只读对照**：Linux/droidloom 上线后用 `integrity/patches/limbus-risk-droidloom-20261225/device-droidloom-surface-probe.sh`
   采集 droidloom cell 实际面，与 `integrity/evidence/zuxos-risk-20261225/collect/checks.tsv` 并列。不要先改。
2. **新增必查面（本轮 ftrace 才看到的）**：
   - 早期模拟器/VM 路径扫描（76 条）：确认 droidloom cell 里这些路径都不存在（`emulator_paths=OK`）；
   - `/proc/modules` 与 `/sys/module`：ZUXOS 上即使暴露 `kernelsu` 也不杀，但 droidloom 共享宿主内核，需记录是否有
     `goldfish/ranchu/vbox/kvm/droidloom` 等品牌串（`proc_modules`/`proc_kallsyms`）；
   - `/system/etc/hosts`、`/proc/self/maps`、`/proc/self/status`、属性 `ro.build.product/type/fingerprint`、
     `ro.bootimage.build.fingerprint`、`ro.kernel.titan`、`ro.package.name`；
   - `/system/xbin/su`（已由 no-su 覆盖）与 `/system/app/Superuser.apk` 等 Firebase 线程会碰的路径。
3. **不要把 root 路径当唯一原因**：ZUXOS 上 43 条 legacy root 路径里 `/system/bin/su` 真在、3 轮扫描照跑，仍不杀；
   droidloom 无 su 却 20059 杀。下一轮 droidloom 修补应以「ZUXOS vs cell 逐项差异」做单变量（props/mounts/mountstats/
    `/proc/modules`/模拟器路径/包名），每次改一项并回基线复跑（三判据：`Root_Detection=0` ∧ `Kill Process=0` ∧ 存活>60 s）。
4. **证据纪律**：`.sealing_reports` 永不写/删（只读）；不 ptrace/Frida/LD_PRELOAD 改判定；droidloom 无 su 不可作 root
   捕获环境（沿用既有结论）；切 Linux 槽/刷写仍走既有用户批准门，不在本报告动作内。
5. **待办（下一轮 Linux 分区会话）**：`device-droidloom-surface-probe.sh` 实跑 → 产出 droidloom `surface.tsv` →
   与 ZUXOS baseline 对表 → 只在有差异项上做单变量。Play Integrity 真 verdict 已在 ZUXOS 取得（`[]`）；
   仓内仍无 Play Store APK 本体（本轮 APK 在 `/tmp` 已清理，设备已装真 55.1.15），若要复跑需重新取件并核 sha。

## 5. 未解 / 未证实 / 未上机

- 76 条模拟器/VM 扫描在 12-25a（1.118.0）未抓到：用户口径 = 可能是当时脚本能力不足，**若后续测试能抓到则不追究**（本轮不追）。
- `ErrCode=70036 PackageManager2 size: 1 (RO)` 与「不杀、无 `.hkr`」的成因：**未证实**（无单变量；与 ZUXOS 可见
  `/system/bin/su`/KSU 模块/ADB 并存）。
- ZUXOS PI 三档 verdict 已实测（均为空数组）；但导致 `deviceRecognitionVerdict=[]` 的具体变量（orange/unlocked/verity disabled/自签 vbmeta/KSU 中的哪一项）**未做单变量归因**。
- droidloom cell 的 `Root_Detection=1/20059` 与 ZUXOS 生存差异的根因：**未证实**；本报告只贡献新增探测面与对照脚本。
- Linux 分区本轮**未启动/未上机**（设备在 Android a 槽；切槽需用户批准门）。
