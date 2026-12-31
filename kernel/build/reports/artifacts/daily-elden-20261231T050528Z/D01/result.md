# D01 2/3

**蓝牙健康 3/3、两轮 UART setup 共 6/6，PERI 超时 0；第 3 轮 GTK 预热成功，目标行没有检测到悬停。** elden-20261231T050528Z，构建仓库 a5148e0bf9，05:29:55–05:52:09 UTC。执行器 rc=1，恢复 0。D01 未签收，不补跑，不常驻。

- [身份](../B01/identity.tsv) vk218 5cedc06ef711，boot 434f45be025c；[十臂 QEMU](../Q01/matrix.tsv) 仅 virt。[生产基线](../D00/result.md) 另测。沿用上一窗口夹具，更新 UTS 和临时文件名，不改 45 秒等待。仅首轮新目录预部署，[3 × 1522](deploy.tsv) 路径、摘要、vermagic 和依赖逐件复核，每轮 1360 个引用均可解。
- [轮次](rounds.tsv)：从生产 b 槽经 ABL 临时启动，0173bb41、639f4b36、0725a3c5 均 22 秒到 SSH，61/181 秒 /init、桌面、音频和 render 正常，failed=0、[故障词](dmesg.tsv) 0。[服务](services.tsv) 和 [第三轮健康](round-3/candidate/health.txt)：SCMI 两簇、逐机地址匹配、蓝牙上电、FastRPC 监听 1 拒绝 0；不是配对验收。[蓝牙独立分析](../../../../../wifi-bt/reports/vk218-bt-peri-20261231.md)。
- [三段显示跟踪](trace.tsv) 单触发 1526+1546+1456=4528，双触发 0、等待 18106 次、错误 0，未见 vblank 超时。约 52 秒的跟踪不覆盖 180 秒以后的 UI 操作。quick 8/0/2、8/0/2、9/0/1；前两次无窗口，ui-row 不属 quick。
- [第三轮 --ui 9/1/0](round-3/ui-failure.txt)：[探针](../../../../../../phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh)（`675ccff018`，SHA-256 `0e507e0039368912dbe0efcf5c689e87360c3f149df1d82f5b0e1243f26b057b`） 预热 y=250 一次修正成功，prime_rc=0；蓝牙行 index=2、y=510，40 次修正后 hovered_y=none、target=fail:no_hover、dev_rc=1，未到目标点击。失败在复制 focus 之前；当时外层仍取图， 报 t1-focus.png 缺失，lock_rc=7 不是未拿锁。[私有日志摘要](round-3/ui-private.sha256)。未读图；指针未到位或悬停识别失败未证实。下次应逐步记录位置与识别结果，设备明确失败时不要用缺图盖掉退出码。
- [第三轮退出记录](round-3/events.tsv) 最后一轮 045-ui 失败，正常重启回 [ec82888c](round-3/post.tsv)，生产 UTS、b、boot_b d7265948、GRUB 06c23a40 不变。三次均撤销临时件、Off/4；[recover 复核](round-3/recovery.rdtP3DikFT/cleanup.tsv) failed=0、临时件无残留，生产 hapticd 缺件 203 仍在。全量新模块目录保留，未刷分区。最终租约 free=1。执行器在 UI 非零退出时未生成 ui.json，轮次表的 9/1/0 从 `045-ui.out` 复算，未改签收。复核 197 对 stdout/stderr：仓根运行 [recheck.py.txt](recheck.py.txt)（python3 -B，需同机私有原件）。
