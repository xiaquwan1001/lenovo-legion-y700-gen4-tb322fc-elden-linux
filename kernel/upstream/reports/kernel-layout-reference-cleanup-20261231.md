# kernel 布局 M5-B：活动文档旧路径残留收尾清理（2026-12-31 UTC）

**27 篇已迁报告在基线树中共有 48 个文件、188 行文件名/旧目录通配命中；本轮只改其中 15 个活动文档的旧路径引用（另在 `kernel/README.md` 加 1 条收尾链接），冻结历史、映射表和逐字历史记录全部保留。** 基线为 `review/kernel-layout-migration-20261231@0dd4d87bc7278371d233d59eac822ad12fc3c364`（`c24fd58d7a9e98134ecfaf270754e318dce01f99` 至基线的迁移结果）。未改主工作区、未 push、未上机、未构建、未联网、未发信；瓶颈/未证实项见 §5。

## 1. 范围、检索与分类判据

- **被盘点对象**：`c24fd58d7a..0dd4d87bc7` 中从 `kernel/*/reports/` 迁入 `kernel/{daily-next,mainline-next,reliability-next}/.../reports/` 的 27 篇报告（完整对应见 §2），以旧路径的 **basename 字面量** 及 **旧目录通配符** 在全部跟踪文本中检索；排除 `kernel/cache/`、`device/out/`、未跟踪文件及历史提交快照中的旧路径（只读当前基线树的跟踪文件）。
- **检索命令**：`git grep -n -I -F`（27 个 basename 逐条 `-e`）得 47 文件 187 行；另按旧目录通配 `kernel/sensors/reports/iio-b34-*.md` 补到 `kernel/sensors/reports/d22-closure-20261221.md:27` 1 行，共 **48 文件 188 行**。命中包含反引号行内路径、正文路径、Markdown 相对链接、TSV/代码与历史字段。
- **改的判据**：明确属于仍需维护的活动索引/使用说明/活动报告，且该旧路径已迁走、更新后目标可在当前树解析；只改路径字面量，不改正文结论、行号锚点、冻结哈希或历史记录。
- **不改的判据**：冻结历史快照与证据（首批 M1 报告及 TSV、wave 批次审计报告、归档决定、artifacts/receipt、历史 SENT）、映射表左列的旧路径（箭头本身是旧→新对应表）、逐字历史字段（`manualNotes`）、仍有效的新路径/未迁原件路径及纯 basename 引用。

## 2. 旧路径到新路径对应表（27 篇）

| 旧路径 | 新路径 |
|---|---|
| `kernel/audio/reports/audio-path-verdict-mute-fix-20261227.md` | `kernel/daily-next/audio-haptics/reports/audio-path-verdict-mute-fix-20261227.md` |
| `kernel/display/reports/gpu-old-account-audit-20261227.md` | `kernel/daily-next/display-input/reports/gpu-old-account-audit-20261227.md` |
| `kernel/sensors/reports/iio-b34-audit-active-trigger-20261221.md` | `kernel/daily-next/platform/reports/iio-b34-audit-active-trigger-20261221.md` |
| `kernel/sensors/reports/iio-b34-device-run-20261221.md` | `kernel/daily-next/platform/reports/iio-b34-device-run-20261221.md` |
| `kernel/sensors/reports/iio-b34-e2-e3-20261221.md` | `kernel/daily-next/platform/reports/iio-b34-e2-e3-20261221.md` |
| `kernel/sensors/reports/iio-b34-evidence-plan-20261221.md` | `kernel/daily-next/platform/reports/iio-b34-evidence-plan-20261221.md` |
| `kernel/sensors/reports/iio-b34-failed-state-20261221.md` | `kernel/daily-next/platform/reports/iio-b34-failed-state-20261221.md` |
| `kernel/sensors/reports/iio-b34-fix-analysis-20261221.md` | `kernel/daily-next/platform/reports/iio-b34-fix-analysis-20261221.md` |
| `kernel/sensors/reports/iio-b34-history-research-20261221.md` | `kernel/daily-next/platform/reports/iio-b34-history-research-20261221.md` |
| `kernel/power/reports/suspend-fail-20261218.md` | `kernel/daily-next/suspend/reports/suspend-fail-20261218.md` |
| `kernel/audio/reports/aw88461-v2-sashiko-triage-20261221.md` | `kernel/mainline-next/audio/reports/aw88461-v2-sashiko-triage-20261221.md` |
| `kernel/general/reports/mmap-ra-v2-20261230.md` | `kernel/mainline-next/backports/reports/mmap-ra-v2-20261230.md` |
| `kernel/display/reports/m8-krzysztof-r108-20261215.md` | `kernel/mainline-next/display-input/reports/m8-krzysztof-r108-20261215.md` |
| `kernel/display/reports/m8-krzysztof-r114-20261216.md` | `kernel/mainline-next/display-input/reports/m8-krzysztof-r114-20261216.md` |
| `kernel/camera/reports/camss-v3-1of1-20261215.md` | `kernel/mainline-next/media/reports/camss-v3-1of1-20261215.md` |
| `kernel/camera/reports/camss-v3-duplicate-20261218.md` | `kernel/mainline-next/media/reports/camss-v3-duplicate-20261218.md` |
| `kernel/usb/reports/dwc3-v19-h2-dd-interface-20261229.md` | `kernel/mainline-next/usb/reports/dwc3-v19-h2-dd-interface-20261229.md` |
| `kernel/usb/reports/dwc3-v19-h2-dd-model-20261229.md` | `kernel/mainline-next/usb/reports/dwc3-v19-h2-dd-model-20261229.md` |
| `kernel/power/reports/wl2868c-input-rails-20261216.md` | `kernel/reliability-next/board-power/reports/wl2868c-input-rails-20261216.md` |
| `kernel/display/reports/iris-kexec-quiesce-20261227.md` | `kernel/reliability-next/iris-shutdown/reports/iris-kexec-quiesce-20261227.md` |
| `kernel/general/reports/pstore-ram-initrd-overlap-v2-sashiko-triage-20261230.md` | `kernel/reliability-next/pstore/reports/pstore-ram-initrd-overlap-v2-sashiko-triage-20261230.md` |
| `kernel/general/reports/vk213-pstore-guard-20261226.md` | `kernel/reliability-next/pstore/reports/vk213-pstore-guard-20261226.md` |
| `kernel/general/reports/vk214-pstore-v3-20261230.md` | `kernel/reliability-next/pstore/reports/vk214-pstore-v3-20261230.md` |
| `kernel/usb/reports/dwc3-v19-h2-dd-model-20261230.md` | `kernel/reliability-next/usb-recovery/reports/dwc3-v19-h2-dd-model-20261230.md` |
| `kernel/usb/reports/dwc3-v19-h2-held-a-20261229.md` | `kernel/reliability-next/usb-recovery/reports/dwc3-v19-h2-held-a-20261229.md` |
| `kernel/usb/reports/dwc3-v19-h2-held-c-20261229.md` | `kernel/reliability-next/usb-recovery/reports/dwc3-v19-h2-held-c-20261229.md` |
| `kernel/usb/reports/dwc3-v19-h2-single-20261229.md` | `kernel/reliability-next/usb-recovery/reports/dwc3-v19-h2-single-20261229.md` |

## 3. 逐文件命中与改/不改分类

### 3.1 已更新（15 个活动文档 + `kernel/README.md` 收尾链接）

| 文件 | 基线命中行 | 处理与理由 |
|---|---|---|
| `kernel/aw88461/audio/drafts/aw88461-v3-20261221/PLAN.md` | 16 | 改：活动备料计划引用 moved 分诊报告，旧 `kernel/audio/reports/` → `kernel/mainline-next/audio/reports/` |
| `kernel/aw88461/audio/drafts/aw88461-v3-20261221/README.md` | 9、72 | 改：活动 v3 说明引用同一 moved 分诊报告 |
| `kernel/camss/camera/drafts/camss-20261209/README.md` | 6 | 改：活动草稿说明的旧相对 `reports/camss-v3-duplicate-20261218.md` → `kernel/mainline-next/media/reports/...` |
| `kernel/display/patches/local/iris-kexec-quiesce-20261227/README.md` | 14 | 改：活动补丁 README 的旧 `kernel/display/reports/iris-kexec-quiesce-20261227.md` → `kernel/reliability-next/iris-shutdown/reports/...` |
| `kernel/m8-mdss/display/drafts/m8-mdss-v8-20261213/README.md` | 9 | 改：活动备料 README 的旧 `reports/m8-krzysztof-r108-20261215.md` → `kernel/mainline-next/display-input/reports/...` |
| `kernel/sensors/patches/iio-sensor-proxy-20261128-v2/README.md` | 24 | 改：活动补丁 README 的相对 `../../reports/iio-b34-fix-analysis-20261221.md` 已断，改为 `../../../daily-next/platform/reports/...` |
| `kernel/sensors/reports/d22-closure-20261221.md` | 27（旧目录通配补充命中） | 改：活动报告里的 `kernel/sensors/reports/iio-b34-*.md` 改指 `kernel/daily-next/platform/reports/iio-b34-*.md` |
| `kernel/daily-next/platform/reports/iio-b34-failed-state-20261221.md` | 4 | 改：活动 B34 报告的旧关联路径 `kernel/sensors/reports/iio-b34-evidence-plan-20261221.md` → 新叶 |
| `kernel/daily-next/platform/reports/iio-b34-fix-analysis-20261221.md` | 5（通配）、202 | 改：活动报告输入通配与本文件自称旧路径 → 新叶；结论/哈希不动 |
| `kernel/daily-next/platform/reports/iio-b34-history-research-20261221.md` | 19、20、155、236 | 改 19/20/155 的旧报告引用为新叶；**不改 236 行 `manualNotes` 逐字历史记录**（见 §3.2） |
| `sensors-userspace/drafts/iio-sensor-proxy/INDEX.md` | 42、43 | 改：活动 INDEX 的两条 `kernel/sensors/reports/iio-b34-*.md` → `kernel/daily-next/platform/reports/...` |
| `sensors-userspace/reports/iio-437-441-libssc-background-20261224.md` | 5（通配）、32、40、42、159；66、70、130 仅 basename | 改 5/32/40/42/159 的旧路径与旧通配 → 新叶；66/70/130 是纯 basename 非旧路径字面量，保留 |
| `sensors-userspace/reports/iio-claim-release-25s-20261224.md` | 65 仅 basename；159 旧通配 | 改 159 的 `kernel/sensors/reports/iio-b34-*` → 新叶；65 纯 basename 保留 |
| `sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md` | 18 | 改：旧 `kernel/sensors/reports/iio-b34-history-research-20261221.md` → 新叶 |
| `sensors-userspace/reports/libssc-sample-rate-research-20261224.md` | 87、128 | 改：两处旧路径及行号锚点 `:10,66-68` 一并保留，只换目录为新叶 |
| `kernel/README.md` | 20 命中为既有新链接；本轮新增第 38 行 | 新增独立段落链接本清理报告（收尾链接）；未改既有迁移/收尾状态段落，避免与 M5-A 同段并写 |

### 3.2 未改（冻结历史、映射或有效路径）

| 文件 | 基线命中行 | 不改理由 |
|---|---|---|
| `kernel/upstream/reports/artifacts/kernel-layout-migration-deps-20261231/batches.tsv` | 2–5 | 首批 M1 冻结 TSV 台账（固定基线快照），不重写 |
| `.../links.tsv` | 2–24 | 同上（逐链接旧/新 href 审计原件） |
| `.../paths.tsv` | 3、4、6–8、106、112、840、841、1079、1080、1082、1083、1480–1482、1755、1758、1810–1814、1829、2050、2126、2127、2129、2131、2150 | 同上（全树路径快照含旧路径） |
| `.../references.tsv` | 319、347、352、356、360、362、363、386、387、389、390、401–419 | 同上（引用索引冻结原件） |
| `kernel/upstream/reports/kernel-layout-migration-deps-20261231.md` | 13–16 | 首批 M1 历史盘点报告，固定基线快照；旧路径是审计对象 |
| `kernel/upstream/reports/kernel-layout-wave3-20261231.md` | 11–20、28–32、34 | 第三批历史迁移报告；表格左列记录旧路径、右列是新路径，属迁移记录 |
| `kernel/upstream/reports/kernel-layout-wave4-20261231.md` | 11、12、22、84、101 | 第四批历史迁移报告，同上 |
| `device/archive/2026-12-25-decisions/human-decisions-20261215.md` | 44 | 归档决定记录，不重写历史决策 |
| `device/reports/artifacts/review-r108/receipt.md` | 13 | 冻结 artifacts/receipt 证据 |
| `kernel/display/reports/artifacts/r108/MDSS-KRZK/receipt.md` | 15 | 冻结 artifacts/receipt 证据 |
| `kernel/camss/camera/drafts/camss-20261209/SENT.md` | 8 | 历史 SENT 投递记录，保留原始相对路径 |
| `kernel/daily-next/display-input/README.md` | 5 | 叶 README 左列旧路径是旧→新映射表，非失效引用 |
| `kernel/daily-next/platform/README.md` | 7–13 | 同上（7 条旧→新映射） |
| `kernel/mainline-next/audio/README.md` | 5 | 同上（映射表） |
| `kernel/mainline-next/display-input/README.md` | 5、6 | 同上（映射表） |
| `kernel/mainline-next/media/README.md` | 7、8 | 同上（映射表） |
| `kernel/reliability-next/iris-shutdown/README.md` | 5 | 同上（映射表） |
| `kernel/daily-next/platform/reports/iio-b34-history-research-20261221.md` | 236 | `manualNotes` 是运行记录逐字字段（含原绝对路径），属历史原件；保留不改 |
| `kernel/mainline-next/audio/reports/aw88461-v2-sashiko-triage-20261221.md` | 251 | 指向的 `kernel/audio/reports/aw88461-v2-review-verify-20261212.md` 未迁、原件仍有效 |
| `kernel/build/reports/vk214-daily-gap-20261230.md` | 7、13、19 | 已是第四/三批更新后的新相对链接，目标均可解析 |
| `kernel/display/drafts/iris-shutdown-b2-20261231/README.md` | 109 | 已是新相对链接 |
| `kernel/mainline-next/usb/reports/dwc3-v19-h2-dd-interface-20261229.md` | 40、81 | 已是新相对链接（含指向 12-30 DD 模型） |
| `kernel/mainline-next/usb/reports/dwc3-v19-h2-dd-model-20261229.md` | 31 | 已是新相对链接 |
| `kernel/reliability-next/pstore/README.md` | 7、8 | 已是新相对链接 |
| `kernel/reliability-next/pstore/drafts/pstore-review-b1-20261231/README.md` | 10、51 | 相对链接已解析到新 pstore 位置；另引 `general/reports/artifacts` 等未迁原件仍存在 |
| `kernel/reliability-next/pstore/reports/artifacts/vk214-pstore-v3-prep-20261230/summary.md` | 33 | 已是新相对链接 |
| `kernel/reliability-next/pstore/reports/layout-m2-20261231.md` | 5 | 已是新相对链接 |
| `kernel/reliability-next/pstore/reports/pstore-ram-initrd-overlap-v2-sashiko-triage-20261230.md` | 110、118 | 已是新相对链接 |
| `kernel/reliability-next/usb-recovery/README.md` | 7–10、12 | 已是新相对链接；Held-B 旧路径是原位保留项 |
| `kernel/reliability-next/usb-recovery/reports/dwc3-v19-h2-dd-model-20261230.md` | 37 | 已是新相对链接；另指未迁 `usb/reports/dwc3-v19-h2-c1-20261229.md` 有效 |
| `kernel/reliability-next/usb-recovery/reports/dwc3-v19-h2-held-a-20261229.md` | 3、30 | 报告内相对链接已是新叶或未迁 artifacts（原位有效） |
| `kernel/reliability-next/usb-recovery/reports/dwc3-v19-h2-single-20261229.md` | 9、42 | 同上（新叶链接 + 未迁 artifacts 原位有效） |
| `kernel/upstream/reports/vk216-downstream-review-20261231.md` | 24、54、58、63 | 已是新相对链接 |
| `kernel/usb/reports/dwc3-v19-h2-held-b-20261229.md` | 5 | 原位保留件，链接已指新叶 |
| `sensors-userspace/reports/iio-437-441-libssc-background-20261224.md` | 66、70、130 | 纯 basename 引用（无旧目录前缀），文件名未变，保留 |
| `sensors-userspace/reports/iio-claim-release-25s-20261224.md` | 65 | 纯 basename 引用，保留 |
| `kernel/daily-next/platform/reports/iio-b34-history-research-20261221.md` / `iio-b34-fix-analysis-20261221.md` | 5/232、4 等目录描述 | `kernel/sensors/reports/` 目录本身仍存在（存放未迁报告），不是失效文件路径；仅迁入件的旧文件/通配路径按 §3.1 改 |

## 4. 不确定/停手登记

本轮无因无法判断是否冻结而停手未改的命中；所有命中均按下列三类落盘：①活动文档明确改（§3.1）；②冻结快照/SENT/归档/receipt/逐字历史字段保留（§3.2）；③叶 README 的旧→新映射表保留。边界件 `kernel/camss/camera/drafts/camss-20261209/SENT.md`（历史 SENT）与 `iio-b34-history-research` 的 `manualNotes` 明确按冻结/逐字历史处理，未改。

## 5. 验证与结果

在独立 worktree `device/wt/kernel-layout-refs-20261231`、分支 `migrate/kernel-layout-refs-20261231` 从仓根执行：

```sh
git diff --check
python3 -B kernel/upstream/scripts/tests/test-kernel-layout.py
python3 -B - <<'PY'  # 本批变更文档的 Markdown 相对链接均解析；改后显式新路径均存在
import re, subprocess, pathlib
changed=set(subprocess.run(['git','diff','--name-only','HEAD'],capture_output=True,text=True).stdout.split())
for f in sorted(changed):
    p=pathlib.Path(f)
    for m in re.finditer(r'\[[^\]]*\]\(([^)]+)\)', p.read_text()):
        t=m.group(1).split('#')[0]
        if not t or '://' in t or t.startswith('mailto:'): continue
        assert (p.parent/t).resolve().exists(), (f,t)
for t in [
    'kernel/mainline-next/audio/reports/aw88461-v2-sashiko-triage-20261221.md',
    'kernel/mainline-next/media/reports/camss-v3-duplicate-20261218.md',
    'kernel/mainline-next/display-input/reports/m8-krzysztof-r108-20261215.md',
    'kernel/reliability-next/iris-shutdown/reports/iris-kexec-quiesce-20261227.md',
    'kernel/daily-next/platform/reports/iio-b34-history-research-20261221.md',
    'kernel/daily-next/platform/reports/iio-b34-fix-analysis-20261221.md',
    'kernel/daily-next/platform/reports/iio-b34-evidence-plan-20261221.md',
    'kernel/upstream/reports/kernel-layout-reference-cleanup-20261231.md',
]:
    assert pathlib.Path(t).exists(), t
print('changed-doc markdown links and explicit new paths OK')
PY
```

结果：`git diff --check` 无输出（rc=0）；布局夹具 `Ran 9 tests ... OK`（9/9）；本批变更文档的 Markdown 相对链接均解析（含 `kernel/README.md` 指向本报告的链接），列出的新路径全部存在。对旧路径做定向残留检索后，剩余命中只在 §3.2 的冻结快照/映射左列/逐字 `manualNotes`/历史 SENT/receipt 与未迁原件路径，无活动文档旧路径残留。

**未证实/边界**：本批只做文本路径与离线夹具，不验证任何内核、设备、构建或发信行为；历史报告中的实验数字与结论未改写，也不构成任何行为的重新验证。M5-B 报告与 `kernel/README.md` 新增段落若在整合时与 M5-A 的收尾状态修改相邻，按整合流程处理文本冲突，不重写本报告审计结论。
