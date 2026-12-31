# Elden 板级供电：两颗 eUSB2 转接器与 UFS（2027-01-01，UTC+8）

**生产 vk212 核对 5 个驱动、10 路输入、7 个不同的 LDO；40 个 RPMh 输出中 39 个能追到 VPH，唯独 S4G 的父输入未解。** 原厂 8/8 份匹配底树与日用描述一致：PMIH0108 和 PTN3222 共用 L15B/L5B，数据路径走 PTN3222。保留日用连接。给[已投系列](../../../dts/drafts/elden-dts-boot-draft-20261216/SENT.md)准备[仅补 PMIH0108 两路输入的增量](../patches/0001-elden-pmih0108-supplies.patch)，不把 S4G 猜接到 VPH，不扩大 USB 范围。增量未上机、未部署，未外发。

## 生产核看到了什么

04:46 以 elden 独占租约、桥锁和 [device-ctl](../../../../device/scripts/device-ctl) 核对 Linux `_b`。[原始读数](artifacts/rails-20270101/vk212.txt)的 UTS 含 `vk189`，完整串与[版本账 vk212](../../../build/versions/vk-registry.tsv#L322)匹配。经 `put` 整文件传[探针](../scripts/read-rails.sh)，核 SHA-256 后执行。采样两端 UDC 为 configured / high-speed，pstore 空。前后同一 boot，临时文件和目录已核不存在，终态 Linux `_b`、租约 free。只读 sysfs、debugfs 和槽状态，未重启、未切槽、未改电源或 UDC。

[逐消费者表](artifacts/rails-20270101/votes.tsv)同时核 OF phandle、驱动、`regulator_summary` 的缩进父链与消费者 `enable_count`。表内每条路径的最后一级都接 `vph_pwr`：

| 消费者（按列出的输入顺序） | LDO → 父级 | 本次使能计数 |
|---|---|---|
| M31 USB 高速 PHY：vdd / vdda12 | L2D → S1D / L3G → S7I | 1 / 1 |
| PTN3222：vdd1v8 / vdd3v3 | L15B → S3G / L5B → BOB1 | 1 / 1 |
| PMIH0108：vdd18 / vdd3 | L15B → S3G / L5B → BOB1 | 0 / 0 |
| UFS 主控：vcc / vccq | L17B → BOB2 / L1D → S7I | 1 / 1 |
| UFS PHY：vdda-phy / vdda-pll | L1J → S1D / L3G → S7I | 1 / 1 |

- [L15B](artifacts/rails-20270101/vk212.txt#L114-L120) 的 use/open 为 4/5，其中三票来自音频；[L5B](artifacts/rails-20270101/vk212.txt#L128-L130) 为 1/2。两颗转接器都绑定并取得供电，不能据此说两者都在使能，更不能把计数当电流或实测电压。USB PHY 的 `phys` 指向 NXP；PMIC 的零计数只对应本窗口。
- [L3G](artifacts/rails-20270101/vk212.txt#L63-L76) 为 5/13。USB 高速 PHY 和 UFS PLL 各一票，另有 PCIe 和 USB/DP PHY 消费者。两子系统供电并不独立；不能据此归因 USB 停机故障，更不能通过关 L3G 做隔离实验。
- [S4G](artifacts/rails-20270101/vk212.txt#L27-L38) 位于 `regulator-dummy` 下，use/open 0/0，无可见子项。`qcom-rpmh-regulator.c` 在投稿基线的 539、1473–1477 行将 PM8550VE 的 `smps4` 映到 `vdd-s4`。G 组缺 `vdd-s4-supply`，不是 D 组同名属性；它不在表中 UFS 的四条链上。不能从 Linux 的零计数推断其他处理器不用该轨。

## 原厂、投稿、增量和候选

1. 按[两镜像摘要](../../../../Android/archive/manifests/android-a-slot-r110-20261215/pre/sha256.txt)核对 15.10.259 `vendor_boot` 和 `dtbo`。使用[板级 overlay 51 的定位依据](../../../dts/reports/artifacts/t86-nt36536-v3-20261203/dtbo-forensics.txt#L22-L36)，复核 board-id `0002000b:0`。13 个底树中有 8 个 `qcom,msm-id` 对匹配，分别用 `fdtoverlay` 合并后按资源名核对，[8/8](artifacts/rails-20270101/stock.txt) 的 `usb-repeater` 都指外置 NXP，两颗转接器均指 L15B/L5B。原厂 USB PHY 还描述 `vdd_refgen` → L1F；vk218 的 M31 驱动只取 vdd 和 vdda12，**不主张供电描述全等**。S4G 节点和父节点未列供电，合并树中以单个 `*-supply` 引用 S4G 的仅 OCP notifier 的 `periph-6a4-supply`。这些是软件描述，不是八块板，也不是 ABL 实选记录或原理图。
2. 从[投稿基线](../../../dts/drafts/elden-dts-boot-draft-20261216/BASELINE.tsv) `ca0eb21c2777` 导出真实 include，顺贴原两枚后板 DTS blob `188c18655158`，再叠本地增量为 `e722a193683d`。`pmih0108.dtsi` 默认提供可用的 `phy@fd00`；[转接器驱动](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/phy/qualcomm/phy-qcom-eusb2-repeater.c#L125-L152)的取电与使能是两步，另核投稿基线 73–74、125–152、284、317–318 行。补输入而不是禁用节点，保留原厂与[板级参考](../../../dts/reference/upstream-pengyuluo/sm8750-lenovo-elden.dts#L909-L912)的描述；不仿照 QRD 把 `phys` 改指 PMIC。两臂的 HS PHY 都 disabled 且无 `phys`，与生产核不同。缺项版本的实际启动警告未证实。
3. [三组 Linux 对照](artifacts/rails-20270101/linux.txt)：投稿和增量的 dtc 诊断逐字相同，各 2 条警告。仅验 `qcom,snps-eusb2-repeater.yaml` 时两臂均无诊断；删 `#phy-cells` 有诊断，故意将 vdd3 接错到 L15B 则无诊断，但板级检查拒绝。新增引用令四个 UFS phandle 都偏移 2，解引用后的端点未变。[vk218 B01](../../../build/reports/artifacts/daily-elden-20261231T050528Z/B01/identity.tsv) 成品 DTB 另按摘要核验，10 路均与生产样本对齐。三组的 39 条 RPMh 父链均与实机一致，均缺 S4G。不是完整 `dtbs_check`、电气验证或候选实机签收。
4. 04:53 复核 [Patchwork 项目 92 同题检索](https://patchwork.kernel.org/api/1.2/patches/?project=92&q=sm8750-lenovo-elden)：14 条中最近为 15137116/15137115，均 `new`；[第一枚评论](https://patchwork.kernel.org/api/1.2/patches/15137115/comments/)仅 27510825 自动评审，非维护者要求。另一个文字问题成立：两臂 `/chosen` 均无子节点，但有两项 cells 和 `ranges`，不能称为空；ABL 必需性未证实。若修订，改说明，不借机更改引导。未改已发快照或批准件；增量的真机启动及 USB 恢复、S4G 物理走线和维护者反馈仍需分别核实。

## 复核（仓根）

```bash
set -euo pipefail
p=kernel/reliability-next/board-power
a=$p/reports/artifacts/rails-20270101
python3 -B "$p/scripts/test-rails.py"
python3 -B "$p/scripts/rails.py" | diff -u "$a/votes.tsv" -
shellcheck "$p"/scripts/*.sh
# 另需 pylibfdt、cpp、dtc/fdtoverlay、dt-validate、本地 Git 对象与 B01 或原厂包。
t=kernel/cache/src/mail-schedule-dts
python3 -B "$p/scripts/rail_trees.py" --linux "$t" | diff -u "$a/linux.txt" -
python3 -B "$p/scripts/rail_trees.py" --stock device/backup/official-rom-15.10.259 | diff -u "$a/stock.txt" -
python3 -B kernel/upstream/scripts/msg-style-check.py "$p/patches"
"$t/scripts/checkpatch.pl" --no-tree --strict --no-signoff "$p"/patches/*.patch
```

[六组离线回归](../scripts/test-rails.py)含保持总计数交换投票、同电压错轨、漏项、重复、身份漂移和恢复缺失。本次 dtc 1.7.2、dt-validate 2026.9。首次误用 B01 所在的日用仓，缺投稿基线，改用含原提交的 Git 对象库；[对照脚本](../scripts/rail_trees.py)先验提交，不用宿主头文件或相近提交替代。初稿缺独立 `---` 分隔行，风格检查把 diff 算进正文；整理后风格 GREEN、checkpatch 0/0/0。仅本地对照，不代签 DCO。

现场须先核 B01 的 Image、slim 和 DTB，再跑[全链对照](artifacts/rails-20270101/qemu.txt)（本次 13 秒 4/4，只验证通用启动）。下列命令与上段共用变量。设备侧仅在[无人值守边界](../../../../device/reports/unattended-device-decision-20261231.md)内运行；不接受改目标、改槽或复用失败样本。

```bash
b=kernel/build/reports/artifacts/daily-elden-20261231T050528Z/B01/identity.tsv
for k in IMAGE SLIM DT; do
    f=$(awk -v key="$k" '$1==key{print $2}' "$b")
    h=$(awk -v key="${k}_SHA256" '$1==key{print $2}' "$b")
    printf '%s  %s\n' "$h" "$f" | sha256sum -c -
done
bash device/scripts/qemu-full-chain-smoke.sh "$(awk '$1=="IMAGE"{print $2}' "$b")" "$(awk '$1=="SLIM"{print $2}' "$b")"
o=$(mktemp -d device/out/rails.XXXXXXXX)
dev-lease run elden:rails -s elden -- bash "$p/scripts/collect-rails.sh" >"$o/vk212.txt"
python3 -B "$p/scripts/rails.py" "$o/vk212.txt" | diff -u "$a/votes.tsv" -
```
