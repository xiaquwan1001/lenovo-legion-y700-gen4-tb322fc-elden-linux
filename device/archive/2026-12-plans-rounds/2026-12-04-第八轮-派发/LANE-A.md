# LANE-A 回执（通信与上游评审，常设）· 2026-12-04 c 轮

L1 = researcher（本文件作者）；L2 = 3 个 worker（模型 `custom.ustc-pool/ustc-glm`，同步 await，逐个派发）。
窗口：**2026-12-04T01:22:00Z → 02:45:03Z UTC（≈83 min）**；L1 复核时点 `02:5xZ`。

## 1. worker 清单与产物

| L2 | 任务 | 产物 | 回执要点 |
|---|---|---|---|
| A1 | D10 i 轮只读巡检 | `reports/d10-monitor-20261204-c.md`（+`TASKS/dim/D10.md` 表尾 +1 行） | 窗内人类 **0**；USTC IMAP 三箱窗内 2/1/0 全 bot（人类 0）；patchwork 窗内评论 1（sashiko）；GitLab 人类 note **0**；需我方动作 4 条（需批 2） |
| A2 | 机器人评审 g 轮全扫 | `reports/bot-review-sweep-20261204-c.md` | self-test 34/34（改前版）；全扫 **rc=3**、60 目标 / 未核 35 / 结论 60、未处理 **H0·M1·L0** |
| A3 | 工具债（net_get 空 body + key 迁移机检） | `scripts/bot-review-check.py`（改）+ `archive/20261219-reports-old/bot-review-tooling-20261204.md` | self-test **34/34 → 39/39**（+5）；`net_get` 三文案分离；`--key-migration-audit` 默认关、**仅旧口径 0** |

## 2. L1 复核（独立重跑，详见各报告末节「L1 复核」）

- `bash .pi/plans/2026-12-04-第八轮-派发/gate.sh --lane a` ⇒ **rc=0**（3 产物齐；`零外发`/`窗口…UTC`/`IMAP`/`self-test` 四个 grep 全命中）。
- 抽样1（panel v2 归档）：`curl -sS .../patches/15052584/` ⇒ `id 15052584`、`msgid <20261204011210.2494057-1-…>`、`state new`、series `1231256` **v2** ⇒ **与 A1 逐字一致**。
- 抽样2（三箱真 UID）：`M.uid('SEARCH ALL')`+`FETCH BODY.PEEK[HEADER]` ⇒ INBOX 尾 UID **1723412763/764/765**、Junk **1733627722**、Sent **1723786614**。
  ⇒ **抓出 A1 一处口径错**：首稿把 **seq 当 UID**（`10803/10804/228/501`）；已在报告 §② 就地改真 UID 并加「口径更正」。窗内封数 2/1/0 与「全 bot、人类 0」经 UID 接续复核后**仍成立**。
- 抽样3（工具债）：`--key-migration-audit` 全扫独立复现 `台账 112 key / 新口径命中 59 / 仅旧口径 0 / 无法映射 0`、rc=3 ⇒ 与 A3 一致；`python3 ... --self-test` **39/39 rc=0**。
- A2 的 34/34 是 A3 改前的数；改后 39/39，关键计数（60/35/60/1）在改后版本上**逐项复现** ⇒ 其报告 §⑪ 第 3 条保留意见已消解。

## 3. 越界 / 零外发

- 越界：**空**（lane A 只动 `TASKS/dim/D10.md` 表尾一行、`scripts/bot-review-check.py`、3 份新报告）。
  `git diff --quiet -- patches/upstream/` 通过；`TASKS/UPSTREAM.md`/`TASKS/G1.md`/`TASKS/G2.md` 未动；未跑 `vk-identity.py`；未碰设备（无 ssh/adb/fastboot）。
  `git status --porcelain` 里其它条目（`scripts/send-preflight.sh`、`scripts/droidloom-*`、`out/atl-*`、`TASKS/next/T106.md` 等）属 lane B/C/D，非本 lane。
- **零外发（lane A 全 round）**：无 SMTP、无 issue/MR 评论或状态变更、无 `git push`、无任何写 API（`glab`/`gh` 写、`curl -X POST/PUT/DELETE` 全未用）；`--record` 未执行（建议清单在 sweep §⑨）。

## 4. 待 L0 / 待用户（≤3 条）

1. **需批**：sashiko 在 panel v2 上的 1 条 `[Medium]`（race：`prepared`/`enabled` 检查在 `follower_lock` 外 + `prepare_failed` 早退可跳过 unprepare）A2 判 **成立** ⇒ 是否出 **v3**（改法建议 = `prepare_failed` 检查挪进 `!prepared` 分支、两处检查挪进锁内）。
2. **需批**：fd.o `wayland-protocols#343` 改描述去 phosh/phoc 死链 + 对 RAOF/agx 两分法表态（b 轮结转，窗内无新 note，仍待批）。
3. **登记决策**：`--record` key `a03a53c6bd7a6b3d`（panel v2 Medium）+ 是否把「46 逻辑系列 / any-new 26」定为在飞口径（b 轮 13 的口径分裂，见 D10 报告 §④）。
