# H2-C1 A4.7：健康对照的跨通道离线复核（2027-01-01）

**旧判据误收 16/16 个单项变异，新判据拒绝 16/16；两份未改动的 C1 健康记录 2/2 可回放。UFS2 合成配对 1 对，真机对照 0/2，未上机、未部署。** 这是采集结果的检查器，不是上机编排器。即使导出一致也返回 `VETO`（rc=1）。H2-C1 根因未证实。

## 先复核已有健康轮

[第一轮窗口](../../../usb/reports/artifacts/dwc3-v19-h2-c1-a1-20261230/wlan-control/window.txt)与[第二轮窗口](../../../usb/reports/artifacts/dwc3-v19-h2-c1-a1-stacks-20261230/control/window.txt)属于旧核，不是新 UFS2 对照。两次均依次 observe → normal1 → high1，再经 WLAN 请求普通重启。USB devnum 各为 37→38→39 和 42→43→44；两次 NCM 返回分别报 40、38 s。旧窗口不记录请求起点的单调时间，不能推出从发送开始的精确耗时。

[旧版回放的缺口](../../../usb/pitfalls/sessions/962-h2-control-receipts.md)：单独核对一次探针结果、一次关机回执，不能保证它们来自同一过程。[C1 检查器](../../../usb/scripts/hs-mux-h2-c1-check.py)现在交叉核对：

- 生产和 RAM 的 OOB 宿主接口、目标 wlan0、NCM 驱动与 USB 端口，RAM 的单伙伴、GPIO29、devfreq 隔离和 lockdep 配置。各段初始及结束均须 debug_locks=1。
- 逐段联验 host、设备记录、WLAN 见证、trace 标记和窗口顺序；normal/high 必须正常 release、回到同代 idle、解除 rollback，且下一段接续同一个 devnum。沿用[探针回放](../../../usb/scripts/hs-mux-h2-lab-check.py)的 RS/HLT、事件数及返回值判据，不把 fenced 时的全程 RS=0 要求用在正常 release 上。
- 每段按自身临时目录名绑定探针组，归一化组名后固定 34 项定义，核对 8 个 CPU 的统计项和脚本摘要的一致性。保留既有 vblank 诊断和 ep3in -EINVAL 计数；健康对照不是无告警声明。缺失、额外枚举或无法归属的记录不能计入对照，不自动重试。

## UFS2 的拟议导出

[离线检查器](../../../usb/scripts/h2_ufs_healthy.py)从 Git 的 [A4.4 清单](artifacts/h2-c1-a44-ufs2-20270101/bundle.sha256) 和[外部钉点](../../../usb/scripts/h2_ufs_bundle.py)取 UTS、Image、C0/C1、模块清单和见证摘要。核对两轮各自实测 cmdline 的形式和相同平台尾，C1 只多一个 ignore-serial 参数；C0 的末次生产 boot 是 C1 起点，两个回滚计划必须不同，同盘几何、双表、原分区与原首块摘要相同。排除 A4.1 已知身份、两份旧健康轮 RAM 和 A4.3/5/6 已记录的虚拟机身份，共 109 个不同值。不是对所有历史启动的穷举。

每臂以 [A4.1](../../../usb/reports/dwc3-v19-h2-c1-a4-preflight-20261231.md) 的文件为基础，另附生产及 RAM 门记录、三段探针目录、首扇区 ARM/LINE 原帧、GO、单调时钟回执、屏幕读回。窗口是拟议的**有序、逐行**导出，不是现有脚本的任意 stdout。先完成健康 release，才看 ARM、独立 trace 与采样器就绪、双通道复核、唯一 WLAN 请求和 GO；请求前起算，宿主接收 GO 后须在 190 s 内看到新生产 UUID。设备侧只在同一单调时钟内比较探针末标记、独立 trace、Plymouth 和关机里程碑，保留 SIGTERM 截止，不与 printk 对时。最后核对 LINE、恢复回执、两份观察器读回、生产链路、清理、Off/4 与锁释放记录。

[临时夹具](../../../usb/scripts/h2_ufs_healthy_test.py)只借旧记录的探针形状，把测试 UUID、UTS、时钟、服务和帧放在临时目录，**不归档为实测**。覆盖跨轮帧与 GO、时钟串轮、190 s + 1 ns、重复请求、漏采、错锁、错清理、串用旧核或 C0、缺件及软链。首轮误以为屏幕文件只有一组 Off/4；[原记录](../../../usb/reports/artifacts/dwc3-v19-h2-c1-a1-20261230/wlan-control/restore/screen-teardown-h2.txt)分快照和 teardown，现在分别检查两段并拒绝冲突。

## 复跑与限制

仓根执行，42 组（7 + 11 + 12 + 4 + 8）；旧五轮复核仍为 F0 自动 0/2、F1 2/2、nosplash 1/1，5/5 缺原行。未启动新 QEMU，未访问设备。

```sh
set -eu
s=kernel/usb/scripts
for f in h2_ufs_healthy_test hs-mux-h2-c1-test hs-mux-h2-a3-replay-test hs-mux-h2-a3-boot-test hs-mux-h2-a4-preflight-test; do
    python3 -B "$s/$f.py"
done
python3 -B "$s/hs-mux-h2-a3-replay.py"
a=kernel/usb/reports/artifacts
python3 -B "$s/hs-mux-h2-c1-check.py" --wlan-control \
    "$a/dwc3-v19-h2-c1-a1-20261230/wlan-control" "$a/dwc3-v19-h2-c1-a1-stacks-20261230/control"
```

对照误收：将 [C1 测试](../../../usb/scripts/hs-mux-h2-c1-test.py)单独复制到基线提交 `ec21d92a8f` 导出的相同位置，运行 `python3 -B kernel/usb/scripts/hs-mux-h2-c1-test.py Replay.test_inconsistent_control_channels`，旧版 16 次 `ValueError not raised`，新版全部拒绝。新检查器的 CLI 只读 `C0/`、`C1/`，导出缺失与合成正例均须以 rc=1 退出，测试分别核对原因。原 A4.1 默认否决不变。

**未覆盖**：文本不能证明服务或物理接线真实存在，GO 与计时仍需真实采集；模块清理、桥锁和备份回执也不代替现场核验或私有原件。[A4.6](h2-c1-ufs-recovery-20270101.md)仅为合成盘。仍缺 UFS2 专用单轮采集及失败隔离编排、同机全备与恢复演练、独立救援和逐轮授权。不得用旧脚本串联两套重启路径，不执行 A4.C、A4.F 或 timeout1。
