# r106 独立复核 · 关键数字与原始读数（reviewer，2026-12-15）

所有命令在 `/home/xuqianhui/y700-elden` 下执行（除注明），均套 `timeout -k`。

## 0. 回合门（gate）
```
$ timeout -k 5 120 bash .pi/plans/2026-12-15-r106/gate.sh --all
… 六 lane 全 ok …
== gate rc=0 ==        EXIT=0        （完整输出见 gate-all.log；收尾复跑第二次仍 EXIT=0）
```
阴性对照（克隆夹具，仓库零改动）：空夹具 6/6 lane 判红 EXIT=1；lane c 坏值（31 行/1426 字符/无 AI 行）EXIT=1。
见 `gate-negative-control.log`。

## 1. lane A · WCN-BOT
```
$ sha256sum patches/upstream/wcn7861-bt-v6-20261215/0001-*.patch
de060aa31c110df0abf2176216334a4f14d843e20cb9b14b4b1c3af350de792a   ← 与 GATES.md/回执一致
$ wc -l patches/upstream/wcn7861-bt-v6-20261215/0001-*.patch
90 patches/upstream/wcn7861-bt-v6-20261215/0001-dt-bindings-bluetooth-qcom-wcn7850-bt-add-WCN7861-fallback.patch
$ awk '/^diff --git/,0' <v5> > /tmp/v5.diff ; awk '/^diff --git/,0' <v6> > /tmp/v6.diff
62 /tmp/v5.diff    62 /tmp/v6.diff
f1bf8efa9d9987b93125939446a634f01d564f9e5ae982b2d0c178a111ef833e  /tmp/v5.diff
f1bf8efa9d9987b93125939446a634f01d564f9e5ae982b2d0c178a111ef833e  /tmp/v6.diff
DIFF-IDENTICAL          ← v6 与 v5 的 YAML diff 逐字节相同（v5 补丁自身 sha=389cb8f9…，v6=de060aa3…，差异只在 commit message）

$ TREE=~/elden-cache/trees/active/wcn-bot-v6-20261215 ; git -C $TREE log --oneline -1
fe6ff8d5d675c Linux 7.4-rc5
$ timeout -k 5 60 git -C $TREE apply --check "$PWD/patches/upstream/wcn7861-bt-v6-20261215/0001-…patch"
APPLY_CHECK_RC=0
$ git -C $TREE apply --stat <同上>
 .../bindings/net/bluetooth/qcom,wcn7850-bt.yaml    |   26 +++++++++++++++++---
 1 file changed, 22 insertions(+), 4 deletions(-)
$ git -C $TREE status --porcelain        → 空（树干净）

$ timeout -k 5 120 perl $TREE/scripts/checkpatch.pl --strict --no-signoff patches/upstream/wcn7861-bt-v6-20261215/0001-*.patch
total: 0 errors, 0 warnings, 0 checks, 51 lines checked
… has no obvious style problems and is ready for submission.        CHECKPATCH_RC=0
$ timeout -k 5 60 python3 scripts/msg-style-check.py patches/upstream/wcn7861-bt-v6-20261215/0001-*.patch
   长度: 正文 11 行(不含 2 行 trailer) / 最长行 72 列 / 3 段
   OK  VERDICT: GREEN                                                 MSGSTYLE_RC=0
```
日志在位性（`reports/artifacts/wcn-bot-20261215/`）：`dtbc-v6-positive.log`（`DTEX …qcom,wcn7850-bt.example.dts` + `DTC [C] …example.dtb`）、
`gate-v6-positive.log`（`== dt_binding_check rc=0  诊断(本文件)=无` / `GATE PASS`）、
`gate-v6-neg-selftest.log`（`'firmware-name' is a required property` + `❌ 本 binding 有 schema 诊断` + `SELFTEST PASS`）、
`gate-v6-neg-selftest-minitems.log`（`firmware-name: ['nvm.bin'] is too short`）、
`gate-v6-neg-selftest-standalone.log`（`'oneOf' conditional failed … is not one of ['qcom,wcn7850-bt']`）、
`checkpatch-v6.log`（正跑 rc=0 / NEG `1 errors` `neg_checkpatch_rc=1`）、
`msg-style-check-v6.log`（GREEN rc=0 / NEG v4 回放 `WARN: R3 测试叙述句` `neg_msgstyle_v4_rc=2`）。

外发：`patches/upstream/wcn7861-bt-v6-20261215/` 无 `SENT.md`/`SEND.sh`/`SEND.conf`；
`versions/send-log.tsv` 末尾 5 行最新 = `2026-12-15T00:43:21Z wcn7861-bt-v5-20261208`（v5，前一轮），**无 v6 记录**；
`reports/artifacts/send-gate/logs/` 最新两件 mtime 08:43（v5 的 dry-run/sent）。
`versions/bot-review-handled.tsv` 末尾新增 1 行（`bfdb5d3ab216a830 wcn7861-bt-v5-20261208 … partial-accept（r106 lane A）… 2026-12-15`）
= **父会话收口写入**（mtime 12:01:02，PLAN §3.2 列明），非 lane A 越界。

树证据抽样（同 commit `fe6ff8d5d675c`）：
```
$ git -C $TREE grep -n "wcn7861\|QCA_WCN7861" -- drivers/bluetooth/     → 无命中（与「无 QCA_WCN7861 soc_type / 无 match 项」一致）
$ sed -n '2448,2449p' drivers/bluetooth/hci_qca.c → device_property_read_string_array(&serdev->dev, "firmware-name",
                                                    qcadev->firmware_name, ARRAY_SIZE(qcadev->firmware_name));
$ sed -n '2832p' drivers/bluetooth/hci_qca.c      → { .compatible = "qcom,wcn7850-bt", .data = &qca_soc_data_wcn7850},
$ sed -n '784,785p' drivers/bluetooth/btqca.c     → if (rampatch_name) { snprintf(… "qca/%s", rampatch_name);
```

## 2. lane B · ATL-FUNC
```
$ P=$PWD/out/atl-offset-size-20261214/prefix
$ ATL_PREFIX=$P timeout -k 10 180 bash scripts/atl-webview.sh --self-test
… 30 条 PASS …
SELF-TEST PASS: 30/30 对照符合契约（含判红阴性对照）        SELFTEST_RC=0
```
三臂原始读数（`out/atl-webview-20261215/summary.tsv` = `reports/artifacts/atl-r106-20261215/webview-summary.tsv`，两处一致）：
```
webview-on    PASS page-rendered            red_frac=0.8854 page_finished=1 apk_sha=4714e402…c01a
webview-off   FAIL webview-unavailable      red_frac=0      page_finished=0 apk_sha=4714e402…c01a
webview-blank FAIL negative-control-blank   red_frac=0      page_finished=0 apk_sha=1dd28a74…a98a
```
verdict 文件（artifacts/webview-*-verdict.txt）逐臂：on `detail=page_finished=1 red_frac=0.8854 >= 0.15`、`red_min=0.15`、`contract=ok`、`sandbox_rc=0`；
off `env_spec=-u ATL_UGLY_ENABLE_WEBVIEW WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1`；blank `env_spec=…ATL_UGLY_ENABLE_WEBVIEW=1`。
capture.tsv：on 四采样点均 0.8854，off/blank 均 0.0。

T105 合规：`TASKS/next/T105.md` §2 决策⑤ = 「WebView 默认 stub 不算过。判据必须跑 `ATL_UGLY_ENABLE_WEBVIEW` 双档」 ⇒ lane B 正是双档 + 阴性对照，
无外发、无设备写（报告 §0 头注「零设备写、零外发、未 git commit/push」，窗口 `vscreen lob-remake`）。

## 3. lane C · STEVIA-UPSTREAM
```
$ ( cd out/stevia-upstream-20261215/applycheck && timeout -k 5 60 git apply --check ../../../patches-userland/stevia-split-kbd-upstream-20261215/0001-osk-widget-Add-split-two-thumb-layouts.patch ; echo $? )
APPLY_RC=0
$ wc -l -m patches-userland/stevia-split-kbd-upstream-20261215/MR-DESCRIPTION.md →   1   950
$ sha256sum …/MR-DESCRIPTION.md → 8f5dd83c0b1775a7bf7ff438e04f5b8ea6cd1d153214540ee34b88b65f1c9055   （与回执一致）
$ grep -niE 'xuqianhui|/home|TB322|elden|Y700|SM8750|localhost|192\.168' …/MR-DESCRIPTION.md → gp_rc=1（无命中）
$ grep -o 'Assisted-by: pi coding agent (LLM)' …/MR-DESCRIPTION.md → 命中（文末）
$ timeout -k 5 60 git ls-remote git@gitlab.gnome.org:World/Phosh/stevia.git 'refs/merge-requests/350/*' 'refs/heads/main'
8815209ccd967c4ea34f406e2fd44621f318b724	refs/heads/main
3a2176c7afeb154941a7c785af74d80b47b77b4d	refs/merge-requests/350/head
6a41e0cb7923a1d15c9f3a8054baeb6afe792c3e	refs/merge-requests/350/merge           LSREMOTE_RC=0
$ curl -s -o /dev/null -w '%{http_code}\n' https://gitlab.gnome.org/api/v4/projects/World%2FPhosh%2Fstevia/merge_requests/350 → 406
$ curl … https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/350 → 406
```
⇒ 「本机 IP HTTPS 全站 406、MR 标题/描述文字回读未取到」在 `SENT.md` 里如实标注（并给出 push option 原文 + SSH refs + `.diff` 两条旁证）。

## 4. lane D · LIMBUS-WECHAT
```
$ sha256sum out/limbus-cant-run-20261215/wechat.txt → cb463d738cb8bfb3d157b203cd0b0b34363ad30e7de55550780c4fa88dffa784
$ wc -m out/limbus-cant-run-20261215/wechat.txt     → 1189
$ grep -niE 'password|token|credential|keyring|secret|api[_-]?key|bearer' …/wechat.txt → rc=1（无命中）
$ tail -6 ~/.pi/wechat/gateway.log
{"ts":"2026-12-15T03:53:50.151Z","kind":"poll-msgs","n":1}
{"ts":"2026-12-15T03:53:50.151Z","kind":"inbound","slug":"inbox","reason":"hub","via":"queue","chars":4,"ageMs":385}
{"ts":"2026-12-15T03:55:59.637Z","kind":"sent","slug":"y700-elden","priority":"now","chars":1190}
$ ~/.pi/wechat/sent/2026-12-15T03-55-47-774Z-9o7qxr.json
id=1797306947774-23u63x slug=y700-elden createdAt=2026-12-15T03:55:47.774Z sentAt=2026-12-15T03:55:59.636Z
$ ls ~/.pi/wechat/failed/ | grep 2026-12-15 → … 2026-12-15T03-26-31-292Z-oolgis.json / 2026-12-15T03-44-57-890Z-zxpteo.json
```
⇒ 与 lane D 回执/报告（首次失败 id `1797305191292-ih5sx4`、父会话补记 sent `1797306947774-23u63x`）一致。
（注：gateway.log 里另有 03:44:59 / 03:45:17 / 03:45:36 三次 `send-failed`（父会话重试），失败件 `2026-12-15T03-44-57-890Z-zxpteo.json`；
回执只列了 03:26 的三次，属未记录的同源重试，非矛盾。）
只读性：`out/limbus-cant-run-20261215/probe.sh` 全为 `uname/uptime/systemctl --failed wc/droidloomctl status/journalctl/adb shell getprop|pm list|dumpsys|logcat -d|ls/cat/find/ps` 类，无 `am start/launch/rm/写盘`。

## 5. lane E · DROIDLOOM-FUNC
```
$ timeout -k 10 120 sh patches-userland/droidloom-func-20261215/check-audio-output.sh --selftest
  ok: NEG-POS tone.raw → PASS ; ok: NEG zero.raw → FAIL(rc=1) ; ok: NEG empty.raw → FAIL(rc=1)
  ok: NEG tone.raw@min_rms=30000 → FAIL ; ok: NEG missing file → rc=2
== selftest: ok=5 bad=0 ==        SELFTEST_RC=0
$ timeout -k 10 60 gh api repos/denialwm/droidloom/issues/130 --jq '{number,state,created_at,comments,title,user:.user.login,body_len:(.body|length)}'
{"body_len":1836,"comments":0,"created_at":"2026-12-15T03:53:58Z","number":130,"state":"open",
 "title":"Cell playback reaches the host playback stream but the player is muted by OP_CONTROL_AUDIO","user":"xiaquwan1001"}
$ timeout -k 10 60 bash out/droidloom-r106-20261215/hardline-check.sh out/droidloom-r106-20261215/gh-issue-130-readback.txt
== H1 hits total = 0 ; H2 = 1 ==  RESULT: PASS      HARDLINE_RC=0
```
报告诚实标注：`reports/droidloom-func-r106-20261215.md` §0 表把「图级/日志级」判 ✅[实测]、「PCM 级」判 **未证实**
（宿主 monitor 全臂 `rms=0.00`，cell `mutedState:opControlAudio`，3 次 appops 覆盖无效），§4.4 阴性对照两条设备侧失效已定性，
§6「本轮设备写动作与回滚（全部同轮已复原）」逐条列表 + 终态 `out/droidloom-r106-20261215/final-state.txt`（release=66 / failed_units=0 / cell ready / adb device / audio active / appops foreground）。

## 6. lane F · REBOOT-HUB
`out/reboot-inv-hub-20261215/03-session-alignment.txt` 汇总表 vs 报告 §2/§3：
| 事件 | 报告 | 原始件 | 一致 |
|---|---|---|---|
| E1 23:35:36 | 最后条目 1.5 s / 3 路 / spawn 32 s / load1 0.08 / 42.6 ℃ / 灭 | 同 | ✓ |
| E2 23:57:31 | 11.8 s / 4(+1 静止) / 19 s / 0.29 / 37.6 ℃ / 灭；危险命令 `dd /dev/mem` 5m51s 前 | 同 | ✓ |
| E3 00:45:03 | 15.5 s / 2 路 / 47 min / 2.37 / 60.7–76.0 ℃ / 亮；apt+pmsg 12 min 前 | 同 | ✓ |
| R4 00:10:49 | 2.7 s / 4 路 / 17m18s / 0.83 / 69.9 ℃ / 灭 | 同 | ✓ |
`04-active-fraction.txt`：cov(300s) 逐 boot 求和 = 1465+1980+1617+2755+6048+609+543+1262+1842+2431 = **20 552 s** → ≈6.9%；
夜间带 B11 99.5% / B12 66.2% / B0 99.1% / B1 97.3%；B5/B6/B8 三个硬复位 boot `entries=0`（无 agent 也复位）。
「4/8 硬复位前 300 s 有会话活动」与「不能升因果（夜间带混淆、H2/H3/H4/H7 反对、H5 被反例否、H6 无区分力）」与原始件一致。

## 7. 越界 / 租约
```
$ git status --short --untracked-files=all | wc -l → 83（+ reviewer 本文件 2 项）
```
modified（tracked）：`TASKS/README.md` `TASKS/next/{T105,T110,T133,T57}.md` `scripts/README.md` `versions/{bot-review-handled,out-artifacts}.tsv`
—— mtime 12:01:02–12:02:43，**父会话收口写面**（PLAN §3.2 列明 TASKS/versions；`scripts/README.md` 由 `gen-scripts-index.py` 重生成，594→595 含新 `atl-webview.sh`）；无 lane 越界。
untracked：全部落在 PLAN lane 白名单内（另含父会话 `TASKS/sessions/2026-12-15-第106轮.md` 与本复核产物）。`out/**` 与 `reports/artifacts/**` 被 .gitignore 覆盖（`.gitignore:54` `/out/*`、`.gitignore:189` `reports/artifacts/**`）。

```
$ timeout -k 5 60 bash scripts/tree-lease.sh list | grep -E 'wcn-bot|stevia'
fresh  stevia-upstream-20261215  owner=y700-elden:stevia-upstream-20261215  已租 39m  ttl=604800  … ← 目录有未提交改动（gc 一律 SKIP，不回收）
fresh  wcn-bot-v6-20261215       owner=y700-elden:r106-wcn-bot              已租 36m  ttl=14400   …
```
未 release 的本轮租约 = **2 个**（`wcn-bot-v6-20261215`、`stevia-upstream-20261215`；回执均写「留复核」）。
存量无关项（非本轮）：`ath12k-vht-r66` expired、`wifivht` expired、`aw88461-v2` unregistered、10 个 `send-preflight-*`/`elden-dts-v13`/`patch-claim-pristine` 长期单例。
`~/elden-cache/trees/active/wcn-bot-v6-20261215` `git status --porcelain` 空（干净）；
`stevia-upstream-20261215` 树报「目录有未提交改动」（lane C 说明其构建产物/未提交改动在工作树内，未提交）。
