# aw88461 v3 —— 已发件记录（cover + 11 枚；**2026-12-22 已投递，2026-12-24 已合入 sound for-7.5**，见 `SENT.md`）

> 状态（2026-12-24）：**已发 + 已进树**（12/12 `Result: 250`；lore 12/12 在档；Mark Brown 2026-12-24T00:27:38Z Applied to broonie/sound.git for-7.5，11/11 commits `9227a99cd9ba..b0a1c8a5ad04`；Krzysztof 回信已发并在档，见 `SENT.md`）。
> 处理了 v2 收到的 3 封 sashiko 评审（MIDs
> `sashiko-outbox-280069/280074/280078@kernel.org`，1 Medium + 2 Low）与 Krzysztof
> Kozlowski 2026-12-22 对 v2 01/11 的真人评审（MID
> `<20261222-gay-tarsier-of-effort-6d988b@quoll>`，seq 16445）；0001 已按评审
> 恢复 `awinic,sync-flag: false`。已在基线 `f8943fa8851c` 上重跑本地门。
> 分诊报告 = `kernel/mainline-next/audio/reports/aw88461-v2-sashiko-triage-20261221.md`（K1 节）。
> v2 实发原件保留在 `kernel/aw88461/audio/drafts/aw88461-v2-20261220/`，未动。

## 1. v3 相对 v2 改了什么（逐条对 3 封评审）

| 评审 | 位置 | 成立性 | v3 改动 |
|---|---|---|---|
| M280078 Medium：`aw88461_recover()` 无 reset 时提前返回，连 `aw88461_apply_seq()` 的软复位也跳过 | 0003 | 成立（代码层缺口；软复位能否清 SYSST 粘滞位**未证实**，需上机/手册） | `recover()` 不再早退；只把 GPIO 脉冲放 `aw88461_hw_reset()`（无 reset 即早退），之后始终跑 `apply_seq()` + I2SCTRL1 恢复 + `down()`；注释/提交信息同步改写，不再声称「无复位可走」 |
| M280078 Low：probe 无 reset 仍 `devm_add_action_or_reset()` 空回调 + 睡 3.0–3.7 ms | 0003 | 成立 | 新增 `aw88461_hw_reset()` 无 reset 早退（跳过脉冲与两次延迟）；devm 复位动作仅在 `amp->reset` 存在时注册；probe 改调 helper |
| M280074 Low：0006 缺 `Fixes: e316e097ee60` | 0006 | 成立 | 0006 补 `Fixes: e316e097ee60 ("ASoC: codecs: aw88461: add the Awinic AW88461 speaker amplifier driver")` |
| M280069 Low：`enum aw88461_delay_us` 的 `AW88461_1000_US` 式命名只表时长、不表用途；`usleep_range()` 留有裸 `+200/+500` slack | 0007 | 成立 | 改为按步骤命名（`AW88461_MUTE_DELAY_US`、`AW88461_PLL_LOCK_TIMEOUT_US`、`AW88461_READY_TIMEOUT_US`、`AW88461_POLL_INTERVAL_US` 等 12 个），slack 也具名（`AW88461_DELAY_SLACK_US` 等 4 个）；**数值不变** |
| Krzk 2026-12-22（v2 01/11）：接受删 `reset-gpios`/`firmware-name` 必填；质疑「`awinic,sync-flag` 是 driver capability 所以放行」的写法，认为错误属性不应扩散到新设备 | 0001 | **成立（评审口径正确）** | 0001 恢复 `awinic,sync-flag: false`（保持 AW88461 约束既有状态），提交信息改为「The AW88461 has no phase-sync input, so keep rejecting awinic,sync-flag for it」；只保留 reset-gpios/firmware-name 可选与 dvdd-supply 修正 |

排序/形态不变：cover + 11 枚，fixes 先行（0001–0005）、cleanups 之后（0006–0011）。
0001（dt-bindings）在 v2 后按 Krzk 2026-12-22 评审修正，已不再等同 v2 原件；
工作树分支 `aw88461-v3-20261221`，base `f8943fa8851c` + 11 commit。

## 2. 本地门（2026-12-22 修正 0001 后现跑，读数原样）

| 门 | 命令 | 读数 |
|---|---|---|
| G1 正向落地 | fresh worktree @ `f8943fa8851c`，`git am --keep-cr series/0001..0011`（绝对路径） | **rc=0**，11 个 commit；落地 `HEAD^{tree}=1113c0a3494781281811f84b506680264011cd32`，与备料分支 `aw88461-v3-20261221` 逐字节相同 |
| G2 checkpatch | `perl <base>/scripts/checkpatch.pl --strict --no-tree --ignore=UNKNOWN_COMMIT_ID <绝对路径每封>` | **12/12 `0 errors, 0 warnings, 0 checks`**。裸跑（不加 `--ignore`）时 0001/0002/0003/0004/0006 各 1 条 `WARNING: Unknown commit id`（`2f1e8c7f7cd3`/`e316e097ee60` 在 broonie/sound for-7.5，本地浅代理树无对象，属预期）；负对照：在 0003 加一个行尾空格后同命令报 `ERROR: trailing whitespace`（证明 `--ignore` 只放过该已知项） |
| G3 编译 W=1 | `make O=/tmp/aw88461-v3-build ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- defconfig` + `-m SND_SOC_AW88461`；`make ... W=1 sound/soc/codecs/aw88461.o` | **rc=0**，`CC [M] sound/soc/codecs/aw88461.o`，日志零 `warning:`/`error:` |
| G4 dt_binding_check | `PATH=~/.local/bin:$PATH make ... dt_binding_check DT_SCHEMA_FILES=Documentation/devicetree/bindings/sound/awinic,aw88395.yaml` | **rc=0**（SCHEMA/CHKDT/LINT/STYLE/DTEX/DTC 全过） |
| G4b binding 语义（0001 修正后） | `dt-validate -s processed-schema.json -l awinic,aw88395` 对 4 节点合成 DTB | **3 条预期诊断**：`amp-sync (awinic,aw88461)` → `False schema does not allow True`；`amp-88395-dvdd` → dvdd 被拒；`amp-88261-nodvdd` → 缺必填；`amp-ok (aw88461 无 reset/firmware/sync-flag，带 dvdd)` **0 条诊断**（证明恢复的 sync-flag 约束真生效，且接受的放宽未被误伤） |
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
- 已发（2026-12-22）：`send-gate` check/request/approve/send、频率台账、lore 回读与回信记录均见 `SENT.md`。

## 3. 频率/日期准备（真源 `kernel/upstream/versions/send-log.tsv`）

- v2 实发：2026-12-20T03:05:39Z，族键 `family:aw88461-followup`。
- **最早可发**：`2026-12-22T03:05:39Z` 之后（同族两版间隔 ≥2 天）；**2026-12-22 当日现跑频率门再判**。
- 2026-12-21 日层：**BLOCKED** 3 键（`devicetree@vger` / `linux-kernel@vger` / `kernel.org`，
  由 2026-12-21T08:13:50Z `elden-dts-v13-20261209` 占；见 `logs/rate-checks-20261221.txt`）。
- 2026-12-22 `--no-pace`：**9 键全 clear**（含 `linux-sound@vger` 窗口 7 天 1/2）。
- 已知预检坑（v2 PLAN 已记）：`rate.py` 的家族间隔层用**真实 now**，2026-12-21 提前用
  `--date 2026-12-22` 预跑会假红 `PACE-BLOCKED family:aw88461-followup`；**发当日现跑**即消失。
- 收件面与 v2 相同（To `broonie@kernel.org` + Cc 10 个地址含 Marco Giunta；`SEND.conf` 已写
  `SERIES_NAME=aw88461-followup-v3-20261221`，剥完同族 `family:aw88461-followup`；
  `PATCH_VERSION=3` 供门校验 `[PATCH v3`）。
- 发当日实跑（已完成，读数见 `SENT.md`）：`kernel/upstream/scripts/send-gate.sh check --series kernel/aw88461/audio/drafts/aw88461-v3-20261221
  --base f8943fa8851c --tree <干净 worktree>` → `request` → 用户 `approve` → `status` → `send`（`--yes` 才真发）。
  用户 2026-12-22 已口头授权「修改以后可以发送。今日可发」，仍须按流程写 receipt/approval 台账。
  回信草稿 = `reply-krzk-20261222.txt`；发前过 `upstream-gate` / `msg-style-check --reply` / `mail-style-audit`。

## 4. 指针

- 分诊报告：`kernel/mainline-next/audio/reports/aw88461-v2-sashiko-triage-20261221.md`
- v2 实发记录：`kernel/aw88461/audio/drafts/aw88461-v2-20261220/SENT.md`
- 计划件：本目录 `PLAN.md`
- 频率读数：本目录 `logs/rate-checks-20261221.txt`
