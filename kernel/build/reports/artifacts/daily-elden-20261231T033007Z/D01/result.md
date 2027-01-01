# D01 0/3

**2 轮尝试：第 1 轮通过整套候选健康/quick/跟踪/恢复；第 2 轮候选健康检查 rc=72，蓝牙 UART 固件初始化超时，第 3 轮未跑。** elden-20261231T033007Z，仓库 675ccff018（候选 vk217 构建提交 55ffcb044b），2026-12-31 03:38–03:51 UTC。执行器 rc=72，恢复 rc=0。未签收、未常驻、不补跑。ABL 临时启动不是 GRUB 或断电冷启。

## 本轮探针改动与独立对照

- [GTK 行探针](../../../../../phosh/gtk/gtk-10837/scripts/gtk4-row-probe.sh) SHA-256 `0e507e0039368912dbe0efcf5c689e87360c3f149df1d82f5b0e1243f26b057b`（提交 675ccff018）：
  - 预热输出不再丢进 `/dev/null`，`device.log` 保留 `preflight=fail:*` 和 `prime_rc=`；`dev_rc` 缺失不再回填 `lock_rc`。
  - 唤醒环节改用 `wtype` shift 重置 idle；仅在画面近全黑（锁屏，灰度均值<0.03）时注入 Space 解锁，避免在已解锁的设置搜索框误输空格。
- 探针自检 9/9；上车前独立对照（生产核，先锁屏再起 `gnome-control-center`，模拟第 3 轮夹具顺序）：锁屏均值 1.82 → shift 后仍 1.82 → Space 后 45.97，探针 `--row 蓝牙` rc=0、`page_switch=ok`、`prime_rc=0`、`dev_rc=0`，见 [probe-control.txt](probe-control.txt)。**该对照是生产核独立测试，未替代候选第 3 轮 UI 验收（第 3 轮未执行）。**
- 新 RUN 复用同一 vk217 镜像/模块（BUNDLE 复制到本轮 `device/out/daily-elden-20261231T033007Z/B01/stage`，SHA 不变），仅更新 B01 身份表 BUNDLE 路径、探针摘要与本轮 review 批准。

## 轮次

| 轮 | 前生产 boot_id | 候选 boot_id | 结果 |
|---|---|---|---|
| 1 | 8614a51b | f6b9abf1-0f29-41d4-ae8b-04c8aa19324e | 180s 采样健康、quick 8/0/2、跟踪 1,498 次全部单触发、恢复 0 |
| 2 | f60eaed7 | 91b48517-693f-4ada-b71f-c40bdbad5e79 | 候选健康 rc=72；BT provision 退出 66；恢复 0 |
| 3 | — | — | 未执行（第 2 轮失败即止） |

- 第 1 轮：[events](round-1/events.tsv)、[sample-180](round-1/sample-180.tsv)、[health](round-1/candidate/health.txt)、[quick](round-1/quick.json)、[trace-read](round-1/candidate/trace-read.txt)、[恢复后](round-1/post.tsv)、[screen](round-1/screen.txt)。跟踪统计：`single=1498, double=0, vsync=2666, waits_pre=2994, waits_post=2996, errors=0, vblank_timeout=0`。
- 第 2 轮失败证据：[events](round-2/events.tsv)、[health](round-2/candidate/health.txt)、[dmesg](round-2/037-dmesg.out) 在 0.880251s 报 `Bluetooth: hci0: Peripheral setup failed: -110`，没有 `QCA setup on UART is completed`；`elden-vk217-bt.service` `ExecMainStatus=66`，`bt=no-powered-controller`，`runtime_rc=1`。跟踪本身已采到：`single=1495, double=0, errors=0`，说明 DPU 单触发未受影响，故障在 BT 控制器固件加载。
- 第 2 轮恢复：[post](round-2/post.tsv) 回生产 `ada329a2`，UTS/boot_b/GRUB/槽一致，failed 0，[screen](round-2/screen.txt) Off/4，临时窗口目录已撤销；外层 lease 经同目标只读 recover 检查清空（free=1）。

## 未解/未证实

- D01 未通过：蓝牙 `hci0` QCA 固件加载间歇性 `-110` 是候选开机健康新阻断；本轮无 BT 驱动改动，原因与复现条件未证实，按失败即止不补跑。
- GTK 探针修复在候选第 3 轮尚未验证；下游 D02–D08 仍未授权/未上机。
