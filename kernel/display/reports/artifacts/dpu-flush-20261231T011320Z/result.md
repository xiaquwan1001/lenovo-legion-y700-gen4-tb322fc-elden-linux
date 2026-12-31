# 6 次生产启动、3 个运行窗口：11,693 对共享 CTL 提交，0 次复现 -110

2026-12-31 01:13–01:44 UTC，基点 f073a86687。**vk216 [D01](../../../../build/reports/artifacts/daily-elden-20261231T004626Z/D01/result.md) 仍为 0/3**。本批只在生产核 g0c176e8fd5eb 做独立诊断，未启动候选，没有补跑或降低验收门槛。直接观察到同一 CTL 重复触发和从接口待完成数逐帧增长；与超时的因果关系未证实。

## 先区分三类信号

- [历史同机日志](history.tsv)：干预前 97 个 journal boot 中仅取完整 UTS 精确匹配生产或 vk216 且只有一条 kernel `Linux version` 的 59 个，按 boot_id 去重。内核用 `_SOURCE_MONOTONIC_TIMESTAMP`，无则 journal 接收时间；phoc 用接收时间，单位 µs。只数 `[0,60 s)`，另要求所选事件最末时间 ≥60 s 作覆盖代理（不保证中间无漏记）。生产 **4/47** 启动有 10 条 `400000`，vk216 **1/2** 有 2 条；两组逐条伴随 `wait for commit done returned -110`。另 10 个生产窗口覆盖未证实，其中一个有 2 条，单列不冲入分母。并非独立随机试验，不能推回退率。D00 的 4 条属 **b2f47fad**，不是 D01 出发前的 d6d4a515。vk216 的 58f83111 在 7.759 s phoc 设模后约 5.42 s 报第一条。不是面板首帧就未初始化的 `804208c0` 风暴。6 次新启动 PLL lock failed 各 4 条但无超时，58f83111 有超时却无 PLL 错误，不能把两者等同。
- [实机跟踪](trace.tsv)及[首尾样本](samples.txt)：6 次普通重启，各约 52 秒，trace mono 起点 9.862–10.595 s，均早于 phoc 设模并覆盖至 60 s 后；**并非从零秒开始**。boot4 从一次 wait 中途开始，从接口首笔已是 6。共 8,802 对触发、15,796 次 CRTC vblank 回调、35,199 次物理 wait 返回，0 非零、0 丢记录。统计返回不等同于帧数，MSM 同步提交前后均可等待，且遍历两个物理编码器。ftrace mono 与 dmesg 不按绝对微秒相减。未捕获失败窗口，故障时 VSYNC 是否仍来仍未解。
- 同一 beff2be8 的 3 个运行窗口都由 Off/4 唤起，On/0 实读后再熄屏。idle、单次 15 s weston-simple-egl、24 次 1 s 短进程分别 3、124、2,764 对。单次 EGL 只出现短簇，不能说持续渲染 15 秒。**8 次 underrun 回调**全在请求熄屏后（egl、burst 各 4），非 8 次 commit 超时。短臂出现过 DPU devcoredump，异步读到 ctl_0 +0x18/+0x104 均为 0，非故障瞬时采样，未归因为 DSC。3 个窗口各有一次空的关屏提交，故全表 11,696 个 atomic flush 对应 11,693 对实际触发。没有屏幕观感结论。

## 源码与实测交叉

以下行号据 [vk216 身份](../../../../build/reports/artifacts/daily-elden-20261231T004626Z/B01/identity.tsv) 的 69c52fc03802，路径相对 `drivers/gpu/drm/msm/disp/dpu1`；不是拿候选源码代替生产二进制。生产运行证据为 DPU rev `0xc0000000`、双口 165 Hz、`dsc_set` 参数 1/2、原生 trigger 事件与物理 wait 返回。

1. `catalog/dpu_12_0_sm8750.h:58–129,467` 只有 VIG/DMA，无 SSPP_CURSOR0。`dpu_hw_ctl.c` 的 v1 路径以 DSC_IDX=22 聚合，先写 CTL_DSC_FLUSH (+0x104)，再写 CTL_FLUSH (+0x18)。`dpu_encoder.c:2032–2084,2126` 在 master CTL 准备两路 DSC。`dpu_encoder_phys_vid.c:536–553` 等**整个** CTL_FLUSH 为零 50 ms，`%x` 打印的 `400000` 是 DSC 聚合位，不是时间或光标；没有读取超时瞬间的 DSC 子掩码。
2. `dpu_encoder.c:1261–1264,1649–1673,1796–1825` 在 num_ctl=1 时两个物理编码器共享 CTL；非 slave 条件只挡 frame_busy_mask，非旧版单 flush 分支仍两次 inc_pending + trigger。每对为同一线程、encoder 35、ctl_idx 1、相同含 BIT(22) 的掩码，intf_idx 2→3（枚举值，不同于 status 的接口 1→2）。6 次开机各自中位间距 2 µs、最大 8 µs；这是软件 trace 间距，不是总线写时间。`dpu_encoder_phys_vid.c:339–373,410–412,519` 从口不报 vblank、不等 tx complete，主口 IRQ 才检查 flush 并减计数。主口触发时计数最高 1，从口每对 +1，跨三运行窗口 1444→4334，非硬件积压 4334 帧。每个清软件 pending 前的原生 CTL_FLUSH 采样均为 0，不代表两次写之间也为零。
3. [候选单变量补丁](../../../patches/20261231-sm8750-dsi-shared-ctl.patch)只在 SM8750 video DSI、master 未禁用且共享非空 CTL 时跳过 slave 的第二次触发及记账。不改接口 active/DSC 编程、等待条件、IRQ、超时或错误统计。**未上机、未部署**。重复写跨帧留下残位是一种假设；同样的重复写在大量正常帧也存在。下轮新 RUN 以此为唯一内核变量，先验新 UTS、全套模块、QEMU 与恢复，再验每帧单次 trigger、两 DSC 参数、vblank 和回退；保留不改代码的同窗对照，若仍超时按同一线程的 pre/post wait、回调与 CTL 子掩码追。不得以零复现签收。对照 [7.5 DRM 拉取](https://lore.kernel.org/dri-devel/CAPM=9tz5gUxMhmjQe5s0OuBg1zk1BrEBvjRjGZQ9e77NLVJvoQ@mail.gmail.com/) 和本机 msm-next-probe b1aa862，legacy CTL 处理不等于此处；未找到相同修补，未向上游发信。

## 窗口、失败与收尾

- 先跑 `device/scripts/qemu-full-chain-smoke.sh`，用 B01 Image `1cc14b24…` 和 slim `48d95059…`，12 秒 J1–J4 4/4。只判 EFI、内核、init、ramfb，不覆盖真机 DPU、也非补丁核。运行臂用[独占窗口](../../../scripts/dpu-flush-window.sh)，boot 用 [critical 窗口](fixture/boot-window.sh.txt)、[临时件](fixture/boot-stage.sh.txt)及[单次服务](fixture/elden-dpu-trace.service.txt)，设备脚本整件 put，单次 armed 文件启动即移除，原始 trace 在 /run，回读后核 seal 撤销。未进 BL、未动分区/槽/GRUB。原始数据仅在 `device/out/dpu-flush-20261231T011320Z/`，见[摘要](private.sha256)。
- 首次 probe 在亮屏前注册 `dpu_hw_ctl_get_flush_register` 返探针报 I/O error，dmesg `Could not probe notrace function`。未改内核限制，改用原生 clear_pending_flush 事件；[采集器](../../../scripts/dpu-flush-trace.sh)对两个可跟踪函数先查 available_filter_functions。probe2 空载安装/拆除成功，idle/egl 同版 `7d057c03…` 未输出 profile 命中；burst/boot 用 `b0e7065b…` 另记命中和 missed（均 0 missed）。只使用独立 tracefs 实例。先前生成摘要时 boot6 尚未写完，读取失败，待后台两批 rc=0 后从头复算。
- [恢复链](recovery.txt)：6/6 新 boot_id，原 UTS、b 槽、boot_b 与 GRUB 两摘要一致，failed/jobs=0。boot2 适配器第一次 On/4，非 Off/4；初版复核器误将此读数当最终值，中止。现保留该读数，**第二次**窗口 ready 强制双判 Off/4 后才出 verified。末次 75022ab5 另查 Off/4、服务 not-found、临时目录与链接均无、trace 实例空、kprobe_events 0、租约 free=1。

## 仓根复核

`build-kernel.sh drivers/gpu/drm/msm/disp/dpu1/dpu_encoder.o` 在 69c52fc03802 单独租约树、原配置 `7f4d5201…` 仅加此补丁，rc=0，ARM aarch64 relocatable SHA-256 `4e751c075696961ef6702184346722939fa9360be51b25fe250ecd2fd6e0aa68`，checkpatch --no-tree --no-signoff 0 错 0 警，已核反贴并释放临时树。不是 Image 链接或设备结果。[离线桩](../../../scripts/tests/dpu-shared-ctl.py)从原件/打补丁后的源码抽取真实 kickoff 循环，模拟下层写操作，[192/192](fixture.txt)（两种顺序各少一次，190 不变；只判聚合掩码、start、busy、计数，不模拟硬件）。

```bash
E=kernel/display/reports/artifacts/dpu-flush-20261231T011320Z
D=device/out/dpu-flush-20261231T011320Z
T=kernel/cache/trees/active/daily-elden-20261230T152154Z-B01
python3 -B kernel/display/scripts/tests/dpu-shared-ctl.py "$T/drivers/gpu/drm/msm/disp/dpu1/dpu_encoder.c" | diff -u "$E/fixture.txt" -
# 以下需同机原始日志
(cd "$D" && sha256sum --quiet -c "$OLDPWD/$E/private.sha256")
python3 -B "$E/recovery.py.txt" "$D" | diff -u "$E/recovery.txt" -
python3 -B kernel/display/scripts/dpu-flush-report.py "$D" "$D/check" | diff -u "$E/summary.txt" -
for f in history.tsv trace.tsv samples.txt; do cmp "$E/$f" "$D/check/$f"; done
```
