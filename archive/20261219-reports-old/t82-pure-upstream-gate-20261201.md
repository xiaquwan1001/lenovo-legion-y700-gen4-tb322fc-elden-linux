# T82 第一件：纯上游 schema 下板级 DTS 诊断数门（落地报告）

> 轮次：2026-12-01 · lane = T82 第一件 · 只读审计的产物落地（唯一写入见 §1）
> 上游依据：`archive/20261219-reports-old/driver-dt-upstream-conformance-20261201.md` §2（三态跑法 A/B/C）与 §6 C4/C6
> 判据来源：`PITFALLS #696`（`cmd_dtb_check` 带 `|| true` ⇒ rc 不作判据，只数 `^arch/…\.dtb: ` 行）

---

## 0. 一句话

报告 §2 那个「纯上游 schema 下 45 条诊断」原来是手敲 `/tmp/dtcon/run{,B,C}.sh` 得到的、没有门；
现在它是一条命令 + 一张基线账：`scripts/gate-board-dts-pure-upstream.sh` 跑出 **run A=1 / run C=45**，
数字写进 `versions/dt-pure-upstream-baseline.tsv`，`scripts/doctor/37-board-dts-pure-upstream.sh`
接进 `check-doctor.sh` 的 **ALL 档**（FAST 档不接），坏一个属性就红（自检实证：45 → 46，rc=1）。

---

## 1. 交付件（本轮全部写入）

| 文件 | 性质 | 说明 |
|---|---|---|
| `scripts/gate-board-dts-pure-upstream.sh` | 新增 | 三态复现 + 判据 + 记账 + `--self-test` |
| `versions/dt-pure-upstream-baseline.tsv` | 新增 | 基线账（一个 `(tree_sha, 基线 tag)` 一行） |
| `scripts/doctor/37-board-dts-pure-upstream.sh` | 新增 | §37 子门（唯一 >16 s 单门预算的门，见 §5） |
| `scripts/check-doctor.sh` | 改 **1 行** | `ALL=` 末尾加 `37-board-dts-pure-upstream.sh`（FAST 未动） |
| `archive/20261219-reports-old/t82-pure-upstream-gate-20261201.md` | 新增 | 本文件 |

未改：`INDEX.md` / `TASKS/` / `patches/` / 既有 `scripts/gate-upstream-dtbs.sh`；未 commit；未碰设备。

---

## 2. 门做什么（三态复现，清单逐条可审）

```
worktree add --detach <内核树的 HEAD>  →  /tmp/gtboard/wt
obj                                    →  /tmp/gtboard/obj
每轮: rm -f $OBJ/Documentation/devicetree/bindings/processed-schema.json   （PITFALLS #696）
      make -j$JOBS -C $WT ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=$OBJ \
           CHECK_DTBS=1 W=1 qcom/sm8750-lenovo-elden.dtb
```

- **run A** = 树内原样 binding（今天 = 自带 6 个新增 + 18 个被改 binding）。
- **run C** = 纯上游 schema：脚本内两个**可审阅数组**逐条回退/删除 ——
  `LOCAL_MODIFIED_BINDINGS[18]`（逐个 `git checkout v7.3.6-base -- <file>`）+
  `LOCAL_ADDED_BINDINGS[6]`（`rm -f`）。**不用** `git checkout .` 这类粗回退：清单外的东西不许被顺带抹掉，
  同时脚本会在回退后按**基线 tag**（不是 HEAD）再算一次差集，**清单外漂移**照样打印
  （`[warn] bindings 下还有清单外的改动`，因为那会让 run C 数偏小 = 假绿）。
- 诊断 = `grep -cE '^arch/[^:]*\.dtb: '`；`dtc W=1` 的 `Warning (...)` 单列打印、不计入（与报告同口径）。
- 退出码：`0` 平/降（或首次记账）、`1` 门红（run C 上升 / 构建或 dt-validate 失败）、
  `2` 环境不满足（树不存在、基线 tag 不在仓库、缺工具）—— 三态与 `scripts/gate-upstream-dtbs.sh` 对齐。

### 2.1 记账口径（ratchet，只许往下走）

`versions/dt-pure-upstream-baseline.tsv`（表头 `#` 开头，列 = 报告要求的那 5 列）：

```
# tree_sha	run_a_diag	run_c_diag	date	kernel_base_tag
a6726a2def8f12b625e851930149c6be8fa82146	1	45	2026-12-01	v7.3.6-base
```

- 同一 `(tree_sha, kernel_base_tag)` 一行（原地更新，不追加重复行）。
- run C **持平** → 刷新 date；**下降** → 更新基线并打印（好事，但基线要跟着走）；
  **上升** → **不覆盖基线**、`rc=1`（修 DT/binding，或 `--expect N` 显式接受新基线）。
- 树换 HEAD ⇒ 新键 ⇒ 首次记账（`rc=0`，把新数字记下来）。所以「门的牙」= 同一棵树上的任何一天。

---

## 3. Verify ①：真跑一次

```
$ time scripts/gate-board-dts-pure-upstream.sh --jobs 6
门禁: 纯上游 schema 下的板级 DTS 诊断数（qcom/sm8750-lenovo-elden.dtb）
 树: /home/xuqianhui/elden-cache/build/replay-20261129/pristine-7.3.6
    HEAD a6726a2de msm/adreno: a830 chip id 0x44050000 -> 0x44050001 (hardware truth)
    基线 tag: v7.3.6-base（41f5cbb1b03b）
 worktree=/tmp/gtboard/wt obj=/tmp/gtboard/obj jobs=6
树内 binding 相对 v7.3.6-base: 改 18 / 新增 6（清单: 18 / 6）

[run A] 树内原样 binding（自带新增 + 被改 binding）
  诊断 1 条（dtc W=1 warning 另 2 条）
      arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb: tn@109ab000 (qcom,coresight-tnoc): 'arm,primecell-periphid' does not match any of the regexes: '^pinctrl-[0-9]+$'

[run C] 纯上游 v7.3.6-base schema
  run C schema 来源: 回退 18 个被改 binding + 删 6 个本地新增（清单外漂移 0）
  诊断 45 条（dtc W=1 warning 另 2 条）
      …（arch/…/sm8750-lenovo-elden.dtb: /、clock-controller@100000、amplifier@34/37、pmic@2f、
         bluetooth、touchscreen@0、redriver@4f、haptic-controller@5a/5b … 共 45 条，见 /tmp/gtboard/logs/run-c.log）
----------------------------------------------------------------
run A（树内原样 binding）       诊断 = 1
run C（纯上游 v7.3.6-base schema）诊断 = 45
  （两轮 dtc W=1 warning: 2 / 2，不计入诊断）
  树 sha a6726a2def8f12b625e851930149c6be8fa82146；日志 /tmp/gtboard/logs/run-{a,c}.log
判据: run C = 45 = 基线 45 ✅（刷新 date）

real	1m31.173s
```

**1 / 45，与报告 §2 完全一致**（差异 0）。同一次跑（第一次、账本为空）是
`判据: 该树 sha 首次记账（run C = 45），已写 …/dt-pure-upstream-baseline.tsv`，`rc=0`。
另跑过一次 `--tree /tmp/nope`（rc=2：`ENV-FAIL: 内核树不存在`）与 `GATE_PURE_TAG=v9.9.9`（rc=2：基线 tag 不在仓库）。

### 3.1 与报告的偏差：报告写「M 23 个」，实测是 **18 个**（24 个文件）

```
$ cd build/replay-20261129/pristine-7.3.6
$ git diff --name-status 41f5cbb1b HEAD -- Documentation/devicetree/bindings | wc -l
24           # = 18 M + 6 A
$ git diff --name-status 41f5cbb1b HEAD -- Documentation/devicetree/bindings | grep -c '^M'
18
```

`41f5cbb1b` = 该树里的 `v7.3.6-base`（pristine linux-7.3.6），HEAD = `a6726a2de`。
24 个文件逐条：`arm/qcom.yaml`、`clock/qcom,sm8750-gcc.yaml`、`display/msm/mdss-common.yaml`、
`display/msm/qcom,sm8650-dpu.yaml`、`input/awinic,aw86927.yaml`、`iommu/arm,smmu.yaml`、
`leds/qcom,spmi-flash-led.yaml`、`net/bluetooth/qcom,wcn7850-bt.yaml`、`net/wireless/qcom,ath12k.yaml`、
`pci/qcom,pcie-sm8550.yaml`、`phy/nxp,ptn3222.yaml`、`phy/qcom,dsi-phy-7nm.yaml`、
`regulator/qcom,qca6390-pmu.yaml`、`soc/qcom/qcom,pmic-glink.yaml`、`sound/awinic,aw88395.yaml`、
`sound/qcom,q6apm-dai.yaml`、`sound/qcom,sm8250.yaml`、`usb/snps,dwc3-common.yaml`（M）+ 报告 §6 C6 列的 6 个（A）。
**以 18 为准**（它是 `git` 的现算结果），脚本数组里就是这 18 + 6。报告那个 23 的来源无法回溯
（`/tmp/dtcon/runB.sh` 当时用的是 `git checkout 41f5cbb1b -- Documentation/devicetree/bindings` 整目录回退，
不依赖计数）—— **数字结论不受影响**：用 18 + 6 复现出的 run C 就是 **45**。

---

## 4. Verify ②：`--self-test`（「门会红」的自证）

```
$ time scripts/gate-board-dts-pure-upstream.sh --self-test --jobs 6 ; echo rc=$?
[self-test 1/2] 正例（未改动的板 DTS）期望 rc=0
   实际 rc=0，run C = 45（日志 /tmp/gtboard-selftest/positive.log）
[self-test 2/2] 反例（gpio-keys 加一个未声明属性）期望 run C = 45 + 1，rc=1
   实际 rc=1，run C = 46（日志 /tmp/gtboard-selftest/negative.log）
----------------------------------------------------------------
SELF-TEST PASS：正例 rc=0（run C=45），反例 rc=1（run C=46 = 45+1）
rc=0
real	3m2.503s
```

反例的破坏手法：在 worktree 里的板 DTS 的 `gpio-keys` 节点插一个
`gate-selftest-undeclared-property;`（`input/gpio-keys.yaml` 是 `additionalProperties: false`
⇒ 必出 1 条诊断），**不用迷你 DTS 顶替板文件** —— 这样自检验的是真板 DTS 的真路径，而不是另一条链。
判红走的是门自己的 `--expect`：把**正例实测数 45** 钉住，坏件多一条就红。
反例 stdout 里多的那 1 条诊断（`/tmp/gtboard-selftest/negative.log`，原样，行首缩进是打印缩进）：

```
      arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb: gpio-keys (gpio-keys): 'gate-selftest-undeclared-property' does not match any of the regexes: '^(button|event|key|switch|(button|event|key|switch)-[a-z0-9-]+|[a-z0-9-]+-(button|event|key|switch))$', '^pinctrl-[0-9]+$'
```

两侧都真跑、日志与两份 tsv 留在 `/tmp/gtboard-selftest/`（`positive.tsv` / `neg.tsv` 故意不写仓库账本）。

---

## 5. 接线与预算：`scripts/doctor/37-board-dts-pure-upstream.sh`

- `check-doctor.sh` 只改 **1 行**：`ALL=` 末尾追加 `37-board-dts-pure-upstream.sh`；**FAST 未动**。
- 编号 37 = 现用最大号 36 之后的第一个空号（`ls scripts/doctor/` 现查）。
- 三态映射（用假被委托件逐态实测，`PROBE_RC` 驱动）：

| 被委托件 rc | 子门输出 | 含义 |
|---|---|---|
| 0 | `[ok]   纯上游 schema 诊断数：run A=… / run C=…` | 平/降/首次记账 |
| 1 | `[FAIL] 纯上游 schema 诊断数门红：… run C=47 > 基线 45` + 前 5 条诊断 | 门红 |
| 2 | `[warn] SKIP：环境不满足（rc=2）⇒ 判据未核，不是绿` | 树/tag/工具缺 |
| 124/其他 | `[warn] 判据异常退出（rc=124，124=超时）⇒ 不当成 PASS` | 超时/崩溃 |

- **预算（本节是唯一超单门 16 s 预算的门，必须写清为什么）**：全量真跑实测 **88–91 s**
  （两个 run，冷 obj，-j6；schema 生成占大头）。恒跑会让 full 档从 11–15 s 涨到 ~100 s 并且
  **每次都给调度器两条恒响的墙钟 WARN**（`check-doctor.sh` 自己写着「恒响的告警等于没告警」）。
  ⇒ 本门**账本命中即判绿**：`versions/dt-pure-upstream-baseline.tsv` 里已有当前树 HEAD 的一行时，
  数字就是那次真跑的结果，子门 0.02 s 打印并判绿；**没有这一行**（换了 HEAD / 基线 tag 变了 /
  账本被删）才真跑 1–2 min 补齐 —— 两条路径的判据是同一个（run C ↔ 基线），差别只在数字是刚算的还是账上的。
  `FORCE=1 scripts/doctor/37-...sh` 可强制真跑。

实测两条路径：

```
$ scripts/check-doctor.sh --only 37
== 37. 纯上游 schema 下的板级 DTS 诊断数（run A vs run C，基线账 ratchet） ==（0.018s）
  [ok]   账本命中：树 a6726a2def8f（v7.3.6-base）run A=1 / run C=45，记于 2026-12-01 —— 数字即那次真跑的结果，本次不重跑（真跑 1–2 min，见本节头；FORCE=1 强制）
== 汇总: FAIL=0  WARN=0  墙钟=0.025s（预算：单门 16s / 总 20s，只 WARN） ==

$ FORCE=1 scripts/doctor/37-board-dts-pure-upstream.sh
  [ok]   纯上游 schema 诊断数：run A=1 / run C=45（树 a6726a2def8f，v7.3.6-base）—— run C = 45 = 基线 45 ✅（刷新 date）
```

---

## 6. Verify ③：`scripts/check-doctor.sh --fast` 仍全绿

```
$ time scripts/check-doctor.sh --fast | tail -4
== 汇总: FAIL=0  WARN=0  墙钟=3.934s（预算：单门 5s / 总 6s，只 WARN） ==
real	0m4.042s
```

FAST 档没有 §37（子门清单未动 FAST 行），墙钟与加门前的 3.0–4.6 s 同区间。

---

## 7. Verify ④：工作区

```
$ git status --porcelain
 M ".pi/plans/2026-12-01-查漏补缺派发.md"        ← 非本轮（开工前就在，别的 lane）
 M scripts/check-doctor.sh                       ← 本轮 1 行
?? scripts/gate-board-dts-pure-upstream.sh       ← 本轮
?? scripts/doctor/37-board-dts-pure-upstream.sh  ← 本轮
?? versions/dt-pure-upstream-baseline.tsv        ← 本轮
?? archive/20261219-reports-old/t82-pure-upstream-gate-20261201.md    ← 本轮
（另有 patches/upstream/board-dts-conformance-20261201/、reports/t8{2,3,4,5}-*、
  scripts/firmware-swap-a-class.sh、scripts/rotate-suggest-test.sh、
  versions/dt-conformance-ledger.tsv 等 —— 同时间别的 lane 的未跟踪件，本轮未创建/未修改）
```

`git diff --cached` 为空（无 staged）。`/tmp/gtboard`（工作树/obj 已按默认清掉，`logs/run-{a,c}.log` 保留）
与 `/tmp/gtboard-selftest`（日志 + 两份 tsv 保留）都在仓库外。

---

## 8. 残留风险

1. **门测的是树 HEAD，不是脏工作区**：被委托件 `worktree add --detach HEAD` ⇒ 未提交的 DTS/binding
   改动本门看不见（那类改动的门是 `scripts/gate-upstream-dtbs.sh`）。已写进脚本头与子门头。
2. **账本命中路径会漏「树没变但工具链变了」**：`dt-doc-validate` / `dtc` / `jsonschema` 升级可能改变计数。
   处置：升级工具链后跑一次 `FORCE=1 scripts/doctor/37-...sh`（已写进子门头）。
3. **清单外漂移只 WARN 不判红**：`LOCAL_MODIFIED/ADDED_BINDINGS` 与树漂移时，run C 会偏小（假绿）。
   现在会打印 `[warn] bindings 下还有清单外的改动` + 文件清单；要不要升级成 rc=1 是下一个决定。
4. **报告 §6 C6 的「M 23 个」与实测 18 不符**（§3.1）。已按 `git` 现算值落地；数字结论（45）不受影响，
   但报告那句话本身是错的，改报告不在本 lane 授权内（只读上游依据）。
5. **`scripts/README.md` 过期（pre-existing）**：本轮开工前 `python3 scripts/gen-scripts-index.py --check-struct`
   就已经 `STALE（412 个入口，fp 8b9b1591767f2660 → …）`，§24 在 full 档本就红，不是本轮引入的；
   本轮 3 个新脚本让它继续红。收尾需有人跑一次生成器（本轮硬约束禁改该生成件）。
   `reports/README.md`（§31）同理。
6. **`check-doctor.sh` 头部那份子门清单没加 §37 一行**（硬约束「只改一行」）：§37 的自述放在子门头注释里。
7. `dtc W=1` 的 2 条 warning 不在诊断计数内（与报告一致）：`splash_region` 无 unit name 是**故意**的
   （ABL 硬查该节点名），另一条来自上游 `sm8750.dtsi`。哪天要把它纳入判据，是另一件事。

---

## 9. 建议的下一步（T82 后续）

- 递减用 `--expect`：每修掉一类真实差集（§2.1 的 13 缺 schema / 7 私有属性 / 6 unevaluated / 14 无类型 …），
  跑一次 `--expect <新数>` 显式接受，账本跟着走；数字只许往下。
- 报告 §2.1 里「11 个 compatible 主线无 schema」是本系列上游化的优先级表（缺的是 binding+驱动，不是 DT）。
- 若要让门有「不看账本也每次都真跑」的形态，代价是 full 档 ~100 s + 两条恒响墙钟 WARN；
  要做的话应该先改 `check-doctor.sh` 的单门预算机制（需要单独批准）。
