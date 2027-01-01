# AW99706：在 v2 原线程建议保留读 ID 的 errno（2026-12-31）

**4 个版本 × 6 条路径 = 24/24 组主机断言通过。** [上游 v2 3/6](https://patchwork.kernel.org/project/dri-devel/patch/20261205005118.884885-4-lukapanio@gmail.com/)已有先使能再读 ID、失败撤销 HWEN。读失败的负 errno 仍被折成 -ENODEV。2027-01-01 本人已在[原线程](https://lore.kernel.org/dri-devel/20270101101134.2728054-1-xiaqinghuan@mail.ustc.edu.cn/)建议保留读错误，[5/5 份列表原文与定稿相符](../drafts/reply-aw99706-v2-id-20270101/SENT.md)。不另投同一时序修正，不整撤日用 #14。未上机、未部署。

## 查重与证据

- 本地只有[历史摘要](../../../upstream/reports/artifacts/vk216-align-20261231/manifest.tsv#L72)及[先前评审](../../../upstream/reports/vk216-align-20261231.md#L50)，不能据此重建作者原文。子任务完成 T/D/B1 的夹具后退出。父会话核实进程退出，重新从 [Patchwork API](https://patchwork.kernel.org/api/1.2/patches/15067642/) 取得 3/6，原始 UTF-8 diff SHA-256 `7f86f7a0147d084f1e0aa6f68fb88a07be967ab46532949746204e168a6f1252` 与冻结清单一致，未纳入本仓副本。按 [dri-devel、aw99706、12 月 1 日起](https://patchwork.kernel.org/api/1.2/patches/?project=dri-devel&q=aw99706&since=2026-12-01T00:00:00) 返回 6 项，3/6 为 new，独立 comments 接口 0 项。[4/6](https://patchwork.kernel.org/api/1.2/patches/15067613/)改比对 `aw->chip->id`，[6/6](https://patchwork.kernel.org/api/1.2/patches/15067637/)仍有该比对。这是 12 月 31 日的单项目快照，不代表最新维护者树。
- 1 月 1 日 10:01 UTC 投前重查：[原线程](https://lore.kernel.org/all/20261205005118.884885-4-lukapanio@gmail.com/t.mbox.gz)共 24 个 MID，未见相同建议；dri-devel 和 linux-fbdev 自 12 月 1 日起按芯片名检索未见后继版。[回信定稿](../drafts/aw99706-v2-id-reply.txt)区分旧行为和 v2 新增的清理路径，只询问错误处理，不替补丁背书。
- [目标](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/video/backlight/aw99706.c#L359-L367)中 `aw99706_chip_id_read()` 将 `regmap_read()` 的负值直接返回。3/6 仍把一切不等于 7 的结果当未知 ID。例：-EIO（-5）进 `%02x` 是 `fffffffb`，这不是设备返回的 ID。该行为早于 v2。可在 mismatch 之前处理 `ret < 0`，保留原值走 `err_power_off`；非负错误 ID 才用 -ENODEV。不要跳过清理或新增未经测量的等待。

## 复跑

[提取脚本](../scripts/test-aw99706.sh)在临时副本逐一正反 `git apply --check`，三枚补丁各自基于 T，不互相叠加。H05 另与日用文件 cmp，四次核对 blob。[主机桩](../scripts/aw99706-probe.c)提取真实 I²C 读、ID、初始化与 probe，替代 GPIO、寄存器、注册与 devres。首次加入 v2 的编译因桩把未使用的 `dev_err_probe()` 返回值展开成无效表达式而失败；改为真实返回 int 的函数后 `-Werror` 通过。B1 补丁和回复风格门均 GREEN，非投递许可。

从仓根运行（缺第二参数只做 T/D/B1 共 18 组；联网步骤只读公开补丁，需本地 Linux 对象和 cc）：

```bash
set -euo pipefail
g=kernel/mainline-next/display-input
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
curl -fsSL --max-time 20 https://patchwork.kernel.org/api/1.2/patches/15067642/ |
  python3 -Bc 'import json,sys;sys.stdout.write(json.load(sys.stdin)["diff"])' >"$work/v2.diff"
bash "$g/scripts/test-aw99706.sh" kernel/cache/src/elden-75-window "$work/v2.diff"
python3 -B kernel/upstream/scripts/msg-style-check.py --reply "$g/drafts/aw99706-v2-id-reply.txt"
```

| 文件 | 读到 7 | 读到 0 | 读 -EIO / -EPROBE_DEFER | 初始化失败 / 注册失败 | 置位后失败显式拉低 |
|---|---|---|---|---|---|
| T `43f82c83f91a` | 先读后 GPIO | -19 | -19 / -19 | -5 / -12 | 无 |
| [日用 H05](../../../display/patches/daily-elden-20261230T044140Z/H05/0006-backlight-and-clock-phy-bindings.patch) `0e67394fdabe` | 拉高、等 1–2 ms、读 | -19 | -19 / -19 | -5 / -12 | 无 |
| [本地 B1](../../../display/drafts/aw99706-probe-b1-20261231/README.md) `0923bb388b28` | ASIS、置高、读 | -19 | -5 / -517 | -5 / -12 | 受管动作 |
| v2 3/6 `c6b0d0122ad6` | 先低后高、读 | -19 | -19 / -19 | -5 / -12 | err_power_off |

成功路径均返回 0。-EPROBE_DEFER 是注入值，不声称该板的真实 I²C 读会产生它。桩只检查操作次序和返回值；未模拟电源轨、初始高交接、实际拉低、整套 devres 或上电等待。冷启和已亮屏接管需上机，不能以这组结果选择日用时序或声称故障已消失。
