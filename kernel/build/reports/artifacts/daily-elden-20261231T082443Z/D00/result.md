# D00 3/4

**生产身份、quick、功能清点通过；普通重启后新增 1 个失败单元，恢复预演不通过。** elden-20261231T082443Z · 5b7d972df3 · 08:32:32–08:34:21 UTC。仅生产 vk212，未进 bootloader，未部署模块、未写槽。[H09](../H09/result.md) 53/53、[QEMU](../Q01/matrix.tsv) 10/10；本批 [vk218](../B01/identity.tsv) 未上机，D01 启动 0 次。不签收，不以随后恢复补算；保留[上批 D00 2/4](../../daily-elden-20261231T080901Z/D00/result.md)与[原 D01 2/3](../../daily-elden-20261231T050528Z/D01/result.md)。

### 实测

1. [出发](round-1/pre.tsv) ff0c43e8，生产 UTS 末 g0c176e8fd5eb、b、boot_b d7265948、GRUB 06c23a40、/dev/sda17。[清点基线](baseline.tsv)不是放行文件。充电 100%、29.1°C，无作业、失败单元 0，软恢复入口可用；原 hapticd 缺件 auto-restart 203 仍在。
2. [按放 Shift 后](round-1/baseline/pre-quick.txt) On/0、grim rc=0、67628 字节。[未改动的 quick](round-1/quick.json) 用时 6 秒，8/0/2；截图 67628 字节、顶栏正常，windows 无窗口、ui-row 非 quick，均 SKIP。只验证出帧，不以一次样本断言间歇性故障消失。
3. [双簇 SCMI、蓝牙上电](round-1/baseline/runtime.tsv)；[清点](round-1/baseline/functions.tsv) Adreno 830 / Turnip、165 Hz、声卡、FastRPC 监听 1，权限拒绝及服务重启 0。ff0c43e8 在 22.316/22.380 秒的两对 vblank timeout 与提交 -110 是[上一窗口返回后已记录的同两次](../../daily-elden-20261231T080901Z/D00/diagnosis/production-vblank.txt)，非本次唤醒新增。两次生产启动各有 4 条 DSI PLL lock failed；本次返回的内核 journal 截至复查无 vblank timeout。实体显示、音频、配对和外设功能未证实。
4. [执行记录](round-1/events.tsv) 28 对标准输出/错误摘要逐件相符，主测 rc=0、restore=65。[清理](round-1/baseline/cleanup.tsv)后普通重启到 [f7f2638e](round-1/post.tsv)，身份、槽和摘要均不变，但 systemd 为 degraded。唯一新增单元 elden-sensorspd.service，单元名 SHA-256 与 FAILED 字段相同；未生成 window-baseline.tsv。H09 在检查到差异时已停止，自动熄屏未执行。

### 独立恢复与归因

- 08:36:21–08:36:26 UTC 首次 recover：[读回](diagnosis/observed.txt) 10.112881 秒打开 /dev/fastrpc-adsp 被拒，10.113337 秒退出 4；[生产服务](../../../../../../distro/packaging/elden-userland/files/etc/systemd/system/elden-sensorspd.service)对 4 禁止自动重试。165.61 秒时节点已为 0660 fastrpc:fastrpc、服务用户可读写，监听 0、无自动重启。用原夹具从 On/0 熄至 Off/4；失败仍在，rc=65 保留隔离。
- 08:37:33–08:38:23 UTC 第二次 recover：确认仍是同一启动、原服务及脚本摘要不变、无 drop-in，原日志仅一次打开被拒、无已运行监听者。只对已失败的原服务执行一次 start，不改权限、不 reset-failed、不重启整机。255.28/287.34 秒两次读回同一 PID、监听 1、自动重启 0、无新增拒绝、failed=0、蓝牙上电、Off/4。仍有 10 条找不到配置等文件的记录，不等于传感器功能验收。rc=0，elden free=1。仓根 python3 -B 执行[只读复算](diagnosis/recheck.py.txt)，核[私有摘要](diagnosis/private.sha256)（相对本批私有 D00）和[基线日志](round-1/baseline/private.sha256)，输出 SHA-256 d324f8621190a5e833f2b92afb3d30df5778ff27a6db24cfa5d75fdafb690db8。
- [原启动脚本](../../../../../../distro/packaging/elden-userland/files/usr/local/sbin/elden-sensorspd-start)只等存在，不等可读写。节点 USEC_INITIALIZED=10102597 不是授权完成时刻，具体竞争次序未证实。[主机私有 PTY 对照](diagnosis/sensor-check.sh.txt)以真实脚本、模拟监听程序和虚拟等待执行，[8/8 符合预期](diagnosis/pty.tsv)：无权限和只读两种状态下原入口均调用一次并返回 4；加[现有访问条件](../../../../../../distro/packaging/elden-userland/extra/usr/local/sbin/elden-sensorspd-ready)后等一拍授权再打开，两种均返回 0；一直无权限和缺节点各等 90 拍，返回 255/1，调用 0 次。仅模拟访问，不模拟 DSP。生产设备未部署该条件。下一步先单独验证生产启动的节点授权时序与可逆等待条件，再决定是否重开独立窗口，不调整 D00、D01 门槛。
