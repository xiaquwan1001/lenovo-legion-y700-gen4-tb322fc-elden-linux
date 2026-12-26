# aw88461 v2 备料 —— 03/10 的善后两枚（互斥可选；**只备料，未投递**）

> 状态：**备料完成，未实发、未 `--request`、未 push**（2026-12-11，r78 lane C，台账 B23；r77 首版备料后按 L0 裁定改两枚）。
> 触发：sashiko 2026-12-11T04:09Z 对已投 `[PATCH 03/10]` 判 **High** —— 复核成立，
> 04:41:45Z 已发 self-NACK（`out/mail-r76/SENT-aw88461-0003-selfnack.md`）承诺替换版改用
> `devm_regulator_get_enable()`。本目录 = 那份承诺的兑现件。
> 门读数逐门见 `GATES-v2.md`；本 README 讲形态与判据。

## 1 形态：两枚，**互斥可选**（不是系列）

| 文件 | 形态 | Subject | pre-image | 12-13 实发含义 |
|---|---|---|---|---|
| `0001-ASoC-codecs-aw88461-support-boards-without-RSTN-and-.patch` | **替换件**（原位换掉 03/10） | `[PATCH v2] …support boards without RSTN and a default image` | `01/10 + 02/10` 已应用（BASELINE.tsv 行 1） | 选它 ⇒ 已投的 04..10 里有 3 枚（06/08/10）要按 `reports/aw88461-v2-prep-20261211.md` §4 重导 |
| `0002-ASoC-codecs-aw88461-fix-the-DVDD-lookup-and-the-RSTN.patch` | **增量件**（叠在完整 01..10 之后） | `[PATCH] …fix the DVDD lookup and the RSTN-less paths` | `0001..0010` 全部已应用（BASELINE.tsv 行 2） | 选它 ⇒ 已投 11 枚原样收下，本件零冲突落地 |

**两枚动的是同一段代码、交付的是同一件事**（最终 `aw88461.c` 等价，见
`reports/aw88461-v2-followup-prep-20261211.md` §4：r77 实测两条路径整树 sha 逐字节相同），
所以**只能二选一投递，不能同发**。`SEND.sh` 用 `--form=increment|replacement` 选（默认
increment，= r77 时 L0 对 aw88461-followup-fix-20261213 的裁定方向）；发送日 L0 拍板用哪枚。

为什么保留两枚而不是只留一枚：L0 在 12-11 先后裁过两个方向（先替换、后改增量），两枚各有代价
（替换件让维护者重导 3 枚已投件；增量件多占一次投递且依赖 11 枚全被收下）。裁决成本低于猜错成本，
故都备齐、判据写清，发送日选。

## 2 `enable` 的最终形态（两枚一致）

- 只出现**一处**：`devm_regulator_get_enable(&client->dev, "dvdd")`（无 `_optional`）。
- 语义依据（树内实读，r77 备料时核过）：`drivers/regulator/devres.c:83-103` 按 `get_type` 分派；
  `drivers/regulator/core.c:2442-2461` 里 `NORMAL_GET` 在 supply 缺席时给 dummy regulator（`dev_warn`），
  `OPTIONAL_GET` 才返回 `-ENODEV`。⇒ 无 `dvdd-supply` 的板走 dummy、probe 正常；写了 supply 但没
  ready 的板 `-EPROBE_DEFER` 照常透传。先例 `sound/soc/codecs/aw88261.c:1277`。
- 这一条同时**作废 deferred 0011**（它从未投出，与本件是同一调用点的两种写法）。

## 3 折入 / 留 deferred 的 Medium 清单（判据）

| 来源 | 处置 | 判据 |
|---|---|---|
| deferred 0011（DVDD 无条件请求） | **折入**（两枚都含） | 与被替换的 03/10 是同一行，拆开会出现「先 optional 再非 optional」的重复 |
| deferred 0012（`aw88461_hw_reset()` 无 RSTN 早退；probe / recover 改调） | **折入**（两枚都含） | 0012 修正的是 03/10 引入的 RSTN-optional 路径，属同一评审件的收尾；且 0012 原文一句事实错误已改（`gpiod_set_value_cansleep(NULL)` 是静默 no-op，不是 -EINVAL，树内 `gpiolib.c` 实读） |
| sashiko Medium：shutdown 无 RSTN 不停功放 | **折入**（两枚都含） | 0012 加 guard 后，无 RSTN 板的 shutdown 变空操作，`TXEN`/`I2SEN`/`AMPPD\|PWDN` 留在芯片里；`aw88461_stop()` 是唯一按序收掉的路径 ⇒ 实质 bug |
| sashiko Medium：`I2SEN` 残留 | **不另改**（已投 02/10 已收） | `aw88461_down()` 与 `aw88461_stop()` 都已写 `I2SEN=0`（02/10 加的）；增量件的 shutdown→stop 路径覆盖到无 RSTN 板 |
| sashiko Medium：缺 `Fixes:` | **不加**（L0 2026-12-11 裁定 A） | 本条修复对象是尚未合入的评审件（03/10）自身引入的缺陷，无上游 commit 可指（broonie/sound for-7.5 里动过 aw88461.c 的 commit 只有 v3 驱动 `e316e097ee6009a61b012eead2cc8388f572baf6`，2026-12-11 现查；该 commit 无这些缺陷，硬指它是造假）。若 broonie 先收了某版再修，需对**那枚 commit** 重出 `Fixes:` |

## 4 外门（本目录只给命令，均未执行）

```bash
CC="lgirdwood@gmail.com,robh@kernel.org,krzk+dt@kernel.org,conor+dt@kernel.org,perex@perex.cz,tiwai@suse.com,linux-sound@vger.kernel.org,devicetree@vger.kernel.org,linux-kernel@vger.kernel.org"

# 0) 频门（必须用 followup 族名，否则族间隔层看不到 12-11 那版 —— 见 §6.2）
python3 scripts/send-rate.py --check --date 2026-12-13 --to broonie@kernel.org --cc "$CC" \
    --series aw88461-followup-v2-20261213      # 12-11 现跑 rc=1（PACE-BLOCKED，见 GATES-v2.md G9）

# 1) 审批闸（逐次；本 lane 未跑）
bash scripts/send-approval.sh --request --series patches/upstream/aw88461-v2-20261213 \
    --send-sh patches/upstream/aw88461-v2-20261213/SEND.sh

# 2) 预检 G1–G8：--tree/--base 按 BASELINE.tsv 对应行现搭（increment 用行 2 的树）
bash scripts/send-preflight.sh --series patches/upstream/aw88461-v2-20261213 \
    --tree <BASELINE.tsv 对应行的干净 worktree> --base <该树 HEAD> \
    --send-sh patches/upstream/aw88461-v2-20261213/SEND.sh

# 3) 真发（形态先拍板）
bash patches/upstream/aw88461-v2-20261213/SEND.sh --form=<increment|replacement> --yes
```

`SEND.sh` 不带参数 = dry-run，两种形态均已实跑 **rc=0**（11 收件人、linux-sound 在、纯 ASCII）。

## 5 门禁读数（2026-12-11 r78 现跑，逐门原文见 GATES-v2.md）

| 门 | 0001（替换件） | 0002（增量件） |
|---|---|---|
| G1 落地 `git apply --check` | base=`f8943fa8851c`+01+02 ⇒ **rc=0**（`git am` 亦 rc=0） | base+`0001..0010` ⇒ **rc=0**（`git am` 亦 rc=0） |
| G2 checkpatch `--strict --no-tree` | **0E/0W/0C**，90 行 | **0E/0W/0C**，62 行 |
| G3 msg-style | **GREEN** | **GREEN** |
| G5/G6 SoB=1、披露在 tearline 下 | ✓（22/33） | ✓ |

## 6 已知限制 / 发前还差什么

1. **频门**：`send-rate --check --date 2026-12-13 --series aw88461-followup-v2-20261213` 在
   2026-12-11 现跑 = **rc=1**（`family:aw88461-followup PACE-BLOCKED`：节奏层用真实 now，
   12-11T09:58Z 距 12-11T03:58:26Z 不足 2 天）。⇒ 最早 **2026-12-13T03:58Z** 之后重跑才 rc=0，
   且当天独占（不再排别的 series）。
2. **族名陷阱**：family 键 = 系列名剥掉尾部 `-YYYYMMDD`。目录名 `aw88461-v2-20261213` ⇒ 族
   `aw88461`，与已发 `aw88461-followup` 族不同，族间隔层**静默放过**。频门命令必须写
   `--series aw88461-followup-v2-20261213`。本 lane 不改目录名（写边界只到本目录）。
3. **replacement 形态的重导代价**：若发送日选 0001，已投 06/08/10 三枚要按
   `reports/aw88461-v2-prep-20261211.md` §4 的逐处解法重导（r77 实测 2/1/1 处冲突，全机械改）。
4. 真机回归（无 RSTN 板的 probe / shutdown）本机做不了：Y700 的板子上有 RSTN。属「需上机」项，
   发信不声称验证过。
