#!/usr/bin/env bash
# GTK !10837 + issue #8610 合规整改 — 待用户放行。
# 默认只打印“待用户放行”并退出 2，不执行任何 push / GitLab API 写操作。
# 放行方式：人工核对本目录草案后显式固定 GTK_10837_RELEASE=1 运行（或手动逐条复制命令）。
# token 读自 ~/.config/pi-auto/tokens.env 的 GITLAB_TOKEN_GNOME，直连 gitlab.gnome.org（不走代理），不打印/不落盘。
# 验证边界（2026-12-26 设备只读核对）：GTK !10837 **未上机 / 未证实**。
#   设备系统 GTK libgtk-4-1 4.24.1+ds-1（libgtk-4.so.1.2400.1），无 libgtk-4-dev / gtk4.pc / 测试程序；
#   宿主也未链接出 patched libgtk-4.so（fontconfig 2.17.1 < pango 要求 2.19）⇒ 无安全可替换件、无复现程序。
#   描述/回帖/README 均不声称上机验证；证据：device/reports/device-tests-atl-gtk-misc-20261226.md §3、
#   device/reports/artifacts/device-tests-atl-gtk-misc-20261226/11-probe-gtk-dj.txt（本目录 README「设备可测性核对」）。
set -euo pipefail

DRAFT_DIR=$(cd "$(dirname "$0")" && pwd)
REPO="${GTK_10837_REPO:-/tmp/gtk10837-rework/repo}"
FORK_SSH="${GTK_10837_FORK_SSH:-ssh://git@ssh.gitlab.gnome.org/xuqianhui1001/gtk.git}"
UPSTREAM_PROJECT="665"          # GNOME/gtk
FORK_PROJECT="41979"            # xuqianhui1001/gtk
MR_IID=10837
ISSUE_IID=8610
BRANCH="fix-entrycompletion-popup-oscillation"
EXPECTED_OLD_HEAD="640a0634a7c3635bd4af5f3980c9a88f60e59967"
NEW_HEAD="f9e07ddc772ac492bc41133743e87d2445feaae3"
UPLOAD_PATH="ae1743e3b13c8bea25c5fd1ed80d1602/patch-proposal.diff"

if [ "${GTK_10837_RELEASE:-}" != "1" ]; then
  cat >&2 <<'EOF'
待用户放行：未设置 GTK_10837_RELEASE=1，本脚本不执行任何外发动作。

验证边界：GTK !10837 未上机 / 未证实（设备 libgtk-4 4.24.1+ds-1 无 dev 包/gtk4.pc/测试程序；
宿主链接被 fontconfig 2.17.1 挡，无 patched libgtk-4.so）；证据见本目录 README「设备可测性核对」。

放行时依次执行（均待用户确认）：
  1) force-push 到 fork 分支 fix-entrycompletion-popup-oscillation
     （--force-with-lease 仍要求远端停在 640a0634；新 commit f9e07ddc77 只改 commit message
       + rebase 到当前 main，diff 逐字不变）
  2) GitLab API PUT  !10837 描述 = MR-DESC.md（加 AI 披露 + 末行 See: → Closes #8610 + 验证范围段；标题不变）
  3) GitLab API PUT  #8610 描述 = ISSUE-DESC.md（去掉 patch-proposal.diff 附件行 + 补披露）
  4) GitLab API DELETE /projects/665/uploads/ae1743e3.../patch-proposal.diff（删 issue 附件本体）
  5) GitLab API POST #8610 note        = ISSUE-COMMENT.md（补 AI 披露 + 说明 patch 附件已删、改走 MR）
  6) 只读回读：MR sha / detailed_merge_status / pipelines（上游 665 + fork 41979）
EOF
  exit 2
fi

gl() {  # gl METHOD PATH [JSON_FILE]  — 直连 GNOME GitLab，token 仅在内存
  python3 - "$1" "$2" "${3:-}" <<'PY'
import json, os, sys, urllib.request, urllib.error

method, path, body_file = sys.argv[1], sys.argv[2], sys.argv[3]
token = None
with open(os.path.expanduser("~/.config/pi-auto/tokens.env")) as f:
    for line in f:
        line = line.strip()
        if line.startswith("GITLAB_TOKEN_GNOME="):
            token = line.split("=", 1)[1].strip().strip('"').strip("'")
if not token:
    raise SystemExit("GITLAB_TOKEN_GNOME not found")

data = None
headers = {"PRIVATE-TOKEN": token}
if body_file:
    # body_file = "key=literal,key2=@/path/to/file"；@ 开头表示读文件全文
    payload = {}
    for key, val in (item.split("=", 1) for item in body_file.split(",")):
        if val.startswith("@"):
            with open(val[1:]) as f:
                payload[key] = f.read()
        else:
            payload[key] = val
    data = json.dumps(payload).encode()
    headers["Content-Type"] = "application/json"

url = f"https://gitlab.gnome.org/api/v4/{path}"
req = urllib.request.Request(url, data=data, method=method, headers=headers)
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
try:
    with opener.open(req, timeout=30) as r:
        raw = r.read().decode() or "{}"
except urllib.error.HTTPError as e:
    print(f"HTTP {e.code}: {e.read().decode()[:400]}", file=sys.stderr)
    raise SystemExit(1)
print(raw)
PY
}

# ---------------------------------------------------------------------------
# 0) 只读前置检查：fork 分支仍在 EXPECTED_OLD_HEAD、MR 仍是 opened/非 Draft
# ---------------------------------------------------------------------------
remote_head=$(git ls-remote "$FORK_SSH" "refs/heads/${BRANCH}" | cut -f1)
[ "$remote_head" = "$EXPECTED_OLD_HEAD" ] || { echo "fork 分支已漂移: $remote_head != $EXPECTED_OLD_HEAD" >&2; exit 1; }
git -C "$REPO" rev-parse HEAD | grep -qx "$NEW_HEAD" || { echo "本地 $REPO HEAD 不是 $NEW_HEAD" >&2; exit 1; }

# ---------------------------------------------------------------------------
# 1) force-push 重建后的分支（commit message 合规 + rebase 到当前 main，diff 不变）
# ---------------------------------------------------------------------------
git -C "$REPO" push \
  --force-with-lease="refs/heads/${BRANCH}:${EXPECTED_OLD_HEAD}" \
  "$FORK_SSH" \
  "HEAD:refs/heads/${BRANCH}"

# ---------------------------------------------------------------------------
# 2) 更新 MR 描述（加 AI 披露、See: → Closes #8610、验证范围段；标题不动、仍非 Draft）
#    注：Commit 里按 GTK AI 政策不加 Assisted-by/Co-authored-by trailer。
# ---------------------------------------------------------------------------
MR_TITLE="entrycompletion: use a stable row height for the popup"
gl PUT "projects/${UPSTREAM_PROJECT}/merge_requests/${MR_IID}" \
  "title=${MR_TITLE},description=@${DRAFT_DIR}/MR-DESC.md"

# ---------------------------------------------------------------------------
# 3) issue #8610 描述：去掉 patch-proposal.diff 附件行 + 补 AI 披露
#    （先改描述再去文件，避免描述里短暂留死链）
# ---------------------------------------------------------------------------
gl PUT "projects/${UPSTREAM_PROJECT}/issues/${ISSUE_IID}" \
  "description=@${DRAFT_DIR}/ISSUE-DESC.md"

# ---------------------------------------------------------------------------
# 4) 删除 issue 附件本体 patch-proposal.diff（project uploads 删除）
#    放在 5) 之前：ISSUE-COMMENT.md 写的是 "I removed the … attachment"，
#    必须删完再发评论；若 DELETE 404/403 即停（退路：只改描述，见 README）
# ---------------------------------------------------------------------------
gl DELETE "projects/${UPSTREAM_PROJECT}/uploads/${UPLOAD_PATH}"

# ---------------------------------------------------------------------------
# 5) issue #8610 补披露 + 说明附件已删、改走 MR（评论，不贴任何新 diff）
# ---------------------------------------------------------------------------
gl POST "projects/${UPSTREAM_PROJECT}/issues/${ISSUE_IID}/notes" \
  "body=@${DRAFT_DIR}/ISSUE-COMMENT.md"

# ---------------------------------------------------------------------------
# 6) 只读回读：MR 新 sha / merge 状态 / 两处 pipelines（上游 665 + fork 41979）
#    说明：fork MR 的 merge_request_event pipeline 建在 fork 项目（41979），
#    上游 665 的 pipelines 列表按历史为 []；detailed_merge_status 由该 MR pipeline 判定。
# ---------------------------------------------------------------------------
gl GET "projects/${UPSTREAM_PROJECT}/merge_requests/${MR_IID}" | \
  python3 -c 'import json,sys;d=json.load(sys.stdin);print(json.dumps({k:d.get(k) for k in ("iid","state","draft","sha","detailed_merge_status","has_conflicts","updated_at")},indent=1))'
gl GET "projects/${UPSTREAM_PROJECT}/merge_requests/${MR_IID}/pipelines"
gl GET "projects/${FORK_PROJECT}/pipelines?sha=${NEW_HEAD}"
gl GET "projects/${UPSTREAM_PROJECT}/issues/${ISSUE_IID}" | \
  python3 -c 'import json,sys;d=json.load(sys.stdin);print(d["description"][-600:])'
