#!/usr/bin/env bash
# audioreach-topology #99 rework — 待用户放行；本脚本默认只打印说明，不执行任何 push / API 写调用。
# 放行方式：人工核对后显式固定 AUDIOREACH_99_RELEASE=1 运行（或手动逐条复制命令）。
# 设备测试：新件 13268 B / 779a4465… 已在设备 rootfs + snd-sc8280xp unbind/bind 路径实测
#   （报告 kernel/audio/reports/audioreach-topology-99-device-20261226.md）；开机加载件仍在
#   boot 镜像 initramfs（本轮未写 boot 槽）；stock c6fffdbc… 已还原校验。
# 外发前须在 receipt TTL 4h 内重跑 upstream-gate check；本脚本放行分支先跑 verify 闸。
set -euo pipefail

DRAFT_DIR=$(cd "$(dirname "$0")" && pwd)
REPO="${AUDIOREACH_99_REPO:-/tmp/art99}"
FORK="https://github.com/xiaquwan1001/audioreach-topology.git"
UPSTREAM="linux-msm/audioreach-topology"
PR=99
OLD_BRANCH="sm8750-lenovo-y700-gen4"
EXPECTED_OLD_HEAD="9f4c0a4596ad422d3e5d9f1a1a90bac4cb26ee60"
NEW_BRANCH="rework-99-y700"
NEW_COMMIT="8237a665c7ae24d515900b3ad4010b8d112223ab"

if [ "${AUDIOREACH_99_RELEASE:-}" != "1" ]; then
  cat >&2 <<'EOF'
待用户放行：未设置 AUDIOREACH_99_RELEASE=1，本脚本不执行任何外发动作。

放行时依次执行（均待用户确认）：
  1) git push --force-with-lease 覆盖 fork 的 sm8750-lenovo-y700-gen4 分支（单个清理后的 commit）
  2) PATCH PR #99 的 body 为 PR-BODY.md（已回填设备实测读数、未证实边界与 initramfs 部署要求）
  3) 在 PR #99 发一条英文 ping（PING-COMMENT.md，已含设备实测摘要）
  4) 触发/检查 CI（Builds，on pull_request）：push 后看 run 是否生成；
     fork 首次贡献常为 action_required，需维护者点同意，必要时 approve
EOF
  exit 2
fi

# ---------------------------------------------------------------------------
# 0) 门禁 receipt 闸（TTL 4h + 草稿 sha256 绑定）：
#    外发前最后一次 preflight 必须仍在 TTL 内且与当前草稿逐字节一致；
#    否则重跑 upstream-gate check 生成新 receipt（见 README §门禁 preflight）后再执行。
# ---------------------------------------------------------------------------
UG="${UPSTREAM_GATE:-upstream-gate}"
if ! command -v "$UG" >/dev/null 2>&1; then
  UG="${HOME}/.pi/agent/bin/upstream-gate"
fi
"$UG" verify --receipt "$DRAFT_DIR/logs/receipt-pr-body.json" --draft "$DRAFT_DIR/PR-BODY.md"
"$UG" verify --receipt "$DRAFT_DIR/logs/receipt-ping.json" --draft "$DRAFT_DIR/PING-COMMENT.md"

# ---------------------------------------------------------------------------
# 1) force-push 清理后的分支（单 commit 8237a66，基于 main 592149f）
#    待用户放行：确认 fork 仍停在 EXPECTED_OLD_HEAD，否则 --force-with-lease 会失败。
# ---------------------------------------------------------------------------
git -C "$REPO" push \
  --force-with-lease="refs/heads/${OLD_BRANCH}:${EXPECTED_OLD_HEAD}" \
  "$FORK" \
  "${NEW_BRANCH}:refs/heads/${OLD_BRANCH}"

# ---------------------------------------------------------------------------
# 2) 更新 PR #99 标题 + body（待用户放行；token 读自 ~/.config/pi-auto/tokens.env，不打印）
#    PR-BODY.md 已含设备实测：新件 13268 B rootfs+card rebind 生效（2 PCM/129 控件）、
#    裸 ALSA 6/6 rc=0、AW88461 寄存器同基线、vol 0.55 声学 +15.9 dB、默认 vol 0.18 不足（+0.9 dB）、
#    静音负对照在 stock 亦失败（既有行为）、boot initramfs 未换、耳机/TX3 模拟麦未重测。
# ---------------------------------------------------------------------------
python3 - "$DRAFT_DIR" "$UPSTREAM" "$PR" <<'PY'
import json, os, sys, urllib.request

draft_dir, repo, pr = sys.argv[1], sys.argv[2], sys.argv[3]
token = None
with open(os.path.expanduser("~/.config/pi-auto/tokens.env")) as f:
    for line in f:
        line = line.strip()
        if line.startswith("GH_TOKEN="):
            token = line.split("=", 1)[1].strip().strip('"').strip("'")
if not token:
    raise SystemExit("GH_TOKEN not found")

body = open(os.path.join(draft_dir, "PR-BODY.md")).read().strip() + "\n"
payload = json.dumps({
    "title": "topology: qcom: add Lenovo Legion Y700 Gen4 topology",
    "body": body,
}).encode()
url = f"https://api.github.com/repos/{repo}/pulls/{pr}"
req = urllib.request.Request(url, data=payload, method="PATCH", headers={
    "Authorization": f"Bearer {token}",
    "Accept": "application/vnd.github+json",
    "Content-Type": "application/json",
})
try:
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
except Exception:
    opener = urllib.request.build_opener()
with opener.open(req, timeout=30) as r:
    out = json.loads(r.read().decode())
print(json.dumps({"number": out.get("number"), "title": out.get("title"),
                  "state": out.get("state"), "draft": out.get("draft")}, indent=2))
PY

# ---------------------------------------------------------------------------
# 3) 英文 ping 评论（PING-COMMENT.md）——待用户放行
# ---------------------------------------------------------------------------
python3 - "$DRAFT_DIR" "$UPSTREAM" "$PR" <<'PY'
import json, os, sys, urllib.request

draft_dir, repo, pr = sys.argv[1], sys.argv[2], sys.argv[3]
token = None
with open(os.path.expanduser("~/.config/pi-auto/tokens.env")) as f:
    for line in f:
        line = line.strip()
        if line.startswith("GH_TOKEN="):
            token = line.split("=", 1)[1].strip().strip('"').strip("'")
if not token:
    raise SystemExit("GH_TOKEN not found")

body = open(os.path.join(draft_dir, "PING-COMMENT.md")).read().strip() + "\n"
payload = json.dumps({"body": body}).encode()
url = f"https://api.github.com/repos/{repo}/issues/{pr}/comments"
req = urllib.request.Request(url, data=payload, method="POST", headers={
    "Authorization": f"Bearer {token}",
    "Accept": "application/vnd.github+json",
    "Content-Type": "application/json",
})
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
with opener.open(req, timeout=30) as r:
    out = json.loads(r.read().decode())
print(json.dumps({"comment_id": out.get("id"), "html_url": out.get("html_url")}, indent=2))
PY

# ---------------------------------------------------------------------------
# 4) CI 触发说明（Builds = .github/workflows/ci.yml, events: pull_request/push/schedule/workflow_dispatch）
#    - push 到 fork 分支会向 upstream 发 pull_request synchronize，理论上生成一个 Builds run；
#    - 旧 head 9f4c0a4 的 Actions runs = 0（原因未证实：dirty/merge ref 不可建 or fork 首投审批），
#      rebase 后若仍为 0 或 action_required：
#        gh run list -R linux-msm/audioreach-topology --branch sm8750-lenovo-y700-gen4
#        gh run list -R linux-msm/audioreach-topology --event pull_request --limit 5
#      action_required 的 run 需维护者批准（owner 权限）：
#        gh api -X POST "repos/linux-msm/audioreach-topology/actions/runs/<RUN_ID>/approve"
#     或由维护者评论 "ok to test"/点 Approve；我方 token 无 upstream 写权限，不能替维护者 approve。
# ---------------------------------------------------------------------------
echo "push done; check CI: gh run list -R ${UPSTREAM} --branch ${OLD_BRANCH}" >&2
