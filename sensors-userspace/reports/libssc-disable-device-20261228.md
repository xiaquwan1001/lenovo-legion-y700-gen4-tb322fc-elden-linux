# Y700：libssc disable 应答实测与直接重试（2026-12-28）

**54/54 次正常关闭成功（原版和补丁版各 27），6/6 次进程内模拟返回预期 GError。60 条真实 disable 应答均为 QMI SUCCESS、SSC 0，真实非零应答未证实。** 另在隔离 QEMU 中发现连续两次公共 close 会重复断开监听，主线本身即可复现。两件事分开处理。没有部署、重启、改固件或外发。

## 1. 真机 A/B：四类传感器、重复开关、并发客户端

2026-12-28 23:01:59 +08:00，[设备现态](artifacts/libssc-disable-device-20261228/device/who.txt) TB322FC / SM8750，Linux vk189，libqmi 1.38.0、GLib 2.90.2。对照为 [main 61d3f46](https://codeberg.org/DylanVanAssche/libssc/commit/61d3f4676e2bc88f2b1465bba8c411abd96d6764)；实验组只叠加 [878b5ff 和 33a0061](libssc-disable-main-20261228.md)，不含 #143 或下文重试补丁。使用同一个 [ARM64 探针](../scripts/libssc-disable-device/window.c)和两份未插桩的动态库，进程内用 dladdr 记录加载路径。不是与发行版库比较。

| 三轮实验（每项先收到目标 SUID 的 1025） | 原版 | 补丁版 |
|---|---:|---:|
| 加速度、环境光、磁力计、旋转向量分别新建并打开、关闭 | 12/12 | 12/12 |
| 同一加速度对象连续开关三次，每轮换新对象 | 9/9 | 9/9 |
| 双进程订阅同一加速度 SUID，互换谁先关闭 | 6/6 | 6/6 |
| 合计：close_sync 返回 TRUE 且无错误 | 27/27 | 27/27 |
| 关闭耗时，中位数（最小–最大，µs） | 760（361–1348） | 723（391–1792） |

[逐次应答、窗口和时延](artifacts/libssc-disable-device-20261228/device/cycles.tsv) · [单调时钟原始计数](artifacts/libssc-disable-device-20261228/device/run.txt) · [原始日志哈希](artifacts/libssc-disable-device-20261228/device/traces.sha256)。测试顺序 AB / BA / AB；计时包含跟踪和探针输出，不支持性能优劣结论。普通组 42 个进程：48 次以 513 打开、6 次以 514 打开（环境光）；没有向加速度计发 514，没有测试接近传感器或直接调用在役代理。

- 双客户端 **6/6 对**具有不同的 SSC Client ID，均为长订阅已打开、短订阅打开并关闭、长订阅再收到样本。长订阅的最后一条关闭前样本在短订阅返回后 **1.456–1.486 s** 派发（表中 peer_gap_us）。这是本客户端的观测，不证明固件内部如何共享传感器。
- 普通组在调用 close 前共 763 条目标 1025，调用中另 **4 条**都在收到对应 Control 应答前派发。其中 3 条 indication 在调用 close 前已打印，1 条在调用后打印，见[原日志行号](artifacts/libssc-disable-device-20261228/device/inflight.tsv)。独立监听 SSCClient 的 report，返回后继续泵主循环至少 500 ms，54 个窗口内该客户端均无 1025。不能据此认定 DSP 物理停采。
- 另用不同的 ssc-local 可执行文件，链接补丁版对象，**仅在 close 期间**将 getter 读出的真实 0 在进程内换成 1、7、1，分别对加速度和环境光测试。6/6 次得到 FALSE、ssc-client 代码 2、消息含对应数值；两组均能在前两次错误后重新 open。此时硬件已经回复成功，不能模拟真实拒绝后固件是否仍送样本。[独立标记与返回值](artifacts/libssc-disable-device-20261228/device/run.txt#L456-L504)不计入正常 A/B。
- [核验脚本](../scripts/libssc-disable-device/verify.py)对 44 份日志按请求 protobuf 的 SUID、消息 ID、事务号与应答 Client ID 对照，分别解码 Result 0x02 和 Response 0x11。每个进程 2 次发现、1 次属性读取，加 60 次打开、60 次关闭，合计 **252 对 Control** 的两字段全零。未见 130、WARNING 或 CRITICAL。将事务号、0x11 字段编号、应答值、返回后计数、API 成功位和事件号分别改动，6/6 个内存反例均被拒绝。之前的 [21 条 disable 和额外 514 所致的 130](libssc-pr143-close-followup-20261228.md)不并入本批。

## 2. 独立问题：失败后不重新 open，直接重试 close

**2026-12-29 已补真机 A/B（72 例，未部署）：见 [连续 close 真机报告](libssc-close-retry-device-20261229.md)。** 本节保留当日的 QEMU 记录。区别于上面的 open → close → open → close，也不同于上轮绕过公共 API 重发 msg 10。此处在同一个对象上 open → close → **close** → open → close。第二次 close 不应再次断开已断开的监听。是否把重复关闭定义成幂等 API 是另一问题；本实验仍发送第二次 disable 并检查它自己的应答。

[加速度子类](https://codeberg.org/DylanVanAssche/libssc/src/commit/61d3f4676e2bc88f2b1465bba8c411abd96d6764/src/libssc-sensor-accelerometer.c#L133-L155)在拿到应答前断开 report 监听，但保留非零 report_id。若直接重试，再次断开同一 ID，GLib 2.84.4 报 `has no handler with id`。[上游 167fff5](https://codeberg.org/DylanVanAssche/libssc/commit/167fff52e3fc91630f8ad6ac892942eb6ae1a9c8)只改父类；[#129](https://codeberg.org/DylanVanAssche/libssc/pulls/129)处理 GError 传播，[#33](https://codeberg.org/DylanVanAssche/libssc/pulls/33)处理早期测量线程竞态。检索公开 issue/PR 标题和主线历史，未见专门处理这个重复断开的问题。

[实验补丁](../patches/libssc-close-retry-20261228/clear-report-id.patch)沿用父类做法，把六个子类的私有 ID 改成 gulong，用 [g_clear_signal_handler](https://docs.gtk.org/gobject/func.clear_signal_handler.html) 断开并清零。没有增加自动重试、没有改变固件报文或把错误改为成功。该宏自 GLib 2.62 提供，主线已经在用；没有验证项目标注的更低版本。五种传感器有 mock（加速度、光照、磁力计、旋转向量、接近），陀螺仪仅编译。

| ARM64 QEMU：5 类 × 3 次独立构建，每种配置 15 次 | 首次应答 | 直接重试表现 |
|---|---|---|
| main，默认 / fatal-criticals，各 15 次 | 0，TRUE | 默认 15/15 报 CRITICAL 后仍发第二次请求；严格模式 15/15 在发第二次请求前 SIGTRAP |
| main + 应答检查，默认 / fatal-criticals，各 15 次 | 7，FALSE + GError | 同上；不是应答检查引入的缺陷 |
| main + 清 ID，fatal-warnings | 0，TRUE | 15/15 无告警，第二次关闭、重新打开和关闭成功 |
| main + 应答检查 + 清 ID，fatal-warnings | 7，FALSE + GError | 15/15 无告警，第二次关闭、重新打开和关闭成功 |

[首轮失败摘录](artifacts/libssc-disable-device-20261228/retry-first.txt)：最初低估为 WARNING，严格模式在第一个用例即因 CRITICAL 退出，JOB_RC=1。随后把阴性对照拆开，并要求同时看到同一诊断、信号 5、无第二次 disable；默认模式则要求看到第二次请求及重新打开。三次 [1](artifacts/libssc-disable-device-20261228/retry-1.txt) / [2](artifacts/libssc-disable-device-20261228/retry-2.txt) / [3](artifacts/libssc-disable-device-20261228/retry-3.txt) 各 30 个预期行为匹配，**并非 90 次正常成功**。[子树及编译依赖](artifacts/libssc-disable-device-20261228/retry-build.txt)列的是 index 树，额外的 [mock 改动](../patches/libssc-close-retry-20261228/mock-first-refusal.patch)仅在 fixed 构建的服务端工作区应用，四组共用此服务端，不作为上游实现补丁。

[重试探针](../scripts/libssc-disable-device/retry.c)另有一个对调用方重要的观察：模型设为首次状态 7 时，mock **故意保持工作线程**，后续请求回 0。首次 close 报错后排空 350 ms，再观察 350 ms；45/45 个拒绝场景中，原始 report 还有 3–4 条，公开 measurement 信号均为 0。清 ID 只消除重复断开，不会恢复订阅；遇到错误后既不能假定已停流，也不能假定原订阅继续可用。真实拒绝后的固件行为未证实。

**上游建议：** 保持 [#143](https://codeberg.org/DylanVanAssche/libssc/pulls/143#issuecomment-30889577) 聚焦等待中的 discovery/open；[disable 应答 PR 备忘](../drafts/libssc-disable-main-20261228.md)独立提交。重复断开的告警在两次应答都成功时也能复现，宜用[独立问题备忘](../drafts/libssc-close-retry-20261228.md)先确认重试语义。未推送、未替本人回复。

## 3. 复跑和现场恢复

- [启动对照](artifacts/libssc-disable-device-20261228/qemu-summary.txt)用[核验过的本地 Image](artifacts/libssc-disable-device-20261228/qemu-input.txt)做 QEMU J1–J4，不用其证明设备固件行为，也不声称与在役内核二进制相同。[隔离 QRTR VM](artifacts/libssc-disable-device-20261228/vm.txt)内 16 组对照均符合预期，包括原版把模拟 7 误报为成功；[交叉构建](artifacts/libssc-disable-device-20261228/build.txt)、[上传清单](artifacts/libssc-disable-device-20261228/bundle.sha256)与[平板读回](artifacts/libssc-disable-device-20261228/device/identity.txt)通过清单哈希关联。增加重试入口后又[重建并复跑默认 16 组](artifacts/libssc-disable-device-20261228/vm-host-replay.txt)，未再次上机。
- [独占执行](../scripts/libssc-disable-device/run-locked.sh)与 [POSIX sh 设备脚本](../scripts/libssc-disable-device/tablet.sh)只运行临时客户端。[前](artifacts/libssc-disable-device-20261228/device/pre.txt) / [后](artifacts/libssc-disable-device-20261228/device/post.txt)逐字节相同：系统库、ssccli 哈希和 boot_id 摘要一致，代理/relay PID 不变、NRestarts 均 0，原有 5 个 ssccli，无探针残留。[tmpfs 目录清理](artifacts/libssc-disable-device-20261228/device/cleanup.txt)与[屏态 Off](artifacts/libssc-disable-device-20261228/device/restore/screen-teardown.txt)均读回，锁已释放。

仓根执行。第一条校验归档；第二条需要本机的 44 份原始日志（忽略的 trace.tgz 及 *.log，不纳入 Git）。本次原压缩包 SHA256 为 9c48a05cc4a474d72be456d221d93828f2781db58a69d29d3848153e67157519。核验脚本以本批全零为判据，换固件遇到差异需检查原始记录，不要把检查失败直接判成库回归。

~~~bash
sc=sensors-userspace/scripts/libssc-disable-device
ev=sensors-userspace/reports/artifacts/libssc-disable-device-20261228
sha256sum -c "$ev/sha256.txt"
python3 "$sc/verify.py" "$ev/device" | cmp - "$ev/device/cycles.tsv"
~~~

[构建入口](../scripts/libssc-disable-device/prepare.sh)沿用[原 VM 依赖](libssc-disable-main-20261228.md)，SSC_DEBS 仅需 libqrtr1、protobuf-c-compiler 两个 amd64 deb；LIBSSC_SRC 指向含上述 main 提交的本地 clone，QEMU_SYSROOT 指向带开发包的 arm64 sysroot。两条 prepare 命令都只跑主机隔离 VM，[默认用例](../scripts/libssc-disable-device/guest.sh)和[重试用例](../scripts/libssc-disable-device/retry-guest.sh)由 guest PID 1 调起，重试模式不导出可上机的 bundle。

~~~bash
set -euo pipefail
work=$(mktemp -d)
bash "$sc/prepare.sh" "$work/ready"
bash "$sc/prepare.sh" "$work/retry" --retry-only
~~~

仅在获准的设备窗口另行执行，使用新的目录，不覆盖存档。先指定本次核验过的 ARM64 Linux Image；只有 device-lock 那一行接触设备。

~~~bash
bash device/scripts/qemu-full-chain-smoke.sh --menu-qmp --arm positive \
  --artifacts "$work/qmp" "${IMAGE:?verified arm64 kernel Image}" device/out/initramfs-slim.cpio.gz
mkdir "$work/experiment"
cp "$work/qmp/serial-assert.txt" "$work/experiment/qemu-serial-assert.txt"
device/scripts/device-lock.sh -w 120 bash "$sc/run-locked.sh" "$work/ready" "$work/experiment"
python3 "$sc/verify.py" "$work/experiment/device" > "$work/cycles.tsv"
~~~
