#!/usr/bin/env bash
# phoc !838 rework — 待用户放行；本脚本默认只打印说明，不执行任何 push / GitLab API 调用。
# 放行方式：人工核对后显式固定 PHOC_838_RELEASE=1 运行（或手动逐条复制命令）。
#
# 设备验证证据（2026-12-26，独立 lane；完整读数见 phosh/phoc/phoc-838/reports/t136-mr838-split-device-20261226.md）：
#   证据目录：phosh/phoc/reports/artifacts/phoc-838-split-device-20261226/（MANIFEST.txt / data / logs / screens）
#   本脚本推送件（纯 0001 = 9db96256…）：干净锁屏 11 次旋转 Timeout Δ0 / assertion Δ0 / critical 0；
#     foot + stevia OSK 工况 3 条 Timeout(3000ms) + 3 条 stale-ack assertion（已 mapped 的 osk layer surface
#     二次 configure 55→61 不 ack 的独立既有缺陷，未解）；
#   0001+0002b（= bd29f397…，后续 MR、不随 !838 推送）：同工况 4 轮 12 Timeout / 0 assertion。
#   部署面：main 件需 main 版 gschema（hide-cursor-timeout）；设备现态已还原 stock 0f2b6bd8（r119 cc4052b7 不在机）。
#   风险/未上机：多输出与热插拔（R2/R5/R6）未上机；详见 phosh/phoc/phoc-838/reports/t136-mr838-split-risk-20261226.md。
#   门禁：本地 preflight 两件 rc=1，FAIL 仅剩 U4（dedup 走 glab api 仍 404）；正式外发前重跑 dedup 并重取 receipt。
set -euo pipefail

DRAFT_DIR=$(cd "$(dirname "$0")" && pwd)
REPO="${PHOC_838_REPO:-/tmp/phoc-838-rework-20261226}"
FORK_SSH="${PHOC_838_FORK_SSH:-ssh://git@ssh.gitlab.gnome.org/xuqianhui1001/phoc.git}"
UPSTREAM_PROJECT="World%2FPhosh%2Fphoc"
MR_IID=838
EXPECTED_OLD_HEAD="9311df362f2aa61298d25b24a4d52d7f5fb8f109"
NEW_BRANCH="rework-838-per-output"
OLD_BRANCH="layout-transaction-per-output"
FOLLOWUP_BRANCH="rework-838-behavior"

if [ "${PHOC_838_RELEASE:-}" != "1" ]; then
  cat >&2 <<'EOF'
待用户放行：未设置 PHOC_838_RELEASE=1，本脚本不执行任何外发动作。

放行时依次执行（均待用户确认）：
  1) git push --force-with-lease 覆盖 fork 的 layout-transaction-per-output 分支（仅 0001）
  2) GitLab API 更新 !838 标题（去 Draft 前缀）+ 描述（MR-DESCRIPTION.md，含设备验证行）
  3) !838 合入后再基于新 main 准备 0002b 的后续 MR（depends on !838）

设备验证读数与证据路径：phosh/phoc/phoc-838/reports/t136-mr838-split-device-20261226.md
门禁 preflight 现状：FAIL 仅剩 U4（dedup 404），发前需补 --dedup-evidence 重取 receipt。
EOF
  exit 2
fi

# ---------------------------------------------------------------------------
# 1) force-push 重建后的纯 0001 分支（覆盖原 MR 分支）
#    待用户放行：确认 fork 仍停在 EXPECTED_OLD_HEAD，否则 --force-with-lease 会失败。
# ---------------------------------------------------------------------------
git -C "$REPO" push \
  --force-with-lease="refs/heads/${OLD_BRANCH}:${EXPECTED_OLD_HEAD}" \
  "$FORK_SSH" \
  "${NEW_BRANCH}:refs/heads/${OLD_BRANCH}"

# ---------------------------------------------------------------------------
# 2) 更新 MR 标题/描述（去 Draft 前缀；描述只留 per-output 段）
#    待用户放行；token 读自 ~/.config/pi-auto/tokens.env，直连不走代理，不打印/不落盘。
# ---------------------------------------------------------------------------
python3 - "$DRAFT_DIR" "$UPSTREAM_PROJECT" "$MR_IID" <<'PY'
import json, os, sys, urllib.parse, urllib.request

draft_dir, project, iid = sys.argv[1], sys.argv[2], sys.argv[3]
token = None
with open(os.path.expanduser("~/.config/pi-auto/tokens.env")) as f:
    for line in f:
        line = line.strip()
        if line.startswith("GITLAB_TOKEN_GNOME="):
            token = line.split("=", 1)[1].strip().strip('"').strip("'")
if not token:
    raise SystemExit("GITLAB_TOKEN_GNOME not found")

with open(os.path.join(draft_dir, "MR-DESCRIPTION.md")) as f:
    description = f.read().strip() + "\n"

payload = json.dumps({
    "title": "layout-transaction: Track transactions per output",
    "description": description,
}).encode()
url = f"https://gitlab.gnome.org/api/v4/projects/{project}/merge_requests/{iid}"
req = urllib.request.Request(
    url,
    data=payload,
    method="PUT",
    headers={"PRIVATE-TOKEN": token, "Content-Type": "application/json"},
)
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
with opener.open(req, timeout=30) as r:
    mr = json.loads(r.read().decode())
print(json.dumps({
    "iid": mr.get("iid"),
    "title": mr.get("title"),
    "draft": mr.get("draft"),
    "sha": mr.get("sha"),
}, indent=2))
PY

# ---------------------------------------------------------------------------
# 3) 后续 MR 准备（0002b；待 !838 合入后再做，不随本次推送）
#    设备证据：同一次上机里 0002b 使 OSK 工况 assertion 3→0（4 轮 12 Timeout / 0 assertion），
#    但 OSK 3 s Timeout 本身未消除；读数见 phosh/phoc/phoc-838/reports/t136-mr838-split-device-20261226.md。
# ---------------------------------------------------------------------------
# 待用户放行 / 待 !838 合入后：
#   git -C "$REPO" fetch origin main
#   git -C "$REPO" checkout "$FOLLOWUP_BRANCH"
#   git -C "$REPO" rebase --onto origin/main "$NEW_BRANCH" "$FOLLOWUP_BRANCH"
#   git -C "$REPO" push "$FORK_SSH" "${FOLLOWUP_BRANCH}:refs/heads/layout-transaction-followup"
#   然后以 layout-transaction-followup 为源分支新建 MR，正文注明 Depends on !838，
#   并附 0002b 行为说明与 Assisted-by: pi coding agent (LLM)。
