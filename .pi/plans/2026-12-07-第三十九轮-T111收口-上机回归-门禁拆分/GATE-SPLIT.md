# GATE-SPLIT — 第三十九轮门禁拆分与自证

日期：2026-12-07　范围：**只**拆本轮 `<round-dir>/gate.sh`（单体 → `gates/` + 薄调度器），零外发、不碰设备、不 `git add`/`git commit`。
`<round-dir>` = `.pi/plans/2026-12-07-第三十九轮-T111收口-上机回归-门禁拆分`

拆分后形态（由 `scripts/round-gate-split.sh --write` 机械生成）：

| 文件 | 角色 | 字节 |
| --- | --- | --- |
| `gate.monolith.sh` | 原单体，逐字保留（`mv` 而来，mtime/大小不变：7561 B、06:08） | 7561 |
| `gates/_common.sh` | 共享库：`REPO` / `RC` / `fail|ok|skip` / `LANES` / `SERIES` / `lane_a|b|c` | 7271 |
| `gates/{a,b,c}.sh` | 单 lane 入口：source `_common.sh` → `lane_<x>` → `exit $RC` | 214 ×3 |
| `gate.sh` | 薄调度器：`--lane <x>` / `--all` / `--list` / `--help`，rc 契约 0/1/2 | 891 |

Lane 判据**一字未改**：`diff -u gate.monolith.sh gates/_common.sh` 只有三类差异 ——
① 顶部两行生成标记；② `REPO=` 行（换成 `${BASH_SOURCE[0]}` 且路径注释改为「上四级」，因为 `gates/` 比 `<slug>/` 深一级）；
③ 切掉的 `SEL=()`..`esac` 选段与 `for l in "${SEL[@]}"` 派发尾（连同其一行的分节注释留着，无害）。
`lane_a/lane_b/lane_c` 函数体逐字节相同。

---

## 步骤 1：`scripts/round-gate-split.sh selftest`（离线自检）

```
$ bash scripts/round-gate-split.sh selftest
  ok   正常拆分 rc=0
  ok   生成 gates/_common.sh
  ok   生成 gates/a.sh
  ok   生成 gates/b.sh
  ok   保留 gate.monolith.sh
  ok   生成薄 gate.sh
  ok   gate.sh --list 出 2 条
  ok   gates/a.sh rc=0
  ok   gates/a.sh rc == mono --lane a rc
  ok   --check 通过
  ok   二次 --write 被拒（rc=1）
  ok   二次 --write 未改原件
  ok   空门拆分 rc=0
  ok   空门 gates/a.sh rc=1
  ok   空门 mono --lane a 也 rc=1
  ok   缺 lane 入口 --check 失败
  ok   桩文件拆分 rc=0
  ok   桩文件 gates/a.sh rc=1
  ok   桩文件 mono --lane a 也 rc=1
  ok   缺参 ⇒ rc=2
== round-gate-split selftest 20/20 PASS ==
RC=0
```

**rc=0，20/20 PASS。** 结论：拆分器自身的「拆成功 / 空门必红 / 缺入口必红 / 幂等 / 用法错=2」五类契约在临时目录里全绿，可以在真目录上动手（自检全程不碰 `.pi/plans`）。

## 步骤 2：`--write`（就地拆分）

```
$ bash scripts/round-gate-split.sh --write .pi/plans/2026-12-07-第三十九轮-T111收口-上机回归-门禁拆分
[round-gate-split] 拆分 .pi/plans/2026-12-07-第三十九轮-T111收口-上机回归-门禁拆分
  - gates/_common.sh（共享库）
  - gates/a.sh
  - gates/b.sh
  - gates/c.sh
  - gate.sh（薄调度器，--lane/--all/--list）
  - gate.monolith.sh（原件保留，回归对照）
RC=0
```

**rc=0。** 结论：三条 lane 各得一个可执行入口（`-rwxrwxr-x`），单体原样落到 `gate.monolith.sh`（7561 B / mtime 06:08 与拆分前 `gate.sh` 完全一致 ⇒ 确为逐字搬运）。

## 步骤 3：`--check`（形态 + 无 drift）

```
$ bash scripts/round-gate-split.sh --check .pi/plans/2026-12-07-第三十九轮-T111收口-上机回归-门禁拆分
[round-gate-split] OK 已拆形态（lanes: a b c；入口 3 个）
RC=0
```

**rc=0。** 结论：`LANES="a b c"` 与实际入口数 3 相等，每入口都 source `_common` 且调用对应 `lane_<x>`，`_common.sh` 里确有 `lane_a/lane_b/lane_c` 定义，`gate.sh` 内无 lane 函数定义、`_common.sh` 无残留派发尾。

## 步骤 4：`gate.sh --list`

```
$ bash .pi/plans/2026-12-07-第三十九轮-T111收口-上机回归-门禁拆分/gate.sh --list
a
b
c
RC=0
```

**rc=0。** 结论：`--list` 逐行 `a`/`b`/`c`，与 `LANES` 同序，无多余行。

## 步骤 5：`gate.sh --all`（三条 lane 全绿）

```
$ time bash .pi/plans/2026-12-07-第三十九轮-T111收口-上机回归-门禁拆分/gate.sh --all
== lane a: T111 收口（bot-review 全树 rc=2 → 0）==
  ok:   A1 报告 reports/t111-close-r39-20261207.md 含「未核 0」「未投递 24」读数
  ok:   A1 v4l2-compliance-iris-20261127 候选 MID 全部为真形态（total=6 bad=0 []）
  ok:   S1 全树 --offline：小结：71 个目标，未核 0，未投递 24（自述没投过，不计入未核），机器人结论 126 条（未处理 0：High 0 / Medium 0 / Low 0）
  ok:   X 阴性对照：写回占位串 ⇒ rc=2 且有「未核」（判据有判别力）
== gate rc=0 ==
== lane b: 上机回归（device-regression + G1-39 持久化读数）==
  ok:   A1 scripts/device-regression.sh 语法过（bash -n）
  ok:   A1 旧形态已消失（先判存在再量字节）
  ok:   S1 报告 reports/device-regression-r39-20261207.md 含全部真跑读数（5/5 模式命中）
  ok:   S2 --selftest rc=0（FAIL/SKIP 两条分支可判别）
  ok:   X 上机证据：out/device-regression/20261207-060720/grab.png（100078 B > 20000）
== gate rc=0 ==
== lane c: 门禁拆分与自证 ==
  ok:   A1 round-gate-split --check rc=0
  ok:   A2 入口齐 + --list = a b c
  ok:   S1 非法 lane ⇒ rc=2
  ok:   S1 --help ⇒ rc=0
  ok:   X 阴性对照：删 gates/b.sh ⇒ --check rc=1（有判别力）
== gate rc=0 ==
== gate rc=0 ==

real	0m5.760s
RC=0
```

**rc=0，14 条判据全 ok（lane a 4 条、lane b 5 条、lane c 5 条），零 FAIL/SKIP。** 结论：拆完的调度器把三条 lane 依次跑通并聚合 rc=0；lane a 的真跑读数（未核 0 / 未投递 24 / 71 个目标）与 lane b 的上机证据（100078 B 截图）都在，说明不是「拆分后判据被绕过」。

## 步骤 6：阴性对照（门必须会红）

```
$ T=$(mktemp -d); cp -a <round-dir> "$T/r"; rm -f "$T/r/gates/b.sh"
$ bash scripts/round-gate-split.sh --check "$T/r"
  缺: gates/b.sh 可执行入口
grep: <tmp>/r/gates/b.sh: 没有那个文件或目录
  缺: gates/b.sh source _common
grep: <tmp>/r/gates/b.sh: 没有那个文件或目录
  缺: gates/b.sh 调用 lane_b
RC=1
```
（对照后用 `rm -rf "$T"` 删除，已确认不存在）

**rc=1。** 结论：拿掉一条 lane 入口，`--check` 立刻变红并指名缺哪条 ⇒ 该校验有判别力，不是恒绿橡皮图章。（注：本轮 `lane_c` 自己也带了同型对照，步骤 5 里那条 `删 gates/b.sh ⇒ --check rc=1` 即同一命题的现场版；步骤 6 是独立复现。）

## 步骤 7：静态一致性（只读）

```
$ bash -n gate.sh gate.monolith.sh gates/_common.sh gates/a.sh gates/b.sh gates/c.sh
RC=0

$ grep -c '^lane_[abc]()' gates/_common.sh
3
$ grep -n '^lane_[abc]()' gates/_common.sh
18:lane_a() {
65:lane_b() {
97:lane_c() {
```

**rc=0 / 计数=3。** 结论：六个文件语法全过；`_common.sh` 恰好定义三条 lane 函数，没有多定义也没漏定义。

---

## 发现（未修，供父代理裁决）

`gate.monolith.sh` 第 5 行的 `REPO=$(cd "$(dirname "$0")/../../../.." && pwd)` **多上一层**：单体在 `.pi/plans/<slug>/`，上三级才是仓根，实测解析成 `/home/xuqianhui`（不是 `/home/xuqianhui/y700-elden`）。后果是拆分**前**的单体门本来就跑不绿：

```
$ bash <round-dir>/gate.sh --lane c        # 拆分前（现在等价于 gate.monolith.sh --lane c）
  FAIL: A1 拆分形态不合规 → /tmp/gate39-lane-c-check.log
  FAIL: A2 gates/a.sh 缺失或不可执行
  FAIL: A2 gates/b.sh 缺失或不可执行
  FAIL: A2 gates/c.sh 缺失或不可执行
  FAIL: A2 gate.sh --list = 「」（期望「a b c」）
  FAIL: S1 非法 lane ⇒ rc=127（期望 2）
  FAIL: S1 --help ⇒ rc=127（期望 0）
  ok:   X 阴性对照：删 gates/b.sh ⇒ --check rc=127（有判别力）
== gate rc=1 ==
```

`rc=127` = `$REPO/.pi/plans/.../gate.sh` 不存在，根因就是上面那行。

- **拆分后的形态不受影响**：`gates/_common.sh` 里已改成 `$(dirname "${BASH_SOURCE[0]}")/../../../..`（`gates/` 深一级 ⇒ 上四级正确），实测仓根解析正确，步骤 5 全绿。
- **`gate.monolith.sh` 因此不是等价的回归对照**（它在 `--lane c` 上必红）。按本轮边界「只做拆分、不改判据内容、不信机械生成的形态」，我没有手改它；修法是一行：把该行 `../../../..` 改成 `../../..`。要不要修、由父代理决定。

## 改动文件清单（全部在 `<round-dir>/` 内）

1. `gate.monolith.sh`（新增＝原 `gate.sh` 逐字搬运）
2. `gates/_common.sh`（新增，共享库）
3. `gates/a.sh`、`gates/b.sh`、`gates/c.sh`（新增，三条 lane 入口）
4. `gate.sh`（改写＝薄调度器）
5. `GATE-SPLIT.md`（本文件）

仓库其它文件零改动：`git status --porcelain -- <round-dir>/` 只输出该目录一条 `??`；`git diff --cached` 里唯一的条目是本轮之前就存在的 `R100 patches/upstream/v4l2-compliance-iris-20261127/logs/send-v2-iris-colorspace.log -> sent-20261128-083737.log`（非本次产生，本次没有 `git add`）。

---

## 父代理复核用命令

```bash
cd /home/xuqianhui/y700-elden
D=.pi/plans/2026-12-07-第三十九轮-T111收口-上机回归-门禁拆分

# 1) 拆分器自检（期望 rc=0，末行 20/20 PASS）
bash scripts/round-gate-split.sh selftest; echo "step1 rc=$?"

# 2) 只读复核已拆形态（期望 rc=0；二次 --write 会被拒，属正常）
bash scripts/round-gate-split.sh --check "$D"; echo "step2 rc=$?"

# 3) 调度器清单（期望逐行 a b c，rc=0）
bash "$D/gate.sh" --list; echo "step3 rc=$?"

# 4) 三条 lane 全跑（期望 rc=0，14 条 ok；约 6 s）
bash "$D/gate.sh" --all; echo "step4 rc=$?"

# 5) 单 lane 复跑（按需）
bash "$D/gates/a.sh"; echo "lane-a rc=$?"
bash "$D/gates/b.sh"; echo "lane-b rc=$?"
bash "$D/gates/c.sh"; echo "lane-c rc=$?"

# 6) 阴性对照（期望 rc=1）
T=$(mktemp -d); cp -a "$D" "$T/r"; rm -f "$T/r/gates/b.sh"
bash scripts/round-gate-split.sh --check "$T/r"; echo "neg rc=$?"
rm -rf "$T"

# 7) 静态一致性（期望 rc=0 与 3）
bash -n "$D/gate.sh" "$D/gate.monolith.sh" "$D/gates/_common.sh" \
        "$D/gates/a.sh" "$D/gates/b.sh" "$D/gates/c.sh"; echo "syntax rc=$?"
grep -c '^lane_[abc]()' "$D/gates/_common.sh"

# 8) 工作面卫生（应为空；不应有本次产生的新 staged 条目）
git status --porcelain -- "$D"
git diff --cached --name-status
```
