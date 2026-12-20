# aw88461 v2 —— 可发件（cover + 11 枚；**未投递**，等 2026-12-20 的当日三闸）

> 状态（2026-12-12 09:20 CST）：**系列已成件，12 门全绿（含上机播放回归），`SEND.sh` dry-run rc=0**；
> 剩余 = 发当日三道外门 + 日期（≥2026-12-20）。
> 来源：2026-12-11T03:58Z 那批 follow-up（cover + 10）被 Marco 评审要求整改 ⇒ 用户 2026-12-12 裁「允许并入」
> ⇒ 单枚 follow-up 作废，v2 一次性重投。判据见 `reports/aw88461-marco-review-r82-20261212.md` 与 `PLAN.md`。

## 1 形态与顺序（Marco 要的「fixes 先行」）

| # | 件 | 类别 |
|---|---|---|
| 0001 | dt-bindings: drop unneeded AW88461 constraints | fix |
| 0002 | codecs: fix the I2SCTRL1 field writes | fix |
| 0003 | codecs: support boards without an RSTN line | fix |
| 0004 | codecs: fall back to a default ACF file name | fix |
| 0005 | codecs: enable the DVDD supply | fix |
| 0006 | codecs: give the volume control a TLV and the usual name | cleanup |
| 0007 | codecs: use named delays and poll timeouts | cleanup |
| 0008 | codecs: simplify the profile loader | cleanup |
| 0009 | codecs: use dev_err_probe() in the probe path | cleanup |
| 0010 | codecs: keep the stop error paths uniform | cleanup |
| 0011 | codecs: name registers and masks consistently | cleanup |

排序约束（分诊报告 S2）：`aw88461_shutdown()` 无 RSTN 时走 `aw88461_stop()` 这一半**与「reset-gpios 可选」同在一枚 0003**——
基线 binding 强制 `reset-gpios`，没有 optional-RSTN 就不存在「无 RSTN 的板」，顺序颠倒会被问「这板怎么 probe 成功的」。

相对上一批的实质变化：**I2SEN 全部动作删除**（不只移位置，连 `BIT(6)` 的定义也不再引入）；旧的 0003 拆成
0003/0004/0005 三枚；旧 0004（撤 `select FW_LOADER`）**整枚撤掉**；0001/0002/0003 补 `Fixes:`（值见各件）。
旧 0002 里「`AW88461_I2SEN` 是 SYSCTRL bit 6」这一段被删——Marco 的结论是驱动根本不该动这位，我们照办。

## 2 门（2026-12-12 现跑，读数原样）

| 门 | 命令 | 读数 |
|---|---|---|
| G1 正向落地 | `git am series/0001..0011`（fresh worktree @ `f8943fa8851c`） | **rc=0**，11 个 commit；落地后 tree = `d7d447e56942…` 与备料树逐字节相同（2026-12-12 12:1x 改 0007 后重跑） |
| G2 checkpatch | `perl <tree>/scripts/checkpatch.pl --strict --no-tree <每封>` | **0 errors / 0 warnings / 0 checks**（唯一提示是 4 封的 `Unknown commit id` —— Fixes 目标在 broonie/sound，本地树没有，属预期） |
| G3 编译 W=1 | `make O=<o> ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 sound/soc/codecs/aw88461.o` | **rc=0**，`CC [M] sound/soc/codecs/aw88461.o`，无 C 告警 |
| G4 dt_binding_check | `make … dt_binding_check DT_SCHEMA_FILES=…/awinic,aw88395.yaml`（PATH 需含 `~/.local/bin`，否则 `dt-doc-validate not found`） | **rc=0**（CHKDT/LINT/STYLE/DTEX/DTC 全过） |
| G5 提交信息 | `scripts/msg-style-check.py <每封>` | **12/12 VERDICT: GREEN**（cover + 11） |
| G6 SoB | 每封正文段 `grep -c '^Signed-off-by:'` | 12/12 = 1 |
| G7 AI 披露 | 披露行号 > 首个 `---`（= 在胎线下、不在 commit log；`git send-email` 不调用 mailinfo，整段仍进邮件正文 ⇒ 收件人可见、`git am` 不可见） | 12/12 ✓（本地 sink 实测 cover body 第 59 行） |
| G8 ASCII | `LC_ALL=C grep -P '[^\x00-\x7F]'` | 12/12 纯 ASCII |
| G9 mailinfo | `git mailinfo` 逐封 | 12/12 OK |
| G10 SEND.sh dry-run | `bash SEND.sh`（无 `--yes`） | **rc=0**（12 封编号/SoB/披露/ASCII/mailinfo/收件面/无线程头全过 + `git send-email --dry-run` 通过 = **132 RCPT**（12×11 收件人），日志 `logs/dry-run-20261212-110831.txt`） |
| G11 上机播放回归 | 见 `BOARD-TEST.md`（同源树 + 同 `.config`，`fastboot boot` 零写盘） | **PASS（2026-12-12）**：两颗功放 probe 成功，`supply dvdd not found, using dummy regulator`（= 0005 要的行为）；`hw:0,0` 连播两次 rc=0；播放中 `9-0034` 读到 `SYSST=0x0311` / `SYSCTRL=0x7240`，结束后回 `0x0100` / `0xd343`；dmesg 无 start/PLL-lock/fault |
| G0 只备料 | `--request` / `SEND.sh --yes` / push | **均未跑** ✓ |

G1 附注：`Fixes:` 的两个 SHA 已在**非 shallow 上游**核过（S3）：
`git.kernel.org/pub/scm/linux/kernel/git/broonie/sound.git/patch/?id=e316e097ee60` →
`ASoC: codecs: aw88461: add the Awinic AW88461 speaker amplifier driver`；
`…?id=2f1e8c7f7cd3` → `ASoC: dt-bindings: awinic,aw88395: add the AW88461 variant`（两者与件里 `Fixes:` 行逐字一致）。

G5 附注：本轮把 `scripts/msg-style-check.py` 的「行长 ≤75」判据从 `body` 收窄到 `core`（trailer 不计）——
`Fixes: <12hex> ("<上游 subject>")` 在上游惯例里就是单行且常超 75 列，checkpatch 也不报；
阴性控制已验：把一行正文拉长到 133 列仍判 RED（`/tmp/msgneg` 复现）。

## 3 频门与日期（真源 `out/mail-20261209/CALENDAR.tsv`）

### 3.0 收件面更正（2026-12-12 补）

`SEND.sh` 原先 **CC 里没有 Marco Giunta**（交接单写「已加」是错的），而 r82 §5 把「上一版没 Cc 评审人」认成流程错。
已补 `marco_giunta@outlook.it` 到 CC 首位 + 进门 3 硬卡（`CC 含 Marco Giunta（评审人）✓`），dry-run RCPT 120 → **132**。
频门里因此多一个键 `outlook.it`（个人域，非列表）：`--no-pace` 现跑 12-20 / 12-23 均 clear。

- 族名：发当日必须写 `--series aw88461-followup-v2-20261220`（本件取代 12-11 的 follow-up，那批的族就是
  `family:aw88461-followup`）。**2026-12-12 实测更正**：`VOLATILE` 规则会把 `-v2` 剥掉 ⇒ 写目录名
  `aw88461-v2-20261220` 得到的是 `family:aw88461`（11-30/12-01 两版的族），不是「新族」。
  间隔层用真实 now，今天预跑 `family:aw88461-followup` 必然 `PACE-BLOCKED`（now−12-11 只 1 天），12-20 当天自然 clear。
- 最早日 **2026-12-20**（12-18 ping-07 / 12-19 ping-01 占 `linux-kernel@`）；当日仍要现跑，不许信用本行。
- 已知预检坑：`send-rate.py` 间隔层用**真实 now** ⇒ 提前用 `--date 2026-12-20` 预跑会假红 `PACE-BLOCKED`，
  发当日自然消失（细则 `PLAN.md` §2）。

## 4 还差什么（发前唯一剩余）

1. **上机**：本机跑一遍 v2（内核里换上这 11 枚）→ 播放冷/热路径各一次 → 记 `rc`、dmesg 有无
   `start failure`/`PLL lock failed`、以及 §cover 承诺的「在哪台硬件上测了什么」一段。
   有 RSTN 的板本机有；**无 RSTN 的板本机没有 ⇒ cover 里显式写「需上机」**，不得声称已验证。
3. 发信门链（唯一入口 `scripts/send-gate.sh`，`--series patches/upstream/aw88461-v2-20261220`）：
   `check`（`--tree` = `f8943fa8851c` 的干净 worktree、`--base f8943fa8851c`）→ `request` → 用户 `approve`
   → `status` 须 `approved` 且指纹一致 → `send --dry-run` → `send`。频率门（当日 `send-rate`）与 receipt
   （< 24 h，发信当天重跑）已内建在 `check`/`send` 里；旧入口 `send-preflight.sh` / `send-approval.sh`
   已由 `send-gate.sh` 取代，不再手跑。
4. 发完：`SENT.md` + lore/patchwork 回读；`send` 自动 `record` 频门台账（漏记用 `send-gate.sh record` 回填）。

## 4.1 2026-12-12 12:1x 复核：用户意见落地（三处）

1. **0007 改为「只命名、不动数值」**：`stop()` 静音等待留 **10 ms**（原 v2 带来的 5 ms 撤掉），PLL 等锁上限留 **100 ms**（原 100 ms→20 ms 也一并撤；同属重构里夹数值改动）。commit message 同步改成「values stay as they are」，枚举里补 `AW88461_10000_US` / `AW88461_100000_US`。
   **上机口径**：G11 那次构建（`BOARD-TEST.md`）用的是带 5 ms 的文件；提交件只比它多睡 5 ms，未重跑上机，`BOARD-TEST.md` §3.1 已注明。
2. **cover 重写**（`series/0000-cover-letter.patch`）：正文 423 → **267 词**（≈63%），3 段（门 `msg-style` 上限 3 段），短句；删掉对 Marco 原话的复述与「先否定再肯定」结构；cover 只写 `0x0211` 的语境（手动保持 I2SEN=0）；播放中的 `0x0311` 在 §3/§4 与 BOARD-TEST 里，两者不混用；「class-D 只在置位后才起」改成实测陈述（SWITCHING/bit8 在写回后才升起）。
3. **`Fixes:` 的口径**：只有 0001–0004（修树里已有代码）带 `Fixes:`；0005 是新增 DVDD 使能、不是修既有代码，故不带 —— cover 措辞已改成“the patches that fix code already in the tree”。
4. **复跑门（2026-12-12 12:11 CST）**：G1 `git am` rc=0 / tree `d7d447e56942`；G2 `checkpatch --strict` **0E**，仅 4 封的 `Unknown commit id`（Fixes 目标不在本地树，预期）；G3 `W=1` `aw88461.o` rc=0 无告警；G5 `msg-style` **12/12 GREEN**；G10 `SEND.sh` dry-run rc=0 **132 RCPT**（`logs/dry-run-20261212-121121.txt`）。G4 `dt_binding_check` 未重跑（0001 字节未变）。

## 4.2 2026-12-12 12:3x 发送门审计落地（`reports/send-gate-audit-20261212.md`）

- **RCPT 132 从打印改成硬断言**（`SEND.sh` 门 8）：期望收件人写死 `EXPECT_UNIQ=11`，唯一/总数不符即 `exit 1`。阴性控制：删 `perex@perex.cz` ⇒ **rc=1**（改前 rc=0/120）。
- `scripts/send-preflight.sh` 与 `scripts/send-approval.sh` 增加 `series/` 子目录回退（根目录为空才启用）；`send-preflight` 对 v2 现能识别 **patches: 12**（改前 `no .patch files` rc=2），两者 `--self-test/--selftest` 仍全绿。
- **族名口径更正**：`-v2` 会被 `VOLATILE` 剥掉，目录名得到的是 `family:aw88461`（不是新族）；本件按 README 要写的 `aw88461-followup-v2-20261220` 才是 12-11 那批的族。
- **AI 披露不是缺陷**：`git-send-email` 不调用 `mailinfo`，`---` 之后的整段仍进邮件正文 ⇒ 收件人可见；`git am`/patchwork 的 commit log 里没有（有意）。本地 sink 实测 cover body 第 59 行含披露。故门 5 的 `披露行号 > 首个 ---` **保持不变**。
- 未做（需人裁）：`SEND.sh --yes` 不读 receipt/批准/频率（与 `SEND-TEMPLATE.sh` 的差异）；`send-approval` 指纹不含 `SEND.sh` 本身。
  ⇒ **2026-12-12 已闭**：唯一入口 `scripts/send-gate.sh` 把 receipt/批准/频率写成 `send` 的硬序，指纹含 `SEND.conf`（改收件面即 stale），本目录 `SEND.sh` 降为 3 行 shim。

## 5 目录

```
PLAN.md                 计划 / 12-13 并入的来龙去脉 / 频门口径
BASELINE.tsv            pre-image（f8943fa8851c）三文件 blob
SEND.sh                 shim：`exec scripts/send-gate.sh send --series <本目录> "$@"`（无参 = dry-run，`--yes` = 真发）
series/0000..0011       12 封（cover 手写，11 枚由 format-patch -v2 生成）
parts/                  上一批单枚 follow-up 的副本（被并入的片段，留档）
logs/                   dry-run / 编译 / dt_binding_check 日志
```
