# #910 把 ping 在 CALENDAR 标 `CANCELLED` 之后，`gate.sh` 的 D5 反而假红

## 现象

2026-12-12 撤掉两封已无意义的 ping（ping-06 = M6 已取件、ping-02 = P3 已取件），做法与之前撤 ping-05 一致：
`out/mail-20261209/CALENDAR.tsv` 该行第 6 列 `0` → `CANCELLED`，草稿本体不动。随后：

```
$ bash out/mail-20261209/gate.sh
FAIL: D5 ping-02-p3-gamma-lut.txt 计划日 2026-12-11 / 系列 dpu-gamma-lut-v2-20261113 重跑 --check rc=1（应 0）
== gate rc=1 ==
```

`rc=1` 与件无关：`2026-12-11` 那天的 `kernel.org` / `linux-kernel@` / `linux-sound@` 已被 aw88461 的 11 枚用满。

## 根因

D5 的日期真源是 `cal_date_of()`，而它 **跳过 CANCELLED 行**：

```awk
!/^#/ && ($1==b || $1 ~ ("/" b "$")) && $6 !~ /CANCELLED/ {print $2; exit}
```

行被标 CANCELLED 后 `cal_date_of` 返回空 ⇒ D5 回落到**草稿正文里那句旧的「计划日」**（`2026-12-11`，草稿按
「逐字不动」保留），于是拿一个早就用满的日子去重算频门 ⇒ **假红**。ping-05 当时没暴露这条，是因为它不在
`DRAFT_NAMES`（D5 只跑 ping-01..04）。

## 判据 / 正确姿势

- **撤稿 ≠ 删行**：行要留（历史），但**判定层必须认这个标记**。D5 现在先问 `cal_cancelled()`：
  命中就打印 `已在 CALENDAR 标 CANCELLED ⇒ 不重算频门（不发）` 并按通过计（仍计入 `n == 4` 的条数核对）。
- 写这类「跳过」逻辑时要问一句：**跳过之后回落到的默认值是谁**？本案的回落户是草稿正文的旧日期，
  而草稿按纪律不许改 ⇒ 回落必然踩到过期输入。**门里凡是「真源缺失就退回文件里的旧值」都要显式判废。**
- 自检仍要过：`gate.sh --self-test`（PASS，D3/D4 的负控照旧红）。

## 取证

- `out/mail-20261209/gate.sh`（`cal_cancelled()` + `d5_check()` 的 CANCELLED 分支，2026-12-12 加）
- 撤稿的两条：`reports/m6-merged-check-20261212.md`、`reports/m-series-pickup-sweep-20261212.md`
- 关联：`#901`（草稿不能直接喂发信脚本）、`#905`（G8 不透传 `--date`）—— 都是「判定输入取错了日期」
