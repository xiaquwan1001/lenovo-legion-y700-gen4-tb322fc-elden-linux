# aw88461 follow-up 修正件（单枚；**只备料，未投递**）

> **⛔ 2026-12-12 用户裁决「允许并入」：本件不独立投递。** 12-13 的发送日位已撤销，
> 本件作为「fixes 先行」片段折进 `patches/upstream/aw88461-v2-20261218/`（副本 + 计划见该目录 `PLAN.md` 与 `parts/`）。
> 本目录保留原样（10 门读数与 SHA256SUMS 的真源），**不要再在 12-13 发它**。

> 状态：**备料完成，未实发、未 `--request`、未 push**（2026-12-11，lane B23 第二段）。
> 形态由 L0 裁定：**改成 follow-up**，不再走「03/10 的替换件」。
> 上一段产物 `patches/upstream/aw88461-v2-20261213/`（替换语义）保留不动，作为对照基线。

## 1 形态：1 枚，叠在已投 11 枚之后的增量

| 项 | 值 |
|---|---|
| 件数 | **1**（无 cover） |
| Subject | `[PATCH] ASoC: codecs: aw88461: fix the DVDD lookup and the RSTN-less paths` |
| 文件 | `0001-ASoC-codecs-aw88461-fix-the-DVDD-lookup-and-the-RSTN.patch` |
| 系列位置 | **11 枚全部应用之后**（pre-image = series tip `c474efcd2523`，见 `BASELINE.tsv`） |
| 改动 | `sound/soc/codecs/aw88461.c` 单文件，**20 insertions / 9 deletions** |

**为什么改形态（一句）**：替换语义要让 06/08/10 三枚已投件重导（实测 2/1/1 处冲突），
而维护者更习惯的先序收下 + 一个 follow-up 对他是零冲突；本件在 `01..10` 之后 `git am` **rc=0**。

## 2 改了什么（两处，都是那一批自己的缺陷）

| 缺陷 | 落点 | 本件的改法 |
|---|---|---|
| 03/10 用 `devm_regulator_get_enable_optional()` 却把任何 `ret` 当致命 ⇒ 无 `dvdd-supply` 的板 probe 失败（`drivers/regulator/core.c:2442-2461`：`OPTIONAL_GET` 缺 supply 返回 `-ENODEV`；`NORMAL_GET` 给 dummy） | probe `:638` | 改成 `devm_regulator_get_enable()`（`aw88261.c` 同写法） |
| 无 RSTN 的板：shutdown 只走 `aw88461_reset()`，0012 的 guard 之后它是空操作 ⇒ `TXEN`/`I2SEN` 留在芯片里 | shutdown `:672` | 有 RSTN 照旧 park，无 RSTN 走 `aw88461_stop()`（唯一按序收 `TXEN`/`I2SEN`/`AMPPD\|PWDN` 的路径） |

附带（与上两条同段，等价于上一段 v2 的形状）：新增 `aw88461_hw_reset()` helper（无描述符早退），
probe / `recover()` 改调它；`aw88461_reset()` 补同一个 guard。脉冲的**命名 delay 常量**
（`AW88461_RESET_DELAY_US` / `AW88461_RESET_SETTLE_US`）来自已投的 06/10，本件直接用，
所以本件只有 **29 行 diff / 62 行 checkpatch 计数**，比替换件的 40 行小。

**不写 `Fixes:`**：被修的是 2026-12-11 才投出、尚未合入的评审件，没有上游 commit 可指，不编造。

## 3 门（2026-12-11 现跑，读数原样）

| 门 | 命令 | 读数 |
|---|---|---|
| G1 正向落地（**新判据**） | `git am` on `f8943fa8851c`：`0001..0010` + 本件 | **rc=0**，11 个 commit；应用后 commit 只剩正文 + SoB（tearline 下的说明段被 `git am` 丢掉，已验证）；`git log -1 --format=%B` 无 "Follow-up to the series" 残留 |
| G1' pre-image 单独可复现 | 同一棵树上先 `am 0001..0010` | **rc=0**，tip = `c474efcd2523`（`logs/G1a-*`） |
| G2 checkpatch | `scripts/checkpatch.pl --strict --no-tree <patch>` | `total: 0 errors, 0 warnings, 0 checks, 62 lines checked` / `ready for submission` / **rc=0** |
| G3 编译 W=1（对象） | `make O=/tmp/aw88461-fu-gate-b ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 sound/soc/codecs/aw88461.o` | **rc=0**，`CC [M] sound/soc/codecs/aw88461.o`，log 里无 C 告警（9 s） |
| G3' 11 枚全树后编译（子系统面） | 同上但目标 `sound/soc/`（`KBUILD_MODPOST_WARN=1`） | **rc=0**，321 个 `CC`，无 C warning/error（`logs/G3c-*`） |
| G3'' 模块链接 | `... sound/soc/codecs/aw88461.ko` | 裸跑 **rc=2**：`ERROR: modpost: vmlinux.o is missing` + 未解析符号（**缺 vmlinux 的常态，不是本件的问题**）；`KBUILD_MODPOST_WARN=1` 下 **rc=0**，剩下的告警全是那 10 个 `symbol ... undefined` |
| G4 提交信息 | `scripts/msg-style-check.py <patch>` | `正文 13 行 / 最长行 74 列 / 3 段` / `VERDICT: GREEN` / **rc=0** |
| G5 SoB | `awk '/^---$/{exit}{print}' \| grep -c '^Signed-off-by:'` | **1** |
| G6 AI 披露 | 首个 `---` 在 **22** 行，披露在 **39** 行 | 在 tearline 下 ✓ |
| G7 `devm_regulator_get_enable` 全栈 | `grep -c devm_regulator_get_enable sound/soc/codecs/aw88461.c`（11 枚树尖） | **1**（`_optional` 已无残留；唯一 `_optional` 是 `devm_gpiod_get_optional`） |
| G8 SEND.sh dry-run | `bash SEND.sh`（无 `--yes`） | **rc=0**；10 个 `RCPT TO`、`Subject: [PATCH] ASoC: codecs: aw88461: fix the DVDD lookup and the RSTN-less paths`、`linux-sound` 在、纯 ASCII ✓（`logs/dry-run-20261211-132532.txt`） |
| G9 出件可复现 | `git format-patch -1 --no-numbered --signature="2.53.0"` | 重新生成的件与 `0001-*.patch` **只差 21 行**（= tearline 下手工插入的 follow-up 说明段），diff 无其他差异 |
| G10 只备料 | `--request` / `SEND.sh --yes` / push 均未跑 | ✓ |

**为什么不需要 `git am -3`**：follow-up 叠在完整系列之后，没有动词重导点；
`git am` 干净正向落地就是它要证明的东西。（替换件的 `-3` 路径见上一段报告 §4。）

## 4 与替换件的等价性（本轮关键证据）

两条路径，同一 pre-image `f8943fa8851c`：

- **路径 A（替换）**：`0001` + `0002` + `aw88461-v2-20261213/0001`（v2 替换 03/10）+ `0004..0010`，
  按上一段实测的 2/1/1 处冲突逐处解（06：保留 `aw88461_hw_reset(amp);` 并把两个具名 delay
  挪进 helper；08：hunk 边界上下文 `devm_regulator_get_enable_optional` → `enable`；
  10：保留 helper 调用 + `AW88461_ID` → `AW88461_ID_REG`）。落地 = **10 个 commit**。
- **路径 B（follow-up）**：`0001..0010` + 本件。落地 = **11 个 commit**。

结果（2026-12-11 现跑）：

```
路径A HEAD tree = ef2ccb14c61f4e227134bf79aecfda465eb53517
路径B HEAD tree = ef2ccb14c61f4e227134bf79aecfda465eb53517   ⇒ 整树逐字节相同
sound/soc/codecs/aw88461.c  两条路径 sha256 均 = 5e55c947dbf2c48e53aaa1382f7c1531c48f356bb4702b5fa72a5b3dcd1de43a
```

冲突与解法原始日志：`logs/EQ-pathA-000{6,8,10}-conflict.log` / `-resolved.log`、`logs/EQ-pathA-01-02-v2.log`。
**结论**：本件与替换件对最终代码是同一件事（不是「大致等价」）；差别只在**谁承担冲突**
——替换件要别人改 3 枚已投件，follow-up 不用。

## 5 还差什么才能发

1. **频门**：本文件族 = `aw88461-followup`（与 12-11T03:58:26Z 那批同族）。
   2026-12-11 现跑 `--date 2026-12-13 --series aw88461-followup-v2-20261213` = **rc=1**
   `family:aw88461-followup PACE-BLOCKED`（节奏层用真实 now，距 03:58 只 1.5 h）⇒ 最早
   **2026-12-13T03:58Z** 之后才 rc=0，且当天独占（不再排别的 series）。
2. **族名陷阱（沿用上一段结论，本轮再实测一次）**：`send-rate.py` 的 `series_family()` 反复剥
   尾部 `-YYYYMMDD` 与 `-vN`。实测：
   `aw88461-followup-20261210 → aw88461-followup`、`aw88461-followup-v2-20261213 → aw88461-followup`、
   本目录名 `aw88461-followup-fix-20261213 → **aw88461-followup-fix**`（不同族 ⇒ 族间隔层静默放过，
   实测 `--check --date 2026-12-13` 用目录名跑 **rc=0**）。
   ⇒ **频门命令必须写 `--series aw88461-followup-v2-20261213`**（`SEND.sh` §9 已按此印）。
   目录名不改（写边界只到本目录）。
3. **三道外门未跑**（本 lane 只写命令）：`send-approval.sh --request`、`send-preflight.sh`
   （`--tree` = 10 枚已应用的干净 worktree，`--base` = 它的 HEAD）、真发当天最后一次 `send-rate`。
4. **真机面做不了**：无 RSTN 的板（probe / shutdown 停功放）本机无此硬件（Y700 有 RSTN）⇒ 「需上机」，发信不声称验证过。
5. **待 L0 定的一件**：线程形态。本件按**新线程**出（`SEND.sh` §3 会拒带 `In-Reply-To/References`），
   理由 = 若挂到 cover 下，patchwork 会把它并进那条 11 枚的 series（变成 12/11），b4/`git am` 的
   「整系列收下」语义会乱；新线程 = 独立 1 枚 series，接在后面干净。若 L0 要它回在 self-NACK
   `<...@mail.ustc.edu.cn>` 线程里，需要改 `SEND.sh` §3 与信封（本 lane 不自行改）。

## 6 文件清单（`patches/upstream/aw88461-followup-fix-20261213/`）

```
0001-ASoC-codecs-aw88461-fix-the-DVDD-lookup-and-the-RSTN.patch   4920 B / 62 行
README.md                                                          本文件
BASELINE.tsv                                                       pre-image = series tip c474efcd2523
SEND.sh                                                            6186 B（chmod +x；默认 dry-run）
SHA256SUMS                                                         （对上四件，sha256sum -c 全 OK）
logs/  G1a G1b G2 G3a G3b G3c EQ-pathA-* dry-run-20261211-132532.txt
```
