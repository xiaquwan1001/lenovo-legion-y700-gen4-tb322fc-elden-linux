# kernel 布局消费者候选边界复核与离线回归（2026-12-31 UTC）

**基线：`review/kernel-layout-migration-20261231@a551c90b46978f7abaa04931fcc1642aee4e7d18`（含候选规则 `8256fed42a90bb90a08ed88b0fc99208e0845a56`，等价于原候选 `5908a1f125`）；前态：`0c5eff7c34d16c039775b4b12b4650ced8d85fb8`。审核分支：`migrate/kernel-consumers-audit-20261231`（worktree `device/wt/kernel-consumers-audit-20261231`）；修复提交：`6fe6acd168`。未改主工作区、未 push、未写发信账/冻结台账、未联网、未上机。**

## 1. 结论

- **候选集合总数按路径复核无口径偏差**：草稿系列根 15→35，系列 96→173（+77/-0）；rate 日志 33→64（+31/-0），可解析事件 29→58（+29）；init 实际仓 10 个挂钩的解析结果新旧一致（6 kernel / 1 device / 3 缺件），候选仅对深层夹具和未来新增路径生效。
- **发现并修复两类边界缺陷（提交 `6fe6acd168`）**：
  1. `upstream-blob-drift.sh`：显式 `SERIES_ROOTS` 带尾斜杠/重复/符号链接时，同一物理系列目录会以双斜杠构成不同标识进入 `SERIES_LIST`，或符号链接根完全不展开（`find` 默认不跟随）。已在 `collect_series` 规范化根与系列目录（`readlink -f`）并按规范化路径去重。
  2. `rate.py`：平铺日志 `device/out/mail-<日期>/sent-*.txt`（无 `logs/` 子层）的 `infer_series` 返回 `out` 而不是 `mail-<日期>`；且同物理文件只做 `resolve` 去重，硬链接别名仍会重复计数。已修正平铺 `mail-*` 系列名，并在 `discover_logs` 按 `(st_dev, st_ino)` 去重（保留解析后路径输出）。
- **新增 4 组离线回归**（`test-kernel-layout.py` 6→9 个测试）：冒号/重复/符号链接根与顶层 archive 排除；浅层+深层同名 init 挂钩同时列出；平铺 mail 系列/无日期头缺时间戳/`read_ledger` 只读；硬链接别名去重与 `kernel/*/*/…/send-gate` 深层 gate 前缀。用前态 `0c5eff7c34` 脚本重放同份测试为 **8 failures / rc=1**（可红），修复后 9 tests OK（可绿）。

## 2. 逐路径差异（基线 a551c90b vs 前态 0c5eff7c34）

### 2.1 草稿发现（`kernel/upstream/scripts/upstream-blob-drift.sh`）

- 默认系列根：旧 15 → 新 35；新增根只为 `kernel/*/*/drafts`，`archive/*` 与 `*/archive/*` 路径段被排除。
- 发现系列集合：旧 96 → 新 173；**新增 77，删除 0**。
- 边界行为：空壳目录（根下 depth1/2 但无 `*.patch`/`BASELINE.tsv`）不收；系列根下 depth≥3 的补丁不构成独立系列；跨主题同名按相对路径保留两个标签（如 `kernel/dts/drafts/dispcc-...` 与 `kernel/display/drafts/dispcc-...`）。
- 新增 77 条逐路径：

```text
kernel/aw86927/dts/drafts/aw86927-v4-prep-20261124
kernel/aw86927/dts/drafts/aw86927-v5-prep-20261207
kernel/aw86927/haptics/drafts/aw86927-v4-prep-20261124
kernel/aw86927/haptics/drafts/aw86927-v5-prep-20261207
kernel/aw86927/haptics/drafts/haptics-v3-20261118
kernel/aw86927/power/drafts/aw86927-v4-prep-20261124
kernel/aw86927/power/drafts/aw86927-v5-prep-20261207
kernel/aw86927/power/drafts/haptics-v3-20261118
kernel/aw88461/audio/drafts/aw88461-20261201-v3
kernel/aw88461/audio/drafts/aw88461-followup-20261210
kernel/aw88461/audio/drafts/aw88461-followup-20261210/deferred
kernel/aw88461/audio/drafts/aw88461-followup-fix-20261213
kernel/aw88461/audio/drafts/aw88461-v2-20261213
kernel/aw88461/audio/drafts/aw88461-v2-20261220
kernel/aw88461/audio/drafts/aw88461-v2-20261220/parts
kernel/aw88461/audio/drafts/aw88461-v2-20261220/series
kernel/aw88461/audio/drafts/aw88461-v3-20261221
kernel/aw88461/audio/drafts/aw88461-v3-20261221/series
kernel/aw88461/audio/drafts/aw88461-v4-delta-20261224
kernel/aw88461/audio/drafts/aw88461-v4-delta-20261224/series
kernel/aw88461/dts/drafts/aw88461-20261201-v3
kernel/aw88461/dts/drafts/aw88461-followup-20261210
kernel/aw88461/dts/drafts/aw88461-v2-20261220/series
kernel/camss/camera/drafts/camss-20261209
kernel/camss/camera/drafts/camss-20261209/hold
kernel/camss/camera/drafts/camss-csiphy-24-v2-20261117
kernel/camss/camera/drafts/camss-csiphy-24-v2-20261117/logs
kernel/camss/camera/drafts/camss-drop-contiguous-20261113
kernel/camss/camera/drafts/m4-camss-fixes-20261029
kernel/camss/camera/drafts/m4-camss-series-20261029-v3
kernel/camss/camera/drafts/m4-camss-v2-20261031
kernel/camss/dts/drafts/camss-csiphy-24-v2-20261117
kernel/camss/dts/drafts/camss-csiphy-24-v2-20261117/logs
kernel/camss/dts/drafts/camss-icc-20261031
kernel/camss/dts/drafts/m4-camss-series-20261029-v3
kernel/dwc3/dts/drafts/dwc3-v17-20261130
kernel/dwc3/dts/drafts/dwc3-v18-20261216
kernel/dwc3/dts/drafts/dwc3-v18-wip-20261216
kernel/dwc3/dts/drafts/m3-1-v5-dt-resend-20261102
kernel/dwc3/dts/drafts/m3-dwc3-v7-20261106
kernel/dwc3/dts/drafts/m3-dwc3-v7-20261106/superseded
kernel/dwc3/dts/drafts/m3-v4-20261026
kernel/dwc3/dts/drafts/m3v5-fix-20261030
kernel/dwc3/usb/drafts/dwc3-v17-20261130
kernel/dwc3/usb/drafts/dwc3-v18-20261216
kernel/dwc3/usb/drafts/dwc3-v18-wip-20261216
kernel/dwc3/usb/drafts/dwc3-v19-20261229
kernel/dwc3/usb/drafts/dwc3-v19-sashiko-20261229
kernel/dwc3/usb/drafts/m3-dwc3-v7-20261106
kernel/dwc3/usb/drafts/m3-dwc3-v7-20261106/superseded
kernel/dwc3/usb/drafts/m3-v4-20261026
kernel/dwc3/usb/drafts/m3v5-fix-20261030
kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-rework-20261226/listener-resilience
kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-rework-20261226/patch
kernel/m8-mdss/display/drafts/m8-mdss-v5-20261114
kernel/m8-mdss/display/drafts/m8-mdss-v6-20261202
kernel/m8-mdss/display/drafts/m8-mdss-v6-20261220
kernel/m8-mdss/display/drafts/m8-mdss-v8-20261213
kernel/m8-mdss/display/drafts/m8-mdss-v9-20261218
kernel/m8-mdss/dts/drafts/m8-mdss-v5-20261114
kernel/m8-mdss/dts/drafts/m8-mdss-v6-20261202
kernel/m8-mdss/dts/drafts/m8-mdss-v6-20261220
kernel/m8-mdss/dts/drafts/m8-mdss-v8-20261213
kernel/m8-mdss/dts/drafts/m8-mdss-v9-20261218
kernel/nt36536/display/drafts/novatek-nt36536-panel-v2-20261201
kernel/nt36536/display/drafts/novatek-nt36536-panel-v3-20261202
kernel/nt36536/display/drafts/nt36536-reset-optional-20261208
kernel/nt36536/display/drafts/nt36536-ts-20261201
kernel/nt36536/display/drafts/nt36536-ts-20261201-v5-20261202
kernel/nt36536/dts/drafts/nt36536-ts-20261201
kernel/nt36536/dts/drafts/nt36536-ts-20261201-v5-20261202
kernel/sm8750/audio/drafts/linux-firmware-sm8750-tplg-20261208
kernel/sm8750/dts/drafts/sm8750-adsp-nonsecure-20261107
kernel/sm8750/dts/drafts/sm8750-eas-capacity-20261202
kernel/sm8750/dts/drafts/sm8750-tnoc-periphid-20261127
kernel/sm8750/interconnect/drafts/sm8750-tnoc-periphid-20261127
kernel/sm8750/power/drafts/sm8750-battmgr-silent-success-20261202
```

- **风险/待核实**：新增项中含嵌套目录 `.../parts`、`.../series`、`.../logs`、`.../hold`、`.../deferred`、`.../superseded`、`.../patch`、`.../listener-resilience`（共 13 条，见上列全路径）。它们确实直接含 `*.patch`/`BASELINE.tsv`，按既有 depth≤2 语义属于候选系列；是否需要把这类归档/构件子目录排除出“在飞系列”未在本次离线审核内证实，建议后续在 drift 业务口径单列，不改本次发现边界。
- **修复回归**：`SERIES_ROOTS` 冒号/空格分隔、整体替换、重复根（含尾斜杠/重复项/符号链接根）均只输出唯一相对路径；顶层 `archive/drafts` 与 `kernel/<topic>/archive/drafts` 均不纳入默认发现。

### 2.2 发信日志发现（`kernel/upstream/scripts/send/rate.py`）

- 日志文件：旧 33 → 新 64；**新增 31，删除 0**。可解析事件：旧 29 → 新 58；已有 29 个事件的 `series/utc/n_msg/msgid_first` 逐项未变。
- 新增 31 条逐路径（其中 2 条无 `Result: 250` 仍被 `events_from_log` 跳过，故事件净增 29）：

```text
device/reports/artifacts/send-gate/logs/aw88461-v3-20261221-sent-20261222T123213Z.txt
device/reports/artifacts/send-gate/logs/aw88461-v4-delta-20261224-sent-20261224T044129Z.txt
device/reports/artifacts/send-gate/logs/dwc3-v18-20261216-sent-20261227T020050Z.txt
device/reports/artifacts/send-gate/logs/dwc3-v19-20261229-sent-20261229T032908Z.txt
device/reports/artifacts/send-gate/logs/elden-dts-v13-20261209-sent-20261221T081350Z.txt
device/reports/artifacts/send-gate/logs/elden-dts-v14-20261221-sent-20261228T000005Z.txt
device/reports/artifacts/send-gate/logs/m8-mdss-v9-20261218-sent-20261226T032022Z.txt
device/reports/artifacts/send-gate/logs/pstore-ram-initrd-overlap-v2-20261226-sent-20261230T010704Z.txt
kernel/audio/reports/artifacts/send-gate/logs/aw88461-v2-20261220-sent-20261220T030550Z.txt
kernel/aw86927/haptics/drafts/aw86927-v4-prep-20261124/logs/sent-20261124-125040.txt
kernel/aw86927/haptics/drafts/aw86927-v5-prep-20261207/logs/sent-20261208-083938.txt
kernel/aw86927/haptics/drafts/aw86927-v5-prep-20261207/logs/sent-20261209T060712Z-reply-testers.txt
kernel/aw88461/audio/drafts/aw88461-20261201-v3/logs/sent-20261201-140310.txt
kernel/aw88461/audio/drafts/aw88461-followup-20261210/logs/sent-20261211-115836.txt
kernel/camera/reports/artifacts/send-gate/logs/camss-20261209-sent-20261216T042310Z.txt
kernel/display/reports/artifacts/send-gate/logs/m8-mdss-v8-20261213-sent-20261218T043240Z.txt
kernel/dwc3/dts/drafts/m3-1-v5-dt-resend-20261102/logs/sent-2026-11-02T054000Z.txt
kernel/dwc3/usb/drafts/dwc3-v17-20261130/logs/sent-20261130-092603.txt
kernel/m8-mdss/display/drafts/m8-mdss-v6-20261202/logs/sent-20261202T090933Z.txt
kernel/m8-mdss/display/drafts/m8-mdss-v6-20261220/logs/sent-20261212T045832Z.txt
kernel/nt36536/display/drafts/novatek-nt36536-panel-v2-20261201/logs/sent-20261201-183915.txt
kernel/nt36536/display/drafts/novatek-nt36536-panel-v3-20261202/logs/sent-20261202T090911Z.txt
kernel/nt36536/display/drafts/nt36536-ts-20261201-v5-20261202/logs/sent-20261202T091015Z.txt
kernel/nt36536/display/drafts/nt36536-ts-20261201/logs/sent-20261202T003158Z.txt
kernel/nt36536/display/drafts/nt36536-ts-20261201/logs/sent-20261202T010542Z.txt
kernel/nt36536/display/drafts/nt36536-ts-20261201/logs/sent-20261202T034023Z.txt
kernel/nt36536/display/drafts/nt36536-ts-20261201/logs/sent-20261202T061414Z.txt
kernel/sm8750/audio/drafts/linux-firmware-sm8750-tplg-20261208/logs/sent-20261209T015542Z.txt
kernel/sm8750/interconnect/drafts/sm8750-tnoc-periphid-20261127/logs/sent-20261127-193158.txt
kernel/wifi-bt/reports/artifacts/send-gate/logs/wcn7861-bt-v5-20261208-sent-20261215T004321Z.txt
kernel/wifi-bt/reports/artifacts/send-gate/logs/wcn7861-bt-v6-20261215-sent-20261217T004529Z.txt
```

- 跳过明细（新规则 64 份日志中 6 份）：旧有 4 份 + 新增 2 份。新增 2 份中 `kernel/aw86927/haptics/drafts/aw86927-v5-prep-20261207/logs/sent-20261209T060712Z-reply-testers.txt` 无 `RCPT TO:`/`Result: 250`；`kernel/dwc3/dts/drafts/m3-1-v5-dt-resend-20261102/logs/sent-2026-11-02T054000Z.txt` 的记录为 `Result: 250（原件日志缺…）`（250 后为全角括号，非空白/行尾），被严格边界拒绝。两者均跳过、不伪造事件。
- 边界行为：`Result: 250` 严格行首且后为空白/行尾（`550`、`2500` 不算成功）；gate 日志从 `<系列>-sent-<UTC>.txt` 取前缀，支持 `device/reports/...`、`kernel/*/reports/...`、`kernel/*/*/reports/...` 三种 send-gate；`archive/drafts` 不误收，显式 `archive/topics/patches-upstream/*/logs` 保留；同物理日志（符号链接/硬链接）只保留一份；事件 ID 固定用首个 Message-ID，路径移动后按 `(series, msgid_first)` 幂等；无 Date 头时退文件名 UTC 戳，两者皆无则跳过；`read_ledger`/dry-run `backfill` 不创建也不改写 ledger。
- **风险/待核实**：硬链接别名按 inode 去重后会保留“首个按模式顺序发现”的路径，若两条硬链接位于不同系列目录，事件 `series` 取决于发现顺序（当前仓未发现这类硬链接）；符号链接指向仓外时 `discover_logs` 返回仓外绝对路径（当前仓未发现）；这两项属于异常布局，未在本次改判。`Result: 250` 严格边界会把带全角注释的 `Result: 250（…）` 也排除，当前仓命中 1 份（`m3-1-v5-dt-resend-20261102`），符合“非 250 不冒充成功”的严格口径，但如需识别注释后缀需另行约定格式。

### 2.3 init 挂钩解析（`distro/scripts/check-init.sh`）

实际 init 的 10 个 `/usr/local/sbin/*.sh` 旧/新解析逐路径对照（当前仓 0 差异）：

| 挂钩 | 0c5eff7c34 前态 | a551c90b 候选 |
|---|---|---|
| ath12k-retry.sh | kernel/wifi-bt/scripts/ath12k-retry.sh | 同左 |
| audio-alsa-init.sh | kernel/audio/scripts/audio-alsa-init.sh | 同左 |
| bt-up.sh | kernel/wifi-bt/scripts/bt-up.sh | 同左 |
| camera-modules-load.sh | kernel/camera/scripts/camera-modules-load.sh | 同左 |
| charge-watch.sh | kernel/power/scripts/charge-watch.sh | 同左 |
| net-up.sh | MISSING | MISSING（实现位于 hostnet，不在本扫描范围） |
| openrc-enable.sh | device/scripts/openrc-enable.sh | 同左（device 优先） |
| payload-modules-load.sh | kernel/build/scripts/payload-modules-load.sh | 同左 |
| start-desktop.sh | MISSING | MISSING（实现位于 phosh，不在本扫描范围） |
| time-sync.sh | MISSING | MISSING（实现位于 hostnet，不在本扫描范围） |

- 边界行为：`device/scripts/` 命中直接短路 kernel 同名件；kernel 侧同时扫描 `kernel/*/scripts/` 与 `kernel/*/*/scripts/`；**浅层与深层同名件同时列出**（不静默择一，输出如 `kernel/usb/scripts/dual.sh kernel/daily-next/audio-haptics/scripts/dual.sh`），供人发现歧义；含 `archive` 路径段的候选排除；缺件仍输出 `[warn] ... 无对应 scripts 实现件` 且不改变退出码（既有口径）。
- **风险/待核实**：`check-init` 对缺件仅 warn（exit 0）是既有行为；3 个非 device/kernel 实现件不能据此判为缺失。深层与浅层同名同时列出是本报告确认的候选行为，若未来要求“浅层遮蔽深层”需另立需求与测试。

## 3. 离线验证（全部在本分支 worktree 执行，无网络/设备）

- 新测试红态（用 `0c5eff7c34` 三份旧脚本 + 新测试重放）：`python3 -B .../test-kernel-layout.py` → `FAILED (failures=8), rc=1`（drift 深层/archive/重复根、init 深层同名、rate 深层/硬链接/平铺 mail/非 250/gate 前缀等均按预期红）。
- 修复后：`python3 -B kernel/upstream/scripts/tests/test-kernel-layout.py` → `Ran 9 tests ... OK`。
- `python3 -B kernel/upstream/scripts/send/rate.py --self-test` → `PASS=47 FAIL=0`。
- `bash -n kernel/upstream/scripts/upstream-blob-drift.sh`、`bash -n distro/scripts/check-init.sh` → 通过。
- `git diff --check`（本分支提交前）→ 通过。
- 实际路径复核使用 `a551c90b` 提交树（`git ls-files`/脚本只读遍历）；未纳入主工作区未跟踪运行产物。

## 4. 回滚路径

- 单点回滚本次审核修复：`git revert 6fe6acd168`（只恢复根规范化/去重、rate 平铺系列名与 inode 去重及 4 组新测试）。
- 整体回滚候选边界：回到 `a551c90b` 的父提交或 `git revert 8256fed42a`（三消费者脚本+测试回 0c5eff7c34 口径）；任何回滚均不涉及 ledger/RUN/历史证据。
- 候选失败判定：若任一消费者恢复旧规则，新测试中对应深层/archive/重复根/硬链接/平铺系列断言会重新变红。

## 5. 未证实项

- 未在真实设备/构建链路运行 `check-init` 全量（因 worktree 无 `device/out/initramfs-*.cpio.gz` 资产，只跑离线夹具与静态逐挂钩解析）。
- 未验证嵌套 `parts/series/logs/hold/deferred/superseded/patch` 类目录是否应在业务上排除出“在飞系列清单”（当前按既有 depth≤2 规则保留并已列出风险）。
- 未验证硬链接别名跨不同系列目录时的发现顺序语义（当前仓无样本）；未联网核对上游基线漂移（不属于本次离线审核）。
