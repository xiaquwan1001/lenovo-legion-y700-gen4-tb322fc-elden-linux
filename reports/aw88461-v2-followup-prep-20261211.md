# aw88461 v2 → follow-up 备料（B23 第二段）—— 2026-12-11

> 范围：**只备料**。未实发、未 `--request`、未 push、未改 `versions/`、未改已投系列、
> 未改 `patches/upstream/aw88461-v2-20261213/`。
> 产物：`patches/upstream/aw88461-followup-fix-20261213/`（patch + README + BASELINE.tsv + SEND.sh +
> SHA256SUMS + logs/）。
> L0 裁定：**改形态** —— 不再出「03/10 的替换件」，改出叠在 `01..10` 之后的 follow-up。

## 1 形态选择的理由（一句）

替换语义要让 06/08/10 三枚**已投**件重导（上一段实测 2/1/1 处冲突），follow-up 在完整系列之后
零冲突落地；维护者的习惯是「先按序收下 11 枚，再收一个 follow-up」，所以本件按后者出。

## 2 做了什么

1. `~/elden-cache/src/sound-for-7.5`（HEAD = `f8943fa8851c`）`git worktree add --detach
   /tmp/aw88461-fu-20261213`，`git am` 已投 `0001..0010`（**10 枚**，不含 cover）
   ⇒ **rc=0**，series tip = `c474efcd2523`（`logs/G1a-am-series-tip.log`）。
2. 在 tip 上重写同一修复（等价于上一段 v2 的三个落点），做成**增量提交**
   `c1d15a6c8c54`，message 写「fixed the dvdd handling and the RSTN-less paths of the series just
   posted」，不提 v2/重发/流程；AI 披露放在 `---` 之下。
3. 出件 = `git format-patch -1` + 在 tearline 下插说明段（与上一段 v2 同一做法），
   重新生成可复现（G9：重生成的件与本件只差那 21 行说明段）。

## 3 各门读数（2026-12-11 现跑，原样）

| 门 | 命令 | 读数 |
|---|---|---|
| G1 正向落地（**新判据**） | `git am 0001..0010 + 本件` on `f8943fa8851c` | **rc=0**；`git rev-list --count` = **11**；tip `5de89f4683db`；应用后的 commit message 只剩正文 + SoB（tearline 下说明段被丢弃，已验证） |
| G1' pre-image | 先只 `am 0001..0010` | **rc=0**，tip `c474efcd2523` |
| G2 checkpatch | `scripts/checkpatch.pl --strict --no-tree` | `total: 0 errors, 0 warnings, 0 checks, 62 lines checked` / `ready for submission` / **rc=0** |
| G3 编译 W=1（对象，11 枚树尖） | `make O=/tmp/aw88461-fu-gate-b ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 sound/soc/codecs/aw88461.o` | **rc=0**，`CC [M] sound/soc/codecs/aw88461.o`，无 C 告警（9.7 s） |
| G3' 子系统面编译 | 同上，目标 `sound/soc/`（`KBUILD_MODPOST_WARN=1`） | **rc=0**，**321** 个 `CC`，无 C warning/error |
| G3'' 模块链接 | `... sound/soc/codecs/aw88461.ko` | 裸跑 **rc=2**（`vmlinux.o is missing` + 未解析符号，缺 vmlinux 的常态）；`KBUILD_MODPOST_WARN=1` ⇒ **rc=0**，剩余告警全是那 10 个 `symbol ... undefined` |
| G4 提交信息 | `scripts/msg-style-check.py` | `正文 13 行 / 最长行 74 列 / 3 段` / `VERDICT: GREEN` / **rc=0** |
| G5 SoB | `awk '/^---$/{exit}{print}' \| grep -c '^Signed-off-by:'` | **1** |
| G6 AI 披露 | tearline 第 **22** 行，披露第 **39** 行 | 在 tearline 下 ✓ |
| G7 enable 计数 | `grep -c devm_regulator_get_enable sound/soc/codecs/aw88461.c`（11 枚树尖） | **1**（`_optional` 无残留；唯一的 `_optional` 是 `devm_gpiod_get_optional`） |
| G8 `SEND.sh` dry-run | `bash SEND.sh`（无 `--yes`） | **rc=0**；10 个 `RCPT TO`（broonie + 9 Cc）、`Subject: [PATCH] ASoC: codecs: aw88461: fix the DVDD lookup and the RSTN-less paths`、`RCPT TO:<linux-sound@>` 命中、纯 ASCII ✓ |
| G9 出件可复现 | `git format-patch -1 --no-numbered --signature="2.53.0"` 重生成后 diff | 只差 **21** 行（= tearline 下手工插入的说明段），无其他差异 |
| G10 只备料 | `--request` / `SEND.sh --yes` / push 均未跑 | ✓（`git status --short` 只有 `?? patches/upstream/aw88461-followup-fix-20261213/`；`git diff --cached` 空；`versions/` 无改动） |

**为什么不再验 `git am -3`**：follow-up 在完整系列之后没有重导点，`-3` 路径不适用；
换成「在 `base+0001..0010` 上 `git am` 本件 rc=0」+「合计 11 枚后全树（`sound/soc/`）编译 rc=0」。

## 4 与替换件的 diff 等价性（本轮关键证据）

同一 pre-image `f8943fa8851c`，两条路径：

- **A（替换）** `0001`+`0002`+`aw88461-v2-20261213/0001`+`0004..0010`，按上一段实测的 2/1/1 处冲突
  逐处解 ⇒ **10 个 commit**。
- **B（follow-up）** `0001..0010`+ 本件 ⇒ **11 个 commit**。

```
A HEAD tree  = ef2ccb14c61f4e227134bf79aecfda465eb53517
B HEAD tree  = ef2ccb14c61f4e227134bf79aecfda465eb53517     ← 整树逐字节相同
aw88461.c    = 5e55c947dbf2c48e53aaa1382f7c1531c48f356bb4702b5fa72a5b3dcd1de43a（两条路径同一 sha256）
```

A 侧的三处解法（逐处记录，`logs/EQ-pathA-000{6,8,10}-conflict.log`）：

| 件 | 冲突块 | 解法 |
|---|---|---|
| 06（named delays） | 2 处：`aw88461_hw_reset(amp);` ↔ 脉冲三行 | 保留 helper 调用；把两个具名 delay 常量搬进 helper 体（`usleep_range(1000,1200)` → `AW88461_RESET_DELAY_US` 等） |
| 08（dev_err_probe） | 1 处：hunk 末行上下文 `devm_regulator_get_enable_optional` | 取 `dev_err_probe` 写法 + 上下文改成 `devm_regulator_get_enable` |
| 10（命名） | 1 处：脉冲三行 + `AW88461_ID` | 保留 helper 调用 + 改 `AW88461_ID_REG` |

⇒ 本件与替换件对最终代码**是同一件事**；差别只在谁承担冲突（替换件要别人改 3 枚已投件）。

## 5 还差什么

1. **频门**：本族 = `aw88461-followup`（与 12-11T03:58:26Z 那批同族）。现跑
   `--check --date 2026-12-13 --series aw88461-followup-v2-20261213` = **rc=1**
   `family:aw88461-followup PACE-BLOCKED`（节奏层用真实 now，距 03:58 只 ~1.5 h）
   ⇒ 最早 **2026-12-13T03:58Z** 之后 rc=0，当天独占。
2. **族名陷阱（再实测一次）**：`series_family()` 反复剥 `-YYYYMMDD` 与 `-vN`。
   实测 `aw88461-followup-fix-20261213 → aw88461-followup-fix`（**不同族**），用目录名跑
   `--check --date 2026-12-13` = **rc=0（静默放过）**；`aw88461-followup-v2-20261213 →
   aw88461-followup` ✓。`SEND.sh` 印的频门命令已固定用后者。
3. **三道外门未跑**：`send-approval.sh --request`、`send-preflight.sh`
   （`--tree` = 10 枚已应用的干净 worktree = `/tmp/aw88461-fu-gate` 的父提交状态，`--base` = 该树 HEAD 的**前一**commit `c474efcd2523`）、真发当天最后一次 `send-rate`。
   注：`/tmp/aw88461-fu-gate` 现在 HEAD 已含本件（`5de89f4683db`），preflight 要的 `--base` 是其父
   `c474efcd2523`；若要一棵「只有 10 枚」的树，重跑 BASELINE.tsv 里的三条命令即可。
4. **需上机**：无 RSTN 的板（probe / shutdown 停功放）本机无此硬件（Y700 有 RSTN），发信不声称验证过。
5. **待 L0 定的一件（不阻塞备料）**：**线程形态**。本件按新线程出（`SEND.sh` §3 拒带
   `In-Reply-To/References`），理由 = 挂到 cover 下会让 patchwork 把本件并进那条 11 枚 series
   （变 12/11），破坏「整系列收下」语义；新线程 = 独立 1 枚，接在后面干净。
   若 L0 要它回在 self-NACK 线程（`<20261211035836.2233433-4-…>`）里，需改 `SEND.sh` §3 与信封。

## 6 与替换件共有的口径（照抄，未变）

- **不写 `Fixes:`**：被修的是 12-11 才投、尚未合入的评审件，无上游 commit 可指，不编造。
- **不改已投系列**：06/08/10 一枚都不动（这正是改形态的收益）。
- `Fixes`/`I2SEN` 两条 sashiko Medium 的处置口径与上一段一致（`I2SEN` 残留已在 02/10 覆盖，
  本件的 shutdown 走 `aw88461_stop()` 把无 RSTN 路径也带进去）。

## 7 文件清单（`patches/upstream/aw88461-followup-fix-20261213/`）

```
0001-ASoC-codecs-aw88461-fix-the-DVDD-lookup-and-the-RSTN.patch   4920 B / 62 行（checkpatch 计数）
README.md                                                          形态/门/等价性/还差什么
BASELINE.tsv                                                       pre-image = c474efcd2523（+10 枚种子 sha256）
SEND.sh                                                            6186 B / chmod +x / 默认 dry-run
SHA256SUMS                                                         sha256sum -c 4/4 OK
logs/  G1a G1b G2 G3a G3b G3c EQ-pathA-01-02-v2 EQ-pathA-000{6,8,10}-{conflict,resolved} dry-run-20261211-132532.txt
```

`patch --stat`：`sound/soc/codecs/aw88461.c | 29 +++++++++++---------`，**20 insertions / 9 deletions**
（比替换件的 30/10 小，因为具名 delay 常量已在已投的 06/10 里）。
