# 外发「口头支票」检查点（2026-12-16，Krzysztof 来信触发）

## §0 一页结论

- **问题**：回信里许诺「in the next revision / in v8 / not posted yet」，但修订因频率门排期未到尚未投递
  ⇒ 对方看不到代码（Krzysztof 2026-12-16："Really, where? I see no such code." / "I cannot even check"）。
- **新增判据**：`scripts/promise-check.py` + 台账 `versions/promise-ledger.tsv` + doctor 子门
  `scripts/doctor/66-promise-check.sh`（进 `mail` 域与 fast 档；`--domain mail` 可单跑）。
- **判据语义**：
  - 台账每条 = 一次对外口头支票：承诺日/原文 `path:line`/待投 artifact/最早排期日/state/escalation。
  - **open + 排期在未来 + escalation=none ⇒ FAIL**（报错明确要求：「须上报用户裁决是否提前排期」）。
  - 已上报用户待裁（`human:Hxx` / `pending:Bxx` 且条目在办）⇒ **WARN**，不假红也不静默。
  - 用户已裁（`user:<date>:<裁决>`）⇒ ok；逾期 / 当日到期仍 open ⇒ FAIL；artifact 已有实发痕迹但台账仍 open ⇒ FAIL。
  - **疑似支票扫描**：最近 7 天 `out/mail*/` 外发文本出现 `not posted yet` / `in the next revision` /
    `next version will be` / `will be posted|sent` 且未登记 ⇒ WARN（自动兜住「忘记登记」这一类）。
- **首日台账**：`P01` = m8 mdss v8（承诺 12-15/12-16，排期 12-18，**已上报用户 H58 待裁** ⇒ WARN）；
  `P02` = aw88461 v2（承诺 12-12，排期 12-20，用户 H45/H46 已裁留 12-20 ⇒ ok）。
- **自证**：`promise-check.py --selftest` **13/13 PASS**；doctor §66 含必红夹具/必绿夹具/反作弊（掏空副本必绿）
  全绿；`scripts/doctor/66-promise-check.sh` 直跑 rc=0（1 warn = P01 待裁）。

## §1 用户待裁（本轮上报）

**H58（TASKS/HUMAN.md §A）= 是否提前 M8 mdss v8 排期**：
- 现状：v8 已备料（per-variant 限制 + 5 位维护者 CC 补齐），但尚未投递，Krzysztof 已问「code 在哪」。
- 频率门实测（`scripts/send/rate.py --check`）：2026-12-16 四键 BLOCKED（camss v3 用满）、
  12-17 被 wcn7861-bt v6 独占；**12-18 全键 clear 且为最早可行日**。
- 推荐：**维持 2026-12-18**；用户只须裁「维持」或指定日期；裁后把 P01 的 escalation 改为
  `user:<date>:<裁决>`（同日写进 SENT/报告）。

## §2 文件与读数

- 新件：`scripts/promise-check.py`（selftest 13/13）、`scripts/doctor/66-promise-check.sh`、
  `versions/promise-ledger.tsv`（2 行）、`TASKS/HUMAN.md` H58、`.pi/AGENT-OPS.md` §7 一段。
- 接线：`scripts/check-doctor.sh`（ALL/FAST 加 66）、`versions/doctor-domains.tsv`（mail 域加 66）、
  `scripts/README.md` 重新生成（606 入口）。
- 真跑：`python3 scripts/promise-check.py --today 2026-12-16` ⇒ rc=0，`ok=2 warn=1 fail=0`。
- 门跑：`bash scripts/doctor/66-promise-check.sh` rc=0（A1/A2/A3 + S1 红/S2 绿 + X 反作弊全绿）。
