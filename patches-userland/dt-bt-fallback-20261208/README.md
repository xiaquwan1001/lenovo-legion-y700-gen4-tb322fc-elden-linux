# dt-bt-fallback-20261208 — D07 的 DT 半：板 DTS 的 BT `compatible` 改成 WCN7861/WCN7850 fallback 对

> **状态：未投递（本机验证件）。** 未 `git send-email`、未开 MR、未进 `patches/upstream/`、未碰设备。
> 台账条目 = `versions/dt-conformance-ledger.tsv:8`（D07）。取证与四处门读数 = `reports/t82-d07-dt-fallback-20261208.md`。
> 生成基线：`build/daily` HEAD `4da9a8b6`（`arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` 在 `t86-7.4-rc5` 与
> 该 HEAD 上同形，故补丁对两棵树都 `git apply --check` 干净）。

## 0. 这一枚是什么 / 不是什么

| | |
|---|---|
| **是** | 板级 DTS **一行**改动：`compatible = "qcom,wcn7861-bt"` → `compatible = "qcom,wcn7861-bt", "qcom,wcn7850-bt"`，用来把节点交给在飞的 `wcn7861-bt-v4/v5` binding 的 fallback 对校验。 |
| **不是** | 不是上游系列、不是新 binding、不是驱动改动；单独打进今日的树会让 `dtbs_check` 从 0 变 1（见 §3 第 2 条），**必须先有 binding**。 |

## 1. 三问门

### ① 为什么是这个形状（fallback 对，而不是独立 compatible / 新节点）

- 在飞的 binding（`patches/upstream/wcn7861-bt-v4-20261206/`，v5 同 hunk）把 `qcom,wcn7850-bt.yaml`
  的 `compatible` 改成 `oneOf`：`[qcom,wcn7861-bt, qcom,wcn7850-bt]` 成对项 + 裸 `qcom,wcn7850-bt`；
  并对 7861 对加 `if/then`：`firmware-name` 必填（v5 再加 `minItems: 2`）。
  ⇒ **schema 侧只认"对"**，板级写单值 `qcom,wcn7861-bt` 就是 D07 那条
  `failed to match any schema`（R36 V1 逐字复现；v4 单独在树里则是 `['qcom,wcn7861-bt'] is too short`，R36 V2）。
- 上游先例 = `qcom,wcn6755-bt` → `qcom,wcn6750-bt` 走同一 fallback 形态（v4 的 hunk 就是照它写的）；
  独立 `qcom,wcn7861-bt.yaml` 是 v3 的老路（与 wcn7850 逐字重复），已被 v4 取代 ⇒ 不再复活。
- 板级已写两条 `firmware-name = "brhbtnv20.bin", "brhbtfw20.tlv"`，`if/then` 与 v5 的 `minItems: 2` 都满足，
  所以 DTS 侧**只需**补 fallback 对，不需要动 `firmware-name`。
- 驱动面不受影响：上游 `hci_qca.c` 的 of_match 只有 `qcom,wcn7850-bt`，成对写法仍能匹配（取最具体项）；
  本地树另有 7861 条目，行为不变（只读核对见 `reports/t82-d07-prep-r36-20261206.md` §5 第 4 条）。

### ② 上游现状

- `qcom,wcn7861-bt` **在上游没有任何 binding**（7.3.6 / 7.4-rc5 的 `qcom,wcn7850-bt.yaml` 只有 `qcom,wcn7850-bt`），
  所以纯上游 schema 下 D07 必然出现（run C 44 条里的一行）。
- binding 半在飞：v4 已投（patchwork `15060414`），v5 = v4 + 两条 bot 机械修的备料（**均未投 v5**，
  且本轮不开任何发送闸，放行条目见 `TASKS/HUMAN.md`）。
- 板 DTS 的 BT 节点**尚未进入任何上游 `elden-dts-v*` 系列**（全族 grep `wcn7861` = 0 命中）⇒
  这一行的收件人 = 将来那份板 DTS 系列的 manager（不是单独一封 DTS 补丁）。

### ③ 不做的后果

1. **D07 永不消失**：binding 合入后，若板 DTS 仍写单值，`dtbs_check` 立刻从 `failed to match any schema`
   变成 `compatible: 'oneOf' conditional failed … is too short`（R36 V2 实测）⇒ 诊断从 run C 挪进 run A，
   本机日常线由绿转红；上游那份板 DTS 也会被 reviewer 直接指出写法不合 schema。
2. **拖到板 DTS 上行时才改**：那时同一处要在 review 里来回一轮，且会把"DTS 与 binding 不匹配"这种纯机械问题
   摊到维护者面前。
3. **改成独立 compatible**（H19 若裁成那条路）：本补丁作废，得回到"单值 + 独立 binding + 驱动 of_match"三件套
   （v3 形态，现存 `patches/upstream/wcn7861-bt-v3-20261205/`），代价是重复一份与 wcn7850 逐字相同的 schema。

## 2. 用法

```bash
cd <含本板 DTS 的内核树>
git apply --check /home/xuqianhui/y700-elden/patches-userland/dt-bt-fallback-20261208/0001-*.patch
git apply         /home/xuqianhui/y700-elden/patches-userland/dt-bt-fallback-20261208/0001-*.patch
```

- **前置条件**：树里已有 fallback 对形态的 `qcom,wcn7850-bt.yaml`（即 v4/v5 已合入，或本地已打那枚 binding）。
  在**没有**该 binding 的树上单独打本补丁 = run A 0→1，不要这么做（`reports/t82-d07-dt-fallback-20261208.md` §3 r1）。
- 打完同时删掉本地 `qcom,wcn7850-bt.yaml` 的 `enum` hack（v4 进树会自然覆盖），本地 run A 保持 0。
- 不 commit、不 push；这枚是设备/树侧卫生件，要上行请随板 DTS 系列（`TASKS/README.md` §7 逐次批准）。

## 3. 门（2026-12-08 实测）

| 判据 | 读数 |
|---|---|
| `git -C build/daily apply --check` | rc=0 |
| 对该补丁已落地的树 `apply --check` | rc=1（"补丁未应用"）＝不会重复打 |
| `apply --check -R` 对已落地树 | rc=0 |
| `scripts/msg-style-check.py` | **GREEN**（正文 4 行 / 最长 74 列 / 2 段） |
| `checkpatch.pl --strict --ignore TRAILING_WHITESPACE` | `0 errors, 0 warnings, 0 checks` |
| 门 `scripts/gate-board-dts-pure-upstream.sh`（binding 已在"上游"时） | run A **0** / run C **44→43**，少的那行逐字 = D07 |
| 同上，但 binding 不在树里（阴性对照） | run A **0→1** / run C **44→46** ⇒ 顺序是必需项，不是建议 |

## 4. 边界

- 只动 `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` 一行，不碰 binding / 驱动 / dtsi。
- 未投递、未进 `patches/upstream/`、未碰设备、未改 `versions/dt-pure-upstream-baseline.tsv`。
- 上游若裁成"独立 compatible"（`reply-luiz.txt` 那条线程的 H19），本补丁按 §1③ 第 3 条作废。
