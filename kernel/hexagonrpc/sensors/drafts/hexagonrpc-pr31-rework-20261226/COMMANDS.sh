#!/usr/bin/env bash
# hexagonrpc PR #31 rework 2026-12-26 — 待用户放行外发命令（不打印 token）。
# 所有 push / PR body / 评论 / resolve / workflow 动作在用户放行前不得运行。
# 放行后：UPSTREAM_GO=1 bash COMMANDS.sh ；或按章节手工逐条执行。
# 证据：
#   kernel/sensors/reports/hexagonrpc-pr31-rework-device-20261226.md（新 head 0caaeaa TB322FC 上机 PASS；
#     issue #33 两条既有 OOB 仍复现；DSP 端到端畸形注入未证实）
#   kernel/sensors/reports/hexagonrpc-pr31-rework-20261226.md（clean 系列与主机侧验证）
#   kernel/sensors/reports/artifacts/hexagonrpc-pr31-rework-device-20261226/（设备日志与脚本）
# gate preflight 最终 receipt（TTL 2026-12-26T08:26Z，外发前若过期须重跑步骤 0）：
#   receipts/20261226T042604Z-github-pr.json    (pr, PASS=18 WARN=4 FAIL=0 SKIP=0)
#   receipts/20261226T042625Z-github-reply.json (reply, PASS=15 WARN=5 FAIL=0 SKIP=1)
#   中间失败轮次 20261226T0424*/04254*/042607*/042612* 已作废（长度 / 裸 sha 命中），以最终 receipt 为准。
set -euo pipefail
if [ "${UPSTREAM_GO:-}" != "1" ]; then
	echo "Refusing external actions: set UPSTREAM_GO=1 only after user approval." >&2
	exit 1
fi

REPO=/home/xuqianhui/y700-elden
D="$REPO/kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-rework-20261226"
WT=/tmp/hexagonrpc-pr31-rework-20261226
R="$D/receipts"
OLD_REMOTE_HEAD=7eeb885ebd5c30413efa5a6d9d158eb420e1df41
NEW_HEAD=0caaeaa31937a8d00b4007464b22090920ed8e74

# 0) 本地状态与门禁 preflight（只读；receipt TTL 过期时先重跑 gate check）
git -C "$WT" status --short
git -C "$WT" log --oneline 3702396..HEAD
test "$(git -C "$WT" rev-parse HEAD)" = "$NEW_HEAD"

upstream-gate check --channel github --kind pr --repo linux-msm/hexagonrpc --issue 31 \
	--draft "$D/PR-BODY.md" \
	--placement "hexagonrpcd/hexagonfs + hexagonrpcd/apps_std: writable overlay belongs in the existing mapped file type, and the observed method table belongs in apps_std" \
	--motivation "the sensors PD registry writes succeed and the DSP no longer asserts/resets on attach" \
	--reuse "hexagonrpcd/hexagonfs.h: struct hexagonfs_file_ops and hexagonfs_mapped_ops, existing tree walker; no new file type" \
	--dedup-evidence "$R/dedup-linux-msm-hexagonrpc-20261226-with-files.json" \
	--attach-decision "attach: this is PR #31 itself being updated; #21 shares apps_std.c/listener.c but is a stub-only change, not the overlay" \
	--channel-evidence "$R/probe-linux-msm-hexagonrpc-20261226.json" \
	--flood-evidence "$R/flood-linux-msm-hexagonrpc-20261226.json" \
	--reviewed-by "Qianhui Xu" \
	--env "linux-msm/hexagonrpc main 3702396; TB322FC (SM8750P), kernel 7.4.0-rc6-debug-vk189" \
	--repro "meson test 6/6 on x86_64; TB322FC attach/restore and aarch64 malformed-stub numbers listed in body (head 0caaeaa3)" \
	--changes "apps_std file methods, writable overlay in mapped file type, -O option, registry tree, listener reply, tests" \
	--files-changed-list "$D/files-changed.txt" \
	--receipt-dir "$R"

upstream-gate check --channel github --kind reply --repo linux-msm/hexagonrpc --issue 31 \
	--draft "$D/COMMENT.md" \
	--placement "hexagonrpcd: correcting PR #31 head status and listing the pushed cleanups" \
	--motivation "correct the record that the previous comment described an un-pushed tree; give the reviewer the actual pushed head" \
	--dedup-evidence "$R/dedup-linux-msm-hexagonrpc-20261226-with-files.json" \
	--attach-decision "attach: this is PR #31's own review thread; related issues are #19/#21/#29" \
	--channel-evidence "$R/probe-linux-msm-hexagonrpc-20261226.json" \
	--flood-evidence "$R/flood-linux-msm-hexagonrpc-20261226.json" \
	--reviewed-by "Qianhui Xu" \
	--receipt-dir "$R"

# 1) 推送：重写 fork writable-overlay（旧 head 必须仍是 7eeb885，否则 lease 失败即停）
# origin = https://github.com/xiaquwan1001/hexagonrpc.git
git -C "$WT" push \
	--force-with-lease=writable-overlay:"$OLD_REMOTE_HEAD" \
	origin writable-overlay-rework:writable-overlay
# 若 https 认证失败，改用 ssh（与 2026-12-21 推送一致）：
# git -C "$WT" push --force-with-lease=writable-overlay:"$OLD_REMOTE_HEAD" \
# 	git@github.com:xiaquwan1001/hexagonrpc.git writable-overlay-rework:writable-overlay

# 2) 回读 PR head（必须 == $NEW_HEAD）
gh api repos/linux-msm/hexagonrpc/pulls/31 \
	--jq '{head: .head.sha, state: .state, draft: .draft, mergeable_state: .mergeable_state, updated_at: .updated_at}'

# 3) 更新 PR body，并逐字节回读比对
gh pr edit 31 --repo linux-msm/hexagonrpc --body-file "$D/PR-BODY.md"
gh pr view 31 --repo linux-msm/hexagonrpc --json body --jq .body > /tmp/pr31-body-readback.txt
python3 - "$D/PR-BODY.md" /tmp/pr31-body-readback.txt <<'PY'
import sys
a = open(sys.argv[1], encoding="utf-8").read().rstrip("\n")
b = open(sys.argv[2], encoding="utf-8").read().rstrip("\n")
print("body_match", a == b, "len", len(a), len(b))
sys.exit(0 if a == b else 1)
PY

# 4) 发更正评论（英文，含 Assisted-by），并回读最新一条评论
#    内容：前次评论的 rework 未推且当时 PR head 仍是旧版 → 现已推（5 commits）；
#    TB322FC 新 head 读数（attach/restore/畸形桩 23/23）；issue #33 两条既有 OOB 仍复现；
#    保留 cleanups 列表、review thread 已不适用、请求批准 Build+test。
gh pr comment 31 --repo linux-msm/hexagonrpc --body-file "$D/COMMENT.md"
gh api repos/linux-msm/hexagonrpc/issues/31/comments \
	--jq '.[-1] | {id, url: .html_url, user: .user.login, len: (.body|length)}'

# 5) resolve review thread（flamingradian 4728000684 → thread node id）
gh api graphql \
	-f query='mutation($id:ID!){resolveReviewThread(input:{threadId:$id}){thread{isResolved}}}' \
	-f id=PRRT_kwDOMoib2869GJZm

# 6) 检查新 head 的 CI / Build+test；fork PR 的审批只能由有写权限的维护者点同意
gh api "repos/linux-msm/hexagonrpc/commits/$NEW_HEAD/check-runs" \
	--jq '.check_runs[] | {name, status, conclusion}'
gh api "repos/linux-msm/hexagonrpc/actions/runs?head_sha=$NEW_HEAD" \
	--jq '.workflow_runs[] | {id, name, status, conclusion, event}'
# 维护者侧（我方 pull-only，不能执行）：
# gh api --method POST repos/linux-msm/hexagonrpc/actions/runs/<RUN_ID>/approve

# 7) 成功后记台账（本地；upstream/versions/upstream-watch.tsv 归 watch 子代理，不改）
upstream-gate record --repo linux-msm/hexagonrpc --kind pr \
	--draft "$D/PR-BODY.md" --url https://github.com/linux-msm/hexagonrpc/pull/31 \
	--reviewed-by "Qianhui Xu"
