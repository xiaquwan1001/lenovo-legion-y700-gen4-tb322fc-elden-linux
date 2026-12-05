# STATUS：2026-12-05 第二十五轮（lane a/b 全绿）

## §0 数字结论

- **`bash gate.sh --all` = rc=0**（lane a 11 条 ok / lane b 7 条 ok；阴性对照：删 verdict ⇒ rc=1）。
- **T108 收口**：ATL 输入**没有 ABI 缺陷**；`atl-audio-probe.sh --run tunnel --tap` = **audible（RMS=4632.4，rc=0）**；
  无 `--tap` = **silent（RMS=0.0，rc=1）**。
- **工具件**：`atl-sandbox.sh` 默认前缀探测 = `atl-wrap-20261205`；`atl-audio-probe.sh` 加 `--tap`、采集改 parec 优先；
  `atl-opensles-shim.sh` 加 Enqueue 计数诊断、`--self-test` 仍 **PASS=14 FAIL=0**。
- **WCN7861 v3 备料就绪（未发）**：`patches/upstream/wcn7861-bt-v3-20261205/`，`msg-style GREEN`、`SEND.sh --dry-run` 3 封通过。
- 新 PITFALLS **#844/#845/#846**；报告 `reports/atl-input-r25-20261205.md`。

## §0b lane 表

| lane | 结论 | 关键读数 | 产物 |
|---|---|---|---|
| a | T108 前提推翻 + probe audible | `verdict=audible rms=4632.4 ratio=0.0569`；NEG `silent rms=0.0`；矩阵 demo/gles3jni/sdl2 = 5-window ran_ok；前缀 A/B（atl-20261204 vs wrap）gles3jni 同读数 | `reports/atl-input-r25-20261205.md`、`TASKS/next/T108.md`、`patches-userland/atl-r25-20261205/`、`out/atl-input-r25-20261205/` |
| b | WCN7861 v3 备料 | 两枚正文 BODY-IDENTICAL；1/2 subject 带 `Bluetooth:`；dry-run 3 封 | `patches/upstream/wcn7861-bt-v3-20261205/` |

## §1 逐条判据（`gates/_common.sh` 已固化）

见 PLAN.md §2；原件：`out/atl-input-r25-20261205/.../verdict.tsv`（audible）、`out/atl-input-r25-20261205/.../verdict.tsv`（silent）、
`patches/upstream/wcn7861-bt-v3-20261205/logs/`（msg-style、dry-run）。

## §2 未做 / 交接

- **WCN7861 v3 未发**：等用户批准（与 12-09 四项 ping 同批；`sch-20261205-236ac9` 不发送）。
- 一次性前缀 `~/.local/atl-wrap-r25`（诊断 libandroid）可随时 `rm -rf`；生产前缀未改。
- 按键面（`AKeyEvent_getKeyCode` 恒 0）不在本轮范围，需要时另立卡。
