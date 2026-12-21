# aw88461 v3 —— 计划件（**未投递、未申请批准**；最早 2026-12-22T03:05Z）

## 1. 目的

2026-12-20T03:05Z v2 系列（cover + 11，`aw88461-followup-v2-20261220`）发出后，
sashiko 机器人于 03:12 / 03:14 / 03:16Z 回了 3 封评审（1 Medium + 2 Low）：

| MID | 补丁 | 级别 | 摘要 |
|---|---|---|---|
| `sashiko-outbox-280078@kernel.org` | 03/11 | Medium | 无 reset 时 `aw88461_recover()` 早退，连 `aw88461_apply_seq()` 的软复位也跳过 |
| `sashiko-outbox-280078@kernel.org` | 03/11 | Low | probe 无 reset 仍注册空 devm 动作并睡 3.0–3.7 ms |
| `sashiko-outbox-280074@kernel.org` | 06/11 | Low | 缺 `Fixes: e316e097ee60` |
| `sashiko-outbox-280069@kernel.org` | 07/11 | Low | 延迟常量按数值命名不表用途；slack 是裸字面量 |

只读分诊（逐条成立性 + 证据 + 处置）见
`kernel/audio/reports/aw88461-v2-sashiko-triage-20261221.md`。
本目录 = 整改后的完整重投件（v3，形态与排序同 v2：cover + 11，fixes 先行）。

## 2. 改法（只动 3 枚 + cover）

- **0003**：加 `aw88461_hw_reset()` helper（无 `amp->reset` 早退；有则脉冲 + 两段延时）；
  probe 只在有 reset 时注册 devm 动作并调 helper；`recover()` 改调 helper 后始终跑
  `aw88461_apply_seq()` + I2SCTRL1 恢复 + `down()`；注释与提交信息同步（不声称「无复位可走」）。
- **0006**：提交信息补 `Fixes: e316e097ee60 (...)`。
- **0007**：`enum aw88461_delay_us` 改按步骤命名 12 个常量；新增 4 个具名 slack；
  所有 `usleep_range()` / `regmap_read_poll_timeout()` 调用改用新名；**数值一一不变**。
- **0000 cover**：更新「What changed since v2」三条 + v3 编号。
- 其余 0001/0002/0004/0005/0008–0011 语义不动（0001 复制自 `kernel/dts/drafts/.../series/`）。

## 3. 时间线与频门

| 项 | 值 |
|---|---|
| v2 实发 | 2026-12-20T03:05:39Z（`family:aw88461-followup`） |
| **v3 最早** | **2026-12-22T03:05:39Z 之后**（同族间隔 ≥2 天） |
| 2026-12-21 | 日层 BLOCKED（`elden-dts-v13-20261209` 于 08:13:50Z 占 `devicetree`/`linux-kernel`/`kernel.org`） |
| 2026-12-22 | `--no-pace` 9 键全 clear（`linux-sound` 窗口 1/2） |
| 族名 | `SERIES_NAME=aw88461-followup-v3-20261221`（剥完 = `family:aw88461-followup`，与 v2 同族） |
| 已知预检坑 | 间隔层用真实 now：12-21 预跑 `--date 2026-12-22` 会假红 `PACE-BLOCKED`，发当日现跑自然 clear |
| 独占日 | 发当日须再跑 `send/rate.py --check`，若被别的系列占用则顺延 |

频门读数落盘：`logs/rate-checks-20261221.txt`。

## 4. 本地门（2026-12-21 实测）

- G1 `git am` 11/11 rc=0（fresh worktree @ `f8943fa8851c`，tree `c217a5d46f06...`）
- G2 checkpatch `--strict` 带 `--ignore=UNKNOWN_COMMIT_ID` 12/12 `0E/0W/0C`；裸跑仅 5 条
  `Unknown commit id`（上游对象不在本地浅代理树）；负对照行尾空格 → `ERROR: trailing whitespace`
- G3 `W=1` arm64 交叉编译 `sound/soc/codecs/aw88461.o` rc=0、零告警
- G4 `dt_binding_check`（awinic,aw88395.yaml）rc=0
- G5 `msg-style-check.py` 12/12 GREEN；G6 SoB 12/12=1；G7 AI 披露 12/12 tearline 下；G8 ASCII 0 非 ASCII；G9 mailinfo 12/12 OK
- G10 0007 数值保持（元组展开比对，只有 probe 无 reset 少 2 个 sleep 调用点）

## 5. 进度 / 剩余

- [x] 邮件原文取证（mailctl show 15916/15917/15918）+ 分诊报告
- [x] v3 系列出件 + 本地 G1–G10
- [ ] 发当日（≥2026-12-22T03:05Z）：`send-gate.sh check`（干净 worktree `--base f8943fa8851c`）
- [ ] `send-gate.sh request` → 用户二次核对 `approve` → `status` → `send`（`--yes`）
- [ ] 发后：lore/patchwork 回读、`send-gate.sh record`
- **未做**：上机验证（本机板有 RSTN；无 RSTN 板缺失）；软复位能否清 SYSST 粘滞位仍**未证实**。
