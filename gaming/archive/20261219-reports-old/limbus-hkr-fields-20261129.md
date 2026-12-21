# Limbus AppSealing 取证字段考古 + 宿主 bind-mount 分类（2026-11-29，G lane 只读）

> 本轮**纯只读**：只 scp 拷贝 `.sealing_reports` 到 `/tmp/limbus-hkr/`、`adb shell cat /proc/self/mountinfo`、宿主 `cat /proc/self/mountinfo`。未 launch、未改 cell 任何状态。样本 = 既有 81 个文件（11-26 起），含 24 份 `.hkr`（23 份完整报告 + 1 份 `.so.hkr`）、23 份 `.str`、33 份 `.ro`。
> 输入报告：`limbus-appsealing-20261129.md` §9、`limbus-logo-exit-20261129.md`、`limbus-selinux-enforcing-20261129.md`、`TASKS/NEXT.md` T57。

## 1. 任务 A：`.hkr` 字段级清单

### 1.1 格式勘误
分隔符是**两层**：记录内键值对用 `$%^`（key/value），对之间用 `|*|`。历史报告只提 `$%^`，解析时会把下一键粘到上一 value（本轮首版统计即踩此坑，已按双分隔符重解）。

### 1.2 字段全集（23 键，跨全部 80 份单文件报告一致）

| # | 字段 | 取值分布（跨全部样本） | 备注 |
|---|---|---|---|
| 1 | createdTime | 每文件不同（启动时刻） | |
| 2 | GUID | 每文件不同（运行 UUID） | |
| 3 | SealingID | **恒定** `D7B61EFA-32B7-5370-80C3-39C55F926BEB` | 装机级指纹 |
| 4 | COREVERSION | 恒 `2.35.1.0` | |
| 5 | PACKAGENAME | 恒 `com.ProjectMoon.LimbusCompany` | |
| 6 | **Root_Detection** | `.hkr` 23/23 = **1**；`.str`/`.ro` 全空 | **唯一命中项** |
| 7 | Emulator_Detection | 全部空（46+ 次） | |
| 8 | Emulator_ProductName | 全部空 | |
| 9 | Emulator_Version | 全部空 | |
| 10 | HOUDINI_SYSTEM | 全部空 | |
| 11 | KERNEL_VER | `7.3.1-debug-vk189-suspend-g4da9a8b69fc8-dirty`（60 次）/ `...-00005-g4bdf1711b5c0`（9 次） | **宿主内核版本串泄漏进 cell 取证文件** |
| 12 | reporter | 恒 `AOS` | |
| 13 | has_as_webview | 恒 `NO` | |
| 14 | has_as_react_native | 恒 `NATIVE_AOS` | |
| 15 | service_version | 恒 `2.35.1.0` | |
| 16 | WIFI_SECURITY_PROTOCOL | 恒 `sealing option disabled` | |
| 17 | dexLoadedTimeFromLaunch | 恒 `0` | |
| 18 | mode | 恒 `R` | |
| 19 | Target | 恒 `SVC` | |
| 20 | ErrCode | `.str`=`-1`（LAUNCH 时刻未判定）；`.ro`=`20061`（次要错误）；`.hkr`=**`20059`**（=root 拒绝） | |
| 21 | msg | `.str`=`/#@!/LAUNCH`；`.ro`=`/#@!/Error - -3 / 0`；`.hkr`=`[20059] Launching the App on rooting device is not allowed. The APP will be closed./#@!/-1 / 0` | 判定理由文本 |
| 22 | hackingDetectedTimeFromLaunch | `.hkr` 43–86 ms；`.ro` 33–41 ms；`.str` 无此键 | 判定耗时，非证据内容 |
| 23 | instruction_set | **全部空**（尾字段） | |

**重点核查结论（T57 问题）**：
- **没有任何 mount / 기기 / device / mounts / bind 相关键**。字段全集就上面 23 个，`Root_Detection` 之外无 `Suspicious_*` / `Detect_*` / `Frida` / `Xposed` / `Integrity` 类键——本版本 SDK 的完整检测表只落这 5 个检测位（Root/Emulator×3/Houdini），且 4 个全空。
- **没有 hash / 包指纹**：文件里只有 GUID（每次运行随机）、SealingID（装机恒定 UUID）、createdTime（明文时间戳）。无 APK/分区哈希。
- 判定证据**不在 `.hkr` 里**：SDK 只把「结论」写盘，把「依据」（读了哪个文件/挂载表/prop）留在内存 ⇒ 字段考古到此为止，下一步只能 strace（见 §4）。

### 1.3 差集：`.str`（LAUNCH 时刻，未判定）vs `.hkr`（已判 root）

「42 次 `Emulator_Detection = ` 空」实为 `.str`+`.ro` 文件里的同名空键（非 42 份独立检测样本）；真正的差集在**同一次启动的 `.str` → `.hkr`**：

| 键 | `.str`（未判定） | `.hkr`（判 root 后） |
|---|---|---|
| Root_Detection | 空 | **1** |
| ErrCode | -1 | **20059** |
| msg | `/#@!/LAUNCH` | **20059 拒绝文案** |
| hackingDetectedTimeFromLaunch | （无此键） | 43–86 |
| 其余 19 键 | 相同（含 KERNEL_VER/GUID 除外） | 相同 |

⇒ **只在「被判 root」样本里非空的键 = 恰好这 4 个，且全是结论位，无一条携带「为什么」**。历史 14 份完整 `.hkr` 逐字相同（除 KERNEL_VER 随内核版本变过一次、时间戳/GUID）——判定稳定复现，不存在偶发检测面。

### 1.4 附带发现
- `.so.hkr`（1 份，89–164 B）= 精简版：`GUID|ErrCode=20059|msg`，与 `.hkr` 结论一致。
- 89 B 的 `.ro` = `GUID|ErrCode=20061|msg=Error - -3 / 0`，是启动早期一次失败上报，与 root 判定无关（11-26 起每次启动都有一条）。

## 2. 任务 B：宿主 bind-mount 分类（cell 视角）

### 2.1 计数勘误
历史口径「171 条 droidloom bind-mount」= `grep -c droidloom` 命中数（旧 artifact 326 行里 171 行含字符串 "droidloom"），不是 bind-mount 总数。本轮实拍 327 行，含 "droidloom" 172 行，构成如下：

| 类 | 来源 | 条数 | rw/ro | 说明 |
|---|---|---|---|---|
| **A. droidloom runtime 文件覆盖** | `/usr/lib/droidloom/runtime/...` → `/system/*`、`/vendor/*`、`/apex/com.android.tethering|virt`、`/droidloom/*` | **62** | 全 ro | bind 覆盖 `/system/bin/init`、`libEGL*`、`libbinder.so`、`services.jar`、`SystemUI.apk`、`/system/xbin`（内容只剩一个 README）、`/vendor/build.prop`、Mesa/GLES 桥等 |
| **B. 宿主 sysfs 桥** | 源设备 `droidloom-u1001`（宿主 /sys） | **61** | 全 ro | 40 条 `pmic-glink` power_supply 单文件桥、19 条 CPU topology/cpufreq 桥（cpuinfo_max_freq×8、cpu_capacity×8、present/possible/online、block） |
| **C. cell 数据挂载** | `/var/lib/droidloom/users/1001/data/...`（`/dev/sda17`） | **21** | rw | `/data`、`/data_mirror/*`×7、media/obb/Android-data×8、`/metadata`、`/data/user/0` |
| **D. droidloom 配置/socket（tmpfs 单文件 bind）** | `/droidloom/cells/u1001/*`、`/droidloom/*.sock` | **26** | 13 socket rw + 13 配置 ro | 4 份 `build.prop` 覆盖（`/system`、`/product/etc`×3、`/vendor/build.prop`）、`/proc/cmdline`、sysctl×2、`init.rc`、`task_profiles.json`、`adb_keys` + 13 条 host 桥 socket |
| **E. droidloom APEX** | `/` → `/apex/com.android.hardware.audio.droidloom[@1]` | 2 | ro | |
| 其余 | cell 内部标准 Android 挂载（erofs 分区 from loop0、tmpfs、proc、sysfs 等） | ~215 | — | 与普通 AOSP 一致 |

（62+61+21+26+2 = 172 ✓）

**对 AppSealing 关注面的映射**：
- `/system` 异常挂载：A 类 62 条全部落在 `/system`、`/vendor`、`/apex`、`/product` 上——`/system/xbin` 被换成只剩 README 的目录是最醒目的「系统被改写」痕迹（虽然 `/system/xbin/su`、`/system/bin/su` 确实不存在，`which su` 空）。
- `/data` 异常：C 类的 `/data` 是宿主目录 idmap 挂载，`/data_mirror` 布局与真机 FUSE 布局不同。
- 宿主路径泄漏：`/proc/self/mountinfo` 在 cell 内**可读**（adb shell 直接 cat 到了），源路径 `/usr/lib/droidloom`、`/dev/sda17`、`/var/lib/droidloom/users/1001/...`、`/home/xuqianhui1001/下载`（→`/data/media/0/Download`，10 条）全是明文宿主路径——**任何 app open `/proc/self/mountinfo` 都能一眼看出这不是真机**。

## 3. 「只去掉某一类最可能改变 `Root_Detection`」候选（≤3）

1. **A 类 runtime 覆盖（62 条）** —— 判据：AppSealing 判定在 +0.15 s 内完成，这种速度只能来自文件级检查（open/stat `/system/*`、读 mountinfo）；`.hkr` 无 mount 键但**被检查对象就是这批 bind 覆盖的系统文件**，尤其 `/system/xbin`（bind 后内容=1 个 README，是明晃晃的「系统被定制」标记）、`/system/etc/vintf/compatibility_matrix.device.xml`、`/system/bin/init`。风险：**高**——A 类里混着 libEGL/libbinder/surfaceflinger/init 等图形与生命周期命脉，全去 = cell 起不来；只能**单变量剔除非命脉子集**（xbin、vintf、product app 覆盖），需改 cell file-overrides + 重启（设备写动作，须父代理批准）。
2. **C 类 `/data` + `/data_mirror`（21 条）** —— 判据：`/data` 直接 idmap 自宿主目录，`/data_mirror/*` 的镜像布局是容器特征；父代理已单测 `/data/adb` 目录（无效），但这批挂载的整体形态（含 10 条 `/home/xuqianhui1001/*` → `/data/media/0/*`）仍暴露。风险：**高**——动 `/data` 挂载 = 应用数据全失联，必须整类一起按 droidloom 设计处理，不能手摘。
3. **D 类 build.prop/配置覆盖（13 条 ro 部分）** —— 判据：`/system/build.prop`、`/vendor/build.prop` 等是 tmpfs 单文件 bind，与所在分区的 st_dev 不一致，`stat` 一比即知被改；prop-experiment 已证 prop **值**伪装无效，但「prop 文件是 bind 注入的」这个**形态**未单测。风险：**中**——去掉 prop 覆盖会露出 image 原始 `aosp_cf` 值（更糟），需先备好替代 prop 集再动。

> B 类（sysfs 桥，61 条）与 13 条 socket 不列候选：电池/CPU/输入桥是 droidloom 功能面，AppSealing 的 root 检测不查电源 sysfs；去掉只会坏功能、不碰判据。

## 4. 下一步建议（≤3）

1. **【需父代理批准设备写动作】A 类最小化对照**：在 cell file-overrides 里仅摘除 `/system/xbin`、`/system/etc/vintf/compatibility_matrix.device.xml`、`/system/etc/init/*` 覆盖三类非命脉项 → 重启 cell → launch 一次。判据：`.hkr` `Root_Detection` 变空 / 仍 =1。前置门 = `resolve-activity` 可解析（沿用 prop-experiment 教训）。回滚 = 恢复 overrides 再重启。
2. **strace 拿判据清单（有 root 面即可做，纯取证）**：`strace -f -e trace=openat,stat,access,open` 挂在 app 进程上跑一次，过滤 AppSealing 线程读过的 `/system/*`、`mountinfo`、prop 文件路径——一次性把「它到底查了什么」从猜测变成清单。不改设备状态（只是 attach），建议与 1 合并同轮做。
3. **不再重复 launch 取样**：`.hkr` 23 份逐字一致（除内核串），样本已饱和；在判据未变前任何 launch 都只是新增同值文件，且污染「既有样本」时序。

## 5. 可复跑命令（本轮实跑）

```sh
# ① .hkr 清单（1 条，拷到 /tmp 只读副本）
scp -q elden-root:"/var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports/com_ProjectMoon_LimbusCompany/*" /tmp/limbus-hkr/ && ls /tmp/limbus-hkr | wc -l
# 实跑输出：81

# ② 字段统计（1 条，双分隔符 $%^ / |*|）
cat /tmp/limbus-hkr/*.hkr | tr '|' '\n' | grep -a '\$%\^' | cut -d'$' -f1 | sort | uniq -c | sort -rn | head -30
# 实跑输出（.hkr 23 份完整 + 1 .so.hkr；键计数）：Root_Detection 24（=1 的 23、空的 1 为 .so.hkr 无此键）… 23 键全集见 §1.2
#   差集 1 条：
diff <(cat /tmp/limbus-hkr/2026-11-26AM070631.str | tr '|' '\n') <(cat /tmp/limbus-hkr/2026-11-26AM070631.hkr | tr '|' '\n')
#   实跑输出：仅 Root_Detection / ErrCode(-1→20059) / msg(LAUNCH→20059 文案) / hackingDetectedTimeFromLaunch 四行不同

# ③ mount 计数（1 条）
ssh elden-root 'adb shell cat /proc/self/mountinfo' | tee /tmp/cell-mountinfo-live.txt | awk '($4 ~ /^\/usr\/lib\/droidloom/)+($10=="droidloom-u1001")+($4 ~ /^\/var\/lib\/droidloom/)+($4 ~ /^\/droidloom\//)' | wc -l
# 实跑输出：327 总行；droidloom 相关 172（A=62 B=61 C=21 D=26 E=2）
```

## 6. 诚实边界
- 只读约束下未做任何单变量实验，§3 排序是基于文件检查速度（+0.15 s）与检测面常识的推断，不是实测因果。
- `.hkr` 判定依据不在盘上（§1.2），「A 类是判据」要到做完 §4.1 才能定案。
- 本轮 mountinfo 为 327 行（历史 326），差异未逐行比对（可能为一次新挂载）；172 vs 171 的 +1 与行数 +1 同源，不影响分类结论。
