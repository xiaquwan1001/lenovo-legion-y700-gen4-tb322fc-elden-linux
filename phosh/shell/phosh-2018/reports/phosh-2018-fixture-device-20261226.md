# phosh !2018 夹具 F2/F3/F4 设备轮（2026-12-26）

- 被测件：`device/out/phosh-2018-rework-20261226/phosh-2018-rework-9889e244`（sha256 `d67e1875d7828df7b873e0a3bea8e672b52a590bd1ba1ef2ce60f210f97877d4`）
- 命令：`device/scripts/device-lock.sh -w 600 bash phosh/shell/phosh-2018/scripts/phosh-2018-fixture.sh --case F0,F1,F2,F3,F4,F7,F8 --bin <bin> --bin-sha <sha>`
- 结论：**7/7 PASS，`RESULT=PASS`**；F8 恢复 stock **9/9 项**通过。
- 证据：`phosh/reports/artifacts/phosh-2018-fixture-20261226T140422Z/`（`summary.txt`、`f2-inject.log`、`f3-timing.tsv`、`f4-tap.log`、`f7-log-clean.txt`、`restore-verification.log`、`f4-screenshots/`）

## 用例读数

| 用例 | 结果 | 关键读数 |
|---|---|---|
| F0 基线只读 | PASS | pre sha=stock、pids=1、greetd=active、orientation-lock=true、Transform 270 / Scale 3.199219 |
| F1 部署+置档 | PASS | 新 pid 唯一稳定、exe sha 匹配、debug_env=OK、`unlock_via_wtype=1`、基线 mode=2/claimed=1/SUGG=(null)/BUTTON=0 |
| F2 四方向注入 | PASS | left-up/bottom-up/right-up → `SUGG orient=<orient>` + `BUTTON transform=1/2/3` + journal `Rotation suggestion: <orient>`，expire 回 `(null)/0`；阴性（不注入/normal/undefined/lock）全 PASS |
| F3 300 ms / 5 s 时序 | PASS | appear 300.5 ms（≤500 ms）、expire 5001.3 ms、expire 后 `SUGG=(null) BUTTON=0`；不注入 6 s 窗口 0 行 suggestion |
| F4 真实 tap 接受 | PASS | N=1/2/3 方向截图定位按钮 → 逻辑 tap → `accepted`+`Rotating DSI-1 to 1/2/3`+Transform 90/180/270+BUTTON=0；空白点/错误方向阴性 PASS |
| F7 进程/日志纪律 | PASS | phosh pids=1、CRITICAL/assertion/failed-claim/stale-claim=0、coredump=0 |
| F8 恢复读回 | PASS | stock sha 8f6dc44b…、pids=1、greetd active、divert=0、hold 复原、orientation-lock=true、Transform 270、残留空、iio-sensor-proxy active |

## 本轮修掉的两处测试自身问题

1. **`set -o pipefail` 下 `journal_phosh … | grep -qE` 假阴性**：`grep -q` 命中即关管道，上游 `journal_phosh`/`tr` 收 SIGPIPE ⇒ 条件恒假；表现为 `unlock_via_wtype=0` 与 `set_mode_log=MISSING`。改成 `grep -E … >/dev/null`（读尽输入）后两者恢复 PASS。
2. **F4 N=3（right-up）基线碰撞**：旧流程每轮前把 `wlr-randr --transform 270`，而 right-up 目标正是 270；`apply_transform()` 在 `current == transform` 时提前返回，不打印 `Rotating DSI-1 to 3`。改为每轮基线 `--transform normal`（三个目标 90/180/270 均与基线不同），阴性判据同步改为 `Transform: normal`，F4 结束后恢复 `Transform: 270` 交还 F8。

## P0-6 判红对照（缺陷件 `d59c020d…`）

- 被测件：`device/out/phosh-2018-rework-20261226/phosh-2018-rework-b92b97a5`（sha256 `d59c020d0d730da656eb56aaff86f17425aa792afa977411973c0dbe63c0845f`）
- 命令：`… --case F0,F1,F2,F3,F8 --bin <b92b97a5> --bin-sha d59c020d…`
- 结果：**`RESULT=FAIL` rc=1**，符合草案 P0-6 判红要求；失败点落在 F2 三个方向均 `SUGG orient=(null)` / `BUTTON=0` / journal 无 suggestion，F1 基线仍 PASS（证明不是夹具链路断），F8 恢复 stock 9/9 PASS。
- 证据：`phosh/reports/artifacts/phosh-2018-fixture-20261226T141112Z/`。

## 边界（未做项的归类）

- **缺前置备料（脚本用例未实现）**：F5a/F5b/F5c/F5d/F5e/F6——设备与注入工具可用（`uinput-power`、`jitter-capture`、`key 125`、P1 全屏 app 源码均在），但 `phosh-2018-fixture.sh` 尚未写这些 case（传入仍 rc=2）；其中 F5b 的 GTK4 maximize 变体 app 还需新增，F5d「锁屏亮屏」档的 PASS/FAIL 口径待维护者 A/B/C 策略裁决（属人工裁决，不阻塞屏灭硬口径）。
- **非条件/备料缺失**：缺陷件 `d59c020d…` 判红对照已补跑完成（见上，原“本机无该二进制”判断有误，二进制即 `phosh-2018-rework-b92b97a5`）。
- 设备写仅限 `phosh-install.sh` 部署被测件并已恢复 stock；未写分区/GPT/boot 槽/固件。
- 中间两次 FAIL 实现迭代证据留在 `phosh/reports/artifacts/phosh-2018-fixture-20261226T134606Z/`、`…T135328Z/`；host 干跑计划在 `phosh-2018-fixture-host-20261226T134549Z/`。
