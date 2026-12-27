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

## 通网后复核 postscript（verify-20261227c，2026-12-27T08:57–09:05 UTC，只读直连无代理）

- 结论（数字）：3/3 目标（PR #31、PR #35、issue #33）通网后全部回读成功；现态与 07:33 UTC 报告一致，无新评论/新 review/新线程/CI 变化；PR #31 旧线程仍 resolved。
- 网络：`env -u https_proxy ... curl --noproxy '*' https://api.github.com/rate_limit` = 200；Python urllib `ProxyHandler({})` 直连；token 从 `~/.config/pi-auto/tokens.env` 读取未打印；未改远端。
- API 回读（`GET /repos/linux-msm/hexagonrpc/...`，证据 `kernel/upstream/reports/artifacts/outbound-verify3-20261227/github-api-readback.txt` 与 `raw/`）：
  - PR #31：`open / draft=false / mergeable=true / mergeable_state=unstable / rebaseable=true`，head `fa08e49ba3df`（`writable-overlay`），base `3702396f`，7 commits、18 files、+4453/-177，updated `2026-12-27T07:14:21Z`；标题/正文（2900 B，sha256 `5ed66ebd…`）与 `kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-rework-20261226/PR-BODY.md` 逐字节一致。
  - PR #31 活动：issue comments=8，最新仍为我方 `8114618091`（`xiaquwan1001`，07:14:21Z）在位，无新评论；reviews=2 / review comments=2（11-28/29 旧记录）；GraphQL review threads=1（`PRRT_kwDOMoib2869GJZm`，`isResolved=true`、`isOutdated=true`，路径 `hexagonrpcd/hexagonfs.c`），无新线程/新 review。
  - PR #31 CI：check-runs 仅 `DCO=success`（id `161014007244`）；Actions run `52073675333` `Build+test`=`action_required`（未变化）。
  - PR #35：`open / draft=false / mergeable=true / mergeable_state=unstable / rebaseable=true`，head `54ff271303ee`（`listener-bounds`），base `3702396f`，2 commits、3 files（`hexagonrpcd/listener.c` +42/-4；`tests/meson.build` +11/-0；`tests/test_listener.c` 新增 +324/-0）、+377/-4，created=updated `2026-12-27T07:15:18Z`；标题 `hexagonrpcd: listener: reject zero input buffers and a missing primitive output buffer`；正文 2597 B，sha256 `ae5001c0…`，与 `/tmp/i33/PR-BODY.md` 逐字节一致（含 `Fixes #33`、`Assisted-by`）；comments=0、reviews=0、threads=0；check-runs 仅 `DCO=success`（id `161014415780`）；run `52073801425` `Build+test`=`action_required`。
  - issue #33：仍 `open`、`comments=0`、updated `2026-12-24T10:03:17Z`；timeline 仅两条 cross-referenced（PR #31 07:14:13Z、PR #35 07:15:19Z），由 PR #35 `Fixes #33` 关联。
  - fork `xiaquwan1001/hexagonrpc`：`writable-overlay=fa08e49b`、`listener-bounds=54ff2713` 与 PR head 一致；其余分支为 `main=da7a3742` 与既有上游贡献者 `rdacayan/*` 4 条（`big-api-change`/`buf-word-mix`/`cdsp-hexagon-nn-bringup`/`readme-paths-device`），无新增未关联临时分支。
- 状态词：PR #31/#35 现态、评论/线程、fork head 本轮回读确认一致；`Build+test` 仍 `action_required`，CI 结果 **未证实**；设备验证本轮 **未上机**；未改远端、未绕过审批门。
