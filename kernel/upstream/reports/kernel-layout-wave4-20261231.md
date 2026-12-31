# kernel 布局迁移第四批：CAMSS v3 报告簇与剩余冻结项（2026-12-31 UTC）

**第四批迁 2 篇 CAMSS v3 报告到 `mainline-next/media`，移除该叶 `.gitkeep`，改 1 篇现有文档的 1 个 Markdown 相对链接，新增 1 篇叶 README 与本报告；其余 60 篇一级报告全部保留原位并逐项登记冻结依据。** 迁移件内部 Markdown 链接数为 0，正文与附件相对位置关系保持字节不变；补丁、脚本、草稿与附件均原位。未改运行任务板、消费者脚本或既有测试、冻结台账、历史证据、签收台账与主工作区，未上机、构建、联网或发信。

基线为 `a551c90b46978f7abaa04931fcc1642aee4e7d18`；批次图见[第一批盘点](kernel-layout-migration-deps-20261231.md)，第二、三批见[布局迁移第二批](kernel-layout-wave2-20261231.md)、[第三批](kernel-layout-wave3-20261231.md)。本报告不重写历史快照中的旧路径。

## 1. 迁移清单（移动路径 → 目标）

| 簇 | 旧路径 | 目标路径（保留 basename） | 叶占位 |
|---|---|---|---|
| CAMSS v3 备料与重复收口（2 篇同簇，同提交） | `kernel/camera/reports/camss-v3-1of1-20261215.md` | `kernel/mainline-next/media/reports/` | 移除 `kernel/mainline-next/media/.gitkeep` |
| 同上 | `kernel/camera/reports/camss-v3-duplicate-20261218.md` | `kernel/mainline-next/media/reports/` | 同上 |

两篇均为纯 Markdown 移动件，内部 Markdown 链接数为 0，故迁移后正文不改一字节；对应的 `patches/upstream/camss-20261209/`、`out/mail-*`、Candidate 补丁与脚本全部原位。`camss-v3-1of1` 的正文只按仓根或补丁目录书写反引号路径，不因本文件层级改变；`camss-v3-duplicate` 的重复收口结论与冻结证据哈希不变。新增叶 README 映射旧路径→新路径与未迁项：[mainline-next/media](../../mainline-next/media/README.md)。

同系列邮件线程簇 `camss-gjorgji-20261215.md`、`camss-human-20261215.md` 因冻结证据与活动草稿引用保留原位，不随本批拆分。

## 2. 入链更新（文档、行、旧 href → 新 href）

| 文档 | 行 | 旧 href | 新 href |
|---|---:|---|---|
| `kernel/upstream/reports/vk216-downstream-review-20261231.md` | 58 | `../../camera/reports/camss-v3-duplicate-20261218.md` | `../../mainline-next/media/reports/camss-v3-duplicate-20261218.md` |

其余对两篇迁移件的命中都不是活动文档的 Markdown 相对链接，按本轮边界不改正文：

- `kernel/camss/camera/drafts/camss-20261209/README.md:6`、`SENT.md:8` 的反引号路径仍在原位；
- `device/archive/2026-12-25-decisions/human-decisions-20261215.md:44` 是归档决定记录，不改历史证据；
- 第一批 M1 盘点报告及其 `paths.tsv`/`references.tsv` 是冻结快照，保留旧路径。

## 3. 未迁冻结项（60 篇保留原位）

以下 60 篇一级报告（按簇分组）均未移动；脚本/任务板/冻结台账实测哈希与活动跨主题文档引用者不迁，其余按完整簇保留。

### 3.1 音频（8 篇）

- `kernel/audio/reports/audio-share-and-sync-prep-20261219.md`：被 `device/scripts/deploy-tablet-devenv.sh:17`、`phosh/scripts/deploy-desktop-shell.sh:1583`、`kernel/build/scripts/tablet-devenv/manifest.tsv:12` 与 `distro/rootfs/debian/audio-share/deb/{audio-share-client.service,build-deb.sh}` 引用。
- `kernel/audio/reports/audio-share-restore-20261219.md`：与上一件同簇；仍被 `kernel/audio/reports/mute-ctrl-ok-rootcause-20261226.md:230` 等正文引用。
- `kernel/audio/reports/audioreach-99-outbound-20261227.md`：被任务板 `t-20261226-07e863`（done）与 `upstream/reports/fork-closeout-20261227.md:19` 引用。
- `kernel/audio/reports/audioreach-topology-99-device-20261226.md`：被任务板 `t-20261226-4875f4`（new）及 `t-20261226-1ac617/858630`（done）、`kernel/audio/drafts/audioreach-topology-99-rework-20261226/PUSH-COMMANDS.sh:5`、`upstream/versions/upstream-watch.tsv:33` 与活动链接 `upstream/reports/kernel-upstream-receipt-audit-20261229.md:34` 引用。
- `kernel/audio/reports/audioreach-topology-99-rework-20261226.md`：被任务板 `t-20261226-07e863`（done）及 `kernel/audio/drafts/audioreach-topology-99-rework-20261226/README.md`、`device/reports/{human-device-batches,todo-cleanup-kernel-phosh-platform}-20261226.md` 引用。
- `kernel/audio/reports/aw88461-v4-device-test-20261223.md`：被 `device/scripts/lib-soft-bootloader.sh:25`、任务板 `t-20261226-858630`（done）与 `kernel/mainline-next/audio/README.md:9` 引用；第三批已登记保留。
- `kernel/audio/reports/experiments-review-20261224.md`：与 `aw88461-v4-device-test-20261223.md` 同簇；被活动索引 `device/reports/experiments-review-20261224.md:3` 按路径引用。
- `kernel/audio/reports/mute-ctrl-ok-rootcause-20261226.md`：被 `kernel/audio/scripts/audio-path-verdict.sh:22,185`、`kernel/audio/scripts/fixture/thresholds.env:15` 与任务板 `t-20261226-858630`（done）引用。

### 3.2 相机邮件线程（2 篇）

- `kernel/camera/reports/camss-gjorgji-20261215.md`：被冻结证据 `device/reports/artifacts/review-r111-mail-20261215/scope-audit.txt:24,30,48,54,63` 引用，且回执 `device/reports/artifacts/r111/MAIL-GJORGJI/receipt.md:12` 记录其原路径。
- `kernel/camera/reports/camss-human-20261215.md`：与 `camss-gjorgji` 同邮件线程簇；被 `kernel/camera/reports/camss-gjorgji-20261215.md:12`、活动草稿 `kernel/camss/camera/drafts/camss-20261209/README.md:12` 与冻结回执 `kernel/camera/reports/artifacts/camss-r107/LANE-A-receipt.md` 引用。

### 3.3 显示、DTS 与电源（4 篇）

- `kernel/display/reports/m8-v8-sashiko-triage-20261218.md`：被冻结台账 `kernel/upstream/versions/bot-review-handled.tsv:232` 引用；第三批已登记保留。
- `kernel/dts/reports/dts-hardware-audit-20261222.md`：被任务板 `t-20261226-3a67b0`（cancelled）及 `kernel/build/drafts/vk214-daily-acceptance.md:137`、`kernel/build/reports/vk214-daily-gap-20261230.md:24` 引用，且 H06 签收记录按原路径取证。
- `kernel/dts/reports/elden-dts-boot-draft-timeliness-20261225.md`：被未完成任务 `t-20261226-a660d9`（todo）及 `device/reports/{human-device-batches,todo-cleanup-kernel-phosh-platform}-20261226.md` 引用。
- `kernel/power/reports/persistent-display-log-20261227.md`：被冻结台账 `upstream/versions/upstream-watch.tsv:43` 与任务板 `t-20261227-dd6c62`（done）引用。

### 3.4 传感器：旧 D22/取证路线簇（7 篇）与 PR31/HexagonRPC 簇（13 篇）

- `kernel/sensors/reports/abrupt-reset-adsp-remote-heap-thp-20261216.md`：被 `device/archive/2026-12-25-ledgers/feature-registry.tsv:54`、`device/versions/out-artifacts.tsv:73`、`kernel/build/versions/vk-registry.tsv:322` 与相关 pitfalls 正文引用。
- `kernel/sensors/reports/d22-closure-20261221.md`：被活动报告 `device/reports/todo-cleanup-kernel-phosh-platform-20261226.md:45-46` 引用；内容依赖同簇 `route-plan`/`sensorspd` 报告。
- `kernel/sensors/reports/sensorspd-safety-state-recheck-20261219.md`：被 `kernel/sensors/reports/route-plan-20261220-hw.md:6,188,334-335`、`sensors-userspace/reports/libssc-firmware-sample-rate-research-20261224.md:28` 等引用。
- `kernel/sensors/reports/hexagonrpcd-692-investigation-20261219.md`：被活动链接 `kernel/daily-next/platform/README.md:17`、`kernel/sensors/reports/route-plan-20261220-hw.md` 与 `sensorproxy-sync-boot-policy-20261219.md` 引用；第三批已登记保留。
- `kernel/sensors/reports/hw-route3-exec-20261220.md`：被活动链接 `kernel/daily-next/platform/README.md:17`、`forensic/reports/forensic-channel-pstore-fix-20261220.md:9,70` 与 `device/reports/todo-cleanup-kernel-phosh-platform-20261226.md:45` 引用；第三批已登记保留。
- `kernel/sensors/reports/route-plan-20261220-hw.md`：被未完成任务 `t-20261226-ef6020`、`t-20261226-8c761c` 及活动链接 `kernel/daily-next/display-input/README.md:9` 引用；第三批已登记保留。
- `kernel/sensors/reports/sensorproxy-sync-boot-policy-20261219.md`：被 `distro/packaging/elden-userland/files/usr/local/sbin/elden-sensorproxy-sync.sh:15`、`distro/rootfs/debian/units-extra/elden-sensorproxy-sync.service:4` 与活动链接 `kernel/daily-next/platform/README.md:17` 引用；第三批已登记保留。
- `kernel/sensors/reports/hexagonrpc-issue33-oob-analysis-20261226.md`：被任务板 `t-20261226-0ea085`（done）及 `device/reports/{human-device-batches,todo-cleanup-kernel-phosh-platform}-20261226.md` 引用。
- `kernel/sensors/reports/hexagonrpc-outbound-20261227.md`：被冻结台账 `upstream/versions/upstream-watch.tsv:21`、任务板 `t-20261226-cf2e61/0ea085`（done）与活动链接 `upstream/reports/kernel-upstream-receipt-audit-20261229.md:35` 引用。
- `kernel/sensors/reports/hexagonrpc-pr31-device-prep-20261221.md`、`hexagonrpc-pr31-device-run-20261221.md`、`hexagonrpc-pr31-dotdot-fix-20261221.md`、`hexagonrpc-pr31-hardware-verify-20261220.md`、`hexagonrpc-pr31-malformed-rpc-20261224.md`、`hexagonrpc-pr31-refactor-20261223.md`、`hexagonrpc-pr31-refactor-20261224.md`、`hexagonrpc-pr31-rework-20261226.md`、`hexagonrpc-pr31-rework-device-20261226.md`、`hexagonrpc-pr31-variant-b-evaluation-20261224.md`：同属 PR31 报告簇，被 `upstream/versions/upstream-watch.tsv:21`、`kernel/hexagonrpc/sensors/drafts/hexagonrpc-pr31-rework-20261226/COMMANDS.sh:6,8`、任务板 `t-20261224-07b6a5`/`t-20261226-cf2e61`/`t-20261226-f2b53c`（done）及各 `drafts/`、`patches/` README/SENT 与历史 artifacts 引用；第三批已登记保留。
- `kernel/sensors/reports/experiments-review-20261224.md`：与 PR31 报告簇互引；被活动索引 `device/reports/experiments-review-20261224.md:3` 按路径引用。

### 3.5 USB/DWC3：v18 与 hwtest 簇（11 篇）、H2 C1/A1 簇（8 篇）

- `kernel/usb/reports/dwc3-v18-host-role-ready-20261220.md`、`dwc3-v18-host-role-result-20261220.md`、`dwc3-v18-host-role-test-plan-20261218.md`、`dwc3-v18-hwtest-incident-20261216.md`、`dwc3-v18-hwtest-plan-20261216.md`、`dwc3-v18-rework-20261216.md`、`dwc3-v18-thinh-correspondence-20261216.md`、`review-dwc3v18-20261220.md`、`dwc3-v19-hwtest-plan-20261229.md`、`dwc3-v19-hwtest-result-20261229.md`、`dwc3-v19-sashiko-20261229.md`：同属 v18/v19 hwtest 互引簇；`dwc3-v18-hwtest-plan` 被 `kernel/dwc3/usb/drafts/dwc3-v19-20261229/dts-work/board-dts-v19-snippet.dts:12` 代码注释与 README 引用，`dwc3-v18-host-role-result` 被任务板 `t-20261226-4f6bde`（done）引用，`dwc3-v19-hwtest-result` 被冻结验收表 `kernel/build/drafts/vk214-daily-acceptance.md:291`、`kernel/dwc3/usb/drafts/dwc3-v19-20261229/README.md:160`、`upstream/reports/kernel-upstream-receipt-audit-20261229.md:22` 引用，`dwc3-v19-sashiko` 被 `kernel/upstream/reports/{vk216-align-20261231.md:66,vk216-downstream-review-20261231.md:55}` 与冻结 artifact `vk216-p12-20261231/p1-a/README.md:15` 引用；第三批已登记 v18 簇保留。
- `kernel/usb/reports/dwc3-v19-h2-c1-20261229.md`、`dwc3-v19-h2-c1-a1-20261230.md`、`dwc3-v19-h2-c1-a1-causal-plan-20261230.md`、`dwc3-v19-h2-c1-a1-device-20261230.md`、`dwc3-v19-h2-c1-a1-ignore-serial-20261230.md`、`dwc3-v19-h2-c1-a1-stacks-20261230.md`、`dwc3-v19-h2-handover-research-20261229.md`、`dwc3-v19-h2-held-b-20261229.md`：同属 H2 C1/A1 互引簇；被未完成任务 `t-20261229-02f2ae`/`t-20261229-743787`/`t-20261230-3c2850`/`t-20261230-0d708a`/`t-20261230-c65589`/`t-20261230-432193`/`t-20261230-25616d`/`t-20261230-835364` 引用，且 `causal-plan` 被 `forensic/reports/h2-c1-late-restart-20261230.md:5`、`kernel/upstream/reports/elden-kernel-roadmap-20261231.md:42` 链接，`held-b` 已在第二批按任务板与脚本冻结，`ignore-serial` 基线缺少 `ram-dmesg.log` 且被 `stacks:57` 链接。

### 3.6 Wi-Fi 与蓝牙（7 篇）

- `kernel/wifi-bt/reports/ath12k-assoc-retune-20261217.md`：被 `device/versions/out-artifacts.tsv:77` 与 `kernel/wifi-bt/patches/local/ath12k-assoc-retune-20261217/README.md:66` 引用。
- `kernel/wifi-bt/reports/ath12k-vht-p40-20261216.md`：被 `kernel/wifi-bt/scripts/wifi-assoc-scan-rescue.sh:5`、`distro/packaging/elden-userland/files/usr/local/sbin/wifi-assoc-scan-rescue.sh:5`、`kernel/wifi-bt/patches/local/ath12k-vht-only-20261208/0003-vk212-eht-downgrade-and-vif-cfg-hook.patch:19` 与 `device/versions/out-artifacts.tsv:75` 引用。
- `kernel/wifi-bt/reports/ath12k-p40-hotspot-test-r125-20261217.md`、`ath12k-wifi-rescue-r123-20261217.md`：与 ath12k 同簇；被冻结回执 `device/reports/artifacts/r125/P40-HOTSPOT-TEST/receipt.md:19`、`kernel/wifi-bt/reports/artifacts/r123/WIFI-P40-RESCUE/receipt.md:16` 及互引正文引用。
- `kernel/wifi-bt/reports/vk217-bt-peri-timeout-20261231.md`、`vk218-bt-peri-20261231.md`：两篇同簇且正文含到 artifacts/scripts/patches 的 Markdown 相对链接；`vk218` 被冻结构建结果 `kernel/build/reports/artifacts/daily-elden-20261231T050528Z/D01/result.md:6` 反向链接。
- `kernel/wifi-bt/reports/wcn-bot-v5-triage-20261215.md`：被冻结台账 `kernel/upstream/versions/bot-review-handled.tsv:231` 引用。

> 另：`kernel/build/reports/` 与 `kernel/upstream/reports/` 的共享锚点报告不在本批一级报告范围；`kernel/sensors/reports/iio-b34-*.md`、`kernel/display/reports/{gpu-old-account-audit,iris-kexec-quiesce,m8-krzysztof-r*}.md`、`kernel/audio/reports/aw88461-v2-sashiko-triage-20261221.md`、USB Held-C/A/DD 与 pstore/flash/B18 报告已于前几批迁入 `-next` 叶，本报告不重复登记。

## 4. 验证与逐步回滚

从本分支仓根、同一 Bash 会话顺序执行：

```sh
git diff --check a551c90b46978f7abaa04931fcc1642aee4e7d18 HEAD
python3 -B kernel/upstream/scripts/tests/test-kernel-layout.py
git diff --find-renames=20% --stat a551c90b46978f7abaa04931fcc1642aee4e7d18 HEAD
```

结果为 `git diff --check` 无输出、布局夹具 `6/6 OK`（合入 M4-B 边界回归后为 `9/9 OK`）、2 篇报告识别为改名且正文无差异；受影响文档与迁移 Markdown 的本地相对链接对照基线无新增断链（`vk216-downstream-review-20261231.md:58` 已改到新目标，迁移件自身无 Markdown 链接；冻结 M1 快照旧路径不计为活动断链）。

逐步回滚：

1. 单批整撤：`git revert --no-edit <本批提交>`，同时恢复 2 篇旧路径、1 处旧 href、`kernel/mainline-next/media/.gitkeep`，并撤销叶 README 与本报告；随后核对 `git diff --name-status a551c90b46978f7abaa04931fcc1642aee4e7d18 HEAD` 为空。
2. 若只撤其中一篇：先把 `vk216-downstream-review-20261231.md:58` 的 href 改回 `../../camera/reports/camss-v3-duplicate-20261218.md`，再把该篇 `git mv` 回 `kernel/camera/reports/`；若该叶因此变空，恢复 `.gitkeep` 并删除空 `reports/` 与叶 README；最后重跑上面的链接检查与夹具。两篇同簇，优先整簇回滚。
3. 回滚不触碰附件、补丁、脚本、任务板记录或冻结台账；若发现叶下有新增运行输入，停止回滚并先确认其归属。
