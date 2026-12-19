# 上游风格偏好专项：规则提炼 + 全仓在飞系列审计（2026-12-01）

> 判据源头 = Konrad Dybcio 2026-12-01 原话（逐字保留，见技能 §判据源头）：
> 「replace it all with something more human consumable / Don't write anything that isn't
> directly relevant / Don't write something product (Redmi) specific in sensor specific code /
> Don't write something platform (RPi) specific in sensor specific code /
> Don't add anything that isn't actually useful.」
> 上下文澄清：Konrad 对「建设性投递」本身许可（`archive/20261219-reports-old/upstream-watch-20261201.md`），
> 反对的只有 **AI 式啰唆** 与 **通用代码里塞产品/平台特例**。

## 1. 规则提炼表

| # | 规则 | 硬线 | 判据句 |
|---|---|---|---|
| R1 | commit message = `subsystem: 一句话` + why（≤3 句）+ 实测数字/复现命令 + trailer | 正文 ≤20 行（cover ≤30）；行长 ≤75；段落 ≤3；subject ≤75 | human consumable / not directly relevant |
| R2 | cover letter 默认不写；多补丁才写且只含分工+版本变更 | ≤30 行、不复述各补丁 commit msg | not directly relevant |
| R3 | 禁 AI 腔/自夸词（aims to / it is worth noting / comprehensive / robust / seamlessly / we are excited / leverage / delve / In order to / Note that / This patch…）与结构噪声（`####`、表格、emoji、模板标题段、复述式总结段） | 逐词表判红 | human consumable |
| R4 | `drivers/**` 通用驱动不得以板名/机型/整机厂商/SoC 名做行为分支或写进 prose；合理位置只有 compatible 表与 board DTS/bindings；要区分用 `device_property_*` / 既有 quirk 机制 | 名单命中判红（drivers 且非 bindings/Documentation） | product/platform specific in sensor code |
| R5 | 新导出符号/新 Kconfig/新 debugfs/新注释段，每个必须答「谁用」；答不出不加 | 写进 commit msg 一行 | isn't actually useful |
| R6 | 形容词断言（significantly/improve/…）不带数字 → warn | ≥2 处且全文无数字必 warn | not actually useful |

## 2. 交付物

- 技能：`.pi/skills/upstream-kernel-style/SKILL.md`（含正/反例，引
  `archive/20261219-reports-old/upstream-verbosity-targets-20261130.md`、`archive/20261219-reports-old/upstream-issues-mining-20261130.md`、
  `archive/20261219-reports-old/upstream-readiness-audit-20261201.md`）。
- 机器检查：`scripts/msg-style-check.py`（`--selftest` 5 例全过；三态退出码 0/1/2；
  产品名名单在脚本顶部 `PRODUCT_NAMES` 可改；逐补丁判定，cover letter 沿用系列路径并集；
  `Tested on <设备>` 证据行与 trailer 只 warn 不判红）。

## 3. 全仓扫描结果（102 个带 `*.patch` 的在飞系列）

**总体：rc=0 绿 8 / rc=1 红 94 / rc=2 无。**

### Top-10 违规系列（判红总数 | 枚数 | 正文最多行 | 最严重 3 枚）

1. **10 红 | 5 枚 | 79 行 | `wl2868c-v5-20261102/`** — v5-0002 regulator 驱动 21 行+产品名（Lenovo/TB322FC 写进驱动 prose）；cover 79 行。
2. **10 红 | 5 枚 | 56 行 | `board-dts-conformance-20261201/`** — 三枚 dt-bindings 各 26–56 行（binding 也要压）。
3. **10 红 | 2 枚 | 30 行 | `dsi-phy-muxes-v2-20261116/`** — 30 行/86 列/7 段 + prose 里 Lenovo/Y700（已被上游实测点名线的补丁）。
4. **9 红 | 10 枚 | 99 行 | `m4-camss-series-20261029-v3/`** — cover 99 行；csiphy 2.4.0 补丁 30 行。
5. **9 红 | 5 枚 | 78 行 | `m6-b5-v2-20261102/`** — cover 78 行；两枚 drm/msm/dsi 22–26 行。
6. **9 红 | 5 枚 | 36 行 | `v4l2-compliance-iris-20261127/`** — 两枚 32–36 行；82 列超宽。
7. **9 红 | 4 枚 | 184 行 | `dwc3-v14-20261124/`** — cover 184 行；binding 38 行。
8. **9 红 | 4 枚 | 80 行 | `dwc3-v15-20261125/`** — 同上（cover 80 行）。
9. **8 红 | 5 枚 | 58 行 | `wl2868c-v4-20261031/`** — 驱动 21 行 + 产品名；cover 58 行。
10. **8 红 | 4 枚 | 251 行 | `m3-dwc3-v7-20261106/`** — cover **251 行**（全仓最惨）；两枚 25–38 行。

（全量逐系列输出可重放：`for d in patches/upstream/*/; do scripts/msg-style-check.py "$d"; done`）

### 产品/平台名判红系列（16/102 有命中；prose 判红典型）

- `m2-2026-10-13/`（dpu_hw_catalog + qcom_battmgr prose 里 Lenovo/Y700/TB322FC，共 6 处）
- `dsi-phy-muxes-v2-20261116/`（4）、`q28-dispcc-2026-10-22/`（3）、`battmgr-sdp-20261129-v17/`（已降级为 `Tested on` warn）
- `wl2868c-v2/-v2b/-v4/-v5/-driver/`（regulator 驱动 prose 提「The device is used on the Lenovo Legion Tab」）
- `novatek-nt36536-panel-v1/`、`m6-dsi-phy-v3/`、`m6-dsi-pll-v2-sent/` 等。

### 若 reviewer 只读 commit message，最先被回「too verbose / irrelevant」的排序

1. **cover letter 超长系**：`m3-dwc3-v7`(251)、`dwc3-v14`(184)、`dwc3-v10`(133)、`m4-camss-series-20261029-v3`(99)、`wl2868c-20261104-v6`(88) —— Konrad/Phosh 侧同类先例（blurp）都是被直接要求删。
2. **驱动 prose 带产品名/用例叙事**：`m2-*` battmgr/dpu、`wl2868c-v5` regulator、`dsi-phy-muxes-v2` —— 正撞 Dybcio 第 3/4 句。
3. **单补丁超 20 行且段落堆叠**：`board-dts-conformance-20261201` 三枚 binding（56/27/26 行）、`v4l2-compliance-iris` 两枚。
4. **81 行超宽**：全仓 14 处 >75 列（`v4l2-compliance-iris` 82、`dsi-phy-muxes` 86 等）——小事但显眼。
5. **AI 腔词命中**：全仓 prose 命中 `comprehensive/robust/leverage` 等 0 处判红词（好现象）；主要问题不是词，是**长度与产品叙事**。

### 绿色系列（8 个，可作为改写模板）

`aw86927-20261027-v2/`、`camss-icc-20261031/`、`dispcc-reset-v2-20261113/`、`m1-2026-10-14/`、
`m1-pas-dtbfw-20261027/`、`m3-6-2026-10-13/`、`q28-dispcc-v2-20261029/`、`wl2868c-20261028-v2/`。

## 4. G5 接入建议（不改脚本，待父代理裁定后另 lane 实现）

把 `msg-style-check.py` 作为 **G5** 接入 `scripts/send-preflight.sh`（现四门 G1–G4，见脚本头注释）：

- **参数**：沿用现有门模式——`--series` 时对目录跑 `python3 scripts/msg-style-check.py <dir>`；`--patch` 时对每枚文件跑。零新增选项。
- **判红口径**：G5 rc=1（有 RED）⇒ 整体拒发（与 G2 同级）；rc=2（仅 WARN）⇒ 不拒发，但 WARN 明细写入 receipt，`--strict-style` 选项可升级为拒（默认 warn 放行）。
- **与 `--allow-verbose=<理由>` 的关系**：新增可选旗标；给该旗标时 G5 的 RED 降级为「记录 + 照常进 receipt（行首 `G5-SKIP <理由>`）」，但**不印** `PREFLIGHT_OK` 的豁免混入——receipt 里显式一行 `G5: ALLOWED-VERBOSE <理由> <sha256-of-series>`，让 SEND 模板与事后审计都能看到这是有理由的放行。理由必填非空，防顺手绕过。
- **receipt 追加**：G5 段落 = 命令行 + VERDICT 行 + 全部 RED/WARN 明细（不限 20 行尾）。
- **实现注意**：G5 纯 stdin/文件读取，无环境依赖，rc=2「环境不满足」语义不会与 warn 态混淆（脚本的 2 = 仅 warn，建议 send-preflight 里映射为门 PASS+WARN，环境错误另用 127 捕获）。

## 5. Verify 记录

- ① `--selftest`：5/5 ok（真啰唆段判红=1、产品名泄漏判红=1、合法 board DT=0、简洁段=0、无数字形容词=2），selftest PASS。
- ② 三系列原始输出（节选，全文可重放）：
  - 红（产品名+超长，`dsi-phy-muxes-v2-20261116`，rc=1）：
    `RED: 正文非空行 30 > 20 / 1 行超过 75 列（最长 86）/ 段落 7 > 3 / 通用驱动出现产品/平台名 'Lenovo' / 'Y700' → VERDICT: RED`
  - 绿（`camss-icc-20261031`，rc=0）：两枚均 `OK → VERDICT: GREEN`。
  - warn 态（`battmgr-sdp-20261129-v17`）：`RED: 段落 6 > 3` + 三条 `WARN: Tested on … 产品名（灰区）` → VERDICT RED。
- ③ `python3 -m py_compile scripts/msg-style-check.py` 通过。
- ④ `scripts/check-doctor.sh --fast`：FAIL=0 WARN=0；`gen-scripts-index.py --check` 报 STALE（新增脚本），已按体例重生成 `scripts/README.md`（420 入口）后 `--check` OK——这是「唯一写入」三件之外唯一的机械登记变更（任务硬约束本身授权）。
- ⑤ `git status --porcelain`：本任务文件 = `scripts/msg-style-check.py`（新）、`scripts/README.md`（索引重生成）、报告本件、`.pi/skills/upstream-kernel-style/SKILL.md`。另有**非本任务**的既存脏项：`.pi/plans/2026-12-01-查漏补缺派发.md`（M）与 `scripts/send-approval.sh`（??），未触碰。

## 6. 残余风险 / 未决

- subject 折叠行（RFC2047/续行）只取首个 `Subject:` 行，跨行 subject 的长度判断可能偏短（不影响判红主口径）。
- 段落/行数硬线（≤3 段/≤20 行）是按 Konrad 原话推导的本仓口径，比内核社区实际中位（~5 行正文）更松、比我们历史更严；若上游再给量化反馈可直接改脚本顶部常量。
- 「Tested on <设备>」灰区当前 warn：若 reviewer 明确连证据行都不要，把该分支从 warn 改 red 即可。
- 审计的 94 个红系列**本轮不改动**（硬约束：不改任何已有补丁文件）；改写工作量估算 ≈ 20 个系列需实质重写 cover，16 个系列需清产品名 prose。
