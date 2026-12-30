# vk215 CPU 变频回退：SCMI 首项失败，通用驱动也未接管（2026-12-30）

**3/3 次 nowdt 启动各有 8 条首项失败，共 24 条；D00 为 0。** CPU0–5 各卡在 384 MHz、CPU6–7 各卡在 1017.6 MHz。每轮两个 perf domain 都已初始化，SCMI 和 cpufreq-dt 随后各报一次 `-19`。生产[只读复测](artifacts/vk215-regressions-20261230/production.txt)是 policy0/6 两簇 `scmi`。触发差异优先指向新增 CPU OPP/ICC 描述，**首个底层 errno 未证实**，不是已证实的重复 OPP。

## 从日志还原两次注册

[按 boot_id 的计数](artifacts/vk215-regressions-20261230/journal.tsv)来自 `journalctl -k -b <boot_id> --no-pager -o cat`，先核 Linux version，再按原句计数；[原始候选摘录](artifacts/vk215-nowdt-ondevice-20261230/candidate-dmesg-excerpt.txt)、[sysfs](artifacts/vk215-nowdt-ondevice-20261230/candidate-extra.txt#L31-L32)。[两臂诊断与完整启动日志](artifacts/vk215-regressions-20261230/cpufreq-excerpts.txt)：同 vk215 内核配生产 DT 的 diag 在 0.218–0.226 秒出现 cpu0/6 `EM: created perf domain`；配仅删 watchdog 的新 DT 在 0.217 秒报 SCMI 错、0.334 秒报通用驱动错。两臂 diag ramdisk 不同，均在 `Run /init` 前。不是证明单一 DT 属性的独立对照。

- [上游 d3fca61fa36d](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/commit/?id=d3fca61fa36db3c085d7c6cce05c97245db23309) 在 `8e6c3adc3a61` 已有；`38d060ca7752` 与 B01 `e0b91505a034` 保留。目的为 CPU→LLCC→DDR 带宽投票，频点参考 CQ8725S。`sm8750.dtsi:40–177,266–280,300–457` 增加 CPU 上的 `operating-points-v2` 和两条 `interconnects`，两张 `opp-shared` 表分别 16、14 项，含 `opp-peak-kBps`。不是 H05/H08 硬加的表。[逐核反解](artifacts/vk215-regressions-20261230/image-comparison.txt)末尾三列是 OPP、ICC、clocks 是否存在；两版均为 `psci,perf`，perf 指向 `protocol@13`、域号 0×6 和 1×2，均无普通 CPU clocks。不要把 phandle 重编号当成通道变更。
- `drivers/cpufreq/scmi-cpufreq.c:84–105,235–281` 通过 perf 域取 ID；读 DT 共享掩码不等于解析并装入全部静态 OPP。只有现有可用 OPP 数 ≤0 才进入 `device_opps_add`。`drivers/firmware/arm/scmi/perf.c:872–903` 的 `dev_pm_opp_add_dynamic` 每核第 0 项就非零，随即移除动态项并返回，日志没打印 ret。`drivers/cpufreq/cpufreq.c:3051–3060` 在没有一个 policy 注册时返回 `-ENODEV`（-19），这不是首个 add 的返回值。
- 首查 ICC 就绪顺序。`drivers/opp/core.c:1548–1569,2832–2849` 创建表时经 `drivers/opp/of.c:409–498`，首项有带宽属性才去找 ICC 路径；provider 未就绪可返回 `-EPROBE_DEFER`，这个错误会中断建表。`drivers/base/core.c:5118–5134` 对此只打 debug；没有 `Unable to get path` 不能排除它。相反，`_opp_add_v1` 会把 `-EBUSY` 的重复项当成功。日志不支持直接下“静态与动态频点重叠”的结论。
- 另一路：`CONFIG_CPUFREQ_DT_PLATDEV=y`，`cpufreq-dt-platdev.c:222–253` 见 CPU0 有 OPP v2 且 sm8750 不在 blocklist，创建通用设备。`cpufreq-dt.c:98–101` 要求 `clk_get`；这台机器无 CPU clocks，所以再报 `failed to get clk: -2` ×8、注册 -19。只加 blocklist 会消掉第二组日志，不能恢复第一路。`CONFIG_ARM_SCMI_CPUFREQ`、`ARM_SCMI_PERF_DOMAIN`、`INTERCONNECT_QCOM_SM8750` 均内建。B01 没改这几组驱动。

## 板级退回和验证

[独立补丁](../../dts/patches/local/scmi-cpufreq-20261230/0001-arm64-dts-qcom-sm8750-elden-keep-scmi-dvfs.patch) 仅对 elden 撤掉八核的两类属性和两张无引用表，保留两域、散热引用、GPU OPP 和其余 ICC。代价是放弃新 CPU 带宽投票，不能作为上游通用修复；要比较持续负载及内存性能。**未上机**。不要单启 CPU 补丁臂（仍有 [watchdog](vk215-apss-wdt-boot-20261230.md)）。[主机四臂](artifacts/vk215-regressions-20261230/host.txt)按 B01 的预处理器、dtc 参数在临时目录编译，逐核反查；基准 SHA 与 B01 一致，两补丁合并 `7fe32ede…`，无新增 dtc 输出。

下一 RUN 以禁用 WDT 为共同条件，固定内核、ramdisk、模块和其余 DT，分别保留/撤销 CPU 变更。诊断臂可在相同内核上开启 `dyndbg="func __dev_probe_failed +p"`（B01 `CONFIG_DYNAMIC_DEBUG=y`），并在 perf.c 的现有失败行补记 ret，核对 CPU 与 path 序号；未见 -517 就按实测 errno 查，不把推断当修复。保留带宽的长期路线要验证依赖就绪、失败重试及实际带宽投票；SM8750 启用通用驱动一事可独立上报。查过[主线历史](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/log/drivers/cpufreq/scmi-cpufreq.c)及[通用驱动历史](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/log/drivers/cpufreq/cpufreq-dt-platdev.c)，未核实已有对应修复，lore 检索 HTTP 403，未发信。

新构建走 B01/B02/Q01 和 D01，每轮核两簇及 [BT/CPU 探针](../scripts/check-elden-daily-runtime.sh)，启动日志两类错误均为 0；再确认实际负载下两簇频率变化、温控和唤醒后策略，不能只查 sysfs 存在。

```bash
T=kernel/cache/trees/active/daily-elden-20261230T044140Z-B01
D=device/out/daily-elden-20261230T044140Z-hw/parent
Q=arch/arm64/boot/dts/qcom
git -C "$T" diff 8e6c3adc3 HEAD -- "$Q/sm8750.dtsi" drivers/{cpufreq,opp,firmware/arm/scmi,interconnect}
rg 'Initialized 2 performance|EM: created|Failed to add OPP|cpufreq.*failed|Run /init' "$D"/diag/{k215d212,nowdt}/diag-kernel-boot.log
for f in "$D/diag/prod-elden.dtb" "$T/$Q/sm8750-lenovo-elden.dtb"; do
  for i in 0 100 200 300 400 500 10000 10100; do
    fdtget -p "$f" /cpus/cpu@$i | rg 'operating-points-v2|interconnects|power-domains|clocks'
    fdtget -tx "$f" /cpus/cpu@$i power-domains
  done
  fdtget -tx "$f" /firmware/scmi/protocol@13 phandle
done
```
