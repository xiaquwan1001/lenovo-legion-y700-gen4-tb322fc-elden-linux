#!/bin/sh
# Read-only GitLab API fetch for MR !838 / fork branch current state.
# Token from ~/.config/pi-auto/tokens.env (GITLAB_TOKEN_GNOME); never printed.
set -u
. "$HOME/.config/pi-auto/tokens.env"
OUT="$(dirname "$0")/raw"
API="https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fphoc"
FORK="https://gitlab.gnome.org/api/v4/projects/41085"
PROXY="http://127.0.0.1:7890"
get() {
  name="$1"; url="$2"
  timeout -k 5 60 curl -sS -x "$PROXY" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" \
    -D "$OUT/$name.headers" -o "$OUT/$name.json" -w "%{http_code}" "$url" > "$OUT/$name.http"
  printf '%s http=%s bytes=%s\n' "$name" "$(cat "$OUT/$name.http")" "$(wc -c < "$OUT/$name.json")"
}
get mr_838              "$API/merge_requests/838"
get mr_838_notes        "$API/merge_requests/838/notes?per_page=100&sort=asc&order_by=created_at"
get mr_838_discussions  "$API/merge_requests/838/discussions?per_page=100"
get mr_838_commits      "$API/merge_requests/838/commits?per_page=20"
get mr_838_pipelines    "$API/merge_requests/838/pipelines?per_page=20"
get fork_branch         "$FORK/repository/branches/layout-transaction-per-output"
get issue_438_notes     "$API/issues/438/notes?per_page=100&sort=asc&order_by=created_at"
