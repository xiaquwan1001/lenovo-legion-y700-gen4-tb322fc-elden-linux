# phosh / 传感器线上机实验进度梳理（2026-12-24）

> 范围：2026-12-22 至 2026-12-24 的 phosh 桌面与 iio-sensor-proxy/libssc 实验；详细读数/命令见各原始报告，本文只做进度索引与下一步分类。

## 0. 一页结论

| 路线 | 状态（已上机 / 未证实 / 未上机） | 关键数字（读数） | 下一步 |
|---|---|---|---|
| phosh !2018 P0（suggestion-inhibited + Claim 竞态） | **已上机**（P0 核心路径通过；物理旋转/tap 未上机/人工门） | build 993/993 + 2/2 PASS；Claim 274/15 ms、hold 300.4–300.5 ms、expire 5.002–5.008 s、stale claim 丢弃 4 次、按钮 bbox 154×154 px / diff 2606 px；测后原版 sha `8f6dc44b` 已回滚 | ① 人工物理旋转 + tap 补测；② 裁定锁屏默认策略；③ P1 全屏 app 接 `suggestion-inhibited`；④ MR 描述更新外发（待批准） |
| iio-sensor-proxy / libssc 采样率与 on-change | **已上机**（设备结论明确；上游评论已发） | accel 固件 attributes continuous/25 Hz；请求 5/1 Hz 实测仍 ≈25 Hz（无其他客户端也一样）；请求 100 Hz 实测 99.68 Hz 但回执仍打 25 Hz；on-change 返回 Message 130 `0803`、0 测量、`open_sync` 挂起 rc=124；ALS 自然 on-change 无事件同样 0 测量 | ① 是否把固件实测补到 #378（需 user 批准 + upstream-gate）；② Message 130/`0803` 语义解码（未证实）；③ 快速 Claim+Release 25 s 超时归因（待子代理调研） |
| iio-sensor-proxy 上游评论 | **已外发**（用户批准后） | #378 note `3876319`、!383 note `3876321`；门禁 rc=0，20 PASS/1 WARN/0 FAIL | 等上游回复；无外发待办 |
| pms !418 a11y 复验 v3 | **已上机**（5/5 PASS） | ②④⑤⑧ + `dpkg -V` 全 PASS；标题两行墨迹 `137–182 / 193–230`，`Gtk-CRITICAL=0`；Reset 点击写回 `force-adaptive=@as []` | 等 guidog 复核；MR 已开 Draft |
| App 网格首滑抖动 A/B | **已上机**（组合包收敛；单枚归因未证实） | 组合包（!2007 + #607/!2022）首滑 DRM vblank max gap 90.9–97.0 ms → 30.3 ms，gaps>25 ms 3–4 → 1（两轮一致） | 单枚隔离/人眼复核（未证实）；等 phosh 0.60 退役本地回移件 |
| phosh !2005 power save | 上游已合入（2026-12-23 marge-bot `75412416`） | 设备包仍 0.59.0-1+b1 未含 | phosh>=0.60 后撤本地回移补丁 |

## 1. 原始报告与证据指针

- phosh !2018 P0 真机读数：`phosh/reports/phosh-2018-intent-device-test-20261224.md`、`phosh/reports/artifacts/phosh-2018-device-test-20261224/rotation-journal.txt`；补丁与 MR 描述草稿：`phosh/drafts/phosh-2018-intent-20261224/`。
- iio-sensor-proxy 契约：`phosh/reports/iio-sensor-proxy-contract-20261224.md`；libssc 真源调查：`phosh/reports/libssc-sample-rate-research-20261224.md`、`phosh/reports/libssc-firmware-sample-rate-research-20261224.md`；固件上机实验：`phosh/reports/libssc-firmware-rate-device-test-20261224.md`（原始日志在 `phosh/reports/artifacts/libssc-firmware-rate-20261224/`，按仓规不入库）。
- iio 上游评论草稿/门禁/回读：`phosh/drafts/iio-sensor-proxy-upstream-20261224/`（`SENT.md`、`receipt-378.json`、`receipt-383.json`）。
- pms !418：`phosh/reports/pms-mr418-a11y-device-reverify-20261223.md`；App 网格抖动：`phosh/reports/ux-app-grid-jitter-20261223.md`；!2005：`phosh/reports/phosh-2005-merged-20261223.md`。
- 设备清理：iio/libssc 实验后临时 `/tmp/ssc-rate-exp` 已随重启清空；hexagonrpc 实验线已恢复 `ssc-udp-relay`、`iio-sensor-proxy`、生产基线（见 `kernel/sensors/reports/hexagonrpc-pr31-refactor-20261224.md` §4）。

## 2. 待下一轮测试 / 子代理调研 / 外发批准

1. **人工门（真机物理动作）**：phosh !2018 物理旋转触发 `normal/left-up/bottom-up` 与抖动翻转、按钮 tap（taskboard `t-20261224-3ffa1c`）。
2. **人工门（产品裁定）**：默认锁屏下 `suggestion-inhibited=FALSE` 是否抑制建议/释放传感器（taskboard `t-20261224-a5be76`）；报告实测锁屏仍 claim 并走建议状态机（按钮被遮挡）。
3. **待批准外发**：phosh !2018 MR 描述新草稿 `phosh/drafts/phosh-2018-intent-20261224/mr-description.md` 未发；上次门禁 rc=1（41 行 > 硬线 22 行），需压缩后重跑 `upstream-gate` 并由用户确认（taskboard `t-20261224-15f26f`）。
4. **子代理调研**：① iio 3.9-1 同 tick Claim+Release 可挂 25 s（`Failed to claim accelerometer` 3 次，迟到回包判 stale；与 #437/#441 关系未证实，taskboard `t-20261224-b570a3`）；② Message 130 `0803`/`0802` 语义与固件是否支持更低 rate/操作模式（当前未证实，设备侧只证实连续 25 Hz 被钳制与 on-change 建流失败）；③ libssc 是否需要上游化“可配 sample-rate/stream-type”能力缺口（先查上游/讨论，未提 PR）。
5. **待批准外发**：是否向 iio #378 追加本轮固件实测读数；若发须重新 `upstream-gate` + 用户确认（本轮未发）。
6. **代码线**：phosh !2018 P1（独占横屏全屏 app 前台接 `suggestion-inhibited`，taskboard `t-20261224-81e2f3`）；App 网格抖动单枚补丁隔离/人眼复核（未证实）。
