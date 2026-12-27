# SENT — libssc upstream issue #141（2026-12-24）
> 注（2026-12-27）：本轮 fork `xuqianhui:fix-message-130` 分支已 push（`f80b7e8`/`3b90734`），尚未创建 PR/发回复；状态见 `POLISH.md` §1.1。

已按用户指示先开 issue，未创建分支、未提 PR。

| 落点 | Issue | 时间 | URL | 草稿 sha256 | 回读 |
|---|---|---|---|---|---|
| libssc issue #141：open_sync hangs on unhandled SSC error event (message 130) | `141` | 2026-12-24T11:44Z 左右 | https://codeberg.org/DylanVanAssche/libssc/issues/141 | `acbf561192c03b3bd585416185bf6f25fc419c33b20adcb72b9d5c8ed3797c1e` | GET `/issues/141`：stripped 与草稿一致（1551 B） |

- 门禁 receipt：`receipt-issue-message-130.json`（rc=0，17 PASS / 2 WARN(U4/U10) / 0 FAIL / 0 SKIP；TTL 2026-12-24T15:44Z；发前 `upstream-gate verify` PASS）。仓库无 Codeberg 通道选项，本次以 `--channel gitlab --kind issue` 套用 issue 硬线（1551 字符/15 行，低于 1600/40 软线）。
- 查重证据：`dedup.json`（Codeberg API 全历史 58 issues + 55 pulls + 2 branches，关键词 5 组；命中 4 条：#125/#105/#129/#98，均非同题，attach-decision=`new:`）。
- 已用 `upstream-gate record` 写入 `device/versions/upstream-gate/records.tsv（重排后已不在仓内）`。
- 未改 libssc 代码、未 push 分支、未提 PR。
