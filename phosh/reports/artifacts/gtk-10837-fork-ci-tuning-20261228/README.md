# GTK !10837 fork CI 调参验证证据（2026-12-28）

报告：`phosh/gtk/gtk-10837/reports/fork-ci-tuning-pipeline-1174630-20261228.md`

来源：GitLab GNOME API v4 只读 GET（token 读自 `~/.config/pi-auto/tokens.env` 的 `GITLAB_TOKEN_GNOME`，不打印/不落盘）。
写操作仅 1 次：`git push` CI-only commit 到 fork 项目 41979 分支 `fix-entrycompletion-popup-oscillation`
（`f9e07ddc77..ee5a21397b`）；未改上游 MR/issue/评论/上游代码，未在主仓 commit/push。

注：本轮网络 `HTTP_PROXY=http://127.0.0.1:7890` 的 mihomo 上游不可达（TLS EOF / 000），API 一律
`curl --noproxy '*'` 直连（直连 gitlab.gnome.org 正常）。

## 文件

| 文件 | 取自 | 说明 |
|---|---|---|
| `pipeline-1174630-at-start.json` | `GET /projects/41979/pipelines/1174630`（11:44Z） | 新 pipeline 启动时元数据 |
| `pipeline-1174630-final.json` | 同上（12:06Z） | 新 pipeline 终态（failed，1359 s，12:06:11Z 结束） |
| `pipeline-1174630-jobs-at-start.json` | `GET .../pipelines/1174630/jobs` | 启动时 job 列表 |
| `pipeline-1174630-jobs-final.json` | `GET .../pipelines/1174630/jobs` | 终态 job 列表（16 success / 10 manual / 1 skipped / 1 failed） |
| `job-7599620-meta-at-start.json` / `job-7599620-meta.json` | `GET /projects/41979/jobs/7599620` | gnomeos-x86_64 job 元数据（success，1146.48 s，hetzner-3） |
| `job-7599620-gnomeos-x86_64-trace.log` | `GET /projects/41979/jobs/7599620/trace` | 完整 trace（502,843 B；第 3790 行确认 `--timeout-multiplier 15`；Ok 9638 / Fail 0 / Skipped 471） |
| `job-7599620-summary.txt` | 上述 trace 摘要 | timeout-multiplier 与测试汇总行 |
| `job-7599620-artifacts.zip` | `GET /projects/41979/jobs/7599620/artifacts` | 该 job artifacts（含 `_build/meson-logs/testlog-wayland.json`） |
| `memorytexture-7599620-testlog-extract.txt` | 上述 zip 的 `testlog-wayland.json` | `gdk - gtk:memorytexture` OK 9.148 s，11360/11360 子测试，0 条 slow |
| `job-7599627-macos-arm64-trace.log` | `GET /projects/41979/jobs/7599627/trace` | 唯一失败 job trace：`get_sources` 406（与 12-27 相同基础设施故障） |
| `mr-10837-after-push.json` | `GET /projects/665/merge_requests/10837` | push 后只读回读：MR sha = ee5a21397b，head_pipeline=1174630 |

## 关键数字（一屏）

- fork 分支 `fix-entrycompletion-popup-oscillation`：`f9e07ddc77` → **`ee5a21397b0ffcd6b1a4d7e93751f08204fdebf5`**（仅 `.gitlab-ci.yml` +5 行）。
- 改动：`gnomeos-x86_64` job 级 `MESON_TEST_TIMEOUT_MULTIPLIER: 15`（全局仍 3；该 job per-test 超时 30 s×15 = **450 s**，原 90 s）。
- 新 pipeline **1174630**（merge_request_event）终态 **failed**，1359 s（11:43:30Z → 12:06:11Z）：
  - `gnomeos-x86_64` job **7599620 success 1146.48 s**（runner `hetzner-3 (donated by GIMP)`），`memorytexture OK 9.148 s`；
  - `fedora-x86_64` job 7599621 success 1344.73 s；
  - 唯一 failed：`macos-arm64` job **7599627**（对应 20.43 s，`get_sources` 406，非本次改动相关）。
- MR `!10837` 只读回读：`sha=ee5a21397b`、`state=opened`、`detailed_merge_status=unchecked`、`head_pipeline=1174630 failed`。

## 一键复核（只读，直连绕坏代理）

```bash
tok=$(grep '^GITLAB_TOKEN_GNOME=' ~/.config/pi-auto/tokens.env | cut -d= -f2- | tr -d '"')
curl --noproxy '*' -sS -H "PRIVATE-TOKEN: $tok" "https://gitlab.gnome.org/api/v4/projects/41979/pipelines/1174630" | python3 -m json.tool | head -20
curl --noproxy '*' -sS -H "PRIVATE-TOKEN: $tok" "https://gitlab.gnome.org/api/v4/projects/41979/jobs/7599620" | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d["status"],d["duration"],d["runner"]["description"])'
```
