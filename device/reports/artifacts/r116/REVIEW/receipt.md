# r116 · REVIEW（独立复核者）回执（2026-12-16）

## 1. 结论

**OK（5 条 lane 全部达 gate；未发现 P0/P1）**，逐 lane：

- **A · ATL-FUNC-NEXT = PASS**（自检 37/37 重跑绿；三臂 verdict/summary 逐字一致；前缀 diff 2 文件；既有两脚本自检不回归；账本 +1 行且 `out-status --check` rc=0）
- **B · LIMBUS-U124 = PASS**（本地 466/139/7/52/320577 全部复算一致；`analyze.py` 重跑与落盘逐字同；设备侧只读复核 vk212、failed=0、`.sealing_reports` 现读 466 件且 `-newermt 12-16` = 0、`pidof LimbusCompany` 空）
- **C · STEVIASPLIT-D5D6 = PASS**（A9 门 15 NEG 全红 + 旧布局臂 10 FAIL 对账；D6 门 7 NEG 全红、ratio 298×；0003/0004 `git apply --check` 均 rc=0；几何门回归 PASS；D6 真机 = 「未证实」已如实标注；`scripts/device-ctl` 未被改）
- **D · T136-ROT-ANIM = PASS**（`/tmp/t136-phoc-src` 上 `git apply --check` rc=0；补丁 sha `8a6d85a1…87488` 与报告一致、+293 行仅 `src/output.c`；证据 grep 命中 hangcheck×13 / offending task: phoc / GPU reset (guilty) / Timeout (3000ms)）
- **E · ATL-UPSTREAM-02 = PASS（在线回读 SKIP —— gitlab.com TLS 不可达）**（本地 `after/mr376.json` 复核 `opened`/`mergeable`/`sha=79b5042c…`/`fix/fragment-activity-created`，描述 1190 字符 sha `356403c1…` 与本地 PASTE 块逐字节相等；pipeline `3206763392` `success`、job `lint` `19030501340` success；01 包 `git diff` 空；`send-log.tsv` 的 +1 行属 peer）

**越界**：5 条 lane **未发现越界写入**（全部落在各自白名单内）；工作区其余改动逐条归属 peer（dwc3/m8/promise-check）或父会话 SSOT（`TASKS/next/*`，18:53–18:54）/生成器刷新（`reports/README.md`、`scripts/README.md`）。未 commit/push（HEAD 仍 `9bcecde441`）。

## 2. 产物

- 主复核报告：`reports/review-r116-20261216.md`
- 本回执：`reports/artifacts/r116/REVIEW/receipt.md`
- 只读复核未新增其他文件（`/tmp/rv_e_*.json|err`、`/tmp/rv_c_*.txt` 为本机临时件，不在仓内）

## 3. 关键数字

| 读数 | 值 |
|---|---|
| A 自检 | `atl-webview-bridge.sh --self-test` **37/37 PASS**；变异 `35/37 FAIL`（有牙）；`atl-webview-js.sh` **36/36**、`atl-clipboard.sh` **31/31** |
| A 三臂 | `bridge-baseline` `FAIL/bridge-unavailable`（`typeof="undefined"`）· `bridge-fixed` `PASS/js-bridge-ok`（`echo=ATL-R116-BRIDGE add=40+2`）· `bridge-blank` `FAIL/negative-control-blank`；contract 全 `ok`；`stage=5-window ran_ok window_hit=1 atl_rc=124` |
| A 单变量 | 前缀 `diff -rq --no-dereference` 只 **2** 文件（`api-impl.jar`、`natives/libtranslation_layer_main.so`）；裸 `diff -rq` 报 3 行 = 符号链接 deref |
| A 账本 | `versions/out-artifacts.tsv` **+1 行**；`out-status --check` rc=0（69 条，缺登记 0） |
| B U1 | `extracted` **466** 件（120 `.hkr` + 120 `.str` + 223 `.ro` + 1 `.so.hkr` + 1 `.ext` + 1 `working`）；`msg` 去重 3；`files_with_current_kernel_vk212` = 0；`extracted_info` 3 件 × 18 B |
| B U2 | `pm list packages` **139** / `-3` **7**；strict hits `[]`；wide 7 行全 AOSP |
| B U4 | cell `/proc/modules` **52**（zero 52 / nonzero 0）；cell `/proc/kallsyms` **320577**（zero **320577** / nonzero **0**）；`/sys/module` ENOENT；品牌串全 0；rust raw 1804 / 去 trust 1767 / 真符号 1739 |
| B 设备现态（本轮只读） | vk212；`boot_id=bccdb0eb-…`；`uptime -s` 18:08:33；`systemctl --failed`=**0**；cell `Android is ready`；`adb 10.177.0.2:5555 device`；`pidof LimbusCompany` 空；`.sealing_reports` 现读 **466** 件、`-newermt 2026-12-16` = **0** |
| C D5 | A9 `--selftest` **15 NEG 全红**；`keys=10 hints=['1'..'0']`；旧布局臂 **10 FAIL**（A9.1）；几何门 `u=53 half=285 gap=419 (41.4%)` PASS + 6 几何 NEG 全红 |
| C D6 | `--selftest` **7 NEG 全红** + 四支往返 OK + r78 `5.3px vs 3961/1587/2572px ratio=298x`；stock `device-ctl --selftest` **95/95**；回放 fill `q .91 / space_left .76 / v_left .94 / space_right .76 / v_right .94 / gap .00` |
| C 补丁 | `0003`（4 文件）`git apply --check` rc=**0**；`0004`（`scripts/device-ctl`）`git apply --check` rc=**0**（未应用 ⇒ `scripts/device-ctl` 未改） |
| D 补丁 | `/tmp/t136-phoc-src`（HEAD `5f666ae`，`git status` 干净）`git apply --check` rc=**0**；sha256 `8a6d85a13f273c810fa94609c5a57e359a71f45e2bcefbea57117c8552187488`；**+293 / −0**，仅 `src/output.c` |
| D 证据 | `hangcheck_handler … gpu lockup rb 0` **×13**（6177.79→6234.75，证据文件行 829-846）；`offending task: phoc`（行 835）；`GPU reset (guilty)`（行 793/814）；`Timeout (3000ms)`（行 750/755/792） |
| E 本地回读 | `iid=376` `state=opened` `detailed_merge_status=mergeable` `sha=79b5042cebec388d053d578e4adec420e677a00a` `source_branch=fix/fragment-activity-created` `changes_count=2` `created_at=2026-12-16T10:03:39.353Z` |
| E 描述门 | 描述 1190 字符，sha256 `356403c1a74fc194aa8ab05a918faa01d097d40a48d638e59c96705cb99b8c61`，与 `MR-DESCRIPTION.md` PASTE 块去尾换行**逐字节相等** |
| E pipeline | `3206763392` `status=success` `source=merge_request_event` `sha=79b5042c…`；job `lint` `19030501340` success |
| E 在线 | **SKIP**：`glab api` `TLS handshake timeout` / `EOF`（MR 与 pipeline 各 5+ 次）；`curl https://gitlab.com/api/v4/version` `(35) unexpected eof` ×3；DNS 正常 |
| 越界 | 5 lane 白名单全命中；peer 文件（`.pi/AGENT-OPS.md`/`TASKS/HUMAN.md`/`TASKS/UPSTREAM.md`/`reports/README.md`/`scripts/README.md`/`scripts/check-doctor.sh`/`versions/doctor-domains.tsv`/`versions/send-log.tsv`/`versions/bot-review-sent-mids.tsv`/`patches/upstream/*`）逐条归属 peer 或生成器刷新；`TASKS/next/*` = 父会话 SSOT（18:53–18:54）；`INDEX.md`/`TASKS/README.md` 仍 clean（父会话待办）；未见 commit（HEAD `9bcecde441`） |

## 4. 复现

```bash
cd /home/xuqianhui/y700-elden

# ---- A ----
timeout -k 5 300 bash scripts/atl-webview-bridge.sh --self-test | tail -3          # 37/37 PASS
timeout -k 5 180 bash scripts/atl-webview-js.sh --self-test    | tail -2           # 36/36
timeout -k 5 180 bash scripts/atl-clipboard.sh --self-test     | tail -2           # 31/31
for a in baseline fixed blank; do cat out/atl-webview-bridge-r116-20261216/run-bridge-$a/verdict.txt; done
cat out/atl-webview-bridge-r116-20261216/summary.tsv
timeout -k 5 120 diff -rq --no-dereference \
  out/atl-webview-js-r110-20261215/prefix out/atl-webview-bridge-r116-20261216/prefix | grep -c 不同   # 2
timeout -k 5 60 python3 scripts/out-status.py --check                               # rc=0

# ---- B（本地，不依赖设备）----
cd out/limbus-u124-r116-20261216
find extracted -type f | wc -l                                                      # 466
python3 analyze.py | diff - analyze-out.txt                                         # 无差异
wc -l pm-list-packages.txt pm-list-packages-3.txt cell-proc-modules.txt             # 139 / 7 / 52
grep -n "total=" step12-U4-cell-fix.log                                             # 320577 / 320577 / 0 ; 52 / 52 / 0
cd /home/xuqianhui/y700-elden

# ---- B（设备只读，需持锁）----
timeout -k 5 90 scripts/device-lock.sh -w 300 bash -c 'timeout -k 5 60 ssh -o BatchMode=yes root@192.168.7.1 "
  uname -r; cat /proc/sys/kernel/random/boot_id; systemctl --failed --no-legend | wc -l; uptime -s;
  find /var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports -type f | wc -l;
  find /var/lib/droidloom/users/1001/data/data/data/com.ProjectMoon.LimbusCompany/.sealing_reports -type f -newermt \"2026-12-16 00:00\" | wc -l;
  adb devices; adb shell pidof LimbusCompany"'

# ---- C ----
timeout -k 5 180 python3 patches-userland/stevia-split-kbd-r116-20261216/check-split-kbd-hint.py \
  --layout out/stevia-d5d6-r116-20261216/work/stevia-src/src/layouts/us-split.json \
  --widget out/stevia-d5d6-r116-20261216/work/stevia-src/src/pos-osk-widget.c \
  --key    out/stevia-d5d6-r116-20261216/work/stevia-src/src/pos-osk-key.c \
  --header out/stevia-d5d6-r116-20261216/work/stevia-src/src/pos-osk-key.h \
  --baseline-layout ~/elden-cache/wt/stevia-rebase-20261202/src/layouts/us-split.json --selftest   # 15 NEG
timeout -k 5 300 python3 patches-userland/stevia-split-kbd-r116-20261216/check-split-kbd-touch-transform.py --selftest \
  --device-ctl out/stevia-d5d6-r116-20261216/work/ctlcheck/scripts/device-ctl \
  --stock-device-ctl scripts/device-ctl --frame out/stevia-split-v3/port_v3_zh.png                 # 7 NEG
timeout -k 5 120 python3 scripts/check-split-kbd-geometry.py \
  --layout out/stevia-d5d6-r116-20261216/work/stevia-src/src/layouts/us-split.json \
  --src out/stevia-d5d6-r116-20261216/work/stevia-src/src/pos-osk-widget.c --measured 240 --selftest
timeout -k 5 60 git -C ~/elden-cache/wt/stevia-rebase-20261202 apply --check \
  $PWD/patches-userland/stevia-split-kbd-r116-20261216/0003-osk-split-hint-field-not-longpress.patch   # rc=0
timeout -k 5 60 git apply --check patches-userland/stevia-split-kbd-r116-20261216/0004-device-ctl-touch-transform-generic.patch  # rc=0
git status --short scripts/device-ctl                                                              # 空（未改）
timeout -k 5 90 bash scripts/device-ctl --selftest | tail -1                                       # 95/95

# ---- D ----
cd /tmp/t136-phoc-src && git status --short && timeout -k 5 60 git apply --check \
  /home/xuqianhui/y700-elden/patches-userland/phoc-rotation-anim-r116-20261216/0001-output-rotation-animation-render-pass.patch
cd /home/xuqianhui/y700-elden
sha256sum patches-userland/phoc-rotation-anim-r116-20261216/0001-output-rotation-animation-render-pass.patch
grep -n "hangcheck_handler\|offending task: phoc\|GPU reset (guilty)\|Timeout (3000ms)" \
  out/t136-rot-anim-r116-20261216/logs/r113-lockup-evidence.txt

# ---- E（在线；本轮网络不可达，网络恢复后补跑）----
timeout -k 5 60 glab api --hostname gitlab.com projects/23475119/merge_requests/376
timeout -k 5 60 glab api --hostname gitlab.com projects/89936235/pipelines/3206763392
# 本地复核（本轮实际执行）
python3 - <<'PY'
import json,hashlib,re
d=json.load(open('reports/artifacts/atl-r116-send-20261216/after/mr376.json'))
t=open('patches-userland/atl-upstream-draft-20261215/02-api-impl-fragment-activity-created/MR-DESCRIPTION.md',encoding='utf-8').read()
blk=re.search(r'---PASTE-BEGIN---\n(.*?)\n---PASTE-END---',t,re.S).group(1).rstrip('\n')
print(d['iid'], d['state'], d['detailed_merge_status'], d['sha'], d['source_branch'])
print('desc_equal', blk==d['description'], hashlib.sha256(d['description'].encode()).hexdigest())
print('pipeline', json.load(open('reports/artifacts/atl-r116-send-20261216/after/pipeline-3206763392.json'))['status'])
PY
git diff --stat patches-userland/atl-upstream-draft-20261215/                                    # 空（01 未动）

# ---- 越界 ----
git status --short
git diff --stat
```
