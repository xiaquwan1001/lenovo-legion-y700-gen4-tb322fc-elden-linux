# Limbus Company（安卓版）在 droidloom 下启动即被 AppSealing 杀掉 —— 定因与通路（2026-11-29）

> 触发：用户「limbus 的安卓版启动」。现场 = 设备 `cell u1001` 已 ready、`droidloomctl launch` 返回成功，但进程 0.1–0.2 s 内消失。
> 取证件：`reports/artifacts/limbus-20261129/logcat-full.txt`（103 行，`droidloomctl logs com.ProjectMoon.LimbusCompany`）、`props.txt`（getprop 快照）。

## 1. 结论（一句话）

**不是 Unity / GPU / 输入 / 窗口问题，是应用自带反作弊 SDK `AppSealing 2.35.1.0`（`libcovault-appsec.so`）的模拟器检测主动 kill 进程**；
SDK 字符串表里直接有 `Emulator_Detection` / `Emulator_ProductName` / `Emulator_Version` + 多语言提示「Launching the APP on Android emulator is not allowed. The APP will be closed.」⇒ **命中面 = 模拟器检测**；
本机 `ro.product.name` / `ro.build.flavor` / `ro.build.fingerprint`（= image 血统属性）**正是 Cuttlefish 产品名** `ro.product.name` / `ro.build.flavor` / `ro.build.fingerprint` 全为 **`aosp_cf_arm64_only_phone`**（AOSP Cuttlefish 产品名），
且 `ro.boot.flash.locked` / `ro.boot.vbmeta.device_state` 为空。**该可疑面尚未做对照实验证伪**（需要 image 侧改 prop，见 §5）。

## 2. 直接证据（可复跑）

| 项 | 实测 | 命令 |
|---|---|---|
| 启动返回 | `launched com.ProjectMoon.LimbusCompany  object=1795922438724943939 composer_display=2 android_display=0 task=85` | `droidloomctl launch com.ProjectMoon.LimbusCompany` |
| AppSealing 主动杀 | `11-29 03:30:18.612  2411  2435 E AppSealing: !!!!!!!!!!! Kill Process ..........................[20059]` | `droidloomctl logs com.ProjectMoon.LimbusCompany \| grep AppSealing` |
| 第二次同样 | `03:31:11.138  E AppSealing: Kill Process [20059]` | 同上 |
| 退出原因 | `reason=2 (SIGNALED) subreason=0 status=14`（= SIGALRM），`importance=100 → empty` | `droidloomctl crashes com.ProjectMoon.LimbusCompany` |
| SDK 版本 | `AppSealing: BUILD VERSION : 2.35.1.0 / DATE : Sep 22 2025`；`Initiate AppSealing Security : ARM64 (Core Version = C220605-002)`；加载 `libcovault-appsec.so` | 同上 logcat |
| 启动时 SDK 在做什么 | 同一时刻 `SessionsDependencies/Firebase/Crashlytics` 初始化、`GooglePlayServicesUtil: requires the Google Play Store, but it is missing`、`DynamiteModule: Invalid GmsCore APK`、网络解析失败 | 同上 |

**旁证（同一 cell 其它路径正常）**：`droidloomctl status` = `Android is ready`；`adb devices` 在线；`droidloomctl applications` 列出 6 个应用；Firefox/宿主桌面正常截图（`grim` 1904×3042）。⇒ 排除「cell 坏了 / 窗口不来 / GPU 不通」。

## 2.1 `libcovault-appsec.so` 字符串级证据（父代理主机侧抽取，零成本）

```
$ unzip -o -q ~/apk-20261125/limbus/split_config.arm64_v8a.apk lib/arm64-v8a/libcovault-appsec.so   # 1 774 064 B
$ strings -n 6 libcovault-appsec.so | grep -iE 'emulator|usb debug'
Emulator_Detection
Emulator_ProductName
Emulator_Version
EMULATOR_DETECTION_MSG
EMULATOR_PRODUCT_NAME
EMULATOR_VERSION
Launching the APP on Android emulator is not allowed. The APP will be closed.
Die Nutzung dieser App auf einem Emulator ist gesperrt.        # 德语
Kami mendeteksi adanya mode USB Debugging yang aktif. ...      # 印尼语：USB 调试检测
[CHILD] ######## DFC Debug ................... %d             # DFC = 调试器/反调试线程线索
```

其它相关字符串：`/proc/%d/cmdline`、`/proc/%d/maps`、`/proc/self/maps`、`/proc/self/task`、`/system/bin/`、`ro.build.version.sdk=`、`generic`
⇒ 检测面至少三条：① **模拟器（product name / version）**、② **USB 调试**、③ **进程 maps/线程（hook/调试器）**。
**重要**：SDK 内部没有 `cuttlefish`/`goldfish` 明文 ⇒ 名字比对可能在加密表或 Java/dex 侧；但 `Emulator_ProductName` 这个按键名本身说明它读的**就是 product name**，而本机该值 = `aosp_cf_arm64_only_phone`。

## 3. 判定面：已排除 vs 高度可疑

| 面 | 现值 | 判断 |
|---|---|---|
| root | 无 `su`（`/system/xbin/su`、`/system/bin/su` 均不存在；`which su` 空） | **排除** |
| debuggable | `ro.debuggable=0`、`ro.build.type=user`、`ro.build.tags=release-keys` | **排除** |
| 模拟器设备节点 | `/dev/goldfish_pipe`、`/dev/qemu_pipe`、`/dev/goldfish_sync` 均不存在 | **排除**（不是真模拟器） |
| AVB / verity | `ro.boot.verifiedbootstate=green`、`ro.boot.veritymode=enforcing` | 基本排除 |
| **产品血统** | `ro.product.name=aosp_cf_arm64_only_phone`、`ro.build.flavor=aosp_cf_arm64_only_phone-user`、`ro.build.fingerprint=Lenovo/aosp_cf_arm64_only_phone/droidloom:17/CP2A.260605.016/15885347:user/release-keys` | **高度可疑**：`aosp_cf_*` 是 Cuttlefish 官方产品名，AppSealing 这类 SDK 的常见启发式就是查 prop/fingerprint 里的 cuttlefish/goldfish/ranchu/aosp_cf |
| 启动完整度 | `ro.boot.flash.locked=`（空）、`ro.boot.vbmeta.device_state=`（空） | 可疑（真机通常 `1`/`locked`） |
| 包来源/签名 | 官方 Play 包（versionCode 487 / 1.118.0，2026-11-26 装） | 不是签名问题 |

> 判定纪律：以上「高度可疑」**未证伪**（要做一次改 prop 的对照实验才能定案），不写成「已定因」。

## 4. image 侧事实（改造点定位）

`build/droidloom-52-src/android/manifest/source-lock.json`：
```
"target": "aosp_cf_arm64_only_phone-userdebug",
"artifact_page_url": "https://ci.android.com/builds/submitted/15885347/aosp_cf_arm64_only_phone-userdebug/latest/aosp_cf_arm64_only_phone-img-15885347.zip"
```
即 droidloom 的 Android 侧直接消费 **AOSP Cuttlefish 官方镜像**（build 15885347），droidloom 只在外面套了 `ro.hardware=droidloom` 与 `ro.product.brand/manufacturer=Lenovo`，**`product.name` / `build.flavor` / `fingerprint` 三处仍留 `aosp_cf`**。
⇒ 改造点在 `device/generic/cuttlefish` 派生的 product 定义（或 image 打包时的 prop overlay），范围 = 重编 image（不是改 APK、不是改内核）。

## 5. 三条解法与成本（未执行；按 §7 口径这是「上游/本项目能力缺口」候选）

| 路线 | 做法 | 成本/风险 | 判据 |
|---|---|---|---|
| **A（推荐先试）** | 重编 Android image，把 `ro.product.name/flavor/fingerprint/device` 改成真机等价（如 `elden` / `TB322FC`），同时补 `ro.boot.flash.locked=1`、`ro.boot.vbmeta.device_state=locked` | 一次 image 重编 + 烧写；**不影响内核**；风险 = droidloom 的 cell 配置/兼容层可能按 name 做匹配（要先 grep droidloom 源码有无按 `aosp_cf` 分支） | `launch` 后 **0 条** `E AppSealing: Kill Process`；进程存活 >60 s；`grim` 出现游戏画面 |
| **B（低成本验伪）** | 运行时改 prop：user build 的 `ro.*` 只读；若 droidloom 提供 prop overlay / `resetprop` 一类的注入点（`/vendor/build.prop` 只读 ⇒ 需 root 或重编） | 需 root 或 image 改动；**验伪价值高**（一次改动即可确认是否 `aosp_cf` 命中） | 同上，且对照：只改 `ro.debuggable` 一类无效项应**不**通过（阴性对照） |
| **C（纯取证）** | 逆向 `libcovault-appsec.so` 的检测字符串表（`strings`/`objdump`），列出它读哪些 prop/文件 | 只出清单，不解功能；对后续所有 AppSealing 系游戏都通用 | 产出「检测项清单」+ 每项现值 |

**建议顺序**：C（主机侧 `strings` 先看，零成本）→ B/A（一次 image 改动把「可伪装的属性」全改真机值）→ 复测。
**注意**：AppSealing 还有 native 层（`libcovault-appsec.so`）可能检测 `/proc/self/maps` 里的 hook、ptrace、以及 droidloom 的 binder 代理特征 —— 即便 prop 全改真机值也不保证通过，需实测。

## 6. 对 G2 的意义（风控/完整性等级）

- 这是本项目**第一条真实商业反作弊样本**（此前 C3 只测 Play Integrity 三档）。
- 现状口径：**AppSealing 级（Limbus 这类韩国手游常用）= 在 droidloom 现形态下不通过（启动即 kill）**，与 PI 不通过同属 G2 §6 的「风控等级」维度。
- 已喂给 C9 打分表（`TASKS/G2.md` C9 行）；不作为独立分母行（C9 本就覆盖该类用例）。

## 7. 未闭环 / 诚实边界

1. `aosp_cf_arm64_only_phone` 是否**就是**命中项 —— 有 SDK 字符串级间接支持（`Emulator_ProductName`）但**仍未做改 prop 的对照实验**，故不写「已定案」。
2. ~~未做 strings~~ **已做（§2.1）**：模拟器检测 + USB 调试检测 + /proc maps 检测三条面；**名字比对表未解**（无 `cuttlefish` 明文，可能在加密表/dex）。
3. 未测「其它 AppSealing 游戏」是否同样（样本 1）。
4. 未验证「换真机 fingerprint 后 Unity 能否起来」（Unity 1.34 GB asset 首启耗时、且需要网络下载资源；网络现状 = Firefox 报「须先登录此网络」⇒ **可能有第二个阻塞（网络认证）**，需先解决网络再判游戏本身）。
