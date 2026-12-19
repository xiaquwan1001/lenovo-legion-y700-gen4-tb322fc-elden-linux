# T82 第二件：本地 binding 白名单 + 白名单内外分计（2026-12-01）

> 轮次：2026-12-01 · 唯一写入 = `versions/dt-local-binding-whitelist.tsv`（新）、
> `scripts/gate-board-dts-pure-upstream.sh`（改）、`versions/dt-pure-upstream-baseline.tsv`（只加注释）、
> 本文件。不 commit、不改 `scripts/check-doctor.sh` 与其他脚本、不碰设备、不派二级代理。
> 槽位：`build-slot take y700-elden:wl --jobs 6`（id `204001-3137124-y700-elden_wl`），收工 `drop`。

## 0. 结论（一句话）

纯上游 dtbs 门现在能把 45 条诊断**机器可读地**拆成「白名单外 35 / 白名单内 10」，两数相加恒等于 45；
白名单 = `archive/20261219-reports-old/local-binding-audit-20261201.md` 里 8 个 keep-local 文件，逐条带**可判**的重开条件；
`--expect` 在 `--whitelist` 下判的是白名单外那一栏；不带 `--whitelist` 时脚本行为与加入本选项前逐字一致
（仍报全量 45，旧基线继续有效，无回归）。

## 1. 白名单文件（`versions/dt-local-binding-whitelist.tsv`，8 行 × 5 列）

列 = `path / kind / reason / reopen_when / owner_report`。8 行 = 审计 §0 总表结论为 keep-local 的文件
（#3 #4 #6 #7 #8 #9 #11 #14）；其中 #4 与 #3 同进退（都进表，实测各兜 1 条，互不重复计入）。

| # | binding | 兜住诊断（实测） | reopen_when（可判据） |
|---|---|---|---|
| 1 | `display/msm/mdss-common.yaml` | 1（C28） | `m8-mdss-v5-20261114` 评审有结论：接受 DPU 挂 iommus 则随系列投；被拒则板级改回 mdss 后删件 |
| 2 | `display/msm/qcom,sm8650-dpu.yaml` | 1（C29） | 同 #1 |
| 3 | `iommu/arm,smmu.yaml` | 1（C37） | arm-smmu `preserve-boot-mappings` 驱动+binding 系列立项并投出 |
| 4 | `leds/qcom,spmi-flash-led.yaml` | 2（C34,C35） | leds-qcom-flash 电池约束三属性系列立项并投出 |
| 5 | `net/bluetooth/qcom,wcn7850-bt.yaml` | 1（C07） | WCN7861 BT 驱动系列立项合入（btqca/hci_qca 认 7861） |
| 6 | `net/wireless/qcom,ath12k.yaml` | 1（C39） | ath12k 110e + `msi-iova` 系列立项合入（立项时裁决该属性去留） |
| 7 | `phy/nxp,ptn3222.yaml` | 2（C09,C10） | 与 phy 维护者论证通用性有结论：接受则投，被拒则降级驱动内置表后删件 |
| 8 | `soc/qcom/qcom,pmic-glink.yaml` | 1（C41） | qcom_battmgr 电流符号反转系列立项合入，或裁决改固件侧语义后删属性 |

合计 = 1+1+1+2+1+1+2+1 = **10**，与实测「白名单内 = 10」闭合（逐条数与审计 §0 第 5 列一致）。

**不入表的两个临时件**（审计里带括号的 keep-local，按结论不算 keep-local）：
`input/touchscreen/novatek,nt36536-ts.yaml`（系列合入即删，否则与上游 `nvt-ts.yaml` 双 schema 冲突）、
`regulator/willsemi,wl2868c.yaml`（基线 ≥ 7.5 换上游原件即删）。它们仍在 gate 的
`LOCAL_ADDED_BINDINGS` 里被 run C 删掉，因此它们的 2 条诊断落在**白名单外**——这正是想要的：
它们有明确的到期条件，不该被「白名单」永久豁免。

门禁加载白名单时会与脚本内两个数组对表（`kind` 必须与 `LOCAL_MODIFIED_BINDINGS`/`LOCAL_ADDED_BINDINGS`
一致），对不上直接 `ENV-FAIL`（rc=2）：白名单与数组是两份文件，禁止静默漂移。

## 2. 门禁改法（关键设计：用**实测**归因，不做手写 diag→文件映射）

`--whitelist` 不是把审计里的 C01–C45 编号硬编码进脚本，而是**多跑一轮**：

```
run A = 树内原样 binding                      → 1
run C = 纯上游 schema（回退 18 改 + 删 6 新增） → 45
run W = run C + `git checkout HEAD -- <白名单 path>`（回填 8 件） → 35     ← 仅 --whitelist
白名单外 = run W = 35     白名单内 = run C − run W = 10
```

好处：归因由构建实测决定，不依赖审计台账的编号（台账会随 DT 改动漂移）；schema 一变，两栏立刻自洽。
两个不变式在脚本里硬判：`白名单外 + 白名单内 = run C`（打印并可在 self-test 里断言）、
`run W ≤ run C`（回填白名单件反而多诊断 ⇒ 口径异常，rc=1，不静默）。

`--expect`：`--whitelist` 下判**白名单外**；不带 `--whitelist` 判全量 run C（原语义不变）。
`--whitelist` 不给 `--expect` 时只报数不判、**不写账本**——账本 `run_c_diag` 是全量口径，混写会让
旧基线失去判「涨/降」的意义。

## 3. 基线账本迁移规则（`versions/dt-pure-upstream-baseline.tsv`）

只用注释行说明，**旧行一个字都没动**（`a6726a2d… 1 45 2026-12-01 v7.3.6-base` 原样保留）：

- 现有 `run_c_diag` = 全量口径，是「不带 `--whitelist`」时的判据，也是「24 件全丢」的回退检查点；
- 白名单两栏当前**不进账本**；
- 迁移规则（白名单稳定后一次到位）：在 `kernel_base_tag` 之后追加 `run_c_outside`/`run_c_inside`
  （NF 5→7，旧行补 `-`），必须满足 `outside + inside = run_c_diag`；生效后判据切到 `run_c_outside`，
  `run_c_diag` 冻结为口径校验列；白名单件被上游化/删除时三列同步下降，禁止「白名单外降、白名单内不变」。

选注释而非立刻加列的理由：`ledger_get/ledger_put` 按 `$1/$5` 取键、取 `$3`，多列安全但**没有实测数据**
的列会让「涨/降」判据立刻错误；先让两栏跑稳（本轮实测 35/10）再落列。

## 4. 自检（4 例，全真跑，复用同一个 obj）

```
[self-test 1/4] 正例（未改动的板 DTS）        实际 rc=0，run C = 45
[self-test 2/4] 反例（gpio-keys 加未声明属性） 实际 rc=1，run C = 46（= 45+1）
[self-test 3/4] 白名单正例（真白名单）         实际 rc=0，白名单外 = 35，白名单内 = 10
[self-test 4/4] 白名单反例（删掉 mdss-common）  实际 rc=1，白名单外 = 36（N = 1），白名单内 = 9
SELF-TEST PASS：… 白名单两栅 35+10=45（rc=0），删掉一条后白名单外 35→36（+1）且 rc=1
```

第 4 例正是任务要求的那条：去掉一个白名单条目 ⇒ 白名单外 +N（实测 N=1，即该件兜住的诊断）且 rc=1；
同时它还证明 `--expect` 判的是白名单外（`--expect 35` 在少一件时红）。白名单删条选择是确定的
（第一条数据行），断言是通用的（`N>0`）——某条若兜 0 条诊断，自检就会失败，那本来也是该删的条目。

## 5. Verify 记录（逐条对应任务）

| # | 要求 | 实测 |
|---|---|---|
| ① | `--help` 贴新选项 | 出现 `--whitelist` 段落（含两栏定义、`--expect` 语义、旧基线不变承诺）与 `GATE_PURE_WHITELIST` |
| ② | 不带 `--whitelist` = 45（不回归） | `run A=1`、`run C=45`、`判据: run C = 45 = 基线 45 ✅`、**rc=0**（`/tmp/gtwl-run-full.log`） |
| ③ | 带 `--whitelist` 两数相加 = 45 | `35 + 10 = 45`，rc=0（`/tmp/gtwl-run-wl.log`） |
| ④ | `--self-test` 正负例 | 4/4 全绿，SELF-TEST PASS（`/tmp/gtwl-selftest.log`） |
| ⑤ | `check-doctor.sh --fast` | `汇总: FAIL=0  WARN=1`（WARN = `archive/20261219-reports-old/t83-device-readonly-forensics-20261201.md` 无人引用，**兄弟轮的产物**，与本轮无关） |
| ⑥ | `git status --porcelain` | 本轮的 4 个文件齐全（见下）；其余是在跑的兄弟任务写入（`t82-pcie-vdda-fix`、`t83-…`、`t84-…`、`.pi/plans/…` ），非本轮产物 |

附加（判据方向的反向验证）：`--whitelist --expect 45` ⇒ **rc=1**（`白名单外 = 35 ≠ --expect 45 ❌`）。
若 `--expect` 仍判全量，这条会假绿——它证明新语义真的生效了（`/tmp/gtwl-run-wl-e45.log`）。

本轮写入的 4 个文件：

```
 M scripts/gate-board-dts-pure-upstream.sh
 M versions/dt-pure-upstream-baseline.tsv
?? versions/dt-local-binding-whitelist.tsv
?? archive/20261219-reports-old/t82-binding-whitelist-20261201.md
```

`git diff --stat`（脚本 + 账本）：`222 +++++++++++++++++++++++++++-----` / `16 +++`——账本是纯注释新增，
脚本是新增功能（白名单装载/对表/回填、run W、两栏判据、self-test 2 例 + `usage()` 改为按头注释自动截取）。

## 6. 遗留与下一步

- **ratchet 还没接上**：白名单外的 35 才是未来要往下降的数。落列（§3 迁移规则第 1 步）应在
  白名单稳定一轮之后做，避免把一次性数字钉成基线。
- **白名单条目到期要删**：每条的 `reopen_when` 都可在上游状态里查到是/否；条目被上游化或 DT 属性被删时，
  必须**同时**删白名单行，否则 `白名单外 + 白名单内 = 全量` 的对账会失配（门会以 rc=1 报口径异常）。
- **2 个临时件（nt36536-ts / wl2868c）故意不在白名单**：它们的 2 条诊断留在白名单外当催办信号。
- 本轮未改 `scripts/check-doctor.sh`（不在授权写入范围）；本文件目前无 `INDEX.md`/`TASKS` 入册指针，
  §8f 的「无人引用」粗筛可能报到本文件——入册由编排方在与 `TASKS/README.md` §7 同步时补。
