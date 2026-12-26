# aw88461 v2 sashiko 评审分诊与整改 —— 2026-12-21

> 对象：2026-12-20T03:05:50Z 实发的 v2 系列（`kernel/aw88461/audio/drafts/aw88461-v2-20261220/`，
> cover + 11；`aw88461-followup-v2-20261220`）当日收到的 **3 封 sashiko 机器人评审**
> （1 Medium + 2 Low，共 **4 条 finding**）。
> 方法：只读取证。邮件原文经 `kernel/upstream/scripts/mailctl.py show`（BODY.PEEK，只读）取；
> 代码证据取 v2 落地树 `58c06e33428e`（= `f8943fa8851c` + v2 11 commit）与基线
> `f8943fa8851c`；**未上机、未外发、未发帖**。
> 产出：完整 v3 重投件在 `kernel/aw88461/audio/drafts/aw88461-v3-20261221/`（详见其 README/PLAN）。

## 0. 数字结论

| # | MID（邮件 seq） | 补丁 | 级别 | 判定 | 处置（v3） |
|---|---|---|---|---|---|
| F1 | `sashiko-outbox-280078@kernel.org`（15918） | 03/11 | **Medium** | **成立（代码层缺口）**；「软复位不能清 sticky SYSST」这一机制断言 **未证实**（需手册/上机） | 0003：`recover()` 不再早退，无 GPIO 时仍跑 `apply_seq()` 软复位 + I2SCTRL1 恢复 |
| F2 | `sashiko-outbox-280078@kernel.org`（15918） | 03/11 | Low | **成立** | 0003：新增 `aw88461_hw_reset()` 无 reset 早退；devm 动作仅在 `amp->reset` 存在时注册 |
| F3 | `sashiko-outbox-280074@kernel.org`（15917） | 06/11 | Low | **成立** | 0006：补 `Fixes: e316e097ee60 (...)` |
| F4 | `sashiko-outbox-280069@kernel.org`（15916） | 07/11 | Low | **成立** | 0007：延迟/轮询/超时按步骤命名（12 常量）+ slack 具名（4 常量），数值不变 |

3 封邮件 → 4 条 finding **全部成立**（其中 Medium 的硬件机制断言仍标注「未证实」）。
v3 本地门全过（`git am` / checkpatch / W=1 / dt_binding_check / msg-style / mailinfo / ASCII）。

2026-12-22 追加 **K1（真人评审，Krzysztof Kozlowski）**：对 v2 01/11 回复（seq 16445，
MID `<20261222-gay-tarsier-of-effort-6d988b@quoll>`）——认可删 `reset-gpios`/`firmware-name`
必填，但不接受以「`awinic,sync-flag` 是 driver capability」为由为 AW88461 放行该属性
（「If it is wrong, for sure should not keep spreading to new devices」）。
**判定：成立**（Marco 2026-12-09 的原意是「该约束描述驱动而非硬件」，被作者扩写成
「所以不应拒绝」；代码事实：仅 `aw88261.c:1266`/`aw88081.c:1053`/`aw88166.c:1719` 读该属性，
`aw88461.c` 不读，本机板卡两颗 AW88461 DTS 也不带）。**v3 0001 已回改**：恢复
`awinic,sync-flag: false`，只保留两项放宽与 dvdd-supply 修正；提交信息改成
「The AW88461 has no phase-sync input, so keep rejecting awinic,sync-flag for it」。
回信草稿 = `kernel/aw88461/audio/drafts/aw88461-v3-20261221/reply-krzk-20261222.txt`。

2026-12-22 15:09:30Z 再收 Krzysztof 第二封（seq 16516，MID
`<7228ccc9-9009-47d7-a297-372f0369dcd4@kernel.org>`）：引我方回信首行
`*** AI-assistance disclosure ***` 后回复「So I am not talking with human. All your
patches will be marked accordingly.」。背景核查（只读）：其此前涉我方线程的 AI/LLM 表态
另有 seq 3899/3901/3976（2026-10-28，无披露时指责 LLM 文本）与 10-29 报告存档
「And not with LLM.」。处置：技术点已在 16445 与 v3 0001 收束，**不再主动回信**；
后续对其线程披露放 tearline 下或文末一行最短句，并走用户二次核对。

## 1. 邮件原文（只读取证）

| seq | Message-ID | Date (UTC) | Subject | In-Reply-To |
|---|---|---|---|---|
| 15916 | `<sashiko-outbox-280069@kernel.org>` | 2026-12-20 03:12:28 | Re: [PATCH v2 07/11] ASoC: codecs: aw88461: use named delays and poll timeouts | `<20261220030550.1032198-8-xiaqinghuan@mail.ustc.edu.cn>` |
| 15917 | `<sashiko-outbox-280074@kernel.org>` | 2026-12-20 03:14:28 | Re: [PATCH v2 06/11] ASoC: codecs: aw88461: give the volume control a TLV and the usual name | `<20261220030550.1032198-7-xiaqinghuan@mail.ustc.edu.cn>` |
| 15918 | `<sashiko-outbox-280078@kernel.org>` | 2026-12-20 03:16:06 | Re: [PATCH v2 03/11] ASoC: codecs: aw88461: support boards without an RSTN line | `<20261220030550.1032198-4-xiaqinghuan@mail.ustc.edu.cn>` |

取信命令（只读，不置 `\Seen`）：

```console
$ python3 kernel/upstream/scripts/mailctl.py search sashiko --field from --days 2
15916|...|sashiko-bot@kernel.org|Re: [PATCH v2 07/11] ASoC: codecs: aw88461: use named delays and poll timeouts|...
15917|...|sashiko-bot@kernel.org|Re: [PATCH v2 06/11] ASoC: codecs: aw88461: give the volume control a TLV and the usual name|...
15918|...|sashiko-bot@kernel.org|Re: [PATCH v2 03/11] ASoC: codecs: aw88461: support boards without an RSTN line|...
$ python3 kernel/upstream/scripts/mailctl.py show 15916   # 同 show 15917 / 15918
```

---

## 2. 逐条分诊

### F1（Medium，15918 / 0003）：无 reset 时 `aw88461_recover()` 跳过软复位

**原文摘录**（sashiko）：
> [Severity: Medium] Should `aw88461_recover()` still fall back to the software
> reset in `aw88461_apply_seq()` when `amp->reset` is NULL?
> `aw88461_apply_seq()` already writes `AW88461_SOFT_RESET` (0x55aa) to `AW88461_ID`
> before replaying the profile, as in the sibling aw88081 and aw88261 drivers.
> Skipping it after a transient fault leaves sticky SYSST fault bits latched,
> making every subsequent `aw88461_start()` fail with -EIO until a power cycle.
> Guarding only the GPIO reset pulse with `if (amp->reset)` keeps the soft-reset
> and `AW88461_I2SCTRL1` recovery path active.

**判定：成立（代码层缺陷/设计缺口）；但「软复位是否能清 SYSST sticky 位」未证实。**

**证据**：
- v2 落地文件 `sound/soc/codecs/aw88461.c`（`58c06e33428e`）`aw88461_recover()` 第 173–188 行：
  第 176–177 行 `if (!amp->reset) return aw88461_down(amp, -EIO);` 直接返回，**先于**第 183 行
  `aw88461_apply_seq(amp)`；因此无 reset 连软复位、profile 重放、I2SCTRL1 恢复（185–187 行）一起被跳过。
- 软复位路径确实存在：同文件第 104–107 行 `regmap_write(map, AW88461_ID_REG, AW88461_SOFT_RESET_VALUE)`
  （`AW88461_SOFT_RESET_VALUE = 0x55aa`，第 34 行）；同族 `aw88261.c:1143`、`aw88081.c:1113`
  同样在初始化/强制重载前写 `SOFT_RESET_VALUE`（本树 `f8943fa8851c` 可核）。
- 后果链在半导体内可推导：`aw88461_start()` 轮询条件含 `(status & AW88461_FAULTS_MASK)`（第 268–274、
  295–300 行），若 sticky 故障位仍在，下一次 start 立刻跳 `recover()` → `!reset` → `down(-EIO)`，
  直到断电。但这一步依赖「0x55aa 软复位不会清 SYSST sticky 位」，**树内无数据手册/实测证据**；
  `reports/aw88461-followup-review-r72-20261210.md:60` 已明确记为「需手册或上机取证」，本轮不碰设备，
  无 RSTN 板本机也没有 ⇒ 该机制断言维持「**未证实**」。
- 反方向风险（为什么仍应修）：即使软复位清不掉 sticky 位，尝试软复位 + 重放序列与提前返回相比无副作用；
  若软复位能清掉，则当前实现会让无 RSTN 板在瞬态故障后永久 `-EIO`。sashiko 要求的「只 guard GPIO 脉冲」
  是保守且与同族一致的写法。

**处置（v3 0003）**：
- `aw88461_recover()` 删除早退，改为 `aw88461_hw_reset(amp)`（无 reset 内部早退）→
  `amp->powered = false;` → `aw88461_apply_seq(amp)` → 恢复 I2SCTRL1 → `aw88461_down(amp, -EIO)`。
  v3 树行号：`sound/soc/codecs/aw88461.c:201-212`、helper `:112-122`。
- 注释与提交信息改写为代码事实（「无 RSTN 时重放 ACF 序列，其开头是芯片软件复位」），
  不再写「Without RSTN there is no way to recover」。有 RSTN 的路径仍是 `hw_reset()` → 原样重放。
- **仍为「需上机/手册」**：无 RSTN 板上软复位是否清 SYSST 粘滞位，未验证；负对照/未证实的口径见 §4。

### F2（Low，15918 / 0003）：probe 无 reset GPIO 仍注册空动作并睡 3.0–3.7 ms

**原文摘录**：
> [Severity: Low] Can the reset action and delays in `aw88461_probe()` be skipped
> when `amp->reset` is NULL? Without a reset GPIO, `devm_add_action_or_reset()`
> registers a no-op callback and the following `usleep_range()` calls sleep 3.0 to
> 3.7 ms per amplifier for a reset pulse that never happens. Wrapping the
> registration, GPIO release, and delays in `if (amp->reset)` avoids both.

**判定：成立。**

**证据**：
- v2 落地 `aw88461_probe()` 第 616–625 行：`devm_gpiod_get_optional()` 允许 `amp->reset == NULL`
  （617 行），随后无条件 `devm_add_action_or_reset(..., aw88461_reset, amp)`（620 行）
  与两段 `usleep_range`（623、625 行）：`1000..1200` + `2000..2500` = **3.0–3.7 ms/颗**；
  两颗功放 probe 白睡 6.0–7.4 ms。
- `gpiod_set_value_cansleep(NULL, ...)` 不会 NULL 解引用：`drivers/gpio/gpiolib.c:386-390`
  `validate_desc()` 对 NULL 返回 0，`VALIDATE_DESC` 直接 return；但仍是一次无意义调用。
- devm 动作在无 reset 时确实被注册（固定在 remove/release 时调用空操作）。

**处置（v3 0003）**：
- 新增 `aw88461_hw_reset()`：`if (!amp->reset) return;` 在两次 `usleep_range()` 之前，
  无 reset 时零延时、零 GPIO 操作；probe 与 `recover()` 共用。
- probe 仅在 `amp->reset` 非空时注册 `aw88461_reset` devm 动作（v3 树 `:650-655`）；
  `aw88461_shutdown()` 原有 `if (amp->reset)` 分支不变。
- 有 reset 的板：脉冲顺序与延时值不变（`G10` 数值比对证明）。

### F3（Low，15917 / 0006）：volume control 修复缺 `Fixes:`

**原文摘录**：
> [Severity: Low] This looks like a bug fix for the AW88461 volume control and its
> shifted profile-offset attenuation. Should this include:
> `Fixes: e316e097ee60 ("ASoC: codecs: aw88461: add the Awinic AW88461 speaker amplifier driver")`

**判定：成立。**

**证据**：
- v2 `series/0006-ASoC-codecs-aw88461-give-the-volume-control-a-TLV.patch` 头部（1–25 行）只有
  `Signed-off-by:`，无 `Fixes:`；而同系列 0001/0002/0003/0004 均有 `Fixes:`（0001→`2f1e8c7f7cd3`，
  0002–0004→`e316e097ee60`），基线 `f8943fa8851c` commit message 逐字记录
  `2f1e8c7f7cd3 + e316e097ee60`（`BASELINE.tsv` 亦可核）。
- 0006 的正文自述修的是「untyped 0-1023 range named Playback Volume」与「attenuation 带 profile offset」
  的 ABI/行为缺陷——二者都来自原始驱动 `e316e097ee60`，属真实 bug fix，依上游惯例应带 Fixes。

**处置（v3 0006）**：提交信息在 `Signed-off-by` 前补
`Fixes: e316e097ee60 ("ASoC: codecs: aw88461: add the Awinic AW88461 speaker amplifier driver")`；
diff 字节未变。

### F4（Low，15916 / 0007）：`enum aw88461_delay_us` 按数值命名，不表用途；slack 是裸字面量

**原文摘录**：
> [Severity: Low] Does enum `aw88461_delay_us` actually name what these delays and
> timeouts are for? ... constants like `AW88461_1000_US` and `AW88461_100000_US` just
> restate the microsecond values. Because the names encode durations instead of roles,
> `AW88461_1000_US` and `AW88461_2000_US` are reused across unrelated steps (reset,
> post-PWDN settle, and both poll intervals), and the `usleep_range()` calls still keep
> raw + 200 and + 500 slack literals. Naming each constant after the hardware timing it
> represents (for example, `AW88461_MUTE_DELAY_US`, `AW88461_PLL_LOCK_TIMEOUT_US`,
> `AW88461_READY_TIMEOUT_US`, and `AW88461_POLL_INTERVAL_US`) would match the stated goal...

**判定：成立。**

**证据（v2 落地 `58c06e33428e`）**：
- 第 56–64 行 `enum aw88461_delay_us` 为 `AW88461_100_US/500/1000/2000/10000/20000/100000`，
  名称只有时长，无角色。
- 复用确有其事：`AW88461_1000_US` 同时用于 `apply_seq()` 软复位后（107 行）、`recover()` 复位脉宽（179 行）、
  `stop()` TXEN 关断后（231/235 附近）、`start()` AMPPD 后（282 行）、`probe()` 复位脉宽（623 行）；
  `AW88461_2000_US` 同时用于复位释放（181 行）、PWDN 后（259 行）与两处 poll 间隔（264、293 行）。
- 裸 slack 确实存在：`+ 200`（107、179、235、282、623 行等）、`+ 500`（181、231、293 行等）、
  `+ 10`（206 行 `aw88461_fade()`）。

**处置（v3 0007）**：
- 改 12 个按步骤/角色命名的枚举值：`AW88461_RESET_PULSE_DELAY_US`、`AW88461_RESET_SETTLE_DELAY_US`、
  `AW88461_SOFT_RESET_DELAY_US`、`AW88461_PWDN_DELAY_US`、`AW88461_AMPPD_DELAY_US`、
  `AW88461_TXEN_DELAY_US`、`AW88461_MUTE_DELAY_US`、`AW88461_FADE_IN_STEP_US`、
  `AW88461_FADE_OUT_STEP_US`、`AW88461_POLL_INTERVAL_US`、`AW88461_PLL_LOCK_TIMEOUT_US`、
  `AW88461_READY_TIMEOUT_US`。
- 4 个具名 slack：`AW88461_DELAY_SLACK_US`(200)、`AW88461_RESET_SETTLE_SLACK_US`(500)、
  `AW88461_MUTE_DELAY_SLACK_US`(500)、`AW88461_FADE_SLACK_US`(10)；所有 `usleep_range()` /
  `regmap_read_poll_timeout()` 调用改用具名常量，数值逐项不变（G10）。

---

## 3. v3 产物与验证读数

产物目录：`kernel/aw88461/audio/drafts/aw88461-v3-20261221/`
（`series/0000-cover-letter.patch` + 0001–0011，共 12 件；README/PLAN/SEND.conf/SEND.sh/BASELINE/SHA256SUMS）。
改动只落 `kernel/audio/{drafts,reports}`；`kernel/dts` 的 v2 0001 只读复制，未改。

| 门 | 实测读数（2026-12-21） |
|---|---|
| G1 `git am` | fresh detached worktree @ `f8943fa8851c` + `git am --keep-cr series/0001..0011`：**rc=0**，11 commit；`HEAD^{tree}=c217a5d46f063d81106bd85ec6400bc5276ee4a0` == v3 分支 HEAD tree |
| G2 checkpatch | `--strict --no-tree --ignore=UNKNOWN_COMMIT_ID`：**12/12 `0 errors, 0 warnings, 0 checks`**；裸跑 5 封各 1 条 `WARNING: Unknown commit id`（`2f1e8c7f7cd3`/`e316e097ee60` 不在本地浅代理树，预期）；负对照见 §4 |
| G3 W=1 编译 | arm64 `defconfig` + `SND_SOC_AW88461=m`；`make O=/tmp/aw88461-v3-build ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 sound/soc/codecs/aw88461.o`：**rc=0**，`CC [M] sound/soc/codecs/aw88461.o`，零 warning/error |
| G4 dt_binding_check | `DT_SCHEMA_FILES=Documentation/devicetree/bindings/sound/awinic,aw88395.yaml`：**rc=0** |
| G5 msg-style | `msg-style-check.py series/`：**12/12 GREEN** |
| G6 SoB | 12/12 每封 = 1 |
| G7 AI 披露 | 12/12 在首个 `---` 之下 |
| G8 ASCII | 12/12 零非 ASCII 字节 |
| G9 mailinfo | 12/12 取到 Author/Email/Subject/Date |
| G10 0007 数值 | v2/v3 展开元组逐调用点相同（12→10 个调用点仅因 probe/recover 共用 helper，probe 无 reset 不再睡） |
| 频率门 | 12-21 `--no-pace` BLOCKED（elden-dts 占 3 键）；12-22 `--no-pace` 9 键全 clear；最早 `2026-12-22T03:05:39Z` 后；`logs/rate-checks-20261221.txt` |

## 4. 负对照注解（证明读数不是假绿）

1. **checkpatch `--ignore=UNKNOWN_COMMIT_ID` 不掩盖真问题**：把 v3 0003 的 `+ if (!amp->reset)` 行尾加一个空格
   再跑同命令 → `ERROR: trailing whitespace`（`total: 1 errors, 0 warnings`）。
2. **F1/F2 的「修前/修后」静态对照**：v2 树 `58c06e33428e` 在 `aw88461_recover()` 有
   `if (!amp->reset) return`（grep 计数 1），probe 有两次无条件 `usleep_range`（620–625 行）；
   v3 树该早退只在 `aw88461_hw_reset()`（第 114 行）且位于延时之前，`recover()` 直接调 helper 后跑
   `apply_seq()`；probe 的 devm 动作已在 `if (amp->reset)` 内。
3. **F1 机制断言（未证实）**：不把「软复位清掉 sticky SYSST」当已验证；无 RSTN 板本机没有，
   本轮不碰设备 ⇒ 该点保持「**需上机/手册**」，v3 只保证不再跳过唯一的软件复位路径。
4. **频率门**：12-21 用 `--no-pace` 仍被 elden-dts 占的 3 键拦住（非空红）；
   12-22 用全量 rate 因真实 now 仍在 12-21 而报 `PACE-BLOCKED family:aw88461-followup`（与 v2 PLAN
   记录的预检坑一致，不是被拦）；发当日必须现跑。
5. **数值保持对照**：v2 与 v3 的 `usleep_range`/`regmap_read_poll_timeout` 展开元组逐项比对相同；
   差异只在 probe 无 reset 时少 2 个调用点。

## 5. 未做 / 残余风险

- **需上机**：无 RSTN 板的故障恢复行为、软复位 0x55aa 是否能清 SYSST sticky 故障位；本机板有 RSTN。
- 未跑有 reset 板的上机播放回归（v3 在该路径只做 helper 归并，延时值不变；v2 已有 12-12 上机读数）。
- 未发任何邮件、未改设备、未 commit/push 仓内文件；v3 的 `send-gate.sh check/request/approve/send`
  与频率台账 `--record` 均留待发当日（最早 2026-12-22T03:05Z 之后）。
- 0005（DVDD）仍无 `Fixes:`（sashiko 3 封未提；按本轮评审范围不动，cover 也只说 volume control patch 带 Fixes）。

## 6. 复现命令

```bash
# 取证
python3 kernel/upstream/scripts/mailctl.py search sashiko --field from --days 2
python3 kernel/upstream/scripts/mailctl.py show 15916   # 15917 / 15918 同
git -C kernel/cache/trees/active/aw88461-v3-20261221 show 58c06e33428e:sound/soc/codecs/aw88461.c | nl -ba | sed -n '168,189p;615,626p'

# G1/G2/G3/G4/G5
git worktree add --detach /tmp/aw88461-v3-amtest f8943fa8851c
cd /tmp/aw88461-v3-amtest && git am --keep-cr /home/xuqianhui/y700-elden/kernel/aw88461/audio/drafts/aw88461-v3-20261221/series/000[1-9]-*.patch /home/xuqianhui/y700-elden/kernel/aw88461/audio/drafts/aw88461-v3-20261221/series/001[01]-*.patch
perl kernel/cache/src/sound-for-7.5-f8943fa/scripts/checkpatch.pl --strict --no-tree --ignore=UNKNOWN_COMMIT_ID <abs-patch>
make O=/tmp/aw88461-v3-build ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- W=1 sound/soc/codecs/aw88461.o
PATH=$HOME/.local/bin:$PATH make O=/tmp/aw88461-v3-build ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- dt_binding_check DT_SCHEMA_FILES=Documentation/devicetree/bindings/sound/awinic,aw88395.yaml
python3 kernel/upstream/scripts/msg-style-check.py kernel/aw88461/audio/drafts/aw88461-v3-20261221/series/
python3 kernel/upstream/scripts/send/rate.py --check --no-pace --date 2026-12-22 --series aw88461-followup-v3-20261221 --to broonie@kernel.org --cc "..."
```

## 7. 指针

- v3 备料：`kernel/aw88461/audio/drafts/aw88461-v3-20261221/{README.md,PLAN.md,SEND.conf,SEND.sh,series/,logs/}`
- v2 实发原件：`kernel/aw88461/audio/drafts/aw88461-v2-20261220/`（未改）
- 上一轮取证报告：`kernel/audio/reports/aw88461-v2-review-verify-20261212.md`、
  `kernel/audio/reports/aw88461-followup-review-r72-20261210.md`（§「未核」软复位 sticky 断言）
