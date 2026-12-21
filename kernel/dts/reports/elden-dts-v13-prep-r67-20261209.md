# elden 板 DTS v13 备料（第六十七轮 lane c，第二次派发，2026-12-09）

> 输入件：`patches/upstream/elden-dts-v12-20261201/`（README+GATES+唯一 patch，未投递）、
> `TASKS/UPSTREAM.md` §N3/N5 行、`archive/2026-12-21-old-reports/n5-gmu-dt-20261205.md`、门脚本
> `scripts/gate-upstream-dtbs.sh`、风格门 `scripts/msg-style-check.py` + upstream-kernel-style SKILL。

## 0. 开工落盘（先读后动）

- 读：v12 目录三件（v12-0001 = 板文件未来 pcie 那代 fixup 载体，未投）、UPSTREAM.md N3/N5、
  n5 取证报告、门脚本全文、风格 SKILL。
- 打算：`patches/local/elden-dts-v13-20261209/` 出 1 枚补丁（&iris okay；gmu 走上游形态 = 板级
  零 diff），门脚本一键五门 + 基线差分 + 阴性对照，结论落本文件。

## 1. 树 base

- 门脚本默认基线 fe6ff8d5d675c（7.4-rc5）**没有** `sm8750-lenovo-elden.dts`，故显式
  `--base ca0eb21c2777`（= qcom for-next 板文件本体「arm64: dts: qcom: sm8750-lenovo-elden:
  add Lenovo Legion Y700 Gen4」，129 行骨架，仓库 `/home/xuqianhui/elden-cache/src/geekidos-linux`）。
- 该 commit 本地无分支包含（repo 只持对象）；基线内 `sm8750.dtsi` 已含 `gmu@3d6c000`
  （reg 0x03d6c000/0x32000）与 `iris`（status disabled）节点。

## 2. 补丁（共 1 枚 + 阴性对照 1 枚）

`patches/local/elden-dts-v13-20261209/v13-0001-arm64-dts-qcom-sm8750-lenovo-elden-enable-iris-and-use-upstream-gmu.patch`
（+4 行：`&iris { status = "okay"; };`，插在 &i2c10 与 &qupv3_2 之间，字母序；同 sm8750-mtp 口径）

- **N3（iris）成立**：板级只需 enable；固件名走驱动默认 `vpu35_p4.mbn`，不写 firmware-name
  覆盖（sm8750.dtsi 的 iris 节点无 firmware-name 属性）。
- **N5（gmu）成立且 = 板级零 diff**：上游 dtsi 的 `gmu@3d6c000` 即 n5 报告裁定的「上游形态」
  （任务口径「reg 0x6c000」= 相对 GPU 基址偏移 0x6c000 ⇔ 绝对 0x3d6c000）；n5 判定驱动
  mmio_offset 由 GPU 基址推导、两种映射功能等价 ⇒ 板文件**不加任何 gmu reg 覆盖**就是
  「直接用上游形态」。补丁 commit message 里记了一句 why（也是防后人把 vendor 地址抄回去）。
- 注意：ca0eb 这一代板文件还没启 `&gpu`/`&gmu`（属后续 GPU/console 扩容代际），v13 不越权代办。
- 风格门 `python3 scripts/msg-style-check.py <系列目录>` = **GREEN**（正文 9 行/3 段/最长 72 列）。

## 3. 五门读数（`scripts/gate-upstream-dtbs.sh patches/local/elden-dts-v13-20261209 --base ca0eb21c2777 --keep`）

| 门 | 结果 | 读数 |
|---|---|---|
| G1 apply | GREEN | 1/1 `--check` rc=0 + 成套 apply 落树 |
| G2 checkpatch | GREEN | 1 枚 0 ERROR / 0 W（中途修过一次：gate 的 checkpatch 不带 --no-signoff，补了 Signed-off-by 后重跑转绿） |
| G3 dt_binding_check | SKIP | 系列未改 Documentation/devicetree/bindings |
| G4 dtbs_check | 4 条诊断（门按「0 诊断」口径记 RED，见 §4 归因） | 目标 qcom/sm8750-lenovo-elden.dtb |
| G5 DTB md5 | SKIP | 目录无 md5 记录（带补丁 md5 `130efddd1d910c56e2df4f44437df36b`；无补丁基线 `20b128d6bb0d0c4629e7739d1cc39ac5`，已存 `logs/` 记录于 gate-dtbs） |

## 4. dtbs_check 4 条诊断归类（基线差分）

**无补丁基线重跑同一 dtb（`g4-baseline-nopatch.log`）= 同样 4 条、逐条相同 ⇒ 本补丁净增 0**：

| 诊断 | 归类 |
|---|---|
| `pmic@2f: failed to match any schema with compatible: ['willsemi,wl2868c']` | 上游 schema 缺口（ca0eb 板文件自带 camera PMIC，树内无该 binding） |
| `clock-controller@aaf0000 (qcom,sm8750-videocc): clocks: … is too long` | 上游 schema（dtsi 存量，与本补丁无关） |
| `watchdog@16410000 … compatible: 'oneOf' conditional failed` | 上游 schema（存量） |
| `watchdog@16410000: failed to match any schema with compatible: ['qcom,apss-wdt-sm8750', 'qcom,kpss-wdt']` | 上游 schema（存量） |

本板（elden 特有、可修）新增 = **0 条**；未触发「>30 条先归类再停」的时间盒条款。

## 5. 阴性对照（判红验证）

`negative-control/v13-neg-0001-broken-gmu-reg.patch`：同一 iris 改动 + 故意给 `&gmu` 写
`reg = <0x0 0x03d6c000 0x0 0x32000 0x0>`（多一 cell，即「reg 改错一位」类错）。
同门重跑：**G4 RED，诊断 4 → 11 条**，新增直指 `soc@0: gmu@3d6c000:reg:1: [0] is too short`
（×2）及 reg_format 连锁 prerequisite。⇒ 门对 reg 类错误确实判红，不是橡皮章。
（G1/G2 仍绿属预期：该错只有 dt-validate 抓得到。）

## 6. 结论

**可投（备料态）**：v13-0001 五门无本补丁引入的红，N3/N5 均成立且最小化。
注意「可投」仍受上游节奏约束：板文件系列（v10 2/2 等在飞件）落地节奏由 M 系列管，本目录
只备料，不投递、不建台账行。

## 7. v13 与未投 v12 的关系（建议）

**分先后，不并包**：v13（iris/gmu）随板文件系列下一批扩容代际走；v12-0001（pcie0 vdda fixup）
只在新增 pcie0 节点的那一代折入（该代新增内容本就不应写 vdda-supply，v12-0001 是其语义载体）。
两者改不同代际不同子块，混包只会让 reviewer 对不上的代数。

## 8. 纪律

未投递、未发信、未 commit 主仓、未改 `patches/upstream/**`、未改 INDEX/TASKS/versions/ledger、
无设备操作。`patches/upstream/elden-dts-v11-20261126` 现状（只剩重定向 README、无 DTS 改动）
与本轮相符，未动。`/tmp/dts13-wt` 一次性 worktree 已 remove/prune；
`~/elden-cache/trees/{active,gate-dtbs}/elden-dts-v13-20261209*` 按 `--keep` 留作复跑缓存
（负控同留 `negative-control*`），树租约 TTL=0 不自动回收，下一轮可复用或手动 release。
