# libssc2 路径 B：临时 ssccli 的 ppoll 对照（2026-12-28）

**93,526 → 156 次/3 s，均值降低 99.833%**。按 ABBA 顺序，发行版两次 94,028 / 93,024，路径 B 两次 157 / 155。4 次均由进程外 3 秒上限结束（rc=124、输出 0 行）；这只验证等待期间的系统调用次数，**proximity 能否返回样本仍未证实**，也不是在役服务 CPU 利用率数据。

## 平板：整包对照

- [逐次计数、链接路径、进程及退出读回](artifacts/libssc2-ppoll-ab-20261228/ppoll.txt)；本机完整原件位于同目录 run1/window.log。
- [设备脚本](../scripts/libssc2-deb-20261228/ppoll-ab.sh)在独占设备窗口的 /tmp/ssc-ppoll.XXXXXXXX 下运行。使用[部署报告](libssc2-deb-device-20261228.md)所列 QEMU 4/4 对照和备份库 libssc.so.2.orig（c45bc140…），对比在役 0.4.4-2.1+0001-0003b（2a010d56…）；先查 SHA-256，再按臂用 LD_LIBRARY_PATH 和 ldd 确认。仅对临时客户端树运行 strace -f -c -e trace=ppoll，不修改已安装库，不向 iio-sensor-proxy 发 ClaimProximity。
- iio-sensor-proxy PID 2970851、ssc-udp-relay PID 1050 均未变，重启数 0；5 个常驻 ssccli 的 PID/PPID 每臂结束都与开始相同；临时件清除、[屏态读回](artifacts/libssc2-ppoll-ab-20261228/run1/restore/screen-teardown-ppoll.txt) Off/4，boot_id 未变。与原先的加速度、光照 Claim/Release 验证分开计数。

## 上游 main：只改等待方式（主机，无需设备）

**250 ms 正常延迟应答，4/4 次返回相同成功结果。** 在 x86_64、GIO 2.88.0 上直接编译 [main 61d3f46 的等待函数](https://codeberg.org/DylanVanAssche/libssc/src/commit/61d3f4676e2bc88f2b1465bba8c411abd96d6764/src/libssc-common.c#L52-L72)。A 为原版，B 只应用 [0003](../../kernel/sensors/patches/libssc-20261221/0003-common-block-in-main-context-while-waiting.patch)。同线程、默认主上下文、250 ms 定时器完成 GTask。[记录](artifacts/libssc2-ppoll-ab-20261228/sync-wait-main.txt)：

| ABBA 各两次 | 等待线程 CPU 时间 | GLib poll 函数调用 | 其中 timeout=0 |
|---|---|---|---|
| main，may_block=FALSE | 249,986 / 249,980 µs | 840,277 / 834,984 | 840,277 / 834,984 |
| 仅改为 TRUE | 69 / 60 µs | 1 / 1 | 0 / 0 |

[复跑脚本](../scripts/libssc2-deb-20261228/sync-wait-ab.sh)参数为含上述提交的本地 libssc Git 仓库，第二参数可指定解包的开发头目录（含 libqmi-glib、libqrtr-glib、libmbim-glib）。[探针](../scripts/libssc2-deb-20261228/sync-wait-probe.c)包装默认 poll 函数并透传调用，计数不是 strace 系统调用数。上表只归因这一等待场景，不把平板三补丁包的 99.833% 移植到上游。没有增加超时，也没有验证跨线程完成、其他线程占有默认上下文或嵌套调用时的唤醒，不能据此断言一行改动适用于所有调用者。

**上报建议**：独立报告“同步等待在正常延迟应答期间也会忙等”，关联 [#130](https://codeberg.org/DylanVanAssche/libssc/issues/130) / [#133](https://codeberg.org/DylanVanAssche/libssc/pulls/133)。后者给服务发现加了[超时](https://codeberg.org/DylanVanAssche/libssc/commit/54dd13e36d65c21263cf5b0f4a70c230a77b26bc)，并未更改共用等待函数；当前主线有 20 个调用点。无需声称旧问题复发，不混入 [#143](https://codeberg.org/DylanVanAssche/libssc/pulls/143) 的 firmware message 130，也不把等待方式改动当作 proximity 无应答的修复。按[维护者要求](https://codeberg.org/DylanVanAssche/libssc/issues/141#issuecomment-30773708)，由本人复测、撰写，说明 AI 辅助范围；本轮未外发。
