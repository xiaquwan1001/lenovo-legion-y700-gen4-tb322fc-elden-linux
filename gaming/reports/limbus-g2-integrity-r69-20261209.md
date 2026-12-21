# G2 C2（Play Integrity / SafetyNet / Widevine）在 droidloom 上的取证面与命令清单（第六十九轮 lane d，2026-12-09）

> **性质：纯主机侧只读**。本文件**不含任何 droidloom cell 的新数值**——凡需设备取值处一律写「**待 lane e 读数**」占位。
> 未 ssh、未 adb、未装 APK、未改镜像。证据分级：**[实测]**（本轮主机侧跑出的原始输出）/ **[静态]**（仓内报告或用例原文）/
> **[外证]**（公开资料，带来源）/ **[推断]** / **[待设备]**（占位，禁臆测）。
> 先例引用不重推：`archive/20261219-reports-old/c3-pi-tiers-closeout-20261110.md`、`archive/20261219-reports-old/c3-spic-verdict-20261115.md`、
> `archive/20261219-reports-old/android-compat-20261026.md:110`、`archive/20261219-reports-old/droidloom-app-compat-20261125.md`、`archive/20261219-reports-old/droidloom-feasibility-plan-20261030.md:129,142`。

---

## 0. 三个二值判断（先给）

| # | 判断 | 结论 | 依据（可指回） |
|---|---|---|---|
| **B1** | droidloom 上能不能把 PI **测**出来（拿到一次 token 回包）？ | **能测，条件是先有 GApps + Play 服务 + 接受一次清数据** | 上游已验证 ARM64 cell 能登 Google 账号、开 Play Store（`archive/20261219-reports-old/droidloom-app-compat-20261125.md:34` [静态·上游原文]）；GApps add-on 形状已核（同文 §1.2）；SPIC 件在位（`out/apk/spic-v1.4.0.apk`，11 219 447 B，sha256 `a9b0036e…3e471` [实测]） |
| **B2** | 测出来能不能**过** BASIC/DEVICE？ | **不能承诺**；STRONG **结构性不可能** | C3 三档：BASIC/DEVICE「不加对策必失败」+ STRONG 结构性否证（`c3-pi-tiers-closeout-20261110.md` §0/§2）；上游明文免责 *"Protected media, hardware attestation, and Play Integrity are not supported claims"* |
| **B3** | Widevine 能做到哪一级？ | **只 ClearKey**；L3 **连库都没有**，L1 需 TEE（本机无 TEE 给 guest，且 droidloom 分配器拒绝 protected allocation） | `c3-pi-tiers-closeout-20261110.md` §3（Waydroid 侧同型：`/vendor/lib64/mediadrm/` 只有 `libdrmclearkeyplugin.so`）；`droidloom-feasibility-plan-20261030.md:129,142` |

**新增旁证（本轮 [实测]，不影响上面三条）**：limbus 的 `classes2.dex` **定义**了 Play Core Integrity 客户端 94 个类、`classes.dex` **引用** 7 个方法，
调用点 = `Lcom/google/firebase/auth/internal/{zzb,zze}`（即 **Firebase Auth 自带**，不是 AppSealing）。
命令与原文 = `out/limbus-r69/E1-E3-evidence.txt`；解读与边界见 `reports/limbus-verdict-r69-20261209.md` §0/§4。

---

## 1. 判定链（谁决定谁）

### 1.1 Play Integrity（PI）

```
① GApps 存在？            pm list packages | grep -E 'com.google.android.gms|com.android.vending|com.google.android.gsf'
        │ 否 ⇒ 连 token 都请求不到（IntegrityServiceException），C2 判「不可测」而非「不过」
        ▼ 是
② Play 服务可跑 + 账号     dumpsys package com.google.android.gms | head；dumpsys account（登录态）
        ▼
③ Play 认证状态（certified）  Google 侧按 build fingerprint/CTS/启动链判定；设备侧只能间接取证：
                          getprop ro.product.* / ro.build.* / ro.boot.*（本项目已逐键做过单变量，见 T57 r19/r20/r30）
        ▼
④ 请求 token（**需装 APK**）  SPIC：requestIntegrityToken（classic 档）→ 或 StandardIntegrity（app 侧新档）
        ▼
⑤ 回包判据（**唯一判据**）   deviceIntegrity.deviceRecognitionVerdict 数组内容；appIntegrity / accountDetails 一并抄原文
```

**关键口径**：③ 不是我们能在设备上「打开」的开关——它是 Google 服务端对被认证 build 的判定；本形态（自编镜像 / 自签 / BL 已解锁）
在 ③ 就注定红。C3 已把 ③ 的三项前置写成「全不满足」（非认证 build、BL 已解锁、自编内核/自签 boot）。

### 1.2 SafetyNet Attestation

- **[静态]** 已由 Google **停服**（2024 起 API 停用）⇒ 新请求拿不到有效 verdict，只作历史对照（`archive/20261219-reports-old/android-compat-20261026.md:110`；`archive/20261219-reports-old/c3-identity-drm-20261013.md:16`）。
- **本报告的判据因此只用 PI**；SafetyNet 若要测，只有「历史对照」意义（YASNAC 1.25 MB，`c3-identity-drm-20261013.md:74`）。
- **否证条件**（什么新证据会让 SafetyNet 重新变成必测项）：目标 App 明确调用 `SafetyNetApi` 且其失败是硬阻断（需反编译或运行期 logcat 证据），
  或 Google 恢复该 API（无预期）。

### 1.3 Widevine

```
① 库在不在        ls /vendor/lib64/mediadrm/            → 期望只有 libdrmclearkeyplugin.so（Waydroid 实测同型）
② 服务在不在      ls /vendor/bin/hw | grep -i drm       → 期望只有 clearkey 服务
③ 运行时等级      dumpsys media.drm（无此子命令则 dumpsys | grep -iE 'drm|widevine'）
④ feature 声明    pm list features | grep -iE 'drm|widevine'
⑤ 受保护分配      由 droidloom 分配器决定：**拒绝 protected allocation**（架构文档 L71–74，[静态]）
```

**关键口径**：③ 的「securityLevel」即使显示 L3 也只是**软件**等级；droidloom 的分配器**拒绝 protected allocation** ⇒ 受保护解码通路在契约上就不存在
（`droidloom-feasibility-plan-20261030.md:129,142`）。所以 Widevine 这条**不靠实测也能定上限**，实测只用来登记「当前是哪种缺失」。

### 1.4 启动链 / key attestation（决定 STRONG 与 DEVICE 的上游事实）

| 取值 | 命令 | 说明 |
|---|---|---|
| build 风味与密钥 | `getprop ro.build.tags` / `ro.build.type` / `ro.debuggable` / `ro.secure` | droidloom supervisor **已投影** release 风格元数据（清 `ro.debuggable`、替 `userdebug`/`test-keys`/`dev-keys`），但上游原文紧随其后：*"It does not change image signing, SELinux enforcement or hardware attestation, and cannot guarantee acceptance … or Play Integrity"*（`droidloom-app-compat-20261125.md:68`） |
| 验证启动/锁状态 | `getprop ro.boot.verifiedbootstate` / `ro.boot.flash.locked` / `ro.boot.vbmeta.device_state` | guest 看到的是 supervisor 投影值，**不等于宿主真实锁态**；宿主侧 BL 已解锁（`TASKS.md` §1 G1-0/G1-1） |
| keymaster/keymint 实现 | `ls /vendor/bin/hw \| grep -iE 'keymaster\|keymint'`；`getprop \| grep -iE 'keymaster\|keymint\|tee\|trusty'`；`ls /dev \| grep -iE 'trusty\|tee'` | 判定「有没有 TEE 给 guest」；C3 已知 Waydroid 侧是 `libpuresoftkeymasterdevice.so`（软实现） |
| attestation 证书链 | **需装 KeyAttestation 类 APK**（需用户批准） | 判据 = 链里是否含 `verified`/`deviceLocked` 真值；本形态预期 software-only |

---

## 2. 现在能测什么 / 用什么命令测 / 读数落在哪

> 分三层：**L0 主机侧（本轮已做）** / **L1 设备只读（lane e 可做，不装包、不写盘）** / **L2 需装包（需用户批准）**。
> 设备入口（lane e 口径）：`ssh root@192.168.7.1` / `ssh elden` → cell 内 `adb -s 10.177.0.2:5555`（`TASKS/next/T57.md` 各轮同口径）。

| # | 层 | 测什么 | 命令（逐条可复制） | 读数落点 |
|---|---|---|---|---|
| G1 | L1 | GMS/Play/GSF 是否在 | `timeout -k 5 60 adb -s 10.177.0.2:5555 shell pm list packages \| grep -Ei 'com\.google\.android\.(gms\|gsf)\|com\.android\.vending'` | `out/limbus-r69/g2-<date>/pm-gms.txt` |
| G2 | L1 | Play 服务版本/签名/安装态 | `… shell dumpsys package com.google.android.gms \| head -40` | 同上 `gms-dumpsys-head.txt` |
| G3 | L1 | 账号登录态（**只读，不登录**） | `… shell dumpsys account \| head -40` | 同上 `account.txt` |
| G4 | L1 | build/启动链关键属性 | `… shell getprop \| grep -Ei 'ro\.(build\.(tags\|type\|flavor\|fingerprint\|version\.sdk)\|debuggable\|secure\|product\.\|boot\.(verifiedbootstate\|flash\.locked\|vbmeta\.device_state))'` | 同上 `getprop-identity.txt` |
| G5 | L1 | keymaster/keymint/TEE 面 | `… shell ls /vendor/bin/hw \| grep -iE 'keymaster\|keymint'` + `… shell getprop \| grep -iE 'keymaster\|keymint\|tee\|trusty'` + `… shell ls /dev \| grep -iE 'trusty\|tee'` | 同上 `keymaster.txt` |
| G6 | L1 | Widevine 库/服务/feature | `… shell ls -l /vendor/lib64/mediadrm/` ；`… shell ls /vendor/bin/hw \| grep -i drm` ；`… shell pm list features \| grep -iE 'drm\|widevine'` | 同上 `widevine-libs.txt` |
| G7 | L1 | DRM 运行时等级 | `… shell dumpsys media.drm`（若 `Can't find service` ⇒ `… shell dumpsys \| grep -iE 'drm\|widevine'`） | 同上 `media-drm.txt` |
| G8 | L2 | PI token 回包 | 装 SPIC 后：`timeout -k 10 300 adb -s 10.177.0.2:5555 install -r out/apk/spic-v1.4.0.apk` → `… shell monkey -p com.henrikherzig.playintegritychecker 1` → 抄界面 Raw JSON；同时 `… logcat -d -s IntegrityCheck:* PlayCore:*` | 同上 `spic-verdict.json`（**原文逐字**）+ `spic-logcat.txt` |
| G9 | L2 | key attestation 链 | 需装 KeyAttestation 类 APK（**未在位，需用户批准**）；判据 = 链中 `verified`/`deviceLocked` 与 rootOfTrust 段 | 同上 `keyattestation.txt` |
| G10 | L0 | APK 侧 PI 依赖（**本轮已完成**） | `python3 out/limbus-r69/dex-scan.py out/limbus-static-r49-20261208/dex/classes2.dex` / `… classes.dex` / `dex-caller-xref.py …` | `out/limbus-r69/E1-E3-evidence.txt`（已落盘） |

**装包纪律（L2）**：SPIC 是**单包 APK**，可走 `droidloomctl install <apk>`；split 包不支持（`archive/20261219-reports-old/android-no-aosp-executable-route-20261203.md:30` [静态·`--help` 原文]）。
装包 = 设备写操作 ⇒ 归 lane e / 用户批准，**lane d 本轮不装**。装完必须核 `pm list packages | grep -x package:com.henrikherzig.playintegritychecker`（不信 rc）。

---

## 3. 判定表：能做到哪一级 + 否证条件

| 档 | 判据 | 本形态结论 | 类型 | 什么新证据会推翻它 |
|---|---|---|---|---|
| GMS「能登账号」 | 上游原文 + 我方 `dumpsys account` 有 google 账号 | **上游已验证；我方 cell = 待 lane e 读数** | [静态] + [待设备] | 我方 cell 里 GMS 起不来 / 登不上 ⇒ 「能测 PI」这一档降为「不可测」 |
| **PI — BASIC** | `deviceRecognitionVerdict` 含 `MEETS_BASIC_INTEGRITY` | **不加对策必失败**（前置：非认证 build / `test-keys`+userdebug 类 / 非 Google 认证 fingerprint） | [静态] C3 | 有人在本形态（或等价容器）拿到 BASIC 且给**原文回包**+完整 build 指纹 ⇒ 重开 |
| **PI — DEVICE** | 同上含 `MEETS_DEVICE_INTEGRITY` | **不加对策必失败**；加 PIF 类伪装 = **窗口期产物，不可承诺**（且 droidloom 侧无 Magisk 注入层） | [静态] C3 + [推断] | 同上，且必须能复现第二次（服务端反制会让它变红） |
| **PI — STRONG** | 含 `MEETS_STRONG_INTEGRITY` | **结构性不可达**：容器/cell 内无 TEE；本机 EL2 归签名 Gunyah；BL 已解锁 ⇒ 本体也不 green | [静态] C3 §2.3 | 出现「本机能给 guest 提供 hardware-backed attestation 链」的证据（当前无，且与 `hyp` 分区签名冲突） |
| **SafetyNet** | YASNAC / SafetyNet verdict | **不适用**（2024 停服，仅历史对照） | [静态] | 目标 App 明确依赖它且为硬阻断；或 Google 恢复 API |
| **Widevine L1** | `dumpsys media.drm` 报 securityLevel L1 | **不可达**（需 TEE 内密钥） | [静态] | 无（TEE 面与本机平台事实互斥） |
| **Widevine L3** | 同上报 L3 | **不可达（连库都没有）**；且分配器拒绝 protected allocation ⇒ 即便有库也无通路 | [静态] | 出现 arm64 + API 37 的 L3 库**且**分配器放开 protected allocation（两条同时满足才算） |
| **ClearKey** | 只有 clearkey 插件/服务 | **唯一在**（droidloom 侧具体清单 = 待 lane e 读数，按 G6/G7） | [静态] + [待设备] | 若 droidloom 侧连 ClearKey 服务都没有 ⇒ 降为「无 DRM」 |
| **key attestation** | 链含 `verified=true` 等 | **预期 software-only**（与 Waydroid 同型）；需装包实测 | [推断] | 实测链里出现硬件背书的 rootOfTrust ⇒ 会连带重开 STRONG 一行（因为那意味着有 TEE 通路） |

---

## 4. droidloom cell 现状：待 lane e 读数（占位表，禁臆测）

> 下表**全部**是占位。lane e 本轮只读采集后逐格回填；**任何一格没有原始输出就不许填数**。

| 项 | 占位 | 期望/先验（**不是读数**） | 来源 |
|---|---|---|---|
| cell 代次 / release | **待 lane e 读数** | 现役代次属 lane c/e 现查范围 | — |
| Android API 级 | **待 lane e 读数** | `SDK = 37`（Android 17）是上游 GApps 契约的硬门（`droidloom-app-compat-20261125.md:47`） | [静态] |
| `pm list packages` GMS/Play/GSF | **待 lane e 读数** | 上游「Google apps are not included」，需自备 GApps add-on ⇒ 未装即「不可测 PI」 | [静态] |
| `dumpsys account` 账号条数 | **待 lane e 读数** | 本轮**不登录**任何账号（纪律） | — |
| `getprop ro.build.tags` / `ro.build.type` | **待 lane e 读数** | supervisor 已投影 release 风格（上游原文） | [静态] |
| `ro.boot.verifiedbootstate` / `flash.locked` | **待 lane e 读数** | guest 看到的是投影值 ≠ 宿主真实锁态 | [静态] |
| keymaster/keymint 实现 | **待 lane e 读数** | 预期无 TEE（软实现），与 Waydroid 同型 | [推断] |
| `/vendor/lib64/mediadrm/` 清单 | **待 lane e 读数** | 预期只有 `libdrmclearkeyplugin.so` | [推断·按 Waydroid + 上游 architecture.md] |
| `dumpsys media.drm` 等级 | **待 lane e 读数** | 不允许用「L3」当默认值；解锁后本体侧也从未复测（`c3-pi-tiers-closeout-20261110.md` §3 附带记账） | — |
| SPIC `deviceRecognitionVerdict` | **待 lane e 读数**（需装包，另需批准） | 预期 `[]`（Waydroid 实测同型） | [推断] |

---

## 4b. L0 收口回填（lane e 设备只读读数，2026-12-09 13:0x CST）

> 本节由父会话（L0）在 lane e 落盘后**回填**，只填有原始输出的格子；原始读数 = `out/dl-rot-r69/06-integrity-readings.txt`、`06b-integrity-drm-alt.txt`、
> `01-start-readings.txt`、`10-slot-status.txt`。**没有原始输出的仍保留「待设备」**（不填先验值）。

| 项 | 读数（含证据文件） | 对 §3 判定表的影响 |
|---|---|---|
| cell release | **61**（`01-start-readings.txt:6` `"release": 61`） | — |
| `pm list packages` 里 gms/vending | **0 命中，总包数 139**（`06-integrity-readings.txt` §[2]/[2b]） | ⇒ **「PI 可测」这一档直接判否**：连被测客户端都没有 |
| `com.google.android.gms` | **不存在**（`dumpsys package …` = `Unable to find package`，同文件 §[4]） | 同上；`dumpsys account` 无意义，本轮未取（不登录） |
| `dumpsys media.drm` | **服务不存在**（`Can't find service: media.drm`，§[1]） | — |
| DRM HAL（服务列表） | **仅 `android.hardware.drm.IDrmFactory/clearkey`**（`06b-integrity-drm-alt.txt`） | ⇒ **Widevine 判否定**（ClearKey 是唯一实现） |
| `ro.boot.verifiedbootstate` | **green**（§[3]） | guest 看到的是 supervisor 投影值，不等于宿主真实锁态（§1 原判据不变） |
| `remote_provisioning.tee.rkp_only` | **1**（§[3]） | 与「无 TEE、软实现」一致；不能据此推 PI 档位 |
| `ro.build.version.security_patch` | **2026-06-05**（§[3]） | — |
| 设备/收尾 | vk200（`7.3.6-debug-vk189-suspend-ga6726a2def8f`）、slot `_b` Active=1/Successful=1、锁 free | 本轮 zero-write（window-policy sha256 前后一致） |

**仍然「待设备」的格子**：Android API 级（本轮未取 `ro.build.version.sdk`）、`getprop ro.build.tags/type`、keymaster/keymint 具体实现、
SPIC `deviceRecognitionVerdict`（需装包 = 需批准）。**PASS 口径不变**：本报告不主张「PI 做到哪一级」，只给出「现在这一档 = 不可测」。

---

## 5. 与 limbus 的关系（一句话，避免把两件事混在一起）

- **AppSealing 的判定面**：`.so` 明文 0 条 PI/SafetyNet/Widevine 字面（本轮 [实测]，`E1-E3-evidence.txt`）；判定体在密文载荷 ⇒ **PI 不是已证判据**。
- **APK 里的 PI 调用**：来自 Firebase Auth（[实测] 调用点见 §0 旁证）⇒ 它影响的是「登录/风控」这一类能力，**不是** AppSealing 的 root 判定。
- 因此：**PI 测出来是红还是绿，都不改变 limbus 在 droidloom 上的裁决**（`reports/limbus-verdict-r69-20261209.md` §0 R-d）。C2 的剩余价值 = 把 G2 的能力上限写清楚、把验收句写对。

---

## 6. 需要人 / 需要设备的候选行（供 L0 收口进 `TASKS/HUMAN.md`，lane d 不改该文件）

1. **【需设备·只读】** 让 lane e 按 §2 的 G1–G7 采集一次（全为 `pm list` / `getprop` / `ls` / `dumpsys` 只读，不装包、不写盘），回填 §4 占位表。
2. **【需人·批准】** 若要 G8（PI 回包）：批准「在 droidloom cell 装 SPIC 一次」+（若 GMS 未装）「装 GApps add-on 并清一次 `data_dir`」——后者会清掉 cell 现有应用数据。
3. **【需人·批准】** 若要 G9（key attestation）：批准装 KeyAttestation 类 APK（当前不在位）。
4. **【需人·口径】** 确认 G2 的 C2 验收句继续写成「取到多少记多少，并记日期/build/配置」，**不写**「达到 DEVICE」（C3 2026-11-10 已定的口径，本轮不改）。
5. **【需人·信息】** 是否要把「本体侧 Widevine 解锁后等级」补测一次（C3 §3 记账的空白项；与容器/cell 结论无关，因为 cell 侧是「无」）。

---

## 7. 复现命令（本轮实际跑过的部分）

```sh
cd /home/xuqianhui/y700-elden
# 本轮唯一实际跑的取证（主机侧，零设备）
python3 out/limbus-r69/dex-scan.py        out/limbus-static-r49-20261208/dex/classes.dex
python3 out/limbus-r69/dex-scan.py        out/limbus-static-r49-20261208/dex/classes2.dex
python3 out/limbus-r69/dex-caller-xref.py out/limbus-static-r49-20261208/dex/classes.dex
grep -icEi 'safetynet|attest|integrity|widevine' out/limbus-static-r49-20261208/20-strings-ascii.txt   # → 0
ls -l out/apk/spic-v1.4.0.apk && sha256sum out/apk/spic-v1.4.0.apk
# 全部输出已落盘：out/limbus-r69/E1-E3-evidence.txt
```

**未做（显式）**：任何 ssh/adb/`droidloomctl`、任何 APK 安装、任何账号登录、任何镜像/分区写。
