# phosh / 传感器线上机实验进度梳理（2026-12-24）

> 范围：2026-12-22 至 2026-12-24 的 phosh 桌面与 iio-sensor-proxy/libssc 实验；详细读数/命令见各原始报告，本文只保留当前状态与待办。

## 0. 一页结论

| 路线 | 状态（已上机 / 未证实 / 未上机） | 关键数字（读数） | 下一步 |
|---|---|---|---|
| phosh !2018 P0 + P1 | **已上机**（P0/P1 核心路径 PASS；物理旋转与 tap PASS；偶发方向滞后未归因） | build 993/993 + 2/2 PASS；全量 meson 46/50（4 项基线同失败环境缺口）；物理旋转建议 left-up 6/right-up 7/bottom-up 2、tap accepted 9；P1 横屏全屏 app inhibited=1/claimed=0 → 关闭恢复 | 等上游 review；默认锁屏策略列设想方案交 guido（`phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224/lockscreen-policy-options.md`）；偶发方向滞后另立任务 |
| iio-sensor-proxy / libssc 采样率与 on-change | **已上机**（设备结论明确） | accel 固件 attributes continuous/25 Hz；请求 5/1 Hz 实测仍 ≈25 Hz；请求 100 Hz 实测 99.68 Hz 但回执仍打 25 Hz；on-change 返回 Message 130 `0803`、0 测量、`open_sync` 挂起 rc=124；ALS 自然 on-change 无事件同样 0 测量 | ① Message 130/`0803` 语义解码（researcher，t-20261224-5b1709）；② 快速 Claim+Release 25 s 超时归因（researcher，t-20261224-b570a3）；③ libssc 可配 rate/stream-type 能力缺口是否上游化 |
| iio-sensor-proxy 上游评论 | **已外发** | #378 note `3876319` + 固件补充 `3876521`、!383 note `3876321`；门禁 rc=0 | 等上游回复；无外发待办 |
| pms !418 a11y 复验 v3 | **已上机**（5/5 PASS） | ②④⑤⑧ + `dpkg -V` 全 PASS；标题两行墨迹 `137–182 / 193–230`，`Gtk-CRITICAL=0`；Reset 点击写回 `force-adaptive=@as []` | 等 guidog 复核；MR 已开 Draft |
| App 网格首滑抖动 A/B | **已上机**（单枚隔离完成，n=3/臂） | 组合 max gap 中位 24.2ms（18.2–36.4）；仅 !2007 84.8ms（18.2–90.9）；仅 #607 24.2ms（24.2–187.9）；base 242.4ms（66.7–363.6）；恢复原版 sha `8f6dc44b` | 无录屏/人眼复核（未证实）；等 phosh 0.60 退役本地回移件 |
| phosh !2005 power save | 上游已合入（2026-12-23 marge-bot `75412416`） | 设备包仍 0.59.0-1+b1 未含 | phosh>=0.60 后撤本地回移补丁 |

## 1. 原始报告与证据指针

- phosh !2018 P0/P1 真机读数：`phosh/shell/phosh-2018/reports/phosh-2018-intent-device-test-20261224.md`、`phosh/shell/phosh-2018/reports/phosh-2018-p1-device-test-20261224.md`；补丁与 MR 描述：`phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224/`。
- iio-sensor-proxy 契约：`sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md`；libssc 调查：`sensors-userspace/reports/libssc-sample-rate-research-20261224.md`、`sensors-userspace/reports/libssc-firmware-sample-rate-research-20261224.md`；固件上机实验：`sensors-userspace/reports/libssc-firmware-rate-device-test-20261224.md`。
- iio 上游评论草稿/门禁/回读：`sensors-userspace/drafts/iio-sensor-proxy-upstream-20261224/`（`SENT.md`、`receipt-378.json`、`receipt-383.json`、`receipt-378-firmware-followup.json`）。
- pms !418：`phosh/pms/pms-418/reports/pms-mr418-a11y-device-reverify-20261223.md`；App 网格抖动：`phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-20261223.md`；!2005：`phosh/shell/phosh-2005/reports/phosh-2005-merged-20261223.md`。
- 设备清理：iio/libssc 实验后临时 `/tmp/ssc-rate-exp` 已随重启清空；hexagonrpc 实验线已恢复 `ssc-udp-relay`、`iio-sensor-proxy`、生产基线（见 `kernel/sensors/reports/hexagonrpc-pr31-refactor-20261224.md` §4）。

## 2. 待下一轮测试 / 子代理调研

1. **上游待裁**：默认锁屏策略留给 guido；本仓只列设想方案（`phosh/shell/phosh-2018/drafts/phosh-2018-intent-20261224/lockscreen-policy-options.md`，t-20261224-a5be76）。
2. **调研已完成**：① iio 3.9-1 同 tick Claim+Release 25 s 超时已定位到 3.9 延迟应答数组未排空（t-20261224-b570a3）；② Message 130 解码=`SNS_STD_ERROR_EVENT`（0803 INVALID_TYPE / 0802 NOT_SUPPORTED），上游化建议落 libssc（t-20261224-5b1709）。
3. **App 网格单枚隔离已完成**：见 `phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-single-patch-20261224.md`（人眼/录屏复核未证实）。
