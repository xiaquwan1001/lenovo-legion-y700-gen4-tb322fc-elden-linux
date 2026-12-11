# aw88461 v2 —— 03/10 的替换件（单枚；**只备料，未投递**）

> 状态：**备料完成，未实发、未 `--request`、未 push**（2026-12-11，lane B23）。
> 触发：sashiko 2026-12-11T04:09Z 对已投 `[PATCH 03/10]` 判 **High** —— 我方复核成立，
> 04:41:45Z 已发 self-NACK（`out/mail-r76/SENT-aw88461-0003-selfnack.md`）承诺替换版改用
> `devm_regulator_get_enable()`。本目录 = 那份承诺的兑现件。

## 1 形态：一枚，不是 0/N

| 项 | 值 |
|---|---|
| 件数 | **1**（无 cover） |
| Subject | `[PATCH v2] ASoC: codecs: aw88461: support boards without RSTN and a default image` |
| 文件 | `0001-ASoC-codecs-aw88461-support-boards-without-RSTN-and-.patch` |
| 系列位置 | 替换 03/10 ⇒ pre-image = `01/10 + 02/10` 已应用（见 `BASELINE.tsv`） |
| 改动 | `sound/soc/codecs/aw88461.c` 单文件，30 insertions / 10 deletions |

为什么单枚而不是拆两枚：三个来源（03/10 本体、deferred 0011、deferred 0012）动的是**同一段 probe /
reset 代码**，且 0011 与 03/10 落在**同一行**（`devm_regulator_get_enable*` 调用）—— 拆开必然出现
「先加 optional 再改成非 optional」的重复。合起来读 = 一个连贯主张：这颗芯片在无 RSTN 的板上也能
probe，并在关机时把功放停下。

## 2 `enable` 的最终形态（重复点合并）

- 只出现**一处**：`sound/soc/codecs/aw88461.c:637`（v2 树）
  `ret = devm_regulator_get_enable(&client->dev, "dvdd");`
- **合并点**：03/10 的 `devm_regulator_get_enable_optional()` 与 deferred `0011` 的
  `devm_regulator_get_enable()` 是同一个调用点的两种写法。v2 只保留非 optional 写法，
  `0011` 因此**作废**（它从未投出）。
- 语义依据（可复现）：`drivers/regulator/devres.c:83-103` 的 `_devm_regulator_get_enable()` 按
  `get_type` 转给 `_devm_regulator_get()`；`drivers/regulator/core.c:2442-2461` 里 `NORMAL_GET`
  在 supply 缺席时给 dummy regulator（并 `dev_warn`），`OPTIONAL_GET` 才返回 `-ENODEV`。
  ⇒ 无 `dvdd-supply` 的板：非 optional 走 dummy、probe 正常；写了 supply 但没 ready 的板：
  `-EPROBE_DEFER` 照常透传。`aw88261.c:1277` 用同一写法，可作先例。

## 3 折进来的另外两件

| 来源 | 内容 | 在 v2 里的落点 |
|---|---|---|
| deferred 0012 | `aw88461_hw_reset()` 在无 RSTN 时早退；probe / `recover()` 改调它 | 新增 helper `:87`；调用点 `:178`（recover）、`:647`（probe）；devm park action `aw88461_reset()` 补同一 guard `:81` |
| sashiko Medium（shutdown） | 无 RSTN 时 shutdown 不停功放（只 assert 一个不存在的 RSTN），TXEN/I2SEN 留在芯片里 | `aw88461_shutdown()`：有 RSTN 照旧 park，无 RSTN 走 `aw88461_stop()` |
| deferred 0011 | 见 §2（与 03/10 合并） | — |

**判为实质性 bug 而非风格问题**：`aw88461_stop()` 是唯一会把 `TXEN` / `I2SEN` / `AMPPD|PWDN`
按顺序收掉、并把音量归位的路径；`aw88461_reset()` 只是把 RSTN 拉高。0012 给 `aw88461_reset()`
加了 guard 之后，无 RSTN 的板在 shutdown 里**什么都不做**，功放带着使能的发射器进重启。
（`I2SEN` 残留本身在正常 stop 路径里已由已投的 `02/10` 收掉：`aw88461_down()` 与
`aw88461_stop()` 都有 `I2SEN=0`，所以本件不再动 stop。）

**`Fixes:` trailer：不加。** 本批唯一「没有上游 commit 可指」的一项：被替换的 03/10 是
2026-12-11 才投出、尚未合入的评审件，它自己引入的缺陷没有上游 commit。若 L0 确认 03/10 已被
broonie 收进 for-7.5，则应对「合入时那枚 commit」加 `Fixes:`，但那需要实际 commit id ——
现在拿不到，**不编造**。

## 4 外门（本目录只给命令，均未执行）

```bash
CC="lgirdwood@gmail.com,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,perex@perex.cz,tiwai@suse.com,linux-sound@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org"

# 0) 频门（必须用 followup 族名，否则族间隔层看不到 12-11 那版 —— 见 §6.2）
python3 scripts/send-rate.py --check --date <YYYY-MM-DD> --to broonie@kernel.org --cc "$CC" \
    --series aw88461-followup-v2-20261213

# 1) 审批闸（逐次；本 lane 未跑）
bash scripts/send-approval.sh --request --series patches/upstream/aw88461-v2-20261213 \
    --send-sh patches/upstream/aw88461-v2-20261213/SEND.sh

# 2) 预检 G1–G8：需要一个「01/10+02/10 已应用」的干净 worktree（= 03/10 原位）
git -C ~/elden-cache/src/sound-for-7.5 worktree add --detach \
    ~/elden-cache/trees/aw88461-v2-base f8943fa8851c
git -C ~/elden-cache/trees/aw88461-v2-base am \
    patches/upstream/aw88461-followup-20261210/0001-*.patch
git -C ~/elden-cache/trees/aw88461-v2-base am \
    patches/upstream/aw88461-followup-20261210/0002-*.patch
#   ↑ 记下这台树的 HEAD（= 本件的 pre-image commit），G1 用它

bash scripts/send-preflight.sh --series patches/upstream/aw88461-v2-20261213 \
    --tree ~/elden-cache/trees/aw88461-v2-base --base <上一步的 HEAD> \
    --send-sh patches/upstream/aw88461-v2-20261213/SEND.sh

# 3) 真发
bash patches/upstream/aw88461-v2-20261213/SEND.sh --yes
```

`SEND.sh` 不带参数 = dry-run，已实跑 **rc=0**（11 收件人、linux-sound 在、纯 ASCII）。

## 5 门禁读数（2026-12-11 实跑）

| 门 | 命令 | 读数 |
|---|---|---|
| G1 落地 | `git am`（base = `f8943fa8851c` + 01/10 + 02/10） | **rc=0**；应用后的 commit 只剩正文 + SoB（v2 段被 tearline 吃掉，已验证） |
| G2 checkpatch | `sound-for-7.5/scripts/checkpatch.pl --strict --no-tree <patch>` | **0 errors / 0 warnings / 0 checks / 90 lines** |
| G3 编译 W=1 | `make O=/tmp/aw88461-v2-b ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 sound/soc/codecs/aw88461.o` | **rc=0**，无告警 |
| G4 提交信息 | `scripts/msg-style-check.py <patch>` | **GREEN**（正文 13 行 / 最长 73 列 / 3 段） |
| G5 trailer | `awk '/^---$/{exit}{print}' \| grep -c '^Signed-off-by:'` | **1** |
| G6 AI 披露 | 披露行号 > 首个 `---` 行号 | **33 > 22 ✓** |
| G7 dry-run | `bash SEND.sh`（无 `--yes`） | **rc=0**，11 收件人 |
| 交叉验证 | v2 + 04/10…10/10（本件之后的重导件）串起来再编译 | **rc=0**（同时暴露 06/08/10 的重导点，见报告 §4） |

## 6 已知限制 / 发前还差什么

1. **频门**：`2026-12-11` 当天 7 个键已满（12-11T03:58:26Z 那批）；同族两版间隔 ≥2 天 ⇒ 最早
   **2026-12-13T03:58Z**（self-NACK 记的 04:00Z），且当天独占（不再排别的 series）。
2. **族名陷阱**：`send-rate.py` 的 family 键按系列名剥掉尾部 `-YYYYMMDD` 得到。本目录叫
   `aw88461-v2-20261213` ⇒ 族 = `aw88461`，与已发的 `aw88461-followup` 族**不同**，族间隔层会
   静默放过（实测 `--series aw88461-v2-20261213 --date 2026-12-12` 也 rc=0）。按 §4 用
   `--series aw88461-followup-v2-20261213` 跑门才会拦。**本 lane 不改目录名**（写边界只到本目录）。
3. **系列后续件的重导**：本件在 03 位置改了 reset 脉冲的形状 ⇒ 已投的 06/10（以及 08、10）
   在别人树上不再能干净 apply。实测重导点见报告 §4，逐处都是机械改。
4. `Fixes:` 见 §3（无上游 commit 可指，故不加）。
5. 真机回归（无 RSTN 板的 probe / shutdown）本机做不了：Y700 的板子上有 RSTN。属「需上机」项。
