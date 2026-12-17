#!/bin/sh
# Read-only GitLab API fetch: upstream main head + intermediate pipeline 1167226.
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
get main_branch        "$API/repository/branches/main"
get pipeline_1167226   "$FORK/pipelines/1167226"
get pipeline_1167226_jobs "$FORK/pipelines/1167226/jobs?per_page=100"
