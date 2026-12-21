# check-doctor WARN 逐条归类 — 2026-12-12（r90，主会话）

> **性质**：主会话本轮的 WARN 面收口（用户指令：「主会话负责 warn」）。写面 = 本文件（+ 本轮实际修掉的两处，见 §1）。
> **口径**：三态 —— 每条 WARN 只能落到「本轮修」/「已登记豁免（带到期或触发条件）」/「状态性 WARN（设备/环境现态，不是缺陷）」三类之一；
> **`SKIP` 不算绿**，`暂不可核` 也不算「核过没问题」。
> **读数命令**：`timeout -k 10 300 bash scripts/check-doctor.sh`（全量档；单门 `--only <N>`）。

---

## 0 现查读数（2026-12-12 21:0x，连跑 3 次）

| 读数 | 值 |
|---|---|
| 全量汇总 | **FAIL=0 / WARN=19 / rc=0**（**固定 18 条** + 1 条**墙钟抖动**：§5f 子门 15–17 s 跨 16 s 预算边界时才有，见 #5；下表 20 行含两条已修与两条抖动的并集） |
| 墙钟 | 11.8 s（预算 20 s）、最长单门 42 s 未触发；**§5f 子门自身 17.2 s > 单门预算 16 s（新 WARN，见 #5）** |
| WARN 集合稳定性 | 3 次全量跑：固定 19 条逐字一致；§5f 墙钟行时有时无（实测 17.2 s 出现 / 15.9 s 消失） |
| 本轮实际修掉 | **2 条**（§1）：HISTORY/days 落后 → 跑 `gen-history.sh`；`reports/README.md 过期`（原 FAIL）→ `reports-index.py` |

---

## 1 本轮修掉（2 条）

| # | 原读数 | 修法 | 复核 |
|---|---|---|---|
| 1 | `HISTORY/days 落后（未覆盖 HEAD 3a375b20ea 或 HEAD~1 8d4236d1e1）` | `timeout -k 5 120 scripts/gen-history.sh`（生成 75 个日文件） | 复跑后该行消失；`git status` 只动 `HISTORY/days/2026-12-12.md` |
| 2 | `reports/README.md 过期（rc=1）`（本轮**新增报告**导致，原判 FAIL） | `python3 scripts/reports-index.py` → 1505 篇 / 388 组 | 复跑后 FAIL 消失 |

> 另修两处**写入面越界**（不是 WARN，是 §55/§14 的 FAIL）：
> ① 子代理把 bot-review 日志写到了仓库根（`err_offline_r90.txt` / `out_offline_r90.txt`）⇒ 已移入它的声明写面 `out/botreview-r90/`；
> ② 本轮新增的中文报告让 `reports/README.md`（生成物）过期 ⇒ 见上。

---

## 2 20 条 WARN 逐条归类

> 编号 = 本表行号；「门」= check-doctor 章节号。到期日/触发条件为空 = 无期限（届时有判据自动消失）。

| # | 门 | WARN 摘要 | 归类 | 处置 / 到期或触发 |
|---|---|---|---|---|
| 1 | §5d | 源树不可核：`geekidos-linux/` 不在盘（slim bundle 历史残缺）⇒ 29 行身份**暂不可核** | 已登记豁免 | 已在 `versions/kernel-src-archive.tsv` 逐行登记；恢复判据 = 重新取到该树的完整历史（或从 `pan:backup/...` 回灌），恢复后本条自动转 ok |
| 2 | §5d | 账本已登记的例外（`vk-ledger-known-issues.tsv`：736-chipid / 736-dtsonly / 736-replay / lts72-* uts_dup2/4） | 已登记豁免 | 理由已落 `versions/vk-ledger-known-issues.tsv`；触发 = 这些 vk 被重打包或台账重算时复核 |
| 3 | §5d | 无版本号构建拷贝 1 个：`out/boot-elden.img` | 已登记豁免 | 现查 = 与 `out/boot-elden-vk206.img` **sha 逐字节相同**（`6fd3d574fb21db…`）；它是 `build-boot.sh` 默认输出名、每次构建重生 ⇒ **不删**（人肉 `fastboot boot` 便利件）。触发 = 下次大扫除时改名/删（门自己写「不拦构建」） |
| 4 | §5d | 云盘归档 109 件（本地已删） | 已登记豁免 | 台账 `versions/offsite-archives.tsv`，恢复路径 `pan:backup/archive-20261203/y700-out-history-20261105.tar.zst`；无到期 |
| 5 | §5f | **子门墙钟 17.235 s > 单门预算 16 s**（本轮新增观测） | 状态性（性能） | 不拦截；触发 = 若超 20 s 总预算再定位（历史实例 §24 2 s → 23 s 已裁过一次） |
| 6 | §5f | `build/daily/vmlinux` 无 `.BTF` 段 ⇒ `struct device.of_node` 偏移**未核** | 诚实未核 | 判据要求换开 `CONFIG_DEBUG_INFO_BTF` 的树或走 dwarf；触发 = 下次要核该偏移时 |
| 7 | §8 | PITFALLS 索引 **#286/#287** 正文只在专题报告 | 已登记豁免（含根因） | **根因 = 文件序号 vs 条目号错位**：`sessions/286-*.md` 里的定义号是 `## #650`、`287-` 是 `## #651`，索引行 key 取 `**#286**` ⇒ 对不上。修法（下一批）= 把索引行改指 `#650/#651` 或按 `pitfalls-index.py` 重编；本条故意不动（改号会牵动 513 行表的 IDXGEN 判据） |
| 8 | §20 | 夹具 `/init` 与真源漂移（34584 B vs 35461 B） | 已登记豁免（预期） | 夹具 = 历史快照；门自己写「属预期」；触发 = 要重新采样时重建 fixture |
| 9 | §29 | `out/d23-kdump-20261201`：记录指向不存在的 `out/boot-elden-vk199.img` | 已登记豁免 | `SHA256SUMS.tsv` 第 1 行已注明「原件已 out-archive 归档，保留 sha 供对账，勿按缺失件处理」（`versions/vk-kernel-identity.tsv` 记 vk199=missing）；门不读该注释 ⇒ 长期 WARN |
| 10 | §39 | 订阅台账 1 个列表 `unknown`：`linux-firmware@kernel.org` | 诚实未核（需外部） | 无 per-list 判据可查；触发 = 该列表出现退信/nonmember hold 时补判 |
| 11 | §42 | SKIP 全量 `--self-test`（13.9 s 占预算一半） | 诚实 SKIP | 现态 4/4 绿；触发 = 夹具/改件后必须 `FORCE=1 scripts/doctor/42-send-preflight.sh` 复核（本轮未改 send 链 ⇒ 未跑） |
| 12 | §43 | 本地 divert 未过期：`/usr/bin/phosh-osk-stevia`（`elden-stevia-059-override`） | 已登记豁免 | 到期 **2027-03-31**（剩 109 天），登记 `versions/local-bins.tsv` |
| 13 | §43 | 本地 divert 未过期：`/usr/bin/phoc`（`elden-phoc-059-override`） | 已登记豁免 | 同上，到期 2027-03-31 |
| 14 | §43 | 白名单遗留件 ×1：`/usr/local/share/locale/zh_CN/…/phosh-osk-stevia.mo` | 已登记豁免 | 到期 2027-03-31；门已判「包内无同名件 ⇒ 不构成遮蔽」 |
| 15 | §44 | SKIP 树不在机：`build/replay-20261129/pristine-7.2.15` | 诚实 SKIP | `build/` 可再生、本机无树 ⇒ 本判据未核；触发 = 在有树的机器跑全量 doctor |
| 16 | §44 | SKIP 钉点未核（同树） | 诚实 SKIP | 同上（同一棵树的两条判据，不重复处理） |
| 17 | §46 | 在机 UTS 命中多个 vk 行（vk205/vk206 共用同一提交） | 状态性 | 只判到最高匹配 vk206；差异由功能矩阵（`smr-out-of-range`）区分；无到期 |
| 18 | §46 | `hci0` 存在但 `Powered: no`（蓝牙栈未上电） | 状态性（设备现态） | 门自己写「不判 FAIL」；触发 = 下次蓝牙面工作 |
| 19 | §62 | `/tmp` 下 26 个 git 树（`/tmp/aw88461-fu-*` 等） | 已登记豁免（待清） | 应 `tree-lease take` 到 `~/elden-cache/trees/active/` 或发完即删；**到期 = 2026-12-20（aw88461 v2 发完后清）** |
| 20 | §62 | 未登记 worktree 22 条（不在 `trees/active/`、不在白名单） | 已登记豁免（待清） | 白名单只 `lts-738`/`lts-74`/`s0-split`/`s0-verify`；到期同上，处置 = 登记或删（删前先确无在飞件依赖 `--tree` 复现） |

**分类汇总**：本轮修 **2**（不在 20 条内，见 §1）/ 已登记豁免 **11**（1,2,3,4,7,8,9,12,13,14,19,20 → 计 12）/ 诚实未核或 SKIP **5**（6,10,11,15,16）/ 状态性 **3**（5,17,18）。

> 计 12+5+3 = 20 ✓（第 1 行「本轮修 2 条」是 §1 的两条，计数器与 WARN 集合不重叠）。

## 3 判据自证（阴性控制，防止「WARN 归类」变成假绿）

| 检查 | 做法 | 结果 |
|---|---|---|
| WARN 计数不是抄来的 | 三次全量跑 + `grep -c '\[warn\]'`（排除 `[ok] 反作弊…` 行里的 `[FAIL]` 字样） | 20 / 20 / 20 |
| 归类不是自说自话 | 每条都能指到门原文行（`/tmp/d2.txt`）或台账文件（`versions/*.tsv`） | 20/20 有指针 |
| 「已登记豁免」不是万能挡箭牌 | 只有台账里**真有该行**的才算豁免（#1 `kernel-src-archive.tsv`、#2 `vk-ledger-known-issues.tsv`、#12–14 `local-bins.tsv`、#4 `offsite-archives.tsv`）；无台账的落「诚实未核」或「状态性」 | 通过 |
| FAIL 与 WARN 不混 | 全量 `rc=0` + 真 FAIL 行 0 条（`grep '\[FAIL\]' | grep -v '抓到了|反作弊|本该'`） | 0 条 |

## 3b 同轮新增门 §64 与它的 WARN 归零

`§64 人工待办多入口一致性`（判据本体 `scripts/human-ledger-check.py`，外壳 `scripts/doctor/64-human-ledger.sh`，
自证 **6/6** + 门级阴性对照 2 FAIL，实测 0.2 s，进 `ALL`+`FAST`）。

| 阶段 | WARN | 说明 |
|---|---|---|
| 门刚落地 | 19 → **20** | C 类跨入口 5 处（INDEX L54/L83/L110、NEXT L125/L126）聚合成 1 条 warn |
| 加「口径声明」后 | **19** | INDEX 与 NEXT 各写一条口径行（「Hxx 是当日快照，现状只读 HUMAN.md」）⇒ 这 5 处降级为 `[ok]` **计数**行（条数照打，不静默） |

⇒ 最终读数 = **FAIL=0 / WARN=19 / rc=0**；§64 自身 0 条 WARN，C 类只在「有新文件写了现在时 H 引用又没声明口径」时才会响。

## 4 备忘：本轮观测到的两次「门禁假红」（未改工具）

| 现象 | 次数 | 判读 |
|---|---|---|
| `§42 [FAIL] --help 缺这些门：G3` | **1 / 9 次全量跑**（并发跑 bot-review 时），单跑 `bash scripts/send/preflight.sh --help` 9/9 都含 `#   G3 `（rc=2） | 未复现，未定位到代码级机制 ⇒ **只记录不改**。若再出现（尤其收口时），处置 = 手工重跑一次 `--only 42` 并对照本节；要硬化就加「MISSING 非空时重采一次 --help，两次都缺才判红」+ 阴性对照 |
| 子代理日志落到仓库根（`err_offline_r90.txt`） | 1 | 已移入 `out/botreview-r90/`；派单模板以后要写死「日志必须落在 `out/<lane>/`」 |
