# 机器人评审全扫 · 2026-12-04（g 轮 / 第八轮 lane A）

## 跑法与时间点
- 执行者：lane A worker A2（只读，零外发，不碰设备）。
- 本轮起止：2026-12-04T10:46:14+08:00 至 ~10:49:20+08:00。
- `scripts/bot-review-check.py` md5：扫描前 `42e2d6ecb61efeb10bc0fbf00a67ce5d`，扫描后同值（本轮扫描途中未被改动）。与 f 轮相比 self-test 从 24 题变 34 题 ⇒ 脚本在本轮之前（f 轮之后、本 g 轮之前）已被改过（A3 工作面）；本轮全部读数基于 md5 `42e2d6ec…` 这一版。
- 全扫命令（空缓存强制联网）：
  `python3 scripts/bot-review-check.py --series-dir patches/upstream --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)"`，日志 `/tmp/a2-sweep.log`。
- 面外网补充取证（只读 GET）：lore `t.mbox.gz`（panel v2 线程）、patchwork API `/api/patches/15052584/`、`/api/patches/15051099/comments/`。

## ① 一句话结论
全扫 **rc=3**：60 个目标、35 个未核、机器人结论 60 条，**未处理 1 条 = Medium 1（High 0 / Low 0）**——即 panel v2 上 sashiko 12-04T01:25:51Z 新留的 race/Medium，判定见 §4/§6。

## ② self-test 读数
`timeout -k 5 300 python3 scripts/bot-review-check.py --self-test` ⇒ **34/34 PASS，rc=0**（f 轮为 24/24，题数 +10，系脚本在 f 轮后被人改过，非本轮改动）。

## ③ 全扫总表
| 项 | 读数 |
|---|---|
| 目标数 | 60 |
| 未核 | 35（名单 §7） |
| 机器人结论条数 | 60（High 19 / Medium 23 / Low 18） |
| 未处理 | **1：High 0 / Medium 1 / Low 0** |
| 数据来源 | net=112 |
| rc | **3**（有未处理 Medium/Low；注：另有 35 未核 ⇒ 扫描不完整，任何未核都不是绿，但 rc 优先级被未处理抢占） |
| 唯一未处理 | `drm-panel-failed-state-v5-20261204` key `a03a53c6bd7a6b3d`，sashiko `[Medium] drm/panel: unlocked prepared/enabled checks race with prepare_failed` |

## ④ `[High]` 逐条判真伪
**未处理 High = 0 条**，无需判定。已处理的 19 条 High（m3-v4×6、nt36536-ts×11、haptics-v3×1、m3-v4 roles×1）均在台账 `versions/bot-review-handled.tsv`（114 行）中，属 lane 决策已登记，本报告不复判。

## ⑤ `[Medium]` / `[Low]`
**未处理 Medium（1 条）——panel v2，key `a03a53c6bd7a6b3d`**
- 机器人信 MID `<sashiko-outbox-248887@kernel.org>`，Date 2026-12-04T01:25:51Z；评级原文首行：`- [Medium] drm/panel: unlocked prepared/enabled checks race with prepare_failed`。
- 主张拆三点：(a) `drm_panel_prepare()` 在拿 `follower_lock` **之前**读 `panel->prepared`、锁内不复查 ⇒ 并发 prepare 可同时留下 prepared=true 与 prepare_failed=true；(b) `drm_panel_unprepare()` **先查 `prepare_failed` 再查 `!panel->prepared`**，命中即早退，跳过 followers/unprepare()/清 prepared ⇒ prepared 态泄漏；(c) `drm_panel_enable()` 的 `panel->enabled` 检查仍在锁外，与 disable() 竞态。
- 落点（本系列 `.patch` 内）：
  - (b) `0001-drm-panel-skip-enable-after-a-failed-prepare.patch:59-61`：`+	if (panel->prepare_failed) {` / `+		panel->prepare_failed = false;` / `+		goto exit;`（unprepare 在 `:69` 的 `if (!panel->prepared)` **之前**）。
  - (a) 是 hunk 上下文（非新增行）：`:34-35` `mutex_lock(&panel->follower_lock)` 之前主线上已有的 `if (panel->prepared)` 检查（diff 上下文 `@@ -588` 段）。
  - (c) 同为上下文：`:104` `if (!panel->enabled)`（enable 段本 patch 只在 `:82` 锁后加了 `prepare_failed` 检查，未把 `enabled` 检查挪进锁内）。
- 判定：**成立（就本 patch 引入的新行为而言）**，但严重度是「状态机错配的后果」，前置的锁外 `prepared`/`enabled` 读是主线既有代码，非本系列引入。
  - 判据：patch 实际行 `:59-61` 确实在 `!panel->prepared` 检查之前先吃掉 `prepare_failed` 并早退——若并发下 prepared=true 且 prepare_failed=true（(a) 场景，或任何驱动在 prepare 失败后主线上已把 prepared 置位的路径），unprepare 会静默跳过整个 unprepare 链且不清 prepared。这是 v2 新加的早退顺序造成的真实错配。
  - (a)(c) 作为独立缺陷属主线既有（`drm_panel_prepare()` 的锁外 `prepared` 读在 baseline 里就有，本 diff 的 ` ` 行），bot 把它当增量提是过苛，但其修复建议（把 `prepared`/`enabled` 检查挪进锁内、unprepare 的 `prepare_failed` 检查挪进 `!prepared` 分支）合理且与本系列相关。
  - 结论：**不是误报，不是过期**；需要 lane 决策（修法备好前不动）。

**未处理 Low：0 条**（无列表）。

## ⑥ panel v2 单系列
`python3 scripts/bot-review-check.py --series patches/upstream/drm-panel-failed-state-v5-20261204 --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)"` ⇒ **rc=3**，小结：1 目标 / 未核 0 / 结论 **4 条**（未处理 1：0H/1M/0L）。
- **有新评审：1 条** = sashiko `<sashiko-outbox-248887@kernel.org>`，2026-12-04T01:25:51Z（与已知事实一致），1 条 `[Medium]`，逐条判定见 §⑤（成立）。
- 另 3 条为 v1（`drm-panel-failed-state-20261203`，sashiko-outbox-248117）的结论挂在同目录，key 均已在台账 112–114 行登记为「已处理/真问题；v2 已修」。
- patchwork id `15052584`（GET 实测：state `new`，v2，2026-12-04T01:12:10Z）；lore `t.mbox.gz` 本轮 GET 成功（HTTP 200，非 404），线程含 sashiko 回信全文——**已核**，不适用「未核不判为无」。
- 注意：lore HTML 线程页（`/T/#u`）被 Anubis 反bot挑战挡（403/challenge），mbox 直取不受影响。

## ⑦ 未核名单（35 条，逐条照抄工具输出，均为「取不到 MID / 取不到线程」，非「无机器人回复」）
```
patches/upstream/ath12k-bdf-20261201
patches/upstream/board-dts-conformance-20261201
patches/upstream/board-dts-pending-20261202
patches/upstream/camss-csiphy-24-v2-20261117
patches/upstream/camss-drop-contiguous-20261113
patches/upstream/camss-icc-20261031
patches/upstream/charger-icl-20261125
patches/upstream/dispcc-reset-v2-20261113
patches/upstream/dsi-phy-muxes-v2-20261116
patches/upstream/elden-dts-v12-20261201
patches/upstream/iris-rc5-20261130
patches/upstream/kaanapali-tnoc-periphid-20261127
patches/upstream/kbuild-dtbinst-20261129
patches/upstream/m-gic-its-claim-20261024        （取不到线程：README fetch failed rc=0）
patches/upstream/m1-pas-dtbfw-20261027
patches/upstream/m2-2026-10-13
patches/upstream/m2-a2-linuxnext-20261027
patches/upstream/m3-1-v5-dt-resend-20261102
patches/upstream/m3-3-2026-10-13
patches/upstream/m3-4-2026-10-13
patches/upstream/m3-6-2026-10-13
patches/upstream/m3-dwc3-v7-20261106
patches/upstream/m3v5-fix-20261030
patches/upstream/m4-camss-fixes-20261029
patches/upstream/m4-camss-series-20261029-v3
patches/upstream/m4-camss-v2-20261031
patches/upstream/m6-b5-v2-20261102
patches/upstream/phoc-im-keyboard-grab-2026-10-18
patches/upstream/pstore-ram-initrd-overlap-20261116
patches/upstream/q28-dispcc-v2-20261029
patches/upstream/rebase-20261204
patches/upstream/sm8750-battmgr-silent-success-20261202
patches/upstream/sm8750-eas-capacity-20261202
patches/upstream/wayland-navigation-intent-20261129
patches/upstream/wl2868c-driver-20261028
```

## ⑧ 与上一轮对照
| 项 | g 轮（本轮） | f 轮（b 报告） | e 轮 | 变化与原因 |
|---|---|---|---|---|
| `--self-test` | **34/34 PASS，rc=0** | 24/24，rc=0 | 24/24 | 脚本在 f 轮后、g 轮前被改（A3 面），题数 +10 |
| 目标数 | **60** | 59 | 58 | +1 = `patches/upstream/rebase-20261204/`（新落件，目录内含 `*.patch` 但无 `logs/sent-*`、patch 无 MID ⇒ 未核） |
| 未核 | **35** | 34 | 35 | +1 = 新增的 `rebase-20261204` 取不到 MID |
| 结论条数 | **60（19H/23M/18L）** | 59（19H/23M/17L） | 56 | +1 = panel v2 上 sashiko 12-04T01:25:51Z 的新 `race/Medium`（a03a53c6bd7a6b3d），f 轮时该回信尚未被核到 |
| 未处理 | **1（0H/1M/0L）** | 3（0H/2M/1L） | 0 | −2+1：panel 20261203 的 3 个 key（50f…/49e…/f58…）f 轮后已入台账（现 112–114 行，判「真问题、v2 已修」）；+1 = 上面 panel v2 新 Medium |
| rc | **3** | 3 | 2 | 未处理 Medium 持续存在（对象换成 panel v2 新意见） |
| `net` | 112 | 111 | 109 | 跟随目标数 |

## ⑨ 建议 `--record` 清单（**未执行**，登记属 lane 决策）
| key | 系列 | 建议 note |
|---|---|---|
| `a03a53c6bd7a6b3d` | drm-panel-failed-state-v5-20261204 | 真问题（新早退顺序 + 主线既有锁外读的合成后果）；建议 v3：unprepare 的 `prepare_failed` 检查挪进 `!prepared` 分支、prepare/enable 的 `prepared`/`enabled` 检查挪进锁内（bot 给的修法方向合理）；修法/是否回信由 lane 定 |

## ⑩ 复现命令
```
timeout -k 5 300 python3 scripts/bot-review-check.py --self-test
timeout -k 10 900 python3 scripts/bot-review-check.py --series-dir patches/upstream \
  --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)" 2>&1 | tee /tmp/a2-sweep.log
timeout -k 10 300 python3 scripts/bot-review-check.py \
  --series patches/upstream/drm-panel-failed-state-v5-20261204 \
  --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)"
# 取证（只读 GET）：
curl -sS --noproxy '*' "https://lore.kernel.org/dri-devel/20261204011210.2494057-1-xiaqinghuan@mail.ustc.edu.cn/t.mbox.gz" | gunzip
curl -sS --noproxy '*' "https://patchwork.kernel.org/api/patches/15052584/"
```

## ⑪ 残留风险
1. **35 个未核目标**：其中 34 个是「目录无 `logs/sent-*`、patch 无 MID」（多为 M 系列/m 老系列/非发件目录），1 个（m-gic-its-claim）线程取回失败——**不能据此判为无机器人回复**；若这些系列实际发过，仍存在盲区。
2. `rebase-20261204` 是聚合重发目录（m1u6/m8/m11/p3 多个 patch 无独立 MID），现有工具口径取不到 MID，将永远未核，需工具或登记口径处置。
3. 本轮期间 A3 在改 `bot-review-check.py`；本轮读数仅对 md5 `42e2d6ecb61efeb10bc0fbf00a67ce5d` 这一版负责，后续版本读数可能漂移。
4. 未处理 Medium（panel v2 race）未登记未修复：下次全扫 rc 仍会是 3。
5. lore HTML 面被 Anubis 挡，浏览器式核线程页不可用（mbox 直取可用），取证路径依赖 mbox。

## ⑫ L1 复核（lane A lead 独立重跑，2026-12-04T02:5xZ）

| 项 | 命令 | 读数 |
|---|---|---|
| gate | `bash .pi/plans/2026-12-04-第八轮-派发/gate.sh --lane a` | **rc=0**（含 `bot-review-check --self-test rc=0`） |
| 抽样（全扫 + 审计一并跑） | `timeout -k 10 900 python3 scripts/bot-review-check.py --series-dir patches/upstream --done-ledger versions/bot-review-handled.tsv --cache "$(mktemp -d)" --key-migration-audit` | **rc=3**；`小结：60 个目标，未核 35，机器人结论 60 条（未处理 1：High 0 / Medium 1 / Low 0）` —— 与 §③ 总表**逐项一致** |
| self-test（改后版本） | `python3 scripts/bot-review-check.py --self-test` | **39/39 PASS、rc=0** |

- 说明：本报告的 34/34 是 **A3 改脚本之前** 的读数（md5 `42e2d6ec…`）；A3 加 5 条断言后为 **39/39**，L1 复跑确认未退化。§⑪第 3 条「读数仅对 md5 42e2…」的保留意见**已消解**：关键计数（60/35/60/1）在改后版本上逐项复现。
- 未处理 Medium（panel v2 race）仍是唯一未处理项，L1 未代 A2 做 `--record`（登记属 lane 决策，见 §⑨）。
