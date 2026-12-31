# GTK4 蓝牙行：扫描命中即停（2026-12-31）

**生产 vk212 同一次启动，3/3 个新设置窗口进入蓝牙页，预热和目标共 6 次复采、0 次纠偏。[vk218 D01](../../../../kernel/build/reports/artifacts/daily-elden-20261231T050528Z/D01/result.md) 仍为 2/3，新探针在 vk218 未上机。** 本次直接运行行探针，不是三次 RAM 启动，也不是 `device-regression.sh --ui` 的签收记录。

## 机械判据

[此前方向对照](gtk4-row-gap-20261231.md)中，扫描 k=6 见 510，回原点重放同样步数却见 770。[探针](../scripts/gtk4-row-probe.sh) 现在按升序栅格枚举已见的不同悬停行，只在当前悬停行的序号等于目标时停止。`row_centers` 只列截至停步已见的行，`servo_steps` 记录本次停步 k，不是首次见到该 y 的 k。若目标只曾乱序出现、此后未再命中，拒点。键盘路线同样在焦点行停步。点击前仍独立取帧并检查位置，未放宽 80 像素容差、40 次移动上限或切页阈值。

- [文本自检](../scripts/gtk4-row-probe-selftest.sh) 26/26；同一新桩换回 `56d7d0d587` 的探针，第一次定位虽最后到 510，但有 2 次纠偏，未通过单次归位、k=6 点击断言，rc=1。另测乱序、重复、目标改为 640、复采漂移、越过空白、末次复采、拒点和传输失败。两脚本 `bash -n`、ShellCheck、生成件 `sh -n` 及[回归自检](../../../../device/scripts/device-regression-selftest.sh) 49/49。
- [vk218 身份单](../../../../kernel/build/reports/artifacts/daily-elden-20261231T050528Z/B01/identity.tsv) 的 boot、Image、slim、模块包、DTB、ramdisk 逐件 O_DIRECT 核对，成品静态缺口 0。[QEMU 全链](../../../../device/scripts/qemu-full-chain-smoke.sh) 分别用 vk218 和生产 boot_b 提取的 Image 配 slim，各 4/4，串口 UTS 各自匹配；GTK、显示与输入需上机。

## 生产核对照

`dev-lease` 对 elden 持有一个 critical 窗口。每次以 `GSETTINGS_BACKEND=memory` 启动独立设置窗口，默认指针路线 `--row 蓝牙`，退出后查进程数和熄屏，再进入下一次。三次均为 1904×3040、165 Hz、Transform 270、Scale 3.199219。预热均为 `scan_stop=idx=0 k=3`、`row_centers= 250`；目标均为 `scan_stop=idx=2 k=6`、`row_centers= 250 380 510`。y 是悬停栅格，不是实际指针坐标。

| UTC | 预热 / 目标复采 y | 纠偏次数 | prime/dev/lock rc | page_switch / MAE | AT-SPI 蓝牙内容组 |
|---|---|---|---|---|---:|
| 08:00:04–08:00:37 | 250 / 510 | 0 / 0 | 0/0/0 | ok / 0.04522 | 1 |
| 08:00:43–08:01:15 | 250 / 510 | 0 / 0 | 0/0/0 | ok / 0.04012 | 1 |
| 08:01:21–08:01:54 | 250 / 510 | 0 / 0 | 0/0/0 | ok / 0.04012 | 1 |

除 MAE > 0.003 外，逐次用[只读 AT-SPI](../../../ux/scripts/atspi-probe.py) 核 `|gnome-control-center|group|蓝牙|`，不计侧栏同名按钮。没有人工读图、配对、重启或刷写。四次状态读回相同：生产 UTS 尾 `g0c176e8fd5eb`、boot_id `ec82888c`、active=b、boot_b `d7265948`、GRUB `06c23a40`、failed=0、设置进程 0、蓝牙上电、dmesg 匹配 `vblank.*(timeout|timed out)` 为 0。3/3 熄屏 Off/4，窗口 primary=0、restore=0，elden 租约 free=1。

## 复核与限制

[40 份私有文本摘要](artifacts/gtk4-row-stop-20261231/private.sha256)，不含图片。探针 SHA-256 `9541430f1ac9d6cc607189f72991e5a4ab9caaae4eabc1f281529fe9eae5363f`。仓根只读复核：

```bash
W=device/out/gtk4-row-stop-vk218-20261231T075614Z-3jxao5
D=$PWD/phosh/gtk/gtk-10837
(cd "$W" && sha256sum -c "$D/reports/artifacts/gtk4-row-stop-20261231/private.sha256")
grep -hE '^(scan_stop|row_centers|servo_steps|prime_index|run)=' "$W"/prod/probe-*/device.log
grep -Fc '|gnome-control-center|group|蓝牙|' "$W"/prod/probe-*/atspi.txt
```

[日用编排](../../../../kernel/build/scripts/daily-acceptance.py) 的 `ready` 仅说明依赖满足。原 [H09 入口](../../../../kernel/build/reports/artifacts/daily-elden-20261231T050528Z/H09/launch.sh.txt) 要求 `round-1` 和 `review.tsv` 不存在；两者均已有，原复核 07:29:53 UTC 截止，且输入清单仍绑定旧探针 `0e507e00`。未覆盖原件或更新签收。间歇性故障是否消失未证实；仍需按[日用验收](../../../../kernel/build/drafts/vk214-daily-acceptance.md) 在新独立窗口绑定新探针，三次候选启动、健康及生产恢复全部达标、无 vblank 超时、第三轮 `ui-row` PASS，首错即停。
