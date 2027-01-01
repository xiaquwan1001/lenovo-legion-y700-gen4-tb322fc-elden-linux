# B1-A · AW99706：在首个 ID 读之前使能 HWEN（2026-12-31 UTC）

**1 枚离线对照稿，1 个文件，+22/−7；未上机、未部署。** [英文说明及补丁](0001-backlight-aw99706-assert-hwen-before-reading-chip-id.patch)只改 `drivers/video/backlight/aw99706.c`。HWEN 低时是否真的读不到 ID、是否需要等待均未证实。[上游 v2 3/6 与本稿的对照](../../../mainline-next/display-input/reports/aw99706-probe-decision-20261231.md)表明对方已有先使能再读 ID 和失败关断。本人仅[回信建议保留读 errno](https://lore.kernel.org/dri-devel/20270101101134.2728054-1-xiaqinghuan@mail.ustc.edu.cn/)，**不投 B1，不撤日用件。**

## 基线与查重

- 锁定[目标树](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/video/backlight/aw99706.c#L359-L432) `f69035c81d74357401522b7e4275fa6d7f482a85`，不取 HEAD。`v7.4`（`87b69755cfd3`）、`8e6c3adc3a61` 与目标的驱动 blob 同为 `43f82c83f91a3a72f50eff3fb011a8055ec25bed`，都先读 ID。只读源库 `kernel/cache/src/elden-75-window` 的 `git show --pretty=raw` 列出目标双亲 `e182ec016094`、`2a76ad66546f`，但两对象均不可读，`git show -s --format=%p` 为空。浅历史不能判定引入提交，不把窗口合并当 `Fixes:`。
- 日用 `69c52fc0380212b626d5ee5d3fe4b1ee96a75790` 的该文件 blob 为 `0e67394fdabe54f81ad4ebef3515c4f830574c72`。从目标到日用的 `git diff --full-index` 与 [H05 第 36 行起](../../patches/daily-elden-20261230T044140Z/H05/0006-backlight-and-clock-phy-bindings.patch#L36)逐字节一致：改成 `GPIOD_OUT_HIGH` 再等 1–2 ms，仍把读错误报成未知 ID，也没有显式失败关断。新稿针对干净目标，**不叠在 H05 上**。
- 离线按 `aw99706` 查本地[投稿记录](../../../upstream/versions/send-log.tsv)、[排期](../../../upstream/versions/send-schedule.tsv)、[线程关注表](../../../upstream/versions/lore-watch.tsv)、上游报告及显示草稿，未见同修。旧[板件评审](../../../../device/archive/20261219-reports-old/upstream-hits-review-20261012.md#L83)仅涉及 `enable-gpios` 拼写，非驱动顺序。此为离线初查，未覆盖 lore、Patchwork 或维护者树。

## 为什么这样改

1. 原 `probe()` 在 L392 读 `0x11`，到 L399 才以逻辑 0 申请 GPIO，L286 的 `hw_init()` 再置 1。[绑定](https://github.com/torvalds/linux/blob/f69035c81d74/Documentation/devicetree/bindings/leds/backlight/awinic,aw99706.yaml)要求 `enable-gpios`，但只描述 HWEN 控背光，**未规定它门控 I²C**。保持必需 GPIO，不改成 `_optional()`。日用 `sm8750-lenovo-elden.dts` 用 TLMM 88、active-high，默认 pinctrl 只设复用、驱动强度和 `bias-disable`，不能推断初始电平。目标板文件没有此节点。
2. 先 `GPIOD_ASIS` 取得受管描述符，再 `gpiod_direction_output(..., 1)` 按极性设置初值，不主动插入低脉冲。[目标 gpiolib-devres](https://github.com/torvalds/linux/blob/f69035c81d74/drivers/gpio/gpiolib-devres.c#L90-L123)先配置引脚才登记释放动作，直接 `GPIOD_OUT_HIGH` 在登记失败时只能 `gpiod_put()`，不保证撤销使能。分两步避免在描述符受管前主动置位。申请失败（含 `-EPROBE_DEFER`）或设方向失败均在读 ID 前返回。
3. 置位后用 `devm_add_action_or_reset()`：登记失败立即撤销，读失败（保留负 errno，包括 defer）、错 ID（非负且非 `0x07` 才转 `-ENODEV`）、初始化或注册失败都走[逆序释放](https://github.com/torvalds/linux/blob/f69035c81d74/drivers/base/devres.c#L540-L548)，先请求拉回逻辑 0，再释放 GPIO。正常解绑仍先清亮度、等 50 ms；关 HWEN 从 `.remove()` 末尾移到受管背光注销之后，只执行一次。GPIO 写失败时不能保证实际电平，且失败清理是关断，不是恢复固件原值。保留 `hw_init()` 的重复置 1 以不改 resume 路径。
4. 目标 `hw_init()` 置位后直接访问寄存器，50 ms 仅用于关断，不能推算启动时间。未找到芯片时序规格或仅改变等待的冷启数据；[旧记录](../../../../device/archive/20261219-reports-old/driver-gap-device-audit-20261127.md#L66)只证实当时绑定。故不新增睡眠，也不声称零等待足够。固件已使能时去掉原低脉冲可能保留旧寄存器状态，须检查亮度与闪屏。

## 主机检查

仅从目标 `git archive` 抽出驱动与 `scripts/checkpatch.pl` 及其三份词表。在临时空仓仅暂存原驱动作对照，不提交。补丁 SHA-256 `d2d9dafecb81b5a462acd93577302cc97c8877ecfe5a205b356699bd6fcd165e`。

| 检查 | 结果 |
|---|---|
| `git apply --check` → `git apply` → `git diff --check` → `git apply --reverse --check` | 均 rc=0；应用后 blob `0923bb388b2839792cfae8557faec7f2cbe4eb36`，与拟稿副本 `cmp` 一致 |
| 文本断言 | 10 个操作顺序、probe 无 sleep、仅一处撤 HWEN、remove 保留 50 ms、共享初始化与 PM 代码未改；非运行验证 |
| `scripts/checkpatch.pl --no-tree --strict` | rc=1，仅 `Missing Signed-off-by`；无代签、无作者头。追加 `--no-signoff` 后 rc=0，54 行，0 errors / 0 warnings / 0 checks |
| [正文风格门](../../../upstream/scripts/msg-style-check.py) | rc=0，GREEN；未编译、未跑 QEMU、未发信 |

## 最小判别对照（需上机）

先过项目 QEMU 对照；QEMU 不能判断 HWEN、供电轨或 I²C 的真实时序。固定同一支持该器件的 DT、其余补丁、固件、配置、供电与探针，三组各至少 3 次完全断电冷启，确认电源轨已掉电，记录进 probe 时 HWEN；初始高、低分开统计，不用暖重启代替。仅目标板原始 DT 无法做此试验。

- A：目标原驱动。B：本稿，无显式等待。C：仅在 B 读 ID 前增加日用 `usleep_range(1000, 2000)`。三组同步记录 HWEN 边沿到首笔 I²C 的实测间隔、地址 `0x76` 对寄存器 `0x11` 的 ACK/原始 errno、ID 和最终绑定；不能只看 A 的 `-ENODEV` 或最终亮屏。
- 初始低时 A 也稳定读到 `0x07`，或只有初始高样本，均不能证明必须先使能。A 失败而 B、C 成功才支持顺序解释；仅 C 成功则补规格或扫时间边界，不能直接定 1 ms。另核初始高交接、灭亮屏、解绑重绑和读失败后的 HWEN；GPIO provider 延迟时应无提前读，重试能重新置位。记录首轮与重试，避免把重试成功当首读成功。
