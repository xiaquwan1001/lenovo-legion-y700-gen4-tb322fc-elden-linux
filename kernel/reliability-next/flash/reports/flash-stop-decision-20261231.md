# 闪光灯首次开启失败后的关断重试（2026-12-31 UTC）

**双失败后自主重试：原驱动 0/24，候选 24/24。** 这是同一个下游驱动 blob 的主机故障注入，不是 24 次点灯。两版在首次回滚后都有 6/24 组模拟通道位非零；差别在于总线恢复后是否还有人清它。保留 [#13](../../../thermal/patches/daily-elden-20261230T044140Z/H05/0005-qcom-flash-limits.patch) 与 [#18](../../../thermal/patches/daily-elden-20261230T044140Z/H05/0010-flash-ntc-guard.patch)，[增量补丁](../patches/0001-qcom-flash-retry-stop.patch)单列，不改冻结 RUN。候选未上机、未部署，真实输出未证实。

## 原因与取舍

[提取器](../scripts/test-stop.py)核对 vk216 `69c52fc03802`、[vk218](../../../build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv) `5cedc06ef711`、窗口试迁 `9766fd32f903` 的 `drivers/leds/flash/leds-qcom-flash.c` 均为 `d8bd7ff1e89b03f24aa43688e4a957200482a108`。只编译一次共同原件和一次打补丁后的 `6dc6cd669fb8adf166bf1db3925ec78661b55e01`，不按三份独立样本计。

- 原件 `qcom_flash_apply` 先记预算，再开模块、写通道。`set_flash_strobe` 仅在写成功后设置 `enabled`。开通道返回 `-ETIMEDOUT`、回滚清通道再返回 `-EREMOTEIO` 时，入口保留首错，但 `enabled=false`，没有软件计时器；即使有 NTC，`qcom_flash_disable` 也不排重试。`strobe_get` 仍报关。反例不依赖温度越阈。
- 候选不以写错误推断开或关。按本灯是否有预算或未完成的关断决定是否保留工作；有预算时清通道后另读 `REG_CHAN_EN`，仅比本灯掩码 `0x9`。读错或任一位仍置位则保留预算。确认清零才退一次，随后模块或 LMH 出错继续重试，不再减账。重试期间 `strobe_get` 返回 `-EIO`，LED sysfs 和 V4L2 的调用方均检查负返回值。
- 复用定时工作，有无 NTC 都初始化；无 NTC 正常开灯不轮询。重试优先于测温；用 `queue_delayed_work` 保留已有排期，避免重复请求一直推迟首次重试。新请求仍须先成功清旧状态，旧工作拿锁后重新检查。继续使用原 `HZ` 周期，不给最大关断延迟作保证。

## 主机对照

[串行夹具](../scripts/stop.c)执行实际三入口、NTC 检查、开关、工作初始化分支、软件超时和预算退还代码。桩替代 regmap、IIO、电池上限、时钟、互斥和调度；模拟的是寄存器接口的返回和可见位，不是 SPMI 总线事务或电气输出。以下分子均指安排重试并在撤销故障后完成清理。

| 注入 | 原件 | 候选 | 核对点 |
|---|---:|---:|---|
| 首次开与回滚均报错 | 0/24 | 24/24 | torch、软件闪光、外触发 × 有无 NTC × 两次写各自是否生效。开生效而清未生效共 6 组；再失败一轮，随后恢复，全程没有用户重发。 |
| 已开启后 OFF 报错 | 3/6 | 6/6 | 原件仅有 NTC 时会重试；软件计时已撤。 |
| 清写返回成功，但位 3 未清或读报错 | 0/6 | 6/6 | 原件不读回；候选返回 `-EIO` 或 `-ENXIO`，保留 200000 µA 持续灯或 1000000 µA 闪光预算。 |
| 清通道后的模块、LMH 或两者报错 | 0/3 | 3/3 | 另一次失败与恢复后，累计值不下溢，模块掩码和 LMH 状态一致。 |

另核同控制器另一路仍在闪光时不误关、不退对方预算；125000 锁热、124000 不解锁、123999 解锁；传感器读错、软件超时、重入、旧工作晚到。6 个临时变体均触发断言：按 enabled 判重试、忽略残位、误核全控制器、重复推迟排期、漏掉尾部连续失败、旧工作误关新灯。原 [P2-F 整数模型](../../../upstream/reports/artifacts/vk216-p12-20261231/p2-f/check.py.txt)与[存档输出](../../../upstream/reports/artifacts/vk216-p12-20261231/p2-f/result.txt)仍逐字节相同。

## 本机与候选不能混用

16:02 UTC，[只读样本](artifacts/flash-stop-20261231/vk189.tsv)为 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`，按[版本账](../../../build/versions/vk-registry.tsv#L322)对应 vk212。原始文件名取自 LOCALVERSION，不作为构建号。先核 [B01](../../../build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv) 原 Image、slim 与 DTB 摘要，[QEMU 全链](../../../../device/scripts/qemu-full-chain-smoke.sh) 12 秒 4/4，仅验证原 Image 启动，不含新对象。持 elden 独占租约和桥锁，`device-ctl who` 前后 Linux `_b`；`put` 校验[采集脚本](../scripts/read-flash.sh)后在独立临时目录用 sh 运行，删除脚本和目录并核不存在。采样前后同 boot、pstore 空、brightness 和 flash_strobe 均 0，最后租约 free。没有写 sysfs、点灯、重启或改槽。

| 核对 | vk212 在机 | vk218 原 DTB |
|---|---|---|
| 源与上限 | `white:flash` 绑定 `leds-qcom-flash`；源 1、4；DT 持续/闪光 1/2 A，最长 1280 ms | 相同 DT 数值，非实测电流 |
| 外置 NTC | 控制器无 `io-channels` 和 `io-channel-names`，ADC 节点存在但只有 channel@0、@1、@3；无对应热区 | ADC phandle `0xfd`，`channel@145/reg=325`，灯控 `flash-ntc` 与热区 `thermal-sensors` 同指 `(253, 325)` |

[绑定检查](../scripts/check-ntc.py)只判本板预期连接，vk212 样本应返回 1。用临时副本验证：禁用 ADC、错通道、错热区引用、多名称、缺属性、错灯源 6/6 拒绝；合成正样本 1/1、忙灯或字段错配等负样本 9/9 拒绝。**不能用 vk212 的灯设备存在证明外置保护生效，也不能从 DT 缺项推断板上没装热敏电阻。** 同通道两消费者不互证标定。

## 复跑与边界

```sh
s=kernel/reliability-next/flash
python3 -B "$s/scripts/test-stop.py"
python3 -B "$s/scripts/test-stop.py" --cc clang --sanitize
b=kernel/build/reports/artifacts/daily-elden-20261231T090126Z/B01/identity.tsv
python3 -B "$s/scripts/check-ntc.py" --dtb "$(awk '$1=="DT"{print $2}' "$b")"
python3 -B "$s/scripts/check-ntc.py" --snapshot "$s/reports/artifacts/flash-stop-20261231/vk189.tsv"  # 预期 rc=1
```

提取器可传 `--daily`、`--window` 指定含固定对象的本地 Git 仓库，不切工作树。宿主 GCC 15.2 默认无优化；初试 `-O2 -Werror` 在原件 `get_allowed_flash_current` 的 `therm_ma` 报 maybe-uninitialized，未改提取代码或压警告，另以 Clang 21.1 `-O2` ASan/UBSan 复跑两版。重入用例初版沿用上例故障计数，误击预清；拆开初始化后以开写次数反查注入点。

独立 vk218 [租约树](../../../build/scripts/tree-lease.sh)复制[冻结配置](../../../build/reports/artifacts/daily-elden-20261231T090126Z/B01/final.config.txt)，严格构建槽 `JOBS=6`，仅经 [build-kernel.sh](../../../build/scripts/build-kernel.sh) 运行 `olddefconfig` 和补丁前后 `drivers/leds/flash/leds-qcom-flash.o`。配置不变，AArch64 GCC 15.2 两个对象 SHA-256 分别为 `6b016f82eb4ea70f898a8cbf7d16546ffd22ad2ac8eaf1f6b3ccafadd43e5e11`、`8a58927c7917e7d98e04c1ad1bd5f2474942115b508ab15cf17085e6f3c77954`。原树 `git diff --check`、补丁正反应用、`checkpatch.pl --no-tree --no-signoff` 0 错 0 警告。仅本地下游备料，不签署、不外发。[窗口主线源码](https://github.com/torvalds/linux/blob/f69035c81d74357401522b7e4275fa6d7f482a85/drivers/leds/flash/leds-qcom-flash.c#L477-L497)没有该组预算与回滚工作，不能原样投稿。

**未解**：永久总线错误、解绑时 devres 取消工作、系统停机，以及读到通道清零与物理熄灯的关系。下步先核 PMIC 读回语义和卸载顺序，在有独立断电和测光条件的台架验证；不在无人值守平板上注入写失败。温标、OTST、电池模型、阈值和日用准入均未改。
