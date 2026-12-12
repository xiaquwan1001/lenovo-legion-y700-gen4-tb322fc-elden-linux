# aw88461 v2 —— 计划件（**未开工、未投递**；最早 2026-12-18 UTC）

> 状态：**只有计划与已备料片段，没有可发的系列**。2026-12-12 用户裁定「允许并入」⇒
> 原定 **12-13 的 aw88461 两件（B23）取消独立发送**，并入本 v2 一次性重投。
> 依据 = `reports/aw88461-marco-review-r82-20261212.md` §0/§4 与已发出的回信 `out/mail-r82/SENT.md`。

## 1 为什么并入（一句话）

回信已对 Marco 承诺「v2 不早于 2026-12-18，且拆系列、0003 拆三枚、I2SEN 全删、撤 0004」；
12-13 单发一枚 follow-up 会与这条承诺自相矛盾（同一族 48 h 内再投 + 他明确要求 slow down）。

## 2 时间线与频门（真源 `out/mail-20261209/CALENDAR.tsv` + `scripts/send-rate.py`）

| 项 | 值 |
|---|---|
| 已发 | 2026-12-11T03:58:26Z 11 枚（族 `aw88461-followup`） |
| 回信 | 2026-12-12T00:37:30Z（`reply` 类，不占族额度） |
| **v2 最早** | **2026-12-20**（信里承诺「不早于 12-18」；12-18 已排 `ping-07-coresight`、12-19 已排 `ping-01-a2-battmgr`，两者 Cc 都含 `linux-kernel@`/`kernel.org` ⇒ 12-20 = 原留给 aw88461 0011/0012 的日位） |
| 族名 | 频门命令必须写 `--series aw88461-followup-v2-20261220`（目录名剥日期会落到 `aw88461-followup`，仍是同族；不许写本目录名 `aw88461-v2-20261220`，剥完是 `aw88461-v2` = 新族，族间隔层静默放过） |
| 独占日 | 当天不得再排别的 series（每封都 Cc `linux-kernel@` / `kernel.org`）；发日以当日 `send-rate --check` 现算为准（若当日仍有冲突则顺延到下一个空日） |
| **12-20 双占已裁（2026-12-12 用户选方案 A）** | v2 **留 2026-12-20**；**M8 mdss v6 改 12-23**（`TASKS/UPSTREAM.md` §7 已改）。依据：12-23 日层 `--no-pace` 对两件均 clear；v2 晚于 12-20 会多积 3 天而 M8 无评审时限 |

**频门已知脾气（不是本件的 blocker，别误判）**：`send-rate.py` 的**间隔层**（`family:`，≥2 天）用**真实 now** 算、不看 `--date`
⇒ 今天（12-12）预跑 `--date 2026-12-20 --series aw88461-followup-v2-20261220` 会报 `family:aw88461-followup PACE-BLOCKED`
（因为 now−12-11 只 1 天）。**这是预检语义的坑，不是真被拦**：发当日 now=12-20 时该键自然会变 clear。
判据口径：**「日层/窗口层」按 `--date` 判；「间隔层」只能发当日跑**。若要提前锁日期，用 `--no-pace` 专看日层 + 手工核间隔。

## 3 v2 必含（`reports/aw88461-marco-review-r82-20261212.md` §4 的 8 条，逐条销账）

1. 0002：删全部 I2SEN 动作，只留 I2SCTRL1 字段化；
2. 0003 **拆三枚**：`reset-gpios` 可选 / 默认 ACF 文件名 / **DVDD 用 `devm_regulator_get_enable()`（非 optional，不早退）**；
3. 撤 0004（`select FW_LOADER` 保留）；
4. 真 bugfix 补 `Fixes:`（`e316e097ee60` driver / `2f1e8c7f7cd3` binding；其余现查）；
5. 删 LLM 味注释（清单见 §4 第 5 行）；
6. 延迟宏改 `enum`（照 `aw88261`），去重复宏与 AMPPD 误用；
7. 节奏：≥12-18、独占日、cover 写「在哪台硬件上测了什么」；
8. `aw88461_shutdown()`：**无 RSTN 的板**走 `aw88461_stop()`（= 本目录 `parts/` 那枚）；有 RSTN 的板不动。

## 4 已备料片段（`parts/`）

| 件 | 来源 | 用途 |
|---|---|---|
| `parts/0001-ASoC-codecs-aw88461-fix-the-DVDD-lookup-and-the-RSTN.patch` | 复制自 `patches/upstream/aw88461-followup-fix-20261213/`（原件与其 10 门读数留在原目录，**不删**） | 第 8 条 + DVDD 一半的现成实现，v2 里可整段吸收（也可只用其中 hunk） |
| `parts/SHA256SUMS` | 现算 | 防两份副本漂移（`cd parts && sha256sum -c SHA256SUMS`） |

对照基线（**不采**的替换语义，只作参考）：`patches/upstream/aw88461-v2-20261213/`。

## 5 进度（2026-12-12 09:xx CST）

- [x] 出件：cover + 11 枚（`series/`），fixes 先行 / cleanups 之后；`git am` 正向落地 rc=0、落地树 = `d7d447e56942…`（12:1x 改 0007 后重跑）
- [x] 门：checkpatch `--strict` 0E/0W、`dt_binding_check` rc=0、`msg-style-check.py` 12/12 GREEN、`W=1` 编译 rc=0、SEND.sh 静态面全过（读数 `README.md` §2）
- [x] **上机**（2026-12-12，`BOARD-TEST.md`）：同源树同 config 建核 + `fastboot boot` 零写盘；两颗功放 probe 成功、
      `dvdd` 走 dummy regulator（0005 的目标行为）、`hw:0,0` 连播两次 rc=0、寄存器 `0x0311/0x7240` → `0x0100/0xd343`、
      dmesg 无 start/PLL-lock/fault
- [x] 清 cover 的 `TODO(board)`（换成真读数；`SEND.sh` 现在 rc=0）
- [x] **0007 改回纯命名**（10 ms / 100 ms 不变，5 ms 与 100→20 ms 两处数值改动都撤）+ cover 重写 267 词（2026-12-12 12:1x，用户意见）
- [ ] `send-approval.sh --request` → 用户批 → 当日三闸（`send-rate` 现算日期 + preflight + 收件/订阅复核）→ 实发
- [ ] 发完：`out/mail-*/SENT.md`、patchwork/lore 回读、`send-rate --record`

工作树（备料用，未提交回主仓）：`~/elden-cache/trees/active/aw88461-v2`，分支 `aw88461-v2-20261220`，
base `f8943fa8851c` + 11 个 commit（`git log --oneline f8943fa8851c..HEAD`）。

## 6 12-13 日位已清（本目录存在的目的之一）

- `.pi/pending/ledger.jsonl` B23：`trigger.date` 12-13 → **2026-12-20**（condition 改为「v2 出件且当日独占」）。
- `out/mail-20261209/CALENDAR.tsv`：新增注释行记录「12-13 aw88461 日位撤销，并入 v2」。
- `TASKS/UPSTREAM.md` M4-a′ 行已改口径。**12-13 不再有任何 aw88461 发送动作。**
