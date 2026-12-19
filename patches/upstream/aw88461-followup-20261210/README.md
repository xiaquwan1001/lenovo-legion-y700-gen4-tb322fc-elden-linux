# aw88461 —— Marco Giunta 评审的增量补丁集（r72 起，r74 追加两枚；**未发**）

> 状态：**只备料，未投递**（2026-12-10 收口裁决：本目录为唯一真源；旧路径 `aw88461-v4-20261210/` 已降为一行 redirect，原因 = Marco 要求增量而非 v4）。等 L0 复核（三件：补丁 12 枚 checkpatch GREEN / 回信 3 封 msg-style GREEN /
> 逐条回应无遗漏）后再发；发送日另定（频率门 + 放宽节奏，见下）。
> 来源 = Marco Giunta 2026-12-09 三封（INBOX seq 12052/12053/12054，原文 `out/mail-20261210/aw88461-marco/`）
> + 2026-12-10 17:57 那封（INBOX seq 12364 的引用块；追加 0011/0012，见 §1 #12/#13）。

## 0. 为什么叫 followup 不是 v4

Marco 原文：「I see that Mark has already applied the series, so please treat my comments as things to
address with incremental patches on top, rather than as a v4.」⇒ 命名 `aw88461-followup-20261210/`；
`TASKS/NEXT.md` 指针同此名（旧口径「v4」作废）。

## 1. 逐条判词（13 组，含取舍理由）

| # | Marco 意见（出处） | 判词 | 落在哪 |
|---|---|---|---|
| 1 | `AW88461_I2SEN` 定义成 `BIT(3)`；I2SCTRL1 的 bit3 是 I2SSR 最高位，`0b1000` 恰好是 48 kHz 码；真正的 I2SEN = SYSCTRL bit6 从未置位（12052 §2 / 12054 宏段） | **成立，已修**（`I2SEN = SYSCTRL bit 6` 的出处 = Marco 引数据手册；树内无该位定义，`aw88261.h` 只给 `SYSCTRL_REG 0x04`） | 0002（`AW88461_I2SSR_48KHZ=8` 显式；I2SEN=BIT(6)，start 置 / stop 清） |
| 2 | `hw_params()` 与 `recover()` 写 I2SCTRL1 的 `GENMASK(9,0)`，clobber I2SMD 并覆盖 I2SSR | **成立，已修** | 0002（逐字段掩码 I2SSR/I2SBCK/I2SFS，`I2SCTRL1_MASK` 只含这三段） |
| 3 | mixer 控制是用户态 ABI：名字 `Playback Volume`、无类型 0–1023（底部全等于 mute）、反向 | **成立，已修**；`Playback Switch`/profile get-set 留给 ABI 小系列（理由：profile 尚未暴露，静音语义要单独定） | 0005（`PCM Playback Volume` + `DECLARE_TLV_DB_MINMAX(-9623, 0)` + 去掉 profile 偏移） |
| 4 | 应与 aw88261 对齐；start/stop 用 PCM trigger 的 work item 而非 DAPM event（要说明或改） | **部分接受**：work item 保留（序列含 I2C + PLL/ready 轮询会睡，trigger 可在原子上下文调用），**但未验证 DAPM-only 时 PLL 是否先于 BCK 锁定** ⇒ 回信承诺上机验证后再改或写清约束 | `reply-marco-driver.txt`；代码暂不动 |
| 5 | 固件继续在 I2C probe 里加载（像 aw88395），别学 aw88261 的 component probe | **接受，即保持现状** | 无改动（0003 只改 reset/默认名/DVDD） |
| 6 | binding：`reset-gpios` 应可选（RSTN 可拉高）、`firmware-name` 不应必填（驱动有默认名）、`awinic,sync-flag: false` 描述驱动不是硬件、`dvdd-supply` 的 else 分支要放行 AW88461 | **四条全部成立** | 0001；驱动侧配套 = 0003（默认名 `aw88461_acf.bin` + 可选 reset ⇒ 无 RSTN 时故障只能 park）；r74 追加 = 0011/0012（见 #12/#13） |
| 7 | `select FW_LOADER` 不需要 | **成立** | 0004 |
| 8 | 可读性：`*_REG`/`*_MASK`/`*_SOFT_RESET_VALUE` 命名、if 链改 switch、`devm_kzalloc_flex()`、`__free(firmware)` 替 `release_firmware()`、`devm_kzalloc_obj()`、`dev_err_probe()`、stop 里 goto 统一、删三元、延迟/轮询具名、去魔法数 | **全部接受**；`.h` 拆分（Marco 标为 optional）留到 profile 控制落地时 | 0006（具名延迟 + 厂商值）、0007（loader）、0008（probe）、0009（stop 路径）、0010（命名） |
| 9 | loader 里那段寄存器地址白名单「数据手册和厂商驱动里都找不到，这些区间哪来的？」 | **成立**：来源是早前一轮评审建议 + 一张 ACF 镜像，**无法指到手册/aw882xx** ⇒ 直接删（regmap `max_register=0x7f` 已挡越界；`0xff` 哨兵**仍要求 value=0**，非零哨兵不再被静默丢弃而是写寄存器失败——复核 §差异 9 之后收紧） | 0007 |
| 10 | 功能面缺口：8 k–192 kHz、16/20/24/32 bit、left/right justified、TDM + `set_tdm_slot()`、24-bit 槽的 48fs I2SBCK、8/16/32 kHz 的 CCO_MUX、profile info/get/set | **认账，但不在本集**：目标板只跑 48 kHz 立体声 I2S，这些路径在本机**无法被验证**；按 aw88261 模板另起一个系列 | 回信承诺；`TASKS/UPSTREAM.md` G-E1 行追加待办 |
| 11 | 流程：两天内 3 个系列太快，要给人类时间 | **接受** | 回信；`PITFALLS` 无新增（已由「投前 _ 频率门」覆盖） |
| 12 | 「`dvdd` 用 `devm_regulator_get_enable_optional()` → 改 `devm_regulator_get_enable()`；DVDD 在这颗芯片上恒在，optional 是给可能缺 DVDD 的板子」（12364 引用块第 1 条，同 aw88261） | **成立**：DVDD 是这颗芯片的引脚，板子漏写 `dvdd-supply` 时 optional 会「成功但不使能任何东西」，probe 要到第一次寄存器访问才失败 | 0011（一行；两种写法都落到 `_devm_regulator_get_enable()`，**devm disable 与 unwind 顺序不变** = `drivers/regulator/devres.c:80`） |
| 13 | 「binding 里 `reset-gpios` 已是 optional ⇒ 驱动改用 `devm_gpiod_get_optional()`；reset GPIO 缺失时跳过 reset toggle 与其 sleep，对齐 aw88399」（同上第 2 条） | **前半已成立**（0003 已是 `devm_gpiod_get_optional()`）；**后半成立且是真缺陷**：脉冲无条件跑 ⇒ 无故两次 `usleep_range`，且 `gpiod_set_value_cansleep()` 对 NULL 描述符返回 `-EINVAL` | 0012（`aw88461_hw_reset()` 早期返回；probe / `recover()` 改调它；devm park action `aw88461_reset()` 补同一 guard） |

## 2. 补丁（12 枚，均含 AI 披露段）

| 件 | 主题 | checkpatch --strict |
|---|---|---|
| 0001 | binding：删 AW88461 的多余约束 + dvdd else 分支 | 0E/0W/0C |
| 0002 | I2SEN + I2SCTRL1 逐字段写 | 0E/0W/0C |
| 0003 | 无 RSTN / 默认固件名 / DVDD | 0E/0W/0C |
| 0004 | 删 `select FW_LOADER` | 0E/0W/0C |
| 0005 | 音量控制 TLV + 名字 + 去 profile 偏移 | 0E/0W/0C |
| 0006 | 具名延迟/轮询（PLL 100 ms → 20 ms，静音后 10 ms → 5 ms） | 0E/0W/0C |
| 0007 | 简化 loader（scoped fw / kzalloc_flex / 去 kmemdup / 去白名单） | 0E/0W/0C |
| 0008 | probe 用 `dev_err_probe()` + audio-channel 必填 | 0E/0W/0C |
| 0009 | stop 错误路径统一 goto + fade 参数命名 | 0E/0W/0C |
| 0010 | 寄存器/掩码命名（纯机械） | 0E/0W/0C |
| 0011 | DVDD 改 `devm_regulator_get_enable()`（2026-12-10 17:57 那封的第 1 条） | 0E/0W/0C |
| 0012 | reset GPIO 缺失时跳过脉冲与两次 sleep（同上第 2 条） | 0E/0W/0C |

**编号口径（r74 起）**：0011/0012 是 2026-12-10 17:57 那封（INBOX seq 12364 引用块）追加的两条，
`Subject` 写成 `[PATCH 11/12]` / `[PATCH 12/12]`，而 0001–0010 仍是旧导出的 `x/10`、
`0000-cover-letter.patch` 的 shortlog/diffstat 仍只描述 10 枚。**发前必须整套重导**：
`git format-patch -12 --cover-letter -o <目录>`（否则 `x/N` 自相矛盾）。

## 2b. 门禁（0001–0010，r72 实跑）

| 门 | 命令 / 读数 | 结果 |
|---|---|---|
| G1 顺序落地 | 在 `f8943fa8851c`（= v3 已应用基线）上 `git apply --check` + `git apply` 逐枚 | **10/10 rc=0**；合后 `git diff --shortstat` = `3 files changed, 194 insertions(+), 170 deletions(-)`（= 封面 diffstat） |
| G2 checkpatch | `./scripts/checkpatch.pl --strict --no-tree --no-signoff <每枚>` | **10/10 = 0E / 0W / 0C** |
| G3 编译 | `make -C tree O=../b ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 sound/soc/codecs/aw88461.o` | **rc=0，W=1 无告警** |
| G4 dt_binding_check | `PATH=$HOME/.local/bin:$PATH make … DT_SCHEMA_FILES=…/awinic,aw88395.yaml dt_binding_check` | **rc=0**（无诊断；见 `gates-lane-0001-0005.log` G4） |
| G5 binding 语义 | `dt-validate` 对 3 个手工 DTB（`out/aw88461-marco-r72/*.dts`） | 改后 aw88461+dvdd+sync-flag **0 条**；aw88395+dvdd 仍判 False schema；aw88261 缺 dvdd 仍判 required。**改前同一 DTB 报 4 条**（G5b 对照） |
| G6 提交信息 | `scripts/msg-style-check.py <目录>` | **VERDICT: GREEN**（封面 + 10 枚全 OK；R2 注释复述比已降到 0.60 以下） |
| G6b trailer（2026-12-10 复核后新增） | `awk '/^---$/{exit}{print}' 0*.patch \| grep -c '^Signed-off-by:'` | **11/11 = 1**（复核抓到 0000、0006–0010 六枚为 0；已 `git rebase --signoff` + 封面补 SoB。**此后以「trailer=0 即 FAIL」为判据**，不能只看 msg-style 的 GREEN） |
| G7 回信 | `scripts/msg-style-check.py --reply <每封>` | **3/3 GREEN**（各 12 行自有正文） |

- `gates-lane-0001-0005.log` = 本轮 lane 对 0001–0005 的原始输出（含 G4/G5/G5b）；**日志里写的路径是旧目录名 `aw88461-v4-20261210/`（已迁），且 G3 用的是另一棵树 `mine@fc269bcf`** —— 读它时按「读数对应 0001–0005」理解，0006–0010 由父代理同口径复跑（本表 G2/G3/G6b）。
- **未跑**：真机播放回归（见 §4）。

## 2c. 0011/0012 的门禁读数（2026-12-10，r74）

| 门 | 命令 | 读数 |
|---|---|---|
| 顺序落地 | 在 `f8943fa8851c` 新 worktree `/tmp/aw88461-r74-apply` 逐枚 `git apply --check` + `git apply` | **12/12 rc=0**；合后 `git diff --shortstat` = `3 files changed, 210 insertions(+), 174 deletions(-)` |
| 落地≡提交 | `git -C /tmp/aw88461-r74-apply diff` vs `git -C tree diff f8943fa8851c` | 两份 diff **sha256 相同**（`b2fd97b4…8f52be`） |
| checkpatch | `./scripts/checkpatch.pl --strict --no-tree --no-signoff 0011/0012` | **2/2 = 0E / 0W / 0C**（0012 首版 `WARNING: Prefer a maximum 75 chars per line` 已改折行后清零） |
| 编译 W=1 | `make -C tree O=/tmp/aw88461-r72/b ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 sound/soc/codecs/aw88461.o` | **rc=0，无告警**（`CC [M] sound/soc/codecs/aw88461.o`） |
| 提交信息 | `scripts/msg-style-check.py 0011/0012` | **2/2 GREEN** |
| trailer | `awk '/^---$/{exit}{print}' … \| grep -c '^Signed-off-by:'` | **2/2 = 1** |
| dt_binding_check | 未跑：0011/0012 **不动 binding**（纯驱动） | 不适用 |

## 3. 回信（3 封，逐封对应三封原信；msg-style-check --reply 全 GREEN）

| 件 | 对应 | 自有正文 |
|---|---|---|
| `reply-marco-cover.txt` | 12052（cover + 两条 bug + 流程；带 To/Cc/In-Reply-To/References 头） | 12 行 |
| `reply-marco-binding.txt` | 12053（binding 四条；带 To/Cc/In-Reply-To/References 头） | 12 行 |
| `reply-marco-driver.txt` | 12054（driver 逐段；带 To/Cc/In-Reply-To/References 头） | 12 行 |

三封的 `*** AI-assistance disclosure ***` **都在正文开头**（`AGENTS.md` 三件前提 ①；2026-12-10 按复核意见从末尾挪到开头，并同时压行以守住 R7=12）；VERDICT: GREEN（`scripts/msg-style-check.py --reply`）。
回信里每条论断的出处 = `claims.tsv`（C0–C11：v3 已合入的 commit、aw88261.h 的行号、`dt-validate` 的 DTB 读数…）。

## 4. 未验证面（发前必须知道）

1. **真机播放未回归**：本集把 PLL 等待 100 ms → 20 ms、静音后 10 ms → 5 ms（对齐 aw882xx）。
   设备上 aw88461 只做过 I2C probe 取证（`archive/20261219-reports-old/device-probe-20261201.md`），**没有本驱动的播放回归**；
   发前若要上机，需把驱动进内核并放一段音频，看 `dmesg` 有无 `PLL lock failed` / `amplifier ready failed`。
2. `set_tdm_slot`/全速率/CCO_MUX/profile 控制等 10 号项未做（已在回信与封面声明为下一系列）。
3. `PITFALLS`/`TASKS` 里的「v4」旧名作废：本目录 = 唯一真源（原 `aw88461-v4-20261210/` 已并入并删除）。
4. **需人裁定（r74 新增，未擅自决定）**：0011 让 DVDD 变成「必须真的存在」，但 binding 里
   `dvdd-supply` 对 aw88461 既非 required 也未禁止（0001 只放行了 else 分支）。两个选项：
   (a) 保持现状 —— 漏写时 regulator 层回落 dummy + `dev_warn`，probe 不失败；
   (b) 把 `dvdd-supply` 加进 aw88461 的 `required:` —— 语义更贴 Marco 的「DVDD 恒在」，
   但会收紧 schema，可能影响已有 DTS（本机 DTS 有该属性）。**加 required 属 API 变更，留给用户拍板。**
5. **发信门（2026-12-10 起硬门）**：Marco 的「两天三系列」反馈已入闸 ⇒ `scripts/send-rate.py` 第二段
   （目标列表 7 天 ≤2、同族间隔 ≥2 天；`--self-test` 42/0，报告 `reports/send-pace-gate-20261210.md`）。
   本集 2026-12-10 判定 = **rc=1**（`kernel.org` 当日已有 1 次 series）⇒ 最早顺延到下一个 UTC 日；
   三封回信（`reply-marco-*.txt`）属 reply 类，不受该门限制。

## 5. 复现

```sh
# 树：/tmp/aw88461-r72/tree（v3 applied 基点 f8943fa8851c，2026-12-10 r74 后 HEAD = 72c650ff69b0）
cd /tmp/aw88461-r72/tree && git log --oneline f8943fa8851c..HEAD      # 12 个 commit
git diff f8943fa8851c..HEAD                                           # 与 0001–0012 顺序 apply 后逐字节相同
# r74 单独复验（新 worktree，不污染上面那棵）：
git worktree add --detach /tmp/aw88461-r74-apply f8943fa8851c
for f in patches/upstream/aw88461-followup-20261210/0[01][01][0-9]-*.patch; do
  case $f in *0000*) continue;; esac; git -C /tmp/aw88461-r74-apply apply "$f"; done
git -C /tmp/aw88461-r74-apply diff | sha256sum                        # b2fd97b4…8f52be
```
