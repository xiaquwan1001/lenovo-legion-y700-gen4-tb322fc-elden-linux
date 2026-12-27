# SENT — iio-sensor-proxy 上游评论（2026-12-24）

用户批准外发后执行；未改代码、未 commit/push、未改设备。GitLab API 凭据取自本机 keyring/tokens 配置，未写入任何记录。

| 落点 | Note ID | 时间 | URL | 草稿 sha256 | 回读 |
|---|---|---|---|---|---|
| issue #378（one-shot / sampling interval） | `3876319` | 2026-12-24T02:35Z 左右 | https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/378#note_3876319 | `70a7ee084c513c44092d9de566eda344477308d7e3754c517352aeb4285f2d99` | GET `/issues/378/notes/3876319`：stripped 与草稿一致（GitLab 去掉尾部换行，正文 1332 vs 草稿 1333 B） |
| MR !383（global rate limiting） | `3876321` | 2026-12-24T02:35Z 左右 | https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/383#note_3876321 | `1eda758d18f317713417b0ec03f586a2adbe7a5333240d24023ca5bd6d9024f6` | GET `/merge_requests/383/notes/3876321`：stripped 与草稿一致（正文 854 vs 草稿 855 B） |

- 门禁 receipt：`receipt-378.json`、`receipt-383.json`（rc=0；20 PASS / 1 WARN(U10) / 0 FAIL / 0 SKIP；TTL 2026-12-24T06:21:17Z；发帖前 `upstream-gate verify` PASS）。
- 已用 `upstream-gate record` 写入 `device/versions/upstream-gate/records.tsv（重排后已不在仓内）`（两行，url 见上）。
- 未发自动 Release / 锁屏自动释放建议；未新开 issue/MR。

## 追加：issue #378 固件实测补充（2026-12-24T08:10Z，用户批准）

| 落点 | Note ID | 时间 | URL | 草稿 sha256 | 回读 |
|---|---|---|---|---|---|
| issue #378 固件 rate/on-change 实测补充 | `3876521` | 2026-12-24T08:10:03Z | https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/issues/378#note_3876521 | `a3f69db4d26ea51daec804396abca`（见 records.tsv 全值） | GET `/issues/378/notes/3876521`：stripped 与草稿一致（915 B） |

- 门禁 receipt：`receipt-378-firmware-followup.json`（rc=0，20 PASS/1 WARN(U10 SoB)/0 FAIL/0 SKIP）；`records.tsv` 已用 `upstream-gate record` 落账。
- 草稿：`issue-378-firmware-followup.md`（8 行/896 字符；仅实证读数，未断言固件内部原因）。

## 未发（gate 拦截）：claim 25s 超时新 issue 草稿

- 草稿：`issue-claim-25s-timeout.md`；2026-12-24 gate `rc=1`（U12 FAIL：`comments_24h=3 ≥ 硬线 3`，当日已发 3 条评论，无合并史档）。
- 处理：过 24h 窗口后重跑 `upstream-gate` 再发（不是内容问题；U4/U7/U8/U9/U26 均 PASS）。

## 2026-12-27 追加外发（用户授权；第 3 项 #442）

| 落点 | 时间 | URL | 草稿 sha256 | 回读 |
|---|---|---|---|---|
| issue #442（Claim/Release 同 tick 25 s 超时） | 2026-12-27T07:11:55Z | https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/work_items/442 | `0adf14ff946fc1e1d3bd33bf77b21c0a890c156b0d1c582c5b9fd2de7057e0bb` | GET `/issues/442`：状态 open，正文带 25 s 证据/独立复现/`Assisted-by` 披露，与草稿 stripped 一致 |

- 标题：`Claim() reply is never sent when the last client releases before the first measurement`。
- 发前查重：GitLab project 5287 issues/MRs 关键词检索（Claim timeout / 25 s / first measurement / ReleaseAccelerometer / stale claim / startup invocations / maybe_notify / drain）无同题。
- 未做：`!415` 未解决线程（2 个 discussion：`349fae5a`、`f4a71736`）无本地回复草稿 ⇒ 不代答/不擅自 resolve；#437/#441 无新草稿且 25 s 属独立缺陷（报告 `iio-claim-release-25s-20261224.md` 明确不并入 #437/#441）；#378/!383 无新增证据草稿。
