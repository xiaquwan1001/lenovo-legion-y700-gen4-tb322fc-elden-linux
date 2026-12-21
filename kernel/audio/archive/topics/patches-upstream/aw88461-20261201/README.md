# aw88461 上游化备料（2026-12-01）——**未投递，纯本地**

- 缺口台账：`TASKS/UPSTREAM.md` 末节 **G-E1**（`awinic,aw88461` 智能功放；上游 `sound/soc/codecs/aw88461.c` 404）。
- 本目录：`0001`（binding）+ `0002`（driver/Kconfig/Makefile）＝ **2 枚一个系列**，`Assisted-by: LLM` 披露在每枚尾部。
- 门禁：**2/2 干净落树 · checkpatch 0 真 ERROR（唯一 ERROR = AI trailer 假阳性）· 单文件/整模块编译 0 warning ·
  `dt_binding_check` rc=0 · 消费者形状正/负样本 3/3 如预期**。逐条命令与原始输出 = `GATES.md` + `logs/`。
- 分析全文：`archive/20261219-reports-old/aw88461-upstream-prep-20261201.md`（拆件依据 / 与 aw88395 家族对齐与偏离 / 剩余缺口）。

## 1. 为什么拆成 2 枚（不是 1 枚，也不是 3 枚）

| 事实（现查） | 结论 |
|---|---|
| binding 改动 = **+11 行、纯增量**（`enum` 加 `awinic,aw88461`；`allOf` 加一个 `if/then` 分支），无删除、无格式重排 | 可以独立成枚，且**必须**排在 driver 前（DT 先行是 sound 树的常规顺序） |
| 驱动 = **新文件 547 行** + `Kconfig` +13 行 + `Makefile` 2 行 | 一枚足够：三者是「新驱动上线」的同一原子变更，拆开会让 `make` 中途出现 Kconfig 指向不存在源文件的窗口 |
| 消费者 DTS（`sm8750-lenovo-elden.dts:2113/2123` 两个 `amplifier@34/@37`）**不在上游**（elden 板 DTS 走 M3-DTS，`v10` 在飞、`elden` 在 mainline/next 仍 0 命中） | **不进本系列**：并进会与在飞的 M3-DTS 冲突，且把「板级支持」与「codec 支持」两件事搅在一起 |

现查依据：

```sh
git -C build/daily show mainline/master:sound/soc/codecs/aw88461.c        # → 404（不存在）
git -C build/daily show mainline/master:Documentation/devicetree/bindings/sound/awinic,aw88395.yaml | grep -c aw88461   # → 0
diff -u <(git -C build/daily show mainline/master:Documentation/devicetree/bindings/sound/awinic,aw88395.yaml) \
        build/daily/Documentation/devicetree/bindings/sound/awinic,aw88395.yaml | grep -c '^+'   # → 12（含 +++ 头，即 +11 行）
grep -n -A6 'speaker_left: amplifier@34' build/daily/arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts
```

## 2. 数字（报告用的口径）

| 项 | 值 |
|---|---|
| `build/daily/sound/soc/codecs/aw88461.c` | **547 行 / 15328 B**，sha256 `ba583b081d8c5e741b384f02ac69f9c4eda80396bf4e37ace7e4cc3e6d7b3d05` |
| 相对 `aw88395/aw88395.c`（572 行） | `git diff --no-index --stat` → **+432 / −457** |
| 相对 `aw88261.c`（1356 行） | **+391 / −1200**；相对 `aw88399.c`（821 行）→ **+421 / −695** |
| binding（上游 → 本系列后） | 2240 B/102 行 → **2463 B/113 行**（**+223 B / +11 行**） |
| 系列总量 | `git apply --stat` → 3 文件 **+562 −0**（Kconfig +13 / Makefile +2 / aw88461.c +547） |
| 基线 | 三处被改文件在 v7.4-rc3 / rc5 / mainline-master **blob hash 全同** ⇒ 适用至 7.4-rc5 |

## 3. 收件人（**已按 MAINTAINERS 现查**，命令如下）

```sh
# 在任意上游树内（本轮用 /tmp worktree @ v7.4-rc3）
./scripts/get_maintainer.pl --no-git --no-roles -f sound/soc/codecs/aw88461.c
./scripts/get_maintainer.pl --no-git --no-roles -f Documentation/devicetree/bindings/sound/awinic,aw88395.yaml
```

现查输出（2026-12-01，`scripts/get_maintainer.pl`）：

- **To**（codec/driver 主体）：`Mark Brown <broonie@kernel.org>`
  （`Liam Girdwood <lgirdwood@gmail.com>` 同列 SOUND - SOC LAYER / DYNAMIC AUDIO POWER MANAGEMENT）
- **To**（binding 枚另加）：`Rob Herring <robh@kernel.org>`、`Krzysztof Kozlowski <krzk+dt@kernel.org>`、
  `Conor Dooley <conor+dt@kernel.org>`（OPEN FIRMWARE AND FLATTENED DEVICE TREE BINDINGS）
- **Cc**：`Jaroslav Kysela <perex@perex.cz>`、`Takashi Iwai <tiwai@suse.com>`（SOUND）、
  `Weidong Wang <wangweidong.a@awinic.com>`（**binding 的 `maintainers:` 就是这位**，且 `aw88395/aw88261/aw88299`
  三个同族驱动的作者 —— 最可能给实质意见的人）、`linux-sound@vger.kernel.org`（MAINTAINERS 里的开列）、
  `devicetree@vger.kernel.org`、`linux-kernel@vger.kernel.org`
- **Cc（任务口径要求的 SOUND 通用入口，MAINTAINERS 未列但仍是惯例收件口）**：`alsa-devel@alsa-project.org`
- **不要**：`linux-arm-msm@`（本系列无 DTS/SoC 件）、`linux-hardening@`
- **MAINTAINERS 无 Awinic Smart PA 家族条目**（唯一 awinic 条目 = `AWINIC AW88399 HDA SIDE CODEC DRIVER`，无关）
  ⇒ checkpatch 的「does MAINTAINERS need updating?」是提示，本系列**不动 MAINTAINERS**。

## 4. brief 文案（cover letter 草稿，可直接贴；≤ 上游常规长度）

```
Subject: [PATCH 0/2] ASoC: aw88461: add the Awinic AW88461 speaker amplifier

This adds support for the Awinic AW88461, a speaker amplifier of the
AW88xxx family that is used as the speaker PA on Lenovo TB322FC (SM8750)
tablets, where two instances drive the left and right speaker.

The part reports PID 0x2308 and is tuned from an ACF firmware image, so
the existing AW88395 device library is reused for parsing and profile
selection.  It differs from the other family members in two ways: it has
no sample-level VCALB backup register, so the startup ramp is done by the
driver itself, and it is always wired to a reset GPIO and always needs a
firmware image, which is why the new compatible makes both properties
mandatory in the binding.

Patch 1 extends the existing awinic,aw88395 binding, patch 2 adds the
driver (Kconfig + Makefile + sound/soc/codecs/aw88461.c).

The driver is what the tablet's everyday kernel uses for the two
speakers (CONFIG_SND_SOC_AW88461=y), with one instance per speaker on
i2c9 (amplifier@34 and amplifier@37).

Assisted-by: LLM
```

⚠ **投前必补一段上机实测证据**（playback 起来、无 PLL/ready 超时、左右声道分得开、volume/mute 可控）。
本轮是纯备料、未上机；写实测句之前不要发（`AGENTS.md` 2026-10-31 条：每条论断附可复现证据）。

## 5. 可发件路径 / 下一步

1. 放行 → 补上机实测段 → `git format-patch` 原样发（本目录两枚已是 format-patch 成品，
   Subject/`Signed-off-by`/`Assisted-by` 齐全，`git mailinfo` 2/2 可解析）。
2. **本系列只解决 codec 侧**：DT 消费者随 M3-DTS 后续版本补（`sm8750-lenovo-elden.dts` 里两个
   `amplifier@34/@37` 节点 + `sound{}` 的 dai-link），driver 合入后再走，顺序见报告 §6。
3. 若维护者不要裸 `Assisted-by: LLM`（stock checkpatch 报 `BAD_SIGN_OFF`，见 `GATES.md` §2），
   换成我们已投系列用的块状披露（`patches/upstream/coresight-moduletable-20261127/v2-0001-*.patch` 的
   `*** AI-assistance disclosure ***` 段），其余一字不改。

## 6. 目录内容

| 文件 | 是什么 |
|---|---|
| `0001-ASoC-dt-bindings-awinic-aw88395-add-the-AW88461-vari.patch` | binding：`enum` + `allOf` 分支（+11 −0） |
| `0002-ASoC-codecs-aw88461-add-the-Awinic-AW88461-speaker-a.patch` | 驱动 + Kconfig + Makefile（+562 −0 中除 11 行外全部） |
| `GATES.md` | 逐道门禁的命令 + 原始结论 + 假阳性说明 + 复跑链 |
| `logs/` | 门禁原始日志（apply/checkpatch/build/binding/mailinfo）+ 3 份消费者样本 DTS |
