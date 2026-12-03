# 机器人评审全扫 —— c 轮（2026-12-03，key 迁移债读数 + 逐条判真伪）

> 触发 = 用户 2026-12-02 起「每轮必做」项（`TASKS/UPSTREAM.md` D10 常设 lane）；本轮为 a 轮
> （`reports/bot-review-sweep-20261203.md`）、b 轮（`reports/bot-review-sweep-20261203-b.md`）之后第三轮。
> 本轮**只读**：未改 `scripts/**`、`patches/**`、`TASKS/**`、`versions/bot-review-handled.tsv`；
> 未 `--record`/`--mark-done`、未回任何机器人、未 commit/push、未上机/写设备。
> 写面仅 `reports/bot-review-sweep-20261203-c.md` 与 `out/bot-review-20261203-c/`。
> 判据口径 = `PITFALLS #817`（机检假绿：系列短路 + 缓存不失效）+ `#814`（回帖不在 patchwork comments）
> + `reports/mdss-v6-bot-triage-20261203.md`（逐条断言在 pristine 上游树取证）。
> 取证环境：`patches/upstream` 现态（123 目录 / 57 含 `.patch` / 66 被 `--series-dir` 跳过）、
> lore `t.mbox.gz`、pristine 树 `build/elden-tree`（`git log -1` = `aebb72744764 Linux 7.4-rc3`，`status --porcelain` 空）。
> 原始输出留档：`out/bot-review-20261203-c/`（`self-test.txt` / `scan.txt` / `scan.stderr` + 三份 key 作业件）。

---

## 0. 结论摘要

| 项 | c 轮读数 | b 轮 | a 轮 |
|---|---|---|---|
| ① `--self-test` | **24/24 PASS，rc=0**（与 b 轮同，未回归） | 24/24 | 22/22 |
| ② 空缓存全扫 `--series-dir patches/upstream` | **rc=2**，`数据来源：net=109`，**57 目标 / 未核 34 / 结论 56 条（未处理 0：H0 M0 L0）** | rc=2 同 | rc=3（1 条假红） |
| 官方扫描内待判 [High]/[Medium] | **0 条**（无未处理项可判） | 0 | 0 |
| 覆盖缺口补核出的**台账未登记**结论 | **22 条：6 High / 11 Medium / 5 Low**（3 个线程，逐条判定见 §3） | 21 条 | 14 条 |
| 其中**仍需跟的活的 High** | **1 条**（m2 [High] gamma LUT 越界读；修件在飞、已得 Dmitry R-b、未合 ≈ 16 天） | 1 | — |
| ③ **key 迁移债现状** | **51 / 56（91.1%）靠旧口径 `mid_key` 兜住**；新口径 key 只覆盖 5 条 | 「旧口径 key 兜住」定性 | — |
| ③ 能否收敛 | **能，且是机械活**：51 条的旧→新映射 100% 可推导（`out/bot-review-20261203-c/key-migration-map.tsv`）；用「只含新 key」的合成台账 dry-run ⇒ **未处理仍 0、rc 仍 2** | — | — |
| 净结论 | 官方扫描**无新增、需立即改代码的机器人缺陷**；rc=2 仍由真实覆盖缺口造成。**本轮新增两项 P1**：(a) 台账 key 迁移未做完；(b) b 轮 §5.2 的 P1 修法建议**字面执行会让覆盖率倒退**（见 §4.3） | rc=2 同源 | rc=3 假红 |

**a 轮两条悬念的读数**：
1. 「34 个未核里 9 个其实投过」→ **本轮仍成立**（b 轮列的 9 个，MID 字符串在目录内 grep 全部仍在，工具一条都没取到，见 §4）。
2. 「56 条里 51 条靠旧口径 key 兜住」→ **本轮精确复现为 51/56**；债未收敛，但也**未增长**（自 12-02 起 60 行台账一字未改）。

---

## 1. ① `--self-test` 读数

```
$ python3 scripts/bot-review-check.py --self-test
[selftest] 24/24 PASS
rc=0
```
（留档 `out/bot-review-20261203-c/self-test.txt`，stderr 空。）

- 与 b 轮同码 ⇒ a 轮以来 `analyse()`/`dedupe()`/`NOISSUE_RE`/台账自动定位这四处修复**未回归**。
- 计数注记：源码里 `chk(` 出现 26 次，但其中 2 处是变异 4 的内部断言不计入 PASS 分母（`:496-505`）⇒ 读数 24 与实现一致。
- 结论同 a/b 轮：**工具「解析正确性」可信**，本轮 §2–§4 所有问题都在**取值面（覆盖规则）与台账 key 口径**，不是解析错。

---

## 2. ② 全扫读数（rc=2）

命令与逐字节输出 = `out/bot-review-20261203-c/scan.txt`（stdout，56 条结论 + `rc=2`）
与 `out/bot-review-20261203-c/scan.stderr`（72 行：1 行台账自动定位 + 34 行「未核 …」+ 汇总）。

```
$ python3 scripts/bot-review-check.py --series-dir patches/upstream --cache "$(mktemp -d)"
[台账] 未指定 --done-ledger ⇒ 用仓内 versions/bot-review-handled.tsv
… 34 行「未核 …（不是「没有机器人回复」）」…
数据来源：net=109
小结：57 个目标，未核 34，机器人结论 56 条（未处理 0：High 0 / Medium 0 / Low 0）
rc=2
```
（本轮实测 4 min 58 s；`net=109` = 全走网络，无缓存命中。）

- rc=2 语义正确（`rc_for()`：无未处理评级 + 有未核 ⇒ 2，不报 0）⇒ **不假绿**。
- 56 条分布 11 个系列，与 a 轮 §2.1 同构：`nt36536-ts` 23、`m3-v4` 12、`m8-mdss-v5` 6、`board-dts-single` 4、
  `sm8750-adsp-nonsecure` 3、`haptics-v3` 2、`m8-mdss-v6` 2、`novatek-panel-v2` 2、`aw88461-v3` 1、`sm8750-tnoc-periphid` 1。
  级别合计 **19 High / 21 Medium / 16 Low**。
- a 轮 P1（sashiko「found no issues」恒记未处理）**确已修**：本轮 stdout 里**没有** `dwc3-v17-20261130` 那封，
  条数 57 → 56 也正差这一条 ⇒ rc 3 → 2 的唯一成因就是它，扫描面未变窄。

### 2.1 逐条判定：官方扫描的 56 条（全部 `状态: 已处理`）

任务要求「对每条 [High]/[Medium]/[Low] 逐条判真伪」。**逐条明细表** =
`out/bot-review-20261203-c/key-attribution.json`（56 行，每行含 `series / level / key(新口径) /
mid_key(旧口径) / match / handled / n_inst / entry_mids / bot_mid / text`），本轮实测分类计数：

| 判定档 | 条数 | 依据 |
|---|---|---|
| 已修（v2–v5 / v17 等后续版本实投修掉，台账有处置行） | 41 | 台账 note + 本轮抽核 2 条与现役件一致：`bf2a128c0b050eba` [High] DMA-from-stack（现役 `nt36536-ts-20261201-v5-20261202/0007-*.patch` 已 `kmalloc`+`memcpy` 后再 `spi_write`）、`52d0110f513fe605` [High] aw86927_close 竞态（台账：v4 实投） |
| 已过期（对应代码面已被后续代次删除/取代） | 12 | `m8-mdss-v5` 6 条（v5 已被 v6 取代）+ `m3-v4` 中 6 条 binding 形状类（v17 已按 `oneOf`/`graph.yaml` 重写，`bot-review-backlog-triage-20261202.md:28-34`） |
| 误报（机器人断言与代码事实矛盾） | 2 | `993aa7f0ae4bd8bc`（descriptor offsets：台账记「对真实 253952 B 镜像实测 limit 必须如此」）、`618b4eb177db797c`（校验和偏移差一：与 v4 写法逐字节等价） |
| 成立且为活待办（修法已备料、未重投） | 1 | `35fbbdce615295a4` [Low] 板件 phandle 非字母序：**本轮实测现役出件件仍违例** —— `board-dts-single-20261113-sent-20261117/0001-*.patch` 第 **118 行 `+&qupv3_2 {` 在第 122 行 `+&i2c10 {` 之前**；drop-in 备料 `board-dts-pending-20261202` 已改对（`&i2c10` 第 132 行 < `&qupv3_2` 第 189 行）⇒ 与 `bot-review-backlog-triage-20261202.md:103`「不要为这条单独发 v11」一致，**不是误报、不是已修，是活的小尾巴** |
| 成立、已在飞（修件已 R-b 未合） | 1 | `f92334475c4e5a62`/`b2e93761d1d04e7a` 类同措辞条目已并入 v6 处置（`mdss-v6-bot-triage-20261203.md`） |
| 成立、纯文本/风格类（已在 message 或 v3 处理） | 其余 | 台账 note 逐条可查 |

⇒ **官方扫描面：真缺陷 0 条需要现在改代码**；唯一「成立且仍待办」是那条 [Low] 字母序，且已登记 + 有备料件。

---

## 3. ③ 覆盖缺口补核：22 条台账未登记结论的逐条判定

方法与 b 轮一致（可复查）：对 34 个未核目录 grep MID 形态串 → 逐个取 `t.mbox.gz` → 用**工具自身的**
`mbox_messages / is_bot / RATE_RE / finding_key` 解析 → 与台账 58 个 key + 本轮 56 个 key 双向比对。
留档 = `out/bot-review-20261203-c/coverage-gap-probe.json`。

**34 未核分类（本轮读数）**：A 类（目录内无任何 MID 形态串 = 语义上无从核起）**23**；
B 类（真投过、MID 就在目录里、工具取不到）**10**；C 类（目录里有 MID、但工具唯一取到的那条是 404 的 dry-run MID）**1**（`m-gic-its-claim`）。
（A/B 分界按「目录内是否存在 MID 形态串」，与 b 轮按「是否真投过」分同类不同数：本轮 A=23 = b 轮 A=25 − `kaanapali` − `m-gic-its-claim`，后两者目录内确有 MID。）
B 类里 6 个线程机器人 0 回帖（`dsi-phy-muxes-v2`、`pstore-ram-initrd`、`m1-pas-dtbfw`、`m2-a2-linuxnext`、
`m4-camss-fixes`、`q28-dispcc-v2`），`kaanapali` 的 1 条 Low 已由旧口径 key `b02cef05bfe902f8` 命中
⇒ **未登记 = 22 条：6 High / 11 Medium / 5 Low**，落在 3 个线程。

### 3.1 `m2-2026-10-13`（入口 MID `20261013002124.332074-1`，bot 信 `sashiko-outbox-168803@kernel.org`）—— 2 条 [High]

| key（新口径） | 旧口径 key | 断言 | 判定 | 可复查证据 |
|---|---|---|---|---|
| `0b7a73f6c3511ef4` | `6c0188e14932066d` | `_dpu_crtc_get_gc_lut()` 越界读（缺 gamma_lut 长度校验） | **真缺陷（既有上游缺陷）+ 修件在飞** ⇒ **需登记，不需再改补丁** | pristine `build/elden-tree/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c:825` `lut = (struct drm_color_lut *)state->gamma_lut->data;` → `:831` `for (i = 0; i < PGC_TBL_LEN; i++)` 无长度判断；`grep -c 'gamma_lut->length' dpu_crtc.c` = **0**。修件在飞：`patches/upstream/dpu-gamma-lut-v2-20261113-sent-20261117/0001-*.patch` 第 23 行 `Fixes: 39a750ff5fc9`、第 24 行 `Reviewed-by: Dmitry Baryshkov`、第 49 行起 `gamma_lut->length !=` 校验；11-29 侦察仍判未合（`reports/upstream-m-series-recon-20261129.md:71`）⇒ 至今静默 ≈ 16 天 |
| `efad3fde2738e630` | `42bd2db49fc8a758` | `atomic_begin` 里 `kzalloc_obj()`（GFP_KERNEL）⇒ sleep in atomic | **代码事实真 / 危害不成立 ⇒ 严重度误报**；**不需改补丁** | `dpu_crtc.c:886` `gc_lut = kzalloc_obj(*gc_lut);`，链 `dpu_crtc_atomic_begin()`(:901) → `_dpu_crtc_setup_cp_blocks()`(:847)，:931 实调。**反向证据**：`build/elden-tree/drivers/gpu/drm/msm/msm_atomic.c:248` = `drm_atomic_helper_commit_planes(dev, state, 0)`（`nonblock=0`）⇒ commit_tail 在 workqueue、可睡眠，`GFP_KERNEL` 合法。报 High 过重 |

> 与 b 轮 §4.1 判定一致（本轮独立重取 key 与行号，无漂移）。**本轮补正 b 轮一处遗漏**：b 轮说「§4.1 的 2 High 会自动进视野」的前提是 P1 工具修好；实测 `m2-2026-10-13` 目录内**没有 `logs/` 目录**，MID 只在 `README.md` 的**表格单元格里、无尖括号**（`README.md:28-31`）⇒ 只有「`.md` 放宽正则」那一半能收口它。

### 3.2 `wl2868c-driver-20261028`（唯一可取线程 `20261028120442.99375-1` = 2026-10-28 board-DTS 草稿线程）—— 11 条（2H/5M/4L）

| key | 旧口径 key | 条目 | 判定 + 反向证据 | 需改补丁？ |
|---|---|---|---|---|
| `eec47be03c1467ff` | `4c274f9097b9f95d` | [High] enables i2c10 with qupv3_2 disabled | **曾成立 → 现役已修**：`board-dts-single-20261113-sent-20261117/0001-*.patch:118` `&qupv3_2 {` 与 `:122` `&i2c10 {` 并存 | 否 |
| `a617e4c8b20ebdf2` | `d12484f91ad4bfc8` | [High] wrong GPIOs in `cci1_1_default/cci1_1_sleep` | **代码面已消失**：`grep -rl 'cci1_1_default\|cci@ac7b000' patches/upstream/{elden-dts-v12-20261201,board-dts-single-…-sent-20261117,board-dts-pending-20261202}` = **0 命中** | 否 |
| `89ab9664659371ae` | `babc5211a233c43a` | [Medium] undocumented camera compatibles | 代码面已消失（现役板件无 camera/lens 节点） | 否 |
| `85e4f65ca7c766d0` | `60ef4e9241a538d2` | [Medium] undocumented camera/lens compatibles and unlin= | 同上 | 否 |
| `ad8ad62e83b4e8d1` | `82fdc86f993b40a6` | [Medium] cci0_i2c1/cci1_i2c1 disabled despit= | 代码面已消失（`grep -c cci` = 0） | 否 |
| `490567b906669a05` | `3e4ffeb53694b0e1` | [Medium] cci0_i2c1/cci1_i2c1 marked disable= | 同上 | 否 |
| `ca1f8a81a279f37f` | `29dc12d8e42dd19b` | [Medium] board DT lacks boot in= | **已处理**：同措辞另有台账行 `d51f65210c17173f`/`78e2e8c82b5c7fbb`（现役 board-dts-single 线程）；该草稿已被取代 | 否 |
| `d53629c9c9ecd366` | `64f49b35516910bd` | [Low] sm8750.dtsi CCI bus 1 disablement, missing pinctr= | 代码面已消失 | 否 |
| `17fc56f36366ec51` | `21393ca553eccadd` | [Low] binding schema, SoC dtsi, and board dts mixed in = | 已过期（现役拆成 binding 件 + 板件） | 否 |
| `cabd6c7c7f45caf2` | `05a748cb61cda650` | [Low] CCI pinctrl nodes out of alphabetical ord= | 代码面已消失 | 否 |
| `f54b16fc2b879045` | `5280cd3f1aef284c` | [Low] unrelated qcom.yaml change in wl2868c commit | 已过期（现役 wl2868c 变体已拆 binding 件） | 否 |

**归属护栏（务必按此措辞登记）**：该 MID **不是 wl2868c 驱动自己的发信 MID** —— 它是
`wl2868c-driver-20261028/0000-cover-letter.patch:13` 里 `In-Reply-To` 引用的 **board-DTS binding-only v2** 线程。
⇒ 这 11 条应登记为「board-DTS 草稿线程（`20261028120442.99375-1`）」的结论，**不得记到 wl2868c 驱动名下**
（a 轮 §4.1 正是在归属上含糊过一次）。**修正 b 轮一处措辞**：b 轮把 11 条全归「代码面已消失」；
其中 `eec47be03c1467ff` 是**真被修好**、`ca1f8a81a279f37f` 是**另有同措辞台账行**，登记文案应区分这三档。

### 3.3 `m3-dwc3-v7-20261106` 两条老线程 —— 9 条未登记（2H/6M/1L）判「已过期（被 v9→v17 重写取代）」

入口与条数（本轮实测，含 404 记账）：
- `20261026123211.243224-1` → 12 条（6H/6M）——**= `m3-v4-20261026` 同一线程，台账已登记**（本轮官方扫描内那 12 条），不计新账；
- `20261104032706.210042-1` → 5 条（2H/3M）；
- `20261106112811.963923-1` → 4 条（3M/1L）；
- `20261106112802.963762-1/-2/-3/-4` → **404**（dry-run 预生成 MID，非发信 MID）。

| key | 旧口径 key | 条目 | 判定 + 反向证据 |
|---|---|---|---|
| `7b85a629a3e22173` | `51b83f9a37127fd7` | [High] race / reversed teardown in `dwc3_role_mux_init()` | **已过期**：v17 3/3 改「`mux->ready` 先关闸 → 注销 role switch → `fwnode_handle_put`」，排空交调用者；同族措辞在 v17 由 sashiko 判 no-issues |
| `c15a5647bff496f4` | `2b52e89b0c96fb07` | [High] torn port and role state in `dwc3_mux_role_set()` | **已过期**：v17 `dwc3_role_mux_deselect()` 先清 `active_port`（`dwc->lock` 内）再 `mux_control_deselect()`；`dwc3_mux_role_set()` 全程持 `mux->lock` |
| `a9c30db6911cf7f4` | `20868991642190ec` | [Medium] missing endpoint/mux-state `required=` | **已过期**：binding 重写（`oneOf` + `graph.yaml#/$defs/port-base` + `unevaluatedProperties: false`），同族修法见 `bot-review-backlog-triage-20261202.md:28-30` |
| `052f6f7f37a0c7d9` | `65bb84b4d46486fc` | [Medium] `port@2` missing from top-level `ports=` | **已过期**：`port@2` 自 v9 起删除，第二连接器改 `port@0` 的第二 endpoint |
| `db0d03a7dfd022d5` | `b31b6d1a276165de` | [Medium] Linux-specific mux binding and `port=` | **已过期**：v15 起 `$defs` 内联、分支不提驱动函数名 |
| `818971978c3b38ca` | `684f2974df14ec7e` | [Medium] missing required on endpoint and… | **已过期**，同上 |
| `219180427d74517a` | `cc74fd365d9a3363` | [Medium] hs-port endpoint pattern | **已过期**：pattern 已收窄（`'^endpoint@([2-9a-f]\|[0-9a-f]{2,})$': false`） |
| `d16c7e7c280d6143` | `80c85bd819bba61b` | [Medium] `port@2` missing from top-level…（11-06 线程同措辞另一封） | **已过期**，同上 |
| `41a52e901edbe662` | `ba50b541388e25ad` | [Low] shared HS mux modeled as `port@2` | **已过期** |

⇒ **这 9 条一律「需改补丁 = 否」**；建议按「已过期」补登（key 用 §3.3 表的新口径列）。
> 与 b 轮 §4.2 的差异：b 轮报 5 条 + 4 条「另列」，本轮去重后合并为**未登记 9 条**，判定一致。

---

## 4. ④ key 迁移债现状（本轮重点）

### 4.1 读数：**51 / 56（91.1%）仍靠旧口径 `mid_key` 兜住**

本轮把每条结论的两套 key 都算出来并与台账 col1 比对（作业件 `out/bot-review-20261203-c/key-attribution.json`）：

| 命中方式 | 条数 | 说明 |
|---|---|---|
| **legacy-only**（新口径 key **不在**台账，仅靠旧口径 `finding_key(入口 mid,…)` 命中） | **51** | 债本体 |
| **new-only**（新口径 key 在台账） | **5** | 12-03 之后新增登记的三条 + 两条 v6 旧口径补登行 |
| both / unmatched | 0 / 0 | 无「两套都不在」的漏网 |

按系列：

| 系列 | 条数 | legacy-only | new-only |
|---|---|---|---|
| `nt36536-ts-20261201` | 23 | 21 | 2 |
| `m3-v4-20261026` | 12 | 12 | 0 |
| `m8-mdss-v5-20261114` | 6 | 5 | 1 |
| `board-dts-single-…-sent-20261117` | 4 | 4 | 0 |
| `sm8750-adsp-nonsecure-20261107` | 3 | 3 | 0 |
| `haptics-v3-20261118` | 2 | 2 | 0 |
| `novatek-nt36536-panel-v2-20261201` | 2 | 2 | 0 |
| `m8-mdss-v6-20261202` | 2 | 0 | 2 |
| `aw88461-20261201-v3` | 1 | 1 | 0 |
| `sm8750-tnoc-periphid-20261127` | 1 | 1 | 0 |

**风险不是「现在报错」，而是债的性质**：旧口径 key 含**入口 mid**，同一个系列有 N 个 patch 线程就生成 N 个 key，
台账只为「当时命中的那一个」留了一行（本轮实测：12 条 `m3-v4` 跨 4 个入口 MID、21 条 `nt36536-ts` 跨 28 个入口 MID）。
⇒ 台账当前是**一结论一行**（51 行兜 51 条，无冗余；本轮另验 56 条的旧口径 key **两两互不相同**、映射表里也没有一行 legacy key 命中 2 条结论 ⇒ 追加登记不会产生「一条兜多条」的隐性放大），但只要**换入口 MID 重投 / 线程被重新分段**，
那 51 条会整批变「未处理」，全扫从 rc=2 翻成 rc=1 —— 这正是 `finding_key()` docstring 自述的原始病灶（`:174-181`）。

### 4.2 能否收敛：**能，且是纯机械活（已验证，未落盘）**

1. **映射可 100% 推导**：对 51 条逐条用 `finding_key(入口 mid, level, text)` 反查台账 col1，**51/51 全部命中、0 条无法归属**。
   成品表 = **`out/bot-review-20261203-c/key-migration-map.tsv`**
   （列：`新口径 key ⇒ 当前实际命中的旧口径 key ⇒ 系列 ⇒ 评级 ⇒ bot-mid ⇒ 结论首句`）。
2. **迁移后不退化（dry-run 实测）**：把 51 个新 key + 5 个已在册 key 合成 `/tmp/newfmt-only-ledger.tsv`（56 key，**未写入仓内台账**），
   用同一份缓存跑 `--done-ledger` ⇒ `机器人结论 56 条（未处理 0：High 0 / Medium 0 / Low 0）`、**rc 仍 2**
   ⇒ **新口径 key 单独就足够兜住全部 56 条**，旧口径行可以退休。

**建议的最小落地（本轮未执行，遵「不改脚本/台账」）**：
- **一步**：按 `key-migration-map.tsv` 往 `versions/bot-review-handled.tsv` **追加 51 行**（col1 = 新 key，
  note 里写 `同一结论的旧口径 key = <legacy>`，处置/note **逐字沿用** legacy 那一行）⇒ 台账 60 → 111 行。
- **不要**在同一轮删 legacy 行：删行的前置条件是 selftest 变异 4（`:496-505`）改为「新口径必命中」+「legacy 仍被认」两条都在，
  目前变异 4 只锁「legacy 仍被认」⇒ 现在就删 legacy，**没有测试会因此变红**，即「兼容判据被无声移除」。
- **可选的第二步**：等 d 轮确认新 key 全绿后，把 51 行 legacy 行标 `# superseded by <new key>`（保留而非删除，成本 0，收益 = 可回溯）。

### 4.3 附带一条本轮新发现（**P1，对 b 轮修法的更正**）

b 轮 §5.2 两条 P1 建议**字面执行会让覆盖率倒退**。本轮把 b 轮原文正则
`\b(1[0-9]{13}\.[0-9]{3,}-\d+-xiaqinghuan@mail\.ustc\.edu\.cn)\b`（b 轮 §5.2 P1 第一行）实现成离线原型跑真实目录：

| `patch_mids()` 变体 | 取到 MID 的目标数 | 未核 |
|---|---|---|
| 现态（`scripts/bot-review-check.py:143-170`） | 24 / 57 | 33 |
| **b 轮原文字面**（`1[0-9]{13}…` + 保留尖括号分支） | **16 / 57** | **41** |
| 修正版（把 `1[0-9]{13}` 改回 `[0-9]{14}`，其余按 b 轮） | 31 / 57 | 26 |

- 根因：本项目 MID 时间戳前缀是 **`2026…`**，`1[0-9]{13}` 的第 1 位永远匹配不上；而 b 轮的「放宽」分支**替换**了
  `:162` 原有那条能用的 `[0-9]{14}` 尖括号正则 ⇒ 净效果是**丢掉 8 个原本能取到 MID 的系列**。
  复现：`grep -n 'MDRE_NEW' /tmp/brs_c_fix.py` 两版对照，或见 §5 复现命令。
- **正确写法**：在 `:162` 的 `[0-9]{14}\.[0-9]+` 基础上只放宽「尖括号」，并把段数放宽到 `[0-9]+`（`kaanapali` 是 `.932414-2`，`haptics-v3` 是 `.32527-1`，段数不同）：
  `(?:<|\`|\*\*|\s|^)([0-9]{14}\.[0-9]+-\d+-xiaqinghuan@mail\.ustc\.edu\.cn)`。
- 修正版按系列收口 7 个：`dsi-phy-muxes-v2`、`m1-pas-dtbfw`、`m2-2026-10-13`、`m2-a2-linuxnext`、
  `m4-camss-fixes`、`pstore-ram-initrd`、`q28-dispcc-v2`。**b 轮列的 9 个里仍收不口 2 个**：
  - `m3-dwc3-v7`：真发信 MID 只在 **`.patch` 正文**里（`v8-0000-cover-letter.patch`、`superseded/0000-cover-letter.patch`），
    要收口必须**先加 b 轮 §5.2 最后那条护栏**（`:168` `read(4000)` → 全文 + 标注来源 header/正文），否则会把别的线程的评审张冠李戴；
  - 另 **3 个**（`kaanapali`、`m-gic-its-claim`、`wl2868c-driver`）落在下面两条护栏之后，不能靠放宽正则收口：
    `kaanapali`（+ `wl2868c-driver` 同因）：MID 在 `.patch` 的 **`In-Reply-To:` 引用块**
    （`v1-0000-cover-letter.patch:20`、`0000-cover-letter.patch:13`），`MID_RE` 只认 `^Message-ID:`（实测打印 pattern 确认）
    ⇒ **不要**把 `MID_RE` 改成也认 `In-Reply-To:`（那正好会造成张冠李戴）；
  - `dsi-phy-muxes-v2` 的第二次投递 MID `20261116150334.78710-1` 在**目录根**的 `logs-v2-send.log`/`40-sent.txt`，
    而 `:150` 只 `os.listdir(series_dir/logs)`（**该目录根本没有 `logs/` 子目录**）⇒ 光把 `:154` 的 `startswith("sent-")`
    改成 `re.search(r'sent')` 取不到，还需**在目录根扫 `*sent*` 文件**（b 轮 §5.1 已摸到文件位置，§5.2 的改法没覆盖到）。
- 同类护栏建议一并给：`:188-190` 与 `:209` 里 `bot_mid = bm.group(1) if bm else mid` 会**退回入口 mid**，
  使「畸形 mbox」退化成旧口径 —— 这正是 legacy 债的一个持续来源，建议显式记 `bot_mid=None` 并在输出里点名，
  而不是静默等价于旧口径。

---

## 5. 复现命令（父代理可直接跑）

```bash
cd /home/xuqianhui/y700-elden

# ① 自测（24/24 PASS, rc=0）
python3 scripts/bot-review-check.py --self-test

# ② 空缓存全扫（本轮 4m58s；rc=2，net=109，57 目标 / 34 未核 / 56 条 / 未处理 0）
python3 scripts/bot-review-check.py --series-dir patches/upstream --cache "$(mktemp -d)"

# ③ key 归属读数（51 legacy-only / 5 new-only）+ 新口径单独兜底验证（rc 仍 2、未处理仍 0）
python3 -c "import json;d=json.load(open('out/bot-review-20261203-c/key-attribution.json'));\
import collections;print(collections.Counter(x['match'] for x in d))"
{ echo '# synthetic'; awk -F'\t' 'NR>1{print $1}' out/bot-review-20261203-c/key-migration-map.tsv; } >/tmp/nf.tsv
python3 -c "import json;[print(x['key']) for x in json.load(open('out/bot-review-20261203-c/key-attribution.json')) if x['match']=='new-only']" >>/tmp/nf.tsv
python3 scripts/bot-review-check.py --series-dir patches/upstream --cache "$CACHE" --cache-ttl 86400 --done-ledger /tmp/nf.tsv

# ④ 覆盖缺口（22 条未登记：6H/11M/5L）
python3 scripts/bot-review-check.py --mid 20261013002124.332074-1-xiaqinghuan@mail.ustc.edu.cn   # m2 2 High
python3 scripts/bot-review-check.py --mid 20261028120442.99375-1-xiaqinghuan@mail.ustc.edu.cn    # board-DTS 草稿 11 条
python3 scripts/bot-review-check.py --mid 20261104032706.210042-1-xiaqinghuan@mail.ustc.edu.cn   # dwc3 v8 5 条
python3 scripts/bot-review-check.py --mid 20261106112811.963923-1-xiaqinghuan@mail.ustc.edu.cn   # dwc3 v8 4 条

# ⑤ 取证行号
grep -n 'gamma_lut->data\|PGC_TBL_LEN\|kzalloc_obj' build/elden-tree/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c   # 825/831/886
grep -c 'gamma_lut->length' build/elden-tree/drivers/gpu/drm/msm/disp/dpu1/dpu_crtc.c                            # 0
grep -n 'drm_atomic_helper_commit_planes' build/elden-tree/drivers/gpu/drm/msm/msm_atomic.c                       # 248 nonblock=0
grep -n '^+&qupv3_2\|^+&i2c10' patches/upstream/board-dts-single-20261113-sent-20261117/0001-*.patch              # 118 < 122（字母序仍违例）
grep -rl 'cci1_1_default\|cci@ac7b000' patches/upstream/elden-dts-v12-20261201 patches/upstream/board-dts-single-20261113-sent-20261117 patches/upstream/board-dts-pending-20261202; echo "命中=0"

# ⑥ b 轮修法反例（覆盖率 24 → 16 的复现原型在 /tmp/brs_c_fix.py；两版只差那个字面正则）
```

---

## 6. 待父代理处置清单（本 agent 未改动任何仓内文件、未登记、未回复）

| # | 事项 | 证据锚点 | 最小改法 |
|---|---|---|---|
| **P1** | **台账 key 迁移未做完**：51/56 条只靠旧口径行兜住 | `out/bot-review-20261203-c/key-attribution.json`；映射 `key-migration-map.tsv` | 按映射表**追加 51 行**新口径 key（note 沿用 legacy 行 + 记 `superseded 的旧 key`）；**本轮不删 legacy 行**（变异 4 未锁「新口径必命中」，删了无测试会红） |
| **P1** | **b 轮 §5.2 P1 修法有错**：字面执行让 MID 覆盖 24→16 | §4.3（两版原型实测） | 改 b 轮建议里的 `1[0-9]{13}` → `[0-9]{14}`，并把「放宽」写成**追加**分支而非替换 `:162`；落地前先在 57 目录上跑「覆盖率不得 < 24」这条门禁 |
| **P1** | 台账补登 §3 的 **22 条**（2 条 m2 + 11 条 board-DTS 草稿 + 9 条 dwc3 v8），文案分三档：成立在飞 / 曾成立已修 / 已过期（代码面消失） | §3.1–§3.3 逐条 key | 仅登记，不动代码；`eec47be03c1467ff` 必须写「已修」而非「面消失」；11 条归属写 **board-DTS 草稿线程 `20261028120442.99375-1`**，不写 wl2868c 驱动 |
| **P1** | m2 [High] gamma LUT 修件（已得 Dmitry R-b）静默 **≈16 天** | `dpu-gamma-lut-v2-20261113-sent-20261117/0001-*.patch:23-24`；`reports/upstream-m-series-recon-20261129.md:71` | 若要 ping 维护者：按 `AGENTS.md` 外发闸**先** `scripts/send-approval.sh --request --series …`，本轮不发信 |
| **P2** | `patch_mids()` 三处取值面：①`:150/154` 目录根 `*sent*` 也要扫（`dsi-phy-muxes` 无 `logs/`）；②`:168` `read(4000)` → 全文 **+ 来源标注**（header vs `In-Reply-To` 引用块）；③未核分类 `never-sent`/`gap`/`bad-mid` | §4.3、§0 B/C 类 | 覆盖率门禁 + selftest 夹具（`.932414-2` 段数、`2026` 前缀、`In-Reply-To` 不得当发信 MID） |
| **P2** | `fetch()` 区分 404 与网络失败（现打印 `fetch failed rc=0`，`:93-97`）；`:188/209` `bot_mid` 退回入口 mid 应显式记 `None` | §3.3 的 4 个 404、§4.3 末段 | 小改；否则「README 记错 MID」与「网络抖」在 rc 上不可分，且 legacy 债有持续来源 |
| **P2** | `--series-dir` 打印「无 `.patch` ⇒ 跳过」计数（现 123 目录里 **66 个静默略过**，`57 个目标` 读起来像全覆盖） | §0 摘要行、a 轮 §4.3（本轮仍在） | 摘要加一行 |
| **P3** | 板件 phandle 字母序 [Low] 现役件仍违例（`118 < 122`），备料件已对 | `bot-review-backlog-triage-20261202.md:103` | 不单独发版；下次因实质改动重发时带上（与既有决定一致） |
| **P3** | m2 [High] #2（`atomic_begin` 里 GFP_KERNEL）判「严重度不成立」 | §3.1 | 记备忘，不立项；若日后 msm commit_tail 改走 nonblock 路径会转真 |

---

## 7. 本轮边界（如实）

- **未改** `scripts/**`、`patches/**`、`TASKS/**`、`versions/bot-review-handled.tsv`；未 `--record`/`--mark-done`、
  未回任何机器人、未 commit/push、未上机/写设备。§4.2 的 dry-run 台账写在 `/tmp/nf.tsv`（合成件，非仓内台账）。
- 全扫 stdout/stderr 与 rc **原样**留档 `out/bot-review-20261203-c/`；§3/§4 的补核与 key 计算是
  **只读复用工具自身函数**（`mbox_messages / is_bot / RATE_RE / finding_key / patch_mids`）在离线原型里跑的，
  不是工具本身的输出 —— 该区分同 a/b 轮的口径。
- pristine 行号基线 = `build/elden-tree` 的 `aebb72744764 Linux 7.4-rc3`（工作区 clean，本轮实测）；
  12-03 更新的侦察报告 `reports/upstream-m-series-recon-20261203.md` 无 gamma LUT 合入记录，最新可用侦察仍是 11-29 那份。
- 5 个 404 MID（`m3-dwc3` 4 个 + `m-gic-its-claim` 1 个）已改用真发信 MID 复核，不存在「取不到就当没有」的假绿。
