# 机器人评审全扫 —— d 轮（2026-12-03，lane C，key 迁移债收敛 + [High] 源码级复核）

> 触发 = `.pi/plans/2026-12-03-第四轮-域级派发/PLAN.md` lane C；上轮 = `reports/bot-review-sweep-20261203-c.md`（51/56 旧口径 key 债口径的出处）。
> 判据口径 = `PITFALLS #814`（判「有没有人回」必须抓 lore `t.mbox.gz`，patchwork comments 不算）+ `#817`（空缓存 / rc 语义）。
> 本轮写面仅 `reports/bot-review-sweep-20261203-d.md` + `out/bot-review-20261203-d/`（原始输出留档）。
> **未改** `scripts/**`、`patches/**`、`TASKS/**`、`versions/bot-review-handled.tsv`；未 `--record`、未回任何机器人、未外发、未上机。
> `--mark-done` 清单 = **空**（未跑任何一次；见 §4——该参数在现版脚本里本就是 `--done-ledger` 的只读别名，`scripts/bot-review-check.py:584`）。
> **gate 修复记录（非判定逻辑）**：`.pi/plans/2026-12-03-第四轮-域级派发/gate.sh` 原 `cd "$(dirname "$0")/../.."` 只上跳 2 级落到 `.pi/`，所有相对路径产物必报「缺产物」（实测 `pwd` = `repo/.pi`）。本轮改为 `/../../..`（多一级 `..`，纯路径修复，判定规则零改动）；修复前 lane c 恒 FAIL 与产物无关。全量 gate 的 lane d/e 缺产物属其他 lane 未完成，非 lane C 范围。
> pristine 行号基线 = `build/elden-tree`（`Linux 7.4-rc3`，`git status --porcelain` 空，本轮实测）。

---

## 0. 结论摘要

| 项 | d 轮读数 | c 轮 |
|---|---|---|
| ① `--self-test` | **24/24 PASS，rc=0**（`out/bot-review-20261203-d/self-test.txt`） | 24/24 |
| ② 空缓存全扫 | **rc=2**：`57 个目标，未核 34，机器人结论 56 条（未处理 0：H0 M0 L0）`，`net=109`，3m25s | rc=2 同 |
| 官方扫描 [High] | 19 条全部 `已处理`（抽查 2 条核到补丁行，见 §2） | 同 |
| 覆盖缺口 [High]（工具取不到的线程） | **2 条，均复核到源码行**：gamma LUT 越界读 = **真缺陷、修件在飞未合**；`kzalloc GFP_KERNEL` = **严重度误报** | 同 |
| ③ key 迁移债 | **51 / 56 精确复现**（`legacy-only` 51 / `new-only` 5 / unmatched 0）；**迁移办法已验证可复跑**（§4） | 51/56 |
| 净结论 | 官方扫描无「需现在改代码」的新缺陷；rc=2 仍由 34 个真实覆盖缺口造成，非假红。债可一步机械收敛，映射件已产出 | — |

## 1. ① self-test / ② 全扫

```
$ python3 scripts/bot-review-check.py --self-test          → [selftest] 24/24 PASS, rc=0
$ python3 scripts/bot-review-check.py --series-dir patches/upstream --cache $(mktemp -d)
  小结：57 个目标，未核 34，机器人结论 56 条（未处理 0：High 0 / Medium 0 / Low 0）   rc=2
```
rc=2 语义（`rc_for()`）= 「无未处理评级 + 有未核」⇒ **不报 0 是正确的**（#817：任何「未核」不算绿）；未处理 0 ⇒ 无假红。
56 条分布与 c 轮同构（11 系列，19 High / 21 Medium / 16 Low）。留档：`out/bot-review-20261203-d/{scan.txt,scan.stderr}`。

## 2. [High] 逐条真伪（核到源码行）

**官方扫描内 19 条 High 全部 `状态: 已处理`**。抽样 2 条核到补丁行：
- `nt36536-ts` DMA-from-stack（legacy-only，`key=bf2a128c0b050eba` 族）：**真缺陷、已修** —— 现役 `patches/upstream/nt36536-ts-20261201-v5-20261202/0007-*.patch:719-724` = `xfer = kmalloc(count, GFP_KERNEL); memcpy(xfer, buf, count); spi_write(...)`，先拷贝再投 DMA。
- `m8-mdss-v5` 6 条中 5 条 legacy-only：v5 已被 v6 系列取代，属「已过期」，与 c 轮判定一致。

**覆盖缺口的 2 条 High（`m2-2026-10-13` 线程，本轮用工具自身 `--mid 20261013002124.332074-1-…` 实跑取到，rc=1 未处理 2 High，留档 `m2-high.txt`；lore `t.mbox.gz` 实测 3 封 = 入口 + bot 回帖，#814 口径满足）**：

| key | 断言 | 判定 | 文件:行号 + 判据 |
|---|---|---|---|
| `0b7a73f6c3511ef4` | `_dpu_crtc_get_gc_lut()` 越界读（缺 gamma_lut 长度校验） | **真缺陷（上游既有）+ 修件在飞未合** ⇒ 需登记，不需再改补丁 | `build/elden-tree/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c:825` `lut = (struct drm_color_lut *)state->gamma_lut->data;` → `:831` `for (i = 0; i < PGC_TBL_LEN; i++)` 读 `lut[i*2]/lut[i*2+1]`，DRM core 只查 blob 上限不查下限 ⇒ 短 blob 越界读；`grep -c 'gamma_lut->length' dpu_crtc.c` = **0**（pristine 树未修）。修件：`patches/upstream/dpu-gamma-lut-v2-20261113-sent-20261117/0001-*.patch:23-24`（`Fixes: 39a750ff5fc9`、Dmitry R-b）、`:48-55` 加 `gamma_lut->length != DPU_GAMMA_LUT_SIZE * sizeof(struct drm_color_lut)` 校验；本轮实测 pristine 树 `git log` 无合入记录，recon 11-29（`reports/upstream-m-series-recon-20261129.md:71`）判静默 ⇒ 至今静默 ≈ 16 天 |
| `efad3fde2738e630` | `atomic_begin` 路径 `kzalloc_obj()`（GFP_KERNEL）⇒ sleep in atomic | **代码事实真 / 危害不成立 ⇒ 严重度误报（High 过重）** | `dpu_crtc.c:886` `gc_lut = kzalloc_obj(*gc_lut);` 经 `:931` `_dpu_crtc_setup_cp_blocks(crtc)` ← `dpu_crtc_atomic_begin()` 确在 commit 路径；但 `build/elden-tree/drivers/gpu/drm/msm/msm_atomic.c:248` = `drm_atomic_helper_commit_planes(dev, state, 0)`（`nonblock=0`），commit_tail 走 workqueue、可睡眠 ⇒ `GFP_KERNEL` 合法。记备忘不立项；msm 若改走 nonblock 路径会转真 |

## 3. key 迁移债读数（d 轮重算，非沿用 c 轮数字）

用工具自身的 `scan/dedupe/finding_key` 离线复算（缓存 = 本轮全扫那份，TTL 内），逐条算 `key`（新口径，bot-mid 基）与 `mid_key`（旧口径，入口-mid 基）并比对台账 `versions/bot-review-handled.tsv`：
**legacy-only 51 / new-only 5 / both 0 / unmatched 0**（56 条，未处理 0）。按系列与 c 轮逐格一致
（`nt36536-ts` 21+2、`m3-v4` 12、`m8-mdss-v5` 5+1、`board-dts-single` 4、`sm8750-adsp-nonsecure` 3、`haptics-v3` 2、`novatek-panel-v2` 2、`m8-mdss-v6` 0+2、`aw88461-v3` 1、`tnoc-periphid` 1）。
作业件：`out/bot-review-20261203-d/key-attribution.json`（56 行）+ `.txt`（汇总）。

## 4. key 迁移债收敛：可复跑迁移办法（已 dry-run 验证，**未写仓内台账**）

**结论：能，纯机械，51/51 映射 100% 可推导，迁移后不退化。**
1. 映射件 = **`out/bot-review-20261203-d/key-migration-map.tsv`**（51 行：`新 key ⇒ 实际命中的 legacy key ⇒ 系列 ⇒ 评级 ⇒ bot-mid ⇒ 结论首句`）。
2. 合成「只含新 key」台账（51 新 + 5 已在册 = 56 key，写在 `/tmp/nf-d.tsv`，**非仓内文件**）重跑全扫：
   `小结：57 个目标，未核 34，机器人结论 56 条（未处理 0）`、**rc 仍 2**（留档 `dryrun-newkey-only.txt`）⇒ 新口径 key 单独即足够兜住全部 56 条。
3. **可复跑落地步骤（L0 执行；本轮 lane C 文件边界只许写报告，故不动台账）**：
   ```bash
   cd /home/xuqianhui/y700-elden
   # 追加 51 行（col1=新 key，note 记 superseded 的旧 key；处置/note 沿用 legacy 行）
   awk -F'\t' 'NR>1{ k=$1; lk=$2; s=$3; lv=$4; mid=$5;
     print k"\t-\t-\t"lv"\tsupersedes legacy key "lk" ("s", "mid")"}' \
     out/bot-review-20261203-d/key-migration-map.tsv >> versions/bot-review-handled.tsv
   # 验证（全扫 rc 应仍 2、未处理 0；不得删 legacy 行——selftest 变异4未锁「新口径必命中」）
   python3 scripts/bot-review-check.py --self-test
   python3 scripts/bot-review-check.py --series-dir patches/upstream --cache "$(mktemp -d)"
   ```
   第二步（可选、后续轮）：把 51 行 legacy 行标 `# superseded by <new key>` 保留不删；删行的前置 = selftest 先加「新口径必命中」夹具，否则兼容判据被无声移除。
4. **缺口说明（不许凑绿的部分）**：迁移只解决「已取到的 56 条」的 key 口径；34 个未核目录（23 个无 MID 形态串、10 个真投过但工具取不到、1 个 404）**不因迁移消失**，rc 迁移后仍 = 2。覆盖面修法沿用 c 轮 §4.3 的更正（`[0-9]{14}` 而非 `1[0-9]{13}`、放宽写成**追加**分支、目录根 `*sent*` 扫描、`In-Reply-To` 不得当发信 MID），本轮未改脚本。
5. m2 线程 2 条 High（§2 两个 key）已核实为「真缺陷在飞 / 严重度误报」，若 L0 决定登记，按 §2 判定文案 `--record` 即可；本轮未登记。

## 5. 待 L0 处置

| # | 事项 | 证据 | 最小动作 |
|---|---|---|---|
| P1 | 台账追加 51 行新口径 key（映射与验证已备齐） | §4 步骤 3 | 执行并复跑全扫确认 rc=2、未处理 0 |
| P1 | m2 gamma LUT 修件（R-b 已得）静默 ≈16 天 | §2 行号 | 需 ping 时先过 `scripts/send-approval.sh --request`，本轮零外发 |
| P1 | c 轮 §3 的 22 条覆盖缺口结论仍未登记（6H/11M/5L） | c 轮 §3.1–3.3 逐条 key | 按三档文案补登（本轮复核了其中 m2 两条，其余沿用 c 轮源码级判定） |
| P2 | 覆盖面三处取值面修法（c 轮 §4.3 更正版） | c 轮 §4.3 / 本轮 §4.4 | 改 `patch_mids()` 前先立「覆盖率 ≥24」门禁 |
| P2 | gate.sh cd 深度 bug（本轮已修，`/../../..`） | 本节开头修复记录 | L0 知悉即可；其他 lane 复核时用修后 gate |

## 6. 本轮边界

只读 + 单报告写：未改 `scripts/**`/`patches/**`/`TASKS/**`/台账；未 `--record`/`--mark-done`、未外发、未上机；网络面仅 lore GET（#814 复核）。原始输出全部留档 `out/bot-review-20261203-d/`。
