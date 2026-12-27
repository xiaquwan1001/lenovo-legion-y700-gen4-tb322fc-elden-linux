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

## 通网后复核 postscript（verify-20261227c，2026-12-27T08:57–09:05 UTC，只读直连无代理）

- 结论（数字）：1/1 目标（PR #99）通网后回读成功，现态与 07:33 UTC 报告及本地草稿一致，无新评论/评审/CI 变化。
- 网络：`env -u https_proxy ... curl --noproxy '*' https://api.github.com/rate_limit` = 200；Python urllib `ProxyHandler({})` 直连；token 从 `~/.config/pi-auto/tokens.env` 读取未打印；未改远端。
- API 回读（`GET /repos/linux-msm/audioreach-topology/...`，证据 `kernel/upstream/reports/artifacts/outbound-verify3-20261227/github-api-readback.txt` 与 `raw/`）：
  - PR #99：`open / draft=false / mergeable=true / mergeable_state=blocked / rebaseable=true`，head `8237a665c7ae`（`sm8750-lenovo-y700-gen4`），base `592149f1`（`main`），1 commit、2 files（`CMakeLists.txt` +1/-0；`sm8550/SM8750-Lenovo-Y700-Gen4.m4` 新增 +73/-0）、+74/-0；updated `2026-12-27T07:13:00Z`。
  - 标题/正文：标题 `topology: qcom: add Lenovo Legion Y700 Gen4 topology`；正文 2385 B，sha256 `1ad5e597…`，与 `kernel/audio/drafts/audioreach-topology-99-rework-20261226/PR-BODY.md` 逐字节一致（`match_exact=True`，含 `Assisted-by`）。
  - 评论/评审：issue comments=1，即我方 note `8114595419`（`xiaquwan1001`，07:13:00Z）确认在位；reviews=0、review comments=0、GraphQL review threads=0，`reviewDecision=REVIEW_REQUIRED`（`mergeable_state=blocked` 对应需评审，非冲突）。
  - CI：check-runs 仅 `DCO` `completed/success`（id `161013538731`）；Actions run `52073531338` `Builds` = `completed/action_required`（fork 审批门未变化）；combined status `pending`（无 statuses）。
  - fork `xiaquwan1001/audioreach-topology`：分支仅 `main=592149f1` 与 `sm8750-lenovo-y700-gen4=8237a665`，无未关联临时分支；PR head = fork head。
- 状态词：PR 现态与 fork head 本轮回读确认一致；设备持久化仍 **未部署**，本轮 **未上机**；`Builds` 仍待维护者批准，CI 绿 **未证实**；未改远端、未绕过审批门。
