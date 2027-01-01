# kernel 布局消费者切换复核（2027-01-01 UTC）

**待合入 0 笔，保留 2 笔。结论：可切换，当前 main 已默认使用新规则，勿重复拣选。** 三个消费者与布局夹具在审查尖端和 main 上 4/4 同内容、同模式；隔离撤回再重放，整树 ID 也回到原值。当前树实测旧→现：系列 96→174，日志 33→65，init 挂钩命中 7/10→7/10。**这不批准迁移投递材料或解冻报告。**

## 1. 合并决策与提交身份

仅取本地 Git 对象，不 fetch。固定 **M** = `refs/heads/main` @ `14c0d70383cf6d3664686b4b664ca7637a9a8f5c`（本地 `github/main` 同点），**R** = `refs/remotes/github/review/kernel-layout-migration-20261231` @ `6fd873d69351f94801902aebe589ce21342e538b`。源仓为浅仓，但本次需要的祖先链和原候选对象均可达。

- `merge-base M R = R`，`rev-list --left-right --count M...R = 56 0`，`git cherry -v M R` 无输出。M 的第一父链经 `0dc5999e13` 回到 R；该合并的两父依次是 R 和当时主线 `81ef521347`，不能从提交标题的合并方向推断今天主线缺件。
- R→M 在 [drift](../scripts/upstream-blob-drift.sh#L69)、[rate](../scripts/send/rate.py#L312)、[init](../../../distro/scripts/check-init.sh#L105)、[布局夹具](../scripts/tests/test-kernel-layout.py) 上 `git diff --exit-code` 为 0，blob 依次为 `b4d9bef6f5 / 6ed94ecea2 / aa3d882175 / 35a1aaa31e`，与 `48e0d87bd4` 一致。相对 `8256fed42a^` 才是 4 文件 +250/−31，限定四件的 `diff --check` 无输出。扩大到整个 upstream/scripts，R→M 仅新增 [日用直链夹具](../scripts/tests/test-daily-next-links.py)（`df351cb2ea` 新增，`fba9374742` 更新）；不能用 R 覆盖 M。

| 提交 | 与 M、R 的关系 | 处理 |
|---|---|---|
| `541860898e` | 两者的祖先 | 保留初始 4 项夹具的历史，不单拣 |
| `8256fed42a` | 两者的祖先，稳定 patch-id `f838b08a5579…` | 保留三处发现改动与 6 项夹具 |
| `5908a1f125` | 非两者祖先；单笔 cherry 对 M 为 `-`，patch-id 同上，四件 diff 空 | [原候选](kernel-layout-consumers-20261231.md)，不同父提交，勿再拣 |
| `48e0d87bd4` | 两者的祖先，稳定 patch-id `37e1559dc520…` | 保留根规范化、平铺系列名、inode 去重和 9 项夹具 |
| `6fe6acd168` | 非两者祖先；单笔 cherry 对 M 为 `-`，patch-id 同上，且同父同树 | [原边界修订](kernel-layout-consumer-audit-20261231.md)，勿再拣 |

**当前切换命令：无。** 在独立 clone 的干净 M 上试 `git cherry-pick -n 8256fed42a`，返回 1，`send/rate.py`、`tests/test-kernel-layout.py` 两处 `CONFLICT (content)`；恢复 M 后单试 `git cherry-pick -n 48e0d87bd4` 返回 0、索引差为空。这是重复施加第一版与后续修订的冲突，不是 R 合入 M 的冲突。建议集成时只更新[活动迁移顺序](../../README.md#L34)及[收尾段](../../README.md#L38)的现态说明，保留[历史收尾口径](kernel-layout-closeout-20261231.md#L75)，不依其“主分支尚未合入”重放。

## 2. 同一 M 数据集，只换消费者

在独立临时 clone 保留 M 的输入，按逆序撤回两笔得到旧脚本，再按原序重放。只读调用布局夹具的 `drift_discovery`、drift 的 `series_roots` 和 rate 的 `discover_logs`、`events_from_log`；从 `missing_hook=0` 到 `[ "$missing_hook" ...` 截取 init 第 4 节，给输出函数加 OK/WARN 标签。逐路径比集合，不读真实发信账，不把可解析数当拟入账数。重放结果与原 M 逐项相等。

| 观测 | 旧 → M | 正反例与边界 |
|---|---:|---|
| 默认根 / 系列 | 16→37 / 96→174 | +21 根、+78 系列，删除均 0。浅层 `kernel/audio/drafts/audioreach-topology-99-rework-20261226` 两边均命中；[pstore B2](../../reliability-next/pstore/README.md#L8) 仅 M 命中，为唯一合格 `-next` 系列。AW99706 根只有回复文本，不计系列。 |
| 日志 / 可解析 | 33→65 / 29→59 | +18 深层草稿日志、+14 gate（device 9、kernel 5），删除 0；原 33 份的解析与否及系列、时间、件数、首 ID 无差异。跳过 4→6，新两份仍是 tester 回复和 250 后接全角括号。真实 `-next` 日志 0，深层 gate 由夹具验证。 |
| 挂钩 | 10→10，命中 7→7 | 逐行一致（device 1、kernel 6）。`net-up.sh`、`time-sync.sh`、`start-desktop.sh` 在 hostnet/phosh 有实现但超出搜索域，仍 warn；不判安装。合成例确认 device 短路、kernel 浅深同名并列、归档不收。 |

与[上轮逐路径表](kernel-layout-consumer-audit-20261231.md)的新增列表做集合差：原 77 个系列、31 份日志全部还在，各仅多 1 个：`d27254bcfe` 的 `pstore-b2-20270101` 和 `fe60fe51a9` 的 `elden-dts-boot-draft-20261216-sent-20261231T010714Z.txt`。前者说明回退会漏掉真实输入。新增系列中仍有 13 个二级构件目录（含 `parts`、`series`、`logs`、`hold` 等），发现不等于在投。

**额外深度反例。** 在临时夹具的每个系列下放 `0001.patch` 与 `logs/sent-20270101T000000Z.txt`（夹具 `sent_log()`）。默认系列和日志均只命中 `kernel/audio/drafts/legacy`、`kernel/reliability-next/flash/drafts/leaf`；均不收 `kernel/audio/archive/drafts/saved`、`kernel/reliability-next/flash/drafts/a/b/c`、`kernel/reliability-next/flash/camera/drafts/extra`。仅显式指定最后一项的 drafts 根时 drift 输出该项且不再输出前两项。故 `kernel/*/*/drafts` 下只认 1–2 层，不能照搬 [flash 跨子系统目录](../../reliability-next/flash/README.md)再多套一层；`SERIES_ROOTS` 是整体替换，不会同步扩展 rate 或 init。

## 3. 后续迁移约束

- [G7](../scripts/send/preflight.sh#L626) 按显式 `--series` 检查，不自动扫描这 174 项。[G8](../scripts/send/preflight.sh#L657) 的 dry-run 与随后 `--check` 是两个进程，[后者另读账](../scripts/send/rate.py#L729)，未把拟增事件并入判定。[日志解析](../scripts/send/rate.py#L262)要求行首 `Result: 250` 后接空白或行尾，回填按系列和首个 Message-ID 去重（无 ID 时退到文件名），物理文件按设备号与 inode 去重。[gate 单笔记账](../scripts/send/gate.sh#L482)显式传系列名，也受成功行解析影响。发现更多日志不代表实际频率判定已覆盖。
- **approve 单独验收。** [approval 选系列](../scripts/send/approval.sh#L120)按目录 basename 取 NAME，[批准和状态](../scripts/send/approval.sh#L546)按 NAME 查行，再按第 9 列原路径复算[内容指纹](../scripts/send/approval.sh#L181)。174 个目录中有 40 种重复 basename（涉及 88 项，例如 dwc3 的 dts、usb 同名 v17），不是 40 条真实冲突。迁前须核对系列唯一性、原件路径、SEND.conf 与指纹、申请单和回执；移走原件可使旧路径复算失败，不沿用批准，不改历史账。未执行 approve 或投递。
- [冻结清单](kernel-layout-closeout-20261231.md#L53)的 60 条路径均在；同口径 M 有 **69** 篇（新增 audio 1、usb 8），旧路径有 2 篇正文变化（sensors 的 route-plan、usb 的 H2-C1），并非 60 个 blob 都未变。26 叶（已填/占位）由 14/12 变为 18/8，仍仅占位的是 daily 的 acceptance、boot、usb-power、wireless，mainline 的 baseline、board、wireless，reliability 的 watchdog。发现切换不使其自动成为构建输入。

## 4. 隔离重放和回滚

两次独立临时 clone，均为本地文件协议、稀疏检出，测试临时账在独立 TMPDIR。原 M 与重放后五条命令均 rc=0。第一轮原始摘要：

~~~text
M:       Ran 9 tests in 0.280s / OK; Ran 8 tests in 0.019s / OK
old:     Ran 4 tests in 0.084s / OK
old + M tests: Ran 9 tests in 0.111s / FAILED (failures=8) / rc=1
8256:    Ran 6 tests in 0.122s / OK
8256 + M tests: Ran 9 tests in 0.210s / FAILED (failures=2, errors=1) / rc=1
replay:  Ran 9 tests in 0.286s / OK; Ran 8 tests in 0.016s / OK
daily-next：5 叶，11 篇唯一直链，4 叶占位，13 个原位文件
PASS=47 FAIL=0
bash -n upstream-blob-drift.sh: rc=0; bash -n check-init.sh: rc=0
replay=3f78cd6c3d4d98582aac3f571985f4f306113f8c
~~~

仅保留第一笔时，现夹具的平铺 mail、硬链接断言失败，符号链接根报 ENV-FAIL。两笔缺一不可。完整逆撤顺序是 `git revert -n 48e0d87bd4 8256fed42a`（限另建干净评审副本，非当前操作建议）；四件与 `8256fed42a^` 一致，旧夹具 4/4 只说明回到了旧口径。撤回前先处理 B2 等深层依赖，若出现其他文件变动或冲突则中止，不撤整次合并，不回写账、报告或 RUN。下方重放仅用于**已撤回两笔**的临时副本，最终索引树等于 M，工作区与索引差均空。

### 复跑（仓根 Bash）

原候选 SHA 需在本地对象库中；先核验来源，第二段只在临时 clone 改动。第二轮按下列流程复跑，数值为 `174 65 59 → 96 33 29 → 174 65 59`。

~~~bash
M=14c0d70383cf6d3664686b4b664ca7637a9a8f5c
R=6fd873d69351f94801902aebe589ce21342e538b
git merge-base "$M" "$R"
git rev-list --left-right --count "$M...$R"
git cherry -v "$M" "$R"
for c in 8256fed42a 5908a1f125 48e0d87bd4 6fe6acd168; do
  for h in "$M" "$R"; do
    if git merge-base --is-ancestor "$c" "$h"; then echo "$c in $h"; else echo "$c outside $h"; fi
  done
  git cherry -v "$M" "$c" "$c^"
  git show "$c" | git patch-id --stable
done
git diff --name-status "$R" "$M" -- distro/scripts/check-init.sh kernel/upstream/scripts/
git diff --name-status "$R" "$M" -- ':(glob)kernel/*/reports/*.md' ':!kernel/build/' ':!kernel/upstream/'
~~~

~~~bash
(
set -eu -o pipefail
M=14c0d70383cf6d3664686b4b664ca7637a9a8f5c
T=$(mktemp -d); trap 'rm -rf -- "$T"' EXIT
export TMPDIR="$T" GIT_ALLOW_PROTOCOL=file GIT_NO_LAZY_FETCH=1 GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
unset SERIES_ROOTS
git clone -qn --no-tags --single-branch --branch main "$PWD" "$T/w"
cd "$T/w"
u=kernel/upstream/scripts; f=$u/tests/test-kernel-layout.py
git sparse-checkout set --no-cone --stdin <<'PATHS'
/distro/scripts/check-init.sh
/distro/initramfs/init
/device/scripts/*.sh
/kernel/*/scripts/*.sh
/kernel/*/*/scripts/*.sh
/kernel/upstream/scripts/tests/test-*.py
/kernel/upstream/scripts/send/rate.py
/kernel/daily-next/*/README.md
/kernel/daily-next/*/reports/*.md
/kernel/*/reports/*.md
/*/drafts/
/kernel/*/drafts/
/kernel/*/*/drafts/
/*/archive/topics/patches-upstream/*/logs/sent-*.txt
/kernel/*/archive/topics/patches-upstream/*/logs/sent-*.txt
/device/out/mail-*/logs/sent-*.txt
/device/out/mail-*/sent-*.txt
/device/reports/artifacts/send-gate/logs/*-sent-*.txt
/kernel/*/reports/artifacts/send-gate/logs/*-sent-*.txt
/kernel/*/*/reports/artifacts/send-gate/logs/*-sent-*.txt
!/kernel/cache/
PATHS
git checkout -q --detach "$M"
check() {
  python3 -B "$f"
  python3 -B "$u/tests/test-daily-next-links.py"
  python3 -B "$u/send/rate.py" --self-test | tail -1
  bash -n "$u/upstream-blob-drift.sh"
  bash -n distro/scripts/check-init.sh
}
probe() {
  python3 -B - "$f" <<'PY'
import runpy, sys
from pathlib import Path
t = runpy.run_path(sys.argv[1]); r = t['load_rate'](); root = Path.cwd()
s = t['drift_discovery'](root); logs = r.discover_logs(root)
print(len(s), len(logs), sum(r.events_from_log(p) is not None for p in logs))
print(sorted(x for x in s if '-next/' in x or x.endswith('/audioreach-topology-99-rework-20261226')))
PY
}
check; probe
git revert -n 48e0d87bd4 8256fed42a
python3 -B "$f"
git restore --source="$M" --worktree -- "$f"
probe
rc=0; python3 -B "$f" >"$T/red" 2>&1 || rc=$?
test "$rc" = 1; grep -Fx 'FAILED (failures=8)' "$T/red"
git restore --worktree -- "$f"
git cherry-pick -n 8256fed42a
python3 -B "$f"
git cherry-pick -n 48e0d87bd4
check; probe
git diff --exit-code; git diff --cached --exit-code "$M"
test "$(git write-tree)" = "$(git rev-parse "$M^{tree}")"; git write-tree
)
~~~

**未证实：** 远端实时引用、未跟踪运行件、实际全量联网漂移、跨系列硬链接归属、仓外软链、无 Message-ID 的移路径幂等、真实账回填和投递结果、initramfs 重建与设备 overlay。仅宿主离线，未上机、未部署。
