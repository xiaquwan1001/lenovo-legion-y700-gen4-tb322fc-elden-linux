# kernel 布局消费者发现候选：-next 与深层目录（2026-12-31 UTC）

**候选提交 `5908a1f125f38d2cfdd930383970c7c925d19414` 在独立分支 `migrate/kernel-consumers-20261231`（基线 `0c5eff7c34d16c039775b4b12b4650ced8d85fb8`）上把三个消费者切到候选发现规则，并补齐 6 组离线夹具。** 旧正例保留，新增正例与负例在旧规则下 5/6 组变红、1 组保留旧正例通过。未改主工作区 `main`、未 push、未写发信账、未联网取件、未向占位叶写运行输入、未改冻结 RUN/签收台账或既有历史报告/TSV。

## 1. 改动范围

| 文件 | 候选规则 | 反例边界 |
|---|---|---|
| `kernel/upstream/scripts/upstream-blob-drift.sh` | `series_roots` 增加 `kernel/*/*/drafts`（覆盖 `dwc3/usb` 与 `-next/<叶>`），保留旧顶层与 `kernel/*/drafts` 根；`SERIES_ROOTS` 仍是整体替换 | 空壳目录、系列根下深度 3、含 `archive` 路径段的根不纳入；跨主题同名按相对路径保留两个标签 |
| `distro/scripts/check-init.sh` | 挂钩先查 `device/scripts/`，再查 `kernel/*/scripts/` 与 `kernel/*/*/scripts/`；归档路径不纳入 | device 命中短路 kernel 同名件；缺件仍报 `[warn] ... 无对应 scripts 实现件` |
| `kernel/upstream/scripts/send/rate.py` | 草稿日志增加深层/`-next` 深度 1/2 模式；新增 `device/reports/artifacts/send-gate/logs/`、`kernel/*/reports/artifacts/send-gate/logs/`、`kernel/*/*/reports/...` 的 `<系列>-sent-*.txt`；gate 日志从文件名前缀取系列；`Result: 250` 改为行首严格匹配；事件 ID 统一用首个 Message-ID | `archive/drafts` 不被新深层模式误收（显式 `archive/topics/patches-upstream` 仍保留）；同物理日志 resolve 去重；多 Message-ID 日志移动路径后仍幂等；`Result: 550`/`Result: 2500` 不算成功 |
| `kernel/upstream/scripts/tests/test-kernel-layout.py` | 保留旧正例与 `SERIES_ROOTS` 覆盖夹具，扩为 6 个测试 | 覆盖 -next/深层正例、空壳/深度 3/跨主题同名/归档误收、device 优先/缺件、日志去重/路径移动/非 250/gate 前缀 |

## 2. 当前仓库逐路径发现差异（离线，无网络）

### 2.1 草稿发现（upstream-blob-drift.sh）

- 系列根：旧 **15** 个 → 新 **35** 个（新增 20 个深层根）。
- 系列集合：旧 **111** 个 → 新 **208** 个；新增 **97**，删除 **0**。
- 空壳/深度 3 的语义未变；新增根只来自 `kernel/*/*/drafts`，归档根被排除。
- 逐路径新增 97 条（删除 0 条）：

```text
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/aw86927/dts/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/aw86927/haptics/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/aw86927/power/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/aw88461/audio/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/aw88461/dts/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/camss/camera/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/camss/dts/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/dwc3/dts/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/dwc3/usb/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/hexagonrpc/sensors/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/m8-mdss/display/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/m8-mdss/dts/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/nt36536/display/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/nt36536/dts/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/reliability-next/pstore/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/sm8750/audio/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/sm8750/dts/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/sm8750/interconnect/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/sm8750/power/drafts
/home/xuqianhui/y700-elden/device/wt/kernel-consumers-20261231/kernel/sm8750/sensors/drafts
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

### 2.2 发信日志发现（send/rate.py）

- 日志集合：旧 **33** 份 → 新 **64** 份；新增 **31**，删除 **0**。
- 只读 `backfill(write=False)`：旧规则拟增 **21** 条/跳过 **4**；新规则拟增 **20** 条/跳过 **6**。未传 `--write`，未创建或改写任何 ledger。
- 事件 ID 改为只含首个 Message-ID 后，旧规则里因多 Message-ID 未能对上账面的拟增项减少；新发现日志同时补入新事件。仅出现在旧拟增集合的系列：coresight-moduletable-20261127, elden-dts-v10-delta-20261205, wcn7861-bt-20261205, wcn7861-bt-v2-20261205, wl2868c-v12-20261117；仅出现在新拟增集合的系列：aw88461-v2-20261220, aw88461-v3-20261221, aw88461-v4-delta-20261224, camss-20261209, m8-mdss-v6-20261220。
- 逐路径新增 31 条（删除 0 条）：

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

### 2.3 init 挂钩查找（check-init.sh）

对当前 `distro/initramfs/init` 的 10 个 `/usr/local/sbin/*.sh` 引用，旧/新规则命中集合相同：**7 命中、3 缺件**。命中为 `openrc-enable.sh`（device 优先）、`ath12k-retry.sh`、`audio-alsa-init.sh`、`bt-up.sh`、`camera-modules-load.sh`、`charge-watch.sh`、`payload-modules-load.sh`；缺件为 `net-up.sh`、`time-sync.sh`、`start-desktop.sh`。当前树尚无迁入 `kernel/*/*/scripts/` 的 init 挂钩，因此实际命中不变；新增夹具 5 个合成场景验证迁入后的深层命中与 device 优先。

## 3. 验证与旧规则红对照

```sh
python3 -B kernel/upstream/scripts/tests/test-kernel-layout.py   # 6/6 OK
bash -n kernel/upstream/scripts/upstream-blob-drift.sh
bash -n distro/scripts/check-init.sh
python3 -B kernel/upstream/scripts/send/rate.py --self-test      # PASS=47 FAIL=0
git diff --check 0c5eff7c34d16c039775b4b12b4650ced8d85fb8 5908a1f125f38d2cfdd930383970c7c925d19414
```

旧规则对照（在独立 worktree 把三个消费者临时取回基线 `0c5eff7c34d16c039775b4b12b4650ced8d85fb8`，保留新测试文件运行）：`test-kernel-layout.py` 退出 1、5 个测试失败——草稿深层正例缺失、init 深层挂钩报缺件、日志深层/gate 未发现、`Result: 2500` 被误收、多事件日志移动路径后重复拟增；仅 `test_events_and_backfill_read_only` 保留旧正例通过。运行后恢复候选文件，未影响基线或其他工作树。

## 4. 回滚

- 回滚候选实现（保留失效测试与报告）：`git revert 5908a1f125f38d2cfdd930383970c7c925d19414`，或在独立分支按基线覆盖三个消费者：
  `git checkout 0c5eff7c34d16c039775b4b12b4650ced8d85fb8 -- kernel/upstream/scripts/upstream-blob-drift.sh kernel/upstream/scripts/send/rate.py distro/scripts/check-init.sh`。
- 回滚全部候选（含夹具与报告）：撤销本分支上 `5908a1f125f38d2cfdd930383970c7c925d19414` 及本报告提交，或直接丢弃分支 `migrate/kernel-consumers-20261231`；`main` 与 `review/kernel-layout-migration-20261231` 默认行为未被切动。
- 若只撤回 `rate.py` 的事件 ID 统一：恢复 `event_id(series, msgids or [str(logfile)])` 后必须同步删掉/改回路径移动幂等夹具，否则该测试会因重复拟增而红。

## 5. 未证实项

- 未执行 `upstream-blob-drift.sh --check` 全量网络取件，新增 97 个系列的远端 blob 实际漂移/不可核数量与耗时未测；切换前需在不发信的隔离环境另审。
- 未执行 `rate.py --backfill --write` 或 `--record`，只验证了只读拟增与事件去重；真实账表保持冻结。
- 未重建 initramfs、未运行 `CHECK_INIT_DEEP=1`、未上机或构建；深层脚本在真实设备 overlay 的安装路径未验证。
- 新测试只覆盖合成临时目录与当前树快照，不证明所有外部调用方或未来新增目录会自动遵循这些排除规则。
