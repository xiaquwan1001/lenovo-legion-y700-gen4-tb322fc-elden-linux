# 机器人评审全扫 · 2026-12-05（第十五轮 lane b，只读常设全扫）
> **2026-12-05 精简第二轮**：本主题前序 15 篇已出仓 → `~/elden-cache/trim2/20261205/reports/`（台账 `versions/trim2-20261205.tsv`；回滚 `scripts/trim2-20261205-rollback.sh`）。

本报告只记 bot 评审机检读数与逐条判读，零外发、零改动（除本文件）。窗口口径与零外发声明以姊妹件
`reports/d10-monitor-20261205.md`（lane a）为准；本 lane 实际取证区间 = `2026-12-04T22:00Z → 22:18Z`
（= 本地 `2026-12-05 06:00–06:18 +0800`），与上一轮 `reports/bot-review-sweep-20261204-i.md`（i 轮，取证至 `13:45Z`）衔接。

## 1. self-test

- 命令：`timeout -k 5 300 python3 scripts/bot-review-check.py --self-test`
- 读数：**`[selftest] 64/64 PASS`，rc=0**（本 lane 现跑，非引用；stdout 末行原文；机读去空格形 = `64/64PASS`，与门 S1 用 `tr -d ' '` 抽出的字符串逐字相同）。
- **与上一轮对照：i 轮 `39/39 PASS` → 本轮 `64/64 PASS`（+25 例）**。成因不是本 lane 改动，而是工具本体在第十四轮收口提交里加了断言：
  `scripts/bot-review-check.py` 最近一次改动 = `a3f8595d52`（`2026-12-05 06:02:44 +0800`，「第十四轮收口：… bot key 债守门 …」）。
  **因此「39/39」不是本轮可用的对照基线**：跨轮的通过数比较口径必须带工具版本（HEAD 相同才可比）。
- 门槛判据：`gate.sh --lane b` 的 S1 用同一命令、同一形状现跑，并硬校验报告里出现同一读数 ⇒ 本节读数即门读数（见 §6）。

## 2. 全树扫（`patches/upstream`）

- 命令（与 i 轮逐字相同，未加 `--cache`/`--offline`/`--patchwork-backfill`）：
  `timeout -k 5 1800 python3 scripts/bot-review-check.py --series-dir patches/upstream`
- 跑了**两次独立单次调用**（同一命令，前台阻塞，无 sleep/轮询）：
  - 第 1 次（log `/tmp/b-xv-scan.log`，结束 `22:07:15Z`）：`rc` 未在启动方式里落盘，读数 **64 个目标，未核 37，机器人结论 61 条（未处理 0：High 0 / Medium 0 / Low 0）**。
  - 第 2 次（log `/tmp/b-xv-scan2.log`，结束 `22:18:00Z`，**rc 显式捕获**）：**`rc=2`**，读数 **65 个目标，未核 38，机器人结论 61 条（未处理 0：High 0 / Medium 0 / Low 0）**。
- **两次读数差 1（64/37 → 65/38）已定因，不是漂移**：`diff` 两次的未核清单，唯一新增行 =
  `patches/upstream/wcn7861-bt-driver-20261205`（目录 mtime `2026-12-05 06:14:29 +0800` = `22:14:29Z`），
  即**第 2 次扫描运行期间**由 lane e 新建的备料目录（无 `.patch` 也不影响判定，它有 `.patch` 但无 `logs/sent-*`、无 `Message-ID`）。第 1 次扫描开始时它还不存在。
- **未处理计数（两次一致）：High 0 / Medium 0 / Low 0**（共 0 条，61 条结论全部 `状态: 已处理`）。
  ⇒ `rc=2` 的唯一成因是「未核」（覆盖债），**不是**有未处理评审项；按判据 `rc_for()`，未核且无未处理评级时 `rc` 必为 2，**绝不报 0**，本轮读数与判据自洽。
- 「目标」定义实测（`main()` 第 1316–1321 行）：`--series-dir` 只把**含 `.patch` 的**子目录算目标。本机 `patches/upstream/*/` 共 **131** 个目录，其中 65 个含 `.patch` ⇒ 65 是上限而非全目录数（例：`wayland-nav-343-20261204` 只有 `.xml`/`.md`，自然不入目标）。

## 3. 与上一轮（`reports/bot-review-sweep-20261204-i.md`）对照

| 读数 | i 轮（`13:45Z`） | 本轮（`22:18Z`，第 2 次） | 差 |
|---|---|---|---|
| self-test | 39/39 PASS rc=0 | **64/64 PASS rc=0** | +25（工具本体改过，见 §1） |
| 目标数 | 63 | 65 | +2 |
| 未核 | 36 | 38 | +2 |
| 机器人结论 | 61 | 61 | 0 |
| 未处理 High/Medium/Low | 0/0/0 | 0/0/0 | 0 |
| rc | 2 | 2 | 0 |

- **未核 +2 的逐条定位**（两条都是「扫描时不知道查哪个 MID」，属覆盖债，不是评审债）：
  1. `arm-smmu-qcom-smr-mask-20261204`（mtime `2026-12-04 21:04:31 +0800` = `13:04:31Z`，i 轮已点名）——**i 轮记「投递后自然消解」，本轮复看：仍未投递**（仍无 `logs/sent-*`、`.patch` 无 `Message-ID`），故仍计入未核，未消解。
  2. `wcn7861-bt-driver-20261205`（`22:14:29Z`，本轮扫描期间新建，lane e 备料）。
- **结论集合 61 条逐字未变**：两次跑与 i 轮同为 61，且分档完全一致
  （`[High]` 19 = nt36536-ts 12 + m3-v4 6 + haptics-v3 1；`[Medium]` 24；`[Low]` 18），
  逐条 `key` 全部命中 `versions/bot-review-handled.tsv`（`状态: 已处理`，无一条 `未处理`）。

## 4. 本轮窗口内新增机器人结论的逐条判真伪

**结论：本轮窗口内（`13:45Z → 22:18Z`）新增的机器人结论 = 0 条**，因此没有 `[High]` 需要「真缺陷/误报」判读。
依据（三重，互相独立）：

1. **计数不变**：两次全扫 `61 条（未处理 0：High 0 / Medium 0 / Low 0）`，与 i 轮 61 条逐档相同（§3 表）。
2. **台账无新行**：`versions/bot-review-handled.tsv` 末行日期仍是 `2026-12-04`（`b139208a0a19cd02`），
   **无任何 `2026-12-05` 行** ⇒ 本轮既没有新结论被登记，也没有新结论被处置（一致性成立：有新结论就会因未被登记而计入未处理）。
3. **窗口内新增/变更的系列全部落在「无 MID ⇒ 未核」或「已发但无机器人回帖」两类**，逐条点名：
   - `wcn7861-bt-binding-20261204`（mtime `22:01:19Z`，`0001-dt-bindings-Bluetooth-…patch`）：**未外发（备料）**，无 MID ⇒ 未核。无可判内容。
   - `wcn7861-bt-driver-20261205`（`22:14:29Z`，lane e 备料）：同上，无 MID ⇒ 未核。
   - `arm-smmu-qcom-smr-mask-20261204`：同上，无 MID ⇒ 未核。
   - `drm-panel-failed-state-v8-20261204`（mtime `17:09:53 +0800` = `09:08:53Z`，早于 i 轮但在本日窗口内改动）：该目录 README 明确「**备料，零外发**」；
     工具按 README 里引用的维护者 MID `<20261204090459.1019182-…>` 取到线程并扫描，**0 条机器人结论** ⇒ 无新项。
     （微判读：该 MID 是*人类*维护者线程，不是已发补丁线程，所以「0 条」不等于「v8 已发且无回帖」；v8 尚未投递，这一点与 README 自述一致，不是我方漏扫。）
   - `wayland-nav-343-20261204`：不含 `.patch`，按 `main()` 定义本就不是目标（非内核补丁系列）；其证据面（fd.o `wayland-protocols#343` 讨论）由 lane 各自取证，不在本工具射程内。

### 4.1 存量 19 条 `[High]` 的处置状态（只读复核，非本轮新增）

全部 `状态: 已处理`，且台账行都带可指认的处置证据；抽查最近一条 `[Low]` 做台账-现实一致性对账：
`[Low] drm-panel-failed-state-v6-20261204`（`mid=20261204040332.175830-1-…`，`bot-mid=sashiko-outbox-249081@kernel.org`，
`key=b139208a0a19cd02`，「drm/panel: stale follower_lock doc and overly broad commit」）→ 台账同行记
「真问题但纯 doc/措辞…裁决 = 折叠进下一次由人类评审触发的那一版（v4 改动面 = `drm_panel.h` doc 一处 + message 第三段）」，
与 `patches/upstream/drm-panel-failed-state-v8-20261204/README.md`「相对 v3 只有两处」逐条对应 ⇒ **台账未虚记**（判读：interpretation，基于两处文本互证，未上机/未发信）。

## 5. 台账动作

- **零写入**。本轮未调用 `--record` / `--mark-done` / `--write` / `--migrate-keys`；`versions/bot-review-handled.tsv` 未被修改（末行日期仍 `2026-12-04`）。
- 理由：无新增结论 ⇒ 没有「已确证处置完」的 key 可登记；未处理 0 ⇒ 也不需要任何补登记。旧行一字未动。
- 工具自动落到仓内账（stdout 首行）：`[台账] 未指定 --done-ledger ⇒ 用仓内 versions/bot-review-handled.tsv`；另有一行 `--write 只配 --migrate-keys 使用` 属无害提示（本 lane 未给 `--write`）。

## 6. 门禁现跑（`gate.sh --lane b`）

见 §7「门禁读数」。

## 7. 结论与门禁读数

**本轮 bot 面零待办**：self-test `64/64 PASS`（rc=0）；全扫 **`rc=2`**，65 目标 / 未核 38 / 结论 61 / **未处理 0（High 0 / Medium 0 / Low 0）**；窗口内新增机器人结论 **0 条**（无 `[High]` 需判读）；台账零写入。

- `bash .pi/plans/2026-12-05-第十五轮-门禁拆分与上机复验/gate.sh --lane b` → **rc=0**（A1 报告结构 / S1 self-test 现跑读数与报告一致 / X1 桩报告判红，三条全绿）。
- 残留：未核 38（覆盖债）不因本 lane 消解；消解路径 = 给备料目录补 `logs/sent-*`，或投递后 `Message-ID` 落 `.patch` 头。
