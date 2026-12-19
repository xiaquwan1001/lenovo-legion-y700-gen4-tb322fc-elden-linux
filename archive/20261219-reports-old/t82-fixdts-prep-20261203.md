# T82 fix-dts 备件（D03 / D15+D16 / D28+D29）：三枚 DT 补丁 + 合规半边实测 45→40 + 设备窗探针

> 轮次：2026-12-03。**只写四类产物**：`patches-userland/dt-fixdts-20261203/`（3 枚 diff + README）、
> `out/dt-fixdts-20261203/`（跑法脚本 + 全部日志 + 落地 DTB 反编译）、本报告、临时 worktree `/tmp/dtfix20261203/`。
> **未 commit / 未 push / 未碰设备 / 未外发**；未动 `scripts/`、`TASKS/`、`INDEX.md`、`versions/` 台账。

## 0. 一句话

按 `archive/20261219-reports-old/t82-fixdts-deviceplan-20261201.md` 的定型改法，把台账 7 条 `fix-dts` 里能做 DT 侧最小动作的 **5 条**
（D03、D15、D16、D28、D29）做成 **3 枚可单独应用、可单独回滚的 unified diff**；
在 `a6726a2def8f…`（`v7.3.6-base` 基线）上实测 **run C（纯上游 schema）45 → 40**，消失在编的正好是这 5 条、**新增 0 条**，
日常线 run A 保持 1 条不变；**硬件行为半边三枚都判不了 QEMU**，已给逐枚设备窗探针与判定阈值。

## 1. 范围核对

台账 `修法=fix-dts` 现查 7 条（`awk -F'\t' '$7=="fix-dts"' versions/dt-conformance-ledger.tsv`）：

| 台账 | 本批处置 | 产物 |
|---|---|---|
| D03 | 出补丁 | `0001-dts-sm8750-gcc-power-domains-cx-only.patch` |
| D15 + D16 | 同一因，合并出补丁 | `0002-dts-elden-drop-q6apmdai-iommus-override.patch` |
| D28 + D29 | 同一块代码（`/delete-property/` + DPU 覆盖），合并出补丁 | `0003-dts-elden-mdss-iommus-upstream-shape.patch` |
| D37 / D41 | **按 deviceplan 不动 DT 行**（属「驱动 + binding 联合系列」，删了改运行时行为） | — |

`archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md` §2.2 与台账逐条对表：D03 = `clock-controller@100000` 的
`power-domains` 2 条 / D15 = `service@3 (qcom,q6apm)` 的 `dais:iommus` 4 条 / D16 = `dais (qcom,q6apm-dais)` 的
`iommus` 4 条 / D28 = `display-subsystem@ae00000` 缺必填 `iommus`（板 `/delete-property/` 删掉）/
D29 = `display-controller@ae01000` 的 `iommus` unevaluated。**本批 5 条诊断全部在本轮 before 日志里逐条复现**（§3）。

## 2. 方法与可复现

- 树：`build/replay-20261129/pristine-7.3.6`（日常线），HEAD `a6726a2def8f12b625e851930149c6be8fa82146`
  （`msm/adreno: a830 chip id …`），schema 基线 tag `v7.3.6-base`。**只读引用**：另建 `/tmp/dtfix20261203/wt`（`worktree add --detach HEAD`），
  主工作区一行未动。
- 为什么不用门本身：`scripts/gate-board-dts-pure-upstream.sh` 的入口恒是 `worktree add --detach HEAD`，
  没有「先把补丁打进去」的入口。所以按它的口径写了一支同构脚本 `out/dt-fixdts-20261203/run-dtbs.sh`：
  每轮 `git checkout --force HEAD` + `git clean -ffdq` → 打补丁（可选）→ run A 原样 / run C 把
  `git diff --name-status v7.3.6-base HEAD -- Documentation/devicetree/bindings` 现算的 18 个 `M` checkout 回 tag、
  6 个 `A` 删掉 → `rm -f $OBJ/Documentation/devicetree/bindings/processed-schema.json`（`PITFALLS #696`）→
  `make -j6 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=… CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb`
  → 计数口径 `^arch/[^:]*\.dtb: `（与门一致；rc 不作判据）。
- 跑出来的 binding 回退清单 = **18 M + 6 A**（`out/dt-fixdts-20261203/logs/*-binding-state.tsv`），与门脚本数组一致。
- 预算：`build-slot take y700-elden:t82-fixdts-prep --jobs 6`（id `092724-2551811-y700-elden_t82-fixdts-prep`），
  单轮 ≈ 40 s，共 9 轮 ≈ 6 min（含 defconfig）。
- 不写门的账本：`versions/dt-pure-upstream-baseline.tsv` 未被触碰（该账本只由门写；本轮跑完 `git status` 可验）。

复现一条命令：

```bash
build-slot take y700-elden:t82-fixdts-prep --jobs 6
bash out/dt-fixdts-20261203/run-dtbs.sh runC /tmp/x/after.log "$PWD/patches-userland/dt-fixdts-20261203"
bash out/dt-fixdts-20261203/run-dtbs.sh runA4 /tmp/x/after4.log "$PWD/patches-userland/dt-fixdts-20261203"
build-slot drop <槽位 id>
```

## 3. 合规半边：改前 45 → 改后 40（逐条归因 + 残留清单）

| 态 | run A | run C | 日志（`out/dt-fixdts-20261203/logs/`） |
|---|---|---|---|
| 改前（HEAD 原样，无补丁） | **1** | **45** | `before-runA.log` / `before-runC.log` |
| 三枚全打 | **1** | **40** | `final-runA.log`（+`after-runA.log`）/ `after-runC.log` |
| 三枚全打 + 只撤本批 4 个放宽 binding（**设备窗目标态**） | **1** | —（`runA4`） | `after-runA4.log` |
| 只打 0001 | — | 44 | `only-0001-runC.log` |
| 只打 0002 | — | 43 | `only-0002-runC.log` |
| 只打 0003 | — | 43 | `only-0003-runC.log` |

**消失的 5 条（= 台账 D03/D15/D16/D28/D29，逐条原文，见 `logs/diff-before-after-runC.txt`）**：

1. `clock-controller@100000 (qcom,sm8750-gcc): power-domains: [[36, 0], [36, 8]] is too long` — D03
2. `service@3 (qcom,q6apm): dais:iommus: [[41, 4097, 0], …4 项] is too long` — D15
3. `dais (qcom,q6apm-dais): iommus: [[41, 4097, 0], …4 项] is too long` — D16
4. `display-subsystem@ae00000 (qcom,sm8750-mdss): 'iommus' is a required property` — D28
5. `display-controller@ae01000 (qcom,sm8750-dpu): Unevaluated properties are not allowed ('iommus' was unexpected)` — D29

**新增 0 条**（`comm` 差集为空，`logs/diff-before-after-runC.txt`）。
**残留 40 条**全文 = `logs/after-runC-diag.txt`；分类：缺 schema 13 / 裸字节属性无类型 14 / 属性名不在 binding 7 /
`Unevaluated not allowed` 5 / `oneOf` 条件失败 1 = 40，正好是 conformance §2.1 的 45 条减掉
「3 条 too long + 1 条 required + 1 条 unevaluated」。**残留里仍含 D37/D41 各 1 条**（按要求不删 DT 行）。
dtc `W=1` warning 每轮恒 2 条（`splash_region` unit name、`dsi@ae96000` addr_size），本批未触发/未掩盖任何一条。

**落地 DTB 反编译实测**（`make` 产物 → `obj/scripts/dtc/dtc -I dtb -O dts`，存 `out/dt-fixdts-20261203/merged-dtb-after.dts`）：

| 节点 | 打补丁后 DTB 里的真实值 |
|---|---|
| `clock-controller@100000` | `power-domains = <0x24 0x00>;`（单条 CX） |
| `display-subsystem@ae00000` | `iommus = <0x29 0x800 0x02>;`（父节点持有） |
| `display-controller@ae01000` | 无 `iommus` |
| `q6apm-dais` 的 `dais` | `iommus = <0x29 0x1001 0x80 0x29 0x1041 0x20>;`（dtsi 两条） |

## 4. 三枚补丁（改法 / 为什么这么改 / 回滚）

逐条风险与回滚行写在 `patches-userland/dt-fixdts-20261203/README.md` §2（每枚一段），此处只记要点：

- **0001（D03）**：`sm8750.dtsi` gcc 的 `power-domains` 由 `CX, MX` 裁成单条 `CX`。**不整行删** —— 上游
  `qcom,sm8750-gcc.yaml` 把 `power-domains` 列进 `required`（现值单条 CX），整行删只会换一条 required 诊断。
  注意 pristine 上游 dtsi 的这个节点**本来没有** `power-domains`（表观矛盾，deviceplan §7 残留风险 2 已登记），
  本轮不深挖，只取「1 条 CX」这个能被上游 binding 接受的形状。
- **0002（D15+D16）**：板文件整块删 `&q6apmdai { iommus=4 条 }` 覆盖 ⇒ 回落到 dtsi 的 `0x1001 0x80`/`0x1041 0x20`。
  第 3/4 条流（`0x1081`/`0x1061`）是否被 ADSP 固件真用到，只能设备窗放音验。
- **0003（D28+D29）**：板文件删 `/delete-property/ iommus;`（mdss 恢复 dtsi 的 `0x800 0x2`）+ 删
  `&mdss_mdp { iommus }` 覆盖与「Keep the SMMU attachment on the DPU child…」注释 ⇒ 回到上游 binding 要求的形状。
  这枚改变 SMMU 附件挂载点，是显示面唯一有黑屏风险的改动。

每枚的 `回滚行` = `git apply -R <该枚 patch>`（README §2 逐枚给出）。三枚互不重叠：
0001 只动 `sm8750.dtsi`，0002/0003 动板文件的不同 hunk，可单独打、单独回滚、单独上机。

**配套（本目录不含）**：deviceplan §1.2/§3.2 的"最小动作"还含「撤掉兜底的 4 个本地 binding 放宽」，
命令列在 README §3.1（`git checkout v7.3.6-base -- <4 个 yaml>`）。这部分没塞进补丁，因为本批交付面是
「DTS 源上的三份 diff」；而 run C 已经把这 4 个文件回退后出数字，所以 §3 的 45→40 已是「DT 修好 + 放宽撤掉」口径。
`runA4` 那一行进一步证明：**日常线 binding + 三枚补丁 + 只撤这 4 个放宽 = 仍 1 条**，撤放宽这半边单独做也不会打红门。

## 5. 设备窗探针（逐枚）+ 为什么 QEMU 判不了

**总论（三枚通用）**：`scripts/qemu-full-chain-smoke.sh` 用 `-M virt,acpi=off`（脚本 `:73`），机器模型
`linux,dummy-virt` 用 QEMU **自产的 DT**，不加载 sm8750 的 DTB；gcc/rpmhpd/apps_smmu/mdss/q6apm 在 QEMU 拓扑里
都不存在 ⇒ 本批的**硬件行为半边 QEMU 一条都判不了**。可机判的只有合规半边（§3 的 dtbs_check，已跑），
但那**不是**硬件正确证据，不当上机验收用。

### 0001（D03）

```bash
scripts/device-ctl ssh 'dmesg | grep -Ei "gcc|clk: |ufs|pcie|dispcc|gdsc"'
scripts/device-ctl ssh 'findmnt -no SOURCE,FSTYPE /'
scripts/device-ctl ssh 'dmesg | grep -Ec "clk: failed to enable|ufs.*(timeout|error)"'
```
- 判定：① `gcc-sm8750` probe 成功（无 fail / 无 `-517` defer 环）；② 根文件系统仍从 UFS 挂上且可写
  （`findmnt` 有值 + `touch/rm` 一次）；③ 上面 `grep -c` = **0**；④ `dmesg | grep -Ei 'dispcc|gdsc'` 无失败。
- 任一不满足 ⇒ **MX 是必需的**：回滚 0001，改法转 B（`clk/qcom` 系列：binding + dtsi + 驱动说明，先问 maintainer）。
- 为什么 QEMU 判不了：`-M virt` 无 gcc/rpmhpd 节点，`power-domains` 消费面（rpmhpd 投票）在 QEMU 里为空。

### 0002（D15+D16）

```bash
scripts/device-ctl ssh 'dmesg | grep -Ei "q6apm|q6prm|adsp|gpr|arm-smmu.*(fault|context)"'
bash scripts/audio-path-verdict.sh --go                       # 三段机器判据，约 15 s
scripts/device-ctl ssh 'dmesg | grep -Ei "Unhandled context fault" | tail -20'
```
- 判定：① `q6apm`/`q6apm-dais` probe 成功、`pactl list short sinks` 非空；② `audio-path-verdict.sh --go` **PASS**
  （数字 Δ ≥ 30 dB、声学 Δ ≥ 3 dB、`band_frac` ≥ 0.5、阴性 ≤ 2 dB —— 阈值与实测基线见
  `archive/20261219-reports-old/audio-path-verdict-20261201.md`）；③ 放音期间无 `arm-smmu … Unhandled context fault`。
- 若出现 context fault：记 fault 里的 stream id —— 落在 `0x1081`/`0x1061` 即证明第 3/4 条流必需 ⇒ 回滚 0002，
  转 `sound/soc/qcom` 系列（binding `maxItems` 放宽要附实测 stream 证据），并删本地 `qcom,q6apm-dai.yaml` 的放宽。
- 为什么 QEMU 判不了：无 ADSP、无 apps_smmu，SMMU stream mapping 不存在。

### 0003（D28+D29）

```bash
# 必须 ABL 全链冷起（fastboot boot / 正常重启），不要 warm kexec（PITFALLS #166：warm 会粘 Q28 坏态）
scripts/device-ctl ssh 'dmesg | grep -Ei "msm|mdp|dpu|mdss|arm-smmu|drm" | tail -60'
scripts/device-ctl grab out/device-ctl/fixdts-d28/after.png    # 首屏是否真起
scripts/device-ctl ssh 'dmesg | grep -Ei "Unhandled context fault|msm_drm_bind|-517"'
```
- 判定：① `msm_drm_bind` 成功、panel probe 完成、截图非全黑（可加 `device-ctl assert-color` 断一个已知像素）；
  ② 无 `arm-smmu … Unhandled context fault`（尤其 stream `0x800`）；③ 无 `msm-mdss` probe 失败 / 无 `-517` 环；
  ④ 顺带 DP：插 DP 屏后 `dmesg | grep -Ei "msm_dp|edid"` 有 EDID（板注释记录 DP0 依赖 `msm_drm_bind` 成功）。
- 黑屏/`-517`/fault ⇒ 回滚 0003（`git apply -R`），恢复下游形状并重跑同一探针取证。
- 为什么 QEMU 判不了：无 mdss/apps_smmu，`of_dma_configure` 的附件挂载点差异在 QEMU 里无法体现；
  QEMU 能出的字来自 ramfb/dummy 显示，与本板 mdss 驱动链无关。

## 6. 建议的设备窗顺序与预算

推荐 **0003 → 0002 → 0001**（按故障面从小到大倒着上、把最可能黑屏的放第一轮单独隔离）：

| 步 | 内容 | 判据 | 预估 |
|---|---|---|---|
| 1 | 打 0003 + 撤 2 个显示侧放宽，冷起 | 出字 + 无 stream `0x800` fault + DP EDID | ~1 冷起轮 |
| 2 | 打 0002 + 撤 `q6apm-dai.yaml` 放宽，冷起 | `audio-path-verdict.sh --go` PASS | ~0.5 轮 |
| 3 | 打 0001 + 撤 `sm8750-gcc.yaml` 放宽，冷起 | UFS 挂载 + 时钟链无失败 | ~0.5 轮 |
| 4 | 三枚全在，冷起跑全套探针 + 记 dmesg 基线 | 同上全绿 | ~0.5 轮 |

**验收后才动台账**：D03/D15/D16/D28/D29 五行 `修法=fix-dts` → 收口（或按实测结果改判）；
`versions/dt-pure-upstream-baseline.tsv` 由门在收口时刷新（本轮不写）。

## 7. 边界、未做、残留风险

- **未做**：未上机（本任务 = 备件）；未 commit/push（主工作区一行未改）；未外发；未动 D37/D41 的 DT 行；
  未改台账/基线账本；未派二级代理。
- 残留风险 1：0001 的「MX 到底必需与否」仍是未证事实（驱动不读 PD，但 GDSC/电压轨是硬件事实）——
  设备窗若不通过，改法要切到 `clk/qcom` 系列，本枚作废。
- 残留风险 2：0002 裁掉的两条流（`0x1081`/`0x1061`）在 ADSP 固件里的真实用量未证 —— 放音 PASS 只覆盖播放路径，
  录音（`0x1061` 若属 capture 侧）要单独再录一段验证，否则可能"播放正常、录音静音"。
- 残留风险 3：0003 属「改回上游形状」，若实测证明"挂 DPU 子节点"才是硬件事实（vendor DTB 形状），
  这不是板文件能解决的事 —— 需独立 SoC dtsi + binding 系列 + msm 维护者讨论，且要附 SMMU 流 ID/故障寄存器证据。
- 残留风险 4：三枚补丁的 hunk 上下文绑在 `a6726a2de`；若设备窗用的树 HEAD 已前移（如 vk190 之后的 `sm8750.dtsi`
  改动），需 `git apply -3` 或按 README §2 手改（每枚 1–2 行，风险可控）。
- 残留风险 5：本轮数字复刻的是门的 run A/run C 口径，**不是门的账本**；若收口轮要记账，请在树上重跑门
  （门仍会报 run C = 40 < 基线 45 ⇒ 判「递减」，符合它自己的 ratchet 规则）。

## 7.1 环境事实（本轮撞到，必须转告收口轮）

本轮**没有执行任何 `git commit`**，但交付的三枚 `.patch` 在 09:30 落盘后、09:32:49 被**另一个并发会话的提交**
`e47cd0573 docs(T92): P8 复跑未得结论…` 一并扫进了仓库（该 commit 用 `git add -A` 一类全量写入，把我的三个
新建 untracked 文件当作自己的产物带了进去；`git ls-files` 现查三条皆在，内容与本轮产物逐字节一致）。
本报告的 `README.md` 与 `archive/20261219-reports-old/t82-fixdts-prep-20261203.md` 仍是 untracked（未被卷进去）。
处置建议：**不改历史**（那是别人会话的提交，回退会连带拆掉 T92 的产出）；收口轮若要单独成 commit，可
`git rm --cached` 后重提，或直接接受现状（文件内容正确、可 apply）。**教训**：本仓多会话并行时，`git add -A`
会把别的窗口正在落盘的中间产物吸进无关提交 —— 落盘节奏与提交节奏要错开。

## 8. 交付清单

| 路径 | 内容 |
|---|---|
| `patches-userland/dt-fixdts-20261203/0001-dts-sm8750-gcc-power-domains-cx-only.patch` | D03 |
| `patches-userland/dt-fixdts-20261203/0002-dts-elden-drop-q6apmdai-iommus-override.patch` | D15+D16 |
| `patches-userland/dt-fixdts-20261203/0003-dts-elden-mdss-iommus-upstream-shape.patch` | D28+D29 |
| `patches-userland/dt-fixdts-20261203/README.md` | 三枚的改法/风险/回滚行/配套 binding 回退/设备窗探针 |
| `out/dt-fixdts-20261203/run-dtbs.sh` | run A / run C / runA4 复刻脚本（本报告的每个数字由它产出） |
| `out/dt-fixdts-20261203/logs/` | 9 轮构建日志 + 每轮诊断清单 + binding 回退清单 + `attribution-runC.txt` + `diff-before-after-runC.txt` |
| `out/dt-fixdts-20261203/merged-dtb-after.dts` | 打补丁后 DTB 的反编译（证明合并结果就是 §3 表里的值） |
| `archive/20261219-reports-old/t82-fixdts-prep-20261203.md` | 本报告 |
