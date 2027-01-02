# iio-sensor-proxy（`hadess/iio-sensor-proxy`）

## 2027-01-02 复核

[!415 启动时序与讨论](../../reports/iio-415-20261230.md)：Sicelo [回复 Jan 并结束旧线程](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/415#note_3885779)。不重开；Guido 3 条未解，仅为[启动超时和第二实例](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/415#note_3882245)保留[未发备稿](../upstream/polish-pack-20261230/iio-415-3882245.md)。不投重复补丁。

## 历史快照（2026-12-21）

- 上游：<https://gitlab.freedesktop.org/hadess/iio-sensor-proxy>（project id `5287`，默认分支 `master`）。
- `master` HEAD：`ca0d5b08bd64`（2026-10-18，CI 更新）。
- issue **#441**：`opened`，`updated_at=2026-12-21T09:13:28.320Z`，`user_notes_count=2`：
  - `sicelo` 2026-12-15T20:18:48Z（提到已有多个方案）；
  - `xuqianhui` 2026-12-21T09:13:28Z（我们的回帖 note `3870789`，正文与 `SENT-441.md` 一致）。
- 既有同题 MR：`!415`（janbrummer，`opened`，2026-12-07，`iio-sensor-proxy.c: Fix race condition during boot`，维护者偏好方向）；`!407` merged 等。issue #437（早 claim 不重放）open。
- fork：`xuqianhui/iio-sensor-proxy`（id `29553`）**已存在**。
- **前轮裁定（2026-12-21，`SENT-441.md`）**：`#441` 与本地方案功能等价（h4rm00n/Duskward 补丁 +21/-4；`!415` +40/-35），判定**已重复、不再外发、不开 MR**；历史 0001、ALS 0002–0003、v2/0001 当时一并列为「夹带其他主题，不投」。

## 本地补丁分类（原目录：`kernel/sensors/patches/iio-sensor-proxy-20261128{,-v2}/`）

| 补丁 | 内容 | 分类 | 是否可投 | 判据 |
|---|---|---|---|---|
| `20261128/0001-claim-race-defer-Claim-until-discovery-finished.patch` | 发现前 Claim 挂 pending，发现后转真 claim，真不存在回 `NOT_SUPPORTED` | **重复/同题竞争** | 否 | 与 #441（启动期 claim 重入）、MR `!415`（boot race）、#437 同题；前轮裁定不投 |
| `20261128/0002-light-deadband-rate-limit-light-level-reports.patch` | ALS deadband `max(20 lux, 5%)` + 限流 | **产品/设备策略特例** | 否 | 阈值/节流策略来自本机光感行为，非通用缺陷；上游不会以设备经验值接收 |
| `20261128/0003-light-smoothing-median-ema.patch` | median(5)+EMA(0.2)+hysteresis | **产品/设备策略特例** | 否 | 同上（且叠在 0002 上） |
| `20261128-v2/0001-ssc-guard-null-error-message.patch` | 4 个 `drv-ssc-*.c` 共 11 处 `error ? error->message : "UNKNOWN"` | **defensive fix（本地留档）** | **否（用户 2026-12-21 裁定：#441 已判重复，不发）** | 上游 `master` 代码仍无空判（本轮现查 `drv-ssc-light.c` L71/95/105）；非 #441/!415 同题（issue 搜索无重复，`GError` 0 条）；本轮实测在 `3.9` tag 与 `master` 原始 4 文件树上 `git apply --check` 均 **OK**；但前轮已判整包不投，用户 12-21 最终裁定「#441 已判重复，不发」⇒ 不投、不开 MR |
| `20261128-v2/0002-main-claim-during-driver-open.patch` | `driver_set_polling` 判空 + open 后启轮询 | **重复（#441 已含）** | 否 | 与 #441 提案的 hunk 等价/互补；裁定不投（且叠在历史 0001 上） |

- 本目录**未放补丁文件**：`#441` 已判重复、**不投/不发/不开 MR**（用户 2026-12-21 确认）；本地补丁留在原目录作部署/留档件。
- 配套 `libssc-20261221/` 3 枚补丁**不属 fd.o**：libssc 上游已迁 Codeberg（fd.o `mobile-linux/libssc` 为 404，见 `archive/20261219-reports-old/sensor-libssc-prep-20261126.md`），不在本包范围。

## 投递前置

- `#441`：**已完成回帖**（2026-12-21）；等维护者/其他方案收敛。若维护者采纳的方向需要补充数据，再按线程回复。
- `v2/0001`（唯一候选）：需用户明确重新放行；若放行，新开独立 issue 或 MR（fork 已存在），**不得**与 claim/ALS 补丁捆绑；投递前跑外发门禁。
- 不投内容（ALS 0002/0003 等）保留在 `kernel/sensors/patches/` 作本地部署件，不做上游动作。

## 证据指针

- `kernel/sensors/patches/iio-sensor-proxy-20261128/SENT-441.md`（含发帖记录、判定、去重证据）
- `kernel/sensors/patches/iio-sensor-proxy-20261128/{README.md,artifacts/dedup-441.json,artifacts/probe-441.json,reply-441-20261221.md}`
- `kernel/sensors/patches/iio-sensor-proxy-20261128-v2/{README.md,artifacts/verify-20261221.txt}`
- `kernel/daily-next/platform/reports/iio-b34-fix-analysis-20261221.md`（逐项缺陷与证据等级）
- `kernel/daily-next/platform/reports/iio-b34-history-research-20261221.md`（历史检索/上游落点）
- 本轮只读读数：`device/drafts/freedesktop-upstream-20261221/EVIDENCE/readonly-checks-20261221.md`（`#441` notes、`master` 文件、补丁 apply check）

## 待办

- [ ] 继续跟踪 [!415](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/merge_requests/415) 的启动超时与第二实例讨论。
- [ ] 用户裁定：`v2/0001` 是否单独投（建议：若要投，先在 iio 开 MR，说明触发条件来自 libssc 0.4.4 丢 GError，上游 master 亦未防；不要混入 ALS 策略）。
