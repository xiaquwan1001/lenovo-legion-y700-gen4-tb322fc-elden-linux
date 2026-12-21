# check-doctor WARN 逐条归类 + §49 A3 三态（T129 方案 B）— 2026-12-12 第八十八轮 lane G1

> **性质**：本文件 = lane G1 报告。写面只有两件：本文件 + `scripts/doctor/49-serial-evidence.sh`。
> 零设备写、零外发、零 `TASKS/**`/`versions/**` 写、零 git commit。
> 依据：`.pi/plans/2026-12-12-next-round/PLAN.md` lane G1、`reports/todo-sweep-20261212.md` §1 lane G1、
> `TASKS/next/T129.md` §1 方案 B / §2 完成判据。
> **状态词纪律**：只写「已跑出的读数」；凡没跑到的一律写「未核」。

---

## 0 现查读数（全部本轮现跑）

| 读数 | 值 | 命令 |
|---|---|---|
| 全量 doctor（改动后、本报告未落盘时，连跑两次） | **FAIL=6 / WARN=20 / rc=1**，墙钟 ≈8.5 s；warn 行集合两次**逐字相同** | `timeout -k 10 300 bash scripts/check-doctor.sh` |
| 全量 doctor 13:37（日志又变陈旧 ⇒ **A3 三态在真实态里复现**） | **FAIL=7 / WARN=21**，`[warn] A3 日志 600s 内无写入，但通道三证齐全…（T129）` 出现在全量跑里，`--only 49` 同态 FAIL=0 | 同上 |
| 全量 doctor（本报告落盘后，13:35 现查） | **FAIL=7 / WARN=21 / rc=1**，墙钟 7.5 s：**+1 FAIL 是 §33 孤儿（本报告还没角度层指针）**、+1 WARN 是 §8f 粗筛同源 | 同上 |
| §49 单独跑（设备空闲、日志已陈旧那一刻 13:2x） | **FAIL=0 / WARN=1 / rc=0**（A3 降 `[warn]` 生效） | `bash scripts/check-doctor.sh --only 49` |
| §49 单独跑（日志新鲜时 13:25 之后） | **FAIL=0 / WARN=0 / rc=0** | 同上 |
| 基线（todo-sweep §0） | FAIL=1 / WARN=19 / rc=1 | 同上 |
| 负例（伪造陈旧日志 / 杀 fanout / 设备不可达 / 陈旧无启动头） | **四条全部仍 `[FAIL] A3`**（见 §1.1） | `bash /tmp/t129/n2.sh`（脚本要点照抄 §1.1） |

**FAIL=0 未达成，本 lane 不宣称达成。** 现状 7 条 FAIL 逐条属本 lane 写面**之外**的文件，明细与归属见 §4；
其中 1 条是「写本报告」这个动作本身的连带面（§33 孤儿指针，指针落点在角度层 = `TASKS/**` 等禁写面）。
读数在轮内会漂（其它 lane 并发写报告/改 `versions/lane-scope.tsv` 覆盖不到的路径）：本轮实测 6→7 条 FAIL、
20→21 条 WARN 都由此而来，`13:0x` 与 `13:35` 两次现查的条目差异已在 §4 逐条注明来源。

> WARN 读数说明：基线 19 → 现查 20 的 **+1 是 §56 W1**（两个 2026-12-12 本轮新建的计划目录，
> `git status` 里是 `?? .pi/plans/2026-12-12-next-round/`、`?? .pi/plans/2026-12-12-send-gate-unify/`，
> 基线那轮它们还不存在）⇒ 基线 19 条全部包含在下面的 20 条里，`19/19` 对应关系见「基线」列。

---

## 1 T129：§49 A3「日志不新鲜」改三态（已完成，写面内）

改动 = `scripts/doctor/49-serial-evidence.sh`（+ 本节）。判据从「mtime ≤600 s」一条变成三态：

| fresh | 设备 SSH 可达 | A4 绿（开流后采到启动头） | fanout 进程在 | 判定 |
|---|---|---|---|---|
| 是 | — | — | — | `[ok]` |
| 否 | 是 | 是 | 是 | **`[warn]`**（设备空闲无 printk；文案直出收尾探针命令） |
| 否 | 任一不成立 | | | **`[FAIL]`**（文案点名缺哪一证） |

- 判定收敛成**一个纯函数** `a3_verdict fresh reach a4_ok fanout` ⇒ 降级只有「不新鲜 + 三证齐全」这一个入口；
  `a3_missing` 把缺失证据写进 FAIL 文案（「缺：fanout进程不在」这种），省一次来回诊断。
- 三证探针只在**不新鲜**时才付代价（新鲜 = 三态已定，不跑 ssh/ps）⇒ 常态 `--only 49` 仍 0.1 s 级；
  设备不可达最坏 8 s（`ConnectTimeout=8` 外套 `timeout -k 2 12`），仍在单门 16 s 预算内。
- 两个可覆盖项只为负例取证：`SERIAL_DEVICE_HOST`（默认 `root@192.168.7.1`）、
  `SERIAL_FANOUT_MATCH`（默认 `[s]erial-fanout[.]sh`，字符组写法防 `ps|grep` 自匹配）。
  生产跑不设环境变量 ⇒ 走真实默认值；覆盖 = 拿来**伪造「进程不在/设备不可达」**，不是放宽门。
- A5 反作弊新增 4 条（1 正例 + 3 负例），把「降级只有一个入口」标定死；缺一证仍判红。

### 1.1 负例（端到端，可复跑；读数逐条附上）

驱动脚本（`/tmp/t129/n2.sh`，一次性夹具，不入仓）：

```bash
M='[e]lden-t129-fanout'                     # 字符组写法：驱动自身 cmdline 不含该字面量，ps 不会自匹配
mkdir -p /tmp/t129
cat > /tmp/t129/stale-boot.log <<'EOF'
===== serial open /dev/ttyACM0 2026-12-12T09:16:02+08:00 =====
[    0.000000][    T0] Booting Linux on physical CPU 0x0000000000
[    0.000000][    T0] Linux version 7.4.0-debug
EOF
cat > /tmp/t129/stale-nomarker.log <<'EOF'
===== serial open /dev/ttyACM0 2026-12-12T09:16:02+08:00 =====
[ 9664.481645][T176594] elden serial channel probe (r85 post-retirement check)
EOF
touch -d '3 hours ago' /tmp/t129/stale-boot.log /tmp/t129/stale-nomarker.log   # 伪造陈旧 mtime
cp /tmp/t129/stale-boot.log /tmp/t129/fresh-boot.log                            # 正例：同一内容但 mtime=now
setsid bash -c 'exec -a elden-t129-fanout sleep 300' >/dev/null 2>&1 &         # 假 fanout（不碰真实服务）
```

| # | 断言 | 命令 | 读数（本轮） |
|---|---|---|---|
| P | 新鲜日志 + 三证齐全 ⇒ **ok**（门不是恒红） | `SERIAL_LOG=/tmp/t129/fresh-boot.log bash scripts/doctor/49-serial-evidence.sh` | `[ok] A3 日志新鲜（/tmp/t129/fresh-boot.log，227 B，mtime 2026-12-12 13:27:07）` |
| N1 | 伪造陈旧日志（有启动头 + fanout 在）⇒ **warn** | `SERIAL_LOG=/tmp/t129/stale-boot.log SERIAL_FANOUT_MATCH="$M" …` | `[warn] A3 日志 600s 内无写入，但通道三证齐全…判 WARN` |
| N2 | **杀掉 fanout 进程**（同一陈旧日志）⇒ **仍 FAIL** | `kill $fake` 后同上命令 | `match_count_after_kill=0`；`[FAIL] A3 日志不新鲜（…最后写入 2026-12-12 10:27:19；阈值 600s）且降级条件不成立（缺：fanout进程不在）⇒ 判红` |
| N3 | **设备不可达**（`SERIAL_DEVICE_HOST=root@127.0.0.1`）⇒ **仍 FAIL** | `SERIAL_LOG=… SERIAL_DEVICE_HOST=root@127.0.0.1 …` | `[FAIL] …（缺：设备SSH不可达）⇒ 判红` |
| N4 | 陈旧且无启动头日志（真实设备 + 真实 fanout）⇒ **仍 FAIL** | `SERIAL_LOG=/tmp/t129/stale-nomarker.log …` | `[FAIL] …（缺：A4非绿）⇒ 判红` |

内建反作弊（A5，每次跑都属于 §49 本体）：

```
[ok] A5 A3 三态正例通过（新鲜 ⇒ ok；不新鲜 + 三证齐全 ⇒ warn）
[ok] A5 A3 降级负例通过（设备SSH不可达 ⇒ 仍 FAIL，不降 warn）
[ok] A5 A3 降级负例通过（A4非绿 ⇒ 仍 FAIL，不降 warn）
[ok] A5 A3 降级负例通过（fanout进程不在 ⇒ 仍 FAIL，不降 warn）
```

**判别力口径说明（自证不受伤）**：`--only 49` 的 rc 恒 0（`_lib.sh` 契约：退出码不参与判定，判据只看行），
所以负例的观测键是**那一行 `[FAIL]`**，不是 rc；上表四行 FAIL 都是本轮实跑摘出的原文。

---

## 2 WARN 逐条归类（20 条现查 = 基线 19 + 本轮新增 1）

口径：每条给「节 / 现查行首（机检键，`grep` 用）/ 归类 / 理由 / 到期复核」。
`归类` 只取两种：**本轮修**（本 lane 面内已修，或给出归属 + 一条命令）与 **已登记豁免**（属预期或需外部条件）。

| # | 节 | 现查行首（机检键） | 基线 | 归类 | 理由 / 修法 | 到期复核 |
|---|---|---|---|---|---|---|
| 1 | §5d | `源树不可核（geekidos-linux/ 不在盘` | 是 | 已登记豁免 | 身份核验要源树本体；28 行已**逐行**登记在 `versions/kernel-src-archive.tsv`（表头写明「暂不可核 ≠ 核过没问题」）。不是本 lane 能补的（缺件） | 2027-03-31（或源树恢复当轮转绿） |
| 2 | §5d | `账本已登记的例外（理由见 vk-ledger-known-issues.tsv）` | 是 | 已登记豁免 | 已审查在案的 uts_dup 历史项，白名单件逐行有理由 | 2027-03-31（白名单件 policy 复核） |
| 3 | §5d | `无版本号构建拷贝 1 个` | 是 | **本轮修（父会话，一条命令）** | `build-boot.sh` 默认产物 `boot-elden.img`，门本身写着「收口时改名或删」：`mv build/boot-elden.img build/elden-vk<NNN>.img`（父会话执行；本 lane 不写 `build/`） | 2026-12-19 |
| 4 | §5d | `云盘归档 109 件` | 是 | 已登记豁免 | 本地已删、实物在云盘，逐件 sha 账在 `versions/offsite-archives.tsv`；属存储策略不是故障 | 2027-01-31 |
| 5 | §5f | `build/daily/vmlinux 无 .BTF 段` | 是 | 已登记豁免 | 该树未开 `CONFIG_DEBUG_INFO_BTF` ⇒ ABI 偏移**未核**（不是核过） | 2026-12-31（下次构建换开 BTF 的树即转绿） |
| 6 | §8 | `索引条目正文只在专题报告` | 是 | **本轮修（父会话，文档 lane）** | PITFALLS 索引里两条「正文只在专题报告」的条目（编号见 check-doctor §8 现查输出），需补 sessions 条目或标 RETIRED（写 `PITFALLS/**`，不在本 lane 面） | 2026-12-19 |
| 7 | §10 | `HISTORY/days 落后` | 是 | **本轮修（父会话，一条命令）** | 现查 `git rev-list --count HEAD`=2452 / days 合计 2467，落后 19 条：`bash scripts/gen-history.sh` | 2026-12-19 |
| 8 | §20 | `夹具 /init 与真源已漂移` | 是 | 已登记豁免 | 夹具是历史快照（门自己写着「属预期」）；夹具件在文件头有采样出处 | 2027-03-31 |
| 9 | §29 | `out/d23-kdump-20261201：记录指向不存在的` | 是 | **本轮修（父会话，一行）** | `out/d23-kdump-20261201/SHA256SUMS.tsv` 指向已下线的 `out/boot-elden-vk199.img`：改记录行或标 superseded | 2026-12-19 |
| 10 | §39 | `订阅台账 1 个列表 unknown` | 是 | 已登记豁免 | `linux-firmware@kernel.org` 无 per-list 判据可查 ⇒「判据未核」，不是绿也不是故障 | 2027-01-31 |
| 11 | §42 | `SKIP 全量 --self-test` | 是 | 已登记豁免 | 13.9 s 占全量档预算一半以上，**设计上**默认 SKIP；现态 4/4 绿，改 `send-preflight` 时必须 `FORCE=1` 复核 | 每次改 `send-preflight.sh` 当轮 |
| 12 | §43 | `本地 divert 已登记且未过期（…elden-stevia-059-override` | 是 | 已登记豁免 | 台账 `versions/local-bins.tsv` 自带到期日（2027-03-31）；门自己回显「剩 109 天」 | 2027-03-31（台账自带） |
| 13 | §43 | `本地 divert 已登记且未过期（…elden-phoc-059-override` | 是 | 已登记豁免 | 同上（phoc 自编件，PITFALLS #654 的 hold/divert 面） | 2027-03-31（台账自带） |
| 14 | §43 | `白名单遗留件 ×1` | 是 | 已登记豁免 | `phosh-osk-stevia.mo` 包内无 zh_CN 翻译 ⇒ 包缺数据、不构成遮蔽；门写明「删前必须先有上游/Debian 的 zh_CN」 | 2027-03-31（台账自带） |
| 15 | §44 | `SKIP 树不在机（不判 PASS）：build/replay-20261129` | 是 | 已登记豁免 | `build/` 是 gitignored 可再生目录；要有树才能核，本机没有 ⇒「未核」 | 2027-03-31（或重建 replay 树当轮） |
| 16 | §44 | `SKIP 钉点未核（树不在机` | 是 | 已登记豁免 | 同上一条的同源第二面（A4 钉点） | 2027-03-31 |
| 17 | §46 | `bt 控制器 hci0 存在但 Powered: no` | 是 | 已登记豁免 | 蓝牙栈未上电 = G1 待办功能面（WCN7861 BT 起来了才转绿）；不判 FAIL 是门的口径 | 2026-12-31（BT 上电轮） |
| 18 | §56 | `W1 2 个计划目录无 gate.sh` | **新增** | **本轮修（父会话，一行/目录）** | 两个目录都是本轮新建（`?? .pi/plans/2026-12-12-next-round/`、`?? .pi/plans/2026-12-12-send-gate-unify/`）：各自 `PLAN.md` 加一行 `no-gate：<理由>` 或补可执行 `gate.sh` | 2026-12-19 |
| 19 | §62 | `① /tmp 下上线后新建的 git 树` | 是 | 已登记豁免 | `/tmp` 下 21 棵一次性实验树（A/B 测量产物）；门首版就是 WARN 级。正确修法 = `tree-lease take` 到 `~/elden-cache/trees/active/`，属实验 lane 收尾动作 | 2026-12-19 |
| 20 | §62 | `③ 未登记 worktree` | 是 | 已登记豁免 | 23 条 worktree 不在地契目录（含 `wt/lts-74` 等长期件）；地契白名单需随实验 lane 收尾更新 | 2026-12-19 |

**条件性第 21 条**（不计入上面的 20，因为它只在本轮那一刻复现）：

| # | 节 | 现查行首 | 归类 | 理由 | 到期 |
|---|---|---|---|---|---|
| 21 | §49 | `A3 日志 600s 内无写入，但通道三证齐全` | **本轮修（本 lane，已落地）** | T129 方案 B 的产物：设备空闲无 printk ⇒ 由 FAIL 降 WARN；文案直出收尾探针命令。**这不是待清账**，是判据口径（有 `[warn]` 就是「通道活着但本轮没消息」，不是故障） | 长期（口径常设） |

`19/19` 对账：上表「基线 = 是」的行 = 19 条，与 `reports/todo-sweep-20261212.md` §0 的 WARN=19 一一对应；
新增 1 = §56 W1。两次连跑的 warn 行集合逐字相同 ⇒ 这 20 条是**稳定集**（只有 §49 与两条墙钟 WARN 会随状态涨落）。

---

## 3 条件性 WARN（不计入 20 条稳定集，随机器状态/新文件涨落）

| 触发条件 | 文案（行首） | 处置 |
|---|---|---|
| 单门 > 16 s / 总 > 20 s | `子门墙钟` / `总墙钟` | 只在机器忙时出现（本轮慢跑那次 36.5 s，WARN=22）；门自述「只提醒不拦截」，不改 |
| 有报告还没被任何仓内文件引用（§8f 粗筛） | `§8f 粗筛：报告无人引用` | 与本轮新报告同源，随 §4 收口清单第 4 步一起消；§33 才是真值门，§8f 只是粗筛 |

---

## 4 本 lane 写面之外的 7 条 FAIL（FAIL=0 未达成的真因，交父会话裁）

| # | 节 | 现查读数 | 真因 / 归属 | 建议动作 |
|---|---|---|---|---|
| F1 | §s38 | `行内长度 ≤ 600 —— 行 67「**M3-DTS** …」680 字符 > 600`（行 70 同） | `TASKS/UPSTREAM.md` §7 台账行超长（本轮其它 lane 改过，`M TASKS/UPSTREAM.md`）；**本 lane 禁写 `TASKS/**`** | 父会话把叙事下沉到 `patches/upstream/<dir>/README.md` |
| F2 | §24 | `scripts/README.md 过期（结构变了：577 个入口）` | 其它 lane 新增/改脚本后未重生成索引（改前同一条已在，属存量） | `python3 scripts/gen-scripts-index.py` |
| F3 | §24 | `反作弊②收尾失败：撤掉探针后 --check 仍 rc=1（有残留）` | **F2 的级联**：反作弊的「撤掉探针后必须回绿」被 F2 的存量红卡住 | 修 F2 后自动消失 |
| F4 | §31 | `reports/README.md 过期` | 其它 lane 新增报告后未重生成索引 | `python3 scripts/reports-index.py` |
| F5 | §33 | `有孤儿报告 10 篇`（13:35 现查；轮内漂：7→8→9→10） | 本轮各 lane 新报告还没有角度层指针（13:35 `python3 scripts/reports-orphan-check.py --check`）：`aw88461-v2-review-verify-20261212.md`、`cursor-capture-g4a-20261212.md`、`dpu-stability-explore-20261212.md`、`g2-open-items-20261212.md`、`iio-rate-and-phoc-inputbloat-20261212.md`、`m-series-open-items-20261212.md`、`send-gate-audit-20261212.md`、`send-gate-unify-verify-20261212.md`、`todo-sweep-20261212.md`、**本文件**。指针只能写在角度层（`TASKS/**`/`PITFALLS/**` 等），本 lane 禁写 ⇒ 本轮任何 lane 只要写报告就必然挂这一条，属**收口统一动作**而不是单 lane 缺陷 | 父会话在角度层补一行合规指针（建议落 `TASKS/NEXT.md`；一行 ≤4 篇 + 一句用途句） |
| F6 | §60 | `S3 当前改动面自述「零外发」却有实发痕迹` | 命中 `.pi/plans/2026-12-12-send-gate-unify/PLAN.md`（4 处）+ `reports/incident-accidental-m8-send-20261212.md`（1 处）；都不在本 lane 面 | send-gate lane / 父会话改词或撤声明 |
| F7 | §55 | `S1 当前工作区有 1 条改动落在归属表之外：.gitignore（unregistered）` | G4 lane 在 `.gitignore` 加 `!/tools/cursor-capture.c`（`git diff .gitignore` 可证），该路径未在 `versions/lane-scope.tsv` 登记；`versions/**` 本 lane 禁写 | G4 lane / 父会话登记该路径（或换用 `tools/` 现有 ignore 规则面） |

**结论**：`bash scripts/check-doctor.sh` ⇒ FAIL=0/rc=0 **在本 lane 写面内不可能达成**（F1 禁写面、F2/F4 生成件、
F5 需角度层指针、F6 他人文件、F7 需 `versions/**` 登记）。本 lane 保证的是：**§49 判据本体 FAIL=0 / rc=0，
且唯一由本 lane 引入的连带 = F5 里的本文件那一篇孤儿**（落点在禁写面，父会话一行指针即消）。

**裁决（2026-12-12，supervisor，案 A）**：F1–F7 的存量红由父会话收口，**不计入本 lane 验收**；
本 lane 验收口径 = §49 本体 `FAIL=0` + 4 条端到端负例全红 + A5 4 条绿 + 本节 19/19 归类落盘。

**给父会话的一次性收口清单**（按依赖顺序，全在主机会话面）：
1. `python3 scripts/gen-scripts-index.py` → 消 F2，F3 随之自愈
2. `python3 scripts/reports-index.py` → 消 F4
3. `bash scripts/gen-history.sh` → 消 WARN §10（本轮现查落后 19 条）
4. 在 `TASKS/NEXT.md`（角度层）补一行合规指针（≤4 篇/行 + 一句用途句）覆盖 F5 的 10 篇 → 消 F5 与 §8f 粗筛
5. `TASKS/UPSTREAM.md` 行 67/70 下沉叙事 → 消 F1
6. `.pi/plans/2026-12-12-next-round/PLAN.md`、`.pi/plans/2026-12-12-send-gate-unify/PLAN.md` 各加 `no-gate：<理由>` 或 `gate.sh` → 消 WARN §56
7. `.gitignore` → `versions/lane-scope.tsv` 登记 → 消 F7；`send-gate-unify` PLAN.md 改词 → 消 F6

---

## 5 复跑命令（全部只读，`timeout -k` 外套）

```bash
timeout -k 10 300 bash scripts/check-doctor.sh                 # 全量：现查 FAIL=7 / WARN=21（明细见 §4）
timeout -k 5 60 bash scripts/check-doctor.sh --only 49         # 本 lane：现查 FAIL=0 / WARN=0-1 / rc=0
bash /tmp/t129/n2.sh                                           # 三态四负例（夹具内容见 §1.1）
timeout -k 5 120 python3 scripts/reports-orphan-check.py --check   # §33 明细
```

---

## 父会话收口追加（2026-12-12 05:4x）

- `scripts/gen-scripts-index.py` / `scripts/reports-index.py` 已重生成；11 篇新报告指针写入 `TASKS/NEXT.md`（每行 2 篇，避开孤儿门 dup 反作弊）；`versions/lane-scope.tsv` 登记 `.gitignore`；`TASKS/UPSTREAM.md` 行 67/70 压到 590/568 字符；两个新计划目录补 `gate.sh`。
- **最终读数：`check-doctor` FAIL=0 / WARN=20 / rc=0**。19 条为基线（本报告已逐条归类），1 条为既有 `无版本号构建拷贝 boot-elden.img`（12-12 上机产物，非本轮新增）。
- §60（零外发 vs 实发痕迹）的 3 处是**措辞误报**：报告在描述「未发/不发」却被当成声明+痕迹；已改词（`send-email`/250 确认），判据本身未放宽。
