# sm8750-eas-capacity-20261202 — `capacity-dmips-mhz`（EAS 前置件）

> **Status: draft only — 不投递、不 commit、不随其它系列混发。** 本轮报告 =
> `archive/20261219-reports-old/sm8750-eas-capacity-prep-20261202.md`（取值依据、门禁原始输出、上机 A/B 计划）。
> 缺口出处 = `archive/20261219-reports-old/power-thermal-audit-20261202.md` §4.3-G1 / §6-P5。

## 0. 三问门

| 问 | 判定 |
|---|---|
| Q1 主线上游有对应子系统吗？ | 有：`capacity-dmips-mhz` 是既有 DT 属性（`Documentation/devicetree/bindings/arm/cpus.yaml:312-315` + `cpu/cpu-capacity.txt`），消费方 = `drivers/base/arch_topology.c`，无新代码 |
| Q2 上游有同类芯片驱动吗？ | 有：28 枚 `arch/arm64/boot/dts/qcom/*.dtsi` 已在用该属性（含同为 `qcom,oryon` 的 `glymur.dtsi`） |
| Q3 这是硬件事实还是软件策略？ | 硬件事实（相对算力），进 DT |

## 1. 为什么是这个取值

八核同一 `compatible = "qcom,oryon"`（两簇只有 fmax 不同：3532800 / 4089600 kHz，设备实测）⇒
`capacity-dmips-mhz` 八核同值 **1024**，算力差由内核乘 `policy->cpuinfo.max_freq` 折入
（`arch_topology.c:241-266`，`:404-415`）⇒ 内核得到 **cpu0-5 = 884 / cpu6-7 = 1024**。

先例链：`monaco.dtsi`（a78c 两簇 @2112/2361，同值 1946:57,83,109,135）、`sm8250.dtsi`
（kryo485 cpu4-6 @2419 与 cpu7 @3091，同值 1024:209,234,259,284）= **同核不同频用同值**；
`glymur.dtsi` 的 1024/1372 配的是**两个不同 compatible**（`oryon-2-2` vs `oryon-2-1`），故不照抄。
完整先例表（11 个 dtsi、逐条 file:line）与备选取值（660/1024，需 Dhrystone 数据）见报告 §1。

## 2. 补丁

| 文件 | 内容 |
|---|---|
| `0001-arm64-dts-qcom-sm8750-add-CPU-capacity-values.patch` | `sm8750.dtsi` 八个 cpu 节点各加 `capacity-dmips-mhz = <1024>;`（+8/−0），插在 `enable-method` 之后（与 `glymur.dtsi` 同位） |

基线 = `v7.4-rc5` `fe6ff8d5d675c`；`git apply --check` rc=0；sha256 见报告 §2。

## 3. 门禁（实跑，日志 `logs/`）

| 门 | 结果 |
|---|---|
| `git apply --check`（pristine 副本） | rc=0 |
| `checkpatch.pl --strict`（stdin） | **0E / 0W / 0C**，56 lines |
| `scripts/msg-style-check.py` | **GREEN**（正文 12 行 / 最长 75 列 / 3 段） |
| `scripts/gate-upstream-dtbs.sh` | G1 GREEN、G2 GREEN；G3/G4/G5 SKIP（本系列不改 binding；基线树无 `sm8750-lenovo-elden.dts`，板文件是独立在飞系列） |
| `make CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb`（手工，先把在飞板系列 v10-0001/v10-0002 落树） | 诊断 **1 → 1 不变**；dtc `Warning (...)` **2 → 2**（唯一诊断 = `willsemi,wl2868c` binding 未上游，与本件无关） |
| DTB 抽检 | `capacity-dmips-mhz = <0x400>` 命中 **8** 处（八核都在） |

## 4. 没做的（本轮边界）

- 只出件：**未上机**（kexec / `fastboot boot` / 重启都没做）、未发信、未改 `TASKS/`、未改日常树 `build/`。
- 同缺口 `kaanapali.dtsi`（同 `qcom,oryon`）留后续同型修复，不与本件混发。
