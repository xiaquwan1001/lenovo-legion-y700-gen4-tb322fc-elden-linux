# dt-fixdts-20261203 — T82 fix-dts 备件（D03 / D15+D16 / D28+D29）

> **★2026-12-03 设备窗结论**：`0003`（D28+D29）**判 FAIL（不得落地）** —— 上机新增 10 条
> `arm-smmu 15000000.iommu: Unhandled context fault … cbfrsynra=0x800`（基线同判据 = 0）；
> `0002`（D15+D16）新增 `q6apm-dai … SMR mask 0x80 out of range for SMMU (0x2)`（基线无）⇒ 不得落地；
> `0001`（D03）现象正常但需单独冷起复验。全账 `archive/20261219-reports-old/t82-fixdts-device-20261203.md`。

> 轮次：2026-12-03。来源 = `archive/20261219-reports-old/t82-fixdts-deviceplan-20261201.md`（逐条改法/风险已定稿）、
> `versions/dt-conformance-ledger.tsv` 的 7 条 `fix-dts`、`archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md` §2.2。
> 本目录 = **设备侧备件**（等设备窗用），**不是**上游系列，**不进 `patches/upstream/`、不外发**。
> 详细取证与判据 = `archive/20261219-reports-old/t82-fixdts-prep-20261203.md`；日志 = `out/dt-fixdts-20261203/logs/`。
> 生成基线：`build/replay-20261129/pristine-7.3.6` 的 HEAD `a6726a2def8f12b625e851930149c6be8fa82146`，
> schema 基线 tag `v7.3.6-base`。三枚补丁均在该 HEAD 上生成、在该 HEAD 上 `git apply --check` 通过。

## 0. 三枚补丁一览

| 文件 | 台账条目 | 改动 | run C 诊断 | 硬件行为是否可判 |
|---|---|---|---|---|
| `0001-dts-sm8750-gcc-power-domains-cx-only.patch` | D03 | `sm8750.dtsi` gcc `power-domains` 两条（CX+MX）→ **只 CX** | 45 → 44（−1） | 只能上机 |
| `0002-dts-elden-drop-q6apmdai-iommus-override.patch` | D15 + D16 | 板文件删掉 `&q6apmdai { iommus = 4 条 }` 覆盖 ⇒ 回落到 dtsi 的 2 条（`0x1001 0x80` / `0x1041 0x20`） | −2 | 只能上机 |
| `0003-dts-elden-mdss-iommus-upstream-shape.patch` | D28 + D29 | 板文件删 `/delete-property/ iommus`（mdss 恢复 dtsi 的 `0x800 0x2`）+ 删 `&mdss_mdp { iommus }` 覆盖与其注释 | −2 | 只能上机 |

三枚合起来：**run C（纯上游 v7.3.6 schema）45 → 40，消失在编的正好是这 5 条，0 条新增**；
run A（树内原样 binding）保持 **1 条**（= `tn@109ab000` 的 `arm,primecell-periphid`，与本批无关），
即「不改日常线的绿态」。逐枚归因与残留 40 条清单见 `out/dt-fixdts-20261203/logs/attribution-runC.txt`、
`…/after-runC-diag.txt`。

## 1. 怎么用

```bash
cd <内核树>            # 必须是含本板 DTS 的树（HEAD ≥ a6726a2de）
git apply --check /home/xuqianhui/y700-elden/patches-userland/dt-fixdts-20261203/0001-*.patch
git apply         /home/xuqianhui/y700-elden/patches-userland/dt-fixdts-20261203/000{1,2,3}-*.patch
```

- 三枚互不重叠（0001 只动 `sm8750.dtsi`；0002/0003 动板文件的不同 hunk，可任意顺序/单独应用）。
- 单独应用已被逐一实测归因（见 §3），所以设备窗可以**一枚一枚上机**（推荐顺序 0003 → 0002 → 0001：
  显示面风险最高、先验；音频次之；gcc PD 影响面最广、最后上）。
- 若树 HEAD 已前移导致 hunk 偏移：`git apply -3` 或按本节 §2 的 `改法/回滚行` 手改（每枚只有 1–2 行）。
- **不 commit、不 push**：这三枚是设备侧备件，审批走设备窗；若要进主线，先按 `TASKS/README.md` §7 的
  M 系列口径重新评估（D03/D15/D16 是 SoC dtsi/sound 系列，D28/D29 需与 msm 维护者谈附件归属）。

## 2. 逐枚：改了什么 / 为什么 / 风险 / 回滚行

### 0001 — D03 gcc `power-domains` 裁成 CX

- 改法（`sm8750.dtsi` gcc 节点）：
  ```diff
  -			power-domains = <&rpmhpd RPMHPD_CX>,
  -					<&rpmhpd RPMHPD_MX>;
  +			power-domains = <&rpmhpd RPMHPD_CX>;
  ```
  **不整行删**：上游 `qcom,sm8750-gcc.yaml` 把 `power-domains` 列入 `required`（现值 = 单条 CX），
  整行删会换一条 `'power-domains' is a required property` 诊断。改法 = 回到「1 条 CX」这个 binding 形状。
- 为什么必须上机：驱动 `drivers/clk/qcom/gcc-sm8750.c` 不消费 PD（`grep rpmhpd|power_domain` = 0 命中），
  裁掉 MX 只是**去掉一个驱动从不读的投票**——但 MX 挂着显示/GPU 级电压轨，"不读"不等于"不必要"，
  GDSC 链路是否依赖这枚投票只能实测。
- 风险（裁错时）：GCC 或其子域 probe 失败 ⇒ 级联打挂 pcie/ufs/DispCC 的 parent 时钟。
  dmesg 关键字 `clk: failed to enable`、`ufs` timeout、`pcie` link down；极端时**无根文件系统卡 boot**。
- 回滚行：`git apply -R 0001-dts-sm8750-gcc-power-domains-cx-only.patch`
  （或手改回两行；只要 `power-domains` 至少 1 条，schema 侧不回退成缺必填）。

### 0002 — D15/D16 `&q6apmdai` 4 条 iommus 覆盖删掉（回 dtsi 两条）

- 改法（板文件，整块删除）：
  ```diff
  -&q6apmdai {
  -	/* Exact IDs avoid probing mask widths while preserving boot mappings. */
  -	iommus = <&apps_smmu 0x1001 0>, <&apps_smmu 0x1081 0>,
  -		 <&apps_smmu 0x1041 0>, <&apps_smmu 0x1061 0>;
  -};
  ```
  合并后 DTB 实测（`out/dt-fixdts-20261203/merged-dtb-after.dts`）：
  `compatible = "qcom,q6apm-dais"; iommus = <0x29 0x1001 0x80 0x29 0x1041 0x20>;` = dtsi 原生两条。
- 为什么必须上机：消费方是 SMMU stream mapping（`of_iommu_configure` → apps_smmu），不是 ASoC 代码；
  4 条是本地为绕 ADSP 音频 probe mask 宽度写的，哪几条真在用没证据。裁到 2 条后若 `0x1081`/`0x1061`
  实际被 ADSP 固件用到 ⇒ 音频面掉。
- 风险：播放/录音静音；`q6apm`/`q6apm-dais` probe defer 或 fail；`arm-smmu 15000000.iommu: Unhandled context fault`。
  不炸系统，可回滚。
- 回滚行：`git apply -R 0002-dts-elden-drop-q6apmdai-iommus-override.patch`。

### 0003 — D28/D29 mdss `iommus` 回上游形状

- 改法（板文件）：
  ```diff
   &mdss {
   	memory-region = <&splash_mem>;
  -	/delete-property/ iommus;
   	status = "okay";
   };

  -/* Keep the SMMU attachment on the DPU child as in the authoritative DTB. */
  -&mdss_mdp {
  -	iommus = <&apps_smmu 0x800 0x2>;
  -};
  ```
  合并后 DTB 实测：mdss 有 `iommus = <0x29 0x800 0x02>`，DPU 无 `iommus`（= 上游 binding 要求的形状）。
- 为什么必须上机：`iommus` 决定 `of_dma_configure` 给哪个 master 设备建 SMMU 附件；挂父节点 vs 挂 DPU 子节点
  改变 attach 时机与故障域归属。下游 DT 之所以写成"挂 DPU"，上游回的是"挂 mdss"——两者硬件行为差异
  在 SMMU/显示面，QEMU 无 mdss/apps_smmu，判不了。
- 风险（改回后显示链断）：**黑屏** / `msm_drm_bind` 失败打 `-517` defer 环 / `arm-smmu` context fault
  （stream `0x800`）/ ABL splash 交接后 fbcon 绑死 fb。属「不亮屏可回滚」级，但复验必须含 ABL→kernel 全链，
  不能只看 warm kexec（`PITFALLS #166`：warm 复位会粘 Q28 坏态）。
- 回滚行：`git apply -R 0003-dts-elden-mdss-iommus-upstream-shape.patch`。

## 3. 合规半边：实测数字（改前 45 → 改后 40）

跑法 = 复刻 `scripts/gate-board-dts-pure-upstream.sh` 的 run A / run C（脚本 `out/dt-fixdts-20261203/run-dtbs.sh`，
每轮 `make -j6 … CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb`，每轮删 `processed-schema.json`，`PITFALLS #696`）。

| 态 | run A（日常线 binding） | run C（纯上游 v7.3.6 schema） | 日志 |
|---|---|---|---|
| 改前（HEAD 原样） | 1 | **45** | `logs/before-run{A,C}.log` |
| 三枚全打 | 1 | **40** | `logs/after-runA.log` / `logs/after-runC.log` + `final-runA.log` |
| 只打 0001 | — | 44（−1，只 D03） | `logs/only-0001-runC.log` |
| 只打 0002 | — | 43（−2，只 D15/D16） | `logs/only-0002-runC.log` |
| 只打 0003 | — | 43（−2，只 D28/D29） | `logs/only-0003-runC.log` |
| 三枚全打 + 只撤 §3.1 那 4 个放宽（**设备窗目标态**） | **1** | —（runA4 模式） | `logs/after-runA4.log` |

- 消失的 5 条 = 台账 D03 / D15 / D16 / D28 / D29 各 1 条，**新增 0 条**（差集全文 `logs/diff-before-after-runC.txt`）。
- dtc `W=1` warning 两轮都是 2 条（`splash_region` unit name、`dsi@ae96000` addr_size），与本批无关、未被触发/掩盖。
- 残留 40 条的**分类计数**：缺 schema 13 / 裸字节属性无类型 14 / 属性名不在 binding 7 / `Unevaluated` 5 /
  `oneOf` 条件 1 ⇒ 等于 conformance 报告 §2.1 的 45 条减掉「3 条 too long + 1 条 required + 1 条 unevaluated」。
  台账里剩下的 2 条 `fix-dts`（D37 / D41）按要求**不动 DT 行**，故仍在残留里。

### 3.1 配套动作（本目录不含，单独一步）

这三枚只改 DTS。为它们兜底的 4 个本地 binding 放宽在设备窗里应同时回退（deviceplan §1.2 / §3.2 的"最小动作"），
否则「DT 合规」与「binding 放宽」两份事实并存：

```bash
git checkout v7.3.6-base -- \
  Documentation/devicetree/bindings/clock/qcom,sm8750-gcc.yaml \
  Documentation/devicetree/bindings/sound/qcom,q6apm-dai.yaml \
  Documentation/devicetree/bindings/display/msm/mdss-common.yaml \
  Documentation/devicetree/bindings/display/msm/qcom,sm8650-dpu.yaml
```

为什么没塞进补丁里：本目录的交付面是「DTS 源上的三份 diff」；binding 回退是纯本地回退（可机判、可独立回滚），
且 run C 本身已经把这 4 个文件回退到 `v7.3.6-base` 后再出数字 —— 也就是说 §3 的 45→40 已经是
「DT 修好 + 放宽撤掉」口径下的结果，不存在"靠放宽兜住"的成分。

反过来也实测过（`runA4` 模式）：**日常线 binding + 三枚补丁 + 只撤这 4 个放宽 = 仍是 1 条**
（`logs/after-runA4.log` 唯一那条仍是与本批无关的 `tn@109ab000`）⇒ 撤放宽这一半单独做也不会把日常线门打红。
只打 DTS 补丁、不撤放宽时同样是 1 条（`logs/final-runA.log`）——但那只是"没变红"，拿不到"合规"结论。

## 4. 设备窗探针（三枚都要上机；QEMU 判不了）

**为什么 QEMU 判不了（三枚通用，先立总论）**：`scripts/qemu-full-chain-smoke.sh` 用的是
`-M virt,acpi=off`（脚本 `:73`），机器模型 `linux,dummy-virt` 用 QEMU 自产的 DT，**根本不加载 sm8750 的 DTB**；
gcc/rpmhpd/apps_smmu/mdss/q6apm 这些节点在 QEMU 拓扑里都不存在 ⇒ 本批的**硬件行为半边一条都判不了**
（可机判的只有合规半边 = §3 的 dtbs_check，那不是"硬件正确"证据，不冒充上机验收）。

### 0001（D03）— 冷起 + 时钟链/存储存活

```bash
scripts/device-ctl ssh 'dmesg | grep -Ei "gcc|clk: |ufs|pcie|dispcc|gdsc"'
scripts/device-ctl ssh 'findmnt -no SOURCE,FSTYPE / ; cat /proc/uptime'
scripts/device-ctl ssh 'dmesg | grep -Ec "clk: failed to enable|ufs.*(timeout|error)"; ls /sys/kernel/debug/clk >/dev/null 2>&1 && echo debugfs-ok'
```
判据 = ① `gcc-sm8750` probe 成功（无 probe 失败/`-517` 环）；② 根文件系统仍从 UFS 挂上、可读写
（`findmnt` 有值 + `touch /tmp/x && rm /tmp/x`）；③ 无 `clk: failed to enable`、无 `ufs … timeout`、无 `pcie` link down。
任一不满足 ⇒ MX 是必需的，按 §2 回滚 0001（改法 B：走 `clk/qcom` 系列，先问 maintainer）。

### 0002（D15/D16）— 冷起 + 放音 + SMMU 故障面

```bash
scripts/device-ctl ssh 'dmesg | grep -Ei "q6apm|q6prm|adsp|gpr|arm-smmu.*(fault|context)"'
bash scripts/audio-path-verdict.sh --go          # 三段判据（数字/声学/阴性），约 15 s
scripts/device-ctl ssh 'dmesg | grep -Ei "Unhandled context fault|arm-smmu" | tail -20'
```
判据 = ① `q6apm`/`q6apm-dais` probe 成功、`sound` 卡注册（`aplay -l` 有 PCM / `pactl list short sinks` 非空）；
② `scripts/audio-path-verdict.sh --go` **PASS**（数字 Δ ≥ 30 dB、声学 Δ ≥ 3 dB、band_frac ≥ 0.5、阴性 ≤ 2 dB）；
③ 放音期间无 `arm-smmu … Unhandled context fault`（若出现，记 fault 里的 stream id —— 落在 `0x1081`/`0x1061`
即证明第 3/4 条流必需 ⇒ 回滚 0002 并转 `sound/soc/qcom` 系列）。

### 0003（D28/D29）— **冷起（非 warm）** + 显示/DPU 故障面

```bash
scripts/device-ctl ssh 'dmesg | grep -Ei "msm|mdp|dpu|mdss|arm-smmu|drm" | tail -60'
scripts/device-ctl grab out/device-ctl/fixdts-d28/after.png     # 桌面/首屏是否起来
scripts/device-ctl ssh 'dmesg | grep -Ei "Unhandled context fault|msm_drm_bind|-517" | tail -20'
```
判据 = ① `msm_drm_bind` 成功、panel probe 完成、fbcon/桌面出字（截图非全黑）；② 无
`arm-smmu … Unhandled context fault`（尤其 stream `0x800`）；③ 无 `msm-mdss` probe 失败、无 `-517` defer 环；
④ DP 侧顺带验（板注释里 DP0 依赖 `msm_drm_bind` 成功）：插 DP 屏 → `dmesg | grep -Ei "msm_dp|edid"` 有 EDID 长度。
必须从 **ABL 全链冷起**（`fastboot boot` 或正常重启，不用 warm kexec），否则 Q28 坏态会冒充本补丁的故障。

## 5. 未做 / 边界

- 未 commit、未 push、未写设备、未外发；未动 `scripts/`、`TASKS/`、`INDEX.md`、`versions/` 台账（台账的递减
  只在设备窗验收后由收口轮写，避免"未上机就记账"）。
- D37 / D41 按要求 DT 行不动（deviceplan：不删，走驱动+binding 联合系列）。
- 三枚补丁**没有**经过 `scripts/gate-board-dts-pure-upstream.sh` 本身（门的入口恒取 HEAD，不能先把补丁打进去）；
  本轮用同口径的 `out/dt-fixdts-20261203/run-dtbs.sh` 复刻 run A/run C，并保持 `versions/dt-pure-upstream-baseline.tsv`
  **未被写入**（该账本只由门写）。

## 状态（2026-12-03 定案）
- `0002-dts-elden-drop-q6apmdai-iommus-override.patch` = **REJECTED**：删覆盖后 `q6apm-dai` 的 SMR 掩码 `0x80` 超出本机 `smr_mask_mask=0x2`（`arm-smmu.c:1524-1528`）⇒ 失去 IOMMU 附件。理由与证据 = `TASKS/next/T82.md` D15/D16 段。
- `0003-dts-elden-mdss-iommus-upstream-shape.patch` = **REJECTED**（2026-12-03 上机 FAIL：新增 10 条 `stream 0x800` SMMU fault）。
- `0001-dts-sm8750-gcc-power-domains-cx-only.patch` = 上机 **GOOD**（12 分钟冷起，见 `archive/20261219-reports-old/t82-0001-coldboot-device-20261203.md`）。

## 5. `0004`（2026-12-04 新增，驱动侧候选，**不是 DTS 改动**）

`0004-iommu-arm-smmu-map-boot-framebuffer-mdss-master.patch` —— 让 **0003 可复测**的前置：

- 0003 判红的根因不是 DT 写错，而是本机内核里一条 **fork-local** 的 SMMU 显示 hack
  （`arm_smmu_map_boot_framebuffer()`，来自 `3a3f694f2`「elden payload v2」，**不在上游**）只在
  IOMMU master 是 `qcom,sm8750-dpu` 这个 *device node* 时才给 `splash_region` 建恒等映射，
  且 `memory-region` 只从 `dev->parent` 取。0003 把 master 换成 `display-subsystem@ae00000` ⇒
  gate 早退 ⇒ ABL 遗留扫描出（物理 `0xfc800f00…`）落进空域 ⇒ 10 条 `TF`（`fsr=0x402`, `cbfrsynra=0x800`）。
- 0004 = 两处小改（`arm-smmu.c` 接受 mdss 也是 master 且先看自身 `memory-region`；`msm_iommu.c`
  的 splash 预订同样先看自身）。**必须先打 0004（重建内核）再上 0003**，顺序反了会复现同一批 fault。
- 全账（`file:line`、SID 展开、三分类、三道门原始读数）= `archive/20261219-reports-old/t82-0003-smmu-stream-20261204.md`。
- 边界：这是**本机规避**，不进 `patches/upstream/`、不外发；上游化要把「平台特例」换成通用机制（见报告 §7）。
- 状态：**未上机**（本 lane 纯主机只读，零设备操作）。三道门绿：`git apply --check` rc=0、
  `checkpatch --strict` 0/0/0、`msg-style-check` GREEN。
