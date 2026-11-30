# 文档资料审计 lane — 可执行待办清单（2026-11-30，只读）

> 性质：**只读审计产物**。本文件是唯一写入件，仓库内其他文件**一字未改**（无 commit、未动设备/网络）。
> 复现基线：`~/.pi/agent/bin/docs-health --brief` = **0 FAIL / 0 WARN / 0 NOTE · 170 文档 · 14 项目**（审计前后各跑一次，一致）。
> `python3 scripts/reports-index.py --check` = **reports/README.md 是最新的（890 篇）**。
> 判据来源一律是**现有脚本现出**（`scripts/check-doctor.sh --only 8|32`、`scripts/check-progress-counts.sh`、
> `scripts/reports-orphan-check.py --check`），本清单不改任何判据、不新增门。

## 0. 计数汇总

| 类 | 项 | 条数 |
|---|---|---|
| 1 | PITFALLS 索引**悬空**（索引有号、正文无定义） | **0** |
| 1 | PITFALLS **缺条目行**（正文有定义、索引无该号单行；但均可由 session 文件行发现） | **388** |
| 2 | 报告无角度层合规指针（≥2026-11-24，267 篇口径） | **0** |
| 2 | 报告指针**单点依赖**（唯一指针只在 `PITFALLS/sessions/*.md` 正文） | **16** |
| 3 | 死链抽查（30 抽样）→ 仓内确实找不到 | **2** |
| 3 | 死链抽查（30 抽样）→ 裸文件名/歧义（仓内有同名件但非文档所写路径） | **3** |
| 4 | INDEX §0 ↔ TASKS §0 矛盾数字对 | **4 组** |
| 4 | §0 状态标记歧义（单元格双标记） | **1** |

---

## 1. PITFALLS：最大编号条目 ↔ `PITFALLS/README.md` 索引对齐

判据（复现）：
```bash
# 正文定义（8d 严格集：标题首个 #NNN / 行首 NNN. ** / 未受管 ## N. ）
# 索引号（8e：表格行内 #NNN，**范围先 strip**）
scripts/check-doctor.sh --only 8      # → 「PITFALLS 索引 #NNN 均有正文定义」[ok]
```

- [ ] **1-1（P2）** `PITFALLS/README.md` — **388 个条目号没有自己的索引行**，只能按所在 `sessions/<file>.md` 的文件行发现。
  实测分布（连续段）：`#1–#52` `#54–#78` `#80–#281` `#290–#338` `#340–#359` `#373` `#375–#377` `#401–#405` `#415–#416`
  `#424–#425` `#427–#428` `#430` `#432–#435` `#437` `#439–#441` `#443` `#445` `#478` `#538–#542` `#557` `#559` `#681–#685` `#703`。
  判据：`strict_defs(741) − index_covered(394) = 388`；其中 **388/388 的 session 文件在索引表里有跳转行**（`[NN](sessions/…)`），
  即**没有一条是断链**，只是「索引粒度」在早期段是**文件级**、近期段是**条目级**。
  结论：这与 README §0「条目编号范围不写死」并不冲突，**不建议**为此补 388 行（那会把索引撑爆、且违反「索引只放一句话主题」的 800 B 门）。
  ⇒ 建议**改口径而非补行**：在 `PITFALLS/README.md` §「节 → 文件 索引」表头下加一句
  「早期段（`#1–#281`）为**文件级**索引，按文件行进入；近期段为条目级」——**一行注**即可关闭该差异。
  判据（落地后）：本清单第 1 类的「388」不再被后续 lane 当成新欠账。

- [ ] **1-2（P2，防未来误报）** `PITFALLS/README.md:38` 行内同时含 `**#628–#635**` 与历史说明 `（…由撞号 #282–#289 让位改号）`。
  **任何把范围展开后再对账的实现**都会从 `#282–#289` 里虚造出 `#286/#287/#288/#289` 四个「索引有、正文无」的幽灵号。
  `scripts/doctor/s07-08-docs.py` §8e 已用 `re.sub(r'#\d{1,3}\s*[–—\-]\s*#?\d{1,3}','X',ln)` 先 strip 范围，**故门是绿的**。
  判据：`scripts/check-doctor.sh --only 8` 绿；但自写对账脚本若不 strip 范围，必然报 4 个假悬空。
  ⇒ 建议：**保持门不动**；若将来新增对账脚本，必须复用 §8e 的 strip 顺序（先范围后取号）。
  另注：`#289` 只在历史说明里出现，**不是**索引条目（本条即结论）。

- [ ] **1-3（信息，无需动作）** 最大编号对齐已核实：正文严格定义 max = **`#793`**，索引表格行 max = **`#793`**，**两者一致**。
  曾疑似更外的 `#820`（`rg -o '#[0-9]{1,4}' PITFALLS/sessions/*.md` 的 max）经核为**交叉引用**，非定义 → 不构成缺口。
  判据：`scripts/check-progress-counts.sh` 无关；用 8d 严格集重算即得 793。
  > 提示后来者：**别**用「全库 `#NNN` 的 max」当条目 max，会把引用号当条目号（本 lane 实测踩到，已排除）。

## 2. `reports/` ≥2026-11-24：角度层合规指针

判据（复现，语料 = 各角度 `README.md` + 各角度**顶层** `*.md` + 各角度 `sessions/`、`next/`；**`TASKS/dim/` 排除、`INDEX.md` 不入语料、`reports/README.md` 不算指针**）：
```bash
python3 scripts/reports-orphan-check.py --check   # [all] TOTAL=890 REFERENCED=890 ORPHAN=0
```

- [ ] **2-1（信息）** 267 篇（文件名日期 ≥ `20261124`）**全部**有 ≥1 条合规指针（结论 + 破折号 + 路径、去路径后 ≥8 字、非同句灌水）。
  **本条无需改法**；记录为「该类问题 0 条」，供父 agent 判「不必派人补指针」。

- [ ] **2-2（P2）** **16 篇的唯一指针只落在 `PITFALLS/sessions/*.md` 正文里**。若后续有人按「语料只到 `PITFALLS/README.md`」
  的**字面**理解收紧口径，这 16 篇会**立刻集体变孤儿**。逐条「报告 → 现存唯一指针位置」：
  | 报告 | 现有唯一（且合规）指针 |
  |---|---|
  | `autonomous-test-cycle-20261125.md` | `PITFALLS/sessions/356-主机侧传auto设备侧不认导致软重启静默不执行.md:34` |
  | `d14-reverse-wiring-20261128.md` | `PITFALLS/sessions/591-反向接线usb_type仍报SDP与假vbus样本.md:11` |
  | `d3-rime-ondevice-20261124.md` | `PITFALLS/sessions/346-rime-user-data空串让候选静默为空.md:5` |
  | `droidloom-upgrade-52-763-20261128.md` | `PITFALLS/sessions/607-droidloom升级覆盖会抹掉本地patch承接二进制.md:22` |
  | `hexagonrpcd-heap-oob-20261127.md` | `PITFALLS/sessions/581-hexagonrpcd方法表按索引dispatch-新方法必须占对下标.md:13` |
  | `ime-single-stack-20261124.md` | `PITFALLS/sessions/350-重编osk-stub漏打补丁会静默丢功能.md:30` |
  | `kbuild-dtbinst-race-20261129.md` | `PITFALLS/sessions/02-内核DTS构建.md:56` |
  | `osk-stub-keypad-return-20261128.md` | `PITFALLS/sessions/608-uinput虚拟触摸在scale3下坐标不可靠.md:21` |
  | `outlook-mail-tooling-20261128.md` | `PITFALLS/sessions/597-分页判据只认Next-page-page-N.md:21` |
  | `pmic-pon-reset-reason-20261127.md` | `PITFALLS/sessions/578-regmap-debugfs没有access文件-寄存器缓存值不能当读数.md:15` |
  | `rime-completer-userdir-20261124.md` | `PITFALLS/sessions/346-rime-user-data空串让候选静默为空.md:4` |
  | `sensors-692-backport-test-20261126.md` | `PITFALLS/sessions/577-ABL-logfs只留最近一次启动-复位取证不可回溯.md:19` |
  | `sensors-692-file-root-20261127.md` | `PITFALLS/sessions/579-scp下发后未落盘-硬复位后文件内容全0.md:17` |
  | `sensors-692-real-configs-20261127.md` | `PITFALLS/sessions/580-SSC-sensors-attach需要真vendor配置与扁平R树.md:12` |
  | `t38-keypad-split-20261128.md` | `PITFALLS/sessions/594-uinput注入触摸到不了宿主OSK层表面.md:10` |
  | `usb-charging-dualport-20261126.md` | `PITFALLS/sessions/367-charge-watch-unit从未装到设备-插着线净放电.md:51` |
  ⇒ **建议改法**：不动这 16 行（它们已合规），改为在 `TASKS/README.md` §0 或 `RESOURCES/README.md` §3 的入口说明里
  **明确「`PITFALLS/sessions/*.md` 正文算角度层指针语料」**，把 §33 的既有判据写成文字（现只写在 `33-reports-orphan.sh` 注释里）。
  判据（落地后）：`scripts/reports-orphan-check.py --check --scale readme` 与 `--scale all` 的差值解释清楚，不再靠读脚本源码才知道。

- [ ] **2-3（P2，单点风险）** 指针条数分布：**1 条 = 172 篇**、2 条 = 67、3 条 = 18、4 条 = 7、5 条 = 2、12 条 = 1。
  172 篇（含上表 16 篇）一旦那条指针所在文件被下沉/归档，即批量变孤儿。
  ⇒ 建议（择机，非本 lane）：给**近 7 天**报告补第 2 条指针时，优先挂到**同一主题的 `TASKS/next/TNN.md` 或 `TASKS/<章>.md`**，
  因为 `TASKS/dim/` 与 `TASKS/sessions/` 都会被「§ 下沉」轮搬走，而 `TASKS/*.md` 章节页稳定。
  判据（落地后）：`python3 scripts/reports-orphan-check.py --check` 仍 ORPHAN=0，且 ≤1 条指针的报告数从 172 下降。

- [ ] **2-4（信息）** **11 篇无日期命名的报告不在「≥11-24」口径内**，需人工判（未审计）：
  `BOUNDARY-2026-10-10-clean-base.md`、`Q24-Q28-INDEX.md`、`bl-history-and-playbook.md`、`q28-DOSSIER.md`、`q28-INDEX.md`、
  `q28-dossier-A-project-history.md`、`q28-dossier-B-mail-external.md`、`q28-dossier-C-device-evidence.md`、
  `replay-2026-10-17-m1-73-vk127.md`、`session-2026-10-13-evening.md`（+ 第 11 篇同上批）。
  判据：`ls reports/*.md | rg -v '20[0-9]{6}'`。⇒ 若要纳入门，需先决定「无日期件」的日期取法（文件名 vs git mtime），**本 lane 不猜**。

## 3. 死链抽查（TASKS/ + INDEX.md 反引号路径，随机 30）

判据（复现，固定种子）：`python3` 取样脚本 seed=`20261130`，候选 = `TASKS/*.md`、`TASKS/next/*.md`、`TASKS/sessions/*.md`、`INDEX.md`
里的反引号且「像路径」的 token（已排除 URL / 设备绝对路径 `/etc|/usr|/var|…` / 内核树相对路径 / 版本串 / D-Bus 包名 / 纯扩展名）。
结果：**存在 22 · 裸文件名可解析 3 · 仓内找不到 5**（其中 3 条是非路径误判）。

- [ ] **3-1（P2）** `TASKS/sessions/2026-10-26-子代理卡死与TF复测.md:40` — `` `tools/render.py` `` **仓内无此路径**；
  真件在 `packaging/elden-userland/tools/render.py`（`find . -name render.py` 唯一命中）。
  ⇒ 建议精确改法：把该行改写为 `` `packaging/elden-userland/tools/render.py`（+192 行） ``。
  判据：`test -f packaging/elden-userland/tools/render.py && echo OK`；`test ! -e tools/render.py`。
  （同类裸写还有 `PITFALLS/sessions/116-…:44` 已写全路径，说明全路径是既有惯例。）

- [ ] **3-2（P2）** `TASKS/sessions/2026-10-14-m1-73-baseline-consolidation.md:20` — `` `m1/clean-tree-7.3rc7` ``，仓内**无 `m1/` 目录**（`ls -d m1` 失败）。
  这是历史内核 worktree 路径，已被清理。⇒ 建议精确改法：在该 token 后补 `（已清理，见 versions/kernel-src-archive.tsv）`，
  或改为句中说明「当时 worktree，现不存在」。
  判据：`test -d m1 || grep -n 'm1/clean-tree-7.3rc7' TASKS/sessions/2026-10-14-*.md`（标注后不再被判死链）。

- [ ] **3-3（P2，歧义）** **3 条裸文件名**在仓内有同名件但**不是仓库相对路径**，机器对账会误报：
  `TASKS/sessions/2026-10-15-晚-p0模块树-相机栈-Q24四轮实测.md:43` `` `q24-n2prime-both-arms-survive-20261015.md` ``、
  `TASKS/sessions/2026-10-28-U2原子回调时序取证关闭.md:30` `` `u2-trace.txt` ``、
  `TASKS/sessions/2026-11-03-TASKS行691-M1.md:20` `` `q24-retention-rootcause-20261023.md` ``。
  ⇒ 建议精确改法：补上所在目录（前两条应在 `reports/`，第三条同）→ `` `reports/…` ``。
  判据：`rg -F 'q24-n2prime-both-arms-survive-20261015.md' TASKS/ | rg -v 'reports/'` 应为空。

- [ ] **3-4（信息，非缺陷）** 5 条 MISSING 里 3 条是**误判为路径的非路径**，不建议改：
  `` `Promise.allSettled` ``（JS API）、`` `DefaultExceptionHandler.obj` ``（UEFI 构建产物）、`` `docs.nura.eco` ``（域名）。
  ⇒ 记录用途：后续若写死链门，**必须**把这三类排除，否则假阳性率 60%（3/5）。

## 4. `INDEX.md` §0 ↔ `TASKS/README.md` §0 矛盾数字对

判据（复现）：`INDEX.md` §0 第 ⑪b 条 vs `TASKS/README.md` §0 表 + 现出脚本。

- [ ] **4-1（P1）** `INDEX.md:23`（§0 ⑪b）写 **「2026-11-30 现查 879 篇 / 孤儿 4，已补指针」**；
  实况 **890 篇 / 孤儿 0**。
  - 证据：`python3 scripts/reports-index.py --check` → 「890 篇」；`python3 scripts/reports-orphan-check.py --check` → `ORPHAN=0`。
  - ⇒ 精确改法：改为「篇数与孤儿数**一律现查**：`scripts/reports-index.py --check` + `scripts/reports-orphan-check.py --check`；
    2026-11-30 现查 **890 篇 / 孤儿 0**」。删除「879」「孤儿 4」两个硬数字（这正是 §0 自己要求的「别引旧数字」）。

- [ ] **4-2（P1）** `INDEX.md:23`（同条）写 **「用户态镜像门 同 sha 配对 35 / 漂移 0」**；
  实况 **同 sha 配对 34 ｜ 白名单漂移(WARN) 1 ｜ 白名单外漂移(FAIL) 0**。
  - 证据：`scripts/check-doctor.sh --only 32` → 「同 sha 配对 34 ｜ 白名单漂移(WARN) 1 ｜…」。
  - ⇒ 精确改法：改为「**配对 34 ｜ 白名单漂移 1（已裁定）｜ 白名单外漂移 0**」，并保留「现查 `scripts/check-userland-mirror.sh --check`」。

- [ ] **4-3（P1）** `TASKS/README.md` §0 **G1 行「进行中 0 项」** 与**同格 `36/37`**、及脚本 `🟡1` 三处互斥。
  - 证据：`scripts/check-progress-counts.sh` → `G1 完成 36 / 在范围 37 … [✅33 🟢3 🟡1 ❌2]`；`TASKS/G1.md:33` `G1-38` = 🟡。
  - ⇒ 精确改法：把「进行中 0 项（…）」改为「进行中 **1 项** = `G1-38`（OSK 自动弹收，见 `TASKS/G1.md`）」，
    括号里原有「WiFi Q26 / TF 卡 G1-6 已收口」保留为 Q 行注。

- [ ] **4-4（P2）** `TASKS/README.md` §0 **G2 行「未开始 1（C9 打分表出数）」** 与 `TASKS/G2.md:16` **C9 = 🟡**（2026-11-29 已入首条样本）互斥；
  脚本 G2 计数 `[✅7 🟢2 🎯1 🟡3]`、**⬜=0**。
  - ⇒ 精确改法：把 G2 行「未开始 1（C9 打分表出数）」改为「未开始 **0**」，并在「进行中 2」里加 C9
    ⇒「进行中 **3**（C5 剩 App 实开预览、C8 书面结论未立项、**C9 打分表出数**）」。

- [ ] **4-5（P2，标记歧义）** `TASKS/G1.md:30` **`G1-35` 单元格内同时有两个标记**（`✅ 信任链已修复` + `🟡 PMTU 黑洞已缓解未根治`）。
  计数器取首个标记 ⇒ 记成 `✅` 计入完成，而 **PMTU 实际未根治**（同格原文「未根治」）。
  - 证据：`scripts/check-progress-counts.sh` 的 `✅33` 含 G1-35；`TASKS/G1.md:30` 后半句 🟡。
  - ⇒ 精确改法：二选一并**只留一个标记**——① 承认剩余 ⇒ 行首改 🟡（则 G1 变 `35/37`，需同步 §0 与 `--selftest` 断言）；
    ② 把 PMTU 拆成独立 ID（如 `G1-35b`）并标 🟡。**推荐 ②**（不动既有 36/37 断言，`--selftest` 免改）。
  - 判据（落地后）：`scripts/check-progress-counts.sh --selftest` rc=0；`rg -c '🟡' TASKS/G1.md` 与脚本 `🟡N` 一致。

- [ ] **4-6（信息，无矛盾）** 已核对**一致**的数字，勿再当缺陷报：
  `G1 36/37`、`G2 10/13`（INDEX §0 ⑪b ↔ TASKS §0 ↔ `check-progress-counts.sh` 三处相同）；
  `docs-health 0/0/0（170 文档）`（↔ 实跑一致）。判据：`~/.pi/agent/bin/docs-health --brief`。

---

## 5. 建议父 agent 一次性应用的编辑清单（按文件分组，可直接照做）

**A. `INDEX.md`**（1 处，§0 第 ⑪b 条）
1. `879 篇/孤儿 4` → `890 篇 / 孤儿 0`（4-1）
2. `同 sha 配对 35 / 漂移 0` → `配对 34 ｜ 白名单漂移 1（已裁定）｜ 白名单外漂移 0`（4-2）

**B. `TASKS/README.md`**（2 处，§0 表）
3. G1 行 `进行中 0 项（…）` → `进行中 1 项 = G1-38（OSK 自动弹收）`（4-3）
4. G2 行 `进行中 2（C5…C8…）` / `未开始 1（C9…）` → `进行中 3（C5、C8、C9 打分表出数）` / `未开始 0`（4-4）

**C. `TASKS/G1.md`**（1 处，行 30）
5. `G1-35` 拆出 `G1-35b`（PMTU）并标 🟡，`G1-35` 只留 ✅；同步 `check-progress-counts.sh` 的 ID 集与 §0（4-5）

**D. `PITFALLS/README.md`**（1 处，纯注）
6. §「节 → 文件 索引」表头下加一行：「早期段（`#1–#281`）为**文件级**索引；近期段为条目级」（1-1）

**E. 三个 session 文件**（死链，逐行改）
7. `TASKS/sessions/2026-10-26-子代理卡死与TF复测.md:40`：`tools/render.py` → `packaging/elden-userland/tools/render.py`（3-1）
8. `TASKS/sessions/2026-10-14-m1-73-baseline-consolidation.md:20`：`m1/clean-tree-7.3rc7` 后加「（已清理）」注（3-2）
9. `TASKS/sessions/2026-10-15-晚-p0模块树-相机栈-Q24四轮实测.md:43`、`…2026-11-03-TASKS行691-M1.md:20`：
   报告名补 `reports/` 前缀（3-3）

**不做的事（本 lane 明确不建议）**：
- 不为 388 个条目补 388 行索引（违反 800 B 索引行门与「索引只放一句话主题」）；
- 不改 `scripts/doctor/s07-08-docs.py` §8e 的 strip 顺序（已正确）；
- 不动 2-2 那 16 行（已合规），改用「口径写清」解决。
