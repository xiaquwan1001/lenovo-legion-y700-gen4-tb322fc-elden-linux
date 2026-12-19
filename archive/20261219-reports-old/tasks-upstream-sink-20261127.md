# §7/§5 增量叙事下沉：`TASKS/UPSTREAM.md` 29,009 → 26,631 B（2 块逐字搬走，零改写；GAPS §5 = 0 块可搬）

> 2026-11-27，D6③ 第二批。目的：让 `TASKS/UPSTREAM.md` §7 头部回到「指针 + 判据/口径」定位，
> 把「某轮谁查了什么、投了什么、结论是什么」的过程叙事沉到 `TASKS/sessions/`。
> 下沉目标：`TASKS/sessions/2026-11-27-§7§5增量叙事下沉.md`（4,692 B，含 6 字段文件头）。
> 同型先例：`TASKS/sessions/2026-11-27-TASKS-4-久积叙事下沉.md`（第一批，范式同源）、`TASKS/sessions/2026-11-26-§7增量块下沉.md`、`TASKS/sessions/2026-11-19-§7头增量块下沉.md`。

---

## 1. 数字（下沉前后，现查）

| 项 | 值 | 现查命令 |
|---|---|---|
| `TASKS/UPSTREAM.md` 下沉前 | **29,009 B** | `git show HEAD:TASKS/UPSTREAM.md \| wc -c`（改前该文件与 HEAD 一致，工作区干净） |
| `TASKS/UPSTREAM.md` 下沉后 | **26,631 B** | `wc -c < TASKS/UPSTREAM.md` |
| **净减** | **−2,378 B（−8.2%）** | 两式相减 |
| 行变更 | **1 insertion / 2 deletions** | `git diff --numstat -- TASKS/UPSTREAM.md` |
| 下沉文件 | **4,692 B** | `wc -c < TASKS/sessions/2026-11-27-§7§5增量叙事下沉.md` |
| `TASKS/GAPS.md` | **33,085 B，零改动** | `git status --short TASKS/GAPS.md` = 空 |

> 净减 = 搬走 2 块（2,629 B 正文，L8=1,166 B + L9=1,463 B）− 新增指针行（251 B）。
> 复算：`2629 − 251 = 2378`。

## 2. 搬走的块 = 2 块（原文件顺序）

| # | 原行号 | 块首（原样前 40 字） | 日期 | 字节 |
|---|---|---|---|---|
| B1 | L8 | `> **★2026-11-26 现查（通信 lane D10，全账 reports/comm-triage-20261126-d10.md…` | 11-26 | 1,166 |
| B2 | L9 | `> **★2026-11-26T05:2xZ 午后现查（D11，全账 reports/comm-triage-20261126-d11.md…` | 11-26 | 1,463 |
| | | **合计** | 均为 11-26 | **2,629** |

**逐字判据（不是「看起来一样」）**：每块用 `git show HEAD:TASKS/UPSTREAM.md` 切出后做**连续子串**匹配：

```
B1 verbatim_in_sink=True  removed_from_UPSTREAM=True
B2 verbatim_in_sink=True  removed_from_UPSTREAM=True    ⇒ ALL_VERBATIM_OK=True
sink_endswith_newline=True（满足尾换行门）
```

即：2 块在 HEAD 版本里的**整段字节**（含 `>` 引用前缀、中文标点、反引号路径、①–⑤ 序号）在 sink 文件中是**连续子串**，且在新 `UPSTREAM.md` 中**完全不出现**。`TASKS/GAPS.md`：唯一 `★2026-11` 命中在 Q1 表行内的 `**★2026-11-10 书面收口 = archive/20261219-reports-old/c3-pi-tiers-closeout-20261110.md**`——它是**表行内的结论指针/判据**（Q 行「怎么测」列的权威收口），不是独立叙事块，且搬它会 mutilate 表格 ⇒ 按「宁少勿滥」**0 块可搬，文件零改动**，故 GAPS 侧无指针行（指向零块的指针会是悬空声明）。

## 3. 「保留了什么」核对表（判据 = 不进 diff 的区域逐字节相同）

| # | 必须保留 | 判据 | 结果 |
|---|---|---|---|
| 1 | 判据型头注：「是否已合并的三条限定」「★⚠ 2026-11-21 实发反例」（判合并口径本体及其反例） | `git diff` 显示仅 L8–L9 两行删除；`grep` 逐项在位 | ✅ 8 类保留项（三条限定 / 实发反例 / ★当前一页 / ★投递批次沿革 / ★历次日期增量指针 / ★历次邮件增量指针 / 归档复核口径 / 外部动向快照）**全部原位**（脚本输出 `保留头注逐项在位 = True`） |
| 2 | 口径型头注：「投递口径（★2026-11-26 更新：全面放行）」 | 同上 | ✅ 原位（派工单点名不搬） |
| 3 | **M 系列表行数** | `grep -cE "^\| ?\*?\*?M[0-9]+" TASKS/UPSTREAM.md` | ✅ 改前 **14** = 改后 **14**（M1–M12 + M3-DTS + M9-收口，一行未删；行内 ★ 状态回填 = 「各 M 行内文即权威」的当前状态，未搬） |
| 4 | 表后「★ 2026-10-11 → 2026-10-14 的历史叙事已下沉」节 | 在 diff 区域之外 | ✅ 原位 |
| 5 | 任何 2026-11-27 块 | §7 头部无 11-27 块（`grep -c '★2026-11-27'` = 0） | ✅ 不适用 |

`★2026-11` 计数：**9 → 7**（恰好多出的 2 = 被搬的 B1/B2；其余 7 = 三条限定 1 + 实发反例 1 + 投递口径 1 + M3/M8/M10/M11/M12 表行内 5，均按口径保留）。

## 4. 「现役 / 叙事」判据（四条同满足才搬）

1. **形态**：块首 = `★2026-11-26 现查` / `★2026-11-26T05:2xZ 午后现查`，句式为「这一轮查了 A/B/C/D/E、投了什么、机器人回了什么」——主语是**轮次**，谓语是**现查/投出/复审**；
2. **日期**：2026-11-26（= 口径上限「≤ 2026-11-26」）；
3. **不产生新的可执行开放项**：其活信息（v3 已投、v10 已投、sashiko 待裁决等）已由后块与 `reports/upstream-status-*` / `reports/comm-triage-*` 覆盖；
4. **反例排除**：三条限定 / 实发反例 / 归档复核口径（判合并与查档的**方法规则**）、投递口径（用户**裁决规则**）、当前一页 / 外部动向快照（**资源指针**）——均「看着像叙事但是口径/判据」，留原位。

## 5. 原位留的指针（1 行，插在首个被搬块原位，与既有下沉指针连成一组）

```
> **★历次 §7 增量叙事（11-21 → 11-26，2 块）已下沉**：逐字原文在 `TASKS/sessions/2026-11-27-§7§5增量叙事下沉.md`；当前状态只读 `archive/20261219-reports-old/upstream-status-20261125.md` + `TASKS/dim/D2.md`（不被旧块覆盖）。
```

> 区间写「11-21 → 11-26」而非「11-20 → 11-26」：11-20 → 11-21 的 7 块已由**上一行**既有指针（`★历次日期增量…已下沉`）覆盖，不重复计；本批 2 块实际日期均为 11-26（11-21 无剩余独立块——M10 行内 ★2026-11-21 现查是表行状态，不搬）。§5（GAPS）0 块可搬 ⇒ 不加 §5 指针（理由见 §2）。

## 6. 复现（4 条命令，全部主机侧、零设备）

```bash
# ① 逐字校验：2 块在 HEAD 版本里是 sink 的连续子串，且新 UPSTREAM.md 里 0 次出现
python3 -c "import subprocess;o=subprocess.run(['git','show','HEAD:TASKS/UPSTREAM.md'],capture_output=True,text=True).stdout.split('\n');s=open('TASKS/sessions/2026-11-27-§7§5增量叙事下沉.md').read();n=open('TASKS/UPSTREAM.md').read();print(all(o[i] in s and o[i] not in n for i in (7,8)))"
# ② M 行数与 ★ 计数
grep -cE "^\| ?\*?\*?M[0-9]+" TASKS/UPSTREAM.md   # 14（改后，改前同）
grep -c "★2026-11" TASKS/UPSTREAM.md              # 7（改前 9）
# ③ 净减
git diff --numstat -- TASKS/UPSTREAM.md           # 1 2  TASKS/UPSTREAM.md
# ④ 门
bash scripts/check-doctor.sh; python3 scripts/reports-orphan-check.py --check --no-list; bash scripts/check-progress-counts.sh
```

## 7. 门（本轮现跑，见回执）

- `scripts/check-doctor.sh` → **FAIL=0**（基线同 WARN=3；§30 章节路由 7/7、活面引用全命中、维度指针 24=24=24；§13 文档资产含 sink 路径在盘；s07-08 入口门尾换行 + 围栏配平）。
- `scripts/reports-orphan-check.py --check --no-list` → **rc=0**（本报告由 sink 文件头「证据指针」行指认）。
- `scripts/check-progress-counts.sh` → rc=0（G1 36/37、G2 10/13 不变——本轮零状态数字改动）。

## 8. 残留风险

1. **M 表行内的 ★ 叙事仍在原位**（M8 ★2026-11-24 现查、M10 ★2026-11-20/21 回填+现查、M11 ★2026-11-25 ping、M12 ★2026-11-25 两段、M3 ★2026-11-26 v16 已投）：它们是表行内文=权威的**当前状态**，且各携带 ⟪全文见 sessions⟫ 指针；本轮按「不 mutilate 表格」不搬。若后续要再瘦身，应按「行内文压成一行结论 + 指针」单独立项，逐行做。
2. **B1 内「v3 已备料门禁全绿待投」已被 B2「已投出」取代**：两块按原文件序逐字搬（B1 在前），sink 不做时序整理；`reports/upstream-status-*` 才是当前状态。
3. **§5（GAPS）未动**：派工单预期「§5 同理一句」指针，因 0 块可搬而未加；若宿主认为 Q1 行内 ★2026-11-10 书面收口也应下沉，需另行裁决（它嵌在表行「怎么测」列内，搬走必须同时改写该单元格，超出「零改写」口径）。
4. **`reports/README.md` 已重生成**（新增本报告 ⇒ §31 索引新鲜度门；机器生成文件，非手改）。
