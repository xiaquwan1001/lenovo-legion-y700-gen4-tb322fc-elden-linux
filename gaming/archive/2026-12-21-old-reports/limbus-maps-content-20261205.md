# T57 R2 — limbus `/proc/<pid>/maps` 内容面取证（第二十三轮 lane a，零改动只读）

> 账 = `.pi/plans/2026-12-05-第二十三轮-maps内容面-N5-gmu-ATL音频-上游落点审计/`（PLAN §2-a）。
> 设备锁：`scripts/lib-device-lock.sh` `device_lock_acquire`（`LOCK_WAIT=1800`），整笔持锁窗 **2026-12-05 19:29:19–19:30:19 CST**；
> 入口 = `ssh elden` / `ssh elden-root` → `adb -s 10.177.0.2:5555`（全程带 `-s`；`MDX5T…` 未触碰）。
> **本轮只读**：零分区/零槽位写入、不 `pm clear`、不重装、无单变量实测（见 §4）。
> 收尾：cell 回 `Android is ready`（`final-cell-status.txt`），设备锁释放，marker `/tmp/elden-r23-laneA.done` 已 touch（19:30:19）。

## 1. 抓取方法（零改动）

表格侧 POSIX sh 轮询脚本（`run-capture.sh` 内嵌，落 `/tmp/r23-capture.sh`）：launch 前 nohup 先起，
以 `/proc/uptime` 计 10 s，轮询 `/proc/[0-9]*`，凡 `comm` 含 `Limbus` 的进程**首次见到即**抓
`/proc/<pid>/maps` 全文 + `/proc/<pid>/smaps` 全文 + 抓取时刻（`/proc/uptime` 秒）。
launch = `ssh elden droidloomctl launch com.ProjectMoon.LimbusCompany`，连抓 **3 个代次**。

| 代次 | 主进程 pid | fork 子 pid | maps 行数 | `grep -c droidloom` | kill 计数 | `.hkr` |
|---|---|---|---|---|---|---|
| gen1 | 914695 | 914872 | 3449 / 3315 | 0 / 0 | 2 | Root_Detection=1 / 20059 / hackTime 79 ms |
| gen2 | 933770 | 933954 | 3197 / 3160 | 0 / 0 | 1 | 同上（报告文件同 gen1 时间戳） |
| gen3 | 954956 | 955136 | 3243 / 3206 | 0 / 0 | 3 | 同上 |

抓取时序：脚本先起、launch 后首见即抓（轮询粒度 <0.1 s，全部在 SIGALRM +3.13 s 死亡窗口**内**），
基线 `Root_Detection=1`/`ErrCode 20059`/kill 计数 2/存活 ~4 s 与 T57 记载一致（`baseline-hkr.txt`、`gen*-launch.txt`）。
原件 sha = `maps-sha.txt`（3 份主进程全文互异：f7b03d7f… / 3b7a11ed… / a3c435ee…）。

## 2. 三面对账

### ① uprobe 属性读集（`out/limbus-howto-20261205/uprobe-props.txt`）
Thread-3 固定读 6 `ro.*` + 7 非 ro 键（su_daemon/daemonsu/supolicy 均空）——全部与 maps 文本**正交**：
属性走 `/dev/__properties__` 共享映射（maps 里可见 `u:object_r:build_prop:s0` 等 r--s 条目），
maps 只提供「哪些 area 被映射」，不提供键值。属性面已由 19–22 轮单变量全阴性结案。

### ② 静态检测清单（`out/limbus-howto-20261205/appsealing-strings.txt`）
明文残留相关条目：`ptrace`(0x3dbe)、`/proc/self/maps`(0x14ce68)、`/proc/%d/maps`(0x155ac8)、
`/system/build.prop`(0x14d078)、`.maps`/`{"maps":[`/`maps`(0x154xxx)、`%s/sealed%d.obk|ovk`、`sealed%d.dex`。
⇒ 引擎确实持有「读 maps」的字符串资源，但**何时读、读后匹配什么**运行时解密，静态面不可知。

### ③ 本轮 maps 全文可疑条目扫描（命令 + 读数）
```sh
cd out/limbus-maps-r23-20261205
for pat in droidloom Droidloom /home/ /root/ /usr/lib /system/xbin cuttlefish vsoc aosp_cf magisk; do
  printf '%-12s: ' "$pat"; grep -h -- "$pat" gen1-maps-914695.txt gen2-maps-933770.txt gen3-maps-954956.txt | wc -l; done
```
读数（3 份主进程全文合计）：

| 模式 | 命中 | 说明 |
|---|---|---|
| `droidloom`（小写） | **0** | 与第十八轮 `grep -c droidloom`=0 一致（该 grep 是小写敏感，见下） |
| `Droidloom`（大写 D） | **9 行 / 3 条唯一路径** | **本轮新事实，品牌串泄漏** |
| `/home/`、`/root/`、`/usr/lib` | 0 | 宿主路径无泄漏 |
| `/system/xbin` | 0 | R1 后口径一致 |
| `cuttlefish`/`vsoc`/`aosp_cf`/`magisk` | 0 | 无 |

**9 行 Droidloom 原文（gen1 主进程 914695，3 代 × 主/子进程 6 份全文全部同样命中）**：
```
ffffb7200000-ffffb7201000 r--s 00000000 07:03 235      /vendor/overlay/DroidloomFrameworkDisplayOverlay.apk
ffffb7201000-ffffb7202000 r--s 00002000 07:03 235      /vendor/overlay/DroidloomFrameworkDisplayOverlay.apk
ffffb7273000-ffffb7274000 r--s 00000000 103:01 1705511 /data/resource-cache/vendor@overlay@DroidloomFrameworkDisplayOverlay.apk@idmap
```
即 framework display overlay 的 apk + idmap 以**文件路径含品牌串**的形态被 map 进 app（r--s，只读共享）。
其余可疑类别：非常见 mount 路径无（maps 只列映射文件，mount 面属 `/proc/self/mounts`，R1 已否证）；
可写系统分区映射 = 0（`grep -hE '^.{18}..w' … | grep -E '/(system|vendor|product|apex)/'` = 0 行）；
smaps 路径集与 maps 差集仅 2 个良性 apk（HealthConnect/QuickSearchBox，抓取间隙新映射，无品牌串）。
libbinder.so 每 app 必映射（4 段）——其**内容**含 `DROIDLOOM_CELL`（第 21 轮已判该面不可用等长替换法测）。

## 3. 判定：**不可判定（内容面），且须按下列推理边界陈述**

- **能定的**：maps **路径文本**里没有 `droidloom` 小写、宿主路径、`/system/xbin`、cuttlefish 串；
  但**有** 3 条 `Droidloom*` overlay 路径泄漏（本轮新发现，第十八轮的小写 grep 口径漏掉了它）。
- **推理边界（不得过度推断）**：
  ① 「maps 里没有某串」**不足以**说明 AppSealing 没看 maps——它读取后可能只解析 mount 属性/permission flags
  （`r--s`/`r-xp`/inode 设备号）而非路径文本，读什么匹配什么是运行时解密的，静态与抓取都看不到；
  ② 反之，「maps 里存在 Droidloom 串」也**不足以**定罪——它可能整代未进入判定匹配集，或匹配大小写不同；
  ③ 既有 **R1（mounts 文本 93→31 后仍 kill，2026-11-30 阴性）**约束结论：与 maps 同属「文本匹配」家族的
  mounts 已被否证 ⇒ 若引擎做的是**路径文本匹配**，maps 面大概率同样阴性；因此剩余可区分假设收窄为
  「属性/flags 级检查」或「非 maps 通道」（未观测 syscall / 内存内容签名，R5/R4，均**未验证**、不承诺）。
- 结论措辞：**maps 内容是否为判据 = 不可判定**；「maps 基本干净 + R1 阴性」只能把该面排到低优先，
  不能写成「不是判据」。

## 4. 单变量实测：**本轮只读，未做**

最接近零改动可测的候选 = §2③ 的 3 条 `DroidloomFrameworkDisplayOverlay` 路径（必然出现、可脱敏）。
但它落在 **vendor 分区文件 + /data/resource-cache idmap**，脱敏需改 vendor 侧文件或加 bind override
并重启 cell —— 既超「零分区写入」硬线，又可能影响 display/composer 启动链（第 21 轮 libbinder 前车之鉴），
且 lane b 在等本 marker。故**本轮只读**，该候选已登记为下一轮首选单变量（前置门 `resolve-activity`
→ 脱敏 → `.hkr` Root_Detection/kill/存活三判据 → 阴性对照 → 回滚写 sha）。

## 5. 证据清单（`out/limbus-maps-r23-20261205/`，41 件）

`run-capture.sh`（驱动脚本）、`maps-sha.txt`、`baseline-hkr.txt`/`baseline-count.txt`、
`gen{1,2,3}-launch.txt`/`-hkr.txt`/`-logcat-appsealing.txt`、
**6 份 maps 全文 + 6 份 smaps 全文**（3 代 × 主/子）、`gen*-capture-time-*.txt`、`final-cell-status.txt`。

## 6. gate 输出

```
$ bash .pi/plans/2026-12-05-第二十三轮-.../gate.sh --lane a
== lane a ==
  ok:   A1 报告契约（maps/对账/边界/判定/锁/只读）
  ok:   A2 maps 原件 12 件（≥2：主进程 + 子进程或两轮）
  ok:   A3 证据件 41（≥5）
  ok:   A4 未下武断结论
  ok:   A5 未声称通过
  ok:   A6 marker /tmp/elden-r23-laneA.done 在位
  ok:   X 阴性对照（a）：桩报告判红
== gate rc=0 ==
```
