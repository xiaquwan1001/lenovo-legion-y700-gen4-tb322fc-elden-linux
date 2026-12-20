# linux-firmware pack — SM8750 / Lenovo Legion Y700 Gen4 AudioReach topology (备料, 2026-12-08)

> **状态 = 备料（prep）。不是「已可投」**：投递需用户裁许可证面四点（见 `LICENSE-ASSESSMENT.md` §3）
> 并过外发闸 `scripts/send-approval.sh --request`。本目录**未建 MR / 未发信 / 未 push**。
>
> 台账行 = `TASKS/UPSTREAM.md` **N4**（「tplg 二进制投 linux-firmware；备料未起」→ 本轮已起备料）；
> 缺口真源 = `DEVICE/CAPABILITIES.md` §1 行 9 / §2「tplg 可投 linux-firmware（建议 `qcom/sm8750/LENOVO/…`）」。
> 本轮报告（命令 + 原始读数）= `reports/n4-tplg-r65-20261208.md`。

## 目录内容

| 文件 | 作用 |
|---|---|
| `MANIFEST.tsv` | 资产清单：`role / source_path / target_path / size_bytes / sha256 / provenance / status` |
| `WHENCE.draft` | 要插进 linux-firmware `WHENCE` "Driver: Qualcomm ASoC tplg Firmware" 段的行（`File:` + `Link:` 一对） |
| `LICENSE-ASSESSMENT.md` | 逐件许可证判据表（来源 / 可否再分发 / 需用户裁的点） |
| `README.md` | 本文件：为什么是这个路径、怎么复现、投递前还差什么 |

**载荷只有一件** = `Lenovo-Y700-Gen4-tplg.bin`，18236 B，`sha256 c6fffdbc86fbc063d609ecbd8adddc232d07d246cbc00d15cfb466166b73eb42`
（仓内 `scripts/audio-tplg/out/` 与设备 `/lib/firmware/qcom/sm8750/` 的 sha256 **现查一致**）。
`.m4` / `.conf` / `build.sh` 只作 provenance 留仓，**不随件投**。

## 为什么是 `qcom/sm8750/LENOVO/TB322FC/audioreach-tplg.bin` + 平铺 `Link`

1. **平铺名不是自由命名，是内核算出来的**：`build/daily/sound/soc/qcom/qdsp6/topology.c:1422`
   逐字 `kasprintf(GFP_KERNEL, "qcom/%s/%s-tplg.bin", card->driver_name, card->name)`；
   设备 `/proc/asound/cards` 现查 `0 [LenovoY700Gen4]: sm8750 - Lenovo-Y700-Gen4`
   ⇒ 内核要的就是 `qcom/sm8750/Lenovo-Y700-Gen4-tplg.bin`（也就是今天设备上的路径）。
2. **嵌套名跟上游同款先例**：`qcom/sc8280xp/LENOVO/21BX/audioreach-tplg.bin`（X13s）、
   `qcom/x1e80100/LENOVO/83ED/X1E80100-LENOVO-Yoga-Slim7x-tplg.bin`、`qcom/glymur/LENOVO/22A8/…`
   —— 都是「vendor/机型/文件」+ 平铺 Link 指向它（`WHENCE.draft` 里有逐字引用）。
3. 所以 `DEVICE/CAPABILITIES.md` §2 里「建议 `qcom/sm8750/LENOVO/<model>/…` 布局」**方向正确但不够**：
   光有嵌套目录不够，**必须**同时给平铺 Link，否则内核 request_firmware 找不到。

## 复现（2026-12-08 实测，逐字节一致）

```sh
git clone --depth 1 https://github.com/linux-msm/audioreach-topology.git /tmp/art
cd /tmp/art && git checkout 993a17dcb672357998a463a73f120064d6c74f4f   # 2026-09-18
cd <repo>
m4 -I /tmp/art -I scripts/audio-tplg scripts/audio-tplg/SM8750-Lenovo-Y700-Gen4.m4 > /tmp/r.conf
cmp /tmp/r.conf scripts/audio-tplg/out/Lenovo-Y700-Gen4.conf      # → 相同（sha256 05ca2770…6407ccb3）
alsatplg -c /tmp/r.conf -o /tmp/r.bin                             # → rc=0（3 条 dapm warning，非致命）
sha256sum /tmp/r.bin   # → c6fffdbc…73eb42，18236 B，与设备件一致
```

`alsatplg` 在 host 是 1.2.15.2（`alsa-utils 1.2.15.2-1ubuntu1`），设备是 `alsa-utils 1.2.16-1`；
两者对这件产物同 sha256。**注意**：直接用 audioreach-topology 的 HEAD 会展开出更新的 token 表
（本轮实测 HEAD `592149f` 的 `.conf` 与仓内件 `diff` 不一致，多出 `AR_TKN_U32_MODULE_SYNC_SRC` 等 15 行），
⇒ **必须钉 commit**，这也正是 `WHENCE.draft` 里 `Version:` 行的由来。

## 投递前还差什么（按顺序）

1. 用户裁 `LICENSE-ASSESSMENT.md` §3 四条（投不投 / 路径串 / 版权行 / Version 标记）。
2. 若裁「投」：准备 git 提交（`qcom/sm8750/...` 二进制 + `WHENCE` 两段），**不要**把 m4/conf 塞进 linux-firmware。
3. `scripts/send-approval.sh --request` → 审批 → 发 `linux-firmware@kernel.org`（**本 lane 未做**）。
4. 打包面另算：`archive/20261219-reports-old/hw-capability-firmware-20261127.md` §3.7 记的「包内旧版 16860 B / sha `3bd05394…`」
   需 re-stage（不属本目录）。
5. 板级 DTS 侧无改动需求（路径由 card name 决定），但若将来改 `model` / `driver_name`，**必须同步改 WHENCE 的 Link 名**。
