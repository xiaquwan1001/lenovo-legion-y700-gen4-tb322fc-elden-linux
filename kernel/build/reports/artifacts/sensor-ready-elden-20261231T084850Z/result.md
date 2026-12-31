# 生产核 FastRPC 访问条件 2/2

**两次普通重启各采两次，权限拒绝、服务自动重启、失败单元均 0；第二次实际等了 1 秒。** fa4b812b75 · 2026-12-31 08:51:28–08:59:24 UTC。单设备 critical，独立对照，不补算[上一窗口 D00 3/4](../daily-elden-20261231T082443Z/D00/result.md)。生产 vk212，未进 bootloader，未改分区。开窗前宿主重新跑冻结 vk218 Image + SLIM 的 QEMU 全链 4/4 和[私有 PTY 桩](pty.tsv) 8/8；QEMU 不判真机 udev、ADSP。

- [出发](../daily-elden-20261231T082443Z/D00/round-1/post.tsv) f7f2638e 的日志仍有先前 1 次权限拒绝；服务是独立恢复后存活的监听者。仅在原服务和启动脚本摘要一致且无同名配置时，临时加[启动条件](../../../../../distro/packaging/elden-userland/extra/etc/systemd/system/elden-sensorspd.service.d/20-node-ready.conf)和[检查脚本](../../../../../distro/packaging/elden-userland/extra/usr/local/sbin/elden-sensorspd-ready)。不改权限、不重启已连接的监听者。
- [两次独立普通启动](samples.tsv) fa440373、a18d819b，SSH 分别 67、63 秒。第一轮 9.893 秒记录可用、等待 0 秒；第二轮 9.973 秒开始，11.038 秒记录可用、等待 1 秒。只证明一次检查时字符节点或读写条件未满足，不能区分节点缺失与权限时序。61/181 秒各查 1 个监听进程、蓝牙上电；两轮各有 4 条生产 DSI PLL failed，未见 vblank timeout。非传感器功能或长期稳定性验收。
- [撤销](events.tsv)前核验本窗标记、文件类型、权限和内容；删除条件和 helper，daemon-reload 后 DropInPaths 和 ExecCondition 为空。189 秒复查同一 PID、failed=0、屏幕 Off/4、租约 free=1。每次核对生产 UTS、b、boot_b、GRUB 和根设备。临时验证，未常驻。仓根 python3 -B 运行[复核脚本](check.py.txt)，[摘要](private.sha256)相对本批 device/out 同名目录；只用原始文本。
