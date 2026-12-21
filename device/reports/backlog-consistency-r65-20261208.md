# 台账/文档口径一致性（第六十五轮 lane e，2026-12-08）

> 纯主机侧：零外发、零设备操作、零 commit、零 push。真源 = `out/mail-20261209/CALENDAR.tsv` + `.pi/pending/ledger.jsonl` 现态。
> 写入面 = `TASKS/UPSTREAM.md`、`TASKS/HUMAN.md`、`TASKS/NEXT.md`、`.pi/pending/ledger.jsonl`、`versions/mail-subscriptions.tsv`、`reports/backlog-inventory-r65-20261208.tsv`、本文件。

## §0 一行结论

**5 处口径矛盾全落成修订（旧口径 grep 全 0）、D4 按 `not-needed` 关账（`mail-sub-check --all` rc=0）、ledger 只动 B10/D4 两条（B10 由 B17 承载 ⇒ done 带指针；B13 保持 cancelled）、新盘点表 61 行 7 列（blocker: external 25 / human 19 / none 9 / device 8；autonomous=yes 20）。**

## §1 5 处矛盾：改后判据（grep 计数，全 0）

| # | 位置（`reports/backlog-inventory-20261208.md` §二） | 原口径 | 真源 | 改后 | 判据（命令 → 结果） |
|---|---|---|---|---|---|
| 1 | `TASKS/UPSTREAM.md` M3 dwc3 v17 行 | 「未排期 ping」 | CALENDAR `ping-04` = **2026-12-16** | 行内已写「ping 已排 2026-12-16（CALENDAR，ping-04）」 | `grep -c '未排期 ping' TASKS/UPSTREAM.md` ⇒ **0** |
| 2 | 同文件 M6 DSI-PHY 行 | 「无排期外发」 | CALENDAR `ping-06` = **2026-12-12** | 行内已写「ping-06 已排 2026-12-12」 | M6 行不含「无排期外发」（`grep -c '无排期外发' TASKS/UPSTREAM.md` ⇒ 1，命中行 = **N2** 行，N2 确实无排期，非 M6） |
| 3 | 同文件 G-E2 aw86937 行（:`111`） | 「12-08 发 v4 ping … 到期 2026-12-08」 | ledger `B12` + CALENDAR 该行 `rc=CANCELLED` | 改为 **CANCELLED**（引 ledger B12 / CALENDAR `rc=CANCELLED`）并**指向 v5 测试者回信 = 台账 `B15`**（稿 `reply-testers.txt`，按 CALENDAR 尾注 **12-10**，到期改 2026-12-10） | `grep -c '12-08 发 v4 ping' TASKS/UPSTREAM.md` ⇒ **0** |
| 4 | M2 行 + `TASKS/HUMAN.md` H13 | 12-09 / 12-15（单日口径） | CALENDAR：A2 = **12-11**、P3 = **12-13**、pstore = **12-17** | M2 行早已写 12-11/12-13（CALENDAR）；H13 已写「已定 2026-12-17」；H16 改期注里**「12-09 发 aw86927 测试者回信」改为「12-09/12-10 两名额被回信占用」（12-09 = 回 Loic、12-10 = B15 测试者回信，引 CALENDAR 尾注）** | `grep -cE '12-09 发\|ping 12-09' TASKS/{UPSTREAM,HUMAN,NEXT}.md` ⇒ **0/0/0** |
| 5 | `TASKS/NEXT.md` T86 行 + `TASKS/HUMAN.md` H6 | T86「余 = 真手指 evtest」/ H6 自标「处置待裁决」 | G1-38 正文（断点 = phoc input-method relay）+ 2026-12-08 L0 裁定 | H6 **已是「作废（2026-12-08 L0 裁定）：无对象」并带 G1-38 指针**（`TASKS/G1.md` G1-38 行 · `archive/2026-12-21-old-reports/g1-38-osk-autoshow-relay-20261206.md` · `PITFALLS #653`）；T86 行补明「= H5（设备窗项）」+「OSK 四类样本 H6 已作废」并给同一指针 | `grep -c '待裁决' TASKS/HUMAN.md` ⇒ **0**；`grep -c '已作废' TASKS/HUMAN.md` ⇒ ≥1（H6 行） |

命令（照抄可复跑）：

```bash
for p in '未排期 ping' '12-08 发 v4 ping' '12-09 发' 'ping 12-09'; do
  printf '%-18s UP=%s HU=%s NX=%s\n' "$p" \
    "$(grep -c "$p" TASKS/UPSTREAM.md)" "$(grep -c "$p" TASKS/HUMAN.md)" "$(grep -c "$p" TASKS/NEXT.md)"
done
# 实测：全部 0；另有 grep -c '无排期外发' TASKS/UPSTREAM.md ⇒ 1（= N2 行，N2 无排期属事实，非矛盾②的 M6）
```

## §2 D4 关账（coresight 订阅）

- `versions/mail-subscriptions.tsv` 该行 = `coresight@lists.linaro.org	hyperkitty	not-needed	2026-12-07`，evidence 引 **Mathieu Poirier `2026-12-02T14:11:48Z` 原文**（"I don't think you need official moderator acceptance to interact on the coresight mailing list…"）+ **MID `<CANLsYkwi6h_45GBG23q0ALygoSZLQnymY2FV-QsQxz75mwQCeg@mail.gmail.com>`** ⇒ 结论「列表无成员制门槛」。
- 复核：`python3 scripts/mail-sub-check.py --all` ⇒ rc=0，尾行 `== 21 个列表：confirmed=20 not-needed=1 unconfirmed=0 unknown=0（黑名单命中 0）==`；`bash scripts/check-doctor.sh --only 39` ⇒ `FAIL=0 WARN=0`（含「订阅台账全绿：21 个列表…」+ 反作弊①②）。
- ledger `D4`：`blocked → done`，evidence 改为上表行 + `--all` 读数，note 记「命题消解（列表无成员制门槛），不再追问 moderator；12-18 的 ping-07 恢复 Cc 该列表」。

## §3 ledger 清理（只动 B10 / D4 两条）

| id | 改前 | 改后 | 说明 |
|---|---|---|---|
| `B10` | `open` | **`done`** | 三处 sashiko 修点已在 v5 落地（`qca/` 前缀 + `minItems: 2`），`#1` fallback 取舍转 `B17`/H19 ⇒ 状态由 B17 承载；`evidence` 追加指针「`.pi/pending/ledger.jsonl` B17（v5 = `patches/upstream/wcn7861-bt-v5-20261208/`）」 |
| `D4` | `blocked` | **`done`** | 见 §2 |
| `B13` | `cancelled` | `cancelled`（未动） | 用户 2026-12-08 裁决「不要了」⇒ 保持撤销 |
| `B3` / `B7` | `cancelled` | `cancelled`（未动） | 重复行 / 不重投，保持撤销 |

校验（命令 → 结果）：`git diff --stat .pi/pending/ledger.jsonl` ⇒ `2 insertions(+), 2 deletions(-)`（= B10、D4 两行）；每行 `json.loads` 合法；状态计数 `done=24 open=13 cancelled=3 blocked=3`（43 条）。

## §4 新盘点表 `reports/backlog-inventory-r65-20261208.tsv`

- 底 = `reports/backlog-inventory-20261208.tsv`（61 数据行）；列仍为 7：`id,item,status,blocker,autonomous,next_command,pointer`；**61 行不增不减**（`awk -F'\t' 'NF!=7'` ⇒ 无输出）。
- 本轮更新（每条都指到证据）：M3 / M6 / M11（口径并）、**G-E2（转 B15）**、**H6（已作废）**、**D4（已关账）**、**B13（已撤）**、上一批 top5（T82 D07 已落 + 本批 lane a 在办、**T74 RFC 已定稿**、**T89 上游已支持·不出补丁**、**T69 草案重建+真编 rc=0**、**G-E3a 研究已收口**）、本批 lane 面（T28 = lane b、`stevia-28-57`/`stevia-layout` = lane c 两件裁定、N2/N4/T37 = lane d）。
- **指针行号订正 4 条**（12-08 盘点后 `TASKS/HUMAN.md` 行号漂 1 行）：H6 `29→30`、H8 `31→32`、H14 `32→33`、H10 `40→41`；其余 57 条机检「文件存在 + 行号在界内 + 行非空」全 pass。
- status 语义：含「已关/已撤/已裁不投/已作废/已收口」= 本轮关掉的行（**9 条**：H6、T69、T89、G-E3a、stevia-layout、B13、D4、B3、B7）。

### blocker 分布（命令当场跑出）

全部 61 行：

```bash
awk -F'\t' 'NR>1{print $4}' reports/backlog-inventory-r65-20261208.tsv | sort | uniq -c | sort -rn
# 25 external / 19 human / 9 none / 8 device
awk -F'\t' 'NR>1{print $5}' reports/backlog-inventory-r65-20261208.tsv | sort | uniq -c
# no 41 / yes 20
```

未关行（去掉上面 9 条已关行，n=52）：

```bash
awk -F'\t' 'NR>1 && $3 !~ /已关|已撤|已裁不投|已作废|已收口/{print $4}' ... | sort | uniq -c | sort -rn
# 25 external / 18 human / 7 device / 2 none
```

| blocker | 全部 61 | 未关 52 | 未关前 3 条 id |
|---|---|---|---|
| `external` | 25 | **25** | M3-DTS、M3、M4 |
| `human` | 19 | **18** | B1、B2、M11 |
| `none` | 9 | **2** | T74、T28 |
| `device` | 8 | **7** | H8、H14、T76 |

`autonomous=yes`：全部 **20 / 61**；未关 **19 / 52**（其中 external 16、none 2、human 1）。相对 12-08 批次（yes 24/61）少 4：T89/T69/G-E3a/stevia-layout 本轮收口或裁定不投后 `autonomous` 转 `no`。

## §5 文档门读数（原始）

```
$ bash scripts/check-doc-assets.sh ; echo rc=$?
checked=2116  missing=0  skipped=49  files=231
PASS: 文档引用的资产路径全部存在
rc=0

$ bash scripts/check-doctor.sh --only 15
  [ok]   INDEX §0 未落后于最新会话证据（最新 = 2026-12-08）
  [ok]   跨文档一致：INDEX §0 与 DEVICE §1.1 首条都指向 vk200
== 汇总: FAIL=0  WARN=0 ==

$ bash scripts/check-doctor.sh --only 39
  [ok]   反作弊②通过（被委托件 --selftest PASS：阴性 15 条 / 阳性对照 4 条）
  [ok]   订阅台账全绿：21 个列表：confirmed=20 not-needed=1 unconfirmed=0 unknown=0（黑名单命中 0）
== 汇总: FAIL=0  WARN=0 ==
```

> **门形式说明（已由 L0 裁定 A）**：`scripts/check-doctor.sh --only` 只接受**单个**选择器（`scripts/check-doctor.sh:171-179`，无逗号列表），`--only 15,39` 会打 `check-doctor: 没有匹配 '15,39' 的子门` 并 rc=2；L0 已把 `gate.sh` lane e 段改为「`--only 15` 与 `--only 39` 各判 `FAIL=0`」。上表两次单门即该门真实读数。

## §6 gate 原始输出（`gate.sh --lane e`）

```
$ bash .pi/plans/2026-12-08-第六十五轮-待办整理派发/gate.sh --lane e
— lane e
ok  : 新盘点表 7 列
ok  : ledger 每行 JSON 合法
ok  : UPSTREAM 旧口径已清
ok  : 12-09 口径已改期
ok  : coresight 订阅已标 not-needed
ok  : ledger B10 done / B13 cancelled
ok  : check-doc-assets rc=0
ok  : doctor --only 15 / --only 39 各 FAIL=0

== RESULT: FAIL=0 SKIP=0 ==      （rc=0）
```

## §7 诚实标注 / 残留

1. **口径矛盾 ①②④ 在我接手前已被前几轮部分修好**（M3 行已写 ping 12-16、M6 行已写 ping-06 12-12、M2 已写 12-11/12-13、H13 已写 12-17）。本轮实际落字 = ③（G-E2 CANCELLED → B15）、⑤（H6 指针确认 + T86 行补明）、以及 **④ 的残余一处**（H16 改期注里「12-09 发 aw86927 测试者回信」已按 CALENDAR 尾注改成 12-09 回 Loic / 12-10 B15 回信）。判据按「grep 旧口径全 0」给，不给「本轮改了几处」的模糊说法。
2. **CALENDAR 尾注第三句未被我采用**：尾注写「reply-konrad → 12-11；其余 ping 顺延 1 天」，而表内 ping-01 的 `utc_day` 已是 12-11 ⇒ 若「顺延 1 天」成立则表行日期与尾注自相矛盾。**排期裁决不在 lane e 权限内**，本 lane 只按表内 `utc_day` 落文档；该处冲突留给 L0/用户裁定（影响面 = 12-11 之后 7 封 ping 是否再整体 +1 天）。
3. lane a/b/d 的产物在我落盘时**尚未出现**（只有 lane c 的报告在树），所以 `T82`/`T28`/`N2`/`N4`/`T37` 的新盘点行标「本批在办（lane X）」而不是「已完成」——不替未落盘的 lane 背书。
4. `versions/mail-subscriptions.tsv` 本轮**无需再改**（coresight 行在第六十三轮已是 `not-needed` 且 evidence 完整）；本 lane 的动作 = 复核 + 关 ledger。
