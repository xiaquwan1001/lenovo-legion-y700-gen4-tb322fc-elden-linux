# 门禁拆分工具化报告（2026-12-05，第十五轮 lane c）

> 需求原话：「一个子代理用于拆分门禁」。范围 = **轮次 gate.sh**（`.pi/plans/<slug>/gate.sh`），
> 不是 `scripts/check-doctor.sh`（2026-11-05 已拆完），也不是 05-vk 分档。
> 产物：`scripts/round-gate-split.sh`（新工具）、`scripts/round-new.sh`（生成器改为直接产 split 形态）、本报告。

## 1. 为什么要拆（拆分前 / before）

每轮 `gate.sh` 是单体：一个文件里塞全局变量、`fail/ok/skip`、所有判据助手、所有 `lane_<x>` 函数，
再加一个 `for l in "${SEL[@]}"; do "lane_$l"; done` 派发尾。第十四轮实测：**268 行、7 条 lane**
（a–g），7 条 lane 的逻辑、助手、X 阴性对照全挤在同一文件。后果：

- 改一条 lane 要在整坨里定位，`git diff` 噪声大，code review 无法只看单条 lane。
- 并行复核时 `gate.sh --lane b` 与 `gate.sh --lane c` 跑的是同一个文件，文件级不可分。
- 派发轮次一多，样板无法固化成稳定形态，每轮手工维护。

拆分产出稳定形态后，**每条 lane 一个独立入口文件**，共享库只有一份。

## 2. 拆分后的结构（gates/）

对 `<round-dir>`（默认 `.pi/plans/<slug>`）：

```
<round-dir>/gate.monolith.sh   原单体逐字保留（回归对照；不参与日常判据）
<round-dir>/gates/_common.sh   共享库：变量 + fail/ok/skip + 判据助手 + 各 lane_<x> 函数
                               （逐字搬，仅把 REPO 的路径深度重算一层：gates/ 比原 gate.sh 深一级）
<round-dir>/gates/<lane>.sh    每条 lane 一个可执行入口：source _common.sh 后调用 lane_<x>
<round-dir>/gate.sh            薄调度器：--lane <x> | --all | --list（退出码 0/1/2 契约不变）
```

`gates/` 在 `.pi/plans/<slug>/gates` ⇒ 仓根 = 上四级；`_common.sh` 用
`$(dirname "${BASH_SOURCE[0]}")/../../../..` 自算仓根，因此**任意 cwd** 下 `bash gates/a.sh` 都能跑
（工具 selftest 与第十四轮临时副本回归都在 `/home/xuqianhui/y700-elden` 之外/之内混跑验证）。

### 与单体对比（第十四轮实测读数）

| 项 | 原单体 | 拆分后 |
|---|---|---|
| 文件数（*.sh） | 1 | 10（1 薄 gate + 1 _common + 7 入口 + 1 monolith） |
| 行数 | 268 | monolith 268 / _common 258 / 每入口 8 / 薄 gate 23（合计 337，含重复样板） |
| 单 lane 可编辑面 | 整文件 268 行 | `gates/<x>.sh` 8 行入口 + `_common.sh` 内 1 个 `lane_<x>` 函数 |
| `--lane b` 墙钟 | 139 s | 136 s（同一条 lane 函数，调度开销可忽略） |
| `--lane c` 墙钟 | 264 s | 265 s（同上） |
| 派发尾 | 单体末尾 for 循环 | 薄 gate.sh 的 for 循环（统一入口，单点维护） |

**墙钟说明（诚实）**：单体 `--lane X` 本来就只跑一条 lane 函数，所以拆分**不带来运行时间收益**
（b/c 两条 lane 的长耗时来自 bot-review-check 全扫与 key-migration 审计，不是派发）。拆分收益在
**编辑/复核面**（单文件定位、单入口可执行、共享逻辑单点）与**工具化**（生成器直接产稳定形态）。

## 3. 第十四轮 7 条 lane 拆分前后 rc 一致性表

做法：`cp -a` 第十四轮目录到临时副本 `.pi/plans/.regress-c-*`（历史件只读），
`scripts/round-gate-split.sh --write` 拆分，逐条对比 `gate.monolith.sh --lane X` 与 `gates/X.sh` 的退出码。
b/c 两条含网络/设备抖动，gate 内置「不一致重跑一次」；本表为单次实测。

| lane | mono rc | split rc | 一致 | mono 墙钟 | split 墙钟 |
|---|---|---|---|---|---|
| a | 0 | 0 | ✓ | 0 s | 1 s |
| b | 0 | 0 | ✓ | 139 s | 136 s |
| c | 0 | 0 | ✓ | 264 s | 265 s |
| d | 0 | 0 | ✓ | 0 s | 0 s |
| e | 0 | 0 | ✓ | 0 s | 0 s |
| f | 0 | 0 | ✓ | 0 s | 0 s |
| g | 0 | 0 | ✓ | 1 s | 0 s |

结论：**7/7 lane 拆分前后 rc 完全一致**；`gate.sh --list` 出 7 条；`--check` 报
`OK 已拆形态（lanes: a b c d e f g；入口 7 个）`。

## 4. 阴性对照（反作弊：门必须会红）

1. **判据改恒真 ⇒ 拆后仍红 / 原门仍红**：把第十四轮 lane e 的 `e_check()` 改成
   `e_check() { return 0; local f=$1 …}`（判据恒真），同时改 `gate.monolith.sh` 与 `gates/_common.sh`。
   结果：`gate.monolith.sh --lane e` rc=**1**、`gates/e.sh` rc=**1**，失败行
   `FAIL: X1 缺 D33 的桩报告竟判绿`。即判据被做假后，X 反作弊仍把门判红——拆前拆后一致。
2. **桩文件必红**：工具 `selftest` 造一个「报告只有 `stub`、缺证据字」的桩文件，拆后
   `gates/a.sh` rc=1，且与 `gate.monolith.sh --lane a` rc 相等（见 selftest「桩文件…」3 条断言）。
3. **空门必红**：未填判据的 `lane_a(){ fail "未填写判据"; }` 拆后 `gates/a.sh` rc=1。
4. **缺 lane 入口必红**：删掉 `gates/b.sh` 后 `--check` rc=1（drift 检出）。

## 5. 工具与生成器

### scripts/round-gate-split.sh（新）

- `--write <round-dir>`：就地拆分；已拆过（有 `gate.monolith.sh` 或 `gates/`）**拒绝二次套壳**，幂等。
- `--check <round-dir>`：只读校验「已拆形态 + 每 lane 有入口 + 无 drift」（入口数 == LANES 数、
  每入口 source `_common` 且调用 `lane_<x>`、`_common` 内定义该函数、薄 gate 不内嵌 lane 函数、
  `_common` 无派发尾）。
- `selftest`：离线（mktemp 临时目录，**绝不碰 `.pi/plans`**），覆盖 正常拆分 / 幂等拒绝 /
  空门必红 / 缺 lane 入口必红 / 桩文件必红 / 用法错。本机 **20/20 PASS，rc=0**。

### scripts/round-new.sh（改）

新生成的轮次**直接产 split 形态**：`gates/_common.sh` + `gates/<lane>.sh` + 薄 `gate.sh`；
`_common.sh` 里的 lane 函数仍是 `fail "…未填写判据（模板占位）"` 占位 ⇒ **未填判据仍然恒红**。
`selftest` 新增分文件断言（`gates/_common.sh`、逐 lane 入口可执行、入口引用 `_common`、
薄 gate 不内嵌 lane 函数、`--list` 出 N 条、`gates/a.sh` 空门判红），原有断言全部保留不退化。
本机 **26/26 PASS，rc=0**。

## 6. 回归与门机检

- `bash scripts/round-gate-split.sh selftest` ⇒ rc=0（20/20）。
- `bash scripts/round-new.sh selftest` ⇒ rc=0（26/26）。
- 临时副本（第十四轮）`--write` + 7 lane rc 对比 ⇒ 7/7 一致；`--list` ≥7；`--check` rc=0。
- 新骨架空门 `round-new.sh g15-demo --lanes a,b --root <tmp>` 的 `gate.sh --lane a` ⇒ rc=1（未填必红）。
- 本 lane 门：`bash .pi/plans/2026-12-05-第十五轮-门禁拆分与上机复验/gate.sh --lane c` ⇒ rc=0。

## 7. 不碰的东西（边界）

- 不改 `scripts/check-doctor.sh`（2026-11-05 已拆完）。
- 不改任何历史轮次的 `.pi/plans/` gate（回归只在临时副本上做，用后即删）。
- 不 commit。
