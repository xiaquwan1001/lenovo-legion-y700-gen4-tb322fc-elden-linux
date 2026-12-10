# aw88461 —— Marco Giunta 评审的增量补丁集（r72，**未发**）

> 状态：**只备料，未投递**（2026-12-10 收口裁决：本目录为唯一真源；旧路径 `aw88461-v4-20261210/` 已降为一行 redirect，原因 = Marco 要求增量而非 v4）。等 L0 复核（三件：补丁 10 枚 checkpatch GREEN / 回信 3 封 msg-style GREEN /
> 逐条回应无遗漏）后再发；发送日另定（频率门 + 放宽节奏，见下）。
> 来源 = Marco Giunta 2026-12-09 三封（INBOX seq 12052/12053/12054，原文 `out/mail-20261210/aw88461-marco/`）。

## 0. 为什么叫 followup 不是 v4

Marco 原文：「I see that Mark has already applied the series, so please treat my comments as things to
address with incremental patches on top, rather than as a v4.」⇒ 命名 `aw88461-followup-20261210/`；
`TASKS/NEXT.md` 指针同此名（旧口径「v4」作废）。

## 1. 逐条判词（11 组，含取舍理由）

| # | Marco 意见（出处） | 判词 | 落在哪 |
|---|---|---|---|
| 1 | `AW88461_I2SEN` 定义成 `BIT(3)`；I2SCTRL1 的 bit3 是 I2SSR 最高位，`0b1000` 恰好是 48 kHz 码；真正的 I2SEN = SYSCTRL bit6 从未置位（12052 §2 / 12054 宏段） | **成立，已修**（`I2SEN = SYSCTRL bit 6` 的出处 = Marco 引数据手册；树内无该位定义，`aw88261.h` 只给 `SYSCTRL_REG 0x04`） | 0002（`AW88461_I2SSR_48KHZ=8` 显式；I2SEN=BIT(6)，start 置 / stop 清） |
| 2 | `hw_params()` 与 `recover()` 写 I2SCTRL1 的 `GENMASK(9,0)`，clobber I2SMD 并覆盖 I2SSR | **成立，已修** | 0002（逐字段掩码 I2SSR/I2SBCK/I2SFS，`I2SCTRL1_MASK` 只含这三段） |
| 3 | mixer 控制是用户态 ABI：名字 `Playback Volume`、无类型 0–1023（底部全等于 mute）、反向 | **成立，已修**；`Playback Switch`/profile get-set 留给 ABI 小系列（理由：profile 尚未暴露，静音语义要单独定） | 0005（`PCM Playback Volume` + `DECLARE_TLV_DB_MINMAX(-9623, 0)` + 去掉 profile 偏移） |
| 4 | 应与 aw88261 对齐；start/stop 用 PCM trigger 的 work item 而非 DAPM event（要说明或改） | **部分接受**：work item 保留（序列含 I2C + PLL/ready 轮询会睡，trigger 可在原子上下文调用），**但未验证 DAPM-only 时 PLL 是否先于 BCK 锁定** ⇒ 回信承诺上机验证后再改或写清约束 | `reply-marco-driver.txt`；代码暂不动 |
| 5 | 固件继续在 I2C probe 里加载（像 aw88395），别学 aw88261 的 component probe | **接受，即保持现状** | 无改动（0003 只改 reset/默认名/DVDD） |
| 6 | binding：`reset-gpios` 应可选（RSTN 可拉高）、`firmware-name` 不应必填（驱动有默认名）、`awinic,sync-flag: false` 描述驱动不是硬件、`dvdd-supply` 的 else 分支要放行 AW88461 | **四条全部成立** | 0001；驱动侧配套 = 0003（默认名 `aw88461_acf.bin` + 可选 reset ⇒ 无 RSTN 时故障只能 park + `devm_regulator_get_enable_optional("dvdd")`） |
| 7 | `select FW_LOADER` 不需要 | **成立** | 0004 |
| 8 | 可读性：`*_REG`/`*_MASK`/`*_SOFT_RESET_VALUE` 命名、if 链改 switch、`devm_kzalloc_flex()`、`__free(firmware)` 替 `release_firmware()`、`devm_kzalloc_obj()`、`dev_err_probe()`、stop 里 goto 统一、删三元、延迟/轮询具名、去魔法数 | **全部接受**；`.h` 拆分（Marco 标为 optional）留到 profile 控制落地时 | 0006（具名延迟 + 厂商值）、0007（loader）、0008（probe）、0009（stop 路径）、0010（命名） |
| 9 | loader 里那段寄存器地址白名单「数据手册和厂商驱动里都找不到，这些区间哪来的？」 | **成立**：来源是早前一轮评审建议 + 一张 ACF 镜像，**无法指到手册/aw882xx** ⇒ 直接删（regmap `max_register=0x7f` 已挡越界；`0xff` 哨兵**仍要求 value=0**，非零哨兵不再被静默丢弃而是写寄存器失败——复核 §差异 9 之后收紧） | 0007 |
| 10 | 功能面缺口：8 k–192 kHz、16/20/24/32 bit、left/right justified、TDM + `set_tdm_slot()`、24-bit 槽的 48fs I2SBCK、8/16/32 kHz 的 CCO_MUX、profile info/get/set | **认账，但不在本集**：目标板只跑 48 kHz 立体声 I2S，这些路径在本机**无法被验证**；按 aw88261 模板另起一个系列 | 回信承诺；`TASKS/UPSTREAM.md` G-E1 行追加待办 |
| 11 | 流程：两天内 3 个系列太快，要给人类时间 | **接受** | 回信；`PITFALLS` 无新增（已由「投前 _ 频率门」覆盖） |

## 2. 补丁（10 枚，均含 AI 披露段）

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

## 2b. 门禁（本轮实跑）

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
   设备上 aw88461 只做过 I2C probe 取证（`reports/device-probe-20261201.md`），**没有本驱动的播放回归**；
   发前若要上机，需把驱动进内核并放一段音频，看 `dmesg` 有无 `PLL lock failed` / `amplifier ready failed`。
2. `set_tdm_slot`/全速率/CCO_MUX/profile 控制等 10 号项未做（已在回信与封面声明为下一系列）。
3. `PITFALLS`/`TASKS` 里的「v4」旧名作废：本目录 = 唯一真源（原 `aw88461-v4-20261210/` 已并入并删除）。
4. **发信门（2026-12-10 起硬门）**：Marco 的「两天三系列」反馈已入闸 ⇒ `scripts/send-rate.py` 第二段
   （目标列表 7 天 ≤2、同族间隔 ≥2 天；`--self-test` 42/0，报告 `reports/send-pace-gate-20261210.md`）。
   本集 2026-12-10 判定 = **rc=1**（`kernel.org` 当日已有 1 次 series）⇒ 最早顺延到下一个 UTC 日；
   三封回信（`reply-marco-*.txt`）属 reply 类，不受该门限制。

## 5. 复现

```sh
# 树：/tmp/aw88461-r72/tree（v3 applied 基点 f8943fa8851c，HEAD f1c7bdba38d3）
cd /tmp/aw88461-r72/tree && git log --oneline f8943fa8851c..HEAD
git diff f8943fa8851c..HEAD            # == series.diff (sha256 见 SHA256SUMS)
```
