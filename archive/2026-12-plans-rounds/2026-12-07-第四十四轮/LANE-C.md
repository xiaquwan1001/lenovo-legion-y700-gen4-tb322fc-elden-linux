# 第四十四轮 lane c — 门禁拆分形态自证（2026-12-07）
只做机械拆分与形态自证；判据内容未改（核对方式见末节）。

## 过程（D 轮：先对齐命名，再拆）
首拆后 `gates/<x>.sh` 尾 `exit "$RC"` 与单体小写 `rc` 不匹配（`set -u` ⇒ `RC: 未绑定的变量`，lane c 契约 0→1）。
父会话裁定：回滚改单体、不改工具。回滚 `mv gate.monolith.sh gate.sh && rm -rf gates`（sha 回到拆分前值）后，把
**单体外层量 3 处大写对齐工具契约（判据零改动）**：第 10 行 `rc=0`→`RC=0`、`bad(){…rc=1;}`→`RC=1;`、尾 `"$rc"`→`"$RC"`；
反向替换回小写后 sha256 = 拆分前 sha ⇒ 只有这 3 处变。再 `--write .pi/plans/2026-12-07-第四十四轮` ⇒ rc=0。

## sha256
```
回滚后/拆分前 gate.sh   a9001cdf5874f19844492b557818b2876ef4588b48600433de1201ccb9a5efff
拆分后 gate.monolith.sh a9001cdf5874f19844492b557818b2876ef4588b48600433de1201ccb9a5efff   # 同 sha
首拆前原件（未改名）    7b69f94e05feeed7c9c802f912663373b6feac960b55762afa62997aadb60284
```
同 sha ⇒ 原件逐字保留为回归对照。
## 形态读数
```
--check .          ⇒ rc=0  [round-gate-split] OK 已拆形态（lanes: a b c；入口 3 个）
gate.sh --list     ⇒ a / b / c（3 行，rc=0）
bash -n gate.sh gates/_common.sh gates/{a,b,c}.sh ⇒ 全 rc=0
```

## rc 契约
| lane | gate.monolith.sh --lane x | gates/x.sh | 一致 | 说明 |
|------|---------------------------|------------|------|------|
| a | 1 | 1 | 是 | 产物未落盘（A4/A5/A6/A7） |
| b | 1 | 1 | 是 | 产物未落盘（B1/B5） |
| c | 0 | 0 | 是 | 拆分形态自检全绿；`gate.sh --lane c` 亦 0 |

## 阴性对照
```
cp -a gates gate.sh gate.monolith.sh $T/; printf '#!/bin/bash\necho stub\n' > $T/gates/a.sh
bash scripts/round-gate-split.sh --check $T
  缺: gates/a.sh source _common        /  缺: gates/a.sh 调用 lane_a        ⇒ rc=1（$T 已 rm -rf）
```
## 判据内容未改的核对

`grep -c '^lane_' gates/_common.sh` = 3；`grep -cE '^lane_[A-Za-z0-9_]+\(\)' gate.sh` = 0（薄调度器无 lane 定义）；
`diff(mono 1..125+139 行, _common 去 2 行头)` 仅 REPO 一行不同 ⇒ IDENTICAL。唯一内容改动 = `REPO` 路径深度 `../../..`→`../../../..`（gates/ 深一级），由工具自动重算。

## 父会话修订（lane c 之后，2026-12-07 02:2xZ）—— 判据 A5 换实现点后二次拆分

lane a 的**判据自证**（A5）原稿变异 `A11Y_EXTENTS_SENTINEL`，但 lane a 最终实现改成「中转 `scripts/a11y-click.py`」，
该常量已不存在 ⇒ 变异注入必然失败（A5 恒红）。父会话把 A5 改成变异**rc 透传行**（`[ "$prc" = 0 ] || return "$prc"` → `|| true`），
并在**单体**上改（不改生成件），再按工具契约重拆一次。读数：

```
单体 sha（改后，拆分前）       79e5cf95892e49efcd5f0f1a511d956cd2524099e4177f2977993c121133f60a
gate.monolith.sh（拆分后）      79e5cf95892e49efcd5f0f1a511d956cd2524099e4177f2977993c121133f60a   # 同 sha
--check ⇒ rc=0 / gate.sh --list ⇒ a b c / bash -n 全 0
rc 契约（产物已落盘后）：lane a 0/0、lane b 0/0、lane c 0/0 ⇒ 三条等价
A5 阴性对照：变异副本自检 3 条 FAIL ⇒ 红（判别力成立）
```

（首拆 sha `a9001cdf…` 对应 A5 原稿；两次拆分都把原件逐字留在 `gate.monolith.sh`，随时可比。）
