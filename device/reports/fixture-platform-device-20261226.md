# 夹具平台真机首轮接入验证（2026-12-26，设备窗口）

> 设备：TB322FC/elden，Linux b 槽，内核 `7.4.0-rc6-debug-vk189-suspend-rustbinder-g0c176e8fd5eb`（boot_id `5db8fb71…`），
> `DSI-1 transform=270`。全过程经 `device/scripts/fixture-run.sh`（持 `device-lock`，子进程继承锁），设备基线未改。
> 证据目录均在 `device/reports/artifacts/` 下，旧读数不复用。

## 0. 结论（数字先行）

- 离线回归：`fixture-run.sh --selftest` **25/25 PASS**；`assert_lib.py --selftest` **36/36 PASS**；3 条场景 `--validate-only` **3/3 VALID**。
- `touch-smoke` 真机 **PASS（6/6 断言）**，五件套齐，`restore=BASELINE_MATCH`（15 字段 0 diff）。
  证据：`device/reports/artifacts/touch-smoke-20261226T131543Z/`。
- `rotate-4dir` 真机 **BLOCKED**：替身启动/发射链通（`emit=OK ... claimers=0`），但当前在役会话没有
  `net.hadess.SensorProxy` 的 `ClaimAccelerometer` 消费者（phosh 未订阅），下游无效应可断言；teardown 后
  `iio-sensor-proxy active`、`HasAccelerometer=b true`、mock 进程 0、15 字段读回一致。
  证据：`device/reports/artifacts/rotate-4dir-20261226T131841Z/`。
- `inhibit-boundary` 真机 **BLOCKED**：打开可控窗口成功后，`key-input act power` 属 P1-1 未接线（独立 KEY_POWER uinput 工具），
  adapter 返回 rc=4；关 `gnome-control-c` + 读回恢复通过。证据：`device/reports/artifacts/inhibit-boundary-20261226T131928Z/`。
- 失败/半成品落盘保留：`touch-smoke-20261226T13{0830,1429,1505}Z`（首轮暴露的 4 个真机缺口）、
  `rotate-4dir-20261226T13{1620,1636,1823}Z`（目录缺失/无 claimer/runner BLOCKED 状态机修复前）。

## 1. 首轮真机暴露并修复的缺口

| # | 现象 | 修复 |
|---|---|---|
| 1 | baseline `a11y-dump` 覆盖同名文件，且 `capture a11y-dump` 不支持 | `observe.sh` 按 `FIXTURE_PHASE` 落 `effects/<phase>-a11y-dump.txt`；runner `CAPTURE_SUBS` 加 `a11y-dump`、expect 同步；assert_lib 搜索补 `capture-a11y-dump.txt`/`baseline-a11y-dump.txt` |
| 2 | `screen_bbox` 的 `--region` 是 `X,Y,W,H`（不是 x0,y0,x1,y1），原场景 `0,0,1013,634` 只截局部 | 场景改 `0,80,3040,1824`（PNG 原生像素，排除顶栏时钟） |
| 3 | `screen_bbox --base after` 只找 `baseline-*.png`，找不到 capture 帧 | `resolve_frame` 允许 base 回退 `capture-<name>.png`（frame 同样双向回退） |
| 4 | `no_log` 不按 `--comm` 过滤且混读 dmesg 段，命中 phosh 的 AT-SPI `assertion`（非 phoc） | 仅扫描目标 `source` 段；给了 `--comm` 时只匹配 `comm[pid]:` 行 |
| 5 | 场景把正断言放在 `negative-control` 之后被 runner 归入 neg 段 | 正断言移到 `negative-control` 之前（三个样例场景均修） |
| 6 | 按钮/坐标场景未恢复 UI（打开 app 后留在前台） | runner 支持 `restore <adapter|device-ctl> <args...>`；场景用 `restore device-ctl kill-by-name gnome-control-c --yes` 关窗回网格 |
| 7 | action 返回 rc=4（BLOCKED）被 runner 记成 FAIL（`action_fail` 抢先） | rc=3/4 只置 `blocked_reason`，不置 `action_fail` |
| 8 | `sensorproxy-mock.sh up` 在目标目录不存在时 `device-ctl put` 失败（`.dctl-new` 同目录） | `up` 先远端 `mkdir -p $DEV_DIR` 再 put |
| 9 | `sensor.sh` 骨架未接替身；无 claimer 时无法区分「链路通但无消费者」 | 委托 `sensors-userspace/scripts/sensorproxy-mock.sh`；emit 输出 `claimers=0` 时 action 返回 rc=4 BLOCKED 并把原因落进 `inputs/sensor-*.json` |

## 2. 真机命令与读数

```sh
device/scripts/fixture-run.sh --selftest                         # 25/25 PASS
python3 device/fixtures/asserts/assert_lib.py --selftest         # 36/36 PASS
python3 device/fixtures/runner/fixture_runner.py --validate-only device/fixtures/scenes/*.scene  # 3/3 VALID
device/scripts/fixture-run.sh device/fixtures/scenes/touch-smoke.scene --allow-input --layer L1       # rc=0 PASS
device/scripts/fixture-run.sh device/fixtures/scenes/rotate-4dir.scene --allow-input --layer L1       # rc=4 BLOCKED
device/scripts/fixture-run.sh device/fixtures/scenes/inhibit-boundary.scene --allow-input --layer L1  # rc=4 BLOCKED
```

`touch-smoke` 实测断言：`screen_bbox` ratio=0.999917（pre→after）；`a11y --grep 设置` matched=2；
`no_log comm=phoc hits=0`；`prop wlr-randr.transform=270`；阴性空白点 ratio=0.000110；`exit_restore` 15 字段 0 diff。

`rotate-4dir` 实测输入：`sensor-1.json` 记录 `emit_rc=0`、`rc=4`、`blocked=no-claimer: ... claimers=0`；
`restore/restore-sensor-teardown.log` 为 `restore_active=active / restore_has_accel=b true / restore_proc=1 / mock_proc=0 / down=OK`。

## 3. 设备基线恢复读回

- 结束时 `device/scripts/device-ctl who` = 在线（Linux b 槽），内核/boot_id 同测前；`device-lock.sh --status` = free。
- `readback-restore.sh` 15 字段基线 vs 恢复一致（touch-smoke/rotate-4dir/inhibit-boundary 三场景均 `BASELINE_MATCH`）：
  `outputs=DSI-1`、`geom=1904x3040`、`transform=270`、`scale=3.199219`、`ps_phoc=1`、`ps_phosh=1`、
  `ps_iio_sensor_prox=1`、`ps_pipewire=2`、`ps_wireplumber=1`、`dev_uinput=1`、`dev_uhid=1`。
- 现场额外复核：`systemctl is-active iio-sensor-proxy`=active、`HasAccelerometer=b true`；`/tmp/sensorproxy-mock` 已清；
  屏幕回到应用网格（overview）；未写任何分区/内核/系统包文件。

## 4. 未解 / 不在本轮范围

- `rotate-4dir` 的 phosh 旋转端到端仍未证实：当前在役 phosh 会话不 `ClaimAccelerometer`（`claimers=0`），
  需要 phosh !2018 夹具或显式开启传感器消费的前置后再跑；不把 L1 替身发射冒充「phosh 已旋转」。
- `inhibit-boundary` 的 KEY_POWER 边界未上机：待 P1-1（`uinput-power` 交叉构建 + `key-input power` 接线）。
- `sensor jitter/delay/silence` 适配器参数尚未暴露（替身 `--jitter/--delay-ms` 已有）；真 SSC/加速度计硬件通路未验证。
- 物理触摸控制器/压力（L3 HIL）未执行；本轮所有场景标签固定 `physical_residual=unverified hil=not-executed`。
