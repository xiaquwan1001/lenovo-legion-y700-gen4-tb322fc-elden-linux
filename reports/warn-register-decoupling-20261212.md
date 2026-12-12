# 拆门禁耦合（一）：WARN 登记台账 —— 20 条 WARN → 0（2026-12-12 主会话）

> **性质**：用户指令「拆门禁耦合，扁平化管理；几个 warn 也要拆」的第一批。写面 = `scripts/check-doctor.sh`、
> `scripts/doctor-warn-register.py`（新）、`versions/doctor-warn-register.tsv`（新）、`scripts/README.md`（生成物）、本文件。
> **零设备写、零外发、零构建**。
> **前一批**（WARN 20→16 + INDEX 下沉）= `reports/warn-cleanup-and-index-slim-20261212.md`。

---

## 0 读数

| 量 | 前一批收口 | 本批 |
|---|---|---|
| `check-doctor` 全量 | FAIL=0 / **WARN=16** | **FAIL=0 / WARN=0**（墙钟 10.5 s） |
| WARN 登记台账 | 不存在 | **16 行**（exempt 8 / skip 4 / state 2 / pending 1 / perf 1），本轮命中 **15/15**（`*` 段是条件性墙钟，不计） |
| 台账处理器自证 | — | `--selftest` **5 条断言 OK**（每次全量跑都重跑） |

复跑：`timeout -k 10 600 bash scripts/check-doctor.sh`；末段固定出现
`== WARN 台账（versions/doctor-warn-register.tsv）==` 三行（格式合规 / 本轮命中 / 反作弊自检）。

---

## 1 拆的是什么耦合

**拆前**：20 条 WARN 的「这条不是缺陷」逻辑散在 **10+ 个门**里，四种写法并存：

| 写法 | 实例 | 问题 |
|---|---|---|
| 门里写死白名单 | §62 的 `WL`（`trees/active/` / `trees/pi/` / `build/`） | 想登记一棵长期树必须改门脚本 |
| 门内注释声明「设计上默认 SKIP」 | §42 `--self-test`（13.9 s 占预算一半） | 只在注释里，机检读不到 |
| 外部台账自带到期 | §43 `versions/local-bins.tsv`（2027-03-31） | 到期机制只此一处，其余 12 条没有 |
| 文件头注 + 人记住 | §29 d23 `SHA256SUMS.tsv` 第 1 行 | 门不读注释 ⇒ 长期 WARN |

结果：**改一条口径要读 N 个文件**（耦合）、**人肉豁免不会自己过期**（腐烂）、**新真 WARN 与旧豁免同形**（判别力↓）。

**拆后** = 一处台账 + 一处匹配实现 + 一张到期日：

```
versions/doctor-warn-register.tsv   ← 唯一登记面（16 行，6 列，到期日必填）
scripts/doctor-warn-register.py     ← 唯一匹配实现（--section 降级 / --validate 自校验 / --summary 反假绿 / --selftest 反作弊）
scripts/check-doctor.sh             ← 调度器只加 3 个触点（自校验 / 逐段降级 / 末段汇总）
```

每条 WARN 的处置现在只有两条出口，**没有第三种**：

1. **修绿**（前一批修掉 4 条：`boot-elden.img` / PITFALLS 号错位 / d23 记录 / HISTORY days）；
2. **进台账**（本批 16 条），且必须写 `pattern + class + 到期日 + 理由`；到期自动退回 `[warn]` 并点名到期日。

## 2 台账 16 行（class 分布已由 `--validate` 回显）

| 门 | pattern | class | 到期 | 为什么不是缺陷 |
|---|---|---|---|---|
| §5d | `源树不可核（geekidos-linux/ 不在盘` | exempt | 2027-03-31 | 身份核验需源树本体，29 行已逐行登记 `versions/kernel-src-archive.tsv` |
| §5d | `账本已登记的例外` | exempt | 2027-03-31 | `vk-ledger-known-issues.tsv` 的 uts_dup 历史项，逐行有理由 |
| §5d | `云盘归档` | exempt | 2027-01-31 | 109 件本地已删、实物在云盘，逐件 sha 账在 `offsite-archives.tsv` |
| §5f | `无 .BTF 段` | pending | 2026-12-31 | 该树未开 BTF ⇒ 偏移「未核」；换开 BTF 的树即转绿 |
| §20 | `夹具 /init 与真源已漂移` | exempt | 2027-03-31 | 夹具 = 历史快照（门自己写「属预期」） |
| §39 | `个列表 unknown` | skip | 2027-01-31 | `linux-firmware@kernel.org` 无 per-list 判据可查 |
| §42 | `SKIP 全量 --self-test` | skip | 2026-12-31 | 13.9 s 占预算一半，设计上默认跳过；改 send 链后必须 FORCE=1 |
| §43 | `本地 divert 已登记且未过期`（2 行） | exempt | 2027-03-31 | `local-bins.tsv` 自带到期日，未过期即正常态 |
| §43 | `白名单遗留件` | exempt | 2027-03-31 | `.mo` 包内无 zh_CN ⇒ 是包缺数据、不构成遮蔽 |
| §44 | `SKIP 树不在机` / `SKIP 钉点未核` | skip | 2027-03-31 | `build/` 可再生、本机无树 ⇒ 本判据未核 |
| §46 | `在机 UTS 命中多个 vk 行` | state | 2027-03-31 | vk205/vk206 共用同一提交，差异靠功能矩阵区分 |
| §46 | `hci0 存在但 Powered` | state | 2026-12-31 | 蓝牙栈未上电 = G1 待办面 |
| §62 | `/tmp 下上线后新建的 git 树` / `未登记 worktree` | exempt | **2026-12-20** | aw88461 v2 在飞树，发完即删/转 lease |
| `*` | `墙钟` | perf | 2027-03-31 | 软预算提醒，机器忙时出现（只提醒不拦截） |

## 3 反假绿（这是本次改动的判别力来源，不是装饰）

| 风险 | 防护 | 实测 |
|---|---|---|
| 台账写成"静音开关" | `pattern` 必须命中**真实 warn 行**才降级；未命中 ⇒ 该 warn 照旧 | `--selftest` 断言「没登记的新问题」保持 `[warn]` |
| 台账自己腐烂（状态早消失仍登记） | 每轮统计**命中率**；>50% 未触发 ⇒ `[warn] 台账腐化` | 本轮 `命中 15/15`；`*` 段不计（条件性） |
| 到期后仍然绿 | 到期日比较在降级入口做；过期 ⇒ 退回 `[warn]` 并点名 `到期 YYYY-MM-DD` | `--selftest` 断言过期行退回 + 点名 |
| 台账格式坏（少列 / class 非法 / 日期非法 / reason 空） | `--validate` ⇒ `[FAIL]` 计入全量 rc | `--selftest` 坏台账四连各断言必报错 |
| 台账指向已删/改名的门（僵尸行） | `--validate --known "$ALL"` ⇒ section 不在清单即 `[FAIL]` | 本轮 `--known` 传的正是 check-doctor 的 `ALL` |
| 处理器本身坏了却静默 | 处理器 rc≠0 ⇒ 该段 `[warn] WARN 台账处理器失败`；`--selftest` 失败 ⇒ `[FAIL] 台账在静默吞 warn` | 两条都在调度器里 |

## 4 文件与接线

| 文件 | 作用 | 大小 |
|---|---|---|
| `scripts/doctor-warn-register.py` | 新：台账解析 / 降级 / 自校验 / 命中统计 / 5 断言 selftest | 约 8.5 KB |
| `versions/doctor-warn-register.tsv` | 新：16 行登记（表头写明「能修的修绿，不能修的才登记」） | 37 行 |
| `scripts/check-doctor.sh` | 3 个触点：`WARNREG_*` 变量、`--validate` 前置、逐段降级 + 末段汇总 | +38 行 |
| `scripts/README.md` | 生成物重生成（581 入口，消 §24 FAIL） | — |

## 5 下一批（按用户「麻烦的往后排」）

1. **`.pi/plans` 扁平化**（92 目录 / 71 个 gate.sh）：老轮次目录 → `archive/2026-12-plans-rounds/`，
   §56 判据从「目录必须有 PLAN.md + gate.sh」改成「单层 .md 优先 / 目录视为待归档」。
2. `scripts/` 15 个子目录拍平（改 §24 生成器分组 + 全仓路径引用）。
3. `.pi/sessions/` 1.2 G 归档（按 `RESOURCES/README.md` §3 策略）。
