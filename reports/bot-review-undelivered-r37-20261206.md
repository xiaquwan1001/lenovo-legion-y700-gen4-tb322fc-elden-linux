# 「未投递」台账化：8 个系列从「未核」摘出（第三十七轮 W1）

- 日期：2026-12-06（UTC 下午）
- lane：W1（只写 `scripts/bot-review-check.py`、`versions/bot-review-undelivered.tsv`、本报告）
- 背景：`reports/bot-review-mid-coverage-r36-20261206.md` §8 类 B 指出的工具口径缺陷 —— 系列自述
  「未投递/草稿/冻结/DRAFT」却被记成「未核（判据未成立）」，两种状态的处置动作完全不同。

## 0. 一句话结论

工具新增两级「未投递」判据（**显式台账 + 目录原话**），7 个系列已正确摘出并带 `file:line` 证据；
第 8 个 `elden-dts-v10-delta-20261205` 今天 14:04Z 已被 L0 真发（有 `logs/sent-*` + `SENT.md`），
工具判「未核（离线取不到线程）」是**正确**状态，按任务要求只报告、不改它。

## 1. 判据（确定性，可机检）

`scripts/bot-review-check.py`：

1. **显式台账** `versions/bot-review-undelivered.tsv`，四列：

   ```
   系列目录 <TAB> 证据文件:行 <TAB> 原话摘要 <TAB> 日期
   ```

   每轮 `ledger_evidence()` 三件都要过：① 证据文件按原样 / 相对仓库根 / 相对当前目录能找到；
   ② 行号在该文件范围内；③ **该行仍含台账记的原话摘要**，且该行仍命中 `NOT_SENT_PATTERNS`。
   任一不成立 ⇒ 该行作废（stderr 打 `[未投递台账] … 该行作废`），系列退回「未核」。
2. **目录原话**（第二级，原有行为）：系列顶层 `README.md / SEND.md / SENT.md / SEND.sh / GATES.md`，
   不读 `logs/`（历史对比句会误判）。
3. **只在本轮一封线程都没核到（`scanned == 0`）时才走这两级**；且系列自带一手真发记录
   （`SENT_REC_NAME_RE` = `logs/sent-*` / `*sent.txt` / `*-sent.patch`）时**自述无效**，照旧记「未核」
   —— 自述不许盖过真发记录。
4. 新增两个窄模式：`未真发`、`\[[^\]]*DRAFT[^\]]*\]`（补丁头 `Subject: [PATCH/DRAFT 1/1]`）。
5. 语义边界不变：**未投递不进 `unverified`、不计 rc=2**；未核仍计。已投系列（有可读 MID）判定不动。

## 2. 逐系列证据（原话 + 文件:行，均本轮亲自读文件抄录）

| 系列 | 证据 文件:行 | 原话（节录） | 命中词 |
|---|---|---|---|
| `ath12k-bdf-20261201` | `patches/upstream/ath12k-bdf-20261201/0001-wifi-ath12k-wifi7-PEACH-hw2.0-enable-board-2.bin-API2-BDF-lookup.patch:2` | `Subject: [PATCH/DRAFT 1/1] wifi: ath12k: wifi7: PEACH hw2.0: enable board-2.bin (API2) BDF lookup`（同件 :24 另有 `not a fuzzy-name match.  DRAFT -- not for upstream as-is`） | PATCH 头 DRAFT |
| `charger-icl-20261125` | `patches/upstream/charger-icl-20261125/README.md:118` | `\| C3 \| … \| 本系列**从未投递过**（冻结期），首投带 v2 会被要求给 v1 链接…`（同件 :1「已被上游覆盖，不投」、:25「投递冻结期」） | 未投递 |
| `iris-rc5-20261130` | `patches/upstream/iris-rc5-20261130/README.md:42` | `- 0002 即已备好的 v3（代码区与已投 v2 逐字节同，v3 仅改 commit message；**未真发**，等解冻）。` | 未真发 |
| `m6-b5-v2-20261102` | `patches/upstream/m6-b5-v2-20261102/README.md:5` | `> 状态：**2026-11-02 收尾轮修掉…后重出；未发送**`（同件 :8「本轮不发」） | 未发 |
| `wayland-navigation-intent-20261129` | `patches/upstream/wayland-navigation-intent-20261129/README-rfc.md:1` | `# xdg-nav v1 — RFC 草案配套文本（未投递，2026-12-01）`（同目录 `issue-draft.md:1`「备料，未投递 — 2026-11-29」） | 未投递 |
| `wcn7861-bt-binding-20261204` | `out/mail-20261204/wcn7861-bt-binding/README.md:4` | `状态：**DRAFT ONLY / 不可单独投**，原因见 body.txt 顶部阻断项。`（同件 :27 punch list「用户批准后才发」） | DRAFT ONLY |
| `wcn7861-bt-v3-20261205` | `patches/upstream/wcn7861-bt-v3-20261205/README.md:32` | `**冻结，不发**（2026-12-05 晚裁定）。原因 = 维护者当面点名：v1 与 v2 同一 UTC 日相隔 3 小时重投（PITFALLS #847）…`（同件 :1「2026-12-05，**未发出**」） | 冻结 |

注：`wcn7861-bt-binding-20261204` 的自述**不在系列目录里**（该目录只有 1 枚 `.patch`），
所以用台账指向 `out/mail-20261204/…` 的原话 —— 这正是台账存在的理由（证据可以在 `out/` 真发记录面）。

### 第 8 个：`elden-dts-v10-delta-20261205`（只报告，未改）

- 2026-12-06T14:04:41Z 真发完成：`patches/upstream/elden-dts-v10-delta-20261205/logs/sent-20261206T220441Z.txt`
  （2 条 MID：`20261206140441.3420706-1/-2-xiaqinghuan@mail.ustc.edu.cn`）+ 新增 `SENT.md`（批准链/preflight receipt 齐全）。
- 工具在 `--offline` 下判「未核：取不到线程（offline 且无缓存）」= **正确**（真发记录不许被自述盖掉，
  取不到就不是「没有机器人回复」）。它不在台账里，我没动它的任何判定。
- 后果（见 §5）：gate 的 G3a/G3b 阈值是按「8 条都进未投递」算的，现在只能到 17/13。

## 3. 前后读数（同一命令、同一份 sent-mids 快照，逐行 diff）

命令：`python3 scripts/bot-review-check.py --series-dir patches/upstream --offline --sent-mids <快照>`

| 状态 | 未核 | 未投递 | 机器人结论 |
|---|---|---|---|
| 改前（13:5xZ 基线，`PLAN.md` 记录） | 20 | 10 | 123 |
| 改前（本轮实测，L0 已发 elden-delta 之后） | 21 | 10 | 123 |
| **改后** | **13** | **17** | 123 |

逐行 diff（改前 → 改后）只有这 7 行变化，其余 70 个目标逐字不变：

```
< 未核 ath12k-bdf-20261201          > 未投递 ath12k-bdf-20261201
< 未核 charger-icl-20261125         > 未投递 charger-icl-20261125
< 未核 iris-rc5-20261130            > 未投递 iris-rc5-20261130
< 未核 m6-b5-v2-20261102            > 未投递 m6-b5-v2-20261102
< 未核 wayland-navigation-intent…  > 未投递 wayland-navigation-intent…
< 未核 wcn7861-bt-binding-20261204  > 未投递 wcn7861-bt-binding-20261204
< 未核 wcn7861-bt-v3-20261205       > 未投递 wcn7861-bt-v3-20261205
```

`elden-dts-v10-delta-20261205` 改前改后都是「未核（取不到线程）」，未被新口径洗掉。
`--no-sent-records`（G5）下「未投递」= 20（判据纯本地，不依赖 `out/` 反查）。

## 4. 自检与变异验证

- `--selftest`：**改前 81/81 → 改后 88/88 全 PASS**（新增 7 条断言，都在「变异12」块）。
- 新增覆盖（对应任务要求三条）：

| 断言 | 覆盖 |
|---|---|
| ① 台账命中 + 证据行现存 ⇒ 记未投递（`where` = 台账那一行） | 命中 → 未投递 |
| ①rc 未投递时 rc 不为 2 | 不动 rc 语义 |
| ② 证据行被删（行号缩水、原话不在）⇒ 退回未核 | 删除证据 → fail-closed |
| ③ 行号在、原话被改 ⇒ 退回未核 | 改证据 → fail-closed |
| ④ README 自述「未投递」但系列有真发记录 + 线程可读 ⇒ 照旧扫出结论 | 正面件不受影响 |
| ⑤ 有真发记录但取不到线程 ⇒ 仍是未核 | 自述不许盖过真发记录 |
| ⑥ 只有 `out/` 候选、归属不上 + 自述未投递 ⇒ 记未投递 | 实战形状（旧代码只在「零 MID」时才看自述） |

- 变异验证（在 `/tmp` 副本上做，不动仓内文件）：

| 变异 | 结果 |
|---|---|
| A 删掉台账路径（`for row in ledger or ()` → `for row in ()`） | **红 2 条**：变异12①、变异12①rc（86/88） |
| B 删掉「核不到线程时再看自述」分支（`if decl and not firsthand` → 恒假） | **红 1 条**：变异12⑥（87/88） |
| C 删掉证据现存校验（`ledger_evidence()` 直接返回命中） | **红 2 条**：变异12②③（86/88） |
| D 删掉一手真发记录护栏（`if decl`，不看 `firsthand`） | **红 1 条**：变异12⑤（87/88） |

⇒ 新判据的每条（台账、结构分支、证据校验、真发记录护栏）都有独立自检能打红，不是死代码。

## 5. gate 读数与阈值口径（L0 裁决后）

### 5.1 阈值口径：为什么是「未投递 ≥17 / 未核 ≤13」而不是「≥18 / ≤12」

gate 初版按「8 条都进未投递」写（10+8=18、未核 21−8−1=12）。其中第 8 条
`elden-dts-v10-delta-20261205` 今天已被 L0 **真发**：

- 发信记录：`patches/upstream/elden-dts-v10-delta-20261205/logs/sent-20261206T220441Z.txt`
  （2026-12-06T14:04:41Z，两条 MID `20261206140441.3420706-1/-2-xiaqinghuan@mail.ustc.edu.cn`）
- 批准链/发信台账：同目录 `SENT.md`（`send-approval.sh --request` 指纹 `f99fc8a6…`、preflight
  `VERDICT: OK`、收件人与频率门读数）

已发件的诚实状态只有两种：「已核」或「未核（离线取不到当天新线程）」——把它记成「未投递」等于把
已发件当作没发（且会掩盖「该去核机器人回复」这个待办），所以：

- 未投递上限 = 10 + **7** = **17**（10 = 改前基线，7 = 本轮摘出的系列）；
- 未核 = 21 − 8 = **13**（elden-delta 的 2 条 MID 离线取不到，按「取不到 ≠ 没有回复」如实计 2 条）。

L0 据此把 G3a 改成 `未投递 ≥17`、G3b 改成 `未核 ≤13`，G5（`--no-sent-records`）阈值 18→16
（实测 20，留 1 条余量）。联网跑时 elden-delta 那 2 条会转成「已核」⇒ 未核应为 12；gate 固定
`--offline` 只为可复现。

### 5.2 当前 gate 读数

`bash .pi/plans/2026-12-06-第三十七轮/gate.sh W1` ⇒ **FAIL=0**（G1/G2/G3a/G3b/G4×7/G5/G6 全绿）。

改阈值前的实测（供对照，已被 L0 修正）：

```
FAIL: G3a 未投递 17 < 18
FAIL: G3b 未核 13 > 12
```


## 6. 残余风险 / 未做

- 台账是**人工登记**的：新系列自述未投递时仍需有人加一行（或依赖第二级目录原话自动命中）。
  未加行的表现 = 该系列仍记「未核」（偏保守，不会假绿）。
- 台账行指向 `out/` 文件时，若 `out/` 被归档/清理，该行会失效 ⇒ 退回「未核」（同样是 fail-closed）。
- 未核侧剩余 13 条属 R1 的类 C 判读面（`camss-drop-contiguous` / `camss-icc` / `dispcc-reset-v2` /
  `m-gic-its-claim` / `m3-1-v5-dt-resend` / `m3-4` / `phoc-im-keyboard-grab` / `v4l2-compliance-iris` ×2 /
  `wcn7861-bt-driver` / `wl2868c-driver`）+ `elden-dts-v10-delta` ×2，本 lane 不动。
- 未联网、未发信、未 commit、未碰设备。
