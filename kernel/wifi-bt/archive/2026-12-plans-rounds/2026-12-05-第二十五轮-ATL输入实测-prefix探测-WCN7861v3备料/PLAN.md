# PLAN: 2026-12-05 第二十五轮 ATL 输入实测 / prefix 探测 / WCN7861 v3 备料

> 生成器：`scripts/round-new.sh`（骨架）；判据已逐条填写，`bash gate.sh --all` rc=0。

需求原文（交接 brief）：
1. T108：修 ATL 输入事件 ABI，让 tunnel 在点击后进 PlayScene 并出声（probe = audible）。
2. 把 `ATL_PREFIX` 探测写进 `atl-audio-probe.sh` 或 `atl-sandbox.sh` 默认。
3. WCN7861 v3 备料（未发，等用户批准）。
4. 12-09 四项上游 ping 已由预约 `sch-20261205-236ac9` 覆盖，不重复。

## 0. 开工实测（父代理）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD=`1fa7b0a66c` = origin/main = github/main，工作区 clean（开工时） | `git log --oneline -1` / `git rev-parse` |
| 设备 | 本机平板在线（Linux，内核 7.3.6-debug-vk189-suspend-ga6726a2def8f）；adb 侧只有 P40pro（禁写） | `scripts/device-ctl who` |
| 资源 | build-slot 已取 `y700-elden:atl-r25 --jobs 6`（已 drop）；mem 未占 | `build-slot avail` |
| 输入面现态 | T108 的「ABI 失配」前提与反汇编不符（见 `reports/atl-input-r25-20261205.md` §1） | `objdump`/`nm -D` + 真跑 trace |

## 1. lane 表

| lane | 角色 | 文件边界 | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| a | worker（父代理兼） | `reports/atl-input-r25-20261205.md`、`TASKS/next/T108.md`、`scripts/atl-audio-probe.sh`、`scripts/atl-sandbox.sh`、`scripts/atl-opensles-shim.sh`、`patches-userland/atl-r25-20261205/`、`out/atl-input-r25-20261205/`、`~/.local/atl-wrap-r25`（一次性前缀） | `bash .pi/plans/2026-12-05-第二十五轮-…/gate.sh --lane a` | — | GUI `vscreen lob-remake`；build-slot `y700-elden:atl-r25` |
| b | worker（父代理兼） | `patches/upstream/wcn7861-bt-v3-20261205/` | `bash .pi/plans/2026-12-05-第二十五轮-…/gate.sh --lane b` | — | 无 |

## 2. 判据摘要（详见 `gates/_common.sh`）

- **a**：报告/补丁/T108 卡在且结论正确；`out/atl-input-r25-20261205/probe-audible-verdict.tsv` verdict=audible 且 RMS≥200；
  阴性对照 `probe-neg` verdict=silent；probe `--tap` 存在；sandbox 默认前缀 = `atl-wrap-20261205`；shim self-test PASS=14；
  报告数字与 verdict 同源。
- **b**：三件齐；两枚补丁正文与 v2 逐字节同；1/2 subject 带 `Bluetooth:`；`msg-style GREEN`；`SEND.sh --dry-run` 3 封通过；无真发痕迹。
- **阴性对照**：删 `probe11/verdict.tsv` 后 `gate.sh --lane a` = rc=1（2 FAIL，已实测，随后恢复）。

## 3. 不改动声明

- 不改 ATL 功能代码；不动基线前缀 `~/.local/atl-wrap-20261205`（md5 未变）与 `~/.local/atl-20261204`。
- 不碰设备（本轮零设备动作）、零外发（WCN7861 v3 只备料）。
- 不改 probe 阈值（`AUDIBLE_RMS=200`、`NONSILENT_RATIO=0.02` 原样）。

## 4. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-05 | a | **T108 前提推翻，不改 ABI** | 反汇编 + 真跑 trace（报告 §1/§2） |
| 2026-12-05 | a | probe 用 `--tap`（xdotool/XTEST）注入真实点击；parec 优先采集 | 报告 §3/§4；PITFALLS #841/#845/#846 |
| 2026-12-05 | b | WCN7861 v3 = 只改 1/2 subject 前缀 + cover 说明 | `reports/wcn7861-bt-ci-20261205.md` §4 |
