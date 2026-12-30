# libssc 后续投稿：去重与门禁规划

**状态：只读规划，未执行任何外发、推送或评论。** 既有 `drafts/libssc-upstream-20261224/dedup.json` 生成于 2026-12-24，仅覆盖 issue #141 的 5 组关键词，不能直接用于 B/C/D；每次真正投稿前必须重查并更新证据。

## 1. 已核对的历史命中（不得误判为新问题）

| 编号 | 标题/状态 | 与本目录的关系 |
|---|---|---|
| #141 | `open_sync hangs on unhandled SSC error event (message 130)`，closed | message 130 处理，已由 PR #143 合入；A 的追问在 #143 `30848483`；B/C/D 都不并入 #141，也不再回复 #141（除非本人决定） |
| #143 | `sensor: fail pending task on SSC firmware error event (message 130)`，[12-28 已合入](../../../upstream/reports/kernel-upstream-receipt-audit-20261229.md)（原 HEAD `3b90734`，原 base `61d3f467`） | A 的唯一落点；B 的邀请在其 `30889577` 评论；**C/D 不在 #143 追加** |
| #129 | `sensor: propagate GError when open/close fails`，已关 | 只涉及错误传播；C 的重复断开在其之外 |
| #33 | 处理早期测量线程竞态（见 C 报告） | 与重复 close 清 ID 不同 |
| #98 | `Hangs on OnePlus 6T's proximity sensor`，open | proximity 无样本；D 不声称修复它，也不与之合并 |
| #130 | 被 D 报告引用为相关项（issue） | D 需说明相关但不等同；不要声称旧问题复发 |
| #133 | 给服务发现加超时的 PR（commit `54dd13e`） | 未改共用等待函数；D 相关但非同一改动 |
| #125 / #105 | `Crashes iio-sensor-proxy on config update` / `New symbol leaks` | 无关 |

## 2. 每项搜索词（全历史 issue + PR + branch，state=all）

在 Codeberg API 重查，保存命中列表与 `attach-decision`（`new:` 或 `attach:<url>`）到新的 dedup 证据文件；同时检查分支名避免重复开 PR。

- **B（disable 0x11 应答）**：`disable`、`disable report`、`response status`、`0x11`、`SSC response`、`ssc-client error`、`close_sync disable`、`nonzero status`。重点确认除 #143 `30889577` 邀请外，是否有独立 issue/PR 已在检查 0x11；若无，归属 `new:`。
- **C（重复 close / report_id）**：`has no handler with id`、`g_clear_signal_handler`、`report_id`、`second close`、`double close`、`close retry`、`stale handler`、`fatal-criticals`。确认是否有人提过幂等 close；当前检索标题/主线历史未见专门项，需重查。
- **D（同步等待忙等）**：`busy`、`busy-spin`、`busy loop`、`g_main_context_iteration`、`ssc_common_wait_sync_context`、`sync wait`、`100% CPU`、`ppoll`、`spin`。确认 #130/#133 是否已覆盖共用等待函数；若无，归属 `new:` 并在正文关联二者。

## 3. 本仓内去重

- A 只保留 `drafts/libssc-upstream-20261224/pr-143-close-followup-20261228.md` 一份；不复制到本目录、不生成第二份回复、不复用旧的 `pr-143-review-replies-final.md`。
- B 与 C 的历史备忘（`drafts/libssc-disable-main-20261228.md`、`drafts/libssc-close-retry-20261228.md`）保留不动；真正发布时各只采用本目录对应文件一份正文，防止两版不一致。
- 旧的 PR HEAD 实验稿 `drafts/libssc-upstream-20261224/libssc-disable-response-20261228/` 只作历史；不得与 main 基线的 B 补丁叠加或重复投稿。
- 三项分别投递，不建组合 PR，不共用一个 issue 评论；D 与 #143 firmware message 130、proximity #98 明确切开。

## 4. 发前门禁（本人执行；本轮不执行）

1. 更新 dedup 证据（上述词表、全量分页扫描）、channel.json、flood.json（检查 24h/7d 频率上限）。
2. 以当前 main 重做 git am / 测试，确认基线未漂移；PR 不加 `Fixes` 误关无关 issue。
3. 按 `kernel/upstream/scripts/msg-style-check.py` 与 `upstream-gate check` 生成 receipt；注意既有 receipt 是 2026-12-27 且 TTL 早已过期，必须重跑；须确认门禁确实覆盖 Codeberg；若不支持则停止，不能用其他平台的回执替代。
4. 用户二次核对（`send-gate.sh`）后才可外发；外发后回读正文/评论并记录 URL、时间、草稿 sha256。
5. 维护者边界：issue #141 `30773708` 要求由本人编写与测试；`30848483` 所在线程只答一次、不自动 resolve；2026-12-27 评论指出 LLM 描述过长，正文保持短、测试数字 1–2 句。AI 辅助按仓规如实披露；`Signed-off-by`/`Tested-by` 由本人决定，不代签。
