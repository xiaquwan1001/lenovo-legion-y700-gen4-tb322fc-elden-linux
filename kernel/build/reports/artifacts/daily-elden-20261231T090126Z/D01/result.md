# D01 3/3

**vk218 三次独立 RAM 启动、三次回生产；第三轮 `--ui` 10/10，含蓝牙行激活。** `elden-20261231T090126Z` · 仓库 `1222b49446` · 2026-12-31 09:09:42–09:29:44 UTC（首个前检至最后退出）。同一 critical 窗口，执行器 rc=0，未补跑。只验收带临时用户态条件的 ABL RAM 启动与恢复，不是断电冷启、GRUB 候选启动或日用验收。未刷写、未切槽、未常驻。

## 启动与恢复

[冻结制品](../B01/identity.tsv) UTS `7.4.0-debug-vk218-suspend-rustbinder-g5cedc06ef711`，boot SHA-256 `434f45be025cd66f8a716f7933c6bac5ea17cc4205fbae5e541017b86936a8fe`。[成品审核](../B02/result.md)、[QEMU 10/10](../Q01/matrix.tsv) 和[生产基线 4/4](../D00/result.md)在前。首轮 `stage-dir present`，未覆盖已有模块。[逐轮复核](deploy.tsv)每次 1522/1522 个 `.ko` 路径、SHA、vermagic 一致，`modules.dep` 1522 项、1360 个引用均可解；部署调用 0。目录保留。

| [轮次](rounds.tsv) | 生产出发 → 候选 → 生产返回（boot_id 前 8 位） | SSH ≤180 s | 实采 uptime (s) | quick 过/败/跳 | exit / restore | 最终屏幕 |
|---|---|---:|---|---|---|---|
| [1](round-1/events.tsv) | a6040037 → 7e6e607c → [a3cc1fde](round-1/post.tsv) | 22 | 61 / 181 | [8/0/2](round-1/quick.json) | 0 / 0 | [Off/4](round-1/screen.txt) |
| [2](round-2/events.tsv) | a3cc1fde → 80ff4520 → [d40b3863](round-2/post.tsv) | 22 | 61 / 181 | [8/0/2](round-2/quick.json) | 0 / 0 | [Off/4](round-2/screen.txt) |
| [3](round-3/events.tsv) | d40b3863 → c0585756 → [da750170](round-3/post.tsv) | 21 | 61 / 180 | [9/0/1](round-3/quick.json) | 0 / 0 | [Off/4](round-3/screen.txt) |

- [H09](../H09/result.md) 每轮软进 bootloader、槽闸 b、`device-ctl fb-boot` 同一镜像，`wait-ssh 180`、实载 DT 及 cmdline 检查均 rc=0。六次采样均有 `Run /init as init process`，phoc、phosh、屏幕键盘各 1，render、ALSA、FastRPC 就绪，failed、deferred 均 0。[服务](services.tsv)及 180 秒后只读检查 [1](round-1/candidate/health.txt) / [2](round-2/candidate/health.txt) / [3](round-3/candidate/health.txt) 均 rc=0：SCMI 0–5、6–7，BlueZ 控制器上电，临时补给后逐机地址匹配、缺项清空。FastRPC 条件各等 1 s，监听各 1，拒绝和重启均 0；临时 hapticd 进程匹配，重启 0。不是无夹具启动、蓝牙配对或实体振感测试。
- 前两次 quick 无顶层窗口，`windows` 跳过；第三轮临时打开设置后该项通过。三次 quick 都不执行 `ui-row`。独立的[第三轮 `--ui --json`](round-3/ui.json) 09:27:11–09:27:51 UTC，10/0/0。[探针](../../../../../../phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh) 预热 idx=0 在 k=3 停，目标 idx=2 在 k=6 停；复采目标/悬停分别 250/250、510/510，纠偏均 0，prime/dev/lock rc 均 0。日志 `page_mae=0.04525` > 0.003，`page_switch=ok`；紧随其后的只读 [AT-SPI](round-3/candidate/page.tsv) 恰好 1 个蓝牙 group。[文本摘要](round-3/ui-private.sha256)，未读图；[夹具已停](round-3/candidate/cleanup.tsv)。不改写[早前 2/3](../../daily-elden-20261231T050528Z/D01/result.md)。
- 普通重启 3/3 回 vk212，均与[基线](../D00/window-baseline.tsv)同 UTS、根设备、b 槽、boot_b `d7265948…`、GRUB `06c23a40…`，失败单元 0。逐轮撤销追踪、FastRPC 条件、蓝牙补给和临时 hapticd，读回原监听和生产蓝牙上电：[1](round-1/baseline/unstage.txt) / [2](round-2/baseline/unstage.txt) / [3](round-3/baseline/unstage.txt)。生产 hapticd 仍缺件，回到原 `auto-restart,203`，不是故障消失。熄屏记录先列较晚的 SSH 读回；前两轮命令当下 On/4，随后均 Off/4。最后温度 34.3°C、电量 100%，租约 `free=1`，无队列。

## 日志及未解项

- [故障词](dmesg.tsv)每轮按 60、180、清点、返回前四份累积日志核对，不跨快照累加。无解包错、panic/Oops/WARNING、模块拒载、固件崩溃、SMMU fault、OPP/变频注册失败；[显示十组匹配式](../../daily-elden-20261230T044140Z/H01/display.tsv)、vblank timeout、`wait for commit done returned -110` 均 0，含第三轮 UI 后的[返回前日志](round-3/candidate/before-return.sha256)。UART setup 完成行各 2，PERI 超时 0；不以 UART 行数替代上电检查。
- [启动跟踪](trace.tsv)约 52 s/轮，单触发 1570+1495+1506=4571，双触发 0，18278 次等待、错误 0，丢失、underrun 和 frame timeout 均 0。跟踪不覆盖 UI，迟发检查用 dmesg。生产 D00 两次各有 4 条 `DSI PLL(0) lock failed`；候选均 0。
- 第 1 轮 0.341144 s 有 `msm_dsi ae94000.dsi: Failed to create device link (0x180) with supplier 10-0076`。这是驱动核心为面板与背光创建推断依赖的报错（`INFERRED | SYNC_STATE_ONLY`），[vk216 的 032-dmesg](../../daily-elden-20261230T152154Z/D01/round-1/events.tsv) 也有同句。与 DSI 主机启动或传输失败分列：6.505 s 两路 DSI 均绑定，三轮 IOVA 均保留，165 Hz、背光 1024、deferred 0（[首轮清点](round-1/candidate/functions.tsv)）。原因及实体显示影响未证实。
- 候选 3/3 和 D00 [出发](../D00/round-1/baseline/private.sha256)、[返回](../D00/round-1/baseline/post-private.sha256)都见 `failed to start mhi: -110`、`cfg80211: failed to load regulatory.db`、`qcom-apm … CMD timeout for [1001021] opcode`。MHI 不是显示提交超时；三轮都有 `ath12k-retry: bind write ok (try 1)`，随后 `wlan0: associated`。不能算原生一次成功，也不证明无线传输或实际音频。D02 及以后未上机。

## 离线复核

本卡只新增本目录记录。私有原件位于仓根 `device/out/daily-elden-20261231T090126Z/D01/`；[入口和退出摘要](private.sha256)相对该目录。各轮 `events.tsv` 记录 UTC、步骤名和同轮 `<步骤>.out` / `.err` 两列 SHA-256，已复算 66+65+66=197 对。各 `candidate/private.sha256` 相对同轮 `candidate/`，`before-return.sha256` 对应 `before-return.txt`，`trace.tsv` 最后一列对应 `trace.gz`。UI 摘要相对私有 `round-3/`。仓根运行 [复核脚本](recheck.py.txt) 和[跟踪分析](../../../../../display/scripts/dpu-boot-flush.py)均 rc=0，[轮次表](rounds.tsv) SHA-256 `85169223478303bab2a18ad1f118a740fe757243d91680161c58d717cbf1d43c`：

```bash
set -eo pipefail
A=kernel/build/reports/artifacts/daily-elden-20261231T090126Z
python3 -B kernel/display/scripts/dpu-boot-flush.py "$A" | diff -u "$A/D01/trace.tsv" -
python3 -B "$A/D01/recheck.py.txt"
```
