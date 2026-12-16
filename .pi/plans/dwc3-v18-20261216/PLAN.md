# dwc3 v18 rework plan (2026-12-16)

## Trigger
Thinh Nguyen reply 2026-12-15T23:36Z (MID `<ayHJ_BFwMt5vPJWV@vbox>`) to dwc3 v17:
1. receptacle mux should be handled by a separate driver for mux + 2 connectors
2. mux in its own node, not part of dwc3
3. question: why reinitialize controller on same-role port switch
4. port switch never tested — test before resubmitting
5. rebase on Greg's usb-testing

## lane 表（文件互斥）

| lane | 范围（只改这些） | 做什么 | 验收 / gate |
|---|---|---|---|
| **mail-io** | `reports/dwc3-v18-thinh-correspondence-20261216.md` | 往来信件与研究结论，只落这一份报告 | `gate.sh` report 判据：文件存在且非空 |
| **upstream-m** | `wt/dwc3-v18-usb-testing/`、`patches/upstream/dwc3-v18-wip-20261216/`、`reports/dwc3-v18-rework-20261216.md` | fetch gregkh usb `usb-testing`；备干净 worktree；盘点 v17 冲突；起草/实现独立 mux + 两 connector 驱动 | `gate.sh`：report 非空 + worktree `.git` 在位 |
| **physical-exec** | `reports/dwc3-v18-hwtest-plan-20261216.md`、`reports/dwc3-v18-hwtest-incident-20261216.md` | 只读调查设备/DTS/测试可行性并记在机现象（不刷机、不写设备、不动物理接线） | `gate.sh` report 判据：文件存在且非空 |
| **plan-doc** | `.pi/plans/dwc3-v18-20261216/`（PLAN.md、LANE.md、gate.sh、expected-paths.txt） | 守判据面与本表；写面清单见 `expected-paths.txt` | `gateplan check .pi/plans/dwc3-v18-20261216` 无 FAIL |

写面已声明在 `expected-paths.txt`；不碰别的 lane 的文件。

## Gate
- `bash .pi/plans/dwc3-v18-20261216/gate.sh` returns rc 0 when expected report files exist and
  worktree HEAD matches gregkh usb-testing and gate marker checks pass.

## Resources
- no build-slot unless building; device actions serial via `scripts/device-lock.sh`;
- no email sending, no external write actions.
