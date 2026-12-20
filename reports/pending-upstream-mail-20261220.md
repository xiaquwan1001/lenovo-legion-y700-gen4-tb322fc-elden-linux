# 上游内核邮件待投递盘点（2026-12-20 02:5x UTC）

> 性质：只读盘点（12-20 当日 03:05Z 之前未执行发送，未改 `versions/send-log.tsv`、CALENDAR、ledger）；后段 §5 追记当日实发。
> 读取面：`out/mail-20261209/CALENDAR.tsv`、`.pi/pending/ledger.jsonl`、`TASKS/UPSTREAM.md` §7、`TASKS/HUMAN.md`、
> 各 `patches/upstream/<dir>/{README.md,GATES.md,SEND.conf}`、`versions/send-log.tsv`、`versions/promise-ledger.tsv`；
> 现跑：`scripts/send-gate.sh status`（4 个系列）+ `scripts/send/rate.py --check --date …`（5 个日位）。

## 0. 结论（数字）

- **最近两天已发（12-18..12-19）**：3 项 = `m8-mdss-v8` 4/4（12-18T04:32:37Z，lore 4/4 在档）、`reply-camss-dup`（12-18T15:14:17Z）；**12-19 无实发记录**（ping-01 遇 G10/K1 红门顺延 12-24，T141 已修）。
- **已排期、待投递**：**5 件**，日位 12-20 → 12-24 每天 1 件，互不撞键（12-20 02:56Z 现跑 `rate.py --check --date` 全 **rc=0**）。
- **备料完成但未排期/未批**：**2 项** = `m8-mdss-v9`（4 枚，最早 12-20T04:32Z，但 12-20..24 已被占，最早只能 12-25+）、T140 `reply-konrad`（已批未发）+ `elden-dts-boot-draft`（2 枚，no-approval，未入 CALENDAR，最早 12-25）。
- **阻塞/等人**：`dwc3-v18`（待用户物理 OTG 两口 host role 实测，M3 行）；`B16` dwc3 binding 单枚（blocked）。
- **门状态**：4 个 send-gate 系列 status 全部 **`no-approval` + receipt 过期/缺**（`aw88461-v2` 最新 receipt 12-13、`elden-dts-v13` 12-13、`r80-q6apm` 12-12、`m8-mdss-v9` 无 receipt）⇒ **投递当日必须逐件重跑 `send-gate.sh check` → `request` → `approve` → `send`**。
- **未决**：`versions/promise-ledger.tsv` **P02（aw88461 v2，scheduled=2026-12-20）仍 open** ⇒ `check-doctor` §66 今日 FAIL（r144 已记）。

## 1. 已排期待投递（按 UTC 日）

| 日（UTC） | 对象 | 件 / 规模 | 收件面 | 批/放行 | 门（12-20 02:56Z 现查） | 当日动作 | 指针 |
|---|---|---|---|---|---|---|---|
| **12-20（今日）** | **aw88461 v2**（M4-a′） | `patches/upstream/aw88461-v2-20261220/series/`：cover + 11 枚 = 12 封；`SERIES_NAME=aw88461-followup-v2-20261220` | To broonie；Cc marco_giunta / lgirdwood / robh / krzk+dt / conor+dt / perex / tiwai / linux-sound / devicetree / linux-kernel（11 人/列表） | ledger B23 open；H45/H46 已定「并入 + 留 12-20」；**仍属「用户一句可以发」+ send-approval**（status=no-approval） | status：receipt 过期（最新 12-13）+ no-approval；rate `--date 12-20` **rc=0**（9 键 clear，现跑） | check → request → 用户批 → approve → send --dry-run → send --yes；发后 SENT.md + lore 回读 + record；结清 P02 | B23；`PLAN.md`；`TASKS/UPSTREAM.md` §7 M4-a′ |
| **12-21** | **elden-dts v13**（M3-DTS，`&iris{okay}`） | `patches/upstream/elden-dts-v13-20261209/`：1 枚（`[PATCH 1/1]`，+4 行） | To andersson / konradybcio；Cc robh / krzk+dt / conor+dt / devicetree / linux-arm-msm / linux-kernel / abelvesa（9） | ledger B21 open；**no-approval** | status：receipt 过期（最新 12-13）+ no-approval；rate `--date 12-21` **rc=0**（5 键 clear） | 必须 `--base ca0eb21c2777` 重跑 check → request → 用户批 → approve → send；发后写 SENT.md | B21；`README.md` §5；`TASKS/UPSTREAM.md` §7 M3-DTS |
| **12-22** | **q6apm 单枚**（ASoC qdsp6） | `patches/upstream/r80-q6apm-check-20261211/`：1 枚 | To srini / broonie / lgirdwood；Cc linux-sound / linux-arm-msm / linux-kernel（6） | ledger B29 open；**H44 已放行**（2026-12-15「h44可以」），当日不再等人 | status：receipt 过期（最新 12-12）+ no-approval；rate `--date 12-22` **rc=0**（6 键 clear） | 当日重跑 check/request/approve（note=H44）/send；任一闸红顺延报备 | B29；`reports/q6apm-send-prep-r81-20261211.md` §5；H44 |
| **12-23** | **ping-08 pstore v1 第二封 ping（末封）** | 草稿 `out/mail-20261209/ping-08-pstore-v1-ping2.txt`（回复件、无新 diff） | To kees；Cc tony.luck / gpiccoli / viro / brauner / jack / linux-fsdevel / linux-kernel（7） | ledger B25/B1 链路；**H13 已放行**（2026-12-15「h13可以」）；linux-fsdevel 已 confirmed（12-07） | rate `--date 12-23` **rc=0**（8 键 clear，现跑）；无 SEND.conf ⇒ 走 `ping-day.sh` + `send-preflight.sh`（**带 `--allow-verbose` 豁免，T141 已接线**） | `out/mail-20261209/gate.sh`（D4 先 refresh-guard）→ ping-day → preflight → 发 → 记 record + SENT.md | H13；CALENDAR 12-23 行 |
| **12-24** | **ping-01 a2-battmgr 第二封 ping** | 草稿 `out/mail-20261209/ping-01-a2-battmgr.txt`（回复件、无新 diff） | To linux-pm；Cc sre / konradybcio / linux-arm-msm / linux-kernel（5） | ledger B1 open；**H16/B25 已放行**；12-19 遇红门顺延至此 | rate `--date 12-24` **rc=0**（5 键 clear，现跑）；T141 已修，带 `--allow-verbose` 复验 `PREFLIGHT_OK`（12-19T012810Z；阴控 rc=1） | 同 ping-08 流程；发完为末封（不再 ping） | B1；`reports/ping-01-20261219-gate-red.md` §5；CALENDAR 12-24 行 |

> 口径：rate 读数仅为 12-20 02:56Z 预跑；**投递当日必须重跑**（间隔层用真实 now、节奏层按 `--date`）。
> 草稿元信息有两处过期（不影响正文）：`ping-08` 头部仍写「计划 2026-12-15」、`ping-01` 头部仍写「计划 2026-12-09」。

## 2. 备料完成但未排期 / 等批

| 对象 | 规模 | 现状 | 最早/空日 | 待办 | 指针 |
|---|---|---|---|---|---|
| **M8 mdss v9**（sashiko v8 4 findings 已处置） | `patches/upstream/m8-mdss-v9-20261218/`：4 枚（cover+3），基线 drm-msm-next `b1aa862` | ledger B32 open；PREFLIGHT_OK（12-18 receipt），**no-approval**；12-20 rate 现查 `family:m8-mdss` **PACE-BLOCKED**（v8 12-18T04:32Z 后需 ≥2 天） | 12-20T04:32Z 后同族才 clear；但 12-20..24 已排满 ⇒ 最早 **12-25**；与 T140 boot-draft 最早日相撞 | 选日 + 用户批 → 当日 `check --tree ~/elden-cache/src/msm-next-probe --base b1aa862` → request/approve/send | B32；`patches/upstream/m8-mdss-v9-20261218/{README,GATES}.md`；`reports/m8-v8-sashiko-triage-20261218.md` |
| **T140 Konrad v10 板 DTS 三点** | `reply.txt`（`out/mail-20261216/reply-konrad-elden-dts/`）+ `patches/upstream/elden-dts-boot-draft-20261216/` 2 枚（PMIC/regulator/UFS/chosen + 注释） | **reply：已 user approve（2026-12-16T140042Z）未发**；**boot-draft：no-approval、未入 CALENDAR**；ledger T140 open（trigger 12-21 v13 投递前） | 12-18 输给 M8 v8；12-19..12-24 均占 ⇒ 最早 **12-25** | ① 确认与 12-21 v13 关系：**正交不吸收**（v13 仅 `&iris{okay}`；boot-draft 0001/0002 改板文件头尾，同基线 `ca0eb21c2777`、hunk 不重叠，但 v13 先投后 boot-draft 需 rebase 行号）；② reply 正文引用 1/2、2/2，**只能与补丁同发**（不可单独先发）⇒ 需连同 boot-draft 一起排期 + approve | T140；`patches/upstream/elden-dts-boot-draft-20261216/{README,SEND.conf}`；`reports/mail-monitor-prep-20261218.md` §1.1 |
| **dwc3 v18**（M3） | `patches/upstream/dwc3-v18-20261216/`（cover+3，cover 保 `@@HOST_ROLE_TEST@@` 占位） | Thinh 12-18 要求 v18 投递前 host+device 两 role 都测过；**待用户物理 OTG 实测**（计划已备） | 未排期 | 用户按 `reports/dwc3-v18-host-role-test-plan-20261218.md` 实测 → 填 cover 占位 → check/request/send；不单独回信 | `TASKS/UPSTREAM.md` §7 M3；`patches/upstream/dwc3-v18-20261216/README.md` |
| **B16 dwc3 binding 单枚** | `patches/upstream/dwc3-dt-20261208/` | ledger B16 **blocked**：前置 = elden-dts 采用 v17 形状落地 + dwc3 v17 评审有结论 | — | 继续 blocked | ledger B16 |

## 3. 本轮盘点发现的缺口/风险

1. **approval/receipt 全空**：4 个 send-gate 系列 status 均 `no-approval`，receipt 过期或缺失（§0）；**现有排期只是日历日位，不是已可发的状态**。
2. **P02 悬账**：`promise-ledger` P02（对 Marco 承诺 12-20 投 aw88461 v2）今日到期且 open ⇒ doctor §66 FAIL；今日发掉即结清（`sent_evidence` 指 `SENT.md:行`）。
3. **12-25 起排期冲突**：M8 v9 与 T140 boot-draft 都最早 12-25，且都命中 `kernel.org` + `linux-kernel@` ⇒ 只能上一个；另一个顺延 12-26 或更晚。
4. **12-21 v13 投递前仍有 T140 开口**：T140 trigger = 12-21 v13 投递前；v13 不吸收 Konrad 三点已核（正交），可照投 v13，但需明示 T140 顺延到 12-25+。
5. **今日 aw88461 v2 需用户一句「可以发」**：H45/H46 只定了「并入 + 留 12-20」，B23 note 与 HUMAN 流程要求当日 request 后用户 approve（send-gate 现状 no-approval）。
6. **草稿头部日期过期**：ping-08 写 12-15、ping-01 写 12-09；正文与 `§FACTS` 无影响，发前别照头部日期判。

## 4. 需要用户裁决/放行（按急迫序）

1. **今日 12-20 aw88461 v2**：是否放行？（放行流程：check → request → 你 approve → send --yes）
2. **12-21 elden-dts v13**：是否放行？（同上，`--base ca0eb21c2777`）
3. **M8 v9 排哪天**（最早 12-25；与 T140 二者选一先发）以及是否放行。
4. **T140 reply-konrad + boot-draft**：是否排 12-25/26（与 M8 v9 协调）并放行 boot-draft 两枚。
5. **dwc3 v18**：仅在你有物理 OTG 手感窗口时做 host role 实测（不是文书动作）。

## 5. 2026-12-20 03:05–05:2xZ 追加：实发/复核/排期结果

- **已发**：aw88461 v2 12/12 `Result: 250`（`patches/upstream/aw88461-v2-20261220/SENT.md`；P02/B23 done）。今日无法凑第二封无交集件（所有在飞件共享 `linux-kernel@` + `kernel.org` 键；`rate.py` 无对空）。
- **复核（3 份报告）**：`reports/review-m8v9-20261220.md`（P0=0/P1=1，已修 F1/F7 + GATES F2/F3；硬件陈述诚实，不需上机）；`reports/review-t140-20261220.md`（P0=0/P1=3；reply Cc 已补 abelvesa/mitltlatl、References 补 -1、披露改第一人称；0001/0002 已补 AI 披露；v13 同步补披露）；`reports/dwc3-v18-host-role-ready-20261220.md`（检查单）。
- **dwc3 v18 host role 实测**：`reports/dwc3-v18-host-role-result-20261220.md` —— 长边 `usb 2-1` SuperSpeed / 短边 `usb 1-1` high-speed，均 xhci；boot_id 不变；返回生产槽 vk189。
- **排期（新，取代 §2 的 12-25/12-26 冲突）**：`out/mail-20261209/CALENDAR.tsv` 已增行：
  - **2026-12-25** `elden-dts-boot-draft-20261216` 2 枚（check PREFLIGHT_OK `…20261220T051655Z`）+ 同日随后发 `reply-konrad`（已重 request/approve，指纹 `f30c29a9…`）
  - **2026-12-26** `m8-mdss-v9-20261218` 4 枚（check PREFLIGHT_OK `…20261220T051656Z`）
  - **2026-12-27** `dwc3-v18-20261216` 4 枚（check PREFLIGHT_OK `…20261220T051659Z`）
  - 12-21 v13 / 12-22 q6apm / 12-23 ping-08 / 12-24 ping-01 不变；每个日位当日必须重跑 check 再 approve/send。
- **approval/履历**：v13 / q6apm / ping-08 / ping-01 / boot-draft / m8 v9 / dwc3 v18 用户 2026-12-20「先放行」已记入 ledger/note；reply-konrad 已按新内容重 `--request`/`--approve`（`versions/send-approvals.tsv` 行 32）。dwc3 v18 另派 reviewer（`review-dwc3v18-20261220.md`，待回）。
- **dwc3 v18 复核完成**：`reports/review-dwc3v18-20261220.md` —— **P0=0/P1=0（可发，OK with notes）**；P2 提醒均不阻塞（README 旧状态、R1 注释 WARN、graph 依赖环告警系本系列引入需备解释、host 枚举缺 VID/PID 层）。`/tmp/dwc3-v18-base` 已清掉 preflight 遗留的 2 个 untracked 文件；12-27 当日用干净树重跑 check。
