# 仓库清理 R3 lane c：旧报告归档与引用重写（2026-12-21）

> 依据：`.pi/plans/repo-cleanup-r3/PLAN.md`（lane c）、`device/reports/maintenance-pressure-next-20261221.md` §5.1 候选 1。
> 边界：只改 `*/reports/*.md`、`device/reports/README.md`、新建归档目录、本报告；零设备动作、零外发。

## 0. 结论（数字）

- **归档旧报告：102 篇 / 1,140,841 B**（文件名含日期 `< 2026-12-07` 的 `*/reports/*.md` 顶层报告；`git mv` 纯移动，归档文件字节不变）。
- **引用改写：35 篇活跃报告 / 62 行 / 63 处**（仅 `*/reports/*.md` 内、非归档件、非 `device/reports/README.md`）。
- **越界/未改待办：81 行**（reports 之外：drafts/patches/scripts/versions 等）＋ reports 内 2 个 `.tsv` 5 行；明细见 §4。
- **`device/reports/README.md` 总数校正：628 → 385**（归档后 `git ls-files 'device/reports/*.md' | wc -l` 实测）；其它 topic 无 `reports/README.md`（仅 device 一份）。
- **gate**：`REPO_ROOT=$PWD bash /home/xuqianhui/y700-elden/.pi/plans/repo-cleanup-r3/gate.sh --lane c` 退出码 0（见 §6）。

## 1. 归档清单（逐 topic）

归档根 = `<topic>/archive/2026-12-21-old-reports/`（各目录含 `MANIFEST.tsv`（orig_path/archive_path/bytes/sha256）、`README.md` 回滚说明、`.ignore`（同 `device/archive/.ignore` 形态：注释 + `*`））。

| topic | 篇数 | 字节 | 归档目录 |
|---|---:|---:|---|
| `atl` | 19 | 199118 | `atl/archive/2026-12-21-old-reports/` |
| `device` | 45 | 506556 | `device/archive/2026-12-21-old-reports/` |
| `droidloom` | 14 | 145096 | `droidloom/archive/2026-12-21-old-reports/` |
| `gaming` | 12 | 147325 | `gaming/archive/2026-12-21-old-reports/` |
| `kernel/dts` | 4 | 55022 | `kernel/dts/archive/2026-12-21-old-reports/` |
| `kernel/wifi-bt` | 6 | 63883 | `kernel/wifi-bt/archive/2026-12-21-old-reports/` |
| `phosh` | 2 | 23841 | `phosh/archive/2026-12-21-old-reports/` |
| **合计** | **102** | **1,140,841** | 7 个目录 |

- 原相对层级：源文件均在 `*/reports/` 顶层（无子目录），故归档保持平铺、无同名冲突；跨 topic 分目录存放。
- 未动：日期 `≥ 2026-12-07` 或文件名无日期的报告、各 `reports/README.md` 与汇总报告（含 `device/reports/maintenance-pressure-*`）。
- 归档目录同时落在各 topic 既有 `archive/.ignore`（`*`）与新建本目录 `.ignore` 覆盖下，默认检索跳过。

## 2. 引用重写

- 规则（只改活跃 `*/reports/*.md` 顶层报告，排除 `README.md`）：
  - `reports/<basename>` → `archive/2026-12-21-old-reports/<basename>`
  - 裸 `<basename>`（边界保护，非更长路径的一部分）→ `archive/2026-12-21-old-reports/<basename>`
  - 新路径沿用仓内既有 topic-root 相对写法（同 `archive/20261219-reports-old/<file>` 既有引用形态）。
- 统计：**35 文件 / 62 行 / 63 处**（`git diff --stat` = 35 files changed, 62 insertions(+), 62 deletions(-)）。
  - atl 7 文件 / 8 处；device 16 文件 / 26 处；droidloom 4 文件 / 9 处；gaming 3 文件 / 10 处；kernel/dts 3 文件 / 3 处；kernel/wifi-bt 1 文件 / 5 处；phosh 1 文件 / 2 处。
- **未改**（有意/越界）：
  - `device/reports/README.md`（113 行索引条目仍用旧文件名）：机器生成索引，本轮按任务只改总数 + 注记，不重写全文（见 §3）。
  - 归档件自身内部引用（56 件 / 99 行，含自指）：纯归档保持字节不变（manifest sha 可核），留作历史文本。

## 3. `*/reports/README.md` 校正

- 全仓仅 `device/reports/README.md` 一份 `*/reports/README.md`（其它 topic 无）。
- 第 7 行：`报告总数：628` → `报告总数：385（2026-12-21 实测 ...；文件名含日期 < 2026-12-07 的 45 篇旧报告已归档至 device/archive/2026-12-21-old-reports/，下表历史条目未重生成）`。
- 未重写分组表与条目列表（生成器 `scripts/reports-index.py` 已不在仓内，见前轮结论）；如需刷新分组表由父会话另派。

## 4. 待父会话处理（越界引用，未改）

以下引用指向已归档报告，但位于 lane c 边界外（reports 之外）或非 `.md`，本轮未动；建议父会话统一把 `reports/<name>` 改 `archive/2026-12-21-old-reports/<name>`（跨 topic 需带 topic 前缀）。

### 4.1 reports 之外（81 行）

| 位置 | 被引旧报告 |
|---|---|
| `atl/drafts/atl-upstream-20261206/02-libandroid-vk-null-handles/README.md:5` | `atl-vulkan-wsi-20261205.md` |
| `atl/drafts/atl-upstream-20261206/02-libandroid-vk-null-handles/README.md:18` | `atl-default-arch-20261205.md` |
| `atl/drafts/atl-upstream-20261206/README.md:59` | `atl-upstream-r36-20261206.md` |
| `atl/patches/atl-20261205-r22/README.md:17` | `atl-pthread-0xd8-20261205.md` |
| `atl/patches/atl-20261205/README.md:19` | `atl-native-wrap-20261205.md` |
| `atl/patches/atl-opensles-audio-20261205/01-atl-opensles-shim-r24.diff:18` | `atl-audio-r23-20261205.md` |
| `atl/patches/atl-opensles-audio-20261205/README.md:6` | `atl-audio-r24-20261205.md` |
| `atl/patches/atl-r25-20261205/README.md:3` | `atl-input-r25-20261205.md` |
| `atl/scripts/atl-audio-matrix.sh:10` | `atl-input-r25-20261205.md` |
| `atl/scripts/atl-audio-probe.sh:6` | `atl-capability-r22-20261205.md` |
| `atl/scripts/atl-audio-probe.sh:21` | `atl-audio-r23-20261205.md` |
| `atl/scripts/atl-opensles-install.sh:9` | `atl-opensles-standalone-20261205.md` |
| `atl/scripts/atl-opensles-install.sh:91` | `atl-opensles-standalone-20261205.md` |
| `atl/scripts/atl-opensles-shim.sh:9` | `atl-audio-r23-20261205.md` |
| `atl/scripts/atl-p0-build.sh:259` | `atl-opensles-r36-20261206.md` |
| `atl/scripts/atl-sandbox-matrix.sh:29` | `atl-native-wrap-20261205.md` |
| `atl/scripts/atl-sandbox.sh:650` | `atl-native-wrap-20261205.md` |
| `device/scripts/net-selfheal.sh:120` | `g1-39-tcp-mtu-probing-20261206.md` |
| `device/scripts/net-selfheal.sh:136` | `g1-39-tcp-mtu-probing-20261206.md` |
| `device/versions/feature-registry.tsv:52` | `atl-audio-r24-20261205.md` |
| `device/versions/out-artifacts.tsv:30` | `atl-opensles-20261205.md` |
| `device/versions/out-artifacts.tsv:31` | `atl-default-arch-20261205.md` |
| `device/versions/out-artifacts.tsv:32` | `limbus-appsealing-howto-20261205.md` |
| `device/versions/out-artifacts.tsv:33` | `atl-capability-r22-20261205.md` |
| `device/versions/out-artifacts.tsv:34` | `atl-audio-r24-20261205.md` |
| `device/versions/out-artifacts.tsv:35` | `atl-audio-matrix-r26-20261205.md` |
| `device/versions/out-artifacts.tsv:36` | `limbus-channels-r26-20261205.md` |
| `device/versions/out-artifacts.tsv:37` | `g1-39-tcp-mtu-probing-20261206.md` |
| `device/versions/out-artifacts.tsv:38` | `atl-opensles-real-r27-20261206.md` |
| `device/versions/out-artifacts.tsv:39` | `atl-opensles-real-r27-20261206.md` |
| `device/versions/out-artifacts.tsv:40` | `atl-opensles-real-r27-20261206.md` |
| `device/versions/out-artifacts.tsv:41` | `atl-opensles-real-r27-20261206.md` |
| `device/versions/out-artifacts.tsv:42` | `atl-gles-r28-20261206.md` |
| `device/versions/out-artifacts.tsv:43` | `droidloom-supervisor-repro-r29-20261206.md` |
| `device/versions/out-artifacts.tsv:44` | `limbus-singlekey-bootimage-r30-20261206.md` |
| `device/versions/out-artifacts.tsv:45` | `limbus-r36-localversion-ab-20261206.md` |
| `device/versions/out-artifacts.tsv:69` | `atl-p2-sandbox-20261205.md` |
| `device/versions/out-artifacts.tsv:71` | `limbus-t57-next-20261205.md` |
| `droidloom/patches/droidloom-single-key-bootimage-20261206/README.md:1` | `limbus-singlekey-bootimage-r30-20261206.md` |
| `droidloom/patches/droidloom-single-key-bootimage-20261206/README.md:14` | `limbus-singlekey-bootimage-r30-20261206.md` |
| `droidloom/patches/droidloom-single-key-build-flavor-20261205/README.md:1` | `limbus-keys3-20261205.md` |
| `droidloom/patches/droidloom-single-key-build-flavor-20261205/README.md:12` | `limbus-keys3-20261205.md` |
| `droidloom/patches/droidloom-single-key-fingerprint-brand-20261205/README.md:1` | `limbus-keys3-20261205.md` |
| `droidloom/patches/droidloom-single-key-fingerprint-brand-20261205/README.md:14` | `limbus-keys3-20261205.md` |
| `droidloom/patches/droidloom-single-key-product-device-20261205/README.md:1` | `limbus-keys3-20261205.md` |
| `droidloom/patches/droidloom-single-key-product-device-20261205/README.md:13` | `limbus-keys3-20261205.md` |
| `droidloom/patches/droidloom-single-key-product-name-20261205/README.md:1` | `limbus-single-key-20261205.md` |
| `droidloom/patches/droidloom-single-key-product-name-20261205/README.md:12` | `limbus-single-key-20261205.md` |
| `droidloom/scripts/droidloom-61-stage.sh:33` | `droidloom-61-device-20261205.md` |
| `droidloom/scripts/droidloom-61-upgrade.sh:354` | `droidloom-61-device-20261205.md` |
| `droidloom/scripts/droidloom-64-upgrade.sh:379` | `droidloom-61-device-20261205.md` |
| `droidloom/scripts/droidloom-66-upgrade.sh:388` | `droidloom-61-device-20261205.md` |
| `droidloom/scripts/droidloom-67-upgrade.sh:399` | `droidloom-61-device-20261205.md` |
| `gaming/patches/droidloom-appsealing-identity-20261205/RETIRED.md:1` | `limbus-appsealing-howto-20261205.md` |
| `kernel/camera/drafts/camss-drop-contiguous-20261113/README.md:9` | `bot-review-class-c-r37-20261206.md` |
| `kernel/camera/drafts/camss-icc-20261031/README.md:8` | `bot-review-class-c-r37-20261206.md` |
| `kernel/display/drafts/dispcc-reset-v2-20261113/README.md:126` | `bot-review-class-c-r37-20261206.md` |
| `kernel/dts/drafts/elden-dts-v10-delta-20261205/README.md:65` | `dts-delta-prep-20261205.md` |
| `kernel/dts/drafts/elden-dts-v13-20261209/README.md:49` | `n5-gmu-dt-20261205.md` |
| `kernel/dts/patches/dt-bt-fallback-20261208/README.md:29` | `t82-d07-prep-r36-20261206.md` |
| `kernel/dts/versions/dt-conformance-ledger.tsv:8` | `t82-d07-prep-r36-20261206.md` |
| `kernel/general/drafts/m3-4-2026-10-13/README.md:59` | `bot-review-class-c-r37-20261206.md` |
| `kernel/interconnect/drafts/m-gic-its-claim-20261024/README.md:5` | `bot-review-class-c-r37-20261206.md` |
| `kernel/power/drafts/wl2868c-driver-20261028/README.md:6` | `bot-review-class-c-r37-20261206.md` |
| `kernel/upstream/versions/bot-review-handled.tsv:118` | `wcn7861-reply-draft-r34-20261206.md` |
| `kernel/upstream/versions/bot-review-handled.tsv:121` | `wcn7861-reply-draft-r34-20261206.md` |
| `kernel/upstream/versions/bot-review-undelivered.tsv:5` | `bot-review-undelivered-r37-20261206.md` |
| `kernel/upstream/versions/mail-ledger-thresholds.tsv:26` | `bot-review-undelivered-r37-20261206.md` |
| `kernel/upstream/versions/mail-ledger-thresholds.tsv:27` | `bot-review-undelivered-r37-20261206.md` |
| `kernel/upstream/versions/mail-ledger-thresholds.tsv:31` | `mail-comm-close-r29-20261206.md` |
| `kernel/wifi-bt/drafts/wcn7861-bt-v2-20261205/SENT.md:46` | `wcn7861-bt-ci-20261205.md` |
| `kernel/wifi-bt/drafts/wcn7861-bt-v2-20261205/sashiko-reply.txt:61` | `wcn7861-baud-evidence-20261205.md` |
| `kernel/wifi-bt/drafts/wcn7861-bt-v4-20261206/GATES.md:28` | `wcn7861-reply-draft-r34-20261206.md` |
| `kernel/wifi-bt/drafts/wcn7861-bt-v4-20261206/README.md:6` | `wcn7861-reply-draft-r34-20261206.md` |
| `kernel/wifi-bt/drafts/wcn7861-bt-v4-20261206/README.md:23` | `wcn7861-reply-draft-r34-20261206.md` |
| `kernel/wifi-bt/drafts/wcn7861-bt-v4-20261206/README.md:24` | `comm-lane-r34-20261206.md` |
| `kernel/wifi-bt/drafts/wcn7861-bt-v4-20261206/SEND.sh:11` | `wcn7861-reply-draft-r34-20261206.md` |
| `kernel/wifi-bt/drafts/wcn7861-bt-v4-20261206/SENT.md:34` | `wcn7861-reply-draft-r34-20261206.md` |
| `kernel/wifi-bt/drafts/wcn7861-bt-v5-prep-20261208/SEND.sh:11` | `wcn7861-reply-draft-r34-20261206.md` |
| `phosh/drafts/phoc-im-keyboard-grab-2026-10-18/README.md:3` | `bot-review-class-c-r37-20261206.md` |
| `phosh/drafts/phoc-im-keyboard-grab-2026-10-18/README.md:142` | `bot-review-class-c-r37-20261206.md` |

### 4.2 `*/reports/*.tsv`（reports 内但非 `.md`，5 行）

| 位置 | 被引旧报告 |
|---|---|
| `device/reports/doc-drift4-20261208.tsv:2` | `mail-calendar-r38-20261206.md` |
| `device/reports/doc-drift4-20261208.tsv:13` | `upstream-status-20261205.md` |
| `device/reports/reorg-obsolete-20261208.tsv:9` | `r35-wcn7861-v4-prep-and-legacy-retire-20261206.md` |
| `device/reports/reorg-obsolete-20261208.tsv:52` | `upstream-status-20261205.md` |
| `device/reports/reorg-obsolete-20261208.tsv:55` | `d10-monitor-20261205-e.md` |

### 4.3 `device/reports/README.md` 索引条目（113 行）

- 旧报告条目仍在表中（`- \`<basename>\` — ...`）；随索引重生成统一处理。

## 5. 回滚

```bash
# 方式 A：整批回退本次提交
git revert <commit>

# 方式 B：按各归档目录 MANIFEST.tsv 逐件移回
#   for mp in */archive/2026-12-21-old-reports/MANIFEST.tsv; do ... done
#   每行 archive_path -> orig_path：mkdir -p "$(dirname orig_path)" && git mv archive_path orig_path
```

- 归档件 sha256 记录在各 `MANIFEST.tsv`，可用于回滚后校验字节一致。
- 引用改写随同一提交回退，无额外状态。

## 6. 验证

- 归档后：`git ls-files '*/reports/*.md' | ...` 顶层 `< 2026-12-07` 剩余 0；`device/reports/*.md` 计数 385。
- manifest：102 行 sha256 与归档件字节逐件一致（gate `c_manifest_verify` 覆盖）。
- gate 实跑见提交回报/本目录父会话汇总。
