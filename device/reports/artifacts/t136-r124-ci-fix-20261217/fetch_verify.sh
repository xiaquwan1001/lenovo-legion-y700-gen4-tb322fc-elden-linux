#!/bin/sh
# Read-only GitLab API fetch: drift verification (compare, pipeline 1167227 jobs, MR notes).
# Token from ~/.config/pi-auto/tokens.env (GITLAB_TOKEN_GNOME); never printed.
set -u
. "$HOME/.config/pi-auto/tokens.env"
OUT="$(dirname "$0")/raw"
FORK="https://gitlab.gnome.org/api/v4/projects/41085"
PROXY="http://127.0.0.1:7890"
get() {
  name="$1"; url="$2"
  timeout -k 5 60 curl -sS -x "$PROXY" \
    -H "PRIVATE-TOKEN: $GITLAB_TOKEN_GNOME" \
    -D "$OUT/$name.headers" -o "$OUT/$name.json" -w "%{http_code}" "$url" > "$OUT/$name.http"
  printf '%s http=%s bytes=%s\n' "$name" "$(cat "$OUT/$name.http")" "$(wc -c < "$OUT/$name.json")"
}
get compare_f356_9311   "$FORK/repository/compare?from=f356af96f488fd6a4777607da7a5f36d3c4cce7d&to=9311df362f2aa61298d25b24a4d52d7f5fb8f109&straight=true"
get pipeline_1167227    "$FORK/pipelines/1167227"
get pipeline_1167227_jobs "$FORK/pipelines/1167227/jobs?per_page=100&include_retried=true"
get pipeline_1167227_bridges "$FORK/pipelines/1167227/bridges?per_page=100"
get fork_commits_9311   "$FORK/repository/commits/9311df362f2aa61298d25b24a4d52d7f5fb8f109"
