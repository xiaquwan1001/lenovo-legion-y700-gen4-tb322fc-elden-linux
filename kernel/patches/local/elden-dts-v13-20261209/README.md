# elden 板 DTS v13 备料（第六十七轮 lane c，2026-12-09，未投递）

上一代 = `../../upstream/elden-dts-v12-20261201`（1 枚 pcie0 vdda fixup，未投，需等板文件系列走到
含 pcie 节点那一代折入）。本代在其之上叠 N3 + N5。

## 改动

| 文件 | 内容 |
|---|---|
| `v13-0001-…enable-iris-and-use-upstream-gmu.patch` | **N3**：`&iris { status = "okay"; };`（同 sm8750-mtp 口径；固件名走驱动默认 `vpu35_p4.mbn`，不写 firmware-name 覆盖）。**N5**：板级零 diff——上游 `sm8750.dtsi` 的 `gmu@3d6c000`（reg 0x03d6c000/0x32000）即裁定要用的形态，板文件不加 reg 覆盖（commit message 记了一句 why） |

## 门禁（基线 ca0eb21c2777 = qcom for-next 板文件本体；门脚本默认 7.4-rc5 无板文件故显式 --base）

- G1 GREEN 1/1；G2 GREEN 0E/0W；G3 SKIP（未改 binding）；
- G4 4 条诊断，**与无补丁基线逐条相同**（`g4-baseline-nopatch.log`，净增 0）：willsemi,wl2868c
  无 binding（上游缺 schema）、sm8750-videocc clocks too long（dtsi 存量）、apss-wdt compatible
  conditional（上游 schema）×2 —— 全部存量/上游 schema 面，无一涉及 iris/gmu；
- G5 SKIP（目录无 md5 记录）：带补丁 dtb md5 `130efddd1d910c56e2df4f44437df36b`，
  无补丁基线 `20b128d6bb0d0c4629e7739d1cc39ac5`（存档用，本目录不判 md5）。
- 阴性对照：`negative-control/v13-neg-0001-broken-gmu-reg.patch`（gmu reg 多一 cell）→
  G4 RED 11 条（含 `gmu@3d6c000:reg:1: [0] is too short`），门非橡皮章。
- 风格门 `msg-style-check.py`：GREEN。

## 与 v12 的关系

v13（iris/gmu）与 v12（pcie0 fixup）改的是板文件不同代际的不同子块，互不冲突；建议**分先后**：
v13 跟板文件系列下一批扩容（GPU/console 那代）一起走，v12-0001 只在新增 pcie0 节点那一代
作为 fixup 折入（见 v12 README「投递前还缺什么」），不并包。

## 纪律

未投递、未 commit 主仓、未改 patches/upstream/**、未动台账/INDEX、无外发、无设备操作。
