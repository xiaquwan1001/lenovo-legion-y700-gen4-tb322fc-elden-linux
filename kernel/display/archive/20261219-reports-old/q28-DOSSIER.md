# Q28 显示问题 — 单一事实源（SSOT 合订卷）

> 本文件是 **Q28 显示 bring-up 问题的唯一事实源（SSOT）**。散落的过程稿（`reports/q28-*-20261010.md`）
> 收敛于此；旧报告只作证据附件保留（见 `archive/20261219-reports-old/q28-INDEX.md`）。
> 定稿日期：2026-10-10。每条结论标证据来源（PITFALLS 条目 / 报告 § / 日志文件:行 / 寄存器值 / 源码行）。
> 本文档**不改设备、不改内核、不改任何已有 git 跟踪文件**，仅整理进度。

> ---
> ### ★ 当前口径（2026-10-12 深夜，**先读这段**；下列 §a–§q 均为历史卷，结论以本段与 `TASKS.md` §5 Q28 当前口径块为准）
> **Q28 未解，`boot_b` 仍 = `vk94`。** ① 坏发 **~50%、逐启动随机、按时间成簇（会话级），与镜像/构建身份无关**——§q「STORM 也是构建身份伪影」**已作废**（`PITFALLS #217/#223`）；3 位身份只是**降险偏置**（`#60` 5/7 坏 vs 3 位 1/23，Fisher p≈8e-4；残余坏发点估 4.3%、95% 上界 21.9%）。② **故障态不在 DSI 控制器内部**：判别量 = **DYN pclk 域闩住不释放**（`STATUS0=0x20003`、DSI 中断计数 0、PLL 是锁的），`sw_reset` 后仍在 ⇒ 指 dispcc/INTF 侧动态时钟请求；`-5` = `dsi_bonded_cmd_failed` **软件闩锁短路**（非硬件楔死）。③ **七臂 vk116–vk122（+vk123）全部否证**：面板级 reset、软件闩锁、DSI ctrl+PHY 复位、自定义 bonded 触发序列、使能期 dynamic force-on、上游 byte-clk 取整（`2028280686f4`）。④ **原厂 display 源码静态对照后主靶削弱**（唯一新差异 = 复位终态 `CLK_CTRL=0`，未实验）。⑤ **恢复只能整机复位**（运行期重绑 DSI host 会拆 DRM）。⑥ **运营兜底已上机**：坏发 75 s 自动正常重启（~50%→~75%），实验前须 `q28-watchdog off`。⑦ **上游回移候选 `vk124-merged` 冷起 3/3 L1FAIL**；验收口径已改为「取得 1 次 GOOD 冷起」。
> 过程稿：`archive/20261219-reports-old/q28-dsi-recover-20261012.md`、`archive/20261219-reports-old/q28-dispcc-static-20261012.md`、`archive/20261219-reports-old/q28-watchdog-20261012.md`、`archive/20261219-reports-old/q28-identity-retest-20261012.md`、`archive/20261219-reports-old/upstream-lane-merge-20261012.md`；下一步 `\.pi/plans/2026-10-12-下一步测试任务-Q28-Q24.md`。
>
> ### ★ 2026-10-22 追加（**机理改写，先读**）
> 活体坏发运行期取证（`§s`、`PITFALLS #366`）确认**两处代码级缺陷**使「一次坏发」升级为「此后每次重试必败」：
> ①`dsi_bonded_cmd_failed` **单向闩锁**（只有置位、零清零点；8 处提前 return；`post_disable` 跳过 `power_off/disable_irq` ⇒ `Unbalanced enable for IRQ`）；
> ②`msm_dsi_host_set_display_mode()` 无条件清 `link_configured` 且排在 `power_on` 之后 ⇒ 唤醒必 `-ESTALE`（实测 `power_on=1 link_configured=0`，三组 rate 全等）。
> 清闩锁后重试**首次到达硬件**：新签名 `stale link configuration`/`-116`；`STATUS0=0x175`（engine/MDP/DSI busy 自锁、`CTRL.ENABLE=0`）、
> `CLK_STATUS=0x23f`（**无 DYN 位、PLL 未失锁**）⇒ 「故障态不在控制器内」「DYN pclk 域闩住」两条旧口径**削弱/本发不成立**。
> 「恢复只能整机复位」**机理改写**为软件闩锁所致，硬件是否可救**尚未被测过**（下一轮三最小实验）。
>
> ### ★ 2026-10-13 追加（三条）
> 1. **T3 否证（寄存器级）**：`vk125-resetterm`（= vk117 恢复路径 + 复位终态对齐 `CLK_CTRL=0`）首发即坏发，但恢复路径 3 次全触发且终态**确实到达**（`Q28 resetterm: CTRL=0x0 CLK_CTRL=0x0 CLK_STATUS=0x1403`，DYN 位当场清），随后 `link_power_on` 让 `CLK_STATUS` 立刻回到 `0x1743`、重试逐字 `-110`（3 次序列相同）⇒ **请求源在 power-on 路径/外部（dispcc/INTF），不在复位终态平面**（`PITFALLS #230`、`archive/20261219-reports-old/q28-dsi-recover-20261012.md` §20）。**软件侧已无剩余靶点。**
> 2. **T2 同窗配对第 1 窗**（真实 POR，`#60` ↔ 3 位）：`#60` 1 坏 / 1 好（+1 未定）、3 位 2 好 ⇒ **窗内无可辨身份效应**；同窗 `#60` 07:10 坏 / 07:17 好（相隔 7 min）⇒ **成簇假设再获实证**，跨窗聚合不能当因果证据（`archive/20261219-reports-old/q28-identity-retest-20261012.md` §0.5）。3 位身份降级为**弱先验**，不再排期采样。
> 3. **坏发第三形态「仅背光 + 无 SSH」（hung 型）**：2026-10-13 07:21 `vk94` 第 5 发 = boot ACK 但 150 s 无 SSH、无 fastboot、仅背光，30 min 后仍不可达 ⇒ 判据只能是 `NOROUTE`，**不得**并入 NOCARD/STORM；且**设备侧看门狗（用户态脚本）救不了本形态** ⇒ 「~50%→~75%」只对 userspace 存活型坏发成立（`PITFALLS #231`）。

---

## a) 一句话现状

Q28 = 设备**冷起（display bring-up）间歇性无画面**，根因候选已定案在 **DSI 冷起首次 PLL/PHY 锁不稳**：
轻则在**首条 DCS 命令的命令 DMA 上 hang（STORM）**，重则 **DSI host probe 就没出 card0（NOCARD）**；
两条候选修法（`cmd_trigger` settle delay / 取整 byte-clk）都**未编、未上机、未判定**，冷 A/B 只跑了 **1 次且撞 NOCARD**。

> **🆕 2026-10-10 夜复核（§k，`PITFALLS #171`）**：上述「冷起 ~60%」口径被**收窄**。固定路径
> `Linux → reboot2 bootloader → fastboot boot` 连测 21 发：`out/boot-elden-vk64.img`（Oct-8 内核）**GOOD×7**，
> 而**所有新编镜像**（vk89/vk89-plain/vk64c/vk64c+旧ramdisk/`make clean` 全量）**NOCARD×14**。
> ⇒ 在当前设备状态，**Q28 与「内核二进制」绑定（同一二进制恒定复现）**，不是冷/暖、也不是 ~60% 随机。

---

## b) 已定案结论（6 条，逐条标证据）

**B1 — Q28 的真实变量是「冷/暖复位」，不是时间/温度。**
冷起基本失败（用户实机约 ~60%，"有时能进桌"）；暖起（`reboot→fastboot boot` / ABL 已初始化）基本成功。
> **⚠️ 收窄（2026-10-10 夜，§k / `PITFALLS #171`）**：固定路径下 Q28 与**内核二进制**绑定——
> 同一内核恒定复现（非掷骰子），换一个同源构建即可从 NOCARD 翻到 GOOD。故「冷/暖」至少不是当前判别变量；
> 本条的「~60%」是早期在 vk63 上跨复位类型混采的旧口径，观已不适用。
- 推翻 2026-10-09「强时间相关（下午好/夜里坏）」的初判（用户实机纠正）。
- 硬约束：**A/B 样本必须固定复位类型**；纯暖起循环（今天暖起 9/9 干净、`q28-ab-delay.sh` 8/8 GOOD）**不能**当"未复现"结论，只能说明暖路径本没撞上触发条件。要复现高坏发态须走**冷起（用户 POR 进 fastboot → `fastboot boot`，零写 boot_b）**。
- 证据：`PITFALLS.md #163`（"修正本条初稿方向写反"）；`archive/20261219-reports-old/q28-handoff-20261010.md` §0 口径纠正；`logs/q28-ab-20261010-130712.log`（暖起 A/B）。

**B2 — 根因 L1 = bonded 双 DSI「首条 DCS 命令（`ff 20`）」的命令 DMA 引擎 hang；L2 是 L1 的下游。**
坏发瞬间：面板首条 DCS `dcs data ff 20` 即超时，主/peer 报 `command DMA timeout status=0x2200200 master=-110 peer=-110`，
init 重试 3 次仍败（-110→-5），**4 ms 后**才出现 `dpu_encoder_phys_vid … ctl 1 reset failure -22` / frame done / vblank 风暴 → 自发重启。
- **完美共现 ⇒ L2（DPU CTL 卡死 -22）= L1 的下游后果，非独立 bug。根因 = L1。**
- hang 瞬间寄存器：`STATUS0=0x20003`（正常=0x0）、`TRIG_DMA=0x1` 自不清；CTL/CMD_DMA_CTRL/FIFO 好与坏相同。
- 同日志 15 boot 分段差分：GOOD 4 次（`commandDMA=0/initfail=0/ctlreset=0/framedone=0`）、BAD 11 次（全部先 cmd DMA timeout）。
- 面板 `csot,pp8807hb1-1`(=`novatek,nt36536`) `mode_flags = …VIDEO_BURST…DSC`（`drivers/gpu/drm/panel/panel-novatek-nt36536.c:530`），init 仍走 DCS；背光是 init 成功之后才开 → 以 dmesg `Failed to init panel` 为准，不能凭"有背光"判 init 成功。
- 证据：`PITFALLS.md #164`；`archive/20261219-reports-old/q28-two-layers-20261010.md`「★根因确认」段；`logs/q28-BAD-vk75dump-20261009-222932/q28-dumps.txt:1-2`（STATUS0/TRIG_DMA/INTR_CTRL 值）；同目录 `dmesg.txt:988-999`（timeout + `ff 20` -110→-5）；`logs/q28-BAD-live-20261009-221729/serial.log:269-272`。

**B3 — 冷起显示失效至少两种独立模式：NOCARD（无 card0）与 STORM（cmd-DMA 风暴）。**
- **NOCARD**：无 `/sys/class/drm/card0`；dmesg 早期 `DSI PLL(0) lock failed, status=0x00000000`（~0.86 s）+ `Failed to create device link … for …panel@0` → display-subsystem 组件没聚齐 → **根本没 card0**，管道没跑到 cmd-DMA 阶段，所以风暴签名=0（只数签名会误判 GOOD）。
- **STORM**：有 card0，但 cmd-DMA 超时/ctl reset/frame done/vblank 风暴（即 B2）。
- 两模式**同指一个根：冷起首次 DSI PLL/PHY 不能稳定锁定**；`cmd_trigger` 处的 delay 只盖 STORM 子窗口（远晚于 0.86 s 的 DSI host probe），**盖不住 NOCARD**。
- 证据：`PITFALLS.md #165`；`scripts/q28-devprobe.sh`（三态探针实现）；`logs/q28-forensics-20261010-125030/02-dmesg.txt:719`（`DSI PLL(0) lock failed …`）。

**B4 — 判据必须三态（NOCARD/STORM/GOOD），且须 SSH 读完整 dmesg + 查 card0。**
- 三态：无 `card0` ⇒ **NOCARD**；有 card0 但有风暴签名 ⇒ **STORM**；有 card0 + connector connected + 无风暴 ⇒ **GOOD**。
- 旧"只 grep `command DMA timeout`"的分类器**漏判** vblank/frame-done 风暴（`scripts/q28-verdict.sh` 已扩到 L1+L2 六类签名），更漏判 NOCARD。
- **不能靠串口 logger 判显示**：logger 重连会漏 0–20 s，正好盖住 NOCARD 的 0.86 s 现场。
- 证据：`scripts/q28-devprobe.sh`（三态）；`scripts/q28-verdict.sh`（六类签名，L1/L2 都数）；`PITFALLS.md #164`（方法论教训）/ `#165`（基建修正）。

**B5 — 候选修法：vk84-exp（`cmd_trigger` delay=1000 us）与 Method B（取整 byte-clk）。冷 A/B 仅 1 次，撞 NOCARD。**
- **vk84-exp**：`msm_dsi_host_bonded_cmd_trigger()` 写 `REG_DSI_TRIG_DMA` 前 `usleep_range(1000)`（`early_param dsi_cmd_delay_us`，默认 0=现状）。镜像 `out/boot-elden-vk84-q28delay-{base,exp}.img`，载荷逐字节同、唯一差 cmdline。补丁 `patches/q28-cmd-dma-delay.patch`。**只可能影响 STORM，不影响 NOCARD**。
- **Method B**：取整 byte-clk 使后续 `clk_set_rate` 成 CCF no-op、不再 retrigger PLL。草稿 `patches/q28-methodB-round-byteclk.patch` + `patches/q28-methodB-NOTES.md`；**落点须按上游校准到 generic `dsi_link_clk_set_rate_6g()`、对象 `msm_host->byte_clk`（不是 `_v2_9` 内 SM8750 分支、不是 `dsi_calc_clk_rate_6g`）**。**未编、未 apply、未上机**。
- 冷 A/B 记录：**T1 = vk84-exp(delay=1000) = NOCARD（n=1）**；**T2 = vk84-base 冷起（用户 POR→按键进 fastboot→`fastboot boot`，2026-10-10 18:04）= NOCARD（n=1，15 s 判读：无 card0、`DSI PLL(0) lock failed`×4、devlink fail×6、风暴签名 0）**。两臂冷 fastboot 上下文**同坏**，delay 无法区分（本就不治 NOCARD，符合预期）；「fastboot-boot 冷路径 ≟ 真 POR」仍未决（§f 未决 1），但 NOCARD 在该路径 2/2 重现 ⇒ **它可作三臂 A/B 的公共判据**（round 若连 NOCARD 都消 = 强信号）。证据 `logs/q28-coldAB-20261010/T2-base-180434/`。
- **Method B 已按上游真 diff 落地 = vk85-round**：真 diff 已从邮件列表取回（freedreno msg46766，`20260903-fix-eliza-dsi` change-id）；实现 = generic `dsi_link_clk_set_rate_6g()` 顶部对 `msm_host->byte_clk` `clk_round_rate` 回写 + `byte_intf` 由取整值派生（div-2 用运行时探测等价本树字段）；内核提交 `392b4897e`；树内旧草稿 `patches/q28-methodB-round-byteclk.patch`（落点错在 `_v2_9` 分支+PLL 对象）**作废**。
- 证据：`PITFALLS.md #164`（修复靶点）/ `#165`（T1 记录 + delay 盖不住 NOCARD）；`archive/20261219-reports-old/q28-upstream-diff-20261010.md` §4–5（Method B 正确落点）；`archive/20261219-reports-old/q28-orchestration-20261010.md` §3（vk84 单变量对）。

**B6 — 上游 `round byte clock after reparenting`（Dmitry）与本树机制吻合，但「逐字 cherry-pick 对本树无效」。**
- 上游正解 = commit `2028280686f4`（Dmitry Baryshkov，2026-09-03，`fix-eliza-dsi` 系列，**已进 mainline v7.3-rc4**）；经 qualcomm-linux **PR #1867** backport（merge `9511cf8cf5f2`，diff 与 lore 逐字一致）。机制：6G v2.9 主机在 reparent 到 PHY PLL 后取整 byte_clk，避免每次 transfer 重触 PLL。
- 因果链：Kavan `6cd33b6f4155`（reparent **前**取整 = 灌 19.2 MHz 废值破屏）→ Kozlowski `bc484ede914d` revert → Dmitry `2028280686f4` 正解。
- **对本树的裁决**：本树 = **前置 Kavan 的 7.2 基线**，三 commit 全 NOT-IN-TREE；`2028280686f4` 的"删除型 hunks"应用不上，且它修的是 Kavan 引入的 7.3-rc2 恒定回归（与复位类型无关），**不等于我们的冷起竞态**。"取整"对本树仍是合理**加固**（等价"加"部分、不含"删"部分），但**能否消 Q28 仍是经验问题**。
- 证据：`archive/20261219-reports-old/q28-upstream-diff-20261010.md` §1–4（一手原文 + 逐条对树核实）；`archive/20261219-reports-old/q28-upstream-research-20261010.md` §1.1（早期"机制完全吻合"判断，已被 upstream-diff 收窄，见 §"不一致"）。

---

## c) 证据索引（结论 → 具体来源）

| # | 证据 | 类型 | 精确来源 |
|---|------|------|----------|
| C1 | 冷/暖复位为真变量，非时间 | 定案条目 | `PITFALLS.md #163` |
| C2 | 暖起 A/B 8/8 GOOD（测错变量，不判别） | 日志 | `logs/q28-ab-20261010-130712.log`；`archive/20261219-reports-old/q28-orchestration-20261010.md` §4 表 |
| C3 | L1 命令 DMA timeout 寄存器值 | 寄存器 | `logs/q28-BAD-vk75dump-20261009-222932/q28-dumps.txt:1-2`（`STATUS0=0x20003`、`TRIG_DMA=0x1`、`INTR_CTRL=0x2200200`） |
| C4 | 首条 DCS `ff 20` 超时 -110→-5 | dmesg | 同目录 `dmesg.txt:988-999`；`logs/q28-BAD-live-20261009-221729/serial.log:269-272` |
| C5 | GOOD(4)/BAD(11) 差分、L2=L1 下游 | 日志差分 | `PITFALLS.md #164`；`archive/20261219-reports-old/q28-two-layers-20261010.md`「★根因确认」 |
| C6 | 面板 VIDEO_BURST+DSC，init 走 DCS | 源码 | `drivers/gpu/drm/panel/panel-novatek-nt36536.c:530`（见 two-layers §关键源码事实） |
| C7 | 显示时序（bonded/DSC/wide，bitclk 1064606 kHz） | dmesg | `logs/q28-BAD-vk75dump-20261009-222932/dmesg.txt:986`；`logs/q28-forensics-20261010-125030/02-dmesg.txt:987` |
| C8 | DSI byte-clk 实际达成 108.108 MHz | clk_summary | `logs/q28-forensics-20261010-125030/03-clk-dsi-mdss-raw.txt:43`（`108107958`）；`logs/q28-control-coldboot-181758/control.txt`（byte0/1=108107958） |
| C9 | "请求 133.076 MHz / 差 23%"（派生值，见 §g） | 推断 | `archive/20261219-reports-old/q28-orchestration-20261010.md` §2（133.076 = bitclk 1064606÷8 推得；clk_summary 只记达成 108.108） |
| C10 | NOCARD 现场：DSI PLL(0) lock failed（0.86 s） | dmesg | `logs/q28-forensics-20261010-125030/02-dmesg.txt:719`；三态判据 `scripts/q28-devprobe.sh` |
| C11 | 三态判据实现 | 脚本 | `scripts/q28-devprobe.sh`（NOCARD/STORM/GOOD/NOROUTE）；`scripts/q28-verdict.sh`（六类风暴签名） |
| C12 | 冷 A/B T1=exp=NOCARD（n=1） | 定案条目 | `PITFALLS.md #165`（冷 A/B trial 记录）；`archive/20261219-reports-old/q28-handoff-20261010.md` 顶部「冷 A/B 已开始」横幅 |
| C13 | vk84 单变量对（唯一差 cmdline delay） | 镜像+补丁 | `out/boot-elden-vk84-q28delay-{base,exp}.img`(+`.manifest`)；`patches/q28-cmd-dma-delay.patch` |
| C14 | Method B 草稿 + 复核（未编未上机） | 补丁 | `patches/q28-methodB-round-byteclk.patch`；`patches/q28-methodB-NOTES.md` |
| C15 | 上游正解 + PR #1867 + NOT-IN-TREE 裁决 | 一手对树 | `archive/20261219-reports-old/q28-upstream-diff-20261010.md` §1–3 |
| C16 | 死内核事故（vk81/82/83 无 QCOM 驱动）与守卫修复 | 定案条目 | `PITFALLS.md #162`；`scripts/build-kernel.sh`（编后符号守卫）、`scripts/apply-kernel-fragment.sh`（回钉/回滚） |

---

## d) 两种失效模式对比表

| 维度 | NOCARD（更早 / 更根本） | STORM（较晚 = B2 主证据） |
|---|---|---|
| card0 | **无**（`/sys/class/drm` 只有 `version`） | 有 |
| 首个现场时刻 | **~0.86 s**（DSI host probe） | ~9 s（modeset / init 首条 DCS） |
| 关键签名 | `DSI PLL(0) lock failed, status=0x00000000`；`Failed to create device link … panel@0` | `command DMA timeout status=0x2200200 master=-110 peer=-110`；`ff 20` 失败；`ctl 1 reset failure -22`；frame done/vblank 风暴 |
| 风暴签名计数 | **0**（管道没跑到 cmd-DMA） | >0 |
| GUI/桌面 | 无 | 无（背光可能亮、面板不刷） |
| 与 delay 的关系 | **盖不住**（probe 阶段，早于 cmd_trigger） | 可能盖（cmd_trigger settle delay 正作用于此窗口） |
| 共同根 | 冷起首次 **DSI PLL/PHY 未稳定锁定** | 冷起首次 **DSI PLL/PHY 未稳定锁定** |
| 判据 | `q28-devprobe.sh`：无 card0 ⇒ NOCARD | `q28-devprobe.sh`：有 card0 + 风暴 ⇒ STORM |
| 现场日志 | T1（`#165`/handoff 横幅记录；仓库内**未见独立 NOCARD 日志目录**，见 §g-3） | `logs/q28-BAD-vk75dump-20261009-222932/`、`logs/q28-BAD-live-20261009-221729/` |

---

## e) 候选修法与状态

| 修法 | 作用点 | 目标模式 | 状态 | 证据 |
|---|---|---|---|---|
| **vk84-exp**（`dsi_cmd_delay_us=1000`） | `msm_dsi_host_bonded_cmd_trigger()` 写 TRIG_DMA 前 `usleep_range` | **仅 STORM**（盖不住 NOCARD） | 镜像已出（base/exp 单变量对）；**冷 A/B 仅 T1=NOCARD(n=1)，暖 A/B 8/8 GOOD 不判别** | C12/C13；`#165` |
| **Method B（取整 byte-clk）** | generic `dsi_link_clk_set_rate_6g()`、对象 `msm_host->byte_clk`（**非** `_v2_9` 分支、**非** `dsi_calc_clk_rate_6g`） | 主要 STORM（降 re-lock churn 概率）；能否消 Q28 **未定** | 草稿 + 父代复核完成；**未编、未 apply、未上机**；需按上游校准落点后编 vk85 | C14/C15；upstream-diff §4–5 |
| Method A 变体（触发前轮询 `REG_DSI_CLK_STATUS` 等 DYN 位清零） | cmd_trigger 前 | STORM | **未实现**（比固定 delay 更贴上游语义，候选） | upstream-research §2.1 方案A |
| 上游 `2028280686f4` 逐字 cherry-pick | — | — | **裁决：对本树无效**（缺前置 Kavan，本树在 7.2 良好侧，删除型 hunks 用不上） | C15；upstream-diff §3 |

---

## f) 未决问题与下一步

**未决问题：**
**★ C 配对对照定案（2026-10-10 晚，台架有效性）：同内核 vk64 × 两条冷路径。**
- **C1 = vk64 真实 POR 盘启（断电→按电源正常开机，boot_b，完整 rootfs）= 失败（仅背光无输出，用户目测）**。
- **C2 = vk64 冷 fastboot 路径（断电→按键 fastboot→`fastboot boot out/boot-elden-vk64.img`，同内核）= STORM**（card0=1、DSI-1=connected、dpms=On、风暴 sig=16：`command DMA timeout status=0x2200200`+`bonded command DMA failed master=-110 peer=-110`+`panel init attempt1 -110 → attempt2 -5 → Failed to initialize panel -5`+`vblank wait timed out`×13），phosh=0。证据 `logs/q28-coldAB-20261010/C2-vk64-185754/`。
- ⇒ **未决 1 定案：fastboot-boot 冷路径≡真实 POR 冷起（两者都坏），台架有效，T1/T2/T3 NOCARD 样本有效**。
- ~~基线分层：vk64=STORM、vk84/vk85=NOCARD，差=诊断补丁推早~~ **【已被后续证伪】**：vk86 就建在干净 vk64 基线上，暖机 fastboot boot **仍 4/4 NOCARD**（modeset 从未到达）⇒ NOCARD 不是诊断补丁引入的，干净 vk64 自己也会 NOCARD。
- **新坑（本轮实测，影合射 vk74 旧记录）**：**连续 `reboot2 bootloader`→`fastboot boot`（reboot2=暖复位，不清 DSI PHY/PLL 态）会把状态粘死在 NOCARD**，与内核/补丁无关 ⇒ **暖机 A/B 不可判别**；只有 POR（完全断电）能清粘态。vk74「4/4 全坏、断电即恢复」= 同一现象。
- **round 补丁现状**：已出 vk86-base（干净 vk64）/ vk86-round / vk86-round2（round 改**无条件 `pr_info` 带 ideal/rounded/no-op**），内核提交 `71bc68462`，`git apply --check` 干净落 vk64，config=a383cdb9（与 vk84 对一致）、同完整 ramdisk（`build-initramfs.sh full BASE=boot-elden-vk61`，sha d6ad1321）。**但 NOCARD 粘态下 modeset 从不到达→round 分支从不执行→暖机测不到 round**；要测 round 只能 POR 隔离冷起且需能落到 STORM 模式（STORM 才进 modeset），而冷起落 NOCARD/STORM 本身随机 ⇒ **round 的干净 A/B = 概率采样，属应避免类**。

1. **fastboot-boot 冷路径是否真等价于用户物理 POR 冷起。**【已定案见上方 C 横幅：等价】 若 base 也 NOCARD 不重现，就得改用真 POR（用户断电）做 A/B。（`PITFALLS #163`、handoff 顶部横幅「下次先定」）
1.5. **（新）reboot2 暖复位粘 NOCARD 态的确切机理与清除方式。** 已实测连续暖复位粘 NOCARD（vk86 4/4）、断电可恢复（vk74）；但未定位“什么硬件态被粘住”。下次若要用 fastboot 台架做 A/B，**每臂之间必须 POR**，不能连续 reboot2。
2. **GOOD 启动的 `DSI_PLL_lockfail` / `device_link_fail` 基线。** `#165` 提出"待对实：这两行是 GOOD 也有的良性噪声、还是 NOCARD 独有因果"。现有 GOOD 样本已给出强提示（见 §g-2）：
   - `logs/q28-control-coldboot-181758/control.txt`：**一次 GOOD 冷起**（`card0-DSI-1 connected`、phosh=1）却 `pllfail=8`、`cmdadma=0`。
   - `logs/q28-forensics-20261010-125030/02-dmesg.txt`：有 card0 的 GOOD 现场里 `DSI PLL(0) lock failed`=**4**、`Failed to create device link`=**8**。
   - ⇒ 初步：**这两行在 GOOD 启动也出现（良性/会重试成功），card0 有无才是判据，不是这两行本身**。仍需一个受控 GOOD 冷/暖回读正式坐实。
3. **NOCARD 是否有对应上游修法。** 上游 `fix-eliza-dsi` 针对 cmd 侧取整，未见直接治"probe 期 PLL lock 不稳 → 无 card0"的上游补丁；SM8750+Linux 装机量近乎为零，公开社区无先例（upstream-research §3.2）。
4. **取整到底能不能消 Q28。** Kavan 回归是"恒定破屏、与复位类型无关"，Q28 强依赖冷/暖复位 → 未必同一根因（upstream-diff §4）。

**下一步（按 handoff/upstream-diff §5 优先级，冷起需用户配合断电）：**
1. 先定 fastboot-boot 冷路径是否等价真 POR；不等价则用真 POR 做 A/B。
2. ~~Method B 按上游"加"部分重出~~ ✅ 已做（真 diff msg46766 校准、generic 落点 + `byte_clk` 对象，内核提交 `392b4897e`，已编 vk85-round）。
3. 三臂冷起 A/B：base vs round vs（delay / CLK_STATUS 轮询），**用 `scripts/q28-devprobe.sh` 三态判 + SSH 读全 dmesg + 查 card0**，各 N 次物理冷起看坏发率。
4. 若取整冷启仍高坏发 ⇒ 转 CMD engine 编程序 / PHY `save/restore_pll_state` 冷-暖差异 / `dsi_cmd_link_clk_set_rate` 的 `-ESTALE` 路径；串口常驻 + pstore-catch 抓真实现场栈。
5. 采一个确认 GOOD 的冷/暖启动，正式回记 DSI_PLL/device-link 基线（回答未决 2）。

---

## g) 旧报告里发现、未被"已定案 6 条"覆盖的不一致（整理时发现，非新增结论）

1. **冷/暖方向在 `archive/20261219-reports-old/q28-orchestration-20261010.md` 正文里是反的。** 该文件 §0/§4 写"**暖复位基本失败、冷起基本成功**"，与权威 `PITFALLS #163`（"修正本条初稿方向写反"：**冷起基本失败、暖起基本成功**）**恰好相反**。handoff §"口径纠正"声称已纠正 orchestration §4/§5，但**磁盘上该文件正文仍是旧的反向表述**。本 DOSSIER 以 `#163`/B1 为准（冷失败、暖成功）。
2. **`DSI_PLL_lockfail`/`device_link_fail` 的因果定位存疑（良性噪声 vs NOCARD 独有）。** 有 card0 的 GOOD 现场（forensics、control-coldboot）同样出现这两行（见 §f-2），提示它们**不是 NOCARD 判据本身**。旧报告（#165/handoff）把 NOCARD 直接归因于这两行；card0 有无才是判据。列为未决 2，DOSSIER 不据此改根因。
3. **NOCARD（T1）无独立落盘日志目录。** 冷 A/B T1=NOCARD 的证据目前只在 `PITFALLS #165` 与 handoff 顶部横幅（文字转述），仓库 `logs/` 下 `grep VERDICT=NOCARD` 无命中。n=1 且无原始 dmesg 落盘，判定强度弱；正式 A/B 应每轮 `q28-devprobe.sh` 输出落盘。
4. **upstream-research 的"机制完全吻合 / 移植方向明确"已被 upstream-diff 收窄。** `q28-upstream-research` §1.1「置信度：高」「机制与 Q28 现象完全吻合」与其"方案 B：直接 cherry-pick fix-eliza-dsi"结论，被 `q28-upstream-diff` §3–4 推翻（逐字移植无效、且未必同一根因）。以 upstream-diff 为准。
5. **"133.076 MHz / 差 23%" 是派生值，非直接测得的坏-好差。** clk_summary 只记**达成** 108.108 MHz（C8）；133.076 = bitclk 1064606÷8（C7）推得（C9）。orchestration §2 称"取整缺口直接坐实根因"，但同时 good/bad clk_summary 完全一致（#164/两-layers 据此判"不是时钟树状态差异"）——两者需并列读：取整是合理加固假设，尚非坏-好实测差值。
6. **`archive/20261219-reports-old/q28-two-layers-20261010.md` 正文含已被自身顶部横幅推翻的初判。** 其"结论先行/建议下一步"段主张"L2 DPU CTL -22 是当前主因、byte-clk/delay 非优先级"，而顶部「★根因确认」段 + `#164` 已定为"L1 是根、L2 是下游"。读该文件须以顶部段为准。

---

## g) 上游核验（2026-10-10 research lane + 本树静态核，**含对一条热门假说的否定**）

来源：`archive/20261219-reports-old/q28-nocard-research-20261010.md`（8 次网络访问，一手 diff/commit 已取）。

**G1 — Q1：Dmitry byte-clk 取整修复的精确 ref（拿到，但对本树不适用）**
- 主线 `2028280686f4fa78e2f1f6dede4b6c1fd782b9e3`「drm/msm/dsi: round the byte clock rate after reparenting to the PHY PLL」，首个包含 tag **v7.3-rc4→v7.3**；stable 随 **6.18.54**（`78cb2ee9…`）。patchwork 750496 / lore `<20260903-fix-eliza-dsi-v1-1-…>`。
- **适用性判定：不可干净 apply** —— 该 commit 的 diff 是把 `clk_round_rate()` 从 `dsi_calc_clk_rate_6g()` 搬走，而**本树 `dsi_host.c` 全文无 `clk_round_rate`**（grep 命中 0），即本树 base 早于其 `Fixes: 6cd33b6f4155`。⇒ Method B 若做，是**按机制自己落**（把取整放 generic `dsi_link_clk_set_rate_6g`），不是 cherry-pick。

**G2 — Q2：上游「power up digital top before 7nm PLL」补丁：错误串逐字相同，但**已核实不是本树 NOCARD 根因****
- 补丁 Dmitry 2026-09-24（**未合入**，作者自陈会打挂 SM8350 HDMI 未接场景）。其报错 `DSI PLL(0) lock failed, status=0x00000000` 与我 NOCARD 日志**逐字相同**，一度高度可疑。
- **本树静态核验三条前提全不满足 ⇒ 否定**：① 本树**不含**触发 commit `acf7a91d0b0e`；② elden/sm8750 DT **无** dsi phy/pixel 的 `assigned-clock-parents`；③ 我 NOCARD dmesg（`logs/q28-T1-nocard-vk84exp-dmesg.txt`）**没有**该补丁失败签名要求的 `dsi0_phy_pll_out_dsiclk already disabled` + `clk_core_disable` WARNING + `of_clk_set_defaults` 栈。
- 反证闭环：这与既有记忆「`DSI PLL(0) lock failed` ×4 是好/坏启动**都有**的开机 probe 良性噪声」一致。**NOCARD 判据仍是 card0 缺失，与这几行无关。**

**G3 — NOCARD 真因**已收窄**（GOOD vs NOCARD 干净差分）**
- GOOD(vk75 基线, `logs/q28-BASELINE-good-vk75-dmesg.txt`)：8.70s `msm_dpu ae01000: bound ae94000.dsi / ae96000.dsi / af54000 / 3d00000.gpu` → 组件聚齐 → card0。
- NOCARD(vk84-exp)：**无任何 `bound ae94000.dsi`**、无 -517 defer、无 bind failed —— DPU master 组件聚合**从未完成**（静静没聚齐）。
- **下一步定根所需**（非本轮能定，需冷起）：同内核 GOOD-vs-BAD 冷起 dmesg 对（消 vk75/vk84 混淆）+ 坏发起 `drivers/gpu/drm` / component probe 动态调试或 `CMN_CTRL_0` 读值；先证「DSI host 自身 probe 是否失败」还是「master 聚合时序问题」。

## h) ★ 2026-10-10 深夜定案：真实日常失败 = STORM（覆盖本轮中途所有 NOCARD 慌乱）
- **C1real**（用户真实 POR → 正常开机 → 磁盘 vk64 日常）= **STORM**：card0=1、DSI-1=connected、dpms=On、`msm_dsi bonded command DMA failed master=-110 peer=0`+`command DMA timeout status=0x2200200`+`panel init attempt1 -110→attempt2 -5→Failed to initialize panel -5`+`vblank wait timed out`×12、phosh=0。证据 `logs/q28-coldAB-20261010/C1real-vk64-*`。
- 与 C2（POR→fastboot→fastboot boot vk64=STORM）**两条真实冷路径 2/2 STORM 一致** ⇒ **用户真实坏发就是 STORM（DOSSIER L1 cmd-DMA hang），A 的靶（delay/round 打 STORM）本就没打错**。
- **纠正本轮中途错误**：
  1. 中途「A 打错靶（修 STORM 但只产 NOCARD）」**作废**——那是我误用 `reboot2` 连续暖复位（粘态产 NOCARD）+ 用了带诊断的 vk84/vk85。
  2. 中途「干净 vk64 自己也会 NOCARD（vk86 暖机 4/4 NOCARD 推翻诊断补丁推早说）」**也作废**——那 4/4 是 `reboot2` 暖复位粘态，非 POR 冷起，样本无效。
  3. **有效对照仍在**：POR 冷 fastboot 路径 vk64=STORM（C2）vs vk84/vk85=NOCARD（T2/T3），差 = vk64→HEAD 的诊断 commit（`ca81318f2` 传播 power-up 失败 等）⇒ **那批诊断 commit 会把 STORM 变成 NOCARD，不能进 STORM 修法测试台**。
- **正确的 A 测试台**：`vk86-base`（干净 vk64，无诊断）做 STORM 对照；`vk86-round2`（+可观测 round，`pr_info` 无条件打 ideal/rounded/no-op）做实验。**每个样本之间必须真实 POR 断电**（reboot2 暖复位无效，会粘 NOCARD）。判据三态：vk86-base 冷起应稳定 STORM；vk86-round 若取整消 STORM→GOOD = 正解。round 补丁已验干净落 vk64、config=a383cdb9、同完整 ramdisk。

## i) 2026-10-10 深夜收尾（会话交接：资产/设备/分支/唯一下一步）
- **本轮净结论**：① 台架有效（fastboot 冷路径≡真 POR，C1real+C2 两条真实路径 2/2 STORM）；② **用户真实日常失败=STORM（L1 cmd-DMA hang），delay/round 靶没错**；③ NOCARD 全部是暖复位粘态（`#166`）或带 vk73-85 诊断链（`ca81318f2`）的伪影；④ **未定性敏感点**：内核+DTB 逐字节同、仅 `/init` 差 `payload-modules-load.sh`（挪时序），冷起一次 STORM(C2) 一次 NOCARD(A2)（`#168`）。
- **作废**：T1/T2/T3（带诊断链镜像+部分暖复位）、vk85 及其结论、本轮中途「A 打错靶/干净 vk64 也 NOCARD」两条推断、`patches/q28-methodB-round-byteclk.patch`（落点错）。
- **可复用资产**：分支 `q28/vk86`：`d02658e63`(vk86-base=vk64 内核)→`71bc68462`(+round)→`a8c09a723`(+无条件遥测)；镜像 `out/boot-elden-vk86-{base,round,round2}.img`（manifest 齐全，config a383cdb9=与 vk64/vk84 对逐字节同）；完整 ramdisk 重建命令 `scripts/build-initramfs.sh full out/boot-elden-vk61.img`（sha d6ad1321）；round 补丁 `patches/q28-round-vk86.patch`；遥测判读 `dmesg | grep "Q28 byte clk"`（`no-op=YES` ⇒ 取整在 SM8750 是空操作，直接放弃 round）。
- **设备态**：boot_b 全程未写（仍 vk64 日常）；会话结束时设备 RAM 里跑 vk86-base，**POR 一次即回日常**。
- **唯一下一步（先于任何修法）**：同一镜像 `vk86-round2` 冷起 **2** 次（每次间隔真实 POR，禁 `reboot2`）→ 模式不同 ⇒ 非确定性 ⇒ **停 Q28 转 Q24（FIX-2 臂现成：vk84-base/exp）**；模式相同 ⇒ `/init` 时序杠杆 ⇒ 静态调 `/init` 时序后再 A/B。若任一 round 样本到 STORM：读 `Q28 byte clk` 遥测判 no-op。
  ⚠️ **本节「唯一下一步」已被 §j / §k 覆盖**：§k（2026-10-10 夜）证明 Q28 与**内核二进制**绑定、同一二进制恒定复现，故「冷起 2 次看是否非确定」已不必做；新下一步见 §k。

## j) 2026-10-10 第二会话追加：真实 POR 确定性 + 复位深度阶（PITFALLS #170）
- **真实物理 POR（用户手动，vk64 日常 boot_b）2/2 = STORM**：run1 `storm_sig=267`（uptime 226s）、run2 `storm_sig=18`（uptime 22s）；两次均在 ~0.88s `DSI PLL(0) lock failed`×4、~9.07–9.14s `command DMA timeout status=0x2200200` + `bonded command DMA failed master=-110 peer=-110` + `Failed to initialize panel -5` + `ctl 1 reset failure -22` + `frame done timeout`。模式与签名时序一致。证据 `reports/trials/*-realpor-run{1,2}/`。
- ⇒ **real-POR 路径确定性复现 STORM**；§i 遗留的「同镜像冷起一次 STORM 一次 NOCARD」应归因于**复位类型混淆**（暖复位粘 NOCARD，`#166`），而非同路径二进制非确定性。**确定性门在 POR 路径上=通过（2/2 同模式）**。
- **复位深度 → 显示 阶（实测，n 小）**：物理 POR（最深）→ STORM；`fastboot reboot`→boot_b → STORM；`busybox poweroff -f`+VBUS 自开机（浅）→ GOOD；`reboot2` 暖复位→fastboot boot → NOCARD 粘态。⇒ 决定显示的不是「重启/断电」动作，而是该复位有没有清掉 DSI PLL/PHY 态。
- **坏发态软复位不可用**：严重 STORM（sig=267）下发 `busybox poweroff -f`，命令执行但**不生效**（uptime 连续、SSH 不断）＝内核关机路径被 DRM storm 卡死（`#150`）。已排除 SIGHUP。⇒ 坏发态只能物理强制断电。
- **对下一步的影响**：real-POR 可靠产坏发，但物理 POR 只能启动**固定的 boot_b**。要冷起一个实验镜像（如 vk86-round2），只有两条路：(a) 把镜像写进 boot_b 再 POR（写盘，需备份，且 slot 次数风险）；(b) 用户 POR **进 fastboot**（按键）后 `fastboot boot <实验镜像>` —— DOSSIER §h C2 已证 cold-fastboot→`fastboot boot` = STORM，且零写盘。**推荐 (b)** 作为 A/B 采样台，但需用户配合“POR 进 fastboot”这一动作。

### j-附) round 补丁静态审查（2026-10-10 第二会话；不碰设备）
- **落点/因果窗口：正确**。`q28-round-vk86.patch`（内核提交 `392b4897e`）改的是 generic `dsi_link_clk_set_rate_6g`；SM8750 经 `dsi_link_clk_set_rate_6g_v2_9`（`dsi_cfg.c:288`→`dsi_host.c:507`）到达它，且它在 `msm_dsi_host_power_on` 内**紧接 `link_clk_enable`（PLL 上锁点）之前**执行 ⇒ **在 PLL 上锁的因果窗口内**。方向上与上游 `2028280686f4`（reparent 后取整）一致。
- **★纠正一条先前错误结论（div2）**：`patches/q28-methodB-NOTES.md` 断言“SM8750 3nm PHY **不**置 `byte_intf_clk_div_2`”，并据此怀疑补丁的 `intf != byte → /2` 有 bug。实测代码链：SM8750 → `dsi_phy_3nm_8750_cfgs` → `msm_dsi_dphy_timing_calc_v4`（`dsi_phy_7nm.c:1018`）→ `dsi_phy.c:461` **置 `byte_intf_clk_div_2 = true`**。⇒ **SM8750 div2 = true**，补丁派生 `byte_intf = rounded/2` **对本板是对的**；NOTES 前提写反。附带：该写法在“no-div2 + 取整改速率”的板上会错误减半（通用脆弱，对本板无影响）。
- **台账状态：round = 未测（非被否证）**。vk87（round2 内核 + vk64 ramdisk）落 NOCARD，但 **不可归因**：既可能是 round 改变了 PLL 上锁，也可能是复位状态遗留（证据：vk64 与 vk86-base 内核字符串几乎一致却一个 STORM 一个 NOCARD，n=1）。⇒ **不归档、不排修法 A/B，挂起为“未测/阻塞于测试台”**。
- **测试台三条件（重启本线前必须满足）**：① 复位类型可证且固定（真 POR 判据：`boot_id` 变 + 设备真断电，不接受软关机/暖复位）；② 每臂 N≥3；③ 镜像过 `scripts/assert-kernel-sane.sh` 且 manifest 完整（`vk86-base.manifest ramdisk=(unknown)` 即不合格）**。

## k) 2026-10-10 夜复核：Q28 与「内核二进制」绑定，收窄「冷/暖」与「~60%」口径

> **⚠️ 本节已被溯源审计降级（2026-10-10，`archive/20261219-reports-old/q28-binary-determinism-provenance-20261010.md`、`PITFALLS #171`）。**
> ① 21 发台账**仅 7 发有原始日志**（GOOD×2=`logs/q28-path-iso-vk64-220502`；NOCARD×5=`logs/q28-vk89-loop-*`/`q28-vk89plain-*`），其余 14 发无证据、`.img` 已删。
> ② 「内核二进制差 5,040,884 B」**主要是假象**：35.2–41.1 MiB 段 94.72% 满足 `b[i]==a[i-4]`（`.rodata` 平移 4 字节），源头=`LOCALVERSION` `-vk64`→`-vk64c` 多 1 字符；`.text` 仅 26 个 word 不同、全为 ADD/LDR 地址立即数，**无指令语义改变**。
> ③ **反证**：同一 vk64.img 在冷 POR/冷 fastboot 路径 3/3=STORM（`trials/*-realpor-run{1,2}`、`*-coldfb-vk64`）⇒「不是冷/暖」不成立；固定路径 reboot2 正是 `#166` 的 NOCARD 粘态机制。
> ⇒ **现口径**：在 reboot2 暖路径上 vk64 亮、vk89/vk64c 不亮；真因未定（4B 布局 / 复位粘态 / vk89 config 差）。本节下表与结论仅作旧记录保留。

> 过程稿全文：`archive/20261219-reports-old/q28-binary-determinism-20261010.md`；经验条目：`PITFALLS #171`。
> 触发：用户指出「冷/暖无法定性，怀疑该说法本身可靠」。遂抛开标签，固定路径观察。

**方法**：固定 `Linux → /usr/local/sbin/reboot2 bootloader → fastboot boot <img>`；判据 = SSH 读
`card0`（`/sys/class/drm` 含 `card0`=GOOD；只有 `version`=NOCARD）。`fastboot boot` 确为 RAM 起
（cmdline token `elden_probe=FBK64` 实证，无 boot_b 回退）。

**台账（21 发）**：

| 镜像 | 内核 | 结果 |
|---|---|---|
| `out/boot-elden-vk64.img`（Oct-8 内核 `8efb2731`） | Oct-8 | **GOOD ×7** |
| `vk89`（clean/base 模块化，新编） | vk89 | NOCARD ×5 |
| `vk89-plain`（vk89 内核 + base ramdisk） | vk89 | NOCARD ×2 |
| `vk64c`（vk64 config 新编 + 当前 ramdisk） | vk64c | NOCARD ×2 |
| `vk64c-oldrd`（vk64c 内核 + **vk64 原 ramdisk**） | vk64c | NOCARD ×2 |
| `vk64c-clean`（`make clean` 全量重编） | vk64c | NOCARD ×3 |

**变量逐个钉死**：路径（token 证明 RAM 起）、ramdisk（vk64c-oldrd 用与 vk64 逐字节同的 ramdisk 仍 NOCARD）、
config（vk64 内核 `extract-ikconfig` 与 `a383cdb9` **0 差异**）、工具链（双方 gcc 15.2.0-16ubuntu1 / ld 2.46）、
源码提交（双方 `-g d02658e63`、无 `-dirty`）、陈旧对象（`make clean` 全量仍 NOCARD）——**全部排除**。

**唯一差异 = 内核二进制本体**：两 `Image` **同大小**（62,540,288 B）、payload sha `8efb2731` vs `ccc0a284`，
字节差 **5,040,884 B（~8%）且高度集中在 32–44 MiB 区**；该区字符串集合一致，差异字节多为相邻小偏移（±4/±16）
⇒ 形态像**数据/指针重定位（布局漂移）**，非大面积代码改写。

**修正后的定案**：
1. **Q28 在当前设备状态 = 「按内核二进制确定性」**：同一二进制该路径恒定复现（非掷骰子），
   换一个同源构建即可整体翻面。→ **冷/暖不是当前判别变量**；B1「~60%」为 vk63 时代跨复位混采旧口径，收窄。
2. Q28 = **对内存/时序极敏感的首发竞态**；内核镜像布局的微小漂移即足以把它推到 GOOD / NOCARD 一侧。
3. Oct-8 `vk64.img` 落在 GOOD 侧 → 保留作 **Q28 GOOD 参照**（新编镜像默认 NOCARD 侧）。

**下一步（二选一，待裁决）**：
- **A 定位机制**：分别 dump 两内核 `/proc/kallsyms`，找 32–44 MiB 区地址位移的函数/表，判定「纯布局」vs「真代码差」。
- **B 借 A/B 搜变量**：以「同源两构建一 GOOD 一 NOCARD」为现象，单因素改构建（`-j`、无害 config 项、
  `KBUILD_BUILD_TIMESTAMP`）看能否把新编推到 GOOD 侧。

**工具修复**：`scripts/assert-kernel-sane.sh` 第 4 项 mtime 陈旧检测对显式 `KERNEL_IMG=`（外部预编内核）误伤，
已改为仅对本树默认 `Image.gz` 生效（外部内核身份由 UTS 对齐保证）。

---

## l) 2026-10-10 夜②：逆转说法证伪 + GOOD→HANG 存活门（`PITFALLS #171/#172`）

> 过程稿全文：`archive/20261219-reports-old/q28-layout-ab-20261010.md`、`archive/20261219-reports-old/q28-binary-determinism-provenance-20261010.md`。

**1. 逆转说法（§k）已证伪**：
- **构建侧**：声称的「5,040,884 B(8%) 内核二进制差」= `UTS_VERSION`（版本串/构建号/时间戳）长度变化导致的
  **整段 `.rodata` 平移 4 字节**（区间 94.72% 满足 `b[i]==a[i-4]`）；`.text` 仅 26 个 word、全为
  ADD/LDR 地址立即数，**无指令语义改变**。控制对 `q28a` vs `q28aa`（仅标签差 1 字符）= 466 B、无平移。
- **设备侧**：同一 `boot-q28-oct8.img`（内核 `8efb2731`）同晚同路径 5 发 = **GOOD/STORM/STORM/GOOD/STORM** ⇒
  **同镜像同路径非确定**，「同一二进制恒定复现」不成立。

**2. 新增判据：存活门（取代 `card0` 二元判据）**：
- `storm=0` 的干净 GOOD → **3/3 数秒内整机冻死**（disk-root ×2 + **RAM-only 无桌面 ×1**）；
  `storm>0` 的 STORM → **4/4 存活**；NOCARD → 存活。
- ⇒ **GOOD 必须 = 有 `card0` + 无风暴 + 存活 ≥60 s 且可交互**。
- hang 与「桌面」无关（RAM-only 亦死）⇒ 与 `#106` 同签名，但触发面更宽（任何成功 modeset 后）。

**3. 台架限制**：`reboot2` 暖复位在 STORM 态下无效（无 fastboot），只能物理断电；
每发 `storm=0` 的 GOOD 之后都要用户物理恢复 ⇒ 设备采样很贵。

**4. 现行口径（覆盖 §k）**：Q28 在本机当前状态下**非确定**，且「判 GOOD」必须先过 survives-gate；
`out/boot-elden-vk64.img` 不再能当「GOOD 参照」（它当发可能 STORM 也可能 GOOD→HANG）。

---

## m) 2026-10-11：NOCARD 与**构建版本串**强相关（`PITFALLS #175`，n 小待复核）

**背景**：做 Q24 三臂 A/B 时，所有「新编镜像」都落 NOCARD，怀疑台架不干净，于是做了一组**同源同 config、只改版本串**的对照。

| 镜像 | 源码 | `LOCALVERSION` | 结果 |
|---|---|---|---|
| `vk93-cleanctl` | clean/base (`d02658e63`) | `-vk93-cleanctl` | **NOCARD 3/3** |
| `vk93-nocam` | 同上 | `-vk93-cleanctl` | NOCARD 1/1 |
| `vk90-e4amxc` | E4a（DT-only） | `-vk90-e4amxc` | NOCARD 4/4 |
| `vk92-fix2mx` | FIX-2（driver-only） | `-vk92-fix2mx` | NOCARD 3/3 |
| **`vk93-lv64`** | **同上 clean/base** | **`-vk64`** | **GOOD 1/1**（UTS 与旧 `boot-elden-vk64.img` 逐字相同） |

**路径与基座完全相同**：都是 `reboot2 bootloader` → `fastboot boot <img>`（同一暖路径）；ramdisk 基座同为 vk89 的 `rootfs-base-golden.cpio.gz`。**唯一变量 = `LOCALVERSION`（及其导致的版本串长度/`.rodata` 平移）**。

**判据**：SSH 读 `/sys/class/drm/` 是否含 `card0`（只有 `version` = NOCARD）。

**与既往口径的关系**：
- 与 `#171/#172`（§k/§l）「差异主因是 `UTS_VERSION` 长度 → 整段 `.rodata` 平移 4 字节」**一致**；本组把「触发点」进一步收紧到**变量本身只是版本串**。
- 与 `#166`（暖复位粘 NOCARD）**不冲突**：本对照两侧同为暖路径，一侧 GOOD 一侧 NOCARD。
- 与 §l「同镜像同路径非确定」（5 发 GOOD/STORM/STORM/GOOD/STORM）**并列**：**同镜像可能非确定，但不同构建的"GOOD 倾向"明显不同** ⇒ 需要的是「多构建 × 多发」的矩阵，不是单发定论。

**⚠️ 局限**：GOOD 侧 **n=1**；只做了一个对照点（clean/base 两个版本串）。**不能据此宣布「改版本串即可修 Q28」**，但足以支撑两件实用结论：

1. **做臂测试的干净台架 = `LOCALVERSION=-vk64` 构建**（本轮已用其完成 Q24 最小对 bisect）；
2. **上轮 `vk90/vk92` 的 NOCARD 判定作废**——那是构建伪影，不是臂的缺陷。

**下一步（若要推进 Q28 本身）**：固定一个源码提交，扫 `LOCALVERSION` 串长（多个等长/不同长标签）看 GOOD 率是否随串长/`.rodata` 对齐跳变；或按 §l 的「多构建 × 多发」矩阵做统计（贵，需用户配合 POR）。

---

## n) 2026-10-11：Q24 ↔ Q28 关联性裁决（回答"两者多大程度关联"）

**结论：根因上基本独立（共享成分估 ~10–20%），但在「可测性 / 工具链」上强耦合（≈100%）。无证据支持同根因。**

### n-1 三条交叉证据（支持"独立"）

| 判据 | Q28 | Q24 |
|---|---|---|
| 触发 | **冷起**（无需相机模块、无需熄屏） | **`{camcc-sm8750, cambistmclkcc-sm8750}` 配对 + 真实熄屏**（无需冷起） |
| 交叉控制 | **零相机模块照样坏**（本轮所有 Q28-bad boot 都是 `cam=0`） | **零相机永不坏**（零相机熄屏多次存活） |
| 失效签名 | 只有背光/无 card0/vblank 风暴；**软件可观测**（dmesg 明确） | **无痕硬复位**（pstore/kmsg 全空、PS_HOLD 掉） |
| 敏感变量 | 构建版本串（`LOCALVERSION`）翻转 GOOD/NOCARD（§m） | 版本串**未显示**有影响（`-vk64` GOOD 台上照死不误） |

同一台 `-vk64` GOOD 台架：零相机熄屏随便做（存活），装上配对后**第一次熄屏就死** ⇒ 两者必要条件无交集。

### n-2 三处真实耦合（"关联"的实际来源）

1. **Q28-bad ⇒ Q24 无法测**（最强）：坏发时面板从未 enabled，熄屏只打 `Skipping disable of already disabled panel` ⇒ **无真实显示电源转换**，Q24 触发条件不存在。这正是"cambist + 熄屏 9/9 存活"的真因——**不是没毛病，是仪表坏了**。⇒ **Q24 的每次有效测试都以 Q28 给出 GOOD boot 为前置。**
2. **Q24 死亡 ⇒ 设备落回 Q28-bad**：硬复位后多次落在 vblank 风暴态（`reboot2` 失效、SSH 饿死）⇒ 每次 Q24 死亡都要物理 POR，POR 后 GOOD/NOCARD 又抽签。
3. **共用台架敏感度**：Q24 的可测性**继承** Q28 的构建版本串敏感性 —— **Q28 的构建伪影会伪装成 Q24 的结论**（上轮 vk90/vk92 的 NOCARD 即此）。

### n-3 可能的"共同上游"？——目前不成立

唯一像共同上游的猜想是 **MMCX/MXC 电源域 × 显示链路**（Q24 死前确有 `mxc.lvl→0`、`mmcx→6` 的票变化；Q28 的 NOCARD 是 DSI PLL 未锁）。但 **Q28 在零相机、且 genpd 轨态完全不动的 boot 上同样发生**（实测：零相机熄屏前后 `mx/mmcx/mxc` 一字不变）⇒ **没有证据**把两者接到同一条电源链上。

### n-4 一句话（供引用）

> **Q24 与 Q28 是两条独立根因**：Q28 = 冷起 DSI PLL/PHY/命令 DMA 的 bring-up 竞态；Q24 = 相机双时钟控制器扰动 RPMh 电源域后、真实熄屏触发的硬复位。**关联只体现在"Q28 决定 Q24 能否被测"这一层**。

## o) ★2026-10-11 深夜定案：冷起 GOOD/NOCARD = 内核构建身份（UTS 版本串）法则；冷起 A/B 测补丁作废

**方法**：全部**物理 POR → Vol-+电源 进 fastboot → `fastboot boot`**（零写盘，`boot_b` 全程未动）；判定=`scripts/q28-devprobe.sh` 三态 + `card0` 硬门 + **65 s 存活门**；一键取样脚本 `scripts/q28-cold-run.sh`；臂构建脚本 `scripts/q28-build-arm-lv64.sh`；原始证据 `logs/q28-cold-*`、`reports/trials/index.tsv`（`*q28cold*`）。

**十二发冷起结果**（同提交 `d02658e63`、同 config `a383cdb9`、同 DTB、同 `LOCALVERSION=-vk64`）：

| 臂(vk) | 相对 base 的改动 | UTS | 冷起 |
|---|---|---|---|
| base `vk97` | —（未改源码） | `7.2.0-debug-vk64-gd02658e63cf6` | **GOOD 3/3** |
| base2 `vk100` | 同源码重编（仅 build counter） | 同上 | **GOOD 2/2** |
| empty `vk101` | **空提交（零代码）** | `…-vk64-g8d5bdc16705f` | NOCARD 1/1 |
| sham2 `vk99` | **+一行常量 `pr_info`** | `…-vk64-g94e9232e1eb4` | NOCARD 2/2 |
| sham1 `vk98` | +`clk_round_rate` 查询（不赋值） | `…-vk64-g31e652c57d2d` | NOCARD 1/1 |
| round `vk96` | +round(byte-clk 取整) 补丁 | `…-vk64-g66b5604d1898` | NOCARD 3/3 |

**结论**：
1. **UTS 逐字=`…-vk64-gd02658e63cf6` ⇒ GOOD（5/5）；其它任何构建身份 ⇒ NOCARD（7/7）。**
2. base 与 base2 版本串逐字相同、二进制不同（build counter/时间戳）却都 GOOD ⇒ 决定因素是**版本串内容**，非「重编随机性」；**空提交（零代码）也翻** ⇒ **非补丁逻辑**。机理猜测=版本串内容→`Image.gz` 压缩尺寸/启动镜像布局微异→落在 DSI probe 竞态刀刃两侧（延续 §k/§m、`PITFALLS #171/#172/#175`；本轮把「长度」升级为「内容」）。
3. **方法学后果**：**冷起 A/B 无法评估 Q28 补丁**（改代码即改变被观测对象）。`round`/Method-B 的 NOCARD **不构成「修复无效」证据**；`vk90/vk92` 的 NOCARD 判定同样作废。
4. **可复用台架** = `d02658e63`+`-vk64`（`out/boot-elden-vk97-base-lv64.img` / `vk100-base2-lv64.img`），冷起 GOOD 5/5。**设备日常 boot_b 即该身份**，本次「纯净冷起（不 fastboot 任何镜像）」实测 GOOD（`card0`+`DSI-1 connected`+`phoc/phosh=1`+`storm=0`）。
5. **Q28 不构成日常 / Waydroid(G2) 的现实阻塞**；此前「Q28 挡 Waydroid」实为在 RAM 起实验内核（NOCARD 倾向）上验证所致。

**未决 / 若要真正修 Q28**：需要一个「改代码但不改构建身份」的对照手段（当前无），或改为**失败触发的鲁棒恢复**（如 d02658e63 的 `nt36536` 重试已使该身份冷起 GOOD）而非时序微调；或走 §"解耦"路线（如 `vkms` 虚拟显示让上层不依赖面板）。详见 `PITFALLS #192`。

### o-附) 2026-10-11：法则可控性验证（vk102-c1pin）——冷起 A/B 恢复可用

把版本串**钉死**回 `7.2.0-debug-vk64-gd02658e63cf6`（`.config` 里 `CONFIG_LOCALVERSION_AUTO=n`，构建时 `LOCALVERSION=-vk64-gd02658e63cf6`）后：**改内核源码（`5d01d3324`）+ 改 `.config`（`IP_ADVANCED_ROUTER/IP_MULTIPLE_TABLES`…）仍冷起 GOOD 1/1**（`ip rule` 生效）。⇒ §o 第 3 条的「冷起 A/B 作废」**只对『版本串随源码/git sha 漂移』的默认构建成立**；**钉死后冷起 A/B 恢复可用**。镜像 `out/boot-elden-vk102-c1pin.img`；构建法见 `scripts/q28-build-arm-lv64.sh`（`PINUTS=` 支持）。详见 `PITFALLS #192`。

### o-附2) 旧报告追溯审计（2026-10-11，`archive/20261219-reports-old/q28-retro-audit-20261011.md`）

以本卷 §o/§o-附 为基准重审旧现象报告：`§k「按内核二进制确定性」`**作废**；`§l「同镜像非确定」`**事实成立但须标注"暖路径/旧镜像"**；`§m`**方向正确但收窄**（内容也足够，非仅长度）；`~60% 冷起坏发率`**被构建身份混淆（NOCARD/STORM 未分）**；`vk90/vk92 NOCARD`、`round/Method-B NOCARD=修复无效`、`T1/T2/T3 冷 A/B` 均**作废**（PINUTS 后需重建重测）；`§h STORM 靶`、`§B4 三态判据`、上游 `2028280686f4` 裁决、`§n Q24 耦合`**仍有效**。`§B3 NOCARD 因果（DSI PLL lock failed→无 card0）`**待重测**（其样本全在非基准 UTS 上）。

## p) 2026-10-11 收尾口径（Q28）

> ⚠️ **第 3 条已被 §q（2026-10-12）更正**：STORM 并非「独立随机」，而是与 NOCARD 同类的**内核构建身份伪影**（`#60` 2 位构建号 67% 坏发 vs 3 位 0%）。

**现状（SSOT，覆盖前文不一致处）**：

1. **NOCARD 分支已闭环 = 构建身份伪影**。依据 `PITFALLS #192`（法则） + `§o-附`（PINUTS 解锁） + `archive/20261219-reports-old/q28-retro-audit-20261011.md`（旧结论重判）。决定性证据：**同一个 round 补丁**，`vk96-round-lv64`（未钉 UTS `…-g66b5604d1898`）冷起 **NOCARD 3/3**，而 `vk105-round-pin`（钉死 UTS `…-vk64-gd02658e63cf6`）冷起 **GOOD**；对照 `vk104-base-pin`（无改+钉死）**GOOD**。
2. **冷起 A/B 的方法前提 = PINUTS**：`CONFIG_LOCALVERSION_AUTO=n` + `LOCALVERSION=-vk64-gd02658e63cf6`（`scripts/q28-build-arm-lv64.sh` 的 `PINUTS=`）。默认构建改代码即改 UTS ⇒ observer effect，单样本 A/B 无效。
3. **剩余唯一未解 = STORM（独立随机）**：日常 boot_b 纯净冷起实测 STORM（`card0` 在、`storm>0`、无桌面），与构建身份无关。**round / Method-B 对 STORM 是否有效=未测**（需系列冷起比较 STORM 率，成本=多次 POR）。
4. **可复用台架**：`vk97-base-lv64` / `vk100-base2-lv64`（GOOD 5/5）、`vk104-base-pin` / `vk105-round-pin`（PINUTS 臂，GOOD）；判据=三态探针 + 65 s 存活门。
5. **不再作为证据**：§k「按内核二进制确定性」、`vk90/vk92` 的 NOCARD、round 的 NOCARD=「修复无效」、T1/T2/T3 冷 A/B 样本（见 audit 报告）。

## q) ★2026-10-12 定案：STORM 也是构建身份伪影（更正 §p 第 3 条）

**§p 第 3 条「剩余唯一未解 = STORM（独立随机）」被本轮取证更正**：STORM 是真实的首条 DCS 命令-DMA 冷起竞态，**但坏发率由内核构建身份决定** —— 与 §o 的 NOCARD 法则（`#192`）同一机理。

**决定实验（全部物理 POR 冷起，`q28-devprobe2.sh` L1/L2 判据，`q28-cold-run.sh`）**：

| 实验 | 臂 | 结果 |
|---|---|---|
| 2×2 内核构建×ramdisk | A vk104(新K,新R) / B vk106(新K,旧R) | GOOD / GOOD |
| 同上 | C vk94(旧K,旧R) / D vk107(旧K,新R) | L1FAIL+GOOD / L1FAIL+GOOD |
| E2 DTB 交叉 | vk109(新K,旧DTB) / vk110(旧K,新DTB) | **GOOD / L1FAIL** |
| E1' 复刻身份 | vk111(`d02658e63`+PINUTS+强制`#60`+同日期) | **L1FAIL** |

**计数**：`#60`（2 位构建号）臂 4 坏 / 2 好（~67%）；3 位构建号（`#111`–`#120`）**0 坏 / 12+ 发**；Fisher p≈0.005。

**排除**：源码（全为 `d02658e63`）、DTB（E2）、ramdisk（B/D）、具体二进制（E1' 重编复现）。
**唯一变量**：`UTS_VERSION` 的 `#N`/日期长度 → `.rodata` 布局（`#60` 2 位 vs 3 位）。
~~**治法**：日常镜像用 3 位 `#N` 的新构建身份重编（同源码 + ADSP DTB）。~~ **← 已执行（`vk113-dailyid`）并于同日实测作废（`PITFALLS #217/#223`、`archive/20261219-reports-old/q28-identity-retest-20261012.md`）：3 位身份是偏置不是解。本卷 §q 的结论以文首「当前口径」为准。**
**证据**：`archive/20261219-reports-old/q28-storm-bias-audit-20261011.md`、`PITFALLS #195`、`reports/trials/index.tsv`（`*q28storm*`）。

---

## r) 2026-10-15 活体坏发：M1-7.3 上游化基线（E1b 已在树内）依然坏

> 口径不变：**未解**，恢复仍只能整机复位。**T6 归档补充（2026-10-17）**：把 M1-7.3 首个坏发现场并入本卷，原始证据见 `archive/20261219-reports-old/q28-badboot-m1-baseline-20261015.md`。

| 项 | 值 |
|---|---|
| 镜像 | `boot_b` = `m1-baseline-f3`（sha `40e13f8ad43b…`；内核载荷 `32e93db7a0c2…`） |
| UTS | `7.3.0-rc7-debug-ged6f232d10e3`（源码 `m1-73/baseline` tip `ad5f03c43c` = 7.3-rc7 + DSI 1 行 E1b + ath12k F3） |
| 驻留 | **坏发态驻留 1 h 58 min**（uptime 7103 s，刷机后从未复位） |
| 签名 | 逐字同型：`status=0x2200200`、`bonded command DMA failed: master=-110 peer=-110` |
| 反例 | `dsi_isr=0`，DPU `core_irq` 3 s 内冻结在 10（显示流水线未扫描），L2 834+1202 |
| 假 GOOD | `card0-DSI-1=connected`、phoc/phosh/wayland 在、背光 160 **全部照常** |

**三条结论**（与本卷既有口径的关系）：

1. **与镜像/身份/血统无关**：这一发跑在**全新上游化树**（7.3-rc7 + 16 文件 payload）上，血缘与 `vk94`/`vk113`（7.2 血统）完全不同，签名逐字相同 ⇒ 支持「坏发 ~50%、按时间成簇、与镜像无关」（`PITFALLS #217/#223`）。
2. **E1b 修的是另一层**：E1b = **确定性**上游缺口（bonded `PLL_SYSTEM_MUXES=0xc0` 永不写入），Q28 = **概率性**首条 DCS `ff 20` 命令 DMA 超时（故障态在 DSI 控制器之外）。本发即「E1b 在树内仍坏」的实证 ⇒ 10-13/14 那批「上游 DSI 点不亮」的结论确被显示回归污染，不能在 E1b 后继续引用。
3. **判据纪律**：坏发上 connector/session/背光/grim 全部正常 ⇒ 唯一可信判据 = **用户目视**；客观替代 = `l1==0` + `dsi_isr` + `core_irq` 递增（`PITFALLS #251/#255`）。`scripts/q28-devprobe2.sh` 本会话两次把黑屏误报 `VERDICT=GOOD`，规则已被证伪。

**产物**：`reports/trials/20261015T083353Z-m1-baseline-f3-badboot-20261015.json`、`logs/q28-badboot-20261015/`（dmesg 4643 行、core-irq-freeze、devprobe2、state、bootlog）、采样协议 `.pi/plans/2026-10-15-armA-采样协议.md`。

**交接**：重放后的同源镜像 = `out/boot-elden-vk127.img`（见 `archive/20261219-reports-old/replay-2026-10-17-m1-73-vk127.md`），可作为本节的**可重建台架**；上机 3 发采样仍未做。

---

## s) ★2026-10-22 活体坏发运行期取证：软件闩锁 + `link_configured` 误清（**机理改写**）

> 本轮在**同一发坏发**（`vk127`、`uptime` 8 min、`bonded command DMA failed -110/-110`、`dsi_isr=0`）上做
> **零重启运行期探测**（探针内核模块 + `/dev/mem` 寄存器直读），**首次让重试真正到达硬件**。
> 会话全文：`TASKS/sessions/2026-10-22-Q28软件闩锁与link_configured误清.md`；产物 `probes/q28{latch,peek}/`、`logs/q28-latch-20261022/`。

### s-1 两处**代码级**缺陷（下游 payload 自带，7.2 / 7.3 两血统都在）

**A. `dsi_bonded_cmd_failed` 是单向闩锁（零清零点）**

`dsi_manager.c:41` 定义；**只有** `:377`（`panel is not prepared`）与 `:649`（bonded xfer 失败）两处 `WRITE_ONCE(…, true)`；
`build/base-7.2`、`geekidos-linux`、`build/m1-73` **三个血统 grep 结果一致：无任何清零**。
置位后 `msm_dsi_manager_cmd_failed()` 在 8 处无条件短路（`dsi_manager.c:292/314/367/396/429/615/681`、`dsi_host.c:1699`）：
`bridge_pre_enable/enable/post_disable/disable` 直接 `return`（**不 power_off、不 disable_irq**），
`cmd_xfer` 对任何写命令返回 `-EIO`。⇒ 坏发后**每次**面板重 init 都在第一条 DCS `ff 20` 报 `-5`，**从不触碰硬件**。
**连带**：唤醒时 `dsi_mgr_bridge_power_on()` 无条件 `enable_irq`，而下一次 `post_disable` 被闩锁跳过 ⇒ 实测
`Unbalanced enable for IRQ 188/189`（`__enable_irq` WARNING，栈经 `msm_dsi_host_enable_irq ← dsi_mgr_bridge_pre_enable`）。

**B. `link_configured` 被 `set_display_mode()` 误清（atomic 顺序缺陷）**

`dsi_host.c:2377 dsi_cmd_link_clk_set_rate()` 的 SM8750 分支要求 `power_on && link_configured && 三组 rate 相等 && 两个 parent 匹配`，
否则 `-ESTALE`。而 `link_configured` 写入点 = `power_on()` 末尾置 true（`:3069`）、`power_off()`（`:3092`）/
`set_display_mode()`（`:3129`）/`runtime_suspend()`（`:383`）置 false。
`dsi_manager.c:494 dsi_mgr_bridge_mode_set()` 调它，而 DRM atomic 流程里 `mode_set` **排在 `pre_enable`（含 power_on）之后**
⇒ 唤醒链路必然得到 `power_on=1, link_configured=0`。

### s-2 运行时实测（`q28peek.ko`，清闩锁后唤醒一次）

```
dsi[0] power_on=1 link_configured=0        ← 唯一不满足项（-ESTALE 来源）
       byte 108107959/108107959 OK ; pixel 172972735/172972735 OK ; intf 108107959/108107959 OK
dsi[1] 同型
```

⇒ 三个 rate 全等、parent 匹配 ⇒ `-ESTALE` 只可能来自 `link_configured=0`。清闩锁后唤醒**首次**报出新签名
`msm_dsi ae94000.dsi: stale link configuration` ×3 + `sending dcs data ff 20 failed: -116`（ETIMEDOUT）。

### s-3 硬件侧首次实测：`STATUS0` 引擎忙位自锁，但时钟域无异常

`/dev/mem` 直读（基址来自 `/proc/device-tree/.../dsi@ae94000/reg`）：

| 寄存器 | 值 | 解读 |
|---|---|---|
| `STATUS0 (0x04)` | `0x175` | `CMD_MODE_ENGINE_BUSY|CMD_MODE_MDP_BUSY|DSI_BUSY` 全 1；`CMD_MODE_DMA_BUSY=0` |
| `CTRL (0x00)` | `0x20090000` | bit0 `ENABLE=0` ⇒ 控制器已关 |
| `TRIG_DMA (0x8c)` | `0` | 已清 |
| `TIMEOUT_STATUS (0xbc)` | `0xffff` | 粘滞全置 |
| `CLK_STATUS (0x11c)` | `0x23f` | **无 `PLL_UNLOCKED(0x10000)`、无 `DYN_*` 位** |

两侧控制器逐位相同；`dsi_isr` 全程 1769 s 恒为 0。

**⇒ 修正既有口径**：①「故障态不在 DSI 控制器内部」**削弱** —— busy 位就在控制器内且自锁；
②「判别量 = DYN pclk 域闩住不释放」**在本发不成立**（`CLK_STATUS` 无 DYN 位、PLL 未失锁）；
③「恢复只能整机复位」**不变但机理改写** —— 不是硬件不可救，而是 **A+B 让所有重试在到达硬件前就失败**。

### s-4 下一轮（零写盘，直接在坏发上做）

1. 探针置 `link_configured=1`（闩锁已清）→ 再唤醒：判据 = 是否越过 `-ESTALE`、`ff 20` 变成真超时/真成功。
2. 若仍失败：读 `STATUS0` 是否仍 `0x175`；再打一次 `dsi_sw_reset_v2_9` 等价序列后重读，判据 = `STATUS0 & 0x19` 是否清零。
3. 正式补丁（待 1/2）：A = 在 `bridge_power_on()` 成功路径清闩锁（或改成 per-link 而非全局一次性）且让 `post_disable` 不受闩锁影响（修 `Unbalanced enable`）；B = `set_display_mode()` 不清 `link_configured`，或在 `power_on()` 之后单独置位。

### s-5 纪律

探针模块 `taint` 内核（`O`）且**改变可达路径** ⇒ 只作取证，不得进上游包/日常镜像。
本轮**未写盘、未重启**；`boot_b` 仍 = `vk127`；闩锁已被清（RAM 静态变量），设备**仍在坏发态**，恢复靠用户物理 POR。

---

## t) ★2026-11-16 三卷底账（子代理分路取证 + 编排者独立复核）

> 入口：`archive/20261219-reports-old/q28-dossier-A-project-history.md`（项目史）、`-B-mail-external.md`（邮件/外部）、`-C-device-evidence.md`（设备实测）。
> 分路方式 = 三个只读子代理并行（项目史 / 邮件与外部 / 设备日志），**数字由编排者重跑核对**（worker 自报不可信）。
> 本节只放「合并后的结论 + 待决定动作」；明细在各卷。

### t-0 复核过的硬数字（编排者实跑，2026-11-16 16:2x）

| 项 | 值 | 命令 |
|---|---|---|
| journal boot 总数 | **68** | `journalctl --list-boots \| wc -l` |
| panic / Oops / end trace | **0**（全 journal） | `journalctl -o cat \| grep -cE "Kernel panic\|Oops\|end trace"` |
| RTC | **1970-01-08 22:46**（断电归零，靠 NTP 步进） | `cat /sys/class/rtc/rtc0/date` |
| watchdog 日志行数 / `disabled by` / `bad boot` | **170 / 162 / 7** | `grep -c`（注意该文件有 NUL 填充，`grep -v` 会当成二进制提前收工 ⇒ 只能用正向计数） |
| `#228` 正文位置 | `PITFALLS/sessions/28-上游邮件通道.md:66`（README 的 `\|228\|` 是会话序号，非坑号） | `sed -n 66p` |

### t-1 合并结论（三卷一致的部分）

1. **Q28 从未被根因解释**；2026-10-24 的「已规避·结项」是**运营判断**（三条：日常线不再产出坏发 + 自动兜底 + 逐启动可观测），
   文件自己写着「0/5 坏发 ⇒ 95% 单侧上界仍 ≈45%，不得写成『已解决』」。
2. **真正把 STORM 压下去的实测修法只有一条**：`0154`（dispcc probe 里复位 MDSS 三枚 BCR）+ `0155`（DIGTOP 上电），
   **含 0154 两臂合并 15/15 vs base 4/9，Fisher 双侧 p=0.003**（`archive/20261219-reports-old/q28-disp-init-ab-20261022.md:106,124,163,176`）。
   其**上游形态 = M8 系列**（`drivers/gpu/drm/msm/mdss: reset all MDSS block resets described in DT`，已投到 v4）。
   **M8 至今未合入、也从未有人正面评估过它的 Q28 证据链**；Taniya Das 反对「在 dispcc probe 里整块复位」的架构
   （会闪屏），Dmitry 要求解释 interrupt controller / 副作用 / 如何测试。
3. **上游没有 Q28 类现象的对应修复**（B 卷）：上游 master **根本没有 bonded 命令路径**（`BROADCAST_EN` 从不置位）
   ⇒ 我们那条 `bonded command DMA failed` 签名在上游不可能出现；REPORT v1 只有 Pengyu Luo 一句「DPU 可能不支持」，**v2 三个月零回复**。
4. **设备侧没有新增 panic 证据**（C 卷 + 上表）：68 个 boot 零 panic/Oops；watchdog 的 7 条 `bad boot` 里，
   11 月的 4 条 `card=no` 都是「UEFI/GRUB 路径 msm=card1 而脚本只认 card0」的误判（`#667`，已修），
   真正「msm 从未 bind」的形态今日只有 1 发（`378fb95f`，11-16 11:30→11:36），其指纹是 phoc `Waiting for a KMS device`，
   **不是内核错误行**。
5. **取证基础设施本身不可靠（C 卷最实用的一条）**：RTC 断电归零 + journal 每个 boot 的 FIRST ENTRY 冻结在
   `2026-11-05 23:40:2x` ⇒ watchdog 日志 170 行里 **162 行时间戳是假钟**（含 64 行逐字符相同的 `2026-10-17T05:54:20`），
   且 **3 条带真实时间的 watchdog 事件对不上任何 journal boot**。⇒ 任何 Q28 取证都不能只靠时间戳，必须
   「boot id + monotonic + 事件内容」三元对齐。

### t-2 待决定动作（按「价值/成本」排序，均未执行）

| # | 动作 | 价值 | 成本 | 判据 |
|---|---|---|---|---|
| ~~T1~~ **已做（2026-11-16 16:31）** | **修时间基线**：设备装 `fake-hwclock`（`fake-hwclock-load.service` + `-save.timer` 均 enabled，`/etc/fake-hwclock.data` 每 60 s/关机落盘），开机即从文件恢复系统时间 ⇒ 早期 journal 不再落在 1970。**硬件 RTC 不可写**：`hwclock -w` 报 `ioctl(RTC_SET_TIME) … 没有那个设备`（`/dev/rtc0` 在但拒绝设置）⇒ 只能靠 fake-hwclock 兜。取证口径不变：**仍以 boot id + monotonic 为准**，时间戳只作旁证。 | 已解决「95% 时间戳不可信」的主因 | 已执行 | 断电冷起后 `date` 与真实时间差 < 5 min；`journalctl --list-boots` 首末不再全等 |
| T2 | **给 M8 系列补 Q28 证据并重投 v5**（把 15/15 vs 4/9、Fisher p=0.003、以及「反 Taniya 的闪屏担忧」的实测——复位在 mdss probe 而非 dispcc、且不重配 PLL——写进 cover） | 高（Q28 唯一实测有效修法的上游形态，卡在证据没摆出来） | 中（重切 + 重跑门禁 + 等批准发信） | 门禁绿 + 维护者给出定性回复；若仍无人评估 ⇒ 归档「上游不感兴趣」 |
| T3 | **在 a 槽 UEFI/GRUB 路径上抓一次真坏发的完整现场**（按 C 卷：先起 serial-tap、关看门狗、`card` 用 `card[0-9]*` 判、事件按 boot id 对齐） | 中高（11-16 那发只剩屏照；复启条件①「需现场取证」至今没走） | 中（要若干发冷起 + 用户在场） | 抓到 `PHOC_NO_CARD` 那一发且带 dmesg/中断计数/DSI 寄存器 |
| T4 | 量化「日常线」是否包含 a 槽 UEFI 路径（决定 11-16 是否算触发复启条件①） | 中（影响 Q28 状态词） | 低（改一段文档 + 裁定） | `TASKS`/`DEVICE` 里出现唯一权威句 |
| T5 | `q28-race-hunt.sh` 的 `DMBASE_VB` 覆盖 bug（汇总恒 0） | 中（唯一的复现/取证脚本） | 极低 | 已修（2026-11-16）：基线不再被覆盖、`vb_now` 兜底 |
| T6 | `q28-watchdog.sh status` 只认 `card0`、unit 描述「never fired」过期 | 低 | 极低 | 已修（`#667` 收尾） |
