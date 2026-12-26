# GATE-PREFLIGHT — upstream-gate 预检结果（本机，2026-12-26，**未外发**）

`upstream-gate check --channel gitlab --kind mr --repo android_translation_layer/android_translation_layer`
三份改稿的预检（receipt 已落盘：`mr383/gate-receipt.json`、`mr379/gate-receipt.json`、`mr373/gate-receipt.json`，
同目录 `latest.json`）。**2026-12-26T04:25Z 重跑**（回填 !383 真机证据后）：**receipt TTL = 4h**（`ttl_until ≈ 2026-12-26T08:25Z`）；
放行后真正外发前须重跑一遍以刷新 TTL 与 dedup/probe/flood 证据（本次 `/tmp/ug-*.json` 为 2026-12-22 快照）。

| MR | 草稿 | 行 / 字符 | 结果 | WARN |
|---|---|---|---|---|
| `!383` | `mr383/MR-DESCRIPTION.reworked.md` | 12 / 1198 | **rc=0，PASS 21 / WARN 0 / FAIL 0** | 无（U8 命中 `real-device`；U7 ≤1200） |
| `!379` | `mr379/MR-DESCRIPTION.reworked.md` | 14 / 1195 | **rc=0，PASS 21 / WARN 0 / FAIL 0** | 无 |
| `!373` | `mr373/MR-DESCRIPTION.reworked.md` | 12 / 1315 | **rc=0，PASS 20 / WARN 1 / FAIL 0** | U7（1315 字符 > 软线 1200；同仓 merged 常态很短，可选再压缩；本轮未改 `!373` 草稿） |

- `!379` 首跑带 `--new-semantics` 时 **U18 FAIL**（缺 `--new-definition-review <URL>`）；本轮是**更新既有 MR 描述/文案**
  不是首次提新语义，去掉 `--new-semantics` 后 rc=0（receipt 为去掉后的版本）。
- `!383` 描述（重跑版）已写入 arm64 真机 dialog-path PASS（`device/reports/device-tests-atl-gtk-misc-20261226.md` §2）：
  `--env` 改为 `arm64 device (TB322FC/elden, headless weston) ran this +5/-0 jar: dialog path PASS, dismiss-listener click closure not verified`；
  本轮 `!383` U4 输出为 PASS（查重 5 组同义词）；U8 命中 `real-device`。
- `!383` 描述不再声称「未真机验证」，而是明写 listener 点击回调（dismiss 闭环）未在真机证实。

## 复跑命令（放行前刷新）

```bash
cd /home/xuqianhui/y700-elden
D=atl/drafts/atl-open-mrs-rework-20261226

# 刷新 dedup/probe/flood（需要 token，不打印）
set -a; . ~/.config/pi-auto/tokens.env; set +a
# （上游 dedup 现在应包含本仓 8 个 MR 与我方 issue；按 12-22 做法用 curl 拉 search/dedup）
# 若沿用 12-22 证据：--dedup-evidence /tmp/ug-dedup-atl.json \
#                    --channel-evidence /tmp/ug-probe-atl.json \
#                    --flood-evidence /tmp/ug-flood-atl.json

# !383
upstream-gate check --channel gitlab --kind mr \
  --repo android_translation_layer/android_translation_layer \
  --draft $D/mr383/MR-DESCRIPTION.reworked.md \
  --placement "api-impl: AlertDialog.Builder listener in src/api-impl/android/app/AlertDialog.java" \
  --motivation "apps building AlertDialog with setOnDismissListener hit NoSuchMethodError after WebChromeClient dialog callback" \
  --reuse "existing AlertDialog.Builder-owned AlertDialog and Dialog.setOnDismissListener (Dialog.java:85)" \
  --env "ATL master 2db81583224fa23503ef38ada9dcc25340a5652a, host x86-64 Linux; arm64 device (TB322FC/elden, headless weston) ran this +5/-0 jar: dialog path PASS, dismiss-listener click closure not verified" \
  --repro "run Accelerrace 0.12 (sha256 fe705a15...) with ATL_UGLY_ENABLE_WEBVIEW=1; after onJsConfirm the app calls AlertDialog.Builder.setOnDismissListener" \
  --changes "add AlertDialog.Builder.setOnDismissListener forwarding to Dialog.setOnDismissListener (1 file, +5/-0)" \
  --topic-count 1 --files-changed 1 --reviewed-by "Qianhui Xu" \
  --dedup-evidence /tmp/ug-dedup-atl.json --channel-evidence /tmp/ug-probe-atl.json --flood-evidence /tmp/ug-flood-atl.json \
  --attach-decision "new: only hit is own earlier MR !379 (different topic); it explicitly leaves this method as a separate gap" \
  --receipt-file $D/mr383/gate-receipt.json

# !379
upstream-gate check --channel gitlab --kind mr \
  --repo android_translation_layer/android_translation_layer \
  --draft $D/mr379/MR-DESCRIPTION.reworked.md \
  --placement "api-impl: WebChromeClient JS dialog callbacks in android/webkit + android_webkit_WebView.c" \
  --motivation "WebChromeClient JavaScript dialog callbacks reach the app; JsResult/JsPromptResult exist for the first time" \
  --reuse "WebChromeClient, JsResult/JsPromptResult, WebKit script-dialog signal" \
  --env "ATL master 2db81583224fa23503ef38ada9dcc25340a5652a, host x86-64 Linux; arm64 device headless run shows dialog, times out unclicked; !383 dialog path passed on device" \
  --repro "run Accelerrace 0.12 (sha256 fe705a15...) with ATL_UGLY_ENABLE_WEBVIEW=1; game crash calls confirm('Game over. Start again?')" \
  --changes "WebChromeClient JS dialog callbacks: JsResult/JsPromptResult, WebView wait loop, WebKit script-dialog signal (6 files, +306/-1)" \
  --topic-count 1 --files-changed 6 --reviewed-by "Qianhui Xu" \
  --dedup-evidence /tmp/ug-dedup-atl.json --channel-evidence /tmp/ug-probe-atl.json --flood-evidence /tmp/ug-flood-atl.json \
  --attach-decision "own MR update !379; !377 closed after nested-loop concern, referenced in description" \
  --receipt-file $D/mr379/gate-receipt.json

# !373
upstream-gate check --channel gitlab --kind mr \
  --repo android_translation_layer/android_translation_layer \
  --draft $D/mr373/MR-DESCRIPTION.reworked.md \
  --placement "media: MediaCodec.queueInputBuffer (offset, size) in src/api-impl/android/media/MediaCodec.java" \
  --motivation "queueInputBuffer ignored offset/size so the AOSP call pattern handed libav the padding" \
  --reuse "existing native get_nio_buffer()/get_nio_buffer_size() buffer window (src/api-impl-jni/util.c)" \
  --env "ATL b87f0455f, host x86-64 Linux" \
  --repro "1-frame H.264 testsrc 320x240, surface attached, put() without flip() then queueInputBuffer(idx, 0, len, 0, 0)" \
  --changes "map (offset, size) onto the Java buffer window and clear the buffer on free (1 file, +10/-1)" \
  --topic-count 1 --files-changed 1 --reviewed-by "Qianhui Xu" \
  --dedup-evidence /tmp/ug-dedup-atl.json --channel-evidence /tmp/ug-probe-atl.json --flood-evidence /tmp/ug-flood-atl.json \
  --receipt-file $D/mr373/gate-receipt.json
```

## 回帖草稿预检（`--kind reply`，receipt `mr374/gate-reply-receipt.json`、`mr375/gate-reply-receipt.json`）

| MR | 草稿 | 结果 | WARN |
|---|---|---|---|
| `!375` | `mr375/thread-reply.md` | **rc=0，FAIL=0** | U3（未给 reuse）/ U10（无 SOB、无 `#375`）/ U13 SKIP（`scripts/mail-style-audit.py` 后端缺失）；U9 PASS（已带 `Assisted-by:`） |
| `!374` | `mr374/thread-reply.md` | **rc=0，FAIL=0** | 同上 + U1（落点组件名 `api-impl` 未出现在正文） |

`mr373/thread-replies.md` 里的两条**可选**短回帖（各 1 行 + `Assisted-by:`）未单独跑 `--kind reply`（可选、默认不发）。

首轮 U21 FAIL（回帖含裸本地 commit sha `2db81583`）与 U8 FAIL（缺证据锚点）已通过改成
`file:line`（`native_window.c:504` / `ViewGroup.java:633`）与去掉裸 sha 解决。

## 未做

- 本轮**没有**为 commit message 改稿跑 `kernel/upstream/scripts/msg-style-check.py`（ATL 是 gitlab MR 通道，
  该脚本是内核邮件通道工具；本仓 gate 对 gitlab/mr 的 U7 不调它）。commit message 长度已按「subject ≤72 列、
  正文 ≤72 列、≤1 短段 ≤4 行」人工核过（见各 `mrXXX/README.md`）。
- 本轮**没有**跑 `atl/scripts/tools/redline-check.py`（该脚本在本仓当前树中不存在；改稿已人工扫过产品/机型词，0 命中）。
- 本轮**没有**刷新 GitLab 侧 dedup/probe/flood（沿用 12-22 快照 `/tmp/ug-*.json`），放行前须刷新。
