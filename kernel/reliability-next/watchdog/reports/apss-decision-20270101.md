# Elden APSS watchdog：先验证最终节点，再判断谁能接管（2027-01-01）

**4/4 项离线复核符合预期。旧 vk215 到候选 SSH：默认可用 0/1，仅改 `disabled` 3/3；`reserved` 在本板未上机。** 保留日用 [#25 板级禁用](../../../dts/patches/local/apss-wdt-disable-20261230/0001-arm64-dts-qcom-sm8750-elden-disable-apss-watchdog.patch)和 [#26 CPU 回退](../../../dts/patches/local/scmi-cpufreq-20261230/0001-arm64-dts-qcom-sm8750-elden-keep-scmi-dvfs.patch)。前者不给 Linux 提供这块硬件的看门狗保护，后者撤去新增 CPU 带宽描述。两项独立验收，不能互作原因。按[路线 B](../../../upstream/reports/elden-kernel-roadmap-20261231.md)只备原线程评审材料，不新增补丁、不外发。本轮未上机、未部署，未重编内核、读取镜像或运行 QEMU。

## 旧样本证明了什么

| 样本 | 可核对事实 | 不能据此推出 |
|---|---|---|
| [vk215 `e0b91505a034`](../../../build/reports/artifacts/daily-elden-20261230T044140Z/B01/identity.tsv) 原件 | [事件](../../../build/reports/artifacts/vk215-nowdt-ondevice-20261230/d01-failed-first-boot-events.tsv)只有一次完成的 RAM 启动请求。约 50 秒后 SSH 可达，但[读回](../../../build/reports/artifacts/vk215-nowdt-ondevice-20261230/d01-failed-first-boot-identity.txt)是生产 `g0c176e8fd5eb`、新 boot_id，身份门 65。恢复不另计 | 没有候选异常栈；未证实在哪一步中止，是否发生复位、external abort 或 watchdog bite |
| 同内核，[仅修改二进制 DTB](../../../build/reports/artifacts/vk215-nowdt-ondevice-20261230/watchdog-fix.txt) | [拆包摘要](../../../build/reports/artifacts/vk215-regressions-20261230/image-comparison.txt)中完整镜像 `c0ed1c0d…` → `6f544c07…`，内核、ramdisk、header 相同。[三轮](../../../build/reports/artifacts/vk215-regressions-20261230/rounds.tsv)按 boot_id 与 [journal](../../../build/reports/artifacts/vk215-regressions-20261230/journal.tsv)一一对应，候选 UTS 3/3，生产哈希 3/3，`safe_end` 2/3，quick 0/3 | 不是 #25 源补丁单独上机，不是 `reserved`，不签 D01 |
| 另一对诊断 initrd | 只比 `947bc7f0…` 和 `bff8f52e…`，同内核、同诊断 ramdisk、同 header，**删节点**后日志从 0 到 71,063 B，含[运行 `/init` 的记录](../../../build/reports/artifacts/vk215-regressions-20261230/cpufreq-excerpts.txt) | 没取到日志不等于未执行 `/init`；不混入 SSH 分母 |
| [vk216 `69c52fc03802` 一次 D01](../../../build/reports/artifacts/daily-elden-20261230T152154Z/D01/result.md) | 两枚一起使用，实载 DT 为 `disabled`、八核保留 perf 而无 OPP/ICC，SSH 到候选，蓝牙故障后停止 | 不是单变量复现；未证明能持续复位保护或 CPU 在投票 |

## APSS、SCM 和 SCMI 是三条路径

1. **APSS MMIO。** [引入提交 `6554c11efd6d`](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/commit/?id=6554c11efd6dc54583af80808db445be43f55a23)已在上游基线 `8e6c3adc3a61`；[H08 来源表](../../../build/reports/artifacts/daily-elden-20261230T044140Z/H08/dt-vs-prod.tsv#L15)将节点归于 SoC 基线而非板级增量。按 [B01 源码核对](../../../build/reports/vk215-apss-wdt-boot-20261230.md#L14-L16)，`arch/arm64/boot/dts/qcom/sm8750.dtsi` 的 `/soc@0/watchdog@16410000` 默认无 `status`，`reg` 基址 `0x16410000`、长 `0x1000`，`sleep_clk`、SPI 0 上升沿。[绑定 `qcom-wdt.yaml`](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/Documentation/devicetree/bindings/watchdog/qcom-wdt.yaml)已有 `qcom,apss-wdt-sm8750` + `qcom,kpss-wdt`。[`drivers/watchdog/qcom-wdt.c`](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/watchdog/qcom-wdt.c)用后者匹配 KPSS。无 `sram` 时若走到 bootstatus，probe 可读 `WDT_STS`，再读 `WDT_EN` 判已有运行状态。**可能访问不等于已访问**；无理由先改超时或通用驱动。
2. **Qualcomm SCM / Gunyah。** [旧板树](../../../dts/reports/artifacts/t86-nt36536-v3-20261203/live-base-fdt-20261203.dts#L218-L240)的 `/firmware/scm` 是 `qcom,scm-sm8750` / `qcom,scm`。据[窗口核对](../../../upstream/reports/vk216-align-20261231.md#L34-L36)，[UID 支持](https://github.com/torvalds/linux/commit/13d0dc9cd5f7)已在；即使 UID 匹配，[`qcom_scm_gunyah_wdt_init()`](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/firmware/qcom/qcom_scm.c#L2436-L2471)遇可用 KPSS 或 SBSA watchdog 就返回，**不反向禁用 MMIO 节点**。反过来，节点不可用也不保证注册、绑定或能复位。[vk216 配置](../../../build/reports/artifacts/daily-elden-20261230T152154Z/B01/final.config.txt#L5119-L5194)为 `QCOM_WDT=y`、`GUNYAH_WATCHDOG=n`、`WATCHDOG_SYSFS=n`；不能靠缺失的 sysfs 属性判有无接管。
3. **Arm SCMI perf。** 同一旧板树的 `/firmware/scmi` 是 `arm,scmi`，`protocol@13` 的 `reg=<0x13>`、`#power-domain-cells=<1>`；[八个 CPU](../../../dts/reports/artifacts/t86-nt36536-v3-20261203/live-base-fdt-20261203.dts#L21-L126)的 `psci,perf` 第二域为 CPU0–5 → 0、CPU6–7 → 1，与 [SM8750 capacity 补丁上下文](../../../sm8750/dts/drafts/sm8750-eas-capacity-20261202/0001-arm64-dts-qcom-sm8750-add-CPU-capacity-values.patch#L36-L92)一致。按[域解析](../../cpu-opp/scripts/scmi_lab.py#L108-L123)核引用而非固定 phandle；目标树另核 [SCMI 绑定](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/Documentation/devicetree/bindings/firmware/arm,scmi.yaml)。这是 `drivers/cpufreq/scmi-cpufreq.c` → `drivers/firmware/arm/scmi/perf.c` 的[性能域路径](../../../build/reports/vk215-cpufreq-regression-20261230.md#L9-L12)，不是 watchdog 接管协议。旧 DTS 只作拓扑旁证，不当 vk215 实载树。

**固件归属未证实。** [旧 vendor DT 检查](../../../dts/archive/20261219-reports-old/b5-apss-wdt-static-review-20261126.md#L83-L128)在 13 份分包未见 `watchdog@`，SoC 树见无 `reg` 的 `/hypervisor/qcom,gh-watchdog`。不与 `/reserved-memory` 冲突、`status="reserved"` 声明留给其他实体、固件实际控制 MMIO 是三件事。hamoa 的保留节点在[另一地址](../../../dts/archive/20261219-reports-old/b5-apss-wdt-static-review-20261126.md#L40)。[旧 vk189 的 `gunyah_wdt` 试验](../../../virtualization/archive/20261219-reports-old/d19-gunyah-wdt-20261125.md#L244-L262)曾绑定、返回成功，但余时不减、停喂 45 秒 boot_id 未变；不能把它列为可用替代，更不能据此判定本次固件归属。需平台方给出本板固件版本对应的资源分配或明确接口约定；故障栈可定位访问失败，不单独证明谁拥有寄存器。

## 为什么贴上 `reserved` 仍可能测错

[日用清单](../../../build/reports/artifacts/daily-elden-20261230T152154Z/B01/series.tsv#L26-L28)中 #25 在 `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` 重开同一路径，覆盖 SoC 的 `status`。在窗口 `f69035c81d74` 上的移植树 W `9766fd32f903`，按[三板反解表](../../../upstream/reports/artifacts/vk216-align-20261231/dt-check.tsv)和[专用检查及 DTB SHA-256](../../../upstream/reports/artifacts/vk216-align-20261231/picks.txt#L13-L42)交叉核对如下。`implicit` 表示没有显式状态。

| W 变体 | elden | MTP | QRD | 专用 `reserved` 检查 |
|---|---|---|---|---|
| baseline，留 #25 | disabled | implicit | implicit | 0/3 |
| masked，留 #25 叠 SoC 原件 | disabled | reserved | reserved | 2/3 |
| reserved，撤 #25 仅用 SoC 原件 | reserved | reserved | reserved | 3/3 |

elden 前两行 DTB 同为 `7fe32edee1a5…`，末行 `11255e9e1bfe…`；MTP/QRD 各自后两行相同。排序反解文本的 SHA 也满足这些等式，**不是**用文本 SHA 替代二进制 SHA。三板仅为编译对照。[通用成品检查](../../../build/scripts/check-elden-daily-image.py#L36-L60)只拦启用的 APSS，`disabled` 和 `reserved` 都不在其可用集合中；[专用检查](../../../upstream/scripts/check-sm8750-picks.py#L30-L36)才要求准确状态。反之，[vk216 B02](../../../build/reports/artifacts/daily-elden-20261230T152154Z/B02/audit.py.txt#L49-L53)和 [H09 实载检查](../../../build/reports/artifacts/daily-elden-20261230T152154Z/H09/window.diff.txt#L7-L11)明确只收 `disabled`；新试验须独立定义并审核期望，不能沿用旧门签收或放宽日用门。

**固定 CPU。** [主机四臂](../../../build/reports/artifacts/vk215-regressions-20261230/host.txt#L3-L10)在有无 #25、#26 时均为 SCMI 6+2；[窗口纯上游 / 移植](../../../build/reports/artifacts/window-75-f69035c/dt.tsv)的 CPU OPP 和 ICC 引用各 8/0，perf 8/8。#26 撤八核两类属性和两张表，不撤 perf。vk215 禁用 APSS 的三轮仍各有 6+2 条 OPP 首项失败。[CPU 专题](../../cpu-opp/reports/scmi-decision-20270101.md)中模拟重试能恢复策略，但逐档 30 次调频、ICC 写入 0 次；实机首个 errno 未证实，注册 `-19` 不是首错。带宽试验另固定 APSS `disabled`，单变 CPU 表和 ICC，收首错、provider 时序、实频与投票；本项不带入 SCMI 诊断或预查补丁。

## 上游评审提纲与停止条件

- **归 Qualcomm arm64 DT 原线程。** 2026-12-31 的[离线清单](../../../upstream/reports/artifacts/vk216-align-20261231/manifest.tsv#L23)记 Sasha Levin [PW 15026471](https://patchwork.kernel.org/project/linux-arm-msm/patch/20261126150048.2221469-1-sashal@kernel.org/) 为 `new`；[四树正贴](../../../upstream/reports/artifacts/vk216-align-20261231/matrix.tsv#L7)只证文本可贴。[P0 核对](../../../upstream/reports/vk216-p0-20261231.md#L19)记 Konrad 提及 Gunyah UID。MTP 的 external abort 不外推到 elden。以 2027-01-01 离线范围为限，未查最新线上版本、合入和后续评审。
- **不重复造件。** 本仓 `14c0d70383cf` 下限定两目录 174 枚纳管 `.patch`，按下方关键字仅命中[旧绑定](../../../dts/patches/local/apss-wdt-20261125/0001-dt-bindings-watchdog-qcom-add-sm8750-apss-wdt.patch)、[旧 `okay` 节点](../../../dts/patches/local/apss-wdt-20261125/0002-arm64-dts-qcom-sm8750-add-apss-watchdog.patch)和 #25；未命中 `reserved` 差分。前两件不重投，#25 留本地。该检索仅覆盖上述路径和关键字。
- **复用[已有英文回稿](../../../dts/drafts/elden-wdt-scmi-b3-20261231/apss-wdt-reply.txt)。** 只反馈同内核/ramdisk 的观测；向平台维护者确认哪些固件保留 APSS、如何识别 Linux 可用例外、谁承担复位保护。若仅 elden 固件有差异，先讨论板级或固件交接，不推广到全 SoC；若目标树已有等效处理，复核成品并停止重复投稿。只有独立驱动错误证据才另走 watchdog 或 SCM 维护者。补实机对照前不给 `Tested-by`；投前另核最新目标和原帖、收件人、披露范围、[正文门](../../../upstream/scripts/msg-style-check.py)及[用户二次核对门](../../../upstream/scripts/send-gate.sh)，补丁另核 DCO。

## 复跑与最小补证

仓根执行（Bash、Python 3、libfdt、dtc）。首条实际运行 4/4（Python 3.14.4、dtc 1.7.2）。[复核脚本](../scripts/test-apss.py)核旧启动分母、CPU 对照、三板 9 条状态及两类摘要关系；核 #24 后的树等于 vk215、#26 后的树等于 vk216、#25/#26 文件 SHA 与清单一致。另从 #25 取真实增量，合成最小 SoC DTS，内存编译默认/保留 × 有无覆盖四臂，分别调用 `enabled()` 和 `reserved()`。这不是重放上游补丁、完整成品检查或原始日志重采。无头英文回稿在临时副本前补空行以免正文首段被当成头部，风格检查 rc=0（正文 11 行、引用 0 行），不代表可发。

```bash
set -eu
python3 -B -Werror kernel/reliability-next/watchdog/scripts/test-apss.py -v
ref=14c0d70383cf
git ls-tree -r --name-only "$ref" -- kernel/dts kernel/sm8750 | rg -c '\.patch$'
git grep -lE 'watchdog@16410000|qcom,apss-wdt-sm8750|15026471' "$ref" -- \
    ':(glob)kernel/dts/**/*.patch' ':(glob)kernel/sm8750/**/*.patch'
(
    d=$(mktemp -d); trap 'rm -rf -- "$d"' EXIT
    reply=kernel/dts/drafts/elden-wdt-scmi-b3-20261231/apss-wdt-reply.txt
    (printf '\n'; git show "$ref:$reply") > "$d/reply.txt"
    tail -n +2 "$d/reply.txt" | cmp - "$reply"
    python3 -B kernel/upstream/scripts/msg-style-check.py --reply "$d/reply.txt"
)
```

后续独立试验，**未执行**：

1. 固定新基线和固件，按[构建入口](../../../build/scripts/build-kernel.sh)重建，保留 #26。用 #25 作日用参照；真正的默认 / SoC `reserved` 对照两侧都撤 #25，后者取核过版本与摘要的原件。固定 Image、配置、模块、ramdisk、cmdline、header 和其余 DT。三板反解并比 `dtc -s`，elden 仅该节点状态变化；核绑定、CPU 域与成品内 DTB，拒绝遮蔽或额外差异。
2. 每个新组合先过隔离的身份、[成品](../../../build/drafts/vk214-daily-acceptance.md#b02-成品反解和负例门)与 [Q01](../../../build/drafts/vk214-daily-acceptance.md#q01-qemu-引导pstore-v3-与-kdump-对照) 对照。下列命令只示意 `reserved` 臂的节点检查和[全链](../../../../device/scripts/qemu-full-chain-smoke.sh)；须有独立试验树和配套 initrd。核 UTS、EFI、`/init`、fbcon。virt 不模拟该 MMIO、固件权限和复位来源，需上机。

```bash
set -eu
: "${KDIR:?独立试验树}" "${SLIM:?本次配套 initrd}"
b=$KDIR/arch/arm64/boot
python3 -B kernel/upstream/scripts/check-sm8750-picks.py reserved \
    "$b"/dts/qcom/sm8750-{lenovo-elden,mtp,qrd}.dtb
bash device/scripts/qemu-full-chain-smoke.sh "$b/Image" "$SLIM"
```

3. 仅在另获准的设备窗口，独占租约、核生产恢复和整套匹配模块、走 [b 槽 RAM 启动闸](../../../../device/scripts/fb-boot.sh)。先验证 `reserved`；每臂目标 3 次独立 RAM 启动，异常即停并核回生产 UTS、boot_id、槽与哈希；重复冷启另计。**默认启用臂是已知风险负例，日用禁止启动**；无独立安全评审、早期取证和现场恢复条件就只做离线负例，明确缺少同版实机对照。
4. 留启动前后固件版本、实载 DT、串口 probe/异常 PC、ESR、FAR、`/init`、SSH 身份、绑定到的具体驱动及复位来源。若有[本地 PON 缓存](../../../build/patches/daily-elden-20261230T044140Z/H07/0001-elden-pmk8550-cache-pon-reason.patch#L210-L245)，只读对应启动的缓存，PMIC watchdog 位不等于 APSS bite。不盲读 MMIO、不开 watchdog 设备、不做停喂试验。即便 3/3 通过，也只证明该组合能启动和恢复，不证明固件接管或超时复位有效。
