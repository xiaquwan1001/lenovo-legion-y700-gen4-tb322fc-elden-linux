# 机器人评审全扫 · 2026-12-05 三轮（第十七轮 lane d，只读）

本报告只记 bot 评审机检读数与 `[High]` 当轮判真伪，**零外发、零改动**（除本文件与姊妹件 `reports/d10-monitor-20261205-c.md`、`LANE-d.md`）。取证时间 = `2026-12-05 11:32–11:40 CST`（= `03:32–03:40Z`），窗口 = `2026-12-05T02:33:28Z → 03:39:44Z`。衔接上一轮姊妹件 `reports/bot-review-sweep-20261205-b.md`。

## 1. self-test

```
timeout -k 5 300 python3 scripts/bot-review-check.py --self-test
[selftest] 64/64 PASS          # rc=0（本 lane 现跑，末行原文）
```

与上一轮、上上轮 **逐字相同**（`64/64 PASS`，rc=0）。工具本体本轮未改。

## 2. 全扫（`patches/upstream`，与上轮逐字相同命令）

```
(timeout -k 5 2400 python3 scripts/bot-review-check.py --series-dir patches/upstream > /tmp/d17-scan.log 2>&1; echo "RC=$?") &
```

- 起 `2026-12-05T03:32:56Z`，止 `2026-12-05T03:38:xxZ`（log 末行 `RC=1`），前台跑完。
- 小结行原文：**`小结：66 个目标，未核 38，机器人结论 68 条（未处理 7：High 1 / Medium 1 / Low 5）`**，另有 `★ 扫描不完整：38 个目标未核`。
- 自证：`^[High]` 20 行 / `^[Medium]` 25 行 / `^[Low]` 23 行（合 68）；`状态: **未处理**` 恰 7 行 ⇒ **rc=1**（判据 `rc_for()`：有未处理 `[High]` ⇒ 1）。

## 3. 与上一轮对照（**窗内无新系列 ⇒ 与上轮同，差异 0**）

| 读数 | 上轮（`02:51Z`） | 本轮（`03:38Z`） | 差 |
|---|---|---|---|
| self-test | 64/64 PASS rc=0 | 64/64 PASS rc=0 | **0** |
| 目标数 | 66 | 66 | **0** |
| 未核 | 38 | 38 | **0** |
| 机器人结论 | 68（H20/M25/L23） | 68（H20/M25/L23） | **0** |
| 未处理 High/Medium/Low | 1 / 1 / 5 | 1 / 1 / 5 | **0** |
| rc | 1 | 1 | **0** |

**机械对照（不是眼比）**：

```bash
grep '^未核 ' /tmp/b-xvi-scan.log > /tmp/u_b.txt   # 上轮 log（仍在 /tmp）
grep '^未核 ' /tmp/d17-scan.log   > /tmp/u_c.txt
wc -l /tmp/u_b.txt /tmp/u_c.txt      # 38 / 38
cmp /tmp/u_b.txt /tmp/u_c.txt && echo IDENTICAL   # ⇒ IDENTICAL（逐字相同）
```

7 个未处理 key（本轮现抓）与上轮报告 §3 完全一致：`22600e3ae1829c37` `35020b99af372e93` `4089ef80c414b1e5` `a8f2d48119b787c9` `cfab5662737cc50d` `e86698a3331bda42` `edc1ffddb120976c`（集合相同、条数相同）。
**窗内我方新投 = 0**（`find patches/upstream -maxdepth 1 -newermt 2026-12-05T02:33:28Z` 空；Sent 末封 `01:59:45Z`）⇒ 本轮扫描与上轮是**同一输入的重复读数**，差异 0 是预期结果，不是漏扫。

## 4. `[High]` 当轮判真伪

**`4089ef80c414b1e5` · [High] · `wcn7861-bt-20261205` ·「8 Mbps `max-speed` silently mapped to 115200」**

**判定：同上轮，已判真，已转台账 D14。** 本轮无新证据、无新补丁、系列未动，故不下新结论；上轮判真的三层依据（`hci_qca.c:1312-1346` `qca_get_baudrate_value()` 无 `8000000` case ⇒ `default: QCA_BAUDRATE_115200`；`hci_qca.c:1542-1548` 控制器切 115200 / 主机切 8 Mbps；`hci_qca.c:1403-1409` `host_set_baudrate()` rc 被丢弃 ⇒ 真机仍「绿」但参数死掉）**逐字结转**，未复核改动（本 lane 只读、不改源码树）。

补充（本轮新增、属自动化侧、不改结论）：patchwork 在 `03:16–03:22Z` 对 `devicetree` 副本 `15056667` 落 4 条 check，其中 `sashiko warning`「Sashiko found 5 potential issues」记的是 5×`[Low]`（见 `reports/d10-monitor-20261205-c.md` ⑦），**不包含**这条 `[High]`，也不构成新的待办。

## 5. 未处理的 Medium / Low（只列，不重判）

`e86698a3331bda42` `[Medium]`（无 `firmware-name` 时回落 WCN7850 固件名，条件成立/本机不受影响）、`22600e3ae1829c37` `35020b99af372e93` `a8f2d48119b787c9` `edc1ffddb120976c` `cfab5662737cc50d` 五条 `[Low]`——上轮已逐条判真（1 条 Medium 判「机制成立、条件触发」；`[Low]` 中「并入 wcn7850」的建议判误报、其余 4 条判真）。本轮输入不变，**结论不改**，全部结转 **D14**（lane b 的 v2 草案对应修复，未发出）。

## 6. 台账动作

**零写入。** 未用 `--record / --migrate-keys --write`；`versions/bot-review-handled.tsv` 未改。

## 7. 结论 / 残留

- self-test **`64/64 PASS`（rc=0）**；全扫 **`rc=1`**：**66 目标 / 未核 38 / 结论 68 / 未处理 7（H1 / M1 / L5）**。
- **与上轮差异 0**（未核清单 `cmp` 逐字相同；7 个 key 集合相同），定因 = 窗内我方零新投、无新系列。
- 覆盖债不变：未核 38 = 「取不到任何 MID」的备料目录（补 `logs/sent-*` 或 `.patch` 带 `Message-ID` 才消）。
- 残留：`[High]` 的实机形态「静默 115200」仍是 inference，坐实需上机 dyndbg 读数（lane c 面，本轮不做）。
