# GTK !10837 pipeline 1173787 根因分析证据（2026-12-27）

报告：`phosh/gtk/gtk-10837/reports/rootcause-pipeline-1173787-20261227.md`

来源：GitLab GNOME API v4 只读 GET（token 读自 `~/.config/pi-auto/tokens.env` 的 `GITLAB_TOKEN_GNOME`，直连 `gitlab.gnome.org`，不打印/不落盘）。
唯一写操作：`POST projects/41979/jobs/7592520/retry`（fork 项目自有 pipeline，任务授权范围内）→ 新 job `7593413`。

## 文件

| 文件 | 取自 | 说明 |
|---|---|---|
| `job-7592520-meta.json` | `GET /projects/41979/jobs/7592520` | 失败 job 元数据（runner 463 `hetzner-1 (donated by Canonical)`、镜像、artifacts 清单） |
| `job-7592520-gnomeos-x86_64-trace.log` | `GET /projects/41979/jobs/7592520/trace` | 失败 job 完整 trace（4348 行，505 KB） |
| `job-7592520-timeout-context.txt` | 上述 trace 的 3825-3842 / 4295-4348 行 | 超时时上下文（TAP 截断、mesa stderr、`Test process could not be killed`）+ `Summary of Failures` 收尾 |
| `gnomeos-7592520-memorytexture-partial-tap.txt` | `GET .../jobs/7592520/artifacts` 解包的 `_build/meson-logs/testlog-wayland.json` | 该测试 TAP 头 20 行 + 全部 18 条 `# slow test` + 尾部 15 行；ok=2612 / skip=284 |
| `job-7592521-fedora-x86_64-trace.log` | `GET /projects/41979/jobs/7592521/trace` | 同 sha 对照 job（`hetzner-2`）完整 trace（4403 行，535 KB） |
| `job-7503483-baseline-gnomeos-meta.json` | `GET /projects/41979/jobs/7503483` | 同分支 pre-patch（`640a0634`，pipeline 1162005）gnomeos 基线 job 元数据（`redhat-runner-02`，1697.9 s，success） |
| `memorytexture-duration-comparison.tsv` | 各 job artifacts 的 `meson-logs/testlog-*.json` | 9 次运行的 `memorytexture`/`colorstate`/`image`/`mipmap`/`gltexture` 时长（含重跑与上游 main 样本） |
| `upstream-gnomeos-memorytexture-scan.txt` | `GET /projects/665/jobs?scope[]=failed`（3 页）、上游 gnomeos 成功 job artifacts | 只读扫描：上游近 300 条 failed 里 0 例 memorytexture 超时；上游 main gnomeos `memorytexture` 16.12 / 30.15 / 18.93 s |
| `job-7593413-retry-gnomeos-meta.json` | `GET /projects/41979/jobs/7593413` | 重跑 job 元数据（success，909.9 s，`redhat-runner-01`） |
| `job-7593413-retry-gnomeos-x86_64-trace.log` | `GET /projects/41979/jobs/7593413/trace` | 重跑 job 完整 trace（502 KB；`Ok: 9638 / Fail: 0 / Skipped: 471`，无 Timeout） |

## 关键数字（一屏）

- 失败跑 `7592520`：`gdk - gtk:memorytexture TIMEOUT 95.07s`，90 s 上限内只完成 **2896/11360** 子测试（2612 ok / 284 skip），`Fail 0`。
- 重跑 `7593413`（同 sha/同镜像/同 setup，`redhat-runner-01` Xeon 6330）：`memorytexture OK 11.10 s`，全绿。
- 基线：pre-patch fork gnomeos 22.60 s；父提交 `9fae511e` 上游 gnomeos 16.12 s；同 sha fedora wayland_gl 14.74 s / x11 10.89 s。
- 同失败 job 内其它 GL 内部测试同步变慢（colorstate 19.54 / image 21.06 / mipmap 5.69 s），但 3074 条共同测试时长中位比 1.01（整机不慢）。

## 一键复核（只读）

```bash
tok=$(grep '^GITLAB_TOKEN_GNOME=' ~/.config/pi-auto/tokens.env | cut -d= -f2- | tr -d '"')
curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $tok" \
  "https://gitlab.gnome.org/api/v4/projects/41979/jobs/7592520" | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d["status"],d["runner"]["description"])'
python3 - <<'PY'   # 读 artifacts 里 testlog-wayland.json 的 memorytexture 项
import json,zipfile,urllib.request,os
tok=[l.split('=',1)[1].strip() for l in open(os.path.expanduser('~/.config/pi-auto/tokens.env')) if l.startswith('GITLAB_TOKEN_GNOME=')][0]
req=urllib.request.Request('https://gitlab.gnome.org/api/v4/projects/41979/jobs/7592520/artifacts',headers={'PRIVATE-TOKEN':tok})
op=urllib.request.build_opener(urllib.request.ProxyHandler({}))
open('/tmp/j.zip','wb').write(op.open(req,timeout=120).read())
z=zipfile.ZipFile('/tmp/j.zip')
for line in z.read('_build/meson-logs/testlog-wayland.json').decode().splitlines():
    if line.startswith('{'):
        t=json.loads(line)
        if 'memorytexture' in t['name']: print(t['result'], round(t['duration'],2))
PY
```

## 2026-12-27 13:05 UTC 追加：macos-arm64 406 证据

- `job-7594333-macos-arm64-trace.log`：`GET /projects/41979/jobs/7594333/trace`（macos-arm64 复跑），`get_sources` 阶段
  `fatal: unable to access 'https://gitlab.gnome.org/xuqianhui1001/gtk.git/': The requested URL returned error: 406`。
- 复跑链：`7592527`（07:10Z）→ `7593876`（12:19Z）→ `7594333`（13:01Z），均 406 失败，runner 均为 `Gavin (sponsored by MacStadium)`。
- 上游 665 最近 9 个 `macos-arm64` job（`7583570`…`7587908`，12-25 起）同错；最近成功 `7569349`（12-22）。
- pipeline `1173787` 现在只剩 `macos-arm64` 一个非 allow_failure 失败项；`msys2-ucrt64` 失败为 allow_failure=true 且失败于未改动的上游 `gdk/win32/gdkcursor-win32.c`。
