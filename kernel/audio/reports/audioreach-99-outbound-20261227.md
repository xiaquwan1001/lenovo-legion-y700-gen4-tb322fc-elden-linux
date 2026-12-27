# audioreach-topology PR #99 外发回读（2026-12-27）

- 授权：2026-12-27 用户全量外发放行；仅 API/HTTPS fork 推送，未调用已移除 upstream-gate/cpg。
- 读回时间：2026-12-27 07:33 UTC。

## 数字结论

| 项 | 现态（API 回读） |
|---|---|
| PR #99 | `open / draft=false`，标题 `topology: qcom: add Lenovo Legion Y700 Gen4 topology`，head `8237a665`（1 commit，2 files，+74/-0），`mergeable=true / mergeable_state=blocked / rebaseable=true` |
| 行动 | force-push `9f4c0a45 -> 8237a665`（基于最新 main `592149f`）；PATCH 标题+正文（正文与 `PR-BODY.md` 逐字节一致，2385 B）；POST 评论 note `8114595419`（PING） |
| CI | `DCO` success；`Builds` workflow run `52073531338` = `action_required`（fork PR 需维护者批准，测试未运行） |
| 设备验证 | 沿用 2026-12-26 报告：新 tplg 在设备 rootfs 上 `snd-sc8280xp` unbind/bind 实测通过，stock 已还原；**未写入 boot 槽，重启持久化未部署** |

## 复核 postscript（verify-20261227b，2026-12-27 07:40–08:10 UTC，只读）

- 结论（数字）：1/1 目标（PR #99）本轮**未证实**——GitHub API 网络不可达，未取得任何新的 API 回读；Builds=action_required 是否变化、新评论、fork head 均未证实。
- 网络证据：直连 `api.github.com:443` TCP 超时（`curl: (28) Connection timed out`）；本地代理 `127.0.0.1:7890` 同样超时（含 gstatic generate_204 探针 rc=28）；对照直连 `gitlab.com` 正常（301）。完整探针落盘：`kernel/upstream/reports/artifacts/outbound-verify2-20261227/github-unreachable.txt`。
- 上次已知态（2026-12-27 07:33 UTC 上轮报告，仅供对照，不代表本轮现态）：`open / draft=false`、head `8237a665`、`DCO success`、`Builds=action_required`（run `52073531338`）、评论 `8114595419`。
- 状态词：GitHub PR #99 CI/评论 **未证实**；fork head **未证实**；设备持久化仍 **未部署**，本轮 **未上机**；未改远端、未绕过 fork 审批门。
