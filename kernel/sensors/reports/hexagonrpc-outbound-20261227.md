# hexagonrpc PR #31 / PR #35 / issue #33 外发回读（2026-12-27）

- 授权：2026-12-27 用户全量外发放行；仅 API/HTTPS fork 推送，未调用已移除 upstream-gate/cpg。
- 读回时间：2026-12-27 07:33 UTC。

## 数字结论

| 项 | 现态（API 回读） |
|---|---|
| PR #31 | `open / draft=false`，head `fa08e49b`（7 commits，18 files，+4453/-177），`mergeable=true / mergeable_state=unstable / rebaseable=true` |
| PR #31 动作 | force-push `7eeb885e -> fa08e49b`（clean split，最后一枚拆三主题、树不变；设备测试树与 `0caaeaa3` 相同）；PATCH 正文（与 `PR-BODY.md` 一致，2900 B）；POST 评论 note `8114618091`；resolve review thread `PRRT_kwDOMoib2869GJZm`（旧 `hexagonfs.c` 新文件类型线程） |
| PR #31 CI | `DCO` success；`Build+test` run `52073675333` = `action_required`（fork 需维护者批准） |
| PR #35 | 新建于 `xiaquwan1001:listener-bounds`，`open / draft=false`，head `54ff2713`（2 commits，3 files，+377/-4），标题 `hexagonrpcd: listener: reject zero input buffers and a missing primitive output buffer`，正文与 `/tmp/i33/PR-BODY.md` 逐字节一致（2597 B），含 `Fixes #33`；`mergeable_state=unstable` |
| PR #35 CI | `DCO` success；`Build+test` run `52073801425` = `action_required` |
| issue #33 | 仍 `open`、`comments=0`；由 PR #35 的 `Fixes #33` 关联 |

## 未证实 / 未上机

- 两个 PR 的 `Build+test` 因 fork 审批门 `action_required`，维护者批准前 CI 结果未证实。
- 设备验证沿用 2026-12-26 报告（TB322FC attach/restore、23/23 listener harness；issue #33 两处 OOB 仅离线 ASan + 曾观测设备 stub 行为），本轮未重新上机。

## 复核 postscript（verify-20261227b，2026-12-27 07:40–08:10 UTC，只读）

- 结论（数字）：3/3 目标（PR #31、PR #35、issue #33）本轮**未证实**——GitHub API 网络不可达，未取得任何新的 API 回读；`Build+test` 的 `action_required` 是否变化、新评论/评审线程、fork 分支 head 均未证实。
- 网络证据：直连 `api.github.com:443` TCP 超时（`curl: (28) Connection timed out`）；本地代理 `127.0.0.1:7890` 同样超时（含 gstatic generate_204 探针 rc=28）；对照直连 `gitlab.com` 正常（301）。完整探针落盘：`kernel/upstream/reports/artifacts/outbound-verify2-20261227/github-unreachable.txt`。
- 上次已知态（2026-12-27 07:33 UTC 上轮报告，仅供对照，不代表本轮现态）：PR #31 head `fa08e49b` / run `52073675333` action_required / thread `PRRT_kwDOMoib2869GJZm` 已 resolve；PR #35 head `54ff2713` / run `52073801425` action_required；issue #33 open、comments=0。
- 状态词：PR #31/#35 CI 与评论 **未证实**；issue #33 现态 **未证实**；fork `xiaquwan1001/hexagonrpc` head **未证实**；设备验证本轮 **未上机**；未改远端、未绕过 fork 审批门。
