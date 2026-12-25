# iio-sensor-proxy 上游优化建议草稿（2026-12-24，已按用户批准外发，见 SENT.md）

调查依据：`sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md`；libssc 调研见
`sensors-userspace/reports/libssc-sample-rate-research-20261224.md`（researcher peer 产出）。

## 范围（用户 2026-12-24 裁定）

- **不提**「daemon 自动 Release / 锁屏自动释放」：亮屏后客户端不知道需要重新 Claim，语义不安全（明确排除上游 #3 方向）。
- 只提现有 API 无法表达的采样/功耗优化：one-shot + 可配 sampling interval（挂 issue #378）；
  全局 rate-limit/合并点（挂 MR !383）；SSC 固件 attributes 可配性由 libssc 调研结论决定是否补到 #351/评论。
- 形态：**既有 issue/MR 上增量评论**，不新开 issue/MR（查重：全量 issues 378 条 + MR 100 条 + 8 branches，命中已有线）。

## 文件

| 文件 | 落点 | 说明 |
|---|---|---|
| `issue-378-comment.md` | issue #378 https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/378 | 采样间隔/one-shot/freshness，含 3.9 源码行号与 700 ms/10 Hz 数据 |
| `mr-383-comment.md` | MR !383 https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/383 | 全局限频/合并点；回应作者「global rate limiting」提议 |
| `GATE.md` | — | 待补：upstream-gate check 证据/结果、reviewer 复核记录 |

## 投前门禁证据（本地临时目录，提交前复核）

- blocklist：`upstream-gate blocklist` 无 `hadess/iio-sensor-proxy` 命中。
- prefs：`upstream-gate prefs --repo hadess/iio-sensor-proxy` 无该仓登记偏好。
- probe：`/tmp/ug-iio-probe.json`（GitLab 公共项目，archived=false，issues/pulls enabled；需 `GITLAB_HOST=gitlab.freedesktop.org`）。
- dedup：`/tmp/ug-iio-dedup.json`（state=all、全历史、issues+MR+branches；29 hits，选择 attach:#378 / attach:!383）。
- flood：`/tmp/ug-iio-flood.json`（手工：我方在该 repo 无历史 PR/评论；gitlab flood 未接）。
- 2026-12-24 已按用户批准外发（issue #378 note `3876319`、MR !383 note `3876321`）；投递记录与回读见 `SENT.md`；`records.tsv` 已用 `upstream-gate record` 落账。
