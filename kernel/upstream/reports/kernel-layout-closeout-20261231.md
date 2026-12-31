# kernel 布局迁移阶段收尾盘点（2026-12-31 UTC）

**从基线 `c24fd58d7a9e98134ecfaf270754e318dce01f99` 到审查基线 `0dd4d87bc7278371d233d59eac822ad12fc3c364`（本报告与 README/wave 修订落在其后的独立分支提交）：共迁移 27 篇一级报告到 14 个已填目标叶，另新增 2 篇叶内报告与 9 篇叶 README；26 个目标叶中 12 个仍只有 `.gitkeep` 占位；剩余 60 篇一级报告全部保留原位冻结（59 篇 c24 基线 + 1 篇基线后新增的 vk218 报告）。** `kernel/build/`、`kernel/upstream/` 共享锚点未迁，普通 `patches/`、`drafts/`、`scripts/`、证据与历史台账未整目录搬运；消费者候选规则未切换。本阶段只做离线盘点与文档一致性修正，未上机、构建、联网、发信或改主工作区。

## 1. 总体数字与批次拆分

一级报告口径：`kernel/<topic>/reports/*.md`（恰好一层，`topic` 不含 `daily-next`、`reliability-next`、`mainline-next`、`build`、`upstream`）。

- c24 基线：86 篇一级报告，26 个目标叶全部空占位。
- 基线后新增：`kernel/wifi-bt/reports/vk218-bt-peri-20261231.md`（1 篇，随 `28db689f0d` 入库，未纳入 M1 盘点）。
- 阶段内迁出：27 篇一级报告（86 − 27 + 1 = 60 篇剩余）。
- 当前目标叶：14 个已填、12 个只有 `.gitkeep`；目标叶 `reports/` 下一级报告共 29 篇 = 27 篇迁入 + 2 篇叶内新增。

| 批次/提交 | 迁出一级报告 | 目的地（叶） | 同批非报告随迁 → 后续状态 |
|---|---:|---|---|
| B18 `1f2d80d65b` | 0 | `reliability-next/flash` | 6 件 B18 补丁/README 迁入（camera/dts 补丁 4、thermal 补丁 README 2），新增叶内报告 `b18-patch-check-20261231.md` 与叶 README |
| pstore `98a5b22826` | 3 | `reliability-next/pstore` | 5 件复核草稿、8 件复核证据迁入，新增叶内报告 `layout-m2-20261231.md` 与叶 README |
| A0 `c0470a98d1` | 1 | `daily-next/platform` | 移除该叶 `.gitkeep` |
| A1 `433ff47a78` | 1 | `daily-next/platform` | 叶已填，无占位可去 |
| B1 `22c71f2710` | 1 | `reliability-next/usb-recovery` | 移除该叶 `.gitkeep` |
| C1 `6f67b7f6a4` | 1 | `mainline-next/backports` | 移除该叶 `.gitkeep` |
| 第二批 `44c72caa63` / `83079ded8f` / `b683c4e803` | 8 | `daily-next/audio-haptics`(1)、`daily-next/suspend`(1)、`reliability-next/board-power`(1)、`mainline-next/usb`(2)、`reliability-next/usb-recovery`(3) | 新增 `usb-recovery` 叶 README，移除 4 个叶 `.gitkeep` |
| 第三批 `1b15727bf7` | 10 | `daily-next/platform`(5 追加)、`daily-next/display-input`(1)、`mainline-next/display-input`(2)、`mainline-next/audio`(1)、`reliability-next/iris-shutdown`(1) | 新增 5 篇叶 README，移除 4 个叶 `.gitkeep` |
| 第四批 `4ec9e886cc` | 2 | `mainline-next/media`(2) | 新增叶 README，移除该叶 `.gitkeep` |
| **合计** | **27** | 14 个叶 | 迁入非报告 19 件（B18 6 + pstore 13）；移除 `.gitkeep` 14 个；新增叶 README 9 篇、叶内报告 2 篇 |

合计核对：27 篇迁出 = B18/pstore/A0/A1/B1/C1 的 7 篇 + 第二批 8 篇 + 第三批 10 篇 + 第四批 2 篇；目标叶报告 29 = 27 迁入 + 2 新增。

### 1.1 已填的 14 个目标叶

| 目标叶 | 一级报告（迁入/新增） | 叶 README | 其他已入库原件 |
|---|---:|---:|---|
| `daily-next/audio-haptics` | 1/0 | 0 | 无 |
| `daily-next/display-input` | 1/0 | 1 | 无 |
| `daily-next/platform` | 7/0 | 1 | 无 |
| `daily-next/suspend` | 1/0 | 0 | 无 |
| `mainline-next/audio` | 1/0 | 1 | 无 |
| `mainline-next/backports` | 1/0 | 0 | 无 |
| `mainline-next/display-input` | 2/0 | 1 | 无 |
| `mainline-next/media` | 2/0 | 1 | 无 |
| `mainline-next/usb` | 2/0 | 0 | 无 |
| `reliability-next/board-power` | 1/0 | 0 | 无 |
| `reliability-next/flash` | 0/1 | 1 | B18 补丁/README 6 件 |
| `reliability-next/iris-shutdown` | 1/0 | 1 | 无 |
| `reliability-next/pstore` | 3/1 | 1 | 5 件草稿 + 8 件证据 |
| `reliability-next/usb-recovery` | 4/0 | 1 | 无 |
| **合计** | **27/2** | **9** | **19 件** |

### 1.2 仅有 `.gitkeep` 的 12 个空占位叶

`daily-next/{acceptance,boot,media,usb-power,wireless}`、`mainline-next/{baseline,board,wireless}`、`reliability-next/{charge-limit,cpu-opp,gpu-thermal,watchdog}`。均未写入任何运行输入、假内容或额外文件；后续填充须先过外部调用/冻结依赖复核。

## 2. 剩余 60 篇冻结一级报告

按主题分布：audio 8、camera 2、display 1、dts 2、power 1、sensors 20、usb 19、wifi-bt 7，合计 **60**。其中 59 篇来自 c24 基线，1 篇为基线后新增的 `kernel/wifi-bt/reports/vk218-bt-peri-20261231.md`。

冻结依据（与第四批逐项登记一致）：

1. **任务板运行记录引用**：被 done/new/todo/cancelled 任务按旧目录或旧 basename 引用，签收内容不改。
2. **脚本/打包配方/pitfalls/代码字面量引用**：如 `device/scripts/`、`kernel/*/scripts/`、`distro/packaging/`、补丁头注释、`sources.tsv` 等按原路径取件。
3. **冻结台账/回执/签收哈希/历史证据**：`kernel/upstream/versions/*.tsv`、签收 RUN、回执和 artifacts 哈希按原路径取证。
4. **活动跨主题 Markdown 入链或同簇互引**：按完整报告簇保留，避免拆簇后中间态断链。
5. **报告自身相对链接或基线缺件**：如 `dwc3-v19-h2-c1-a1-ignore-serial-20261230.md` 基线缺少 `ram-dmesg.log` 且被 `stacks.md` 链接；`vk217`/`vk218` 报告含到 artifacts/scripts/patches 的相对链接并被构建结果反链。

第四批报告 §3.3 标题原写“5 篇”但实际列出 4 篇（8+2+4+20+19+7=60），本收尾提交已改为“4 篇”；第二批“剩余 74 篇”与当时基线/实际 72 篇矛盾，已改为“72 篇（71 篇 c24 基线 + vk218）”。其余历史快照（第一批盘点报告及其 TSV、冻结台账、签收记录）不改写。

## 3. 未迁的 patches / drafts / scripts / 证据 / 共享锚点

- **未整目录搬运**：除 §1 表中的两处例外（B18 6 件补丁/README、pstore 5 件草稿 + 8 件证据），其余 `kernel/<topic>/patches/`、`drafts/`、`scripts/`、`reports/artifacts/`、`reference/`、`versions/`、`pitfalls/` 与历史归档全部留在原路径；`-next` 只承载已登记的目标叶结构。
- **共享锚点未动**：`kernel/build/`（构建脚本、配置、RUN 与签收）与 `kernel/upstream/`（发信工具、回执、冻结台账与共享报告）仍为共享锚点，不随主题迁移；`kernel/general/patches/current-tree`、本地缓存和源码软链不参加本轮迁移。
- **迁移目的地不是新搜索路径**：下游脚本、草稿发现、发信日志发现和 init 挂钩在候选规则合入前仍按旧层级读取；占位叶未写入运行输入。

## 4. 消费者候选边界与未证实项

- **候选规则未切换默认**：草稿发现、发信日志发现、init 挂钩查找的候选分别在 `migrate/kernel-consumers-20261231`（`5908a1f125`）与审核分支 `migrate/kernel-consumers-audit-20261231`（修复 `6fe6acd168`，集成提交 `8256fed42a`），主线默认规则仍按旧层级。
- **逐路径数量边界**：系列根 15→35；草稿系列 96→173（+77/-0）；发信日志 33→64（+31/-0），可解析事件 29→58（+29），新规则跳过 6 份（新增 2 份分别为无 `Result: 250` 的 tester 回复日志与 `Result: 250（…）` 全角注记日志）；init 实际仓 10 个挂钩新旧解析一致，7 命中/3 缺件（6 kernel + 1 device；缺件实现位于 hostnet/phosh 不在扫描范围）。
- **M1 的深层根 19 与候选的 20 不矛盾**：M1 基线 c24 时 `kernel/*/*/drafts` 为 19 根；pstore 迁移新增 `kernel/reliability-next/pstore/drafts` 成为第 20 根，但该根下无 `.patch`/`BASELINE.tsv` 合格系列，故合格深层系列仍为 77（候选总系列 +77）。
- **已知未证实项**（沿用消费者候选/边界复核报告）：未跑 `upstream-blob-drift.sh --check` 全量网络取件；未跑 `rate.py --backfill --write`；未重建 initramfs 或 `CHECK_INIT_DEEP=1`；未验证嵌套 `parts/series/logs/hold/deferred/superseded/patch/listener-resilience` 目录是否应在业务上排除；未验证跨系列硬链接发现顺序与仓外符号链接语义；`Result: 250（…）` 严格边界是否需识别注释后缀未定；未在真机/构建链路验证未来新增目录和迁移后的实际重放。
- **离线测试演进**：布局夹具从第二批 4/4 扩到候选 6/6，再经 M4-B 边界回归到最终 **9/9 OK**；第三批报告已补最终口径，候选报告保留其提交时 6/6 的历史快照。

## 5. 最终验证命令与结果

在本分支仓根执行：

```sh
git diff --check 0dd4d87bc7278371d233d59eac822ad12fc3c364 HEAD
python3 -B kernel/upstream/scripts/tests/test-kernel-layout.py
python3 -B kernel/upstream/scripts/send/rate.py --self-test
bash -n kernel/upstream/scripts/upstream-blob-drift.sh
bash -n distro/scripts/check-init.sh
```

期望结果：`git diff --check` 无输出；布局夹具 `Ran 9 tests ... OK`；rate 自测 `PASS=47 FAIL=0`；两条 `bash -n` 通过。说明：对整条 `c24..HEAD` 跑 `git diff --check` 会报 `kernel/build/reports/artifacts/daily-elden-20261231T050528Z/H00/source.tsv` 的既有行尾空白（属基线后 vk218 历史证据、非本阶段改动），本阶段不修改该历史证据。

数字复核（只读 Git 对象，可在任意干净工作树执行）：

```sh
python3 -B - <<'PY'
import subprocess
base = 'c24fd58d7a9e98134ecfaf270754e318dce01f99'
head = 'HEAD'
def ls(rev, path):
    return subprocess.check_output(['git','ls-tree','-r','--name-only',rev,'--',path], text=True).splitlines()
def top(rev):
    return {p for p in ls(rev,'kernel')
            if p.endswith('.md') and p.count('/')==3 and p.split('/')[2]=='reports'
            and p.split('/')[1] not in ('build','upstream')}
b, h = top(base), top(head)
leaves = {p.split('/')[1]+'/'+p.split('/')[2] for p in ls(head,'kernel')
          if p.startswith(('kernel/daily-next/','kernel/reliability-next/','kernel/mainline-next/')) and p.count('/')>=3}
leaf_reports = {p for p in ls(head,'kernel')
          if p.startswith(('kernel/daily-next/','kernel/reliability-next/','kernel/mainline-next/'))
          and p.endswith('.md') and p.count('/')==4 and p.split('/')[3]=='reports'}
leaf_readme = {p for p in ls(head,'kernel')
          if p.startswith(('kernel/daily-next/','kernel/reliability-next/','kernel/mainline-next/'))
          and p.count('/')==3 and p.endswith('/README.md')}
moved = {p for p in leaf_reports if p.split('/')[-1] in {q.split('/')[-1] for q in b}}
filled = {l for l in leaves if any(p.startswith('kernel/'+l+'/') and not p.endswith('.gitkeep') for p in ls(head,'kernel'))}
print('base_top', len(b), 'head_top', len(h), 'moved', len(moved), 'added', len(h-b))
print('leaves', len(leaves), 'filled', len(filled), 'empty', len(leaves-filled))
print('leaf_reports', len(leaf_reports), 'leaf_readme', len(leaf_readme))
assert (len(b), len(h), len(moved), len(h-b)) == (86, 60, 27, 1)
assert (len(leaves), len(filled)) == (26, 14)
assert len(leaf_reports) == 29 and len(leaf_readme) == 9
PY
```

本分支当前实测：`base_top=86 head_top=60 moved=27 added=1`、`leaves=26 filled=14 empty=12`、`leaf_reports=29 leaf_readme=9`；`git diff --check 0dd4d87bc7 HEAD` 无输出；`test-kernel-layout.py` 为 `Ran 9 tests ... OK`；`rate.py --self-test` 为 `PASS=47 FAIL=0`。

## 6. 后续维护与回滚入口

- **索引/进度**：[kernel/README.md](../../README.md) 的路线表与迁移状态段为活入口；各已填叶的 `README.md` 记录旧路径→新路径和未迁项（9 篇）。
- **冻结快照只读**：[第一批盘点](kernel-layout-migration-deps-20261231.md)及 `artifacts/kernel-layout-migration-deps-20261231/*.tsv`、发信/版本台账与历史签收是历史证据，不因后续分类变化重写。
- **按批回滚**：按仓库提交反向 `git revert`，先撤第四批 `4ec9e886cc`，再撤第三批 `1b15727bf7`，再按子簇撤第二批 `b683c4e803`→`83079ded8f`→`44c72caa63`，最后撤首批 `6f67b7f6a4`/`22c71f2710`/`433ff47a78`/`c0470a98d1` 与 pstore/B18 `98a5b22826`/`1f2d80d65b`；每批回撤同步恢复旧路径、旧 href 和叶 `.gitkeep`，并重跑上面的数字核对、`git diff --check` 与 9 项夹具。禁止全树 reset 或触碰任务板/冻结台账。
- **消费者候选回滚**：`git revert 6fe6acd168`（审核修复）或撤销 `8256fed42a`/`5908a1f125`（候选规则+夹具），消费者默认行为不受本迁移分支影响；任何切换必须另案评审并保留正反例。
- **后续迁移停线**：新增迁移前先重扫任务板、脚本/配方字面量、冻结台账和活动 Markdown 入链；遇依赖则原位保留并登记映射，不写占位叶运行输入，不改冻结 RUN/签收/台账。
