# 报告：门禁分级固化（2026-12-02 lane A）

任务：把 2026-12-01 六条新要求里落成脚本但**没接进 check-doctor** 的五件事接成子门（38–42），
按实测墙钟定档（fast 档全门总墙钟不得超改前水平），每个子门带反作弊或诚实 SKIP。
本报告里所有耗时都是本轮 `time` / `gate-matrix --measure` 的**原始输出**，无估算。

## 0. 结果数字

| 项 | 值 | 出处 |
|---|---|---|
| 新接子门 | 5（38/39/40/41/42） | `--list`（§4.1） |
| 档位 | 38–41 = 全量+fast；42 = 全量 | `--list` |
| `check-doctor.sh --fast` | **FAIL=0 WARN=3**，总墙钟 **2.66–2.73 s**（5 次 `--json` total 2.700/2.818/2.757/2.701/2.773 s；3 次 `/usr/bin/time` wall 2.78/2.83/2.83 s） | §4.2 |
| 改前基线（本轮改动前同法现测） | FAIL=0 WARN=1，墙钟 **2.982 s / 3.110 s**（wall 3.08 / 3.22 s） | 本次会话早期输出 |
| fast 子门数 | 19 → **23** | `--list` 计 `full+fast` |
| ALL 子门数 | 35 → **40** | `--list` |
| 单门单跑墙钟（含反作弊全跑） | 38 **0.65–0.78 s** / 39 **0.18 s** / 40 **0.13 s** / 41 **0.15–0.18 s** / 42 **0.07 s** | §2 |
| 坏样本判红 | 5/5 判红（rc=1），且每次做完 `sha256` 还原校验 | §4.4 |
| `gate-matrix --measure` | 40 项 × 冷/热，总耗时 **48.71 s**；`--plan` 分档：40 项全在 FAST（串行累计 25.53 s ≤ 30 s） | §5 |
| 全量档当前红门 | 3（24/31/33），均非本轮新门；原因与归属见 §8 | §8 |

WARN=3 的三条（逐条列为「本轮修 / 已登记豁免」）：

1. `[warn] HISTORY/days 落后（未覆盖 HEAD 2bf07072ce 或 HEAD~1 853190791e）→ 跑一次 scripts/gen-history.sh` —— **既有**（本轮改动前就在），修 = 父代理收口跑 `gen-history.sh`。
2. `[warn] 该行待重审（主线线性前进，非漂移）：wt/t84-rotation-suggest 表=853190791e2c 现查=2bf07072ce91` —— **本轮新增（设计如此）**：`versions/repo-boundaries.tsv` 这一行是「本仓主 `.git` 的 worktree + branch=main」，每提交一次 main 必然过期；按 2026-12-02 父代理裁决 C 降 warn、点名、留给收口重审。
3. `[warn] 订阅台账 2 个列表 unknown（无 per-list 判据可查）：freedreno@lists.freedesktop.org coresight@lists.linaro.org` —— **本轮新增（诚实 SKIP）**：这两条在台账里本就是 `unknown`（lore 无 `/coresight/` 路径、freedesktop 归档面不可查），判据未核 ⇒ 不判绿也不判红。

## 1. 交付物

| 文件 | 内容 |
|---|---|
| `scripts/doctor/38-repo-boundaries.sh` | repo 边界账门（真值 = `scripts/repo-boundary-check.py --check`）+ 3 坏样本反作弊 |
| `scripts/doctor/39-mail-subscriptions.sh` | 邮件列表订阅台账门（真值 = `scripts/mail-sub-check.py --all`）+ 坏台账反作弊 |
| `scripts/doctor/40-style-calibration.sh` | 上游风格校准门（`--selftest` + 台账 7 列）+ 2 个规则改坏变异 |
| `scripts/doctor/41-session-archive.sh` | 旧会话归档索引一致门（`--check`）+ 21 断言自测 + 合成坏索引 |
| `scripts/doctor/42-send-preflight.sh` | 投递前组合预检门（六门接线 + 3 坏输入拒发；`--self-test` 仅 FORCE=1） |
| `scripts/check-doctor.sh` | ALL(35→40)/FAST(19→23) 接线 + 头注释子门清单与档位登记 + 预算口径说明；顺手把 `-h` 的 `sed -n '2,35p'` 改成 `2,65p`（原范围在 18-flashpkg 处就截断了子门清单，新登记的档位在 `-h` 里看不到） |
| `reports/gate-matrix-20261202.tsv` | 40 项冷/热实测 + tier（`gate-matrix --plan` 回填） |
| `archive/20261219-reports-old/gate-matrix-refresh-20261202.md` | 本报告 |

没动的文件（硬约束）：`scripts/gen-scripts-index.py` 未运行；`TASKS/NEXT.md`、`INDEX.md`、`TASKS/UPSTREAM.md`、`scripts/patch-claim-check.sh` 未改。

## 2. 新门表：判据 / 反作弊 / 档位 / 单跑墙钟

单跑墙钟的测法：直接执行子门文件 `/usr/bin/time -f '%e s' scripts/doctor/<门>`，各跑 3–5 次取区间；
括号里的 cold/warm 是 `python3 scripts/gate-matrix.py --measure` 经 `check-doctor.sh --only N --json` 的实测（§5 TSV）。

| 门 | 被委托件与调用 | 判据 | 反作弊（喂坏样本必须判红） | 单跑墙钟 | 档位 |
|---|---|---|---|---|---|
| 38 | `repo-boundary-check.py --check` | rc=0 ⇒ ok；rc=1 逐行分诊：**仅当** kind=worktree + gitdir=本仓主 `.git` + 记录 sha 是当前 HEAD 的祖先 ⇒ warn 点名；其余（非祖先/sha 不存在/路径不存在/kind 非法/writable 非法/列数）⇒ FAIL | ①head 改全 0 ②head 改不在历史的随机 sha ③kind 改 bogus-kind —— 在 mktemp **镜像沙盒**里跑同一套分诊，三个都判红；另跑被委托件自带 `--selftest`（3 阴性） | **0.65–0.78 s**（cold/warm 0.59/0.59） | 全量+fast |
| 39 | `mail-sub-check.py --all`（★该脚本**没有 `--check`**，实际接口 = `--list/--all/--verify/--preflight/--selftest`；`--all` 离线只读） | rc=0 ⇒ ok；rc=2（表非法）⇒ FAIL；rc=1 时 `unconfirmed>0` ⇒ FAIL 点名，只有 `unknown` ⇒ warn 点名 | ①副本台账首条数据行 status 改 `maybe` 经 `--subs` 喂入 ⇒ 必须 rc=2 ②被委托件 `--selftest`（15 阴性 + 4 阳性）必须 PASS | **0.18 s**（0.18/0.17） | 全量+fast |
| 40 | `style-calibration.py --selftest`（★**无 `--check`**，实际接口 = `collect/classify/report` + `--selftest`） | gold 13/13 必须全过、rc=0；台账 `versions/style-calibration.tsv` 必须 7 列 | 副本里把 `duplicate-post` / `claim-bogus` 的 `re.compile(...)` 整块换成 `__NEVERMATCH__`，两次 `--selftest` 都必须 rc≠0；sed/py 变异未生效也判 FAIL（反作弊自己空转） | **0.13 s**（0.16/0.16） | 全量+fast |
| 41 | `session-archive.py --check` | rc=0 ⇒ ok（打印行数/已归档/月桶）；rc=1 ⇒ FAIL 逐条列 `[bad]` | ①被委托件 `--selftest`（21 断言，含 EXDEV/越界/被跟踪归档根三条安全线） ②合成索引指向不存在的归档件（`--root/--index` 指向 mktemp）⇒ 必须 rc=1 并点名 | **0.15–0.18 s**（0.17/0.18） | 全量+fast |
| 42 | `send-preflight.sh`（`bash -n` + `--help` + 3 个坏输入；`--self-test` 仅 `FORCE=1`） | `--help`（usage 按设计 rc=2）必须列 G1–G6；3 个坏输入必须 rc=2 并给原因；`SEND-TEMPLATE.sh` 必须含 `PREFLIGHT_OK` 判据 | 坏输入三连：不存在的系列目录 / 没有 `.patch` 的目录 / `--allow-verbose=`（空理由）—— 各须 rc=2，否则判 FAIL（坏输入会被静默放过） | **0.07 s**（0.08/0.07） | 全量（不进 fast） |

两条「无 `--check`」的接口事实先 `--help` 确认过（原始输出见 §10.1），据此按实际接口实现，不是猜的。

### 2.1 为什么 42 不进 fast

`send-preflight.sh --self-test` 实测 **18.03 s**（每个用例都真跑一遍 preflight，含 checkpatch），
而 fast 档单门预算 5 s / 总预算 6 s，恒跑会让 fast 每次多一条恒响的墙钟 WARN。
本门默认只跑等价的廉价子集（0.07 s），全量 `--self-test` 走 `FORCE=1`（实测 22.87 s，含 5 个用例）。

## 3. 各档位合计

| 档 | 改后实测总墙钟 | 改前 | 预算 | 判定 |
|---|---|---|---|---|
| `--fast`（23 门） | 2.66 / 2.72 / 2.70 / 2.82 / 2.76 s（`--json` total）；wall 2.78 / 2.83 / 2.83 s | 2.982 / 3.110 s（wall 3.08 / 3.22） | 总 6 s，单门 5 s（只 WARN） | 未超，且低于改前 —— 因为子门是并发调度，四个新门各 ≤0.7 s，都在既有关键路径（§27 2.6 s / §29 4.7 s）之内 |
| `--full`（40 门） | **FAIL=4 WARN=9，墙钟 5.042 s**（`/usr/bin/time` wall 5.24 s；4 条 FAIL 全部来自 24/31/33，见 §8） | 未记录同法基线 | 总 20 s，单门 16 s（只 WARN） | 未超预算；5 个新门在全量档内各 0.11–0.73 s（`== 38.` 0.725s / 39 0.282s / 40 0.240s / 41 0.262s / 42 0.113s） |
| 三档分级建议（`gate-matrix --plan`） | 40 项全落 FAST（预算 30 s，累计 25.53 s），STANDARD/FULL 本档新增 0 | — | 30 / 180 / 900 s | 说明「三档」目前不是靠耗时分开的，而是靠 **`check-doctor` 的 fast/full 语义**（full 里含需 ssh/镜像/内核树的门）。分级真源仍是 `check-doctor.sh` 的 ALL/FAST 清单 |

注：本轮同时有 lane B/C/D 在跑（`cat /proc/loadavg` = 4.63–5.24，28 核），墙钟有波动；
上表给的是区间，不是单点。

## 4. 验收原始输出

### 4.1 `scripts/check-doctor.sh --list`（40 行）

```
04-retired.sh      full
05-vk.sh           full
05e-manifest.sh    full
05f-abi.sh         full
06-hygiene.sh      full
s07-08-docs.py     full+fast
09-sessions.sh     full+fast
10-history.sh      full+fast
11-hooks.sh        full+fast
12-modular.sh      full
13-assets.sh       full+fast
14-layout.sh       full+fast
15-timeline.sh     full+fast
s16-tasks-counts.py full+fast
17-shell-hygiene.sh full+fast
18-flashpkg-geometry.sh full+fast
19-slotattr-selftest.sh full+fast
20-rootfs-image.sh full
21-write-precheck.sh full+fast
22-desktop-chain.py full+fast
23-out-manifest.sh full+fast
24-scripts-index.sh full
25-out-status.sh   full
26-vbmeta-b-chain.sh full
27-bootimg-cmdline.sh full+fast
28-soft-bl-selftest.sh full+fast
29-out-candidate-sha.sh full
30-tasks-routing.py full+fast
31-reports-index.sh full
32-userland-mirror.sh full
33-reports-orphan.sh full
34-apk-install.sh  full+fast
35-sysroot-lock.sh full+fast
36-firmware-manifest.sh full
37-board-dts-pure-upstream.sh full
38-repo-boundaries.sh full+fast
39-mail-subscriptions.sh full+fast
40-style-calibration.sh full+fast
41-session-archive.sh full+fast
42-send-preflight.sh full
```

### 4.2 `scripts/check-doctor.sh --fast`（全文，FAIL=0 WARN=3）

```
== elden check-doctor (--staged-fast: 纯文本档，跳过 §4/§5/§5d/§5e/§5f/§6/§12/§33) — /home/xuqianhui/y700-elden ==

== 7. 入口文档完整性（围栏 / 截断 / 机器指针） ==（1.367s）
  [ok]   受管入口文档围栏闭合、无截断标记
  [ok]   无机器证据指针泄漏进入口文档
  [ok]   受管入口文档均以换行结尾

== 8. 索引↔磁盘对账（编号撞车=硬错 / 索引覆盖=仅声明角度）==
  [ok]   已声明登记的角度：sessions/ 正文均被 README 引用
  [ok]   文件名/条目编号无撞车
  [ok]   PITFALLS 索引 #NNN 均有正文定义
  [ok]   已归档豁免（正文在专题报告，行内 `archived=` 已标注）： #527  #528  #529  #530  #531  #532  #533  #579  #581  #582  #583  #584  #585  #586  #587  #588  #589  #590  #591  #592  #603  #604  #605  #606  #607  #608
  [ok]   PITFALLS 索引条目均有 sessions 正文
  [ok]   文档内手写条目计数与磁盘一致
  [ok]   索引行长度合规（结论只在正文，索引只放一句话主题）
  [ok]   入口文档表格结构完整（无被换行拆断的表格行）
  [ok]   §8f 粗筛：reports/ 无孤儿（任一 md/sh/py/tsv 出现过文件名即算；真值以 §33 reports-orphan-check.py 为准）

== 9. SESSIONS/ 快照一致性（委托 check-sessions.sh） ==（0.141s）
  [ok]   SESSIONS 快照与源一致（checks OK=7 FAIL=0 == ALL PASS ）

== 10. HISTORY 对账（days 覆盖 / README 不写死数字） ==（0.029s）
  [ok]   HISTORY/README.md 无写死计数
  [warn] HISTORY/days 落后（未覆盖 HEAD 2bf07072ce 或 HEAD~1 853190791e）→ 跑一次 scripts/gen-history.sh

== 11. 提交钩子生效性（hooksPath 必须指向 .githooks） ==（0.009s）
  [ok]   core.hooksPath = .githooks
  [ok]   .githooks/pre-commit 可执行
  [ok]   .githooks/commit-msg 可执行

== 13. 文档引用的资产路径（委托 check-doc-assets.sh） ==（0.336s）
  [ok]   文档资产路径齐全（checked=1064）

== 14. 顶层布局注册表（委托 check-layout.sh） ==（0.194s）
  [ok]   顶层条目全部已登记（entries=47）

== 15. 时间序健康（INDEX §0 核对日期 vs 最新会话证据） ==（0.038s）
  [ok]   INDEX.md §0 现在一页存在，核对日期 = 2026-12-01
  [ok]   INDEX §0 未落后于最新会话证据（最新 = 2026-12-01）
  [ok]   跨文档一致：INDEX §0 与 DEVICE §1.1 首条都指向 vk199

== 16. TASKS §0 手写数字 ↔ 计数脚本对账（漂移门，PITFALLS #548） ==（0.050s）
  [ok]   计数脚本可执行且输出可解析
  [ok]   TASKS §0 两处手写数字均可抓取（完成度列 + 现状行）
  [ok]   §0 手写 G1 数字与脚本现算一致
  [ok]   §0 手写 G2 数字与脚本现算一致

== 17. 设备命令静态卫生（timeout/BatchMode/管道/pkill） ==（0.551s）
  [ok]   无未豁免命中（豁免 20 条已登记）
  [ok]   豁免确实在生效（空表时 rc≠0）
  [ok]   H6 反作弊通过（remoteproc state 写 stop/start 的反样本判红）

== 18. 线刷包几何（rawprogram 预检：字段/越界/重叠/大小/缺件/split-super/偏移） ==（0.135s）
  [ok]   检查器自检通过（内置坏包全被抓：R1 缺字段/R2 越界/R3 重叠/R4 超跨/R5 缺件/R6 split-super 缺片/R7 属性与偏移）
  [ok]   官方包整包（6 XML / 153 节点 / super 8 片齐备）几何通过

== 19. 槽位/分区归属工具自检（槽属性双表同改 / 缺条目必拒 / 标签→LUN 归属） ==（0.314s）
  [ok]   自检通过（selftest OK（show / mark-successful 主备同改 / 缺条目必拒））
  [ok]   partlun 自检通过（partlun selftest: PASS (FAIL=0)）

== 21. 写前预检（GPT 快照复验 P0-5 / dump 三值判定 P0-6） ==（0.450s）
  [ok]   GPT 预检自检通过（selftest OK（好件必过 / 移动·跨度·消失·新增·主备不一致·CRC 坏·重名·非表件 必被抓））
  [ok]   dump 判定自检通过（selftest OK（完整件必 present / 短读·空件·假成功·传输故障·静默失败·半件 必 error / 仅 PartitionNotFound 判 absent））
  [ok]   官方包 LUN0 主备表自洽（16 分区）
  [ok]   官方包 LUN4 主备表自洽（78 分区）
  [ok]   写前复验跨来源一致（官方 259 快照 vs 设备 LUN0 现表：几何/字节数/guid 逐条相同）
  [ok]   现场坏件被拒（MOVED=1 条 + 条目 CRC 不符）
  [ok]   反作弊：stub(恒 0) 在坏件上判通过 ⇒ 上面的负例由真判据决定（不是环境噪声）
  [ok]   传输故障未被当作「分区不存在」（error）
  [ok]   仅 PartitionNotFound 判 absent（rc=10）

== 22. 零到桌面链路门（链件/坑号/手册步 / 静态） ==（0.278s）
  [ok]   deploy-desktop-shell.sh bash -n 通过
  [ok]   time-sync.sh bash -n 通过
  [ok]   deploy-desktop-shell.sh 有 --check 只读档（MODE=check）
  [ok]   PKGS 含全部 7 个必需包（udev/phosh-osk-stub 等）
  [ok]   scripts/deploy-desktop-shell.sh 含锚点 `elden-resource-sample.timer`
  [ok]   rootfs/debian/units-extra/elden-resource-sample.timer 含锚点 `OnUnitActiveSec=30min`
  [ok]   scripts/suspend-resource-sample.sh 含锚点 `tick)`
  [ok]   rootfs/debian/stage.sh 含锚点 `units-extra`
  [ok]   scripts/zero-to-desktop-check.sh 覆盖 S5–S12（8 步，--list 可机器读）
  [ok]   scripts/zero-to-desktop-check.sh --dry-run 全步可离线展开（不连设备）
  [ok]   PITFALLS 索引含 #681–#685
  [ok]   RUNBOOK S1–S12 连续（12 步）
  [ok]   RUNBOOK 每步都有「判据」段
  [ok]   RUNBOOK 速查指向 deploy-desktop-shell.sh
  [ok]   RUNBOOK 引用的 10 个仓内路径都在

  [ok]   反作弊自检：删 udev ⇒ 抓到了：[FAIL] PKGS 缺必需包：udev（udev=#681 模块零自动加载 ⇒ DPU 聚合永不 bind）
  [ok]   反作弊自检：删 phosh-osk-stub ⇒ 抓到了：[FAIL] PKGS 缺必需包：phosh-osk-stub（phosh-osk-stub=#682 缺 sm.puri.OSK0 ⇒ gnome-session-failed + 黑底转圈）
  [ok]   反作弊自检：手册某步抽掉判据 ⇒ 抓到了：[FAIL] RUNBOOK 步骤缺判据：S3
  [ok]   反作弊自检：手册删一个 ### SN 步 ⇒ 抓到了：[FAIL] RUNBOOK 步骤号不连续：缺 S4
  [ok]   反作弊自检：未改副本 FAIL=0（门不是死门）
  [ok]   反作弊自检通过（5/5）

== 23. out/ 造件账本门（大件/多镜像 ↔ 报告） ==（0.592s）
  [ok]   selftest 通过（4 类合成样本：报告命中 / 无报告 warn / 带理由豁免 / 空理由 FAIL）
  [ok]   现有树实跑过（触发 12 个，WARN 1 条，豁免 1 条）

== 27. boot/vendor_boot cmdline 改写器（等长原地改写，含反例自检） ==（2.725s）
  [ok]   selftest PASS（4 正例：boot v3/v4 + vendor v3/v4 的往返与 append；4 反例：坏 header_size / 截断件 / 坏 magic / 超长 cmdline）
  [ok]   boot-ttygs0-boot.img：往返逐字节全等
  [ok]   boot-ttygs0-vendor_boot.img：往返逐字节全等

== 28. Linux→bootloader 软路径（lib-soft-bootloader 自检 + 反作弊 + 禁 eldroid-bootctl） ==（0.252s）
  [ok]   自检 6/6 通过（已在 fastboot / rc=0 / rc=124 视已发出 / 不可达 / 始终不上线 / reboot-cmd 两形态）
  [ok]   反作弊通过（改坏 rc=124 分支 ⇒ 自检变红）
  [ok]   没有脚本再调设备侧 eldroid-bootctl reboot（注释除外）

== 30. TASKS 章节路由（§N → 章节文件，拆分后防漏号/悬空） ==（0.068s）
  [ok]   路由表可解析（7 条章节路由）
  [ok]   路由表覆盖 §1–§7（7/7 命中）
  [ok]   章节文件标题号与路由一致（7/7）
  [ok]   活面 §N 引用可解析（709 文件 / 104 处引用，全部命中）
  [ok]   维度文件可对账（NEXT.md 指针 25 = 磁盘 25 = 索引 25）

== 34. apk-install 自测门（plan/install/uninstall/verify + 兔子上位反例） ==（0.120s）
  [ok]   自测全绿（13/13 hard checks + reversal=PASS -> SELF-TEST PASS）
  [ok]   图形入口 apk-install-gui --selftest 全绿（PASS (4/4)）
  [ok]   GUI 有 parse_apps 纯函数（列表解析可被自测覆盖）
  [ok]   反作弊通过（R1 四连反例都在，且都判红；FAIL 行 = 0）

== 35. sysroot lock 一致门（pkgs ↔ lock ↔ sysroot/debs，T47） ==（0.201s）
  [ok]   自检通过：一致夹具绿 + 反作弊三连（改版本/删行/加不存在包）各自 FAIL 并点名
  [ok]   lock 排序：688 条按 glibc UTF-8 语序干净（判定 collation = en_US.UTF-8）、重复 0、坏格式 0
  [ok]   清单↔lock 覆盖：72/72 项全覆盖，缺失 0
  [ok]   lock ↔ debs：lock 688 条 ↔ debs 688 件，死条目 0
  [ok]   .pc 抽检 ↔ lock：11 条版本一致，跳过 0（lock 无该包），不符 0
  [ok]   关键库抽检：4/4 在位
  [ok]   sysroot 属主 = 当前用户（uid=1000）

== 38. repo 边界账（versions/repo-boundaries.tsv ↔ 磁盘 HEAD/kind/writable） ==（0.614s）
  [ok]   反作弊通过（①不存在的 sha ⇒ rc=1 且判红：HEAD 不一致: 表=0000000000000000000000000000000000000000 现查=2bf07072ce91128595b8801686c814295c2a57ee (wt/t84-rotation-suggest)）
  [ok]   反作弊通过（②不在历史里的 sha ⇒ rc=1 且判红：HEAD 不一致: 表=deadbeefdeadbeefdeadbeefdeadbeefdeadbeef 现查=2bf07072ce91128595b8801686c814295c2a57ee (wt/t84-rotation-suggest)）
  [ok]   反作弊通过（③kind 写错 ⇒ rc=1 且判红：kind 非法: bogus-kind (wt/t84-rotation-suggest)）
  [ok]   被委托件 --selftest PASS（译文：3 条阴性检出）
  [warn] 该行待重审（主线线性前进，非漂移）：wt/t84-rotation-suggest 表=853190791e2c 现查=2bf07072ce91
  [ok]   边界账 51 行 / 1 failures，全落在「本仓主 .git 的 worktree 主线前进」白名单（见本节头注释；该行待重审）

== 39. 邮件列表订阅台账（versions/mail-subscriptions.tsv，PITFALLS #815） ==（0.202s）
  [ok]   反作弊①通过（副本里把首条数据行 status 改成 maybe ⇒ rc=2：mail-sub-check: 订阅表非法: 第 13 行 status='maybe' 非法（只允许 confirmed|unconfirmed|unknown|not-needed））
  [ok]   反作弊②通过（被委托件 --selftest PASS：阴性 15 条 / 阳性对照 4 条）
  [warn] 订阅台账 2 个列表 unknown（无 per-list 判据可查 ⇒ 判据未核，不是绿）：freedreno@lists.freedesktop.org coresight@lists.linaro.org 

== 40. 上游风格校准（分类器 gold/阴性对照 + 台账结构） ==（0.229s）
  [ok]   校准台账 8 行 / 7 列结构一致
  [ok]   反作弊通过（duplicate-post 规则改成永不匹配 ⇒ --selftest rc=1：SELFTEST FAIL: "This duplicates Venkat's [PATCH v2] already posted last week" → None, expect duplicate-post）
  [ok]   反作弊通过（claim-bogus 规则改成永不匹配 ⇒ --selftest rc=1：SELFTEST FAIL: 'All of these three claims are completely bogus.' → None, expect claim-bogus）
  [ok]   分类器 gold 13/13 全过；规则改坏阴性对照 3 条均被检出（判据书 .pi/skills/upstream-kernel-style/SKILL.md）

== 41. 旧会话归档索引一致（SESSIONS/ARCHIVE-INDEX.tsv ↔ 磁盘） ==（0.203s）
  [ok]   反作弊①通过（被委托件 --selftest：21 条断言 FAIL=0，含 EXDEV/越界/被跟踪归档根三条安全线）
  [ok]   反作弊②通过（合成索引指向不存在的归档件 ⇒ --check rc=1 并点名：  [bad] 索引行指向不存在：SESSIONS/archive/2026-01/ghost.jsonl）
  [ok]   归档索引一致：PASS: 行 238（已归档 238，月桶 2），问题 0

== 汇总: FAIL=0  WARN=3  墙钟=2.776s（预算：单门 5s / 总 6s，只 WARN） ==
  s07-08-docs.py 1.367s
  09-sessions.sh 0.141s
  10-history.sh 0.029s
  11-hooks.sh 0.009s
  13-assets.sh 0.336s
  14-layout.sh 0.194s
  15-timeline.sh 0.038s
  s16-tasks-counts.py 0.050s
  17-shell-hygiene.sh 0.551s
  18-flashpkg-geometry.sh 0.135s
  19-slotattr-selftest.sh 0.314s
  21-write-precheck.sh 0.450s
  22-desktop-chain.py 0.278s
  23-out-manifest.sh 0.592s
  27-bootimg-cmdline.sh 2.725s
  28-soft-bl-selftest.sh 0.252s
  30-tasks-routing.py 0.068s
  34-apk-install.sh 0.120s
  35-sysroot-lock.sh 0.201s
  38-repo-boundaries.sh 0.614s
  39-mail-subscriptions.sh 0.202s
  40-style-calibration.sh 0.229s
  41-session-archive.sh 0.203s
```

### 4.3 逐门单跑：`scripts/check-doctor.sh --only N`

```
# ===== --only 38 =====
== elden check-doctor — /home/xuqianhui/y700-elden ==

== 38. repo 边界账（versions/repo-boundaries.tsv ↔ 磁盘 HEAD/kind/writable） ==（0.540s）
  [ok]   反作弊通过（①不存在的 sha ⇒ rc=1 且判红：HEAD 不一致: 表=0000000000000000000000000000000000000000 现查=2bf07072ce91128595b8801686c814295c2a57ee (wt/t84-rotation-suggest)）
  [ok]   反作弊通过（②不在历史里的 sha ⇒ rc=1 且判红：HEAD 不一致: 表=deadbeefdeadbeefdeadbeefdeadbeefdeadbeef 现查=2bf07072ce91128595b8801686c814295c2a57ee (wt/t84-rotation-suggest)）
  [ok]   反作弊通过（③kind 写错 ⇒ rc=1 且判红：kind 非法: bogus-kind (wt/t84-rotation-suggest)）
  [ok]   被委托件 --selftest PASS（译文：3 条阴性检出）
  [warn] 该行待重审（主线线性前进，非漂移）：wt/t84-rotation-suggest 表=853190791e2c 现查=2bf07072ce91
  [ok]   边界账 51 行 / 1 failures，全落在「本仓主 .git 的 worktree 主线前进」白名单（见本节头注释；该行待重审）

== 汇总: FAIL=0  WARN=1  墙钟=0.545s（预算：单门 16s / 总 20s，只 WARN） ==
  38-repo-boundaries.sh 0.540s

# ===== --only 39 =====
== elden check-doctor — /home/xuqianhui/y700-elden ==

== 39. 邮件列表订阅台账（versions/mail-subscriptions.tsv，PITFALLS #815） ==（0.141s）
  [ok]   反作弊①通过（副本里把首条数据行 status 改成 maybe ⇒ rc=2：mail-sub-check: 订阅表非法: 第 13 行 status='maybe' 非法（只允许 confirmed|unconfirmed|unknown|not-needed））
  [ok]   反作弊②通过（被委托件 --selftest PASS：阴性 15 条 / 阳性对照 4 条）
  [warn] 订阅台账 2 个列表 unknown（无 per-list 判据可查 ⇒ 判据未核，不是绿）：freedreno@lists.freedesktop.org coresight@lists.linaro.org 

== 汇总: FAIL=0  WARN=1  墙钟=0.147s（预算：单门 16s / 总 20s，只 WARN） ==
  39-mail-subscriptions.sh 0.141s

# ===== --only 40 =====
== elden check-doctor — /home/xuqianhui/y700-elden ==

== 40. 上游风格校准（分类器 gold/阴性对照 + 台账结构） ==（0.134s）
  [ok]   校准台账 8 行 / 7 列结构一致
  [ok]   反作弊通过（duplicate-post 规则改成永不匹配 ⇒ --selftest rc=1：SELFTEST FAIL: "This duplicates Venkat's [PATCH v2] already posted last week" → None, expect duplicate-post）
  [ok]   反作弊通过（claim-bogus 规则改成永不匹配 ⇒ --selftest rc=1：SELFTEST FAIL: 'All of these three claims are completely bogus.' → None, expect claim-bogus）
  [ok]   分类器 gold 13/13 全过；规则改坏阴性对照 3 条均被检出（判据书 .pi/skills/upstream-kernel-style/SKILL.md）

== 汇总: FAIL=0  WARN=0  墙钟=0.141s（预算：单门 16s / 总 20s，只 WARN） ==
  40-style-calibration.sh 0.134s

# ===== --only 41 =====
== elden check-doctor — /home/xuqianhui/y700-elden ==

== 41. 旧会话归档索引一致（SESSIONS/ARCHIVE-INDEX.tsv ↔ 磁盘） ==（0.144s）
  [ok]   反作弊①通过（被委托件 --selftest：21 条断言 FAIL=0，含 EXDEV/越界/被跟踪归档根三条安全线）
  [ok]   反作弊②通过（合成索引指向不存在的归档件 ⇒ --check rc=1 并点名：  [bad] 索引行指向不存在：SESSIONS/archive/2026-01/ghost.jsonl）
  [ok]   归档索引一致：PASS: 行 238（已归档 238，月桶 2），问题 0

== 汇总: FAIL=0  WARN=0  墙钟=0.150s（预算：单门 16s / 总 20s，只 WARN） ==
  41-session-archive.sh 0.144s

# ===== --only 42 =====
== elden check-doctor — /home/xuqianhui/y700-elden ==

== 42. 投递前组合预检（send-preflight.sh：六道门接线 + 拒发能力） ==（0.052s）
  [ok]   语法检查通过（bash -n）
  [ok]   --help 列出 G1–G6 六道门（usage rc=2 是脚本自身契约）
  [ok]   反作弊通过（不存在的系列目录 ⇒ rc=2：series dir not a directory: /home/xuqianhui/.cache/pi-tmp/send-preflight-probe.QiRZyk/no-s）
  [ok]   反作弊通过（没有 .patch 的系列目录 ⇒ rc=2：no .patch files in /home/xuqianhui/.cache/pi-tmp/send-preflight-probe.QiRZyk/empty-series）
  [ok]   反作弊通过（空 --allow-verbose 理由 ⇒ rc=2：--allow-verbose needs a non-empty reason）
  [ok]   SEND 模板 guard 在位（patches/upstream/SEND-TEMPLATE.sh 含 PREFLIGHT_OK 判据）
  [warn] SKIP 全量 --self-test（实测 18.03 s；现态 rc=1 且原因是 2026-12-01 归档：例3 fixture 指向的 patches/upstream/wl2868c-v5-20261102 只剩 README.md ⇒ preflight rc=2）⇒ 这一面判据未核，不是绿；要跑：FORCE=1 scripts/doctor/42-send-preflight.sh

== 汇总: FAIL=0  WARN=1  墙钟=0.059s（预算：单门 16s / 总 20s，只 WARN） ==
  42-send-preflight.sh 0.052s
```

### 4.4 坏样本判红（每门一个，跑完即还原并校验 sha256）

```
# ===== 38 =====
① 追加一行指向不存在路径的账本行：
$ printf "no/such/path\tartifact\tn/a\tn/a\t(none)\tno\tprobe\tn/a\n" >> versions/repo-boundaries.tsv
$ scripts/check-doctor.sh --only 38
  [FAIL] 路径不存在: no/such/path
== 汇总: FAIL=1  WARN=1  墙钟=0.572s（预算：单门 16s / 总 20s，只 WARN） ==
rc=1
还原校验: sha256 一致；git status: 0 行

# ===== 39 =====
② 把首条数据行的 status 改成 unconfirmed（#815 原场景）：
$ python3 - <<'PY'
p = 'versions/mail-subscriptions.tsv'
ls = open(p, encoding='utf-8').read().splitlines()
i = next(i for i, l in enumerate(ls) if l.strip() and not l.startswith('#'))
c = ls[i].split('\t'); c[2] = 'unconfirmed'; ls[i] = '\t'.join(c)
open(p, 'w', encoding='utf-8').write('\n'.join(ls) + '\n')
PY
$ scripts/check-doctor.sh --only 39
  [FAIL] 订阅台账有 1 个列表 unconfirmed（#815 原场景：会静默扣审）：linux-kernel@vger.kernel.org 
  [warn] 订阅台账 2 个列表 unknown（无 per-list 判据可查 ⇒ 判据未核，不是绿）：freedreno@lists.freedesktop.org coresight@lists.linaro.org 
== 汇总: FAIL=1  WARN=1  墙钟=0.177s（预算：单门 16s / 总 20s，只 WARN） ==
rc=1
还原校验: sha256 一致；git status: 0 行

# ===== 40 =====
③ 往台账追加一行 6 列（正常 7 列）的畸形行：
$ printf "2026-12-02\tprobe\tprobe\tclaim-bogus\tprobe\tprobe\n" >> versions/style-calibration.tsv
$ scripts/check-doctor.sh --only 40
  [FAIL] 校准台账有 1 行列数 != 7（date/source/reviewer/category/my_snippet/rule/status）：行10(6列) 
== 汇总: FAIL=1  WARN=0  墙钟=0.157s（预算：单门 16s / 总 20s，只 WARN） ==
rc=1
还原校验: sha256 一致；git status: 0 行

# ===== 41 =====
④ 往索引追加一行指向不存在的归档件：
$ printf "2026-01-01T00-00-00-000Z\tghost\tempty-session\t-\t42\tSESSIONS/archive/2026-01/ghost.jsonl\n" >> SESSIONS/ARCHIVE-INDEX.tsv
$ scripts/check-doctor.sh --only 41
  [ok]   反作弊②通过（合成索引指向不存在的归档件 ⇒ --check rc=1 并点名：  [bad] 索引行指向不存在：SESSIONS/archive/2026-01/ghost.jsonl）
  [FAIL] 归档索引与磁盘不一致（rc=1）：FAIL: 行 239（已归档 238，月桶 3），问题 3
         [bad] 索引行指向不存在：SESSIONS/archive/2026-01/ghost.jsonl
         [bad] 缺 SESSIONS/archive/2026-01/SHA256SUMS
         [bad] 缺 SESSIONS/archive/2026-01/ROLLBACK.sh
== 汇总: FAIL=1  WARN=0  墙钟=0.153s（预算：单门 16s / 总 20s，只 WARN） ==
rc=1
还原校验: sha256 一致；git status: 0 行

# ===== 42 =====
⑤ 把被委托件的 --help 六道门清单抹掉（副本，真件不动）：
$ sed -i "/^#   G[1-6] /d" /tmp/ev/hprobe/send-preflight.sh
$ ELF_HELPERS=/tmp/ev/hprobe scripts/check-doctor.sh --only 42
  [FAIL] --help 缺这些门：G1 G2 G3 G4 G5 G6（六道门串成一次调用的前提被破坏）
== 汇总: FAIL=1  WARN=1  墙钟=0.057s（预算：单门 16s / 总 20s，只 WARN） ==
rc=1
```

还原校验全部为 `sha256 一致；git status: 0 行`（即 `versions/*.tsv`、`SESSIONS/ARCHIVE-INDEX.tsv` 已回到原字节）。

## 5. `gate-matrix.py` 重跑（`reports/gate-matrix-20261202.tsv` 已更新）

```
$ python3 scripts/gate-matrix.py --selftest
阴性对照：坏分类器被检出（阴性对照命中：超阈值(45s)仍判 FAST）
gate-matrix --selftest: PASS（阈值语义 4 断言 + 阴性对照 2 断言 + 贪心分档 3 断言，全绿）

$ /usr/bin/time -f 'MEASURE_TOTAL %e s' python3 scripts/gate-matrix.py --measure --out reports/gate-matrix-20261202.tsv
== gate-matrix --measure：串行逐项，单项 timeout -k 5 300s；共 40 项 ×冷/热 2 轮 ==
  ...
  24-scripts-index.sh      cold 0.72s  warm 0.71s  FAIL(rc=1 fail=2)
  31-reports-index.sh      cold 0.10s  warm 0.11s  FAIL(rc=1 fail=1)
  33-reports-orphan.sh     cold 3.16s  warm 3.18s  FAIL(rc=1 fail=1)
  38-repo-boundaries.sh    cold 0.59s  warm 0.59s  ok(warn=1)
  39-mail-subscriptions.sh cold 0.18s  warm 0.17s  ok(warn=1)
  40-style-calibration.sh  cold 0.16s  warm 0.16s  ok(warn=0)
  41-session-archive.sh    cold 0.17s  warm 0.18s  ok(warn=0)
  42-send-preflight.sh     cold 0.08s  warm 0.07s  ok(warn=1)
已写 reports/gate-matrix-20261202.tsv（tier 列留空，跑 --plan 回填）
MEASURE_TOTAL 48.71 s

$ python3 scripts/gate-matrix.py --plan --tsv reports/gate-matrix-20261202.tsv
[FAST] 预算 ≤30s，本档新增 40 项（累进含低档），累计串行总时长(实测 max(cold,warm)) = 25.53s
[STANDARD] 预算 ≤180s，本档新增 0 项 …= 25.53s
[FULL] 预算 ≤900s，本档新增 0 项 …= 25.53s
```

`--measure` 是把 `check-doctor.sh --only N --json` 串行跑冷/热各一次，所以它的 cold 值 = 「该门单独跑」
（无并发预热），与本报告 §2 的直接 `time` 同量级（差异在 ±0.1 s，宿主 load 4.6–5.2，28 核）。

## 6. 未接线项与原因（这轮**没做**的，不是做了没跑）

| 项 | 现状 | 为什么不接 |
|---|---|---|
| `scripts/mailctl.py selftest`（读信/归档统一入口） | 现跑 **0.06 s，`selftest: 9/9 通过`** | 不在本 lane 的五项任务清单内；接它 = 扩大 lane 文件面（且它是**读信**面，需要 XDG/凭据上下文，接进「纯文本入库前档」要另定口径）。建议下一轮作为独立 lane：`check-doctor --only 43` 只需 0.06 s，可进 fast |
| `scripts/patch-claim-check.sh --self-test` | 现跑 **0.49 s，12 个用例 OK** | 同一文件正被 **lane B** 改（`git status` 显示 `M scripts/patch-claim-check.sh`，其出口判据是新增正/负例）；本轮接线会在 lane B 收口前抢同一判据面。建议父代理在 lane B 收口后单独加 `43-patch-claim.sh` |
| `repo-boundary-check.py` 的 `upstream_remote` 列 | 被委托件 `--check` **没有** remote 判据 | 门 38 的判据完全等于被委托件；「remote 变了」这一面现在**没有机器判据**（父代理裁决里点到过）。补法 = 给被委托件加 remote 判据（改 `scripts/repo-boundary-check.py`，不在本 lane 文件面） |
| `style-calibration` 的台账新鲜度 | 无判据 | 该脚本无 `--check`；门 40 只钉「分类器不退化 + 台账 7 列」，**不判**「多久没抽检 / 有没有未消费的 reviewer 意见」 |
| `session-archive` 的过期未归档量 | 无判据 | `--check` 只判「索引 ↔ 磁盘一致」；「还有多少天前会话没归档」属人工裁定（`--apply` 需要 `--allow-tracked-archive`），未接 |

## 7. 已知破损门（由 12-01 归档引起，**不是本轮改动导致**）

`bash scripts/send-preflight.sh --self-test` 现 rc=1，卡在例3：

```
$ bash scripts/send-preflight.sh --self-test
self-test 1/4 ok: FAIL 系列 rc=1 且无 PREFLIGHT_OK
self-test 2/4 ok: 伪造 VERDICT: FAIL receipt ⇒ 模板 exit 1
self-test FAIL(3): expected rc=1, got 2
Command exited with non-zero status 1
18.03 s

$ bash scripts/send-preflight.sh --name probe-g5 --series patches/upstream/wl2868c-v5-20261102 --no-rcpt
no .patch files in patches/upstream/wl2868c-v5-20261102
rc=2

$ ls -la patches/upstream/wl2868c-v5-20261102/
total 12
drwxrwxr-x 2 xuqianhui xuqianhui 4096 Dec  1 23:21 .
drwxrwxr-x 2 xuqianhui xuqianhui 4096 Dec  1 23:21 ..
-rw-rw-r-- 1 xuqianhui xuqianhui 305 Dec  1 23:21 README.md
```

根因：`send-preflight.sh` 的例3/例4 用 `patches/upstream/wl2868c-v5-20261102` 当「已知 msg-style 判红」fixture，
而 2026-12-01 的 `patches/upstream` 代次归档把这个系列搬到了 `archive/topics/patches-upstream/`，
原位只剩 README.md ⇒ 系列内无 `.patch` ⇒ preflight rc=2（环境不满足），self-test 判红。
**修法（父代理收口时单独修，本 lane 按要求不动 fixture）**：把例3/例4 的 `S5` 指向一个仍在
`patches/upstream/`、且确实 msg-style 判红的系列，或把 fixture 路径改成归档路径。

门 42 对这条的处理：默认 `[warn] SKIP 全量 --self-test` 并把这个原因写进 warn 文本（不是绿，也不是红）；
`FORCE=1` 时如实判红（实测 `[FAIL] 被委托件 --self-test 判红（rc=1）：self-test FAIL(3): expected rc=1, got 2`，22.87 s）。

## 8. 全量档当前红的 3 门（都不是本轮新门）

| 门 | 原始输出 | 归属 / 修法 |
|---|---|---|
| 24-scripts-index.sh | `[FAIL] 反作弊②收尾失败：撤掉探针后 --check 仍 rc=1（有残留）` + `[FAIL] scripts/README.md 过期（rc=1）→ 跑 python3 scripts/gen-scripts-index.py 重新生成` | 本轮新增 5 个 `scripts/doctor/38–42*.sh` ⇒ `scripts/README.md` 必然过期（按硬约束由父代理统一重生成）。第一条 FAIL 是同一原因的连带（探针撤掉后仍过期） |
| 31-reports-index.sh | `[FAIL] reports/README.md 过期（rc=1）→ 跑 python3 scripts/reports-index.py 重新生成` | 各 lane 本轮新增报告（本报告 + lane B/C/D 的）⇒ 父代理收口统一重生成 |
| 33-reports-orphan.sh | `[FAIL] 有孤儿报告 5 篇（rc=1，判据刻度 = all：有指针 99.5% / 孤儿 5 篇）`；实测孤儿清单 = `d10-monitor-20261202.md`、`gate-matrix-refresh-20261202.md`（**本报告**）、`patch-claim-override-20261202.md`、`style-remediation-20261202.md`（计数在 4–5 篇之间跳，因其他 lane 同轮还在写报告） | 3 篇属 lane B/C 本轮新增；第 4 篇是本报告。四篇都缺角度层指针（≤4 篇/行 + ≥8 字用途句），落点建议 `TASKS/sessions/2026-12-02-*.md`（`TASKS/sessions/*.md` 在角度层语料内；`reports/README.md` 不算指针）。本 lane 不改文档面（父代理统一改） |

`--fast` 不受影响（这三门都只进全量档）：实测 FAIL=0（§4.2）。

## 9. 复跑命令

```sh
scripts/check-doctor.sh --list                 # 40 项与档位
scripts/check-doctor.sh --fast                 # FAIL=0 WARN=3，总墙钟 ~2.7 s
for n in 38 39 40 41 42; do scripts/check-doctor.sh --only $n; done
scripts/doctor/38-repo-boundaries.sh           # 单门直跑（同输出）
FORCE=1 scripts/doctor/42-send-preflight.sh    # 跑全量 --self-test（22.87 s，现态判红，原因见 §7）
python3 scripts/gate-matrix.py --measure --out reports/gate-matrix-20261202.tsv
python3 scripts/gate-matrix.py --plan --tsv reports/gate-matrix-20261202.tsv
```

## 10. 附：接口确认原始输出

### 10.1 三个被委托件的 `--help`（确认有无 `--check`）

```
$ python3 scripts/repo-boundary-check.py --help
usage: repo-boundary-check.py [-h] [--check | --update | --selftest]
$ python3 scripts/mail-sub-check.py --help
usage: mail-sub-check.py [-h] [--list ADDR] [--all] [--verify ADDR]
                         [--preflight SERIES_DIR] [--subs PATH]
                         [--blacklist PATH] [--timeout TIMEOUT] [--selftest]
$ python3 scripts/style-calibration.py --help
usage: style-calibration.py [-h] [--from-local] [--limit LIMIT] [--top TOP]
                            [--out OUT] [--json] [--selftest]
                            [{collect,classify,report}]
$ python3 scripts/session-archive.py --help
usage: session-archive.py [-h] [--root ROOT] [--sessions-dir SESSIONS_DIR]
                          [--archive-root ARCHIVE_ROOT] [--index INDEX]
                          [--age-days AGE_DAYS] [--tags TAGS] [--limit LIMIT]
                          [--dry-run] [--apply] [--check] [--json]
                          [--allow-tracked-archive] [--no-advisory]
                          [--selftest]
```

结论（照输出来，不猜）：有 `--check` 的是 `repo-boundary-check.py`、`session-archive.py`；
**没有** `--check` 的是 `mail-sub-check.py`（用 `--all`）与 `style-calibration.py`（用 `--selftest`）。

### 10.2 一处实测坑（写进门 38 头注释的原因）

门 38 判「记录 sha 是不是当前 HEAD 的祖先」时，若拿一个**不存在**的 sha 去问 git，本仓是
promisor/partial clone ⇒ git 会 lazy fetch 去 origin 要对象：

```
$ /usr/bin/time -f '%e s' git -C wt/t84-rotation-suggest merge-base --is-ancestor deadbeef… HEAD
… fatal: 远程错误：upload-pack: not our ref deadbeef…
3.21 s
$ /usr/bin/time -f '%e s' git -C wt/t84-rotation-suggest cat-file -e deadbeef…^{commit}
31.13 s
$ /usr/bin/time -f '%e s' env GIT_NO_LAZY_FETCH=1 git -C wt/t84-rotation-suggest merge-base --is-ancestor deadbeef… HEAD
0.00 s
```

所以门 38 里所有可能问到「不存在的对象」的 git 调用都带 `GIT_NO_LAZY_FETCH=1`（实测把门从
首跑 17.74 s / 稳态 3.9 s 压到 0.65–0.78 s）。
