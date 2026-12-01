# patch-claim-check：修前向门禁（2026-12-03）

## 为什么存在

直接整改两封 maintainer 拒信：

- 0002（dt-bindings leds qcom,spmi-flash-led），Luca Weiss：
  **"all three claims are completely bogus … you run this on a completely different source tree"**
- 0001（dt-bindings pci qcom,pcie-sm8550 vdda-supply），Konrad Dybcio：**"this is slop"**

根因：0002 的三条 claim（`power-supplies` / `qcom,battery-current-limit-microamp` /
`qcom,battery-voltage-min-microvolt` + `leds-qcom-flash.c:248/256`）是对着**本地 payload 树**
（`build/daily`，含 `patches/replay-20261229/0001-elden-payload-v2-*.patch` 注入的
`qcom_flash_get_battery()` 等）写的；pristine `v7.3.6` 的
`drivers/leds/flash/leds-qcom-flash.c` 对 `power-supplies|battery-*` **零命中**。

## 工具与判据口径

`scripts/patch-claim-check.sh`：

```
scripts/patch-claim-check.sh --patch <file.patch> [--tree <pristine>]
                             [--grep <token>]... [--local-tree <dir>] [--self-test]
```

- **pristine = geekidos-linux 仓库的 `v7.3.6-base` tag，缺该 tag 时回退 `v7.3.6`**。
  本地 payload 树（build/daily 等）**不算证据**；`--local-tree` 只用于诊断
  「写补丁的人为什么以为它存在」（= 循环自证，命中位置照样打印）。
- 从补丁 commit message（第一个独立 `---` 行之前；0004 的 AI 披露块在 `---` 之后，不计）
  提取 `file.ext:NNN` / `file.ext:NNN-MMM` 引用（排除 URL、排除无扩展名 token）：
  - 文件在 pristine 存在 ⇒ 打印该行（或区间）实际内容供人眼核对；按 basename 兜底解析唯一路径；
    行号越界判 FAIL；
  - 文件不存在 ⇒ **FAIL**；`--local-tree` 给定时指出它只在本地树（并打印本地该行）。
- `--grep <token>`：pristine 全树定长串检索，零命中判 **FAIL**，命中打印 `文件:行`。
- 自动扫（auto-backtick 模式）：对 Subject + commit body 中**反引号或双引号包裹、
  无空白的 token**（属性名/函数名形态）自动做同款零命中检查；含空格的散文引语
  （如 "do not match any of the regexes"）一律忽略，避免误报。散文/括号内裸标识符
  （如 `qcom_flash_get_battery()`）不在自动扫范围——写补丁时应显式 `--grep` 补上。
- 退出码三态：`0` 全绿 / `1` 有 FAIL / `2` 环境不满足（树/补丁缺失、worktree 建不出来）。
- **能力边界：脚本判不了语义**（行号是否真支撑论断、属性该不该声明、方向对不对），
  只判「证据能否在 pristine 树里找到」。语义审查仍是人 + reviewer 的事。

## --self-test（mktemp 夹具，4 例）

实测 rc（原样）：

```
---- self-test case 1: pristine real file+line => rc 0   → rc=0 (expect 0)  PASS
---- self-test case 2: nonexistent file ref => rc 1      → rc=1 (expect 1)  PASS
---- self-test case 3: --grep token only in local tree => rc 1 + hint
                                                          → rc=1 (expect 1)  PASS
---- self-test case 4: --grep real upstream symbol => rc 0
                                                          → rc=0 (expect 0)  PASS
---- self-test: all 4 cases OK
```

## 对已发三枚 binding + 0004 的实跑

pristine worktree 实际落位 `/tmp/patch-claim-check-pristine`，HEAD =
`1a0388846138e`（tag `v7.3.6`，“Linux 7.3.6”；`v7.3.6-base` tag 不存在，走了回退）。

| 补丁 | rc | 判定 | 关键行 |
|---|---|---|---|
| `0001-…qcom-pcie-sm8550-document-vdda-supply.patch` | **0** | PASS | auto-scan `vdda` 命中 `drivers/pci/controller/dwc/pcie-qcom.c:480,618,709`；`vdda-supply` 已在 `qcom,pcie-apq8064.yaml:64` 有先例。与 Konrad 的 "slop" 结论不冲突——他拒的是投递方式/质量，本脚本只判证据存在性 |
| `0002-…qcom-spmi-flash-led-document-battery-supply-properties.patch` | **1** | **FAIL（应该红）** | `[FAIL] [auto-backtick] grep 'qcom,battery-current-limit-microamp': ZERO hits in pristine tree`（并指出只在 `build/daily/Documentation/devicetree/bindings/leds/qcom,spmi-flash-led.yaml` = 本地自证）；同款 `qcom,battery-voltage-min-microvolt` FAIL。另：`leds-qcom-flash.c:248/256` 在 pristine 存在但内容是 `*/` 注释尾——行号「存在」恰恰暴露 claim 是对错位文件写的 |
| `0003-…sound-qcom-sm8250-document-widgets.patch` | **0** | PASS | `sound/soc/qcom/common.c:198` 命中 `if (of_property_present(dev->of_node, "widgets")) {` |
| `out/mail-20261203/patches/0004-…usb-psy-name.patch` | **0** | PASS | `usb-psy-name` 命中 `drivers/usb/dwc3/core.c:2237`；`qcom-battmgr-usb` 命中 `drivers/power/supply/qcom_battmgr.c:1052,1080` |

**0004 的边界**：0004 是**重复投递**（与 board-dts-conformance 系列的 0004 同主题），
重复投递本身是流程问题，**不在本脚本判据内**——本脚本只判「claim 能否在 pristine
找到」，判不了「该不该再发一封」。上面 PASS 只说明它的证据本身站得住。

## 验证清单

- `bash -n` ✅；`shellcheck -S warning` ✅（0 输出）
- `--self-test` 4 例 rc 全部符合预期（见上）
- `scripts/check-doctor.sh --fast`：未引入新 FAIL（收尾轮实测）
- `git status --porcelain` 只含本脚本与本报告
