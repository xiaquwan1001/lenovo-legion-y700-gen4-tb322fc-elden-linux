# aw88461 v3（G-E1 第三轮）—— 针对 sashiko 第 6 条评审（`aw88461_down()` 的 park 不完整）

> 状态：dry-run 全绿，按「默认允许 + 发完报备」投递；发送结果与 lore/patchwork 复核见 `out/mail-20261201/SENT.md`。
> 通道 = USTC smtp（技能 `upstream-mail-ustc`）。

- **v1** = `../aw88461-20261201/`（2026-11-30T23:28，3 封全 250）→ sashiko 5 条评审 → **v2** = `../aw88461-20261201-v2/`
  （2026-12-01T07:47，cover MID `<20261130234745.1063224-1-xiaqinghuan@mail.ustc.edu.cn>`，patchwork `15039558/15039559`）。
- **本轮评审来源**：v2 的 `15039559`（2/2）上挂的 sashiko `[Medium]`（2026-11-30T23:57Z，上一轮的"待核"那条）。
- **本目录**：v3 三封（cover + binding + driver）；**patch 1 与 v2 内容逐字节相同**，patch 2 只多 `aw88461_down()` 的 park 三行 + 注释。

## 0. 评审意见与核查（结论：成立，已改）

> Should `aw88461_down()` also clear `AW88461_TXEN` in `AW88461_SYSCTRL` and restore `AW88461_VOLUME` to 1023
> in `AW88461_SYSCTRL2`? If a regmap write fails after the amplifier is running (for example, in
> `aw88461_volume_put()` or `aw88461_stop()`), `aw88461_down()` leaves `AW88461_TXEN` enabled and
> `AW88461_VOLUME` at the active attenuation level.

**核查（读代码，不是认同式修改）**：

| 事实 | 出处（v2 树内） |
|---|---|
| `stop()` 正常路径 = `ULS_HMUTE → fade→1023 → HMUTE → 10 ms → TXEN=0 → 1 ms → AMPPD\|PWDN`；任一步失败 `return aw88461_down(amp, ret)` | `aw88461.c: aw88461_stop()` |
| `start()` 假设芯片从 `PWDN\|AMPPD` 且 `TXEN=0\|HMUTE` 起步：`PWDN=0 → 等 PLL → AMPPD=0 → 等 ready → TXEN=profile_txen → 解静音 → fade(1023→profile_volume)` | `aw88461.c: aw88461_start()` |
| 旧 `down()` 只写 `HMUTE\|ULS_HMUTE` 与 `AMPPD\|PWDN`，**不碰 TXEN/VOLUME** | v2 `aw88461.c: aw88461_down()` |
| `recover()` 的故障路径先 `apply_seq()`（`SYSCTRL` 里 TXEN 被清、`SYSCTRL2` 被 `\|= AW88461_VOLUME`）**再**调 `down()` ⇒ 只有**非故障**的 down 路径缺 park | v2 `aw88461_apply_seq()` / `aw88461_recover()` |

⇒ 影响 = 一次失败的 stop / volume 写入之后，下一次播放会**带着 TXEN=1 出 PWDN**（跳过数据手册的
`PWDN → PLL → AMPPD → TXEN` 序列），且 `start()` 在 fade 把音量写回 1023 之前就解了静音。
严重度认同 `[Medium]`：需要一次 regmap 失败才触发，但触发后**每次都走错路径**。

## 0b. v3 的改动（只有一处）

```c
 	if (regmap_update_bits(map, AW88461_SYSCTRL,
 			       AW88461_HMUTE | AW88461_ULS_HMUTE,
 			       AW88461_HMUTE | AW88461_ULS_HMUTE))
 		dev_err(amp->aw_dev.dev, "failed to mute the amplifier\n");
+	if (regmap_update_bits(map, AW88461_SYSCTRL, AW88461_TXEN, 0))
+		dev_err(amp->aw_dev.dev, "failed to disable the transmitter\n");
+	/* Write the register directly: aw88461_set_volume() is defined below. */
+	if (regmap_update_bits(map, AW88461_SYSCTRL2, AW88461_VOLUME, 1023))
+		dev_err(amp->aw_dev.dev, "failed to reset the volume\n");
 	if (regmap_update_bits(map, AW88461_SYSCTRL,
 			       AW88461_AMPPD | AW88461_PWDN,
 			       AW88461_AMPPD | AW88461_PWDN))
 		dev_err(amp->aw_dev.dev, "failed to power down the amplifier\n");
```

- 顺序与 `stop()` 一致（静音 → 关 TXEN → 复位音量 → 断电），`down()` 因此成为 `stop()` 的**超集收尾**。
- 直接写 `SYSCTRL2` 而不经 `aw88461_set_volume()`：函数定义在 `down()` 之后；且这里要的是**无条件 1023**，
  与 `apply_seq()` 里 `value |= AW88461_VOLUME` 的语义一致。
- 头注释补了「为什么必须由 down() 做完」（它被 stop/start 的任一步失败调用）。

## 1. 门禁（本轮实跑，原始日志在 `logs/`）

| 门 | 命令 | 结果 |
|---|---|---|
| G0 树准备 | `make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- O=/tmp/aw88461-v3/b defconfig prepare modules_prepare` | rc=0（`logs/G0*.log`） |
| G1 落树 | `git apply --check -v` + `git apply --index`（worktree @ `v7.4-rc3` = `aebb72744764`） | **2/2 rc=0**，`4 files changed, 684 insertions(+)` |
| G2 checkpatch | `./scripts/checkpatch.pl --strict --no-tree --no-signoff` | 0001 **0E/0W**；0002 **0E/1W**（唯一 W = `MAINTAINERS` 提示，与 v1/v2 同因）（`logs/G2-checkpatch.log`） |
| G3 单文件编译 | `make -j8 W=1 M=sound/soc/codecs aw88461.o`（arm64） | **rc=0 / 0 warning**（`logs/G3-obj.log`） |
| G3b 整模块 | `make -j8 W=1 KBUILD_MODPOST_WARN=1 M=sound/soc/codecs obj-m=snd-soc-aw88461.o modules` | **rc=0 / 0 warning**，`snd-soc-aw88461.ko` 102 344 B、`modinfo` alias `of:N*T*Cawinic,aw88461`（`logs/G3b-mod.log`） |
| G4 binding | v3 0001 的 diff 段与 v2 **内容逐字节相同**（`SEND.sh` 第 2 项断言；忽略 `index` 缩写与文末 `-- 2.x` 签名） | ✓ 沿用 v2 的 `dt_binding_check` 结论 |
| G6 邮件可解析 | `git mailinfo` ×3 + 纯 ASCII + `send-email --dry-run` | 3/3 OK；收件人 12 个含 `linux-sound` |

- 编译槽位：`build-slot take y700-elden:aw88461-v3 --jobs 8`（id `135853-2955565-y700-elden_aw88461-v3`），收工 `drop`。
- 基线 = `elden-cache/build/elden-tree` 的 `v7.4-rc3`；临时 worktree `/tmp/aw88461-v3/tree`、`O=/tmp/aw88461-v3/b`（收工已清）。

## 2. 投递

```sh
cd patches/upstream/aw88461-20261201-v3
bash SEND.sh            # dry-run（10 项静态检查 + send-email --dry-run + keyring 未锁检查）
bash SEND.sh --yes      # 真发（脚本自己断言 Result: 250 == 3）
```

发后必做：`out/mail-20261201/SENT.md` 记 cover MID + 每封 `Result` → patchwork/lore 复核 → 回填
`TASKS/UPSTREAM.md` G-E1 与 `archive/20261219-reports-old/aw88461-upstream-prep-20261201.md`。

## 3. 文件

| 文件 | 内容 |
|---|---|
| `0000-cover-letter.patch` | cover（`Changes in v3` 1 条 + 保留 v2 changelog + AI 披露段） |
| `0001-*.patch` | binding（内容与 v2 相同） |
| `0002-*.patch` | driver（657 行）+ Kconfig（14 行含 `imply`）+ Makefile（2 行） |
| `SEND.sh` | 投递脚本（默认 dry-run；含「相对 v2 只多 park 三行」「binding 内容未变」两条断言） |
| `logs/` | G0/G2/G3/G3b 原始日志 + dry-run 输出 |

## 4. 设备侧同步（仍未做，与 v2 §4 相同）

`elden-cache/build/daily` 里是 v2 内容；v3 只多 `down()` 的三行 park ⇒ 下一次出内核件时一并落地即可
（判据同 v2 §4：`modinfo` 有 aw88461、两颗 `9-0034`/`9-0037` probe 成功、播放不哑）。
