# phosh #1165 account1009 意见 — 仅本地讨论（公开回复已撤回）

- 触发：`World/Phosh/phosh#1165` 上 account1009 note `2975317`（2026-12-23T20:34:32Z）向 @guidog 提问：是否真的需要三档模式、两档（`off` 等价 `sensor-suggest`）配合 timers 是否足够。
- 裁定（用户 2026-12-24）：该提问是对着 guidog 的，不代答；**仅本地讨论**。
- 公开动作已撤回：此前误发的我方 note `2975394`（`2026-12-24T00:52:14.696Z`）已通过 API `DELETE .../issues/1165/notes/2975394` 删除，返回 **204**；随后 `GET` 该 note 为 **404**，notes 列表中已不存在。
- 同步清理：`device/versions/upstream-gate/records.tsv` 该行已移除；对应 receipt/草稿/回读件已删；`receipts/latest.json` 回退到发送前版本。

## 本地判断（不对外）

- 当前 !2018 三档枚举 `off` / `sensor` / `sensor-suggest` 来自 guidog note `2959715` 的方案；`off` 会释放加速度计（fork 分支 `src/rotation-manager.c:398`），`orientation-lock` 在任何档都释放，因此把 `off` 并入 `sensor-suggest` 会改变“关闭自动旋转时仍占用传感器”的行为。
- account1009 说的 timers 保护已经在 !2018 中：hold 300 ms、expire 5000 ms（`src/rotation-suggestion.c:40-41`）；他把 Android 的“锁定仍显示建议”语义套到 phosh 的 `orientation-lock` 上，而 guidog note `2959706`/`2959715` 明确 “lock really means don't rotate ever”。
- 是否合并为两档属于维护者设计决定；后续如 guidog 在 #1165/!2018 要两档，再改代码。本轮不外发、不改 !2018。

## 背景澄清（2026-12-24 本地复核）

- `phosh#1165` 不是我们开的：author=`Roshan-R`，创建 `2025-01-03T12:05:25Z`；`tpikonen` 2026-03-24 提过 Sailfish「按住屏幕阻止旋转」方案。我方首次参与是 note `2953074`（2026-12-01），提出 Android 式旋转建议；实现件是 opened `phosh!2018`（branch `rotation-suggestion`，head `aed8d787`）。
- 我方的原始三问：独立 layer surface / 只读 `suggested-transform` 属性 / 是否要 gsettings+pm-s；提出时还没真机验证。
- 实际落地修正：iio-sensor-proxy 只有离散 `AccelerometerOrientation`/`AccelerometerTilt` + Claim/Release，没有角度/停留 API ⇒ 改为方向变化 + 300 ms hold + 5 s expire timer；按钮用 `PhoshRotateButton`/`PhoshLayerSurface`；`PhoshRotationSuggestion` 负责状态机；`rotation-manager` 暴露只读 `suggested-transform`；无 gsettings 开关。

## guidog 的偏好/约束（逐条）

| note | guidog 要什么 | 设计含义 |
|---|---|---|
| 2953857 | 独立 layer surface；`suggested-transform` 属性可以做，但不做可配置（以后确认类直接恒 TRUE）；补测试；别猜 iio-sensor-proxy API | 落 phosh shell 内核，不落 p-m-s；不加开关 |
| 2958629 | 可以直接开完整 MR；人写、工具 review；真搞懂代码 | 欢迎功能，但人要能解释每处 |
| 2959358 | 「flipped wording」不只是措辞，是 LLM 交互方式 | 不接受代答/糊弄 |
| 2959706 | `orientation-lock` 开着就绝不该出按钮（语义=never rotate） | 不能把 lock 当 suggestion 开关 |
| 2959715 | 展开 `PhoshRotationManagerMode` 为 `off` / `sensor-auto` / `sensor-suggest`；boolean 不够；新增第 4 档只加枚举；lock 恒释放传感器 | 模式=传感器策略；lock 是独立否决层 |

## 模式定义分析

- 合理的 3 档（当前 !2018）：`off`=手动、不 claim 传感器；`sensor`=claim 并按方向自动应用；`sensor-suggest`=claim 但只发 suggestion（300ms hold / 5s expire），点击才应用，仍允许手动 `set_transform()`。
- 独立的 `orientation_locked`（legacy g-s-d 属性）在任何档都释放传感器并隐藏 suggestion；它不是「是否显示建议」的开关，否则会重演 Android 语义混淆。
- 为什么不能直接压成 2 档：`off` 与 `sensor-suggest` 的差别不是 UI/timer，而是 sensor 是否 claim（功耗/唤醒）以及是否存在「用户明确不要自动旋转、也不要建议」的状态；若把 `off` 并入 `sensor-suggest`，要么一直 claim sensor，要么得重定义 `orientation-lock`（且与 guidog 2959706/2959715 明确要求冲突）。
- UI 层可以继续收敛（quick settings 长按轮转、短按语义、文案），但后端状态模型按 guidog 的三值枚举最干净；以后加第 4 档只加枚举值和两处 switch，不做 2^n 布尔矩阵。
- 若维护者最终拍板 2 档，改动点在 `PhoshRotationManagerMode`、`claim_or_release_accelerometer()`、`quick-settings` 轮转与对应单测；在 guidog 表态前不动 !2018。

## account1009 身份与评论评估（公开 GitLab 元数据）

- 公开资料：username `account1009`，name `Enrico`，user id `170775`，无 bio/邮箱/机构公开字段；不是 World/Phosh 维护者（phosh 项目 authored issue 仅 #1364 一条且同日关闭，authored MR=0；stevia 有 opened MR !291；fork 了 stevia/gnome-contacts/loupe/libshumate）。活动集中在 GNOME 用户态项目评论（Loupe/screenshots、libfeedback、PipeWire 等），属于活跃社区用户/贡献者，不是维护者/评审人。
- 评论 note `2975317` 明确 `@guidog` 发问，是产品体验建议：Android 上 off 也等同 suggest，靠 timers 防误触/遮挡，两档更不易混淆；案例是 Pipeline 看视频。体验论点成立，但把 Android「锁定仍建议」与 phosh legacy `orientation-lock`（never rotate）混为一谈，且未覆盖 sensor claim/功耗与 guidog 的三档枚举要求。
- 因此不代 guidog 回复，仅本地记录；等维护者自己回答或明确要两档后再改实现。

## 基于 iio-sensor-proxy 3.9 调查的 phosh 侧优化（2026-12-24）

证据：peer 报告 `sensors-userspace/reports/iio-sensor-proxy-contract-20261224.md`（3.9 tag 源码 + 设备只读版本 3.9-1）。

关键边界：3.9 只有离散 orientation/tilt + Claim/Release；没有采样率、阈值、trigger、one-shot、角度 API。claim 按 sender 引用计数，首个 claim 才启动硬件且 D-Bus 回复延迟到首读数；release 仅最后一个客户端触发停硬件；daemon 不感知 blank/lock/suspend。本机 SSC accel 为固件 continuous 固定 rate；IIO buffer 最低 10 Hz；poll 固定 700/800 ms。3.9-1 还有 #437/#441 与 libssc 0.4.4 同步等待挂起风险，频繁 Claim/Release 有风险。

phosh 侧可做（按优先级）：
1. **P0：把 claim 触发条件与按钮可见性统一**。当前 `should_hint()` 只看 orientation_locked/blanked/mode；按钮在 `PHOSH_STATE_LOCKED` 也隐藏，但亮屏锁屏仍 claim。建议在 `sensor-suggest`（以及 phone 的 `sensor`）下增加 lockscreen release，并同步 reset suggestion；注意 tablet `sensor` 模式锁屏仍可能自动旋转，不能一刀切。
2. **P0：修 claim/release 异步竞态与陈旧缓存处理**。Claim 回复延迟到首读数，Release 不清理 daemon 缓存属性；现有 `on_accelerometer_claimed()` 用立即缓存 orientation 更新建议/match。建议加 claim generation/epoch（丢弃过期回调、取消在飞 claim），release 时清 suggestion；首次 claim 后只接受新鲜 orientation 事件，不用旧缓存立即出按钮/应用旋转。
3. **P1（需测）：Locked/Blank 切换防抖**。如果实测 unlock/blank 往返触发频繁 open/close，可对 claim/release 做短合并（注意仍要让 release 及时生效），降低 #437/#441/libssc 风险；这不降稳态功耗，只减少生命周期次数。
4. **P1：claim 失败/超时保护**。3.9-1 claim 可能因 SSC/libssc 卡住；给 D-Bus claim 调用加超时/错误处理，失败时保持 `claimed=FALSE`，等下次状态变化再试，避免状态机卡死或循环重试。
5. **不可做/不要做**：占空比周期 Claim/Release（首读数延迟 + 3.9-1 竞态/挂起风险大）；suggestion 过期后 Release（之后无新事件，建议永不重现）；在 phosh 伪造降采样（无 API，SSC 固件固定）；把 `sensor-suggest` 常驻 claim。
6. **上游需求（非 phosh 可解）**：采样率/poll 控制、one-shot/阈值 trigger、角度/原始向量 API（iio-sensor-proxy #378/#357/#434），以及 #437/#441、libssc 等待修复。

一句话协定：phosh 只优化 claim 生命周期（何时 claim/release、首读数与陈旧缓存、失败/竞态），不假装能控制采样率；3.9-1 上避免高频 claim/release，所有降采样/低功耗触发需求走上游。
