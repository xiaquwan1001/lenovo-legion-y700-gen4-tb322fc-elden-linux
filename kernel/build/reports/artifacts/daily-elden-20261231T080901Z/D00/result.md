# D00 2/4

**生产基线与恢复读回一致；quick 6/2/2，功能清点未执行，候选启动 0 次。** elden-20261231T080901Z · f7551426fd · 08:15:39–08:18:54 UTC。[新 QEMU 10/10](../Q01/matrix.tsv)，[vk218](../B01/identity.tsv) 未上机。不补算、不签收。

- 生产 vk212 [出发](round-1/pre.tsv) ec82888c，slot b、boot_b d7265948、GRUB 06c23a40。009-quick 耗时 94 秒，[从原始 JSON 复算](diagnosis/quick.json)：[截图 0 字节、顶栏两次取帧均失败](diagnosis/quick-failure.txt)，不是取到了错误的颜色。无窗口和非 quick 的 ui-row 跳过。先前同一次启动的[行探针对照](../../../../../../phosh/gtk/gtk-10837/reports/gtk4-row-stop-20261231.md)已熄屏；失败时未同步测 DPMS，直接因果未证实。预检 hapticd 缺件 auto-restart 203 与原基线一致。
- [执行](round-1/events.tsv) rc=1、restore=0，普通重启到[生产](round-1/post.tsv) ff0c43e8，[复核 27 对输出](recovery.txt)，身份、槽、全分区和 GRUB 摘要不变，failed=0、蓝牙上电、[屏幕](round-1/screen.txt) Off/4。未进 bootloader、未部署。
- **分开记两次生产启动**：ec82888c 的内核 journal 无 vblank timeout。ff0c43e8 在启动后 22.316/22.380 秒出现[两对 vblank timeout 和 -110](diagnosis/production-vblank.txt)，早于 44.857 秒 phoc 关屏。两次均有 4 条早期 DSI PLL lock failed。恢复后的首次诊断在读到这两条超时时即停，未发输入；恢复读回首试 journalctl 传带连字符的 boot_id 出错，改成 32 位后[复核](diagnosis/restore.txt)。不是候选错误，不能倒推到前一启动。
- 08:22:54–08:23:10 UTC，另开生产核[同启动熄屏/唤醒对照](diagnosis/dpms.txt)，只计新增故障，不用于放行。两次 Off/4 取帧均 0 字节（rc=1/124），[按放 Shift 再复采](diagnosis/frame.sh.txt)均为 On/0，65384/67717 字节。只测返回码和大小。四份故障行与原始 4 行逐字相等，无新增；两次清场后 Off/4，最终 elden free=1。[原始摘要](diagnosis/private.sha256)相对本批私有 D00。现有 grab 先等 grim 返回才会走移动唤醒，外层 30 秒超时可能先到；下次独立基线在同一租约内先验证出帧，不修改 quick 或候选门槛。
