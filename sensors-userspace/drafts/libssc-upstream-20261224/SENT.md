# SENT — libssc upstream issue #141（2026-12-24 开 issue；2026-12-27 PR/回复已发）
> 注（2026-12-27）：fork `xuqianhui:fix-message-130`（`f80b7e8`/`3b90734`）已 push；PR [#143](https://codeberg.org/DylanVanAssche/libssc/pulls/143) 已创建（open）；issue #141 回复已发（comment `30815876` + `30815915`）。

已按用户指示先开 issue，未创建分支、未提 PR。

| 落点 | Issue | 时间 | URL | 草稿 sha256 | 回读 |
|---|---|---|---|---|---|
| libssc issue #141：open_sync hangs on unhandled SSC error event (message 130) | `141` | 2026-12-24T11:44Z 左右 | https://codeberg.org/DylanVanAssche/libssc/issues/141 | `acbf561192c03b3bd585416185bf6f25fc419c33b20adcb72b9d5c8ed3797c1e` | GET `/issues/141`：stripped 与草稿一致（1551 B） |

- 门禁 receipt：`receipt-issue-message-130.json`（rc=0，17 PASS / 2 WARN(U4/U10) / 0 FAIL / 0 SKIP；TTL 2026-12-24T15:44Z；发前 `upstream-gate verify` PASS）。仓库无 Codeberg 通道选项，本次以 `--channel gitlab --kind issue` 套用 issue 硬线（1551 字符/15 行，低于 1600/40 软线）。
- 查重证据：`dedup.json`（Codeberg API 全历史 58 issues + 55 pulls + 2 branches，关键词 5 组；命中 4 条：#125/#105/#129/#98，均非同题，attach-decision=`new:`）。
- 已用 `upstream-gate record` 写入 `device/versions/upstream-gate/records.tsv（重排后已不在仓内）`。
- 未改 libssc 代码、未 push 分支、未提 PR。

## 2026-12-27 外发记录（用户执行）

| 件 | 落点 | 时间（+01:00） | 回读 |
|---|---|---|---|
| PR `fix-message-130` #143 | https://codeberg.org/DylanVanAssche/libssc/pulls/143 | 2026-12-27T05:12:53 | API `state=open,title=fix-message-130` |
| issue #141 回复 | https://codeberg.org/DylanVanAssche/libssc/issues/141#issuecomment-30815876 | 2026-12-27T05:14:59 | API comment by xuqianhui |
| issue #141 追加回应 | https://codeberg.org/DylanVanAssche/libssc/issues/141#issuecomment-30815915 | 2026-12-27T05:17:04 | API comment by xuqianhui |

## 2026-12-27 追加外发（PR 标题/正文修正，用户授权）

- PR #143 `PATCH`：标题从分支名 `fix-message-130` 改为 `sensor: fail pending task on SSC firmware error event (message 130)`；正文补齐为 `pr-141-description.md` 去标题行后的全文（含 `Assisted-by` 披露行）。
- API 回读：`state=open, mergeable=true, head=3b90734d, base=61d3f467`；正文与草稿逐字节一致；2 个 commit（`f80b7e88`、`3b90734d`）均含 `Signed-off-by`。未 force-push（提交树本就基于当前 main 且合并态）。
- 维护者约束备注：Dylan 在 #141 要求 PR/issue 由人类撰写并测试，Codeberg 不接受 LLM projects；本轮按用户授权保留仓草稿 `Assisted-by` 披露行（最终措辞由用户裁定）。
