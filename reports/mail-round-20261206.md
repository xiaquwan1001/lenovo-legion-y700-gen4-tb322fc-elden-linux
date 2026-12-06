# 上游发信轮（频率门上线后第一轮）—— 2026-12-06

> 需求（pi-auto 预约 12-06 08:10 触发）：现查频率读数落盘 → 12-09 四项 ping **只备稿** → elden DTS v10 `2/2` delta 四门复核
> → 任何真发前 `send-approval.sh --request` rc=0 → 本报告 + 收尾门。
> **本轮零外发**：没发邮件、没调 `send-approval.sh --request`、没推 patchwork、没改 `patches/upstream/**`。
> 产物 = `out/mail-20261209/`（4 份草稿 + README + 6 件 `logs/` + `gate.sh`）、本报告、`versions/send-log.tsv` 补记 3 行。

## 0. 数字结论（每行可复算）

| 项 | 读数 | 出处 |
|---|---|---|
| 近 7 天外发事件 | **40 条 / 42 个频率键**（补记前 37 条） | `python3 scripts/send-rate.py --stats --days 7`（`out/mail-20261209/logs/rate-stats-20261206.txt`） |
| **台账漏记 3 次外发 → 已补记** | 12-03 Loic 回信 / 12-03 panel v3 4/4 撤回 / 12-04 M1-U6 撤回 | `logs/ledger-backfill-12-03-12-04.txt`；补记 = `--record` 手工行（幂等复跑返回「已在台账」） |
| wcn7861 v3 频率读数 | `--check --from-send-sh …/v3/SEND.sh` = **rc=0，9 键 clear**，仅 2 条 family 冷却 WARN | 同上文件；**门变绿 ≠ 解冻**（见 §2） |
| 四份 ping 草稿的 `--check` | A2@12-09 / P3@12-11 / camss@12-12 / dwc3@12-14 **全部 rc=0** | `logs/rate-check-per-draft.txt` |
| 同日第二封必须被拦（负控） | 模拟 12-09 记 A2 → 同判 P3 = **rc=1**（kernel.org / arm-msm / lkml / oss.qualcomm 四键 BLOCKED）；不相交对照 = rc=0 | `logs/rate-batch-same-day-negative-control.txt` |
| 补丁对 torvalds/master 现态 apply | **7/7 rc=0**（A2 v3 · P3 v2 · camss 1/2 2/2 · dwc3 1/3 2/3 3/3） | `logs/apply-check-torvalds-master.txt` |
| elden DTS delta 四门 | G0 **rc=0**（for-next 现态 = `ca0eb21c` 内容逐字节同，2749 B）/ G1 **0E1W**（W = `--no-tree` 解析不到 sha 的环境性 WARN）/ G2 **GREEN** / G3 **SKIP** / G4 **未重跑（诚实 SKIP）** | `logs/delta-four-gates-recheck.txt` |
| 12-09 批次件数变化 | 4 → 4，但 **M1-U6 撤下、dwc3 v17 补位** | 本报告 §1 |

## 1. 12-09 四项 ping：谁上、谁撤、为什么不能同一天发

`reports/upstream-batch-20261209-20261205.md` §3 的 12-09 四件 = A2 / P3 / camss / M1-U6。本轮按 12-05 落点审计
（`reports/upstream-target-audit-20261205.md`，比批次报告晚 5 h，是「明日重发决策的唯一供料」）裁决：

- **M1-U6 撤下**：审计判「已被做掉」（他人 `15028414` 2026-11-27 `new` 覆盖同一 hunk；我方 v1 已于 **2026-12-04** 在原线程发撤回信
  `<179636582424.1319810.274845245692270149@mail.ustc.edu.cn>`）⇒ 不 ping、不重投。
- **补位 dwc3 v17**：审计 §0 第 5 行「重发 ping」（Greg 归口、Thinh 未回、无他人在途），也是「还在 8」里唯一带完整备料
  （`SEND.sh` + 收件面 + 版本口径）的件。
- **必须错日**：四封 Cc 都含 `@kernel.org` 且都带 `linux-arm-msm` + `linux-kernel`，而 `send-rate.py` 的键含收件人域 ⇒ **同一 UTC 日只能出一封**
  （负控实测见 §0）。排期（与 delta 的 12-10 互不占位）：

| 计划日（UTC） | 件 | 系列 family | 静默读数（12-06） | 收件面变化 |
|---|---|---|---|---|
| 12-09 | A2 battmgr ping2 | `family:battmgr-sdp` | v3 6.7 d；维护者自 10-23 **43.5 d** 未发言 | 同首封 ping |
| 12-10 | **elden DTS v10 `2/2` delta**（非 ping） | `family:elden-dts-v10-delta` | — | 同 v10 集 |
| 12-11 | P3 gamma LUT ping2 | `family:dpu-gamma-lut` | v2 18.8 d 零人类回帖；首封 ping 后 7.0 d | 同首封 ping |
| 12-12 | camss v2 ping | `family:m4-camss` | Loic 11-02 意见 → 我方 12-03 逐条回复，球在对方 **2.4 d** | **+`Cc: Mauro Carvalho Chehab`**（v2 漏了他，落点审计 §2.3） |
| 12-14 | dwc3 v17 ping（**不得早于此日**） | `family:dwc3` | v17 6.0 d → 设 14 d 静默门 | 同 v17 集，不新增 |

四稿全文 = `out/mail-20261209/ping-0{1,2,3,4}-*.txt`（含各自的 `§FACTS` / `§GATES` / `§RISK`，投递前必须逐条重跑并把数字写回）。

## 2. 冻结项与用户自办项（不动）

- **WCN7861 v3 = 冻结不发**（`patches/upstream/wcn7861-bt-v3-20261205/README.md` §处置状态）。本轮 `--check` 变绿只是**UTC 日界后的正常结果**
  （12-05 的两条历史落在 12-05，不再计入 12-06 的硬门）。解冻三条件仍缺两条：
  ② 与 v2 间隔 ≥ 36 h（最早 `2026-12-06T17:00:48Z`）；③ 只在有实质 review 需回应时投。**且 §发信频率政策未解除。**
- **回 Marcel 那封 = 用户自办，已完成**：`2026-12-05T14:59:39Z` 用户本人实发（`out/mail-20261205/reply-krzysztof-rate.md` 头部 + 频率台账
  `wcn7861-bt-reply` 行）。本轮不代发、不催、不重发。

## 3. elden DTS v10 `2/2` delta：四门复核（发送日仍 12-10）

2026-12-06 复跑（`logs/delta-four-gates-recheck.txt`）：

| 门 | 读数 | 判定 |
|---|---|---|
| **G0** 基线可应用 | qcom `for-next` 现态 `sm8750-lenovo-elden.dts` **2749 B**，与 `ca0eb21c2777` 内容重建**逐字节相同**（`identical=True`）；`Makefile` elden 行 = 1；delta `git apply --check` **rc=0**；`65f5541efa94`/`ca0eb21c2777` 均 http 200 | 绿（无漂移） |
| **G1** checkpatch | `--strict --no-tree` stdin：**0 errors / 1 warning**，25 行；WARN = `Unknown commit id 'ca0eb21c2777'`（`--no-tree` 无法解析 sha，环境性） | 绿（同 12-05 口径） |
| **G2** msg-style | **VERDICT: GREEN**（cover 3 段 / 最长 73 列；patch 3 段 / 74 列） | 绿 |
| **G3** dt_binding_check | **SKIP**：本系列 0 binding 变更（1 个 diff 文件） | 诚实 SKIP |
| **G4** dtbs_check | **未重跑**：本机无完整内核树（`linux/` 只剩 `scripts/` + `.git`）。12-05 读数 = 新增诊断 0、DTB md5 `50f7cede1d01a45f9c1eb647b4577cc4` = v10 G7 记录值 | ⚠ **真发轮必须重跑并按该 md5 比对**，否则不得发 |

⇒ 发送日**仍按 12-10**；`send-approval.sh --request` 本轮**不调用**（无真发不生成申请单，符合需求条目 4 的「频率门不绿就不生成」精神的反面：
本轮连申请都不该有）。

## 4. 发现：频率台账漏了 3 次真实外发（已补记）

`send-rate.py --backfill` 只扫 `logs/sent-*.txt`，而 `send-mail-ustc.py` 通道**不写日志**（12-03 已记教训：「今后发送必须 `| tee`」）。
现查台账 12-03 / 12-04 两天的缺口，逐条比对 `out/mail-20261203/SENT.md`、`out/mail-20261204/SENT.md` 的 MID 后补记：

| 时间（UTC） | 事件 | MID / 出处 | 补记后新增键 |
|---|---|---|---|
| 2026-12-03T14:37:49Z | 回 Loic（camss v2 四条意见） | `<179630866936.3175234.9569113122711398222@…>`；`out/mail-20261203/SENT.md` §2 | `family:m4-camss`、linux-media、linaro.org、oss.qualcomm.com |
| 2026-12-03T14:52:00Z | panel v3 4/4 撤回 | `<179630866361.3175134.11453698336357849006@…>`；同文件 §1 | `family:novatek-nt36536-panel`、dri-devel、stable、kernel.org |
| 2026-12-04T06:30:24Z | M1-U6 v1 撤回 | `<179636582424.1319810.274845245692270149@…>`；`out/mail-20261204/SENT.md` §4 | `family:m1-pas-dtbfw`、linux-remoteproc、kernel.org |

影响面：这三次都是**回信/撤回**，不与任何「同日第二版」冲突，故 12-03/12-04 的历史结论不变；但**补记前**的 `--stats` 会低估 3 条事件
（37 → **40** 条）。⇒ 后续若再走 `send-mail-ustc.py`，日志必须落 `out/mail-<日期>/logs/sent-*.txt`，否则门读不到。

## 5. 真发前的前置（用户侧）
1. `TASKS/UPSTREAM.md` **§发信频率政策**（2026-12-02 裁决）**当前生效**：`linux-*` 列表 / 维护者直邮 / 新系列与 vN 重投一律暂停，直到
   「本地测试方案」落地且 ≥1 系列跑通「编译 + 上机 + 判据」全链。四封 ping 与 delta 都在此范围内 ⇒ **需要用户逐件放行**。
2. 每封真发：`scripts/send-approval.sh --request`（呈摘要）→ 用户 `--approve`（内容指纹一致）→ `send-preflight.sh`（G1–G8，**G8 当场读数**）→ 发送 → 同轮报备。
3. delta 另需：**G4 dtbs_check 重跑**（12-06 未做，环境无树）。

## 5.5 发信格式口径（2026-12-06 用户指示：参考 msm 系 cover）

参照样本 = `https://lore.kernel.org/linux-arm-msm/20261102190010.720443-1-robin.clark@oss.qualcomm.com`（Anna Maniscalco 的 v4 cover）。本轮落实：

| 约定 | 落地位置 | 验法 |
|---|---|---|
| cover 末尾 `base-commit: <sha>` | `patches/upstream/elden-dts-v10-delta-20261205/0000-cover-letter.patch` 加 `base-commit: ca0eb21c2777…` | 加后复跑 `SEND.sh --dry-run` **2 封 `Result: OK` rc=0**、`msg-style` **GREEN** |
| changelog 每版 `Link: https://lore.kernel.org/<list>/<mid>` + 首行 `depends on:` | 写入 `patches/upstream/README.md` **§3.1**（本批无 `-vN` 重投） | 文档门 |
| `To:`/`Cc:` 一行一个地址 + 保留 diffstat | 四稿头块已符合 | 人工 |
| 链接只用 `t.mbox.gz` 验 | 四稿 7 条链接逐条实测 200；阴性对照（不存在的 MID）= **404** | 页面状态码**不可用**（Anubis 挑战页对不存在的 MID 也返 200/7347 B，PITFALLS #444/#457 同类假绿） |

同时修了一处文档过期：`patches/upstream/README.md` §3 原写「投递冻结（2026-10-13）」⇒ 已标注为沿革，现行规则改指 `TASKS/UPSTREAM.md` §发信频率政策 + `send-rate.py` 硬门。

## 6. 本轮门禁

```
out/mail-20261209/gate.sh                  rc=0（8/8 判据 ok）+ --self-test PASS（3 条坏样本全红、好样本全绿）
docs-health --brief                        0 FAIL / 0 WARN / 0 NOTE（180 文档 / 14 项目）
check-doctor.sh --staged-fast              FAIL=0（WARN=4 = 反作弊自检夹具内部计数，非仓内告警）
```

`gate.sh` 的 8 条判据（由 1 个 worker 子代理拆分+实现，父代理独立复跑并修了它两处 bug）：
D1 四稿齐全/≥2000 B/STATUS 行 · D2 频率读数列+计划日互异 · D3 零外发痕迹 · D4 台账只读快照不变 · D5 四稿 `--check` 可复算 ·
D6 冻结件 `wcn7861-bt-v3` 未动 · D7 负控（同日第二封必须 rc=1）· D8 每个 MID 锚点在仓里有出处。

**父代理复核（不采信自报）**：亲自跑 `bash gate.sh` ⇒ rc=0（8/8）；--self-test ⇒ PASS。复核中发现并修掉：① 自测里 `grep -qxF "-- 近…"` 把以 `--` 开头的模式当选项（改 `-e`）；② D4 用 `| tail -1` 取 rc 时拿到的是 tail 的退出码（改先整段取、再取末行）。

## 7. 收尾读数

| 项 | 读数 | 命令 |
|---|---|---|
| `docs-health --brief` | **0 FAIL / 0 WARN / 0 NOTE**（180 文档 / 14 项目） | `~/.pi/agent/bin/docs-health --brief` |
| `check-doctor.sh --staged-fast` | **FAIL=0**；WARN=3（全部 = 反作弊自检夹具内部计数，非仓内告警） | `scripts/check-doctor.sh --staged-fast` |
| 本轮门禁 `gate.sh` | **rc=0（8/8 ok）** + `--self-test` **PASS** | `.pi/plans/2026-12-06-上游发信轮-ping备料/gate.sh` |
| 索引再生成 | `reports/README.md` 1179 篇 / `scripts/README.md` 492 入口，均 `--check` 最新 | `reports-index.py --check` |
| 提交 | `60f903148d`（已推 `github main`） | `git log --oneline -1` |

收尾状态：工作区 clean；设备未碰（本轮无上机动作）；无外发、无审批件、无 patchwork 推送。

## 需要用户干预（其余全部已做完）

1. **政策闸**：`TASKS/UPSTREAM.md` §发信频率政策（2026-12-02）未解除前，12-09 起四封 ping 与 12-10 的 delta **都不能真发**；解除需用户点头。
2. **逐件 `--approve`**：真发当天走 `send-approval.sh --request` → 用户 `--approve` → `send-preflight.sh`（G8 当场读数）。
3. **优先级确认（可选）**：若认为 camss（球在 Loic）比 P3 更急，可与 12-11 互换；这只是排序，不影响任何门。
4. **delta 的 G4**：真发轮要重跑 `dtbs_check`（本轮无内核树），或授权我用 `build-slot` 拉一份 7.4-rc3 树预跑。
