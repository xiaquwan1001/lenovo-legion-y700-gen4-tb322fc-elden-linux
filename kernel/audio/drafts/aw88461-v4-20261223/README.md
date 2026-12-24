# aw88461 v4 —— 按 sashiko v3 评审整改的备料（**整包已作废，不得发送**；增量见 `../aw88461-v4-delta-20261224/`）

> **2026-12-24 状态变更（勿按旧文发整包）**：v3（本 v4 的基底）已于 2026-12-24T00:27:38Z 被 Mark Brown
> 合入 `broonie/sound.git` for-7.5（11/11 commits `9227a99cd9ba..b0a1c8a5ad04`，证据见
> `../aw88461-v3-20261221/SENT.md`）。因此本目录的 **v4 整包 11 枚已作废，不得投递**；应改为在 for-7.5 已合入 v3
> 状态上重做增量：仅 03/11 Medium（`aw88461_recover()` 失败路径调 `aw88461_down()`，Fixes 已合入 commit `c3638c80c06f`）；
> 08/11 Low 仅提交信息表述，已合入不可改，记录不做。日位方面 12-24 的 `linux-sound` 7 天窗口也已满（v2 12-20 + v3 12-22）。
> **增量备料已落在 `../aw88461-v4-delta-20261224/`**（只含 1 枚、基线 = for-7.5 v3 applied 状态，本地门见该目录 README）；
> 本目录以下 2026-12-23 的待发文、本地门与上机读数为**作废整包的历史档案，不得据其发送**。


> 状态（2026-12-23）：**待发（用户已批准进入待发；最早可发 2026-12-24T12:32Z；发送前仍需当日 upstream-gate check + send-gate check 与用户二次核对）**。
> 用户指示「aw88461 v4 可以进入待发」；当前不是发送窗口，**尚未发送，未创建 `SENT.md`/`SEND.sh`，不改 SENT 证据**。
> 来源：v3 实发 2026-12-22T12:32:13Z 后新增的两封 sashiko 评审（读取原文 `lore-fetch-raw.py`）：
> - `sashiko-outbox-284294@kernel.org`（2026-12-22T12:44:26Z，Re v3 03/11）：**[Medium]** 无 RSTN 时 `aw88461_recover()` 在 `aw88461_apply_seq()` 失败路径直接 `return -EIO`，未调 `aw88461_down()`，可能让功放保持上电。
> - `sashiko-outbox-284290@kernel.org`（2026-12-22T12:43:36Z，Re v3 08/11）：**[Low]** 0008 提交信息误称非零 0xff sentinel 此前被静默丢弃；实际先前校验循环以 `-EINVAL` 拒绝，去掉后改为 `regmap_write` 中途 `-EIO`（仅提交信息表述问题）。

## v4 相对 v3 的改动（作废档案）

| 评审 | 补丁 | 改动 |
|---|---|---|
| 284294 Medium | 0003 | 唯一代码行为改动：`aw88461_recover()` 在 `aw88461_apply_seq()` 失败路径改为 `return aw88461_down(amp, -EIO);`（静音、禁 TX、复位音量、下电）；提交信息补一句说明。 |
| 284290 Low | 0008 | 仅提交信息改写：非零 0xff 条目原在校验阶段以 `-EINVAL` 被拒，去掉校验循环后在 apply 阶段到达 `regmap_write` 并以 `-EIO` 失败。代码 diff 不变。 |
| — | 0000 cover | 标题/版本改 v4，changelog 改为「What changed since v3」；其余段落与 v3 相同。 |

其余 9 枚语义、排序与 v3 相同（cover + 11 枚），base 仍为 `f8943fa8851c`（sound-for-7.5 proxy，含 `2f1e8c7f7cd3` + `e316e097ee60`）。
v3 实发原件保留在 `kernel/audio/drafts/aw88461-v3-20261221/`（含 `SENT.md`），未动。
工作树/分支：`kernel/cache/trees/active/aw88461-v4-20261223`，分支 `aw88461-v4-20261223`，HEAD `051f296d59e0`。

## 本地门（2026-12-23 实跑）

| 门 | 命令/读数 |
|---|---|
| G1 干净应用 | fresh detached worktree @ `f8943fa8851c`，`git am --keep-cr series/0001..0011` → rc=0，11 commits；`HEAD^{tree}=b592f67f9c3934aed14de8f85d8f0d3a1be9953b` == v4 分支 tree |
| G2 checkpatch | 空目录副本 + `checkpatch.pl --strict --no-tree --ignore=UNKNOWN_COMMIT_ID` → 11/11 `0E/0W/0C`（rc=0） |
| G3 W=1 编译 | `defconfig` + `CONFIG_SND_SOC_AW88461=m`，`make W=1 sound/soc/codecs/aw88461.o` → rc=0，`CC [M]`，`warning:/error:` 命中 0 |
| G5 提交信息 | `msg-style-check.py series/` → **VERDICT: GREEN**（12/12） |
| G6 SoB | 每封首个 `---` 前 `Signed-off-by:` = 1（12/12） |
| G8 ASCII | `series/0*.patch` 非 ASCII 字节 = 0 |
| G9 mailinfo | `git mailinfo` 11/11 取到 Author/Email/Subject/Date |
| G4 binding | 0001 未改，沿用 v3 的 `dt_binding_check` rc=0 与 4 节点语义读数（`logs/validation-20261222.txt`）；本轮未重跑 |

注：G2 裸跑不加 `--ignore` 预计仍只有已知的 `Unknown commit id`（浅代理树无上游对象，与 v3 同）。

## 上机回归（2026-12-23，本机 TB322FC，有 RSTN）

- **结论：PASS（无回归）**。完整读数/命令/证据路径见 `kernel/audio/reports/aw88461-v4-device-test-20261223.md`。
- 做法：同源 `lts-74 @ 0c176e8fd5eb`（= 在机内核提交）+ v4 最终 `sound/soc/codecs/aw88461.c` 整文件替换，
  `build-kernel.sh Image.gz dtbs` + `build-boot.sh` 打包后 `fastboot boot` 零写盘起测试核
  （UTS `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb-dirty`）。
- 读数：两颗功放 `9-0034`/`9-0037` probe 成功（`supply dvdd not found, using dummy regulator`，无错误）；
  `aplay -D hw:0,0` 冷/热播放均 **rc=0**；播放中只读寄存器 `SYSST=0x0315`、`SYSCTRL=0x7240`、
  `I2SCTRL1=0x2408/0x2808`，冷后 `SYSST=0x0000`、热后/最终 `SYSST=0x0100`（`SYSCTRL` 结束均 `0xd343`）；dmesg `aw88461` 仅 2 行 probe，
  `start failure`/`amplifier fault`/`underrun`/音频 PLL lock failed 均 0。已 `systemctl reboot` 回原核
  `g0c176e8fd5eb`，设备/锁/槽位状态恢复。
- AGENTS「上机先过 QEMU」：`device/scripts/qemu-full-chain-smoke.sh` 基线 **PASS 4/4**（12 s）；
  QEMU virt 无 SM8750/AW88461，音频面显式 **需上机**。
- 观察（小项 A，已修）：v4 0006 把音量控件改名为 `Left/Right PCM Playback Volume`，既有 `audio-alsa-init.sh`
  仍按旧名设置并打印 2 条 WARN（播放 rc=0）。已修：`kernel/audio/scripts/audio-alsa-init.sh` 与
  `device/packaging/elden-userland/files/usr/local/sbin/audio-alsa-init.sh` 优先新名、失败回退旧名
  `Left/Right Playback Volume`（健康标记读回同口径）；离线自测 `kernel/audio/scripts/audio-alsa-init-selftest.sh`
  **6/6 PASS**（新名 / 旧名回退 / 新旧并存优先新名 / 坏值必 WARN / 控件缺失 / 无卡），阴性对照必红。
- 观察（小项 B，已修）：`lib-soft-bootloader.sh` 软路径进 fastboot 实测约 2.5 min（~150 s）才枚举为
  `HA2EXB0E fastboot`，旧默认 90 s 先超时。等待本已参数化（`soft_to_bootloader [wait_s]` / `SOFT_BL_WAIT`）
  ⇒ 最小修复 = 抬高**默认值** 90→180 s（150 s + 30 s 余量），同口径默认调用点（`to-fastboot.sh`/
  `n5b-vk64-death-rate.sh`/`device-ctl`）同步 90→180；显式 30/45 s 且自带后续轮询的调用点未动。
  `lib-soft-bootloader.sh --selftest` **8/8 PASS**（新增 late-132s 旧默认必红、late-207s 仍有上限）。
- 未证实 / **不做（无硬件）**：本机有 RSTN ⇒ v4 0003 无 RSTN probe/`recover()` 失败路径/无 RSTN shutdown
  **未覆盖，需无 RSTN 板 ⇒ 不做（无硬件）**（不改判 PASS）；软复位能否清 SYSST 粘滞位同 v3 **未证实**。

## 待发与发前门（已作废，勿执行）

- 同族 `family:aw88461-followup` 间隔 ≥2 天：v3 实发 `2026-12-22T12:32:13Z` ⇒ **最早 2026-12-24T12:32:13Z**（UTC）。
- 发前必须：用户二次核对（`send-approval`/approve）→ `upstream-gate check` → 当天现跑 `send-gate.sh check`（rate 日层+族层）→ `request` → 用户 `approve` → `send --yes`。
- 已建 taskboard 草稿任务（due 2026-12-24）跟踪发前核对；**不自动发**。
- 未做/未证实：无 RSTN 板上软件复位能否清 SYSST 粘滞位（同 v3 未证实）；v4 0003 无 RSTN 失败/关闭路径
  本机有 RSTN 未覆盖 ⇒ **不做（无硬件）**（上机回归见上节，有 RSTN 正常路径 PASS 仅此一项；无 RSTN 需另一块板，不改判 PASS）。

## 指针

- v3 实发记录：`kernel/audio/drafts/aw88461-v3-20261221/SENT.md`
- v3->v4 评审原文临时缓存：`/tmp/aw88461-sashiko-v3/`（只读取证，未入库）
