# H2-C1 A1：实验 RAM boot 加 `plymouth.ignore-serial-consoles` 正常关机对照（2026-12-30）

**本轮通过：仅实验 RAM boot 的 `plymouth.ignore-serial-consoles` 对照正常重启并自动回生产；未修改生产配置，未注入 pulse/timeout 故障。** 设备已回生产核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`、`_b`，NCM configured，pstore 0，屏幕 Off/4，dev-lease 已释放。

## 数字结论

| 项目 | 结果 |
|---|---|
| QEMU / 离线回归 | ignore-serial recheck rc=0；C1 checker 8/8；boot image verify PASS |
| RAM boot | `7.4.0-rc7-h2-c1-1229+`，boot `877c5990-18f7-40bc-89b8-03ff1160099a` |
| 实验命令行 | 原 C1 cmdline 仅追加 `plymouth.ignore-serial-consoles` |
| 关机采样 | 2,127 行，SHA-256 `d0365a228b7a8202f6d7745ee4f94d6251fdefeb13d4daee56a971b511b5b444` |
| 采样器 | [启动门](artifacts/dwc3-v19-h2-c1-a1-ignore-serial-20261230/sample-arm.txt) 37 个 PID 1 栈；[全程](artifacts/dwc3-v19-h2-c1-a1-causal-20261230/host.txt) PID 1 共 1,275 条，其中多帧符号栈 1,146 条、D:console_lock 523 条；未见 ttyGS0 写或 wait_woken |
| 关机顺序 | `final.target` 74.042926 s → `Journal stopped` 74.145579 s（0.102653 s） |
| 自动恢复 | RAM → 生产 boot `33fd6cfa-52d0-4286-8e77-0ca9653f6978`，NCM 36 s |
| 终态 | 生产 `_b`、UDC configured/high-speed、pstore 0、`drm_dpms=Off`、`bl_power=4` |

## 证据

- [窗口日志](artifacts/dwc3-v19-h2-c1-a1-ignore-serial-20261230/window.txt)：持锁、镜像哈希、C1 模块 1516/1516、observe/normal1/high1、WLAN reboot、恢复门。
- [关机采样](artifacts/dwc3-v19-h2-c1-a1-ignore-serial-20261230/samples.txt)：采样跨过 Plymouth 启动、`final.target` 和 `systemd-shutdown`。
- [历史读回](artifacts/dwc3-v19-h2-c1-a1-ignore-serial-20261230/sample-history.txt)：同一 RAM boot 的 `plymouth-starting` 69.456476 s、`plymouth-started` 69.566561 s、`final.target` 74.042926 s、`reboot-service-finished` 74.044963 s、`journal-stopped` 74.145579 s。
- [RAM dmesg](artifacts/dwc3-v19-h2-c1-a1-ignore-serial-20261230/ram-dmesg.log)：实测 cmdline 含 `plymouth.ignore-serial-consoles`；本轮仍有显示 vblank 告警，但没有阻止关机。
- [恢复屏态](artifacts/dwc3-v19-h2-c1-a1-ignore-serial-20261230/restore/screen-teardown-h2.txt)：`screen_teardown=PASS`、`drm_dpms=Off`、`bl_power=4`。

## 运行过程

使用 `H2_REUSE_VERIFIED=1 H2_SHUTDOWN_SAMPLE=1`，持 `dev-lease --mode critical`，复用已验 C1 模块，仅通过 `fastboot boot` RAM 启动修改 cmdline 的镜像；没有刷写 boot/GPT/固件或切槽。三个 RAM 阶段均通过：

- `observe`：持续在线，generation 0。
- `normal1`：generation 0→1，held/release 后恢复 configured；既有 `ep3in -EINVAL` 1 次。
- `high1`：generation 1→2，held/release 后恢复 configured；既有 `ep3in -EINVAL` 1 次。
- 独立 WLAN 发起 `sync; systemctl reboot`，SSH rc=0，36 s 见新生产 NCM boot。

关机采样中确实看到 PID 1 多次处于 `console_lock`，但未出现此前 QEMU 断开串口组的 `plymouthd → write(ttyGS0) → wait_woken`，也未出现 PID 1 的 `writev(/dev/console) → wait_woken`；最终正常走完 `systemd-reboot.service`、`reboot.target` 和 `Journal stopped`。

## 边界与下一步

这证明该 cmdline 变体在**无故障、NCM 仍在线、单口 C1 control** 中可正常关机，并与 QEMU 的 ignore-serial 反事实一致；**不能单独证明 fenced 故障的真机根因已证实，也不能据此关闭 `t-20261229-02f2ae`。** 生产默认配置未修改，`pulse1` 与 `timeout1` 仍未重新上机。下一步应保留该证据，先决定是否需要在有独立救援条件下做 fenced+ignore-serial 配对；不开放双伙伴、物理换路或生产部署。

## 复核命令

```sh
python3 kernel/usb/scripts/hs-mux-h2-c1-check.py --wlan-control \
  device/out/dwc3-h2-c1/a1-ignore-serial-control1
python3 kernel/usb/scripts/hs-mux-h2-c1-test.py
python3 device/scripts/boot-img-cmdline.py \
  device/out/dwc3-h2-c1/boot-h2-ignore-serial.img --verify
```
