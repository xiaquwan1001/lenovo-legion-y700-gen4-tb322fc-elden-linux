# 机器人评审全扫 · 2026-12-05（第十六轮 lane b，只读常设全扫）

本报告只记 bot 评审机检读数与逐条判真伪，**零外发、零改动**（除本文件与 `LANE-b.md`）。取证时间 =
`2026-12-05 10:40–10:58 CST`（= `02:40–02:58Z`）。本 lane 与前一轮姊妹件 `reports/bot-review-sweep-20261205.md`
（第十五轮 lane b，取证至 `22:18Z`）衔接；窗口内唯一变化 = WCN7861 成对系列（`D11`）已投且拿到 sashiko 回帖。

## 1. self-test 读数

- 命令：`timeout -k 5 300 python3 scripts/bot-review-check.py --self-test`
- 读数：**`[selftest] 64/64 PASS`，rc=0**（本 lane 现跑；stdout 末行原文）。与上一轮 `64/64 PASS` **逐字相同**，
  工具本体未改（`git log -1 -- scripts/bot-review-check.py` 仍是 `a3f8595d52`，第十四轮收口那次）⇒ 跨轮可比。

## 2. 全扫（`patches/upstream`）

命令（与上一轮逐字相同，未加 `--cache/--offline/--patchwork-backfill`，单次前台跑完）：

```
timeout -k 5 2400 python3 scripts/bot-review-check.py --series-dir patches/upstream   # log /tmp/b-xvi-scan.log
```

- 结束时间 `2026-12-05T02:51:40Z`（log mtime），**`RC=1`**。
- 工具小结行原文：**`小结：66 个目标，未核 38，机器人结论 68 条（未处理 7：High 1 / Medium 1 / Low 5）`**，
  另有一行 `★ 扫描不完整：38 个目标未核`。
- 自证口径：`[High]` 20 / `[Medium]` 25 / `[Low]` 23 行（合计 68），其中 `状态: **未处理**` 恰 7 行
  （`grep -c '状态: \*\*未处理\*\*'`），其余 61 行 `状态: 已处理`（与上一轮 61 条结论集合逐条一致）。
- 66 = `patches/upstream/*/` 下**含 `.patch` 的子目录数**（现查 `ls -d patches/upstream/*/*.patch | sed 's|/[^/]*$||' | sort -u | wc -l` = 66；总目录 133）。

## 3. 与上一轮（`reports/bot-review-sweep-20261205.md`）逐项对照

| 读数 | 上轮（`22:18Z`） | 本轮（`02:51Z`） | 差 | 定因 |
|---|---|---|---|---|
| self-test | 64/64 PASS rc=0 | 64/64 PASS rc=0 | 0 | 工具未改 |
| 目标数 | 65 | **66** | **+1** | 新增 `patches/upstream/wcn7861-bt-20261205/`（3 枚 patch，`SENT.md` 落盘） |
| 未核 | 38 | 38 | 0 | 见下 |
| 机器人结论 | 61 | **68** | **+7** | 新系列 sashiko 2 封回帖 ⇒ 7 条结论（1 High + 1 Medium + 5 Low） |
| 未处理 High/Medium/Low | 0/0/0 | **1/1/5** | +7 | 7 个新 key 台账里全无（逐 key `grep -c` 均 = 0） |
| rc | 2 | **1** | **-1** | 判据 `rc_for()`：有未处理 `[High]` ⇒ 1；上一轮 2 = 纯「未核」覆盖债 |

**rc 变化定因（三条排除法，全部现查）**：

1. **不是网络失败**：本轮无 `未核 … 拉取失败/超时` 行，38 条未核全部是「取不到任何 MID（没有 `logs/sent-*`、`.patch` 无 `Message-ID`）」，
   与上一轮同因、同样 38 条；且 sashiko 两封回帖本轮**确实取到了**（`bot-mid=sashiko-outbox-250931/250938@kernel.org`）。
2. **不是台账 key 漂移**：`--key-migration-audit`（只读）现跑 ⇒ `台账 key 114 个；新口径命中 61；仅旧口径兑住 0；无法映射 0`；
   7 个新 key（`22600e3ae1829c37` / `a8f2d48119b787c9` / `edc1ffddb120976c` / `cfab5662737cc50d` / `35020b99af372e93` /
   `4089ef80c414b1e5` / `e86698a3331bda42`）已在**新口径**内，只是台账里没有行（= 真·未处理）。
3. **是「新系列从『未核』变成『已核』」**：`wcn7861-bt-20261205` 上一轮扫描时被计入 38 条未核（当时只有 `logs/dry-run-*`）；
   本轮 `logs/sent-20261205T015945Z.txt` + `SENT.md` 的三枚 MID 已在位 ⇒ 目标从 65→66 且它不再算未核。
   **未核数因此没降**：增删相抵 —— 现查 `diff` 上轮 38 条与本轮 38 条未核清单 **逐字相同**（`cmp` 判 IDENTICAL），
   即 `wcn7861-bt-20261205` 在上一轮清单里本就不存在（上一轮 +1 的那条是 `wcn7861-bt-driver-20261205`，仍在列）。

## 4. `[High]` 判真伪（当轮判，只判不改）

### H1 `4089ef80c414b1e5` · `[High]` · `wcn7861-bt-20261205` · 「8 Mbps max-speed silently mapped to 115200」

**判定：真缺陷（代码级，direct evidence）。** 复现路径全部本机源码可指认，未采信机器人措辞：

| 步 | 依据（文件:行） | 事实 |
|---|---|---|
| ① DT 侧确实写 8 Mbps | `patches/upstream/wcn7861-bt-20261205/0001-*.patch:99` `+            max-speed = <8000000>;`；**板级实装同一值** `build/daily/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts:3042` `max-speed = <8000000>;` | 不是「只出现在例子里的假想值」，本机 `[实测]` 沉在这 |
| ② 驱动读进 `oper_speed` | `drivers/bluetooth/hci_qca.c:2450-2452` `device_property_read_u32(&serdev->dev, "max-speed", &qcadev->oper_speed)`；`hci_qca.c:639-640` 拷进 `hu->oper_speed` | 8 000 000 进入 `qca_get_speed(hu, QCA_OPER_SPEED)` |
| ③ 映射表无 8 Mbps | `hci_qca.c:1312-1346` `qca_get_baudrate_value()`：case 到 `3500000` 为止，**无 8000000**，`default: return QCA_BAUDRATE_115200`（`btqca.h:58` `QCA_BAUDRATE_115200 = 0`） | 控制器被命令切到 115200 |
| ④ 主机侧照样切 8 Mbps | `hci_qca.c:1542-1548` `qca_baudrate = qca_get_baudrate_value(speed); qca_set_baudrate(hdev, qca_baudrate); … host_set_baudrate(hu, speed);`；`hci_qca.c:1403-1409` `host_set_baudrate()` 返回 **void**（`serdev_device_set_baudrate()` 的 rc 被丢弃） | 两侧速率指令不一致，且**没有任何错误路径** |

**严重度口径（与机器人的「silently」一致，不夸大）**：这不是「BT 直接起不来」。本机 2026-12-01 实测绿基线是
`Bluetooth: hci0: QCA FW build version: BTFW.BRAHMA.2.0.0-00306-PATCHZ-1_DEF` + `QCA setup on UART is completed`
（`reports/t83-a-class-firmware-swap-20261201.md:244`）——BT 能用。所以**真机形态 = 参数死掉、静默停在 115200**：
`max-speed = <8000000>` 这个属性在 WCN7861 上不可能生效，DT 与实际链路速率不符，吞吐按设计意图差 ~69×。
（推断：host 侧 8 Mbps 未真正生效才使链路仍通；依据 = ④ 的 rc 被丢弃 + 上表 ③ 的静默 115200。缺一条
`dyndbg` 下 `Set UART speed to 8000000` 与 `host_set_baudrate` 生效值的实机读数来坐实，见 §7「缺证据」）

**修法（只记不执行）**：两条，(a) 把 DT/例子改成 `<3200000>`（`qcom,wcn7850-bt.yaml` 例子用的就是 3200000，且映射表有 case）——
最小、可立即做；(b) 给 `qca_get_baudrate_value()` 加 8 Mbps 映射 —— 需先证 WCN7861 控制器固件真支持 8 Mbps（**未证**）。
本 lane 不做取舍，交由父代理/后续 lane 裁定。

### 4.1 与 lane a 结论对齐

lane a（`reports/d10-monitor-20261205-b.md` §3.4 / §A1）判「真（源码级，`qca_get_baudrate_value()` 无 8 Mbps case）」，
本 lane **独立复核后同判，且加强两点**：① 不只是 binding 例子，**板级 DTS 第 3042 行也是 8000000**（lane a 未点）；
② 补上 `host_set_baudrate()` rc 被丢弃（`hci_qca.c:1403`）⇒ 解释了「真机仍绿」而不是与之矛盾。
两报告无冲突。

## 5. `[Medium]` / `[Low]` 抽样定性（1 Medium + 5 Low，全判）

### M1 `e86698a3331bda42` · `[Medium]` ·「falls back to WCN7850 firmware」— **判真（conditional）**
`0002-*.patch:29` `+ { .compatible = "qcom,wcn7861-bt", .data = &qca_soc_data_wcn7850 }` ⇒ `soc_type = QCA_WCN7850`；
`btqca.c:828` 该 soc_type 的 rampatch 默认名 `qca/hmtbtfw%02x.tlv`、`btqca.c:922` nvm 默认名 `hmtnv…`
—— 与 WCN7861 实际镜像名（`brhbtfw20.tlv` / `brhbtnv20.bin`）不同。**触发条件** = DT 不给 `firmware-name`；
本机 DT 给了（`sm8750-lenovo-elden.dts:3030`），故本机不受影响；风险面 = 别的板抄 binding 但不给 `firmware-name`。
（direct evidence：源码 + 本机 DT 两处互证）

### L1 `22600e3ae1829c37` · `[Low]` ·「qcom,wcn7861-bt.yaml duplicates」— **重复为真，但「并入 wcn7850」的建议判误报**
`diff` 新 yaml 与 `qcom,wcn7850-bt.yaml`：`properties`（7 路 supply + 逐字相同的 description）/`required`/`allOf` 三块基本相同，
仅 `compatible`、`description`、例子不同 ⇒ **重复是事实（direct evidence）**。但机器人建议的「并入 wcn7850 + compatible enum」
与上游自身走向相反：树内 `Documentation/devicetree/bindings/net/bluetooth/` 已有 **按芯片拆开的 9 个** schema
（`qcom,qca2066/qca6390/qca9377/wcn3950/wcn3990/wcn6750/wcn6855/wcn7850-bt.yaml`），且逐文件重复 supply 就是这一拆分的产物
（`diff qcom,wcn6750-bt.yaml` vs `wcn7850-bt.yaml` 的 `properties` 段同样只差 chip 专有项）。**上游先例**：Krzysztof Kozlowski
`[PATCH v3 10/11] dt-bindings: bluetooth: qcom,wcn7850-bt: Split to separate schema`（lore：`https://lkml.org/lkml/2025/12/17/1102`、
spinics `linux-bluetooth/msg124927`）。⇒ 处置 = **保持独立文件**（与上游同构），只删与 `qcom,bluetooth-common.yaml` 重复的部分（见 L2）。
**这条与 lane a 的倾向有分歧**：lane a §A3 写「并入 wcn7850 binding 更可能被接受」；本 lane 判该倾向与上游近期拆分动作相反，
建议父代理按「独立 schema + 去重」定稿。（interpretation，依据 = 树内 9 个同构文件 + 上述 lore 先例）

### L2 `a8f2d48119b787c9` · `[Low]` ·「redundant firmware-name definition」— **判真**
新 yaml 的 `firmware-name`（`minItems: 1` + 两条 description）与 `qcom,bluetooth-common.yaml` 里的
`firmware-name` 块**逐字相同**，而后者已由 `allOf: - $ref: qcom,bluetooth-common.yaml` 引入 ⇒ 重复定义、语义零增量。（direct evidence）

### L3 `edc1ffddb120976c` · `[Low]` ·「redundant wording and capitalization in commit subject」— **判真（纯风格）**
现 Subject = `dt-bindings: Bluetooth: add schema for Qualcomm WCN7861`；上游同族提交实际写法是小写子系统 + 芯片前缀，
例如同年同目录的 `dt-bindings: bluetooth: qcom,wcn7850-bt: Split to separate schema`（同上 lore 链接）⇒ 应为
`dt-bindings: bluetooth: qcom,wcn7861-bt: …`，且「add schema for」不是上游惯用式。**零功能影响**，但与项目风格硬线（不写多余话）同向。（interpretation，依据 = 上游先例）

### L4 `cfab5662737cc50d` · `[Low]` ·「top-level description states schema rationale not hardware」— **判真（纯文档）**
新 yaml `description:` 三段讲的是「为什么单独一个 compatible / 为什么不复用 wcn7850-bt」（`0001-*.patch:41-43`），
属 schema 组织理由；上游惯例是写硬件（如 `qcom,wcn7850-bt.yaml` 无 description）。合并建议 = 删该段或改述芯片本体。（direct evidence）

### L5 `35020b99af372e93` · `[Low]` ·「example max-speed unsupported by hci_qca」— **判真，且与 H1 同根**
例子里 `max-speed = <8000000>`（`0001-*.patch:99`）落在 §4 ③ 的 `default → 115200`；对照 `qcom,wcn7850-bt.yaml` 例子用的是
`max-speed = <3200000>`（有 case）。**修 H1(a) 即自动消掉本条**（一个改动解两条）。（direct evidence）

## 6. 台账动作

**零写入。** 未调用 `--record / --migrate-keys --write`；`versions/bot-review-handled.tsv` 未改（`wc -l` = 116，末行日期仍 `2026-12-04`）。
7 条未处理按「只判不改」留给父代理收口时登记（本轮 lane b 的边界即判定，不含台账写）。

## 7. 结论 / 残留 / 缺证据

- **本轮 bot 面有 7 条真待办（1 High + 1 Medium + 5 Low）**，全部落在同一个新系列 `wcn7861-bt-20261205`（我方 12-05 01:59Z 投出）。
- self-test `64/64 PASS`（rc=0）；全扫 **`rc=1`**：66 目标 / 未核 38 / 结论 68 / 未处理 7（High 1 / Medium 1 / Low 5）。
- 覆盖面残留：未核 38（覆盖债，判据 = 无 MID），不因本 lane 消解；消除路径 = 给备料目录补 `logs/sent-*` 或投递后 `.patch` 带 `Message-ID`。
- **缺证据（唯一一条）**：H1 的实机形态是「静默 115200」而非硬失败——这一步是 inference，坐实需要一条
  `dyndbg="file hci_qca.c +p"` 下的 `Set UART speed to 8000000` 与 `host_set_baudrate` 实际生效速率读数（需上机，本轮不做）。
- 门禁：见 `bash .pi/plans/2026-12-05-ATL-P2沙箱与D12裁定/gate.sh --lane b` 现跑结果（A1 报告契约 / S1 self-test 现跑 / X 阴性对照）。
