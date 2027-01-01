# Elden CPU 调频：先区分延迟探测、策略注册与带宽投票（2027-01-01，UTC+8）

**17 组 QEMU 对照各跑两轮，34/34 符合预期，包括原驱动失效的反例。** 两份 vk215 真机日志中，8 核首项失败都早于 BCM voter 驱动注册。QEMU 中能复现首项 `-EPROBE_DEFER`（-517）被注册结果 `-ENODEV`（-19）掩盖；提前检查 ICC 路径后可自动重试并恢复两簇策略。但逐档调频 30/30 到达模拟 SCMI，ICC 写入 **0 次**。即便事先加载含峰值的静态表也一样，且少两个 boost 档。

**保留[日用板级回退](../../../dts/patches/local/scmi-cpufreq-20261230/0001-arm64-dts-qcom-sm8750-elden-keep-scmi-dvfs.patch)，不把[预查差分](../patches/0001-scmi-check-icc-before-registration.patch)并入日用。** 真机首个 errno 未证实，带宽投票未解；差分未上机、未部署。未改 APSS watchdog、启动镜像、模块目录或日用验收条件。

## 真机能确定的顺序

[同一 vk215 B01](../../../build/reports/artifacts/daily-elden-20261230T044140Z/B01/identity.tsv) 的 `e0b91505a034`、配置、UTS、DTB、Image 与 slim 均按清单核对。[核验器](../scripts/initcall_order.py)从 vmlinux 重新导出 Image，与 B01 和两份 v2 boot 中解压的 Image 三方一致。两镜像按[逐轮记录](../../../build/reports/artifacts/vk215-regressions-20261230/rounds.tsv)核 SHA，日志各自固定摘要。提取的 CPU OPP、两条 ICC 路径、SCMI 域与 B01 相同；不是整份 DTB 相等，也没有保存 ABL 改写后的运行树。

[启动摘录与相对偏移](artifacts/scmi-20270101/order.txt)（秒，内核单调时钟）：

| 旧样本 | T1：CPU0–7 依次报 OPP[0] | T1：SCMI 注册 -19 | T1：SMCCC 标记 | 后续工作线程：通用驱动注册 -19 |
|---|---:|---:|---:|---:|
| `nowdt` 诊断 initrd，删 watchdog | 0.217247–0.217465 | 0.217554 | 0.217685 | 0.334217 |
| `last` 完整启动，禁用 watchdog | 0.238274–0.238565 | 0.238657 | 0.238839 | 0.388474 |

诊断轮单列；`last` 是[原有三轮](../../../build/reports/vk215-cpufreq-regression-20261230.md)之一，不重复计数。两轮都是 CPU0–5 在 384 MHz、CPU6–7 在 1017.6 MHz 添加失败，不是实频。通用驱动在 SMCCC 标记之后才出现 6+2 条 `clk -2`，不能解释前面的 SCMI 失败。

- 解出 7 个 initcall 的 PREL32 目标。SM8750 的 `qnoc_driver_init` 在 **level 1**，不能笼统说 NoC 驱动注册晚。多个 SoC 有同名局部符号，按 `kmod_qnoc_sm8750` 选槽，再核目标。level 6 中，SCMI 相关项在 `smccc_soc_init` 之前；后者打印 `ARCH_SOC_ID not implemented`，其槽偏移 `0x03371d40` 早于 `qcom_icc_bcm_voter_driver_init` 的 `0x03371e7c`。日志和 Image 合看，首项失败时，这个内建 voter 驱动还没走到注册。这里不是用 initcall 先后来猜异步 probe 的完成时间。
- GEM NoC 和 MC virt 的 `qcom,bcm-voters` 同指 `/soc@0/rsc@16500000/bcm-voter`。[SM8750 驱动](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/interconnect/qcom/sm8750.c#L1493-L1526)走 `qcom_icc_rpmh_probe()`；B01 的 `icc-rpmh.c:330–332,402` 先取 voter 再注册 provider。[voter 列表](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/interconnect/qcom/bcm-voter.c#L198-L230)缺匹配返回 -517，只有 probe 后才有列表项。故早注册 NoC 驱动并不等于 CPU 能拿到路径。
- [OPP 建表](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/opp/core.c#L1553-L1565)遇到 -517 退出；[路径查找](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/opp/of.c#L405-L498)受首个可用 OPP 的 `opp-peak-kBps` 和 CPU `interconnects` 共同影响。[SCMI perf 警告](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/firmware/arm/scmi/perf.c#L865-L906)不带 errno；[cpufreq 核心](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/cpufreq/cpufreq.c#L3051-L3060)只判策略列表是否为空。时序支持 ICC 未就绪，不能据此排除更早的其他失败。

## 生产核的频率输入

[05:17 记录](artifacts/scmi-20270101/vk212.txt)、[07:53 复读](artifacts/scmi-20270101/vk212-check.txt)、[08:00 复读](artifacts/scmi-20270101/vk212-final.txt)是三个只读窗口，不是三次独立启动。首份归档只去掉空 boost 列的一个行尾空格（原 SHA-256 `9f3f907419df59ef62ef0d7e0e39a927d570125a91783540bc10d72f1df2ffe5`）。后两次在[全链 4/4](artifacts/scmi-20270101/fullchain.txt)后，按 elden 独占租约、桥锁及 [device-ctl](../../../../device/scripts/device-ctl) 核 Linux `_b`，整份[探针](../scripts/read-policy.sh)传 `/tmp` 后核摘要；最后一次另让 pstore 列目录失败直接退出。前后 UDC configured、同一 boot、pstore 空、临时目录不存在、租约 free。未改 governor、boost 或施加载荷。

完整 UTS 对应[版本账 vk212](../../../build/versions/vk-registry.tsv#L322)，不按串里的 vk189 判构建。三窗均为 `scmi`、`schedutil`、boost 关闭，两簇 0–5 / 6–7。每窗各读 6 次 `cpuinfo_cur_freq`：小簇首读 3532.8，随后 2227.2 MHz；大簇均 1017.6 MHz。小簇 16 个普通档，大簇 14 个普通档、2 个 turbo（4204.8 / 4320 MHz）。[vk215 两张静态表](artifacts/scmi-20270101/tables.tsv)只覆盖这 30 个普通档，列为域、Hz、两路 peak kB/s。生产核八核均无 OPP/ICC 属性，32 个动态 OPP 未见 `icc-path-0`，summary 未见 `cpuN` 请求；**节点总量非零不代表 CPU 在投票**。没有测实际 DDR 吞吐或固件内部投票。

## QEMU 的反例和阳性对照

[主机脚本](../scripts/scmi_lab.py)从 B01 提取 `scmi-cpufreq.c` 至 probe 结束及 `perf.c` 的动态加表函数，分别用原版与预查版构建[虚拟机模块](../scripts/scmi-lab.c)。用原 Image、virt 自身 DT、8 核、一次性 initramfs，重建 `psci,perf` 两项、域号、端点、tag 和逐档峰值；未用板 DT 启动。使用真实 cpufreq、OPP、ICC 和 driver core，模拟 SCMI 传输、通知和两个简单 provider；频率向量来自生产核，非固件报文。关闭模拟驱动的 EM 注册和 fast switch，不模拟 RPMh、硬件时序、真实限频或 suspend。`auto*` 用 platform 驱动承接 SCMI probe 返回值，由内核自动重试，不是运行真实 SCMI 总线。`-dt` 保留通用驱动，其他组仅在虚拟机隔离其 platdev initcall。

两次独立构建，各 17 次开机，[原始日志摘要](artifacts/scmi-20270101/repeat.tsv)逐臂记录；逐行核验两轮 `LAB` 序列及结果一致。两轮模块分别逐字节相同（原版 SHA-256 `59e38650b862d562dd9981fcf2225df8c5c64ccd06f0598e0abbea920749442f`，预查版 `6b86d31dbd98d8133b41d7f3ddfc5e2c9d551db924dd70feddda5f8bbdbd7e48`）。[第一轮串口摘录](artifacts/scmi-20270101/guests.txt)保留判据，完整日志另查 warning、panic 和调用栈。下表数字按**每轮**计。

| 组 | 观察 |
|---|---|
| [late / preflight](artifacts/scmi-20270101/guests.txt#L65-L158) | 手动按 0、1、2 个 provider 三次调用。原版先 path0 再 path1，各 8 个 -517，注册均 -19；齐备后两簇成功。预查先返回两次 -517，未进入加表；齐备后成功。释放预查路径仍触发零带宽写，累计 17 次写、0 次非零。 |
| [auto / auto-guard](artifacts/scmi-20270101/guests.txt#L254-L310) | 原版仅尝试 1 次，两个 provider 都绑定后仍无策略。补丁让 driver core 看到 -517，依次 -517、-517、0，第三次两簇齐全。 |
| [auto-dt / auto-guard-dt](artifacts/scmi-20270101/guests.txt#L311-L393) | 两臂均能复现通用驱动缺时钟 8 次及注册 -19；SCMI 仍仅预查臂成功。消掉通用驱动日志替代不了 SCMI 重试。 |
| [auto-big / auto-guard-big](artifacts/scmi-20270101/guests.txt#L412-L451) | 合成不对称依赖，只让 CPU6/7 需要 ICC。原版注册 **0** 但缺大簇，绑定 provider 后不补；检查匹配的全部 CPU 后两簇都有。只查 CPU0、只查注册返回值都会漏掉。 |
| [ready / preloaded](artifacts/scmi-20270101/guests.txt#L1-L64) | 先接通两路。原版动态表 16+16 档，读取峰值全零。先装静态表则不再加动态项，16+14 档、60 个峰值全对，却少两个 turbo，`priv->nr_opp` 两域为 0。两组均由 `cpufreq_driver_target()` 逐档调用 `freq_set` 16+14 次，核 `policy->cur` 与模拟频率，ICC 写均 0。预查组也为 0。 |
| [static](artifacts/scmi-20270101/guests.txt#L213-L253) | 不注册 SCMI，显式 `dev_pm_opp_set_opp()`。两路逐档实收峰值 60/60 与 DT 一致，64 次写含 4 次零写。计数器可见非零投票；不证明 SCMI 调频会走这条路径。 |
| [只断 ICC、只断表引用、两者都断](artifacts/scmi-20270101/guests.txt#L159-L212)及[对应预查版](artifacts/scmi-20270101/guests.txt#L394-L411)（[另两臂](artifacts/scmi-20270101/guests.txt#L452-L487)） | 6 组在 provider 为 0 时都能注册两簇，没有带宽写。这里断开的是 CPU 引用，并未宣称整份 DT 等于日用件。 |

[SCMI 普通与快速切频](https://github.com/torvalds/linux/blob/60033c8dd82da88b3dc7bfdd0895dfcea7017078/drivers/cpufreq/scmi-cpufreq.c#L57-L82)都直调 `freq_set`，不会仅因表里有峰值就执行 `dev_pm_opp_set_opp`。快速路径只核源码。预查差分亦未验证所有非本板 DT 的时钟、域布局或 provider 永远不来的情形，不能通用放行。

## 复核与后续

- 08:00 前后复核 [Patchwork 15072902 评论](https://patchwork.kernel.org/comment/27466215/)及 [linux-arm-msm 最近 30 条 sm8750](https://patchwork.kernel.org/api/1.2/patches/?project=92&q=sm8750&order=-date)（12 月 2–31 日）。原变更已合入；该项目 `cpufreq: scmi` 标题检索 21 条，最近为 2024 年；不覆盖所有列表。未带项目的两次查询 HTTP 400，不计阴性。Torvalds `60033c8dd82d` 的 SCMI cpufreq 文件与 B01 同 blob `4edb4f7a8aa9`。另核 `f69035c81d74` 窗口，相关 9 文件中 8 个同 blob，唯 `icc-rpmh.c` 有差异，不套用投票结果。遵循[原回归报告门槛](../../../upstream/reports/vk216-p0-20261231.md#L20)，不重复回原补丁、不发信、不代签。
- [本地差分](../patches/0001-scmi-check-icc-before-registration.patch)仅 `scmi-cpufreq.c` +31/−17；`git apply --check`、`checkpatch --strict --no-signoff` 与夹具 C 检查均无诊断。补丁文件的上下文空行和缩进在外层 `git diff --check` 触发 30 条空白提示；核对均为上下文前缀，源差分 `git diff --check` 与 `git apply --check --whitespace=error` 均为 0。仅编译切片进外部模块，不声称构建了带改动的整核。早期夹具因缺 `linux/hashtable.h` 未编过；随后补头。首轮复跑严格取槽遇 `build-slot` 不在 PATH，加入现有 host-budget 目录后按原门构建；第二轮收尾把 `build-slot avail` 管给 `head` 导致外层 rc=141，另核完整命令、槽空、两轮摘要与全部日志。初版直接写串口的 insmod 标记会夹入积压的内核行，改写 `/dev/kmsg`，要求 `done → insmod → power down`。`insmod` 成功不替代逐项断言。
- 后续若要归因实机，在相同 APSS disabled、同 Image 下保留/撤下 CPU 表及 ICC，带[首错诊断](../../../dts/drafts/elden-wdt-scmi-b3-20261231/local-scmi-perf-errno.patch)和动态调试，记录路径、返回值、供给端绑定与重试。投票另验两簇并发、boost、快切上下文、升降频顺序及失败回滚；不直接在原子快切里调用可能睡眠的 ICC 接口。需上机，不能替代 D01。

仓根命令。前两行测试只需纳管文本、Python 3.11+ 和 libfdt；后续还需原始 B01 树、产物与两份私有历史日志，缺原件即停。设备采集另走[独占入口](../scripts/collect-policy.sh)，不在下面命令中执行。

```bash
set -euo pipefail
p=kernel/reliability-next/cpu-opp; a=$p/reports/artifacts/scmi-20270101
python3 -B -Werror "$p/scripts/test-scmi.py"
python3 -B -Werror kernel/build/scripts/test-vk212-snapshots.py
python3 -B -Werror "$p/scripts/initcall_order.py" | diff -u "$a/order.txt" -
t=kernel/cache/trees/active/daily-elden-20261230T044140Z-B01
bash device/scripts/qemu-full-chain-smoke.sh "$t/arch/arm64/boot/Image" device/out/initramfs-slim.cpio.gz
if ! command -v build-slot >/dev/null; then
    export PATH="$(dirname "$(readlink -f "$(command -v dev-lease)")"):$PATH"
fi
build-slot avail
out=$(mktemp -d device/out/scmi.XXXXXXXX)
python3 -B -Werror "$p/scripts/scmi_lab.py" "$out/replay"
cmp "$a/tables.tsv" "$out/replay/tables.tsv"
```
