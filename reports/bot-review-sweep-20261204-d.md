# 机器人评审全扫 · 2026-12-04（d 轮 / 第九轮 lane A · A2）

## 跑法与时间点

- 执行者：lane A lead（L1 自跑，只读，零外发，不碰设备）。
- 起止：`2026-12-04T05:14Z` → `2026-12-04T05:38Z`（UTC）；扫描窗口与 D10 d 轮一致（`02:45:03Z` → `05:42:38Z`）。
- 脚本 md5：扫描前 = 扫描后 = **`5d571ab8aa527978aca8288718a46d2d`**（`scripts/bot-review-check.py`，`git diff` 对该文件为空 ⇒ 已是 HEAD `612d4ddd44` 的版本）。与 c 轮记录值 `42e2d6ecb61efeb10bc0fbf00a67ce5d` **不同**（c 轮当时读的是未提交态）；本轮全部读数只对 `5d571ab8…` 这一版负责。
- 全扫命令（空缓存强制联网，台账只读）：
  `timeout -k 10 900 python3 scripts/bot-review-check.py --series-dir patches/upstream --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)"`
- 单系列命令（v2 / v6）：
  `… --series patches/upstream/drm-panel-failed-state-v5-20261204 …`、`… --series patches/upstream/drm-panel-failed-state-v6-20261204 …`
- 台账写操作（唯一一次，工具口径 `--record`；`--mark-done` 是只读别名）：
  `python3 scripts/bot-review-check.py --record a03a53c6bd7a6b3d --note "…" --done-ledger versions/bot-review-handled.tsv`

## ① 一句话结论

**self-test 39/39 PASS（rc=0）；全扫 61 个目标 / 35 个未核 / 机器人结论 61 条，登记后「未处理 = 0（High 0 / Medium 0 / Low 0）」，rc=2（扫描不完整，未核 35 条不是绿）。**
本轮实质动作：把上轮判真的 **panel v2 Medium race（`a03a53c6bd7a6b3d`）按工具口径登记为已处理**（修件 = v3/v6 目录，已于 `04:03:32Z` 实发）；本轮新出现的是 sashiko 对 **panel v3** 的 1 条 `[Low]`（纯 doc/措辞，判真，已由投递侧 lane 登记并裁决「折叠进下一版」）。

## ② self-test 读数

```
$ timeout -k 5 300 python3 scripts/bot-review-check.py --self-test
[selftest] 39/39 PASS        # rc=0
```
（c 轮 A2 报 34/34、c 轮 L1 复跑报 39/39；本轮仍 39/39，无退化。脚本 md5 已固定为 `5d571ab8…`。）

## ③ 全扫总表（三次运行的取舍）

| 运行 | net | 目标 | 未核 | 结论条数 | 未处理 | rc |
|---|---|---|---|---|---|---|
| ① 登记前（`/tmp/a2-d.log`） | 114 | 61 | 35 | 61（19H/24M/18L） | **2（0H/1M/1L）** | 3 |
| ② 登记后（`/tmp/a2-d2.log`） | 107 | 61 | 42 | 55 | 1（0H/0M/1L） | 3 |
| ③ 登记后·网络回稳（`/tmp/a2-d3.log`）**= 本轮正式读数** | **114** | **61** | **35** | **61（19H/24M/18L）** | **0（0H/0M/0L）** | **2** |

- ② 的 net 掉到 107（lore 侧 TLS `rc=35 unexpected eof` 偶发）⇒ 不作正式读数，仅作「登记后 Medium 确实消失」的旁证。
- ③ 与 ① 目标数/结论数**逐项一致**（61/61），差别只有未处理数 2→0（= 登记效果），故取 ③ 为正式读数。
- `rc=2` 的含义 = **扫描不完整**（35 个目标取不到 MID/线程），**未处理项为 0**。按工具口径「任何未核都不是绿」，本报告不把 rc=2 当绿。

## ④ `[High]` 逐条判真伪

**未处理 High = 0 条**，无需本轮判定。
已处理的 19 条 High 全在台账（`versions/bot-review-handled.tsv`，115 行；分布 = `m3-v4-20261026` ×6、`nt36536-ts-20261201` ×11（含 12-02 的 `dev_set_drvdata` 与 off-by-one）、`haptics-v3-20261118` ×1、`m3-v4` roles ×1），属历轮 lane 决策，本报告不复判。

## ⑤ `[Medium]` / `[Low]`

### ⑤-1 本轮登记：`a03a53c6bd7a6b3d`（panel v2，Medium）——判真，已修，登记已处理

- 机器人信 `<sashiko-outbox-248887@kernel.org>`，`2026-12-04T01:25:51Z`：`[Medium] drm/panel: unlocked prepared/enabled checks race with prepare_failed`（c 轮已判真，见 `reports/bot-review-sweep-20261204-c.md` §⑤ / `reports/panel-v6-sashiko-medium-race-20261204.md`）。
- **修件已实发**：`patches/upstream/drm-panel-failed-state-v6-20261204/0001-…patch`（`[PATCH v3]`，MID `<20261204040332.175830-1-…>`，patchwork **15052888** / series `1231423`，`state=new`，`04:03:32Z`）。
- **本 L1 复核修法是否真覆盖机器人三点**（读补丁 hunk，非信文档）：
  - (a) `drm_panel_prepare()` 的 `prepared` 检查已移到 `mutex_lock(&panel->follower_lock)` **之后**（补丁 `+	mutex_lock` 出现在 `if (panel->prepared)` 之前，hunk `@@ -581`）；
  - (b) `drm_panel_unprepare()` 的 `prepare_failed` 早退已进锁内，且 `!panel->prepared` 分支改 `goto exit`（统一出口） ⇒ `prepared && prepare_failed` 不再可并存，早退不再"跳过清 prepared"；
  - (c) `drm_panel_enable()` 的 `enabled` 检查同样进锁（hunk `@@ -683`），`disable()` 沿 v2。
  ⇒ **判真且已被 v3 修掉，登记为已处理成立**（台账行：`a03a53c6bd7a6b3d  -  -  真问题；v3（…）把四个 helper 的状态检查全移进 follower_lock 且 prepare_failed 早退在锁内 ⇒ prepared&&prepare_failed 不可并存…  2026-12-04`）。

### ⑤-2 本轮新出现：`b139208a0a19cd02`（panel v3，Low）——判真（纯 doc/措辞），不 respin

- 机器人信 `<sashiko-outbox-249081@kernel.org>`，`2026-12-04T04:19:24Z`（同一事件也在 INBOX UID `1723412773` 与 patchwork patch `15052888` 评论面）：
  `[Low] drm/panel: stale follower_lock doc and overly broad commit locking claim`。
- 两条主张，**我都独立核过**（基线 `~/elden-cache/src/drm-misc-next` @ `a5646fb87`）：
  1. **措辞过宽**：v3 commit message 写「All reads and writes of prepared, enabled and the flag happen with follower_lock held, which all four helpers now take…」，而 `drm_panel.c` 之外的驱动无锁读标志 —— 实例 `panel-samsung-s6e8aa5x01-ams561ra01.c:768`（`if (!ctx->panel.enabled)`）、`panel-samsung-sofef00.c:179`（`if (!ctx->panel.prepared)`）、`panel-synaptics-tddi.c:59`、`panel-anapass-ana38407.c:228` ⇒ **成立**（回调内读，实践无害，但使绝对化声明为假）。
  2. **kernel-doc 未同步**：`include/drm/drm_panel.h:253-258` 的 `@follower_lock` 仍只有 "Lock for followers list."，本系列只补了 `prepare_failed` 的 doc（补丁 `@@ -280` 段）⇒ **成立**。
- **处置（不属本 lane 执行，仅登记并核裁决）**：v3 才发出 0.3 h、且 Krzysztof 12-02 已因「一天五版」摘过件 ⇒ **不为这条 Low 立即 respin**，折叠进下一次由人类评审触发的那一版（v4 改动面 = `drm_panel.h` doc 一处 + message 第三段收窄）。
  该裁决已由 v3 投递侧 lane 于本轮写入台账（`versions/bot-review-handled.tsv` 第 116 行，note 引 `reports/panel-v3-send-rereview-20261204.md` §4.1/§5），本轮扫描因此把它读作「已处理」。**我复核后认同该登记**（判真、有明确落点、不假装已修）。风险：若 v4 迟迟不出，这条会一直是"已登记但未修"，下一轮起报告须保留此标注（见 §⑪ 第 4 条）。

## ⑥ 台账 key 迁移债（`--key-migration-audit`）

```
$ timeout -k 10 900 python3 scripts/bot-review-check.py --series-dir patches/upstream \
    --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)" --key-migration-audit
# 汇总：台账 key 112 个；新口径命中 57；仅旧口径兑住 0；无法映射（台账 key 本轮无结论兑到）9
```
| 项 | 数值 | 含义 |
|---|---|---|
| 台账 key 总数 | **112**（文件 115 行，含 3 行历史注释/空行口径差） |
| 新口径命中 | **57** | 台账里仍是**旧口径 key 写法**、但本轮已能用新口径 key 兑住 ⇒ **可机械重写收敛**（`--record` 新 key + note 记 legacy，与 12-03 已做的 51 行同法） |
| **仅旧口径兑住** | **0** | c 轮是 51/56 ⇒ **「只靠旧 key 兜住」的债已清零**，入口 mid 变化不会再造成全扫假红 |
| 无法映射 | **9** | 台账 key 本轮无对应结论（这些系列本轮未核到，含 lore 瞬断与无 MID 目录）⇒ 不是丢失，是没扫到 |
| 当时未处理 | 2 | 即 ⑤-1 与 ⑤-2（⑤-1 已在本轮登记后归零） |

- **结论：key 迁移债剩 57 行「旧写法可机械收敛」+ 9 行「本轮未核，无法判定」；阻塞型债（仅旧口径存活）= 0。**
- 该 audit 运行本身 net=89（lore 瞬断致未核 60），故其**条数统计只用于迁移映射表**，正式计数取 §③ 的第 ③ 次运行。

## ⑦ 未核名单（35 条，照抄工具输出；一律「取不到 MID/线程」，**不是「无机器人回复」**）

```
patches/upstream/ath12k-bdf-20261201            patches/upstream/m4-camss-fixes-20261029
patches/upstream/board-dts-conformance-20261201 patches/upstream/m4-camss-series-20261029-v3
patches/upstream/board-dts-pending-20261202     patches/upstream/m4-camss-v2-20261031
patches/upstream/camss-csiphy-24-v2-20261117    patches/upstream/m6-b5-v2-20261102
patches/upstream/camss-drop-contiguous-20261113 patches/upstream/phoc-im-keyboard-grab-2026-10-18
patches/upstream/camss-icc-20261031             patches/upstream/pstore-ram-initrd-overlap-20261116
patches/upstream/charger-icl-20261125           patches/upstream/q28-dispcc-v2-20261029
patches/upstream/dispcc-reset-v2-20261113       patches/upstream/rebase-20261204
patches/upstream/dsi-phy-muxes-v2-20261116      patches/upstream/sm8750-battmgr-silent-success-20261202
patches/upstream/elden-dts-v12-20261201         patches/upstream/sm8750-eas-capacity-20261202
patches/upstream/iris-rc5-20261130              patches/upstream/wayland-navigation-intent-20261129
patches/upstream/kaanapali-tnoc-periphid-20261127 patches/upstream/wl2868c-driver-20261028
patches/upstream/kbuild-dtbinst-20261129        patches/upstream/m1-pas-dtbfw-20261027
patches/upstream/m-gic-its-claim-20261024 (*)   patches/upstream/m2-2026-10-13
patches/upstream/m2-a2-linuxnext-20261027       patches/upstream/m3-1-v5-dt-resend-20261102
patches/upstream/m3-3-2026-10-13                patches/upstream/m3-4-2026-10-13
patches/upstream/m3-6-2026-10-13                patches/upstream/m3-dwc3-v7-20261106
patches/upstream/m3v5-fix-20261030
```
(*) `m-gic-its-claim-20261024` 本轮为「取到 MID 但线程 404」（`README.md` 内 MID），其余为「目录无 `logs/sent-*`、`.patch` 无 `Message-ID`」。

## ⑧ 与上一轮（c 轮）对照

| 项 | d 轮（本轮） | c 轮 | 变化与解释 |
|---|---|---|---|
| `--self-test` | **39/39**，rc=0 | 34/34（A2）/ 39/39（c 轮 L1 复跑） | 无退化；脚本 md5 固定 `5d571ab8…` |
| 目标数 | **61** | 60 | +1 = `patches/upstream/drm-panel-failed-state-v6-20261204/`（v3 备料→实发目录） |
| 未核 | **35** | 35 | 同集合（名单未变） |
| 结论条数 | **61（19H/24M/18L）** | 60（19H/23M/18L） | +1 条 = v3 的 `[Low]`；**另有 ±1 评级位移（1 条 Low→Medium）本轮未定因**（不涉未处理项，物料性低，留档不下结论） |
| 未处理 | **0（登记后）** / 登记前 2 | 1（Medium） | 登记前 = 老 Medium + 新 Low；登记后 0 |
| rc | **2**（仅扫描不完整） | 3 | 未处理清零后 rc 由「未处理」转为「不完整」 |
| `net` | 114 | 112 | 跟随目标数 +1 与重试 |

## ⑨ 建议后续（不属本轮执行）

| 项 | 建议 | 落点 |
|---|---|---|
| `b139208a0a19cd02`（Low，判真未修） | 折叠进 v4（`drm_panel.h` doc 一处 + message 第三段收窄）；v4 外发**需批** | `patches/upstream/drm-panel-failed-state-v6-20261204/` → 下一版目录 |
| 57 行旧口径 key | 机械重写为「新 key + note 记 legacy」（与 12-03 的 51 行同法），一次性把迁移债清零 | `versions/bot-review-handled.tsv` |
| 35 个未核目标（含 `rebase-20261204` 聚合目录） | 需要「无 MID 目录」的登记口径（或 `--patchwork-backfill` 点名系列）；否则永远 rc=2 | `scripts/bot-review-check.py`（不属本轮） |

## ⑩ 复现命令

```bash
timeout -k 5 300 python3 scripts/bot-review-check.py --self-test
timeout -k 10 900 python3 scripts/bot-review-check.py --series-dir patches/upstream \
  --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)" 2>&1 | tee /tmp/a2-d3.log
timeout -k 10 300 python3 scripts/bot-review-check.py \
  --series patches/upstream/drm-panel-failed-state-v6-20261204 \
  --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)"
timeout -k 10 900 python3 scripts/bot-review-check.py --series-dir patches/upstream \
  --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)" --key-migration-audit
md5sum scripts/bot-review-check.py
# 取证（只读 GET；MID 不带尖括号）
curl -sS --noproxy '*' -o /tmp/v6.gz -w '%{http_code} %{size_download}\n' \
  'https://lore.kernel.org/all/20261204040332.175830-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz'
curl -sS 'https://patchwork.kernel.org/api/1.2/patches/15052888/'
grep -n "follower_lock" -A4 ~/elden-cache/src/drm-misc-next/include/drm/drm_panel.h   # :253-258 仍是 "Lock for followers list."
grep -n "panel.enabled\|panel.prepared" ~/elden-cache/src/drm-misc-next/drivers/gpu/drm/panel/*.c
```

## ⑪ 残留风险

1. **35 个未核目标不是绿**：其中 34 个是「无 `logs/sent-*`、patch 无 MID」的老/M 系列目录，1 个是线程 404 ⇒ 若这些系列其实发过，仍有盲区。
2. **`rebase-20261204` 聚合目录**（多 patch 无独立 MID）按现有工具口径**永远未核**，需要工具或登记口径处置。
3. **网络瞬断会改变未核数**（本轮同一轮内出现 net=107/114/89 三态）⇒ 任何单次读数都要看 `net` 与 `未核`，否则会把「取不到」误当「没有」。
4. **`b139208a0a19cd02` 是「已登记但未修」**：若 v4 一直不出，台账会显示 0 未处理而代码 doc 仍是旧样 —— 这是登记制的固有代价，下轮报告须继续点名，不得因为 rc 变好而遗忘。
5. 本报告的计数只对 `scripts/bot-review-check.py` md5 `5d571ab8…` 这一版负责；脚本再改需重跑。

## ⑫ L1 复核（lane A lead 自跑 + 独立重跑，2026-12-04T05:3xZ）

| 项 | 命令 | 读数 |
|---|---|---|
| self-test | `python3 scripts/bot-review-check.py --self-test` | **39/39 PASS rc=0**（本报告 §② 同值） |
| 全扫（独立第二次） | 同 §⑩ 全扫命令，输出 `/tmp/a2-d3.log` | **rc=2**；`小结：61 个目标，未核 35，机器人结论 61 条（未处理 0：High 0 / Medium 0 / Low 0）` —— 与 §③ 第 ③ 行逐项一致 |
| 单系列（v6） | `--series …/drm-panel-failed-state-v6-20261204` | 1 目标 / 未核 0 / 结论 2（登记后未处理 0） |
| 登记效果 | `--record` 前后对比（`/tmp/ledger.bak` vs 现文件） | 台账 **114 → 115 行**，新增行 key `a03a53c6bd7a6b3d`（唯一位移）；Medium 由「未处理」变「已处理」 |
| md5 稳定 | `md5sum scripts/bot-review-check.py` 扫描前后 | `5d571ab8aa527978aca8288718a46d2d` 两次同值 |
| lore 取证 | `curl …/20261204040332.175830-1-…/t.mbox.gz`（去尖括号） | **200 / 6 218 B / 2 封**，末封 sashiko `04:19:24Z`（`[Low]` 原文已读） |
| Low 判真复核 | `grep` 两个原始文件 | `drm_panel.h:254-257` = `Lock for followers list.`；4 个面板驱动无锁读标志（行号见 §⑤-2） |
| 越界核对 | `git status --porcelain` | 本 lane 命中 4 个路径：`reports/bot-review-sweep-20261204-d.md`（新）、`reports/d10-monitor-20261204-d.md`（新）、`TASKS/dim/D10.md`（+1 行）、`versions/bot-review-handled.tsv`（+1 行）；`patches/**`、`TASKS/NEXT.md`、`TASKS/UPSTREAM.md`、`G1.md`、`G2.md` 本 lane 零改动（`NEXT.md`/`PITFALLS/README.md` 的 M 来自并发 lane/L0） |
