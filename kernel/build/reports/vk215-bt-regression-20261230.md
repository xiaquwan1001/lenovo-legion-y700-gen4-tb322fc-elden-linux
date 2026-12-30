# vk215 蓝牙：固件下载完成，BlueZ 无控制器（2026-12-30）

**3/3 有 QCA setup 完成行；2/2 有效功能采样无默认控制器，另 1 轮探针失败不计。** D00 有控制器且已上电。最强线索是 H08 不再带入本机地址，导致默认 NVM 地址无法替换；候选是否确实进入 `HCI_UNCONFIGURED` **未证实**。两边都没有 `/sys/class/bluetooth/hci0/address`，该路径不是判据。

## 实测与变更来源

- [候选原句](artifacts/vk215-nowdt-ondevice-20261230/candidate-extra.txt#L25-L30)、[各轮](artifacts/vk215-regressions-20261230/rounds.tsv)、[内核 journal 计数](artifacts/vk215-regressions-20261230/journal.tsv)、[D00](artifacts/vk215-nowdt-ondevice-20261230/baseline-functions.tsv#L48-L49)：第二、三轮 uptime 102 秒，`bluetoothctl show` 的 Controller/Powered 计数均为 0。末轮日志 24.14 秒已完成 QCA UART，蓝牙服务 active，hci0 链接存在，BlueZ 明报 `No default controller available`。不等于没有串口或缺固件。
- [生产只读复测](artifacts/vk215-regressions-20261230/production.txt)：线上 vk212 的 `bluetoothctl show` 控制器地址反序后，等于实载 DT 的 6 字节，也等于生产 DTB；与 `brhbtnv20.bin` 首个 type 2 段的 BD_ADDR tag（id 2）不同。`btmgmt --index 0 config` 有 `supported options: public-address`，`missing options:` 空。该工具即使对正常机也输出 Unconfigured 标题，应看 **missing** 字段，不能只 grep 标题。生产 `hci0` 同样没有 address 文件，B01 `net/bluetooth/hci_sysfs.c:120` 的 host 属性组仅列 reset。
- 不是 BASE 删除，也不是 H04 直接改 DTS。`38d060ca7752` 的精简 elden DTS 尚无 UART14 蓝牙块。[旧重放 0001](../../dts/patches/replay-20261210-74/0001-elden-0001-13-arch-arm64-DTS-defconfig-compatible-bi.patch#L3132) 有硬编码属性，其值与生产 DTB 一致，**不能证明出厂唯一性**。[H04 无线驱动](../../wifi-bt/patches/daily-elden-20261230T044140Z/H04/0001-wcn7861-peach.patch) 适配 WCN7861；[H08 板级补丁](../../dts/patches/daily-elden-20261230T044140Z/H08/0001-elden-board-dts-integration.patch#L3146) 重建节点时有意不复制个人地址，B5 甚至要求缺失。仓库 `cd3d069ed7`，B01 `e0b91505a034`。[属性 diff](artifacts/daily-elden-20261230T044140Z/H08/dt-vs-prod.tsv) 还包括兼容串加 `qcom,wcn7850-bt` fallback，第一项仍是 7861。固件仍是 `brhbtnv20.bin`、`brhbtfw20.tlv`。没有只改地址的启动对照。

## 为什么 setup 之后仍可能不可用

1. `Documentation/devicetree/bindings/net/bluetooth/qcom,wcn7850-bt.yaml:78–95` 引用 `bluetooth-controller.yaml:18–25`，支持可选的、唯一分配的 6 字节小端 `local-bd-address`；不是 dtschema 禁用此属性。缺失不一定失败，取决于控制器是否已有独立有效地址。
2. `drivers/bluetooth/btqca.c:365–416,720–750,1044–1049` 记录 NVM 默认值，若尚无 public_addr，读控制器地址；与默认值相等才设 `HCI_QUIRK_USE_BDADDR_PROPERTY`。随后就能打印 setup 完成，不表示地址已写入。该检查 BASE 已有。`hci_qca.c:2507–2511` 给 7861 安装 `qca_set_bdaddr`。
3. `net/bluetooth/hci_sync.c:4158–4179,5978–6016` 随后才按 quirk 读父设备属性、拒绝缺失或全零值并尝试写入；地址仍无效会置 `HCI_UNCONFIGURED`。`mgmt.c:470–579,623–677` 区分正常与未配置索引，支持查询缺少的 public-address。只看到默认控制器不存在，不能排除别的 HCI 初始化失败或 BlueZ 问题。

## 下一步：先证实，再补地址来源

- 下次诊断保持相同 nowdt 环境，在服务稳定后采集 `btmgmt --index 0 config` 的 missing options、`bluetoothctl show` 的 Controller/Powered 布尔值和 HCI 错误；D00/D01 用[只读探针](../scripts/check-elden-daily-runtime.sh)，[生产实跑](artifacts/vk215-regressions-20261230/runtime-baseline.txt) rc=0，[六组主机模拟](artifacts/vk215-regressions-20261230/runtime-fixtures.txt)覆盖成功、缺地址、未上电、缺核、驱动不匹配及驱动文件缺失。若 missing 不含 public-address，优先查其他 HCI 或服务错误，不据此改地址。
- 仅当确认缺 public-address，且有**同一台设备核准的唯一地址**时，在独立诊断窗用 BlueZ 管理接口 `Set Public Address` 为未上电控制器配置，核 missing 清空、BlueZ 可上电、地址与批准值一致。`mgmt.c:8652–8703` 会拒绝已上电、全零和不支持写入的情形。需重启复测，不能将一次用户态恢复当持久修复。本次没有发出设置命令。
- 长期优先让板级固件按设备在运行时填属性，或由设备本地服务从已核实的私有配置经管理接口配置；先验证实际引导链有该来源并可在每次启动复现。现有 QCA/HCI 路径不会自动消费任意 NVMEM/EFI 或板号。**不提供共享硬编码补丁**，不复用旧补丁地址、不伪造地址、不去掉默认地址检测。共享 H08 保留 no-copy 检查并要求另证地址供应。最终 D04 仍须配对、重连和真实数据收发。

仓根复核（不打印地址）：

```bash
T=kernel/cache/trees/active/daily-elden-20261230T044140Z-B01
D=device/out/daily-elden-20261230T044140Z-hw/parent
Q=arch/arm64/boot/dts/qcom
B=/soc@0/geniqup@8c0000/serial@898000/bluetooth
for f in "$D/diag/prod-elden.dtb" "$T/$Q/sm8750-lenovo-elden.dtb"; do
  fdtget -t s "$f" "$B" compatible
  fdtget -p "$f" "$B" | awk '$0=="local-bd-address"{n++} END{print "has_address=" n+0}'
done
rg '^bt[.]' "$D"/nowdt-test/{attempt2,candidate}/functions.tsv
git -C "$T" diff 38d060ca7 HEAD -- drivers/bluetooth/btqca.c | rg '^[+-].*(bdaddr|USE_BDADDR)' || :
```
