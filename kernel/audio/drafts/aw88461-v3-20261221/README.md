# aw88461 v3 —— 可发件备料（cover + 11 枚；**未投递、未申请批准**）

> 状态（2026-12-21）：处理了 2026-12-20 的 v2 实发系列收到的 3 封 sashiko 机器人评审
> （MIDs `sashiko-outbox-280069/280074/280078@kernel.org`，1 Medium + 2 Low），
> 产出完整 v3 系列并在基线 `f8943fa8851c` 上过 G1–G9 本地门。
> 分诊报告 = `kernel/audio/reports/aw88461-v2-sashiko-triage-20261221.md`。
> v2 实发原件保留在 `kernel/audio/drafts/aw88461-v2-20261220/`，未动。

## 1. v3 相对 v2 改了什么（逐条对 3 封评审）

| 评审 | 位置 | 成立性 | v3 改动 |
|---|---|---|---|
| M280078 Medium：`aw88461_recover()` 无 reset 时提前返回，连 `aw88461_apply_seq()` 的软复位也跳过 | 0003 | 成立（代码层缺口；软复位能否清 SYSST 粘滞位**未证实**，需上机/手册） | `recover()` 不再早退；只把 GPIO 脉冲放 `aw88461_hw_reset()`（无 reset 即早退），之后始终跑 `apply_seq()` + I2SCTRL1 恢复 + `down()`；注释/提交信息同步改写，不再声称「无复位可走」 |
| M280078 Low：probe 无 reset 仍 `devm_add_action_or_reset()` 空回调 + 睡 3.0–3.7 ms | 0003 | 成立 | 新增 `aw88461_hw_reset()` 无 reset 早退（跳过脉冲与两次延迟）；devm 复位动作仅在 `amp->reset` 存在时注册；probe 改调 helper |
| M280074 Low：0006 缺 `Fixes: e316e097ee60` | 0006 | 成立 | 0006 补 `Fixes: e316e097ee60 ("ASoC: codecs: aw88461: add the Awinic AW88461 speaker amplifier driver")` |
| M280069 Low：`enum aw88461_delay_us` 的 `AW88461_1000_US` 式命名只表时长、不表用途；`usleep_range()` 留有裸 `+200/+500` slack | 0007 | 成立 | 改为按步骤命名（`AW88461_MUTE_DELAY_US`、`AW88461_PLL_LOCK_TIMEOUT_US`、`AW88461_READY_TIMEOUT_US`、`AW88461_POLL_INTERVAL_US` 等 12 个），slack 也具名（`AW88461_DELAY_SLACK_US` 等 4 个）；**数值不变** |

排序/形态不变：cover + 11 枚，fixes 先行（0001–0005）、cleanups 之后（0006–0011）。
0001（dt-bindings）分仓后原只存在 `kernel/dts/drafts/aw88461-v2-20261220/series/`，
本目录按「v3 自包含」复制一份进 `series/`（字节与 v2 相同，SHA256SUMS.series 已记）。

## 2. 本地门（2026-12-21 现跑，读数原样）

| 门 | 命令 | 读数 |
|---|---|---|
| G1 正向落地 | fresh worktree @ `f8943fa8851c`，`git am --keep-cr series/0001..0011`（绝对路径） | **rc=0**，11 个 commit；落地 `HEAD^{tree}=c217a5d46f063d81106bd85ec6400bc5276ee4a0`，与备料分支 `aw88461-v3-20261221` 逐字节相同 |
| G2 checkpatch | `perl <base>/scripts/checkpatch.pl --strict --no-tree --ignore=UNKNOWN_COMMIT_ID <绝对路径每封>` | **12/12 `0 errors, 0 warnings, 0 checks`**。裸跑（不加 `--ignore`）时 0001/0002/0003/0004/0006 各 1 条 `WARNING: Unknown commit id`（`2f1e8c7f7cd3`/`e316e097ee60` 在 broonie/sound for-7.5，本地浅代理树无对象，属预期）；负对照：在 0003 加一个行尾空格后同命令报 `ERROR: trailing whitespace`（证明 `--ignore` 只放过该已知项） |
| G3 编译 W=1 | `make O=/tmp/aw88461-v3-build ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- defconfig` + `-m SND_SOC_AW88461`；`make ... W=1 sound/soc/codecs/aw88461.o` | **rc=0**，`CC [M] sound/soc/codecs/aw88461.o`，日志零 `warning:`/`error:` |
| G4 dt_binding_check | `PATH=~/.local/bin:$PATH make ... dt_binding_check DT_SCHEMA_FILES=Documentation/devicetree/bindings/sound/awinic,aw88395.yaml` | **rc=0**（SCHEMA/CHKDT/LINT/STYLE/DTEX/DTC 全过） |
| G5 提交信息 | `python3 kernel/upstream/scripts/msg-style-check.py series/` | **12/12 GREEN**（`VERDICT: GREEN`，cover 3 段） |
| G6 SoB | 每封首个 `---` 前 `grep -c '^Signed-off-by:'` | 12/12 = **1** |
| G7 AI 披露 | 披露行在首个 `---` 之下 | 12/12 ✓（cover 47→48；单封同 v2 结构） |
| G8 ASCII | `LC_ALL=C grep -P '[^\x00-\x7F]' series/0*.patch` | **0 命中** |
| G9 mailinfo | `git mailinfo <msg> <patch> < series/0*.patch` | 12/12 取到 Author/Email/Subject/Date |
| G10 数值保持（0007） | v2/v3 全文件 usleep/poll 元组展开比较 | 所有调用点元组相同；仅因 probe/recover 共用 `aw88461_hw_reset()` 少 2 个重复调用点（v2 的 probe 2 个 sleep 在无 reset 时不再睡） |

编译配置与产物：
- `.config`：arm64 `defconfig` + `CONFIG_SND_SOC_AW88461=m`（`CONFIG_SND_SOC_AW88395_LIB=m`）。
- 工作树：`kernel/cache/trees/active/aw88461-v3-20261221`（== `~/elden-cache/trees/...`），
  分支 `aw88461-v3-20261221`，base `f8943fa8851c` + 11 commit。

**未做 / 需上机**：
- **无 RSTN 的板本机没有** ⇒「软复位（`ID=0x55aa`）是否真能清掉 SYSST 粘滞故障位」仍是**未证实**；
  Medium 修复只是不再跳过唯一的复位路径（保守、有 reset 的板行为不变），不等于已在硬件上验证无 RSTN 故障恢复。
- 未跑上机播放回归（本机板有 RSTN；v3 对有 RSTN 路径只改调用形式，延时数值不变）。
- `send-gate.sh check` / `--request` / `approve` / `send` / `--yes` 均**未跑**；无 receipt、无批准、未记录频率台账。

## 3. 频率/日期准备（真源 `kernel/upstream/versions/send-log.tsv`）

- v2 实发：2026-12-20T03:05:39Z，族键 `family:aw88461-followup`。
- **最早可发**：`2026-12-22T03:05:39Z` 之后（同族两版间隔 ≥2 天）。
- 2026-12-21 日层：**BLOCKED** 3 键（`devicetree@vger` / `linux-kernel@vger` / `kernel.org`，
  由 2026-12-21T08:13:50Z `elden-dts-v13-20261209` 占；见 `logs/rate-checks-20261221.txt`）。
- 2026-12-22 `--no-pace`：**9 键全 clear**（含 `linux-sound@vger` 窗口 7 天 1/2）。
- 已知预检坑（v2 PLAN 已记）：`rate.py` 的家族间隔层用**真实 now**，2026-12-21 提前用
  `--date 2026-12-22` 预跑会假红 `PACE-BLOCKED family:aw88461-followup`；**发当日现跑**即消失。
- 收件面与 v2 相同（To `broonie@kernel.org` + Cc 10 个地址含 Marco Giunta；`SEND.conf` 已写
  `SERIES_NAME=aw88461-followup-v3-20261221`，剥完同族 `family:aw88461-followup`；
  `PATCH_VERSION=3` 供门校验 `[PATCH v3`）。
- 发当日仍须现跑：`kernel/upstream/scripts/send-gate.sh check --series kernel/audio/drafts/aw88461-v3-20261221
  --base f8943fa8851c --tree <干净 worktree>` → `request` → 用户 `approve` → `status` → `send`（`--yes` 才真发）。
  发前须由用户二次核对（外发审批闸）；本备料不碰设备、不外发、不 commit/push。

## 4. 指针

- 分诊报告：`kernel/audio/reports/aw88461-v2-sashiko-triage-20261221.md`
- v2 实发记录：`kernel/audio/drafts/aw88461-v2-20261220/SENT.md`
- 计划件：本目录 `PLAN.md`
- 频率读数：本目录 `logs/rate-checks-20261221.txt`
