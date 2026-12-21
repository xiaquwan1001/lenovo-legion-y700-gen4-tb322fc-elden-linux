# 机器人评审机检的 MID 覆盖缺口 —— 第 4 来源（`out/` 真发记录反查）修完后的实测

> 轮次：2026-12-06 第三十六轮工具 lane。**零外发**（只读 lore / 只写本仓工具与台账文件）。
> 工具：`scripts/bot-review-check.py`（`--selftest` **77/77**）。
> 全扫原始输出：`out/bot-review-r37-sentmid-20261206/{before,after}.{stdout,stderr,rc}`
> 归属台账：`versions/bot-review-sent-mids.tsv`（306 行 = 53 归属 + 253 否决）

## 0. 结论摘要

| 项 | 读数 |
|---|---|
| 全扫「未核」 | **41 → 33**（消掉 8 条，新增 0 条） |
| 新增可见机器人结论 | 73 → 121 条（+48，未处理 0 → 48：High 11 / Medium 29 / Low 7 / `-` 1） |
| 全扫退出码 | **2 → 1**（有未处理 [High]；见 §7，这是**新暴露的存量结论**，不是扫描失败） |
| 第 4 来源成本 | 303 个记录文件、320 条候选、**133 个唯一 MID**（冷缓存时最多 +133 次 lore 请求，1 s/次串行限速） |
| 被点名的三条 | `pstore-ram-initrd-overlap-20261116` ✅ 归属成功；`elden-dts-v12-20261201` ❌、`wcn7861-bt-binding-20261204` ❌ —— **两者从未投递**（§6） |

## 1. 问题复现（改前）

```
python3 scripts/bot-review-check.py --series-dir patches/upstream --cache-ttl 1800 --no-sent-records
⇒ 小结：70 个目标，未核 41，机器人结论 73 条（未处理 0）
   rc=2   （out/bot-review-r37-sentmid-20261206/before.*）
```

根因确认（与 `TASKS/NEXT.md` §4.0 原判一致）：`patch_mids()` 只认三个**系列目录内**的来源
（`logs/sent-*` / `*.md` 里的 `<…@mail.ustc.edu.cn>` / `.patch` 自带 `Message-ID:`），而真发记录有一部分
只落在 `out/mail-*/…`（`SENT.md`、`ping-*.txt`、`logs/*.txt`、`triage-*.json`）。

## 2. 判据（比原提纲更严，宁缺勿错）

三条判据都实现成**可机检的确定性判据**，不靠语义猜测：

| 判据 | 实现 | 形状 |
|---|---|---|
| **a 本地定位** | `build_sent_record_index()`：MID 所在行 ±10 行内出现 (i) 该系列目录名 或 (ii) 该系列补丁 Subject 的 3 连续词片段，**且该片段只属于本系列**（按同级兄弟系列的文档频率过滤：`arm64 dts qcom` 这类公共片段 df>1 直接丢弃） | 纯本地，无网络 |
| **b Subject 确认** | `confirm_attribution()`：取该 MID 的线程，**只认该 MID 那封信自己的 Subject**（不是整条线程的全部 Subject），归一去 `Re:`/`[PATCH vN M/N]`/`(was: …)` 后与系列补丁 Subject 比：`equal`（完全相等）或 `contains`（**较短一方整段**作为连续词出现，≥3 词） | 需要一次 lore 请求（与随后的扫描复用同一份 mbox） |
| **c 取不到 ⇒ 不归属** | `fetch()` 失败（404/空 body/超时）⇒ 不归属、按「未核」处理、原因里点 `c:`，并写负缓存 7 天后重试 | fail-closed |

**三处比提纲更严的地方（都是本轮实测踩出来的，不是预防性设计）：**

1. **b 只认入口信自己的 Subject。** 一开始用「线程里所有 Subject」比对，结果 `20261028120442.99375`（wl2868c binding）
   的 lore 线程里并进了同批投递的板级 DTS 补丁，于是这条 MID 被归给 `elden-dts-v10-delta-20261205`
   —— 而那个目录 README 首行写着**未投递**。整线程比对待人可以「隔空归属」，已改掉。
2. **b 的弱形态从「覆盖 80% 词」收紧成「整段包含」。** 80% 让
   `…elden describe the wl2868c regulators` 与 `…elden describe camera` 命中 7/8 词 ⇒ 同一枚假归属。
   收紧后实测丢掉 1 条误归属、**没丢任何真归属**（见 §4 的 25 条 `contains` 全部是「实发 Subject 比补丁
   Subject 长/短一点」这一类真漂移）。
3. **尖括号形态要求 local part 含数字。** `<xiaqinghuan@mail.ustc.edu.cn>` 是收件人地址不是 MID，
   首版混进 40 余条，全会变成 404 请求。

归属结论**落缓存** `versions/bot-review-sent-mids.tsv`（4 列：系列 / MID / 依据 / 核查日期；依据字面 = 判据号
`a+b:equal`、`a+b:contains:N`、`b:…`、`c:…`）。下一轮：`a+b:` 行**零反查**直接算 MID；
`b:` 行永久有效（Subject 不像不会变）；`c:` 行 7 天后重试（`SENT_MID_NEG_TTL_DAYS`）。

## 3. 新来源实现（`scripts/bot-review-check.py`）

| 函数 | 作用 |
|---|---|
| `sent_record_files(repo)` | 枚举 `out/mail-*/**` 的 md/txt/log/json + `out/*/SENT.md`（本轮 303 个文件） |
| `build_sent_record_index(targets, files)` | 一趟扫完，给每个目标系列出候选 `[(mid, "出处:行")]`（判据 a） |
| `patch_mids(series_dir, sent_records=…)` | 第 4 来源并进 MID 列表，来源标签 `sent-record:<出处>`（**不传就完全不启用**，patchwork 路径据此保持纯本地） |
| `confirm_attribution(series_dir, mid, raw)` | 判据 b（入口信 Subject） |
| `load_sent_mids` / `sent_mid_state` / `append_sent_mid` | 归属缓存读 / 判态 / 幂等追加 |
| `analyse_mbox()` | 从 `analyse()` 拆出：归属判定与扫描**共用同一份 mbox**（省一半请求） |
| `--no-sent-records` | 关掉第 4 来源 = 改前行为逐行复现（§1 的基线就是这么取的） |
| `--sent-mids FILE` / `--lore-min-interval SEC` | 缓存路径（默认 `versions/bot-review-sent-mids.tsv`）/ lore 串行限速（默认 1.0 s） |

自检从 67 增到 **77**（新增 10 条 check，落在 3 个用例里）：①归属成功（含「第二轮走缓存、不重写」）；
②Subject 不像 ⇒ 不归属且原因点 `b:`、负结论落缓存；②b 共享长前缀但尾部不同 ⇒ 不归属（今天这条 bug 的回归守卫）；
③lore 404 ⇒ 不归属、记 `c:`、窗口内零新请求；另加「记录里无系列名 ⇒ 连候选都不是」的反面。
三个用例都做过变异验证（删 b 判据 / 删缓存写 / 删本地定位，各自变红）。

## 4. 归属结果表（53 条归属，`a+b:` 全部可指回 `versions/bot-review-sent-mids.tsv`）

| 系列 | 归属 MID | 依据分布 | 出处（`out/` 记录，例） |
|---|---|---|---|
| board-dts-conformance-20261201 ★ | 5 | equal ×5 | `out/mail-20261202/SENT.md:32`、`out/mail-20261028/triage-20261028.json:956` |
| board-dts-pending-20261202 ★ | 1 | contains:10 | `out/mail-20261126/re-sashiko-v10-core-nodes.txt:3` |
| pstore-ram-initrd-overlap-20261116 ★ | 1 | equal | `out/mail-20261125/ping-pstore-initrd-overlap.txt:3` |
| m2-2026-10-13 ★ | 3 | contains:10/12 ×3 | `out/mail-*` 投递包 |
| m3-dwc3-v7-20261106 ★ | 2 | equal ×2 | 同上 |
| m3v5-fix-20261030 ★ | 1 | contains:9 | 同上 |
| m4-camss-series-20261029-v3 ★ | 23 | equal ×11、contains:8/9/10/11 ×12 | 同上 |
| m4-camss-v2-20261031 ★ | 3 | equal ×2、contains:8 | 同上 |
| m-gic-its-claim-20261024 | 1 | contains:10 | 同上 |
| haptics-v3-20261118 | 6 | equal ×2、contains:7/8/9 | 同上 |
| wl2868c-v12-20261117 | 4 | equal ×3、contains:7 | 同上 |
| battmgr-sdp-20261129-v17 / dpu-gamma-lut-v2… / sm8250-widgets-20261202 | 各 1 | equal | 同上 |

★ = 本轮由「未核」转成「已核」的 8 个系列。

## 5. 前后未核对比

| | 改前（`--no-sent-records`） | 改后 | 差 |
|---|---|---|---|
| 未核系列 | 41 | **33** | −8（新增 0） |
| 机器人结论 | 73 | 121 | +48 |
| 未处理 | 0 | 48（High 11 / Medium 29 / Low 7 / `-` 1） | +48 |
| 退出码 | 2（扫描不完整） | 1（未处理 [High]） | rc 语义变化见 §7 |

消掉的 8 条（逐条）：`board-dts-conformance-20261201`、`board-dts-pending-20261202`、`m2-2026-10-13`、
`m3-dwc3-v7-20261106`、`m3v5-fix-20261030`、`m4-camss-series-20261029-v3`、`m4-camss-v2-20261031`、
`pstore-ram-initrd-overlap-20261116`。

## 6. 被点名的三条系列，逐条交代

| 系列 | 结果 | 证据 |
|---|---|---|
| `pstore-ram-initrd-overlap-20261116` | ✅ **归属成功**（`20261116040049.434247-1`，依据 `a+b:equal`） | 出处 `out/mail-20261125/ping-pstore-initrd-overlap.txt:3`；该 MID 的入口 Subject = `[PATCH 1/2] init: initrd: add initrd_phys_range()` 与系列 `0001` 逐字相同。**顺带查明**：它自己的 `logs/40-sent.txt` 有 3 条 MID，但文件名不以 `sent-` 开头、且 MID 是裸串（无尖括号）⇒ 现有来源 1/2 都读不到（见 §8 类 A） |
| `elden-dts-v12-20261201` | ❌ **不归属，且不该归属** | `patches/upstream/elden-dts-v12-20261201/README.md:1`：**「v12 备料（未投递、未 commit、日常线树未动）」**；目录内 0 条 MID、`logs/` 只有 dtbs-check/config-prep。原文里「已投」指的是 `../elden-dts-v10-20261126/`，不是本目录 |
| `wcn7861-bt-binding-20261204` | ❌ **不归属，且不该归属** | `out/mail-20261204/wcn7861-bt-binding/README.md`：**「DRAFT ONLY / 不可单独投」**，punch list 第 3 条还写着「用户批准后才发」。binding 后来随 `wcn7861-bt-v3/v4` 走（那两条也因冻结/未发而记未投递，见 §8 类 B） |

⇒ 原判「这三条是真假缺口」里**只有 pstore 成立**；另两条是本轮才查清的「从未投递」，把它们判成
「假缺口」会诱导下一轮去补不存在的发送记录。**这正是「先核实再修」比「按数量好看」值钱的地方。**

## 7. +48 条新可见结论从哪来（rc 2 → 1 的解释）

| 来源 | 条数 | 说明 |
|---|---|---|
| 本轮新归属的 2 个系列 | 9 | `board-dts-conformance-20261201` 7 条、`board-dts-pending-20261202` 2 条 —— 以前**根本扫不到** |
| 本来有本地 MID、第 4 来源又补了额外线程 | 39 | `wl2868c-v12-20261117` 19、`m4-camss-series-20261029-v3` 12、`m3-dwc3-v7-20261106` 4、`haptics-v3-20261118` 2、`m2-2026-10-13` 2 |

第二类是**同一类假缺口的另一半**：这些系列的 `logs/sent-*` 只记了 cover（或少数几枚）MID，逐枚补丁的
机器人回帖从来没被扫过。要不要把它们一起收进来（= 第 4 来源只做「救 0 MID 的系列」还是「对全部系列
追加」）是个策略问题 —— **本轮取「追加」（提纲原文就是「加来源」）**，并保留 `--no-sent-records` 一键退回。
若要改成「只救 0 MID 系列」，是在 `scan()` 里把 `sent_records` 只在 `not tmids` 时传入的一行改动（本轮未做）。

这些结论全部产生于 2026-10/11（早于台账建账），并非本轮新投递的回帖；是否登记进
`versions/bot-review-handled.tsv` 属判读裁决，本 lane 不做（只报）。

## 8. 残余 33 条未核清单与原因

分类依据 = 该系列目录内**自述证据**（文件:词）+ 目录内有无 MID。**没有一条是「第 4 来源漏了」**。

### 类 A：目录里有真发记录，但现有来源 1/2 的**文件名/形态**读不到（6 条，与第 4 来源无关）

| 系列 | 目录内记录 | 读不到的原因 |
|---|---|---|
| dsi-phy-muxes-v2-20261116 | `logs/40-sent.txt`（3 MID，`Result: 250`） | 文件名不以 `sent-` 开头 |
| m1-pas-dtbfw-20261027 | `SENT.md`（`Result: 250`）、README 1 条裸 MID | 源码 2 只认 `<…>` 形态 + 14 位数字 |
| m2-a2-linuxnext-20261027 | `SENT.md`（`Result: 250`） | 同上 |
| m4-camss-fixes-20261029 | `SENT.md`（`Result: 250`、已投） | 同上 |
| q28-dispcc-v2-20261029 | `SENT.md`（`Result: 250`、已发） | 同上 |
| m-gic-its-claim-20261024 | README「已发 / `Result: 250`」记的 `20261024073343.795643-1` | 该 MID lore **404**（记错了或已失效）⇒ 属真缺口，得人工找正确 MID |

修法（下一轮，需改判据）：来源 1 的文件名从 `sent-*` 放宽到 `*sent*.txt`；来源 2 接受裸 MID 形态。
**本轮没做** —— 那是另一条判据改动，与本轮「加第 4 来源」不同源。

### 类 B：目录自述**未投递/草稿/冻结/DRAFT**（19 条，工具口径应记「未投递」而非「未核」）

`arm-smmu-qcom-smr-mask-20261204`(README 未发)、`ath12k-bdf-20261201`(patch 内 DRAFT)、
`camss-csiphy-24-v2-20261117`(SENT-PREP「不发/未发」)、`charger-icl-20261125`(「从未投递过（冻结期）」)、
`elden-dts-v10-delta-20261205`(README 未投递)、`elden-dts-v12-20261201`(README 未投递)、
`iris-rc5-20261130`(未发)、`kaanapali-tnoc-periphid-20261127`(SUPERSEDED「不要投递」)、
`kbuild-dtbinst-20261129`(SENT.md 未发)、`m3-3-2026-10-13`(未发)、`m3-6-2026-10-13`(未发)、
`m6-b5-v2-20261102`(未发)、`rebase-20261204`(DRAFT/不发)、`sm8750-battmgr-silent-success-20261202`(不发/未投递)、
`sm8750-eas-capacity-20261202`(未发)、`wayland-navigation-intent-20261129`(README-rfc 不发/未投递)、
`wcn7861-bt-binding-20261204`(`out/mail-20261204/…` DRAFT ONLY)、`wcn7861-bt-v3-20261205`(冻结/不发)、
`wcn7861-bt-v4-20261206`(冻结)

⇒ 这一类的「未核」是**工具口径缺陷**（docstring 早写了「只有 dry-run 的系列 = 未投递，不算未核」，但代码
没实现）。改它要决定「未投递」是否也参与退出码 —— 属产品口径，**本 lane 不改**，只把清单与证据摆出来。

### 类 C：无 MID、目录里也没有自述证据（8 条，需人工判定）

`camss-drop-contiguous-20261113`、`camss-icc-20261031`、`dispcc-reset-v2-20261113`、
`m3-1-v5-dt-resend-20261102`、`m3-4-2026-10-13`、`phoc-im-keyboard-grab-2026-10-18`、
`wcn7861-bt-driver-20261205`、`wl2868c-driver-20261028`
（目录内容只有 `.patch`，或 README 无任何发送相关字样；看着像某个已投大系列的拆件，但没有发送记录 ⇒ 不猜）

## 9. 复现命令

```bash
# 改后（含第 4 来源）
python3 scripts/bot-review-check.py --series-dir patches/upstream --cache-ttl 1800
# 改前基线（第 4 来源关掉，输出与 12-06 之前逐行同口径）
python3 scripts/bot-review-check.py --series-dir patches/upstream --cache-ttl 1800 --no-sent-records
# 自检
python3 scripts/bot-review-check.py --selftest      # 77/77
# 归属台账现查
awk -F'\t' '$3 ~ /^a\+b/ {c[$1]++} END{for(s in c) print c[s], s}' versions/bot-review-sent-mids.tsv | sort -rn
```

## 10. 成本与风险

| 项 | 读数 / 处置 |
|---|---|
| 冷缓存请求 | +133 次 lore（1 s 串行限速 ⇒ 全扫最长 ≈4 min）。本轮实际 `net=0`（133 条候选线程全部命中 mbox 缓存，是前几轮扫过的线程），`cache=174` |
| 429 | 未出现（`--lore-min-interval 1.0` 默认开启；单进程串行，无并发） |
| 误归属 | 已修 2 处（整线程 Subject / 80% 覆盖）；残留风险 = 「同一枚补丁被多个目录各存一份」时两条都算归属 —— 属事实（同一线程），报告里按系列分别记账 |
| rc 语义 | 41→33 的同时 rc 2→1：不是扫描不完整消失，而是**新暴露的存量 [High] 11 条**。要恢复 rc=2 语义须先清这批存量 |
| 写盘 | 每次扫描会**追加** `versions/bot-review-sent-mids.tsv`（幂等，不删不改旧行；`--no-sent-records` 时零写入） |
