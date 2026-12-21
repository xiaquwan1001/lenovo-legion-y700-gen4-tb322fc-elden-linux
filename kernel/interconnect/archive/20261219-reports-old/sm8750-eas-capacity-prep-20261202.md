# sm8750 EAS 前置件：`capacity-dmips-mhz` 备料（2026-12-02，只出件）

> 设备 U1（TB322FC / elden，在机内核 `7.3.6-debug-vk189-suspend-ga6726a2def8f`）· 补丁基线 = **pristine `v7.4-rc5`
> `fe6ff8d5d675c`**（本地新建，见 §3.0）· worktree `wt/eas-capacity-20261202`（基于
> `/home/xuqianhui/elden-cache/src/geekidos-linux`）· objdir `/tmp/eas-cap-obj`
> 纪律：**本轮不碰设备、不重启、不刷写、不 kexec、不发邮件、不改 `TASKS/`与`INDEX.md`**；
> 设备侧事实一律引自 `archive/20261219-reports-old/power-thermal-audit-20261202.md`（不重推）；本轮只新增
> `patches/upstream/sm8750-eas-capacity-20261202/`、本报告与系列 README。
> build-slot：`take y700-elden:eas-capacity --jobs 6`（id `114156-1779217-y700-elden_eas-capacity`）。

## 0. 一句话结论

补丁已出（1 枚，`sm8750.dtsi` **+8/−0**，八核各加 `capacity-dmips-mhz = <1024>`），四道门全绿
（apply-check rc=0 / checkpatch `--strict` 0E0W0C / `msg-style-check` GREEN / `CHECK_DTBS=1 W=1` elden dtb
诊断 **1→1 不变**）。取值口径 = **八核同值**（两簇是同一颗 `qcom,oryon` 核，DMIPS/MHz 相同，
算力差由各簇 fmax 折入），按 7.4-rc5 源码推算内核将得到 **cpu0-5 = 884 / cpu6-7 = 1024**
（`any_asym_capacity` 成立 ⇒ `sched_is_eas_possible()` 第一关可过）。
**上机 A/B 未执行**（三条路径 + 判据 + 回滚写在 §4，需批准）。数值出处 = 同族惯例（可判据见 §1.1），
**需上机验证**；若 Dhrystone 显示 prime 簇 DMIPS/MHz 不同，改两族不同值即可（一处改动，§1.3 给了备选数字）。

## 1. 取值依据

### 1.1 上游同代/同族 `capacity-dmips-mhz` 先例（全部取自 `v7.4-rc5`，file:line 已逐条核）

| 文件 | 簇 / 核 | 值 | 值出现的行 | 该簇 fmax（同文件 OPP 表） |
|---|---|---|---|---|
| `sm8550.dtsi` | cpu0-2 · `arm,cortex-a510` | **326** | 79, 112, 140 | 2016000 |
| | cpu3-6 · `arm,cortex-a715`/`a710` | **693** | 168, 196, 224, 252 | 2803200 |
| | cpu7 · `arm,cortex-x3` | **1024** | 280 | 3187200 |
| `sm8650.dtsi` | cpu0-1 · `arm,cortex-a520` | **1024** | 89, 140 | 2265600 |
| | cpu2-6 · `arm,cortex-a720` | **2909** | 174, 217, 260, 303, 346 | 3148800 |
| | cpu7 · `arm,cortex-x4` | **3591** | 389 | 3302400 |
| `monaco.dtsi` | cpu0-1 · `arm,cortex-a78c` | **1946** | 57, 83 | 2112000 |
| | cpu2-3 · `arm,cortex-a78c`（**同核、只 fmax 不同**） | **1946** | 109, 135 | 2361600 |
| | cpu4-7 · `arm,cortex-a55` | **1024** | 161, 187, 213, 239 | 1958400 |
| `milos.dtsi` | cpu0-3 · `arm,cortex-a520` | **1024** | 64, 104, 131, 165 | 2054400 |
| | cpu4-6 / cpu7 · `arm,cortex-a720` | **1670** / **1670** | 192, 226, 260 / 294 | 2707200 / 2918400 |
| `sm8250.dtsi` | cpu0-3 · `qcom,kryo485`（A55） | **448** | 103, 134, 159, 184 | 1804800 |
| | cpu4-6 · `qcom,kryo485`（A77） | **1024** | 209, 234, 259 | 2419200 |
| | cpu7 · `qcom,kryo485`（X1，**同 compatible、只 fmax 不同**） | **1024** | 284 | 3091200 |
| `sc8280xp.dtsi` | cpu0-3 · `arm,cortex-a78c` | **981** | 58, 86, 109, 132 | 2438400 |
| | cpu4-7 · `arm,cortex-x1c` | **1024** | 155, 178, 201, 224 | 2995200 |
| `glymur.dtsi` | cpu0-5 · `qcom,oryon-2-2` | **1024** | 47, 65, 77, 89, 101, 113 | 由 SCMI 固件给（无 DT OPP） |
| | cpu6-17 · `qcom,oryon-2-1` | **1372** | 125, 143, 155, 167, 179, 191, 203, 221, 233, 245, 257, 269 | 同上 |
| **`sm8750.dtsi`** | cpu0-7 · `qcom,oryon` | **无** | — | 3532800 / 4089600（设备实测，见下） |
| `sm8450.dtsi` | cpu0-7 · `qcom,kryo780` | **无**（全无） | — | cpufreq-hw |
| `qcs8550.dtsi` | — | **本地无**，`qcs8550.dtsi:6` `#include "sm8550.dtsi"` ⇒ 继承上表 sm8550 的值 | — | — |
| `x1e80100.dtsi` | 7.4-rc5 里**已改名** `hamoa.dtsi`（`x1e80100-crd.dts:9` 含 `hamoa.dtsi`）；hamoa 八/十二核全 `qcom,oryon`，**无该属性** | — | — | — |
| `kaanapali.dtsi` | cpu0-7 · `qcom,oryon` | **无** | — | — |

**三条判据（从表里读出来的，不是印象）**

1. **值编码的是「核」，不是频率**：同一 `compatible` 出现在两个不同频率的域里时，值**相同**
   （`monaco` a78c 1946 @2112/2361；`sm8250` kryo485 1024 @2419/3091；`milos` a720 1670 @2707/2918）。
   频率差由内核乘进去（§1.2 规则一），不需要在 DT 里重复表达。
2. **只有在核不同时才改值**：`sm8550` 326/693/1024 = a510/a715+x3；`glymur` 1024/1372 配的是
   **两个不同 compatible**（`qcom,oryon-2-2` vs `qcom,oryon-2-1`，`cpus.yaml:227-244` 两者都在列）。
3. **本 SoC 无先例**：`sm8750`、`kaanapali`（同为 `qcom,oryon`）、`hamoa`（x1e80100）**三家都没有**该属性
   ⇒ sm8750 的取值只能按第 1/2 条+同族惯例定，并用上机 A/B 兜底（本件的做法）。

> 注：`glymur` 的 1024/1372 是本轮唯一「同一 Oryon 家族、两簇不同值」的先例，但它用的是**两个 different
> compatible**，等于 DT 自己声明了两种核配置；sm8750 的八核是**一个** compatible，照抄 1372 会在
> review 里被问「凭什么是同一颗核却有不同的 DMIPS/MHz」。故不用（备选数字见 §1.3）。

### 1.2 内核归一化规则（`v7.4-rc5` 源码行号，说明「比例 = 算力比例，绝对值无关」）

| 规则 | 出处（7.4-rc5） | 内容 |
|---|---|---|
| ① 绝对值无关 | `drivers/base/arch_topology.c:241-266` | `raw_capacity[cpu] = <属性值>`；`capacity = raw × capacity_freq_ref`；`capacity_scale = max(所有 cpu 的 raw×ref)`；最终 `capacity = div64_u64(capacity << SCHED_CAPACITY_SHIFT, capacity_scale)` ⇒ **1024 只是最强者**，写 1024 还是 512/2048 只要比例一致，结果一样 |
| ② fmax 来自 cpufreq | `:404-408`（`CPUFREQ_CREATE_POLICY` 回调里 `per_cpu(capacity_freq_ref, cpu) = policy->cpuinfo.max_freq`），`:410-415` 两 policy 齐了才归一化 | sm8750 的 CPU 节点**没有 `operating-points-v2`**（频率由 SCMI/CPCP 固件给），所以 `:300-305` 的 `of_clk_get()` 拿不到（节点无 `clocks`）⇒ 早期 `capacity_freq_ref = 0`（当 1 用），最终值必须等 `scmi-cpufreq` 建好两个 policy |
| ③ all-or-nothing | `Documentation/devicetree/bindings/cpu/cpu-capacity.txt:51-55`；代码 `:306-313` | 任一核缺属性 ⇒ `cap_parsing_failed`、**全部回落 1024**（并打 `partial information: fallback to 1024 for all CPUs`）⇒ 八核必须同时给 |
| ④ 属性是可选、schema 已认 | `Documentation/devicetree/bindings/arm/cpus.yaml:312-315` | u32，`DMIPS/MHz, relative to highest capacity-dmips-mhz in the system`；不需要改 binding |
| ⑤ `sched_energy_aware` 读空 = 「不可用」 | `kernel/sched/topology.c:231-243`（`any_asym_capacity` 第一关）、`:289-307`（不可用时读路径 `*lenp = 0`） | 与本轮 0 字节读数是同一分支 |

**纠正一处任务描述里的假设**：`arch/arm64/kernel/cpuinfo.c` 在 7.4-rc5 **不**做 dmips 解析
（arm64 侧只做 cpuinfo/ID 寄存器）；解析链是 `drivers/base/arch_topology.c:656` `parse_dt_topology()`
→ `:488-493` `get_cpu_for_node()` → `:269` `topology_parse_cpu_capacity()`（arm32 走 `arch/arm/kernel/topology.c:108`）。

### 1.3 sm8750 拓扑 → 建议值与推算结果

**DT 事实**：`sm8750.dtsi` cpu0-5（`:40,57,68,79,90,101`，`scmi_dvfs 0`）+ cpu6-7（`:112,129`，`scmi_dvfs 1`），
八核同一 `compatible = "qcom,oryon"`；`cpu-map` 两个 cluster（`:140-`）。**设备实测 fmax**（引自
`power-thermal-audit-20261202.md` §2.1）：policy0 `3532800` / policy6 `4089600` kHz。

**建议值（本补丁采用）**：八核 `capacity-dmips-mhz = <1024>`。

推算（按 §1.2 规则①②，`dmips×fmax` 归一化）：

| | raw = 1024 × fmax | capacity |
|---|---|---|
| cpu0-5 | 3 617 587 200 | **884** |
| cpu6-7 | 4 187 750 400 | **1024** |
| 比值 | 3532800/4089600 = 0.8638 | 884/1024 = 0.8638 |

⇒ 不对称算力成立（不需要大跨度；884 vs 1024 正是硬件上「同 IPC、不同 fmax」的真实差距 15.8 %）。
另：policy6 顶格被裁到 4089600（OPP 表另有 4320000，见审计报告 G9），这里用的就是**调度器实际能用到的
fmax**，口径自洽。

**备选（本次不用，写清推翻条件）**：若 Dhrystone@同频显示 prime 簇 DMIPS/MHz 更高，按 `glymur` 的比
（1024:1372）两族分别给值 ⇒ capacity = **660 / 1024**。触发条件 = 上机 A/B 发现「prime 簇承担本可由小簇完成
的负载」或拿到 ≥5 % 的同频 DMIPS 差；改法 = 同一处 8 行里把 cpu6-7 改成 1372。

**明写**：sm8750 手册/厂商 DT 未提供硬数据（本仓内没有 sm8750 下游/厂商 DT 快照：
`grep -rl capacity-dmips` 在本仓只命中内核源码副本 `wt/*` 与内核自带的 `cpu-capacity.txt`），
所以 **1024 的答案是「同族惯例（monaco / sm8250：同 compatible ⇒ 同值）+ 内核归一化规则」，不是测量值，需上机 A/B 验证**。

## 2. 补丁

| 项 | 值 |
|---|---|
| 路径 | `patches/upstream/sm8750-eas-capacity-20261202/0001-arm64-dts-qcom-sm8750-add-CPU-capacity-values.patch` |
| sha256 | `d49f6fd3cf3d5e7f6d732df78fd9063aeebdc81b780606726d8a111b2f011f0e` |
| 基线 | `v7.4-rc5` = `fe6ff8d5d675c`（本地 worktree `wt/eas-capacity-20261202`，commit `83dacdc9b5e0`） |
| 改动面 | 仅 `arch/arm64/boot/dts/qcom/sm8750.dtsi`，**+8 / −0**（8 个 cpu 节点各 1 行，插在 `enable-method` 之后，与 `glymur.dtsi` 同位置） |
| 未动 | binding、`sm8750-lenovo-elden.dts`、`kaanapali.dtsi`（同缺口，留后续同型修复）、任何 `drivers/` |

commit message（全文，18 行 / 最长行 75 列 / 3 段）：

```
arm64: dts: qcom: sm8750: add CPU capacity values

Both clusters use the same core, so the DMIPS/MHz is shared and only the
maximum frequency differs.  The kernel multiplies the value by the
cpufreq policy maximum, which gives cpu0-5 a capacity of 884 and cpu6-7
1024.

Without the property all eight CPUs come up with capacity 1024, the
topology looks symmetric and EAS stays off: sched_is_eas_possible()
fails the asymmetric capacity check, so /proc/sys/kernel/sched_energy_aware
reads back empty and task placement ignores the energy model.

*** AI-assistance disclosure ***
This patch was prepared with the help of an LLM coding assistant.  The
values follow the upstream precedent of identical cores in two clusters
and are not yet measured on hardware.

Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
```

diff（逐段）：

```diff
@@ -42,6 +42,7 @@ cpu0: cpu@0 {
 			enable-method = "psci";
+			capacity-dmips-mhz = <1024>;
 			next-level-cache = <&l2_0>;
…（cpu1..cpu7 同形，共 8 处）
```

## 3. 门禁（原始输出）

### 3.0 环境（可复现）

```sh
git -C /home/xuqianhui/elden-cache/src/geekidos-linux worktree add --detach \
    /home/xuqianhui/y700-elden/wt/eas-capacity-20261202 v7.4-rc5
#   → HEAD fe6ff8d5d675c "Linux 7.4-rc5"（1.9 GB，97 388 文件）
```

### 3.1 G1 干净应用（pristine 副本，非本 worktree 的脏状态）

```sh
mkdir -p /tmp/eas-cap-applychk && ( cd wt/eas-capacity-20261202 && \
    git archive v7.4-rc5 arch/arm64/boot/dts/qcom/sm8750.dtsi ) | tar -x -C /tmp/eas-cap-applychk
cd /tmp/eas-cap-applychk && git init -q . && git add -A && git commit -qm base
git apply --check /home/xuqianhui/y700-elden/patches/upstream/sm8750-eas-capacity-20261202/0001-*.patch
```
```
正在检查补丁 arch/arm64/boot/dts/qcom/sm8750.dtsi...
apply-check rc=0
```

另跑项目标准门（自带 worktree + 三态判绿，日志 `patches/upstream/sm8750-eas-capacity-20261202/logs/`）：

```sh
PATH=$HOME/venv-dtschema/bin:$PATH scripts/gate-upstream-dtbs.sh \
    patches/upstream/sm8750-eas-capacity-20261202/ --jobs 6
```
```
  G1     GREEN 1/1 apply --check rc=0 + 成套 apply 落树
  G2     GREEN 1 枚 0 ERROR（W 合计 0；口径=只看 E）
  G3     SKIP 系列未改 Documentation/devicetree/bindings（无 binding 可检）
  G4     SKIP 树内无 qcom/sm8750-lenovo-elden.dts（该基线还没有这块板）
  G5     SKIP 本次没编出 qcom/sm8750-lenovo-elden.dtb ⇒ 无 md5 可对照
RED=0 SKIP=3
```
G3/G5 的跳过是「本系列不涉及」，G4 的跳过是**基线树没有板文件**（本仓板 DTS 是未合并的独立系列）⇒
按任务指定目标手工补跑，见 §3.3。

### 3.2 G2 风格

```sh
perl wt/eas-capacity-20261202/scripts/checkpatch.pl --no-tree --strict - \
    < patches/upstream/sm8750-eas-capacity-20261202/0001-*.patch
```
```
total: 0 errors, 0 warnings, 0 checks, 56 lines checked
"[PATCH] arm64: dts: qcom: sm8750: add CPU capacity values" has no obvious style problems and is ready for submission.
```
（走 stdin，按 `PITFALLS` #725 避免 checkpatch 把补丁当源码扫。）

```sh
python3 scripts/msg-style-check.py patches/upstream/sm8750-eas-capacity-20261202/
```
```
   subject: arm64: dts: qcom: sm8750: add CPU capacity values
   长度: 正文 12 行(不含 2 行 trailer) / 最长行 75 列 / 3 段
   OK
VERDICT: GREEN
```

### 3.3 G4 `CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb`（改前 / 改后）

板文件用**在飞的上游板系列**落树（`v10-0001` binding + `v10-0002` board，均 `git apply --check` rc=0）：

```sh
git apply archive/topics/patches-upstream/elden-dts-v10-20261126/v10-0001-dt-bindings-arm-qcom-document-the-Lenovo-Legion-Y700.patch
git apply patches/upstream/board-dts-pending-20261202/v10-0002-…-add-Lenovo-Legion-Y700-Gen4.patch
make -j6 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/eas-cap-obj defconfig
make -j6 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/eas-cap-obj CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb
```

| | 诊断行（`^arch/…dtb: `） | dtc `Warning (...)` |
|---|---|---|
| **改前** | **1** | 2 |
| **改后**（打本补丁） | **1** | 2 |

唯一一条诊断与 dtc 警告与本补丁无关、改前改后逐字相同：

```
arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb: /soc@0/geniqup@8c0000/i2c@888000/pmic@2f:
    failed to match any schema with compatible: ['willsemi,wl2868c']
```
（= WL2868C binding 尚未进上游，属板系列的在飞依赖，见 `patches/upstream/wl2868c-v12-20261117/`；
两条 `Warning (avoid_unnecessary_addr_size)` 都在 `sm8750.dtsi` 的 `dsi@ae94000/ae96000`，存量。）

**DTB 二进制抽检**：`dtc -I dtb -O dts …/sm8750-lenovo-elden.dtb | grep -c 'capacity-dmips-mhz = <0x400>'` = **8**，
八核都在（`cpu@0/100/200/300/400/500/10000/10100`）。原始日志：`logs/dtbs-{before,after}.log`。

## 4. 上机 A/B 计划（**本轮一条都没执行**）

### 4.0 为什么必须上机、QEMU 判不了什么

DTB 变更只在**换 DTB 并重启**后生效；QEMU 对照做不到（`-M virt` 没有 SM8750 的 SCMI/perf-domain，
`arch_scale_freq_invariant` + EM 都无从成立）⇒ 本条按项目规则显式写「**需上机**」，
不给假 QEMU 证据。

### 4.1 路径 0（推荐，风险最低）：kexec 只换 DTB，不碰槽位/不刷写

口径 = **同一枚 Image + 只换 DTB**（A/B 只差 DT），日常树 = `build/replay-20261129/pristine-7.3.6` @ `a6726a2de`
（其 `sm8750.dtsi` 与本件改动点同形：`cpu0` 在 `:41`、`enable-method` 在 `:45,62,73…`，同样无该属性 ⇒ 同一补丁可落）。
**在独立 worktree 里做，不污染部署树**：

```sh
# 1) 独立树 + 落补丁
git -C build/replay-20261129/pristine-7.3.6 worktree add --detach /tmp/eas-cap-daily a6726a2de
cd /tmp/eas-cap-daily && git apply /home/xuqianhui/y700-elden/patches/upstream/sm8750-eas-capacity-20261202/0001-*.patch
# 2) 只编 dtb（+ 同一棵树的 Image，供 kexec 用）
KDIR=/tmp/eas-cap-daily TARGETS="Image dtbs" scripts/build-kernel.sh
# 3) 空载试装（不切核；kexec -l 失败则现核不动）
scripts/kexec-boot.sh --load-only --image /tmp/eas-cap-daily/arch/arm64/boot/Image \
    --dtb /tmp/eas-cap-daily/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb
# 4) 切核（需批准）
scripts/kexec-boot.sh --image … --dtb …            # 同 3) 的 --image/--dtb
```
回滚：`reboot`（**槽位与 boot 分区没被碰过** ⇒ 复位即回 vk189 原核原 DTB）；
若想不重启回滚 = `echo 0 > /proc/sys/kernel/sched_energy_aware`（运行期关 EAS，再 `echo 1` 打开，不用重启）。
风险：kexec 换 DTB 在本 SoC 未跑过（`kexec-boot.sh` 有 `--load-only` 先行判据）；kexec 后 SSH 会半开（脚本已按 `PITFALLS` #584/#628 处理）。

### 4.2 路径 1：`fastboot boot` 一轮（**需用户批准，有 hang 风险**）

```sh
# 打包 RAM 启动镜像（不改分区）
KDIR=/tmp/eas-cap-daily VERSION=eas1 bash scripts/build-boot.sh      # → out/boot-elden-eas1.img
scripts/elden-to-bootloader.sh                                        # 进 fastboot
fastboot boot out/boot-elden-eas1.img                                 # 只 RAM 启动，不刷槽
```
回滚/脱困：不 `flash`，`fastboot reboot` 或长按电源键 10 s 强制断电重启（回正常槽）。
风险：boot.img 路径错（cmdline/ramdisk 不匹配）会**停在 EFI/内核早期无屏无网** ⇒ 只能靠强制断电，
故必须用户批准 + 有人在设备旁。

### 4.3 路径 2：等下次内核更换（零额外风险）

把本补丁并进日常树，随下一次 `build-kernel.sh` → 换 boot 的那次窗口一起上机；A/B 的「改前」组
= 当前 vk189 的既有读数（`archive/20261219-reports-old/power-thermal-audit-20261202.md` §2.1/§3.3），「改后」组 = 新核首轮只读普查。

### 4.4 统一判据（三条硬 + 两条软，全部只读）

| # | 判据 | 改前（已实测） | 期望（改后） |
|---|---|---|---|
| 1 | `wc -c /proc/sys/kernel/sched_energy_aware` | **0** | **2**（内容 `1\n`）⇒ EAS 已启用 |
| 2 | `cat /sys/devices/system/cpu/cpu{0,6}/cpu_capacity` | `1024 1024` | **`884 1024`**（§1.3 推算值；三位数以内偏差即说明 policy max 与假设不同，需记录） |
| 3 | `dmesg \| grep -c 'cpu_capacity: partial information'` | （需重启后新 dmesg 才有意义） | **0**（all-or-nothing 生效；出现即说明有核没读到属性） |
| 4 | `stats/time_in_state` 60 s 差分（口径同审计报告 §2.1） | policy0 93.0 % @556.8 MHz / policy6 99.5 % @1017.6 MHz | 空载不变或更集中在小簇；**交互负载下 prime 簇占比下降**才算拿到 EAS 收益 |
| 5 | 空载窗口（同 §3.2 协议：36 × 5 s，`current_now`/`voltage_now`/`cpuss-0-0`/`loadavg`/`dpms`/`backlight`） | 屏灭稳态 1050.5 ± 19.1 mA、cpuss-0-0 42.8 ± 0.4 °C | 同窗口同条件下 `current_now` 均值下降才算正收益；**插线时只得差分**（口径见审计报告 §3.1） |

补充观测（不打分，只看有没有异常）：`/sys/kernel/debug/energy_model/{cpu0,cpu6}` 仍在；
`perf_domain` 数量 2；`schedutil` 仍是 governor；`/proc/schedstat` 的 misfit 相关计数不出现单向暴涨
（EAS 若把任务长期钉在小簇，会表现为小簇 util 顶满 + `nr_running` 堆积）。

### 4.5 风险与「判不了」的清单

1. **884 的值本身是推算**：若 SCMI 固件给的 `cpuinfo.max_freq` 与审计报告记录不同（例如 policy6 顶格被裁到
   4089600 的规则变了），实测 capacity 会偏离 884 ⇒ 只记录、不改 DT。
2. **EAS 可能带来延迟回归**（把小任务放小核、wake-up 迁移变多）⇒ 判据 4 必须先看交互/首绘有没有掉帧；
   随时 `echo 0 > /proc/sys/kernel/sched_energy_aware` 回退。
3. **capacity 只有 15.8 % 跨度**：若 EAS 收益落在噪声内（判据 5 的 sd ≈ 2 %，Δ 需 > 3 %才可信），
   结论应是「保持补丁、不改其它旋钮」，而不是去凑更大的不对称。
4. `time_in_state`/瞬时 `scaling_cur_freq` 的方法学坑（读 sysfs 自扰）见审计报告 §2.1 警告——只认差分。

## 5. 未做 / 边界

- **未碰设备**：无 ssh、无 fastboot、无 kexec、无重启（`scripts/device-ctl who` 本轮一次都没调用）。
- **未 commit 到主线仓**：`/home/xuqianhui/y700-elden` 除本报告、`patches/upstream/sm8750-eas-capacity-20261202/`
  外零改动；`wt/eas-capacity-20261202` 里的 commit 只存在于该 worktree（基线仓 `elden-cache` 的分支未动）。
- **未改** `TASKS/`、`INDEX.md`、`versions/`、`build/`。
- **同缺口未一并修**：`kaanapali.dtsi`（`qcom,oryon`，同样无 `capacity-dmips-mhz`）留后续同型修复；
  本轮只出 sm8750，避免「一枚补丁改两个 SoC」。
- **未做 Dhrystone**：没有同频 DMIPS 数据 = 两族取同值的直接理由（§1.3 备选给了拿到数据后的改法）。

## 6. 复现命令（无设备，~2 min）

```sh
cd /home/xuqianhui/y700-elden
ROOT=$PWD; SER=patches/upstream/sm8750-eas-capacity-20261202
# 1) 干净应用（pristine 副本）
rm -rf /tmp/rep && mkdir -p /tmp/rep && ( cd wt/eas-capacity-20261202 && \
  git archive v7.4-rc5 arch/arm64/boot/dts/qcom/sm8750.dtsi ) | tar -x -C /tmp/rep
( cd /tmp/rep && git init -q . && git add -A && git -c user.name=x -c user.email=x@x commit -qm b \
  && git apply --check "$ROOT"/$SER/0001-arm64-dts-qcom-sm8750-add-CPU-capacity-values.patch ) ; echo rc=$?
# 2) 风格
perl wt/eas-capacity-20261202/scripts/checkpatch.pl --no-tree --strict - < $SER/0001-arm64-dts-qcom-sm8750-add-CPU-capacity-values.patch
python3 scripts/msg-style-check.py $SER/
# 3) 标准门（自带 worktree；G4 会 SKIP，原因=基线树无板文件）
PATH=$HOME/venv-dtschema/bin:$PATH scripts/gate-upstream-dtbs.sh $SER/ --jobs 6
# 4) 目标 dtb 诊断数（需先把在飞板系列落树，见 §3.3 两条 git apply）
#    改前 / 改后各跑一次，判据 = `grep -cE '^arch/[^:]*\.dtb: '` 相同（本轮 1 / 1）
```

## 7. 台账指针（本轮不改，交付给父代理裁决）

- 缺口出处 = `archive/20261219-reports-old/power-thermal-audit-20261202.md` §4.3 **G1** + §6 **P5**；任务面 = `TASKS/dim/D11.md`（EAS 未生效行）。
- 本件产物 = 本报告 + `patches/upstream/sm8750-eas-capacity-20261202/`（补丁 1 枚 + `README.md` + `logs/`）。
- 待父代理决定的两件事：① §4 走哪条路径、要不要开设备窗；② 是否把 sm8750 的取值口径（同 compatible 同值）
  上升为 `PITFALLS`/技能判据，供后续 kaanapali 同型修复复用。
