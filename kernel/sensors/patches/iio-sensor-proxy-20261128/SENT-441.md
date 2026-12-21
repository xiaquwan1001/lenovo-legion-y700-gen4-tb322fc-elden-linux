# SENT / 未发 — iio-sensor-proxy #441 回帖（2026-12-21）

- 目标：`https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/issues/441`（GitLab project 5287, issue iid 441）
- 状态：**草稿已过门禁，未发出**：`glab api projects/5287/issues/441/notes -X POST` 返回 **401 Unauthorized**（gitlab.freedesktop.org 当前 token 只读/无写权限）⇒ 凭据/权限人工门，待用户处理后再发。
- 草稿：`reply-441-20261221.md`（9 行 / 1178 字符）
- 门禁：`upstream-gate check --channel gitlab --kind issue --repo hadess/iio-sensor-proxy --issue 441 ...` ⇒ **rc=0 / FAIL=0 WARN=4 SKIP=0**；receipt `artifacts/20261221T1355Z-gitlab-issue-reply.json`
- 证据：`artifacts/probe-441.json`、`artifacts/dedup-441.json`（命中 #441/#437，attach:#441）、`artifacts/flood-441.json`
- 附注：研究建议只挂 #441（不污染 hexagonrpc PR #31）；hexagonrpc PR #31 的 7eeb885 真机验证回帖已单独发出（见该 PR SENT.md）。
