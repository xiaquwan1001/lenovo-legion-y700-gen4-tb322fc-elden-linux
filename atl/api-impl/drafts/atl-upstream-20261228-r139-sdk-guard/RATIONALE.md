# RATIONALE — r74/0002 guarded `RESOURCES_SDK_INT` + `--sdk-int` branch fix（**备料 / 零外发**）

> 性质：r139 本地交付补丁（`atl/api-impl/patches/atl-r74-20261210/0002-resources-sdk-from-targetSdk.patch`）
> 的变更理由、前后判据与证据汇总，供 #131 后续 MR 使用。**未外发**（未 push / 未建改 MR / 未评论 / 未发邮件）。
> host-only（vscreen headless `lob-remake`），**未上机**（宿主 x86-64 实测）。

## 1. 背景

- `Build.VERSION` 静态块把 `RESOURCES_SDK_INT` 设为 `SDK_INT`（= APK `minSdkVersion`，最低 GINGERBREAD）。
  `AssetManager` 将其作为资源表 `sdkVersion`，因此 `-vNN` 资源只在 `sdkVersion >= NN` 时匹配；
  minSdk 21 的 APK 的 `drawable-v24/` 永远匹配不到（`Resources$NotFoundException`）。
- r74/0002 原形态（r138 并回）在无 `Build.VERSION.SDK_INT` 属性时把 `RESOURCES_SDK_INT` 抬到
  `max(minSdk, parseTargetSdkInt())`，修好 flower_finder 的 `-v24` 匹配，但暴露两个缺陷：
  1. **pre-ICS app 回归**：`com.leocardz.multitouch.test_19`（minSdk 7 / targetSdk 20）资源 sdk 从 9 抬到 20 ⇒
     选中旧 appcompat 的 `Theme.Base.AppCompat.Light` **-v14** 变体：该变体只定义 framework attr `0x0101030b`
     （`android:homeAsUpIndicator`），没有 app attr `0x7f010021`，而布局 `abc_action_bar_home.xml` 引用 `?0x7f010021`
     ⇒ `ApplyStyle` 解析 `nullopt`、`value` 保持 `TYPE_ATTRIBUTE` ⇒ `TypedArray.getDrawable` 抛
     `UnsupportedOperationException` ⇒ SIGABRT（`service=4 signal=1 atl_rc=134`）。
     ATL 的解析路径与 AOSP 5+ 逐段一致（见 triage §1.3），不是 ATL 解析器 bug。
  2. **`--sdk-int N` 路径撕裂**：原 0002 只在 else-if 分支给 `resourcesSdkTmp` 赋值；`-DBuild.VERSION.SDK_INT=N`
     路径 `SDK_INT=N` 而 `RESOURCES_SDK_INT` 落回初始值 `GINGERBREAD`(9)（实测 `--sdk-int 20` 时
     multitouch 得 `4-framework/java_class`：`NoSuchMethodError: ActionBar.setHomeButtonEnabled(Z)V`）。

## 2. 变更（两处，仅 `Build.java` 内 guarded 化；`EarlyPackageParser` 仍保留 `parseTargetSdkInt()`）

1. `int resourcesSdkTmp = SDK_INT_tmp;` 并在 `SDK_INT_str != null` 分支同步 `resourcesSdkTmp = SDK_INT_tmp;`
   ⇒ `--sdk-int N` 时 `RESOURCES_SDK_INT == SDK_INT == N`（修缺陷 2）。
2. 资源 sdk 抬升加 guard：`if (SDK_INT_tmp >= Build.VERSION_CODES.ICE_CREAM_SANDWICH)` 才取
   `max(SDK_INT_tmp, parseTargetSdkInt(...))`，否则 `resourcesSdkTmp = SDK_INT_tmp;`（修缺陷 1）。

**为什么阈值是 minSdk ≥ 14（ICS）**：旧版 appcompat 的 `-v14` 主题覆写把 app 命名空间 attr 换成 framework attr，
这类形态出现在声明支持 pre-ICS（minSdk < 14）的旧 app；而 minSdk ≥ 14 的 app 在每台其声称支持的设备上本来就跑
v14+ 资源集，抬到 targetSdk 不引入新的主题变体风险；同时 pre-ICS app 下 `RESOURCES_SDK_INT` 与 `SDK_INT` 保持
相等，消除 `Build.java:150` 警告的那种撕裂。无 `minSdkVersion` 字段的 APK（如 `glmark2.apk`）按
`EarlyPackageParser.parseMinSdkInt` 缺省 9 走 pre-ICS 档（资源 sdk = 9）。

## 3. 前后判据与实测读数（host-only）

### 3.1 `--sdk-int` 探针（`atl/api-impl/scripts/atl-sdk-int-probe.sh --check`）

探针 APK：minSdk=14 / targetSdk=29，反射读 `Build.VERSION.{SDK_INT,RESOURCES_SDK_INT}`。
`--check --prefix r139/prefix-cumulative --baseline r138/prefix-cumulative` 读数（4/4 PASS，FAIL=0）：

| 臂 | 判据 | 实测 |
|---|---|---|
| guarded default（无属性） | `14/29` | **`14/29`** |
| guarded `--sdk-int 20` | `20/20` | **`20/20`** |
| guarded `--sdk-int 9` | `9/9` | **`9/9`** |
| unguarded r138 基线 `--sdk-int 20`（对照） | `20/9`（旧撕裂） | **`20/9`** |

证据：`device/out/atl-sdkint-probe-20261228/check.log`（运行产物）；探针源码
`atl/api-impl/probes/atl-sdk-int/`。

### 3.2 16 枚语料全量复跑（r139 前缀）

见 `atl/reports/atl-sdk-guard-r139-20261228.md` §3（16 行 matrix 与逐枚归因）；strict 口径
`attribution=ran_ok 且 signal=0`。

## 4. 已知边界 / 未证实

- 阈值 `minSdk >= 14` 是启发式；minSdk ≥ 14 但同样丢 app-namespace attr 的 app 仍会崩（当前语料无此类）。
- 无 `minSdkVersion` 字段的 APK 走缺省 9 的 pre-ICS 档（`glmark2.apk` 实测见报告 §3；是否影响结果以实测为准）。
- 上游 #131（本变更方向的来源 issue）**未获维护者回复（0 评论）⇒ 方向未证实**；若维护者选择
  「跟 SDK_INT」或「平台常量」，应撤回 0002 而非采用本形态。
- **未上机**：全部读数来自宿主 x86-64 + vscreen headless `lob-remake`；真机（Android 4.4 / 5+）行为未证实。

## 5. 证据指针

- 取舍 triage（机制 + 方案枚举）：`atl/reports/atl-r74-0002-triage-20261228.md`
- r138 审计/基线 matrix：`atl/reports/atl-gap-audit-r138-20261228.md` §4
- r139 落地报告：`atl/reports/atl-sdk-guard-r139-20261228.md`
- 原型 A/B 判据：`atl/reports/artifacts/atl-r74-0002-triage-20261228/verdicts-ab-prototype.txt`
- 上游 #131 草案/发送记录：`atl/runtime/drafts/atl-resources-sdk-issue-20261220/{DRAFT.md,SENT.md}`
- 综合补丁：`upstream-master-sdk-guard.patch`（本目录）；guard-only 增量：`delta-vs-r138-unguarded.patch`
