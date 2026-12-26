#!/usr/bin/env bash
# stevia !350 rework — 待用户放行；本脚本默认只打印说明，不执行任何 push / GitLab API 调用。
# 放行方式：人工核对后显式固定 STEVIA_350_RELEASE=1 运行（或手动逐条复制命令）。
#
# 设备实测（2026-12-26，已完成，横屏 + uinput 注入触摸）：
#   被测件 = 本分支 HEAD 1e2295d 的交叉构建物（sha256 42acc13b…ff4）；设备 TB322FC（逻辑 950x595 @ scale 3.2），
#   横屏 4 行 / 键距 55.9 logical / 中央 spring 396 logical = 41.7% / 双 2u space / shift·backspace 1.5u / enter 2u；
#   9 键点击流逐字一致，shift/backspace/123/enter 通过；跨键与 spacer 拖动取消，同键内滑出键；
#   中央 spacer tap 无输入且 journal critical=0 / assertion=0，coredumps=0；
#   已恢复测前在役件 sha 13b74d18…、布局回 English (US)、failed=0。
#   未上机：竖屏 split、真手指观感、长按候选、key-drag 开启、landscape 自动切宽布局。
#   报告：phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md
#   证据：phosh/stevia/reports/artifacts/stevia-350-rework-device-20261226/（logs/01..06、screenshots/01..15）
#   门禁 preflight 已于 2026-12-26T04:27:18Z 重跑：gate/receipt-mr.json（PASS 21 / WARN 1 / FAIL 0）、
#   gate/receipt-reply.json（PASS 18 / WARN 2 / FAIL 0 / SKIP 1），原输出 logs/gate-preflight-20261226.log；
#   receipt TTL 到 2026-12-26T08:27:18Z（放行前按 README §3 命令刷新）。
set -euo pipefail

DRAFT_DIR=$(cd "$(dirname "$0")" && pwd)
REPO="${STEVIA_350_REPO:-/tmp/stevia-rework-2626}"
FORK_SSH="${STEVIA_350_FORK_SSH:-ssh://git@ssh.gitlab.gnome.org/xuqianhui1001/stevia.git}"
UPSTREAM_PROJECT="World%2FPhosh%2Fstevia"
MR_IID=350
OLD_BRANCH="osk-split-layouts"
EXPECTED_OLD_HEAD="d9e43aa63c94f8cf2a282e2030a08ea2b8d5e85c"

if [ "${STEVIA_350_RELEASE:-}" != "1" ]; then
  cat >&2 <<'EOF'
待用户放行：未设置 STEVIA_350_RELEASE=1，本脚本不执行任何外发动作。

放行时依次执行（均待用户确认）：
  1) git push --force-with-lease 覆盖 fork 分支 osk-split-layouts（两枚提交，基于 main ec0d0a7；
     HEAD 1e2295d 已上机验证，构建物 sha256 42acc13b…ff4）
  2) GitLab API 更新 !350 描述（MR-DESCRIPTION.md；已回填真机读数/未上机边界；标题/Draft 态不动）
  3) 在讨论 85a3932e0c8fde3e1827434a52de970396bff526 发 REPLY-design-20261226.md（可选；已回填真机读数；
     等设计收敛也可先只推分支+描述、不贴回复）
设备测试报告：phosh/stevia/stevia-350/reports/stevia-350-rework-device-20261226.md
未上机边界：竖屏 split / 真手指观感 / 长按候选 / key-drag 开启 / landscape 自动切宽布局
EOF
  exit 2
fi

# ---------------------------------------------------------------------------
# 1) force-push 重建后的分支（覆盖原 MR 分支）
#    待用户放行：fork 若仍在 EXPECTED_OLD_HEAD，lease 才通过；否则先 git ls-remote 核对。
#    gitlab.gnome.org 本机直连可用；若走代理报 TLS，去掉代理再推。
# ---------------------------------------------------------------------------
git -C "$REPO" push \
  --force-with-lease="refs/heads/${OLD_BRANCH}:${EXPECTED_OLD_HEAD}" \
  "$FORK_SSH" \
  "HEAD:refs/heads/${OLD_BRANCH}"

# ---------------------------------------------------------------------------
# 2) 更新 MR 描述（token 读自 ~/.config/pi-auto/tokens.env 的 GITLAB_TOKEN_GNOME；
#    直连不走代理，不打印/不落盘）
# ---------------------------------------------------------------------------
python3 - "$DRAFT_DIR" "$UPSTREAM_PROJECT" "$MR_IID" <<'PY'
import json, os, sys, urllib.request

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

payload = json.dumps({"description": description}).encode()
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
print(json.dumps({"iid": mr.get("iid"), "title": mr.get("title"),
                  "draft": mr.get("draft"), "sha": mr.get("sha"),
                  "description_len": len(mr.get("description") or "")}, indent=2))
PY

# ---------------------------------------------------------------------------
# 3) 在 85a3932e0c8fde3e1827434a52de970396bff526 讨论下发回复（默认不发：
#    需再显式 STEVIA_350_REPLY=1 放行；也可等维护者看代码后再发）
# ---------------------------------------------------------------------------
if [ "${STEVIA_350_REPLY:-}" = "1" ]; then
python3 - "$DRAFT_DIR" "$UPSTREAM_PROJECT" "$MR_IID" <<'PY'
import json, os, sys, urllib.request

draft_dir, project, iid = sys.argv[1], sys.argv[2], sys.argv[3]
token = None
with open(os.path.expanduser("~/.config/pi-auto/tokens.env")) as f:
    for line in f:
        line = line.strip()
        if line.startswith("GITLAB_TOKEN_GNOME="):
            token = line.split("=", 1)[1].strip().strip('"').strip("'")
if not token:
    raise SystemExit("GITLAB_TOKEN_GNOME not found")

with open(os.path.join(draft_dir, "REPLY-design-20261226.md")) as f:
    body = f.read().strip() + "\n"

payload = json.dumps({"body": body}).encode()
url = (f"https://gitlab.gnome.org/api/v4/projects/{project}/merge_requests/{iid}/discussions/"
       "85a3932e0c8fde3e1827434a52de970396bff526/notes")
req = urllib.request.Request(
    url,
    data=payload,
    method="POST",
    headers={"PRIVATE-TOKEN": token, "Content-Type": "application/json"},
)
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
with opener.open(req, timeout=30) as r:
    note = json.loads(r.read().decode())
print(json.dumps({"note_id": note.get("id"), "created_at": note.get("created_at")}, indent=2))
PY
fi
