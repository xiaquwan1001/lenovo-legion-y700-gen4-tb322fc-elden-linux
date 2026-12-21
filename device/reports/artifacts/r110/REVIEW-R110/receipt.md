# 回执 — r110 独立复核 · REVIEW-R110（2026-12-15）

## 1. 结论

- **A · H56-ANDROID-BOOT：PASS（过程判据）／目标「启动安卓 a 槽」= 未证实**。收尾设备态 7/7 吻合、备份件可验、E1/E3 日志读数对得上、未越界；**1 条非阻塞报告引述瑕疵**：报告 §1/§1.1 称基线 `_a` `Bootable 0`，但原始备份件 `pre/qbootctl.txt` 实为 `Bootable 1`（不影响任何结论）。
- **B · ATL-UPSTREAM-SEND：PASS**。MR `!375` opened / `fix/openxr-null-guards` / sha `10ac6a4342140e9d7e91f3a5e0021378c93577a8` / 描述非空（1192 字符）；pipeline `3200681163` success；SENT.md 含 URL/iid/时间/sha；02 包未动。
- **C · ATL-FUNC-NEXT：PASS**。webview-js 自检 36/36、sandbox 17/0、clipboard 31/31、out-status rc=0；三臂 contract=ok（FAIL/eval-stub ↔ PASS/js-eval-ok ↔ FAIL/negative-control-blank）；前缀只 2 件不同；`versions/out-artifacts.tsv` 仅 +1 行。
- **合并裁决：OK with notes**（唯一 note = A 报告 `Bootable 0` 引述订正）。

## 2. 产物路径

- 复核报告：`reports/review-r110-20261215.md`
- 本回执：`reports/artifacts/r110/REVIEW-R110/receipt.md`
- 复核写面：仅上述两件 + `/tmp/review-r110/**`（`tee` 被 write-guard 拦，读数记于报告）；未改被复核产物、未 commit、未外发、未写设备

## 3. 关键数字

| 项 | 实测 | 期望 | 判 |
|---|---|---|---|
| A `qbootctl -a` | `_b` | `_b` | ✅ |
| A `boot_a` sha | `b428a31d…` | `b428a31d…` | ✅ |
| A `boot_b` sha | `ef62f790…` | `ef62f790…` | ✅ |
| A `vbmeta_a` sha | `55929c15…` | `55929c15…` | ✅ |
| A `super` 头 512K | `67ff7604…` | `67ff7604…` | ✅ |
| A `misc` 头 4K | `ad7facb2…` | `ad7facb2…` | ✅ |
| A `systemctl --failed` | 0 | 0 | ✅ |
| A `metadata` 全 sha / `userdata` head8k | `df4843e3…` / `37a7bba8…` = 基线 | 一致 | ✅ |
| A E1 logfs seg0 | `e4f6e772…`（只 `_b`，`slot (_a)` 计数 0） | 一致 | ✅ |
| A serial-delta | 133875 B，无 a 槽 Android 输出（init 198 行皆 droidloom） | 一致 | ✅ |
| A §1 报告引述 | 报告写 `Bootable 0`；原始 `pre/qbootctl.txt` = `Bootable 1` | 原始件为准 | ⚠ 非阻塞 |
| B MR 375 | opened / `fix/openxr-null-guards` / `10ac6a43…` / desc 非空 | 同 | ✅ |
| B pipeline | `3200681163` success | success | ✅ |
| B 02 包 | mtime 15:0x–15:16，git status 空 | 未动 | ✅ |
| C webview-js 自检 | PASS 36/36，rc=0 | 36/0 | ✅ |
| C sandbox 自检 | PASS 17 FAIL 0，rc=0 | 17/0 | ✅ |
| C clipboard 自检 | PASS 31/31，rc=0 | 31/31 | ✅ |
| C 三臂 | baseline FAIL/eval-stub · fixed PASS/js-eval-ok · blank FAIL/negative-control-blank（全 contract=ok） | 同 | ✅ |
| C prefix diff | 只 `api-impl.jar` + `libtranslation_layer_main.so` 2 件 | 2 件 | ✅ |
| C out-status --check | rc=0，第 25 项 ok（缺登记 0） | rc=0 | ✅ |
| C patch | 4 files, +69/−3 | 同 | ✅ |

## 4. 复现命令

```sh
cd /home/xuqianhui/y700-elden
# A 设备只读收尾态
timeout -k 10 30 ssh -o BatchMode=yes root@192.168.7.1 \
  'qbootctl -a; sha256sum /dev/disk/by-partlabel/boot_a /dev/disk/by-partlabel/boot_b /dev/disk/by-partlabel/vbmeta_a; \
   dd if=/dev/disk/by-partlabel/super bs=4096 count=128 iflag=direct 2>/dev/null | sha256sum; \
   dd if=/dev/disk/by-partlabel/misc bs=4096 count=1 2>/dev/null | sha256sum; systemctl --failed --no-legend | wc -l'
sha256sum backup/android-a-slot-r110-20261215/pre/{misc-head4k,super-head512k,logfs-seg0-64k}.bin
grep -c "slot (_a)" reports/artifacts/android-r110-20261215/logfs-seg0-post-e1.strings.txt   # 期望 0
# B 上游回读
timeout -k 10 60 glab api --hostname gitlab.com projects/23475119/merge_requests/375
timeout -k 10 60 glab api --hostname gitlab.com "projects/23475119/merge_requests/375/pipelines"
# C 自检/门禁
timeout -k 10 180 bash scripts/atl-webview-js.sh --self-test                                   # 36/36
ATL_PREFIX=$PWD/out/atl-webview-js-r110-20261215/prefix timeout -k 10 180 bash scripts/atl-sandbox.sh --self-test   # 17/0
timeout -k 10 180 bash scripts/atl-clipboard.sh --self-test                                    # 31/31
LC_ALL=C diff -rq --no-dereference out/atl-clipboard-20261215/prefix out/atl-webview-js-r110-20261215/prefix   # 只 2 件
timeout -k 10 30 python3 scripts/out-status.py --check                                         # rc=0
```
