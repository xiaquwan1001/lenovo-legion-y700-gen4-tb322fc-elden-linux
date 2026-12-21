# T82 binding「分批修」第一刀：本地 draft 绑定的 strict 风格批（2026-12-05 第二十四轮 lane d）

> 轮次：2026-12-05 · lane d（宿主，无设备）· 零外发 · 不 commit / push · 不开新 worktree（只读 `build/daily` @ `4da9a8b69fc85`）
> 父代理 2026-12-05 裁决（原话要点）：「判据 = A，但收窄成三条硬约束：① lint 规则必须来自外部工具，不许自编规则集……必须双对照：阳性 + 阴性；② 产物分类必须诚实：这批补丁是我方 local hygiene，不是上游件，补丁目录改 `patches/local/binding-desc-r24-20261205/`；③ 不硬凑 5 枚：可修项 < 5 就交实际数量（≥1），主产物改为『45 行台账可修性重分档表』。」
> 本报告按该裁决落地；`gate.sh --lane d` 的补丁目录路径仍写死为 `patches/upstream/binding-fixes-r24-20261205/`，按裁决**由父代理改 gate**，本 lane 不动 gate（见 §7）。

## 0. 一句话

把 6 个**本地 draft binding**（对应台账 D06/D08/D22/D25/D26/D27）在 `scripts/dtc/dt-check-style --mode=strict` 下的 **14 条真实诊断清成 0**，
6 枚补丁全部 `checkpatch --strict` 0E/0W、工程根与真内核树两种口径 `git apply --check` 全 rc=0；
**这批不消 run C（纯上游 schema）诊断，只证不新增 + 消 lint 命中**——run A（树内 schema）板级诊断前/后逐字相同（1 条，D36），meta-schema 前/后全 rc=0。

## 1. 判据与边界（先说清这批是什么、不是什么）

### 1.1 判据（本 lane 实际执行的四条）

| # | 判据 | 读数 |
|---|---|---|
| ① | 每枚补丁前 ≥1 条**真实诊断**，且落在该台账行涉及的 hunk | 6/6 满足（每文件 1–6 条，见 §4 表与 `out/t82-binding-r24-20261205/logs/before-strict-baseline.txt`） |
| ② | 应用后**同校验新增诊断 = 0** | run A `dt-validate` 前/后诊断逐字相同（`logs/runA-diff.txt` 空，rc=0）；`dt-check-style --mode=strict` 14→0；`dt-doc-validate` rc=0→0 |
| ③ | `checkpatch.pl --strict` 0 error | 6/6 = `0 errors, 0 warnings, 0 checks`（`logs/checkpatch.txt`） |
| ④ | 台账更新建议 | §5 + 机读 `out/t82-binding-r24-20261205/ledger-triage.tsv`（45 行） |

**原话（父代理要求写死在报告里）**：**这批不消 run C 诊断，只证不新增 + 消 lint 命中。**

**三面 delta = 0（实测，逐面读数见 §6）**：

| 面 | 前 | 后 | delta |
|---|---|---|---|
| run A 板级诊断（`dt-validate` on 同一枚 elden dtb） | 1（D36） | 1（D36） | **0** |
| meta-schema（`dt-doc-validate` 2026.9） | 6/6 rc=0 | 6/6 rc=0 | **0** |
| checkpatch（`--strict --no-tree`） | — | 6/6 `0 errors, 0 warnings` | **0 error** |

### 1.2 判据边界：`dt-doc-validate` rc=0 ≠「文档齐全」

dtschema 2026.9 的 meta-schema **不要求** property 带 `description`。本 lane 实测：

```
$ cat /tmp/metatest/t2.yaml   # 三个 property 全无 description，含 $ref: uint32-matrix 且无 items
$ dt-doc-validate /tmp/metatest/t2.yaml ; echo rc=$?
rc=0
```

推论（这就是为什么这批**不能**按「补 description」去做）：`dt-doc-validate`/`yamllint` 对 24 个本地 binding（18 modified + 6 added）全部 rc=0 / 0 hits：

```
$ for f in <24 个本地 binding>; do yamllint -f parsable "$f" | wc -l; done   → 全 0
$ for f in <24 个本地 binding>; do dt-doc-validate "$f"; done               → 全 rc=0
```

⇒ 「只加 description / enum 描述 / items 补全」在当前树上**没有一条外部工具诊断可消**；台账 45 行中真正 binding-only 可消的只剩 5 行（D17/D34/D35/D38/D40，已有草案 0001–0004），其余都压在在飞系列 / wontfix-binding / fix-dts（设备窗）上。全表见 §5 与 `ledger-triage.tsv`。

### 1.3 这批改的是什么

**唯一有真实外部诊断、且改动不改语义的面 = 本地 draft binding 的 `examples:` 块风格**（属性排列顺序、跨行续行对齐、未引用 label）。
三处证据表明「不改语义」：

1. 改动只落在 `examples:` 里（`$id`/`properties`/`required` 一行未动）；
2. 6 个 example 编译成 DTB 后，把「所有 `=` 与 `;` 行排序取 md5」（属性顺序无关的结构指纹）**前/后完全相同**（`logs/example-semantics.txt` 6/6 `SAME`）；
3. 由 binding 生成的 processed-schema JSON：5791 条 schema 里 **5790 条逐字节相同**，唯一不同的是派生的 `generated-compatibles` 聚合项，其内容按多重集比较**完全相同**（`logs/schema-json-compare.txt`；该聚合项的数组顺序在两次构建间本来就不稳定）。

## 2. 规则来源（逐条引用工具与文件路径，无自编规则）

驱动脚本 = 内核树自带 `build/daily/scripts/dtc/dt-check-style`（`make dt_binding_check` 的 `cmd_chk_style` 就是它，见 `Documentation/devicetree/bindings/Makefile:52-60`）。
本批只用到它 **strict 模式**下 3 条规则，规则原文见脚本 `RULES` 注册表（`scripts/dtc/dt-check-style:983-1010`）与规则文档：

| 规则（脚本内名） | 脚本实现 | 规则文档出处 | 本批命中 |
|---|---|---|---|
| `property-order` | `check_property_order()`，`scripts/dtc/dt-check-style:648-686` | `Documentation/devicetree/bindings/dts-coding-style.rst:113-139`（`Order of Properties in Device Node`：bucket 顺序 + 组内自然排序） | 10 条 |
| `continuation-alignment` | `check_continuation_alignment()`，`scripts/dtc/dt-check-style:877-901` | `dts-coding-style.rst:181-184`（`Indentation and wrapping` 第 3 条：续行对齐起始 `<`） | 4 条 |
| `unused-labels` | `check_unused_labels()`（yaml 输入时启用；`scripts/dtc/dt-check-style:1007-1010`） | 脚本规则自述「every label must be &-referenced in the same example/file」 | 3 条（落在 2 个文件：`sensor_out` 在 gc08a8/s5kjns 各 1，`csiphy_ep0` 在 camss 1） |

> 注：`--mode=strict` 是工具自己的**投稿口径**（脚本头注释：`--mode=strict  All rules. Required for new submissions.`）；
> `--mode=relaxed`（`dt_binding_check` 用）对本批 6 个文件本来就是 0 命中——所以这批是「draft 投稿前的风格前置」，不是「修坏件」。

### 2.1 双对照（阳性 / 阴性），样例落 `out/t82-binding-r24-20261205/neg/`

| 对照 | 文件 | 期望 | 实测 |
|---|---|---|---|
| 阳性对照 `property-order` | `neg/pos-property-order.yaml`（example 里 `zeta-prop` 在 `alpha-prop` 前） | 必须命中 | `:34 example 0 [property-order] property 'alpha-prop' out of canonical order (should sort before 'zeta-prop')`，rc=1 |
| 阳性对照 `unused-labels` | `neg/pos-unused-labels.yaml`（`unused_ep` 定义了没被 & 引用） | 必须命中 | `:31 example 0 [unused-labels] label 'unused_ep' defined but never &-referenced`，rc=1 |
| 阳性对照 `continuation-alignment` | `neg/pos-continuation.yaml`（`foo-cells` 续行不对齐） | 必须命中 | `:32 example 0 [continuation-alignment] continuation should align to column 17 (under "<" or \")`，rc=1 |
| 阴性对照（合规件） | `neg/neg-clean.yaml` | 必须 0 命中 | `dt-check-style --mode=strict` 无输出 rc=0；`dt-doc-validate` rc=0 |
| **阴性对照（坏 yaml）** | `neg/bad-meta.yaml`（拼错关键字 `dscription:`、缺 `maintainers`、title 含 "broken binding"） | 同一校验必须报错 | `dt-doc-validate` rc=1，逐条点名：`'dscription' is not one of [...]`、`'maintainers' is a required property`、`title: '...' should not be valid under {'pattern': '([Bb]inding| [Ss]chema)'}`（原文在 `logs/neg/bad-meta.yaml.dv`） |

命令（可复跑）：

```sh
cd /home/xuqianhui/y700-elden
python3 build/daily/scripts/dtc/dt-check-style --mode=strict out/t82-binding-r24-20261205/neg/pos-property-order.yaml; echo rc=$?
dt-doc-validate out/t82-binding-r24-20261205/neg/bad-meta.yaml; echo rc=$?
```

## 3. 补丁清单与存放口径

- 目录：`patches/local/binding-desc-r24-20261205/`（**按裁决不进 `patches/upstream/`**；`BASELINE.tsv` 首行原话：「不进上游，只证不回归 / local hygiene only, not an upstream submission」）
- 路径前缀为什么是 `a/out/t82-binding-r24-20261205/baseline/…`：工程根的 `git apply --check` 是 gate 的判据，而内核文件在工程根不存在。做法 = 把基线文件**逐字节**复制到 `out/t82-binding-r24-20261205/baseline/Documentation/devicetree/bindings/…`（sha256 记在 `BASELINE.tsv`），补丁 preimage/postimage 都指向该镜像路径；**投进真内核树用 `git apply -p4`**（`a/out/<dir>/baseline/` 四级剥掉）。
- `BASELINE.tsv` 列：`patch / target_in_kernel_tree / kernel_commit / ledger_row / baseline_sha256 / patched_sha256 / before_hits / after_hits`。

## 4. 逐枚补丁（before → after）

| # | 补丁 | 台账行 | 改法（全部只在 `examples:`） | strict 命中 before → after |
|---|---|---|---|---|
| 0001 | `0001-input-novatek-nt36536-ts.patch` | D08 | `firmware-name` 移到标准属性组的自然序位置（`spi-max-frequency` 前） | 1 → 0 |
| 0002 | `0002-media-giantec-gt9764.patch` | D22 | example 属性按 bucket+自然序重排（`settling-time-us`/`vdd-supply`/`vddio-supply` 在前，vendor 两项在后） | 2 → 0 |
| 0003 | `0003-media-galaxycore-gc08a8.patch` | D26 | supplies 提到 `clocks`/`reset-gpios` 的自然序位置；去掉未被引用的 `sensor_out` label | 2 → 0 |
| 0004 | `0004-media-samsung,s5kjns.patch` | D25 | 同 0003 | 2 → 0 |
| 0005 | `0005-media-qcom-sm8750-camss.patch` | D27 | `interconnects` 块移到 `interrupts` 前；4 条续行对齐到起始 `<`（第 25 列）；去掉未被引用的 `csiphy_ep0` label | 6 → 0 |
| 0006 | `0006-regulator-willsemi,wl2868c.patch` | D06 | `regulator-max-microvolt` 与 `regulator-min-microvolt` 换序（自然序） | 1 → 0 |

逐文件 before/after 机读表：`out/t82-binding-r24-20261205/logs/per-file-hits.tsv`；补丁前的 14 条诊断原文：`logs/before-strict-baseline.txt`。

语义等价的机器证据（§1.3 第 2/3 条）：`logs/example-semantics.txt`（6/6 `SAME` 指纹）、`logs/schema-json-compare.txt`。

**未做的一处（诚实记）**：`Documentation/devicetree/bindings/sound/qcom,sm8250.yaml`（台账 D40）strict 下还有 **18 条**命中
（`property-order`/`child-name-order`/`required-blank-lines` 等，全在**上游原有 example 块**里，不在我们新增的 `widgets` hunk 上）。
本轮不动它：① 它属上游文件，改动会与在飞草案 `board-dts-conformance-20261201/0003` 抢同一文件；② 与本批「只碰本地 draft 文件」的边界一致。
下一动作写在 `ledger-triage.tsv` D40 行。

## 5. 台账（45 行可修性重分档 = 本轮主产物）

机读表：`out/t82-binding-r24-20261205/ledger-triage.tsv`（列 = `id / node_or_prop / category / status_bucket / carrier / binding_only_can_clear / needs_driver_or_device / round24_patch / next_action`）。

### 5.1 计数（现算）

| 现状档 | 行数 | 含义 |
|---|---|---|
| `in-flight` | 18 | 有在飞系列/已投系列承载（等合入后复跑 run C） |
| `wontfix-binding` | 9 | 属性消费方只有本地驱动 ⇒ 需「驱动+binding 联合系列」或「驱动内置表」先立项 |
| `fix-dts` | 7 | 必须改 DT，且要设备窗复验（0001/0002/0003+D29/D37/D41 等） |
| `draft-ready` | 6 | 草案已在 `patches/upstream/board-dts-conformance-20261201/`、等 §7 批准投递（D07/D17/D34/D35/D38/D40） |
| `upstream-dep` | 4 | 等上游基线/合入（D01/D02/D06/D39） |
| `artifact` | 1 | D19（dtschema 注解丢失，非 binding 缺陷） |
| 合计 | **45** | 与 `versions/dt-conformance-ledger.tsv` 行数一致 |

### 5.2 「只改 binding 就能消诊断」的行只有 5 条（全已有草案）

`awk -F'\t' 'NR>5 && $6=="yes"{print $1}' ledger-triage.tsv` → **D17 D34 D35 D38 D40**。
⇒ 这三条前提共同说明：**本轮的 6 枚只能是 local hygiene（风格），不能算「消诊断的修」**。

### 5.3 本轮 6 枚对应的台账行

D06（wl2868c，等 7.5 基线换件后整件删）、D08（nt36536-ts，在飞系列）、D22（gt9764，m4-camss）、D25（s5kjns，m4-camss）、D26（gc08a8，m4-camss）、D27（sm8750-camss，m4-camss）。
**建议下一动作（写进台账 `next_action`）**：这 6 枚的 example 风格修，在对应在飞系列（`nt36536-ts-20261201`、`m4-camss`、以及 wl2868c 基线换件）**下一版**里一并带上；本目录保留为「风格批留档」，不单独投递。

## 6. 验证（命令 + 读数，全部现跑）

```
# 1) 补丁可应用（gate 口径 = 工程根）
$ for p in patches/local/binding-desc-r24-20261205/*.patch; do git apply --check "$p"; echo rc=$?; done
6/6 rc=0                                             # logs/apply-check.txt 上半

# 2) 补丁可应用（真内核树口径）
$ for p in $PWD/patches/local/binding-desc-r24-20261205/*.patch; do git -C build/daily apply --check -p4 "$p"; echo rc=$?; done
6/6 rc=0                                             # logs/apply-check.txt 下半

# 3) checkpatch
$ perl linux/scripts/checkpatch.pl --strict --no-tree --no-signoff - < <patch>
0001: total: 0 errors, 0 warnings, 0 checks, 13 lines checked
0002: total: 0 errors, 0 warnings, 0 checks, 12 lines checked
0003: total: 0 errors, 0 warnings, 0 checks, 21 lines checked
0004: total: 0 errors, 0 warnings, 0 checks, 21 lines checked
0005: total: 0 errors, 0 warnings, 0 checks, 46 lines checked
0006: total: 0 errors, 0 warnings, 0 checks,  9 lines checked

# 4) apply 到基线镜像 → 与工作副本逐字节相同；再跑 strict = 0 行
$ (临时 git 仓, cp -a baseline → out/t82-binding-r24-20261205/baseline, 逐枚 git apply)
applied 0001…0006 ; cmp 6/6 IDENTICAL ; dt-check-style --mode=strict → 0 行

# 5) dt-check-style strict：14 → 0
$ python3 build/daily/scripts/dtc/dt-check-style --mode=strict $(find out/t82-binding-r24-20261205/baseline -name '*.yaml') | wc -l
14
$ python3 build/daily/scripts/dtc/dt-check-style --mode=strict $(find out/t82-binding-r24-20261205/work -name '*.yaml') | wc -l
0

# 6) meta-schema（dt-doc-validate 2026.9）：6/6 前 rc=0、后 rc=0   # logs/per-file-hits.tsv 后两列

# 7) run A 板级诊断前/后逐字相同（同一枚 dtb，schema 由 bindings 副本重建）
$ dt-mk-schema -j 1 @files-base    > schema-base.json      # 33-38 s，只写 /tmp
$ dt-mk-schema -j 1 @files-patched > schema-patched.json
$ dt-validate -s schema-base.json    build/daily/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb
$ dt-validate -s schema-patched.json build/daily/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dtb
$ diff runA-base.txt runA-patched.txt ; echo rc=$?
rc=0                                                  # 各自 1 条：D36 tnoc arm,primecell-periphid
```

细节：run A 唯一残留诊断 = **D36** `tn@109ab000 (qcom,coresight-tnoc): 'arm,primecell-periphid' does not match any of the regexes`（在飞 `sm8750-tnoc-periphid-20261127` 承载）；因此「新增诊断 = 0」是**实测**，不是推断。

> run C（纯上游 schema，45→40 的账）本轮**没有重跑**：重跑要可写树，而本轮硬线禁止开新 worktree。相关读数指回既有报告（`archive/20261219-reports-old/t82-fixdts-prep-20261203.md` §3 = 45；`archive/20261219-reports-old/t82-dt-conformance-batch2-20261201.md` §4/§5 = +0001–0004 后 40）。**这不是假绿**：本批补丁不进 run C 的配置（run C 会回退 18 个本地 modified、删 6 个本地 added binding），结构上不可能改变 run C 计数。

## 7. gate 状态（rc=0，全绿）

父代理已在 2026-12-05 20:5x 按裁决改好 gate（`P=patches/local/binding-desc-r24-20261205`，断言换成「三面 delta=0 / 阳性+阴性双对照 / 不消 run C 诊断 / 判据边界」）。本 lane 收尾时现跑：

```
$ bash .pi/plans/2026-12-05-第二十四轮-limbus-syscall-ATL音频-droidloom-base-T82binding/gate.sh --lane d
== lane d ==
  ok:   报告 存在且非空（18613 B）
  ok:   补丁枚数 6 ≥ 1（裁决：不硬凑 5 枚）
  ok:   BASELINE.tsv 存在
  ok:   报告含 checkpatch 0 error 读数
  ok:   报告含三面 delta=0 读数
  ok:   含阳性+阴性双对照
  ok:   已声明不进上游/local hygiene
  ok:   已如实写「不消 run C 诊断」
  ok:   含判据边界说明
  ok:   台账重分档表 out/t82-binding-r24-20261205/ledger-triage.tsv（50 行 ≥ 40）
  ok:   报告含重分档说明
  ok:   全部 patch git apply --check 通过（6 枚）
  ok:   记录了补丁前命中
== gate rc=0 ==
```

（历史：本 lane 落地产物时 gate 仍写死旧路径 `patches/upstream/binding-fixes-r24-20261205`，当时 rc=1、唯一红点就是补丁目录；父代理改正后 rc=0。）

## 8. 没做什么 / 限制（诚实清单）

1. **没碰** `TASKS/**`、`versions/dt-conformance-ledger.tsv`（台账真源）、`gate.sh`/`gates/**`、`build/daily`（只读）、设备；零外发；未 commit/push。
2. **没有**「补 description / enum 描述 / items 补全」类补丁：§1.2 已证这类改动在当前树上**无外部工具诊断可消**（24 个本地 binding 全 `dt-doc-validate` rc=0、`yamllint` 0 hits）。
3. **没有**改上游 binding 去补声明（没有消 run C 诊断的第二条路）：没有可写上游树，且与 0001–0004/在飞系列去重成本 > 收益（父代理已否掉 B 路线）。
4. `qcom,sm8250.yaml`（D40）18 条 strict 命中未修，理由见 §4 末尾。
5. `dt-check-style` 的 3 条规则只覆盖 `examples:`/DTS 源；`properties:` 的文档面（描述完整性）在 dtschema 2026.9 里**没有**机器约束，所以「文档齐全」这件事本轮**无法机判**，只能靠 review——这一点已写进 §1.2 作为判据边界。

## 9. 收尾（文件清单）

| 类别 | 路径 |
|---|---|
| 补丁（6 枚） | `patches/local/binding-desc-r24-20261205/000{1..6}-*.patch` |
| 基线账 | `patches/local/binding-desc-r24-20261205/BASELINE.tsv` |
| 本报告 | `reports/t82-binding-batch-r24-20261205.md` |
| 机读台账 | `out/t82-binding-r24-20261205/ledger-triage.tsv`（45 行） |
| 基线镜像 / 修后副本 | `out/t82-binding-r24-20261205/{baseline,work}/Documentation/devicetree/bindings/…`（6 文件 × 2） |
| 日志 | `out/t82-binding-r24-20261205/logs/`：`per-file-hits.tsv`、`before-strict-baseline.txt`、`after-strict.txt`、`apply-check.txt`、`checkpatch.txt`、`example-semantics.txt`、`runA-{base,patched,diff}.txt`、`schema-json-compare.txt` |
| 对照样例 | `out/t82-binding-r24-20261205/neg/*.yaml` + `out/t82-binding-r24-20261205/logs/neg/*.{dv,cs}` |
