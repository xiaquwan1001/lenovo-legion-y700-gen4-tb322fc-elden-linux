# Limbus × droidloom 反作弊路线裁决（第六十九轮 lane d，2026-12-09）

> **性质：纯主机侧只读**。未 ssh、未 `device-ctl`、未 launch、未装 APK、未重编 image、未改 `patches/`、未改 `TASKS/`。
> 本轮唯一写入 = 本文件 + `reports/limbus-g2-integrity-r69-20261209.md` + `out/limbus-r69/**`。
> 证据分级：**[实测]**（本轮在本机跑出的原始输出，命令见 §6）/ **[静态]**（读仓内既有报告或用例原文）/
> **[推断]**（由以上外推，未取证）/ **[估算]**（成本量级，basis 写明，**不是读数**）。
> 口径沿用 r49：「静态命中 ≠ 判据」；「未取证」就写未取证。

---

## 0. 结论（一页）

**一句话**：droidloom 上 limbus 的「过关」路线，**免重编 = 0（r49 已定）**；本轮把「还剩哪几条」压成 4 条，并新增一条**指向另一道门**的实测证据（APK 内含 Firebase Auth 的 Play Integrity 调用点）⇒
**推荐 = 放弃在 droidloom 上过关**（limbus 走已在跑的 Steam/Proton 版，或退回 stock Android）；**明确不做 = 重建 image 的 identity/props 面**。

| # | 剩余路线 | 判词 | 一句话理由 |
|---|---|---|---|
| R-a | 重建 image 的 identity/props 面 | **不做** | 可读属性键已**逐键阴性**（r30 结案）+ supervisor 已投影 release 风格；剩下的 image 级通道（签名/SELinux/keystore）要么结构不可达、要么不在 app 读取集内 |
| R-b | cell mount 面（92 条 bind 摘除） | **不做（保留复启条件）** | R1 已把 92→31 仍 +87 ms 杀；残 31 条无「判据就在其中」的证据，边际收益最低 |
| R-c | 完整性/GMS 面（PI/SafetyNet/Widevine） | **不做（且不是 limbus 的判定面）** | `.so` 明文 0 条 PI/SafetyNet/Widevine 字面；PI 三档在本形态结构性不满足；**新证据**表明 APK 里的 PI 调用来自 Firebase Auth，不是 AppSealing |
| R-d | 放弃 | **推荐** | 免重编 0 + 可读通道全阴性 + mounts 切片阴性 + 三道门（AppSealing / Firebase Auth PI / 本机 TEE）都不在我们可解面 |

**新增实测（本轮，两条都给命令）**

1. **[实测] `classes2.dex` 内**定义**了 Play Core Integrity 客户端 94 个类**（type/class_def 各 94，method 引用 225，field 178）；
   `classes.dex`（此 dex 内 0 个 class_def）**引用**其中 7 个方法 ⇒ 有真实调用点。
   调用点 = `Lcom/google/firebase/auth/internal/zzb;->getApplicationContext` 与 `zze;->then`：
   `IntegrityManagerFactory.create` ×1、`IntegrityManager.requestIntegrityToken` ×1、
   `IntegrityTokenRequest$Builder.{builder,setCloudProjectNumber,setNonce,build}`、`IntegrityTokenResponse.token` ×2。
   ⇒ **Play Integrity 在 APK 里是 Firebase Auth 的自带依赖，不是 AppSealing**（`out/limbus-r69/E1-E3-evidence.txt`）。
2. **[实测] `libcovault-appsec.so` 明文串里 `safetynet|attest|integrity|widevine` 命中 = 0**；
   唯一相关明文是 `firebase` 的两条路径串（`.com.google.firebase.crashlytics-ndk` / `…files.v1/open-sessions`，`20-strings-ascii.txt:5204-5205`）。
   ⇒ 「AppSealing 通过 PI/SafetyNet 判 root」在**明文面**没有任何支持；判定体仍在 `assets/AppSealing/*` 密文（r49 #22）。

**边界（必须一起读）**：上面第 2 条**不能**升级成「AppSealing 不查 PI」——密文载荷读不到，只说明**没有明文证据**；
同理第 1 条**不能**升级成「limbus 启动必被 PI 挡」——Firebase Auth 的调用是否在启动路径上被执行，**未取证**（需反编译或运行期 trace）。

---

## 1. 输入与既有判词（先例引用，不重推）

| 输入 | 关键读数 | 对本裁决的作用 |
|---|---|---|
| `reports/limbus-appsealing-static-r49-20261208.md` | 24 检测项四分类 = **已阴性 10 / 免重编可改 1（且是判定之后的副作用）/ 须重建 image 2（#9 environ 类、#23 反注入 interposer）/ 架构性不可达 10**；`20059` = 编译期常量 `0x977fc mov w2,#0x4e5b` | 「免重编 = 0」的静态依据；本裁决不再重开 |
| 同上 + `reports/limbus-hosts-r50-20261208.md` | hosts 内容面判阴性（镜像 2 行/56 B，与 AOSP diff=0）⇒ 须重建 image 3→**2** | 收窄 R-a 的候选面 |
| `TASKS/next/T57.md` 第四十轮收口 | 属性面（5 键）/内核串面/mounts 切片/SELinux/syscall 面**全阴性或不可达**；状态 = 🟢 收口（取证完成、无可行过法） | R-a/R-b 的「已否证」底账 |
| `TASKS/next/T57.md` r28/r30/r36 段 | r28 uprobe：判定线程读取集 = fingerprint×2 / build.product×2 / incremental×1 / `ro.bootimage.build.fingerprint`×2；r30 该键单变量**阴性**⇒属性面结案；r36 内核 `CONFIG_LOCALVERSION` A/B 两臂都杀 | R-a 的「可读键已穷尽」依据 |
| `TASKS/next/T57.md` r18（五维取证）/r19/r20/r21 | 6 键同改 ⇒ **limbus launcher 在 PM 层不可解析**（功能性副作用先例）；单键 4 档全阴性；`libbinder` 等长中性化 ⇒ cell 起不来 | R-a 的风险底账 |
| `archive/2026-12-21-old-reports/limbus-channels-r26-20261205.md` | 14 行通道矩阵 = 6 in-window / 7 out-of-window / 1 undecided；phoc 阴性对照 hits 0 | 「通道命中 ≠ 判据」，不再投采集窗 |
| `archive/20261219-reports-old/android-compat-route-decision-20261128.md` §1.2 #26 | limbic 反作弊 = **(c) 形态固有**，不是可修缺陷 | 与 R-d 一致 |
| `archive/20261219-reports-old/c3-pi-tiers-closeout-20261110.md` + `archive/20261219-reports-old/c3-spic-verdict-20261115.md` | PI 三档：BASIC/DEVICE「不加对策必失败」、STRONG **结构性不可达**；Waydroid 实测 `deviceRecognitionVerdict=[]`；Widevine **连 L3 库都没有** | R-c 的天花板 |
| `archive/20261219-reports-old/droidloom-feasibility-plan-20261030.md:129,142` | droidloom 分配器**拒绝 protected allocation**；vendor `mediadrm/` 只有 ClearKey | R-c 在 droidloom 上**比 Waydroid 更窄**（不是更宽） |
| `TASKS/ANDROID-COMPAT.md` §6 §0（2026-11-28 用户裁决） | AOSP/Android 镜像重编**不是主线待办，需求下移** | R-a 需要用户裁决才可能重启，且当前是「不做」 |

---

## 2. 剩余路线表（代价 / 判据 / 推翻条件 / 风险）

> 判据一律用**同一组**（与 T57 原行一致，不换口径）：
> **J1** `.hkr` `Root_Detection` 翻 0；**J2** `E AppSealing: Kill Process` 计数 = 0；**J3** 进程存活 > 60 s；
> **J4** `grim` 出游戏画面；**阴性对照** = 只改无效项仍应被杀（判据没被吞）。

### R-a 重建 image 的 identity/props 面

| 项 | 内容 |
|---|---|
| 具体做什么 | 从 droidloom 源 + AOSP 侧重建 `image`/`base` 包，改**镜像级**身份：`ro.build.tags`＝release-keys、镜像签名身份、`ro.product.*` 全段（含 init 的 `property_derive_build_fingerprint()` 派生面）、`ro.boot.flash.locked`/`vbmeta.device_state` 的 guest 视角 |
| 代价 | **[估算] 3–5 人日 + 一次完整镜像构建 + 至少 2 轮 cell 重装**。basis：①本机**无 AOSP 树**（`archive/20261219-reports-old/droidloom-rebase-58-20261204.md:90` 原文）；②上游对我们是**预编译** `base` 903 MB + `image` 68 MB（`archive/20261219-reports-old/android-no-aosp-executable-route-20261203.md:104`）；③镜像重编需要 podman/chroot 构建环境，而 podman **未安装**（`archive/20261219-reports-old/build-env-podman-eval-20261128.md:15`）且该项活已被用户 11-28 **出列**。**构建时长本轮未取证**（不许当读数） |
| 判据 | J1–J4 + 阴性对照；另加**前置门**：`resolve-activity` 能解析 `com.ProjectMoon.LimbusCompany/.LimbusCompanyActivity`（r18 副作用教训） |
| 推翻条件（重新打开） | ①出现新证据说明 app 读了**我们从未改过**的 image 级通道（镜像签名链 / keystore attestation / SELinux `getenforce` 之外的新 syscall 面）；②r28 的「读取集」被证伪（例如 uprobe 漏了 `__system_property_find` 以外的取值路径）；③上游 droidloom 提供「certified-like」构型或改 identity 生成方式（`docs/*.md` 口径变化）；④用户重新裁决允许重编 image |
| 风险 | **高**：6 键同改已有「PM 层不可解析」先例；镜像重装可能清 cell 数据（GApps add-on 要求全新 data）；一次构建失败即烧掉整轮；且属性面**已逐键阴性**，期望值最低 |

### R-b cell mount 面（92 条 bind 摘除）

| 项 | 内容 |
|---|---|
| 具体做什么 | 把 cell 内 `/proc/self/mounts` 里带 `droidloom` 字样的 bind 条目继续往下摘（R1 已从 **92 → 31**），重点 = **`/vendor/lib64` 10 条 override**（`libbinder.so`/`libc` 内容含 `DROIDLOOM_CELL`、`u:r:droidloom_unconfined:s0`）+ 13 条 `/dev/socket` + 残余 sysfs 桥 |
| 代价 | **[估算] 1–2 人日**：改 cell root / 挂载表 + 一次 cell 重装；若要走「重编 vendor lib 并同步改消费点」，上浮到 R-a 量级（r21 已证等长替换法不可用：cell 起不来） |
| 判据 | J1–J4；**中间判据** = `grep -c droidloom /proc/self/mounts` 与新 `.hkr` 同窗取样（r26 的 47–89 ms 判定窗要求同代取样） |
| 推翻条件 | ①残 31 条被摘到 0 而仍被杀 ⇒ **该面彻底闭合**，不再投；②判定窗口内第一次命中来自某条具体 bind 目标（需逐事件时间戳采集，r26 已判「暂缓」）；③新 `.hkr` 出现 mount/device/bind 类键（T57 收口条件原文） |
| 风险 | **中**：摘 `/vendor/lib64` override 可能让图形/输入崩（R1 只动 PATH 与 compat mask 就没崩）；且 R1 的阴性已把「路径文本匹配」家族压成大概率阴性 |

### R-c 完整性/GMS 面（Play Integrity / SafetyNet / Widevine）

| 项 | 内容 |
|---|---|
| 具体做什么 | 给 cell 装 GApps add-on（`tools/droidloom-gapps`，输入须是 Magisk 模块形归档、**≤ 512 MiB**、**必须显式 `--sha256`**、`SDK = 37`，即 Android 17 —— `archive/20261219-reports-old/droidloom-app-compat-20261125.md` §1.2 逐字段核过），再装 SPIC 求一次 PI token |
| 代价 | **[估算] 0.5–1 人日 + 一次清数据**：GApps 首次激活**要求全新 `data_dir`**（`data`/`metadata` 必须为空，`BUILDING.md` 原文）；SPIC 单包可 `droidloomctl install`（**单包支持、split 不支持**，`archive/20261219-reports-old/android-no-aosp-executable-route-20261203.md:30`）；SPIC 件已在位 `out/apk/spic-v1.4.0.apk`（11 219 447 B，sha256 `a9b0036e…3e471`） |
| 判据 | SPIC 回包 JSON 的 `deviceIntegrity.deviceRecognitionVerdict`；**不允许**用界面颜色代替原文 |
| 推翻条件 | ①运行期证据表明 AppSealing 判定链**消费** PI token（需密文载荷解密或 uprobe 到 `IntegrityManager.requestIntegrityToken`）；②PI 在本形态能拿到 `MEETS_DEVICE_INTEGRITY`（当前**结构性不满足**，见报告 B §3）；③上游改口径 |
| 风险 | **低但无收益**：本形态 PI 上限 = BASIC/DEVICE 不满足、STRONG 不可达（C3）；droidloom 分配器**拒绝 protected allocation** ⇒ Widevine 连「将来有 L3 库」的通路都被封。装 GApps 还要清 cell 数据（现役 cell 数据不可作数） |

### R-d 放弃

| 项 | 内容 |
|---|---|
| 具体做什么 | 在 droidloom 上不再投任何 limbus 过关实验；limbus 走 **Steam/Proton 版**（用户在跑：`PLAN.md` §0 [实测]「主机有 Steam 版 Limbus 在跑 112% CPU」）或退回 stock Android（需重新锁 BL，与 G1 互斥，`archive/20261219-reports-old/c3-pi-tiers-closeout-20261110.md` §4） |
| 代价 | **0 人日**；账面收益 = 释放后续轮次的设备窗与 lane 名额 |
| 判据 | 本条不需要实验判据；**收口判据 = 本裁决被 L0 采纳并写进 `TASKS/ANDROID-COMPAT.md` / `TASKS/next/T57.md` 状态行**（lane d 不改这两处） |
| 推翻条件（= 全局复启条件，任一命中即重启） | ①用户给新判定面线索（新的 `.hkr` 键 / 新样本 / 官方答复）；②上游 droidloom 改 identity 生成方式或提供 certified-like 变体；③出现新版 AppSealing 且静态面可读（密文载荷被解出 ⇒ 「架构性不可达」降级为「须重建 image」，r49 ⑤-2 的判据）；④有人证明 Firebase Auth 的 PI 调用在 droidloom 上能拿到 token（会把 R-c 重新变成「值得测」）；⑤有人在**其他** Android-on-Linux 形态上实测过 2.35.1（外证，需可复现命令） |
| 风险 | **低**：唯一风险是「放弃过早」——但本线已有 r18–r50 共 14 份否证报告 + 24 行静态四分类，属「取证完成、无可行过法」，不是「没查」 |

---

## 3. 推荐 + 明确不做

- **推荐：R-d 放弃（在 droidloom 上）**。三条独立理由，任一成立即够：①免重编路 = 0（r49，24 行四分类）；②**能读到的通道已逐条阴性**（属性面 r30 结案、mounts R1 阴性、内核串 r36 阴性、SELinux 无可达开关）；③即使 AppSealing 这一道过了，APK 里还有 Firebase Auth 的 PI 调用点（本轮实测），而本形态 PI 结构性不满足 —— 也就是**过了第一道门还有第二道门，第二道门不在我们能解的面**。
- **明确不做：R-a 重建 image 的 identity/props 面**。理由：代价最高（无 AOSP 树 + 无构建环境 + 用户已把该项出列）、期望值最低（可读键已穷尽）、且已有功能性副作用先例（6 键同改 ⇒ PM 层不可解析）。**不是「以后再说」**：它的复启条件是上面 R-a 行那四条，**没有证据就不复议**。
- 附带：R-b / R-c 一并**不做**（分别附复启条件），其中 R-c 的剩余价值只是 G2 的**能力上限登记**，不是 limbus 的过关手段（见报告 B）。

---

## 4. 三条必须单独交代的边界

1. **「放弃」不等于「不可解」**：r49 仍留着 2 条「须重建 image」（#9 environ 类、#23 反注入 interposer）。它们在架构上不属于「不可达」，只是**成本远超判决价值**。本裁决不删这两条，只判「不投」。
2. **PI 调用点是 Firebase Auth 的，不是 AppSealing 的**：本轮只证明「APK 内有这个调用点 + 它在 classes.dex 里被真正 invoke」，**没有**证明 limbus 启动路径会走到它（Firebase Auth 只在用到对应能力时才请求 token）。因此它**不能**当作「limbus 一定过不了另一道门」的证据，只能当作「R-c 的收益上限比原先估计更低」的旁证。
3. **`.so` 明文 0 字面 ≠ 不查 PI**：判定体在 `assets/AppSealing/*` 密文（r49 #22）。凡涉及 AppSealing 内部判定的事，本文件一律不给「是/否」，只给「明文无证据 / 不可达」。

---

## 5. 需要人 / 需要设备的候选行（供 L0 收口进 `TASKS/HUMAN.md`，lane d 不改该文件）

1. **【需人·裁决】** 确认 limbus 线在 droidloom 上按 R-d「放弃」收口（limbus 归 Steam/Proton 与 stock Android 两个场景），并从 `TASKS/next/T57.md` 状态行写明「🟢 收口 + 4 条复启条件」。
2. **【需人·裁决】** 若不同意放弃：请指定唯一一条重开路线（R-a/R-b/R-c 三选一），因为三者**互斥**占用同一设备窗与同一判据链，同时做等于三倍成本、零份外收益。
3. **【需设备·一次性】** 若走 R-c：批准一次「装 SPIC 到 droidloom cell + 清一次 `data_dir`」（GApps add-on 首次激活硬要求全新数据）——**这会清掉 cell 现有应用数据**，需用户确认。
4. **【需人·外证】** 若要走「密文载荷解密」这条（r49 ⑤-2）：需用户裁决是否把 AppSealing `assets/*` 内存 dump 列为允许动作（现属越界 patch/hook 面）。
5. **【需人·信息】** 用户侧是否接受「limbus 只走 Steam/Proton」（当前主机在跑的那份）作为项目内的等价答案；若接受，T57 线可整条移出设备窗竞争。

---

## 6. 复现命令（本轮全部只读，主机侧）

```sh
cd /home/xuqianhui/y700-elden

# E1 Play Integrity 类/调用点（本轮新增；两份 dex 都在 r49 产出目录）
timeout -k 5 300 python3 out/limbus-r69/dex-scan.py out/limbus-static-r49-20261208/dex/classes.dex
timeout -k 5 300 python3 out/limbus-r69/dex-scan.py out/limbus-static-r49-20261208/dex/classes2.dex
timeout -k 5 300 python3 out/limbus-r69/dex-caller-xref.py out/limbus-static-r49-20261208/dex/classes.dex
# 期望：classes2 = 定义 94 类 / 225 method 引用；classes.dex = 7 个 method 引用、0 定义；
#       调用点 = Lcom/google/firebase/auth/internal/{zzb,zze}

# E2 .so 明文面（PI/SafetyNet/Widevine 字面 = 0）
grep -icEi 'safetynet|attest|integrity|widevine' out/limbus-static-r49-20261208/20-strings-ascii.txt   # → 0
grep -in 'firebase' out/limbus-static-r49-20261208/20-strings-ascii.txt                               # → 2 条 crashlytics 路径

# 汇总件（本轮跑批原文）
cat out/limbus-r69/E1-E3-evidence.txt

# 既有判据指针（不重跑，只指路）
#   免重编=0        : reports/limbus-appsealing-static-r49-20261208.md §①-3、②四类计数
#   属性面结案      : TASKS/next/T57.md r28/r30/r36 段
#   mounts 92→31    : TASKS/next/T57.md r1 段（archive/20261219-reports-old/t57-r1-mounts-20261130.md）
#   PI/Widevine 上限: archive/20261219-reports-old/c3-pi-tiers-closeout-20261110.md §0/§3、archive/20261219-reports-old/c3-spic-verdict-20261115.md §0
#   GApps add-on 形状: archive/20261219-reports-old/droidloom-app-compat-20261125.md §1.2
#   无 AOSP 树      : archive/20261219-reports-old/droidloom-rebase-58-20261204.md:90
```

**本轮未做（显式）**：任何设备动作（ssh/adb/`droidloomctl`）、任何 APK 安装、任何 image/镜像构建、任何反编译（无 jadx/baksmali 在位且不装大件）、任何外发。
