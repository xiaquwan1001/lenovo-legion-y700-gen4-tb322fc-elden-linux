#!/bin/sh
set -u
B='https://gitlab.com/api/v4/projects/android_translation_layer%2Fandroid_translation_layer'
run() { name="$1"; shift; path="$1"; shift; echo "=== $name  $(date -Is)" >> net-probe.log; echo "GET $B$path" >> net-probe.log; curl -sS -m 30 -D "$name.http-headers.txt" -w "HTTP=%{http_code} time=%{time_total}\n" "$B$path" -o "$name.json" >> net-probe.log 2>>net-probe.log || echo "curl_rc=$?" >> net-probe.log; }
run issue-131 /issues/131
run issue-131-notes '/issues/131/notes?per_page=100&sort=asc'
run issue-131-resource-state '/issues/131/resource_state_events?per_page=100'
run issue-131-discussions '/issues/131/discussions?per_page=100'
run project-mrs '/merge_requests?state=opened&per_page=100&order_by=updated_at&sort=desc'
run project-mrs-all '/merge_requests?per_page=100&order_by=updated_at&sort=desc'
run project-issues-recent '/issues?per_page=50&order_by=updated_at&sort=desc'
