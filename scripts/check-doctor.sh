#!/usr/bin/env bash
# elden 项目医生 — 机器账自检（只读，不改任何文件）
#
# 用法:  scripts/check-doctor.sh                 退出码: 0 = 全绿；1 = 有 FAIL
#        scripts/check-doctor.sh --staged-fast  入库前档（pre-commit 用）：只跑纯文本/廉价段
#        scripts/check-doctor.sh --only 6       只跑某一节（调试判据时用，见 --list）
#        scripts/check-doctor.sh --list         列出全部子门（含所属档位）
#        scripts/check-doctor.sh --domain mail  只跑某一域（kernel/device/docs/mail/ledger/host；见 --domains）
#        scripts/check-doctor.sh --domains      列出域 ↔ 子门映射（表 = versions/doctor-domains.tsv）
#        scripts/check-doctor.sh --json         机器可读汇总（fail/warn/sections）
#
# ★ 2026-11-05 重构（脚本审计轮）：649 行单体 → **调度器 + 独立子门**。
#   动机与验收数据见 archive/20261219-reports-old/script-audit-20261105.md 与 accept/RESULTS.md：
#     · 旧版全量 12.5 s，其中 90% 在四个**互不依赖**的段（§5 vk 镜像解压 3.3 s、§6 静态扫描
#       3.75 s、§12 olddefconfig 3.2 s、§5f pahole 1.05 s），却全部串行 `$(...)` 执行；
#     · 旧版 --staged-fast 自称「纯文本 ~0.2 s」，实测 3.79 s —— §12 在 fast 档那个 `fi`
#       之后，等于每次 commit 都白跑两遍 make olddefconfig。
#   现在：子门并发跑（scripts/doctor/NN-*.sh|py），fast 档剔除 §12，三处重活各加缓存。
#   判定契约没变：判据只看子门输出的 `  [ok]/[FAIL]/[warn]` 行，退出码不参与。
#
# 子门（scripts/doctor/，每个都能单独手跑，输出与 doctor 内一致）：
#   04-retired.sh    已退场入口不得复辟                            [全量]
#   05-vk.sh         vk 版本账(§5) + 内核身份表(§5d)               [全量] 一次扫描出两节
#   05e-manifest.sh  manifest 完整性（config_sha256）               [全量]
#   05f-abi.sh       ABI 敏感项一致性（.config ↔ 模块树）           [全量]
#   06-hygiene.sh    静态卫生（设备锁单一真源 / bashism / 死脚本）  [全量]
#   s07-08-docs.py   入口文档完整性(§7) + 索引↔磁盘对账(§8)         [全量+fast]
#   09-sessions.sh   SESSIONS/ 快照一致性                           [全量+fast]
#   10-history.sh    HISTORY 对账                                   [全量+fast]
#   11-hooks.sh      提交钩子生效性                                 [全量+fast]
#   12-modular.sh    驱动模块化门禁                                 [全量]  ← fast 档不跑
#   13-assets.sh     文档引用的资产路径存在性                       [全量+fast]
#   14-layout.sh     顶层布局注册表                                 [全量+fast]
#   15-timeline.sh   INDEX §0「现在一页」核对日期 vs 最新会话证据   [全量+fast]
#   s16-tasks-counts.py TASKS §0 手写数字 ↔ 计数脚本对账            [全量+fast]
#   17-shell-hygiene.sh 设备命令静态卫生（timeout/BatchMode/管道）      [全量+fast]
#   18-flashpkg-geometry.sh 线刷包几何（rawprogram 预检 + 检查器自检）    [全量+fast]
#   19-slotattr-selftest.sh 槽位属性 + 标签→LUN 归属工具自检            [全量+fast]
#   20-rootfs-image.sh 磁盘根镜像门（/init + 网络登入件，坏件必拒）       [全量]
#   21-write-precheck.sh 写前预检（GPT 快照复验 P0-5 / dump 三值判定 P0-6）  [全量+fast]
#   22-desktop-chain.py 零到桌面链路门（链件/坑号锚点/手册步连续 + 删包必拒自检）[全量+fast]
#   23-out-manifest.sh out/ 造件「报告↔镜像」账本门（大件/多镜像必须有报告，arch-audit P0#2）[全量+fast]
#   24-scripts-index.sh scripts/README.md 索引新鲜度（生成器 --check-struct 结构指纹对账 + 反作弊，arch-audit P1#3）[全量]
#   25-out-status.sh out/ 造件生命周期账本门（active/verified/superseded/pending，arch-audit P1#6）[全量]
#   26-vbmeta-b-chain.sh b 槽自签 AVB 链一致性（vbmeta_b ↔ avb.key ↔ boot_b，换钥漂移门）[全量]
#   27-bootimg-cmdline.sh boot/vendor_boot cmdline 等长改写器（4 正例 + 4 反例自检）[全量+fast]
#   28-soft-bl-selftest.sh Linux→bootloader 软路径门（库自检 + 反作弊 + 禁 eldroid-bootctl）[全量+fast]
#   29-out-candidate-sha.sh 上机候选件 sha 账目（候选件 ↔ .sha256/SHA256SUMS）[全量]
#   30-tasks-routing.py TASKS 章节路由门（§N→章文件漏号/悬空引用 + 6 类坏件自检）[全量+fast]
#   32-userland-mirror.sh 用户态镜像一致性门（files↔scripts/rootfs 漂移 + verify.sh --offline）[全量]
#   33-reports-orphan.sh reports/ 孤儿真值门（角度层语料 + 反作弊；§8f 只是粗筛）[全量]
#   34-apk-install.sh tools/apk-install 自测门（plan/install/uninstall/verify + 兔子上位四连反例）[全量+fast]
#   35-sysroot-lock.sh sysroot lock 一致门（pkgs↔lock↔sysroot/debs 三方对账 + 反作弊三连，T47）[全量+fast]
#   36-firmware-manifest.sh 设备固件台账门（/lib/firmware 手工注入件 ↔ versions/firmware-manifest.tsv 双向 sha 对账；需 ssh，[全量]）
#   37-board-dts-pure-upstream.sh 纯上游 schema 板级 DT 诊断数门（run A vs run C，账本命中即判绿）[全量]
#   38-repo-boundaries.sh   repo 边界账（versions/repo-boundaries.tsv ↔ 磁盘 HEAD/kind/writable）[全量+fast]
#   39-mail-subscriptions.sh 邮件列表订阅台账（versions/mail-subscriptions.tsv，PITFALLS #815）  [全量+fast]
#   40-style-calibration.sh 上游风格校准（分类器 gold 13 + 规则改坏阴性对照 + 台账 7 列）      [全量+fast]
#   41-session-archive.sh   旧会话归档索引一致（SESSIONS/ARCHIVE-INDEX.tsv ↔ 磁盘）            [全量+fast]
#   42-send-preflight.sh    投递前组合预检（send-preflight.sh 六道门接线 + 坏输入拒发）        [全量]
#   43-desktop-baseline.py  forky 桌面栈基线不变量门（官方包可解释 / 无自编覆盖层 / mesa 钉值）[全量]
#   44-payload-kconfig.py   payload 拷进树的 .c 必须有人编它（T101：无登记 ⇒ 静默 -ENODEV ⇒ 无 card0）[全量]
#   45-user-display-leak.py   本项目 GUI 客户端不得连用户 wayland-0/:0（#833：测试窗口弹到用户桌面）[全量+fast]
#   46-device-deployed.py  设备部署门（在机 vk ≥ 账本末行 + 功能矩阵最新最全；需 ssh，[全量]）
#   47-single-dm.py        单一 display manager（gdm 必须 masked，桌面必须由 greetd 起；需 ssh，[全量]）
#   48-cell-overrides.sh   droidloom 升级必须合并 cell.json 的 android_file_overrides（#852：漏项 = 加载期 CANNOT LINK）[全量]
#   49-serial-evidence.sh 设备串口取证通道在役 + 新鲜 + 真跨过一次启动（#855：14:0x 重启的尾巴就在日志里）[全量]
#   50-pending-ledger.sh  待批台账 schema/到期回放（真值 pending-queue.py，坏台账必红）        [全量+fast]
#   51-close-txn.sh       收尾事务契约（步骤/三态退码/拒推分支在位，副本改坏必红）             [全量+fast]
#   52-host-queue.sh      只读巡检队列安全边界（不碰设备/不外发/低优先级/单实例 + timer 出口）   [全量+fast]
#   53-device-job.sh      设备窗事务 runner（不自造设备通道/持锁走 lib/时间盒，副本改坏必红）   [全量+fast]
#   54-build-slot.sh      构建槽自取自放（take→make→drop 行序、严格档、开关）                  [全量+fast]
#   56-plans-hygiene.sh   计划目录结构（.pi/plans 每个目录有 PLAN.md、gate.sh 可执行、归档不得复辟）[全量+fast]
#   55-lane-scope.sh      lane 写者边界（versions/lane-scope.tsv ↔ 工作区真实改动，越界点名）      [全量+fast]
#   57-comm-monitor.sh    通信巡检工具离线自检（comm-monitor --selftest 8/8 + lore-watch 表头）      [全量+fast]
#   58-doc-sink.sh        文档下沉多重集真值件（doc-sink-verify --selftest + lines_kept 副本 md5 唯一）[全量+fast]
#   59-mail-ledger.sh     通信台账阈值表（versions/mail-ledger-thresholds.tsv ↔ mail-ledger-check）  [全量+fast]
#   60-no-send-claim.sh   「自称零外发 ⇒ 正文无实发痕迹」事后判据（no-send-claim-check）              [全量+fast]
#   61-firmware-swap.sh   A 类固件换装/回滚门（回滚选择器 --last/--since/--only + 无选择器拒跑，PITFALLS #869）[全量]
#   62-tree-lease.sh      内核树地契（/tmp 新树 / 过期 lease / 未登记 worktree 三判据，首版只 WARN）  [全量+fast]
#   63-local-ledger.sh   内核本地件台账（versions/kernel-local-ledger.tsv 的 A/M 档覆盖 + 自证）  [全量+fast]
#   64-human-ledger.sh   人工待办多入口一致性（TASKS/HUMAN.md 格式/归档律/跨入口）  [全量+fast]
#   65-sessions-window.sh 会话轨迹保留窗口（.pi/sessions 不得有 >7 天未归档件；归档脚本 sessions-archive-old.sh）[全量+fast]
#   66-promise-check.sh 外发口头支票台账（versions/promise-ledger.tsv ↔ promise-check.py；排期未到未投须上报用户裁决）[全量+fast]
#
# 2026-12-08 加 62（reports/tmp-tree-policy-20261208.md §4/§6）：一次性内核树从 `/tmp` 收编到
#   `~/elden-cache/trees/active/`（owner/到期真源 = scripts/tree-lease.sh），本门负责「不许绕过树根」。
#   三条判据首版全 WARN（存量 worktree/树会让 FAIL 恒红）：① /tmp 上线后新建的 git 树 ② 过期未回收 lease
#   ③ 未登记 worktree（五个 base 仓逐个 worktree list）。只读、实测 ~0.2 s ⇒ 进 fast；反作弊 = 三类夹具。
# 验收用环境变量（正常使用无需设置）：
#   ELF_ROOT=<dir>        被检查的树（默认 = 本脚本上一级）—— A/B 时指向主仓
#   ELF_HELPERS=<dir>     助手脚本目录（默认 = 本脚本所在目录）
#   ELF_VK_IDENTITY / ELF_MODULAR_CFG / ELF_STATIC_SCAN
#                         分别覆盖三个被重写过的助手（A/B 时指向暂存副本）
#   ELF_SEC_TIMEOUT=<s>   单个子门超时（默认 600）
set -uo pipefail

SELFDIR=$(cd "$(dirname "$0")" && pwd)
ROOT="${ELF_ROOT:-$(cd "$SELFDIR/.." && pwd)}"
HELPERS="${ELF_HELPERS:-$SELFDIR}"
SEC_TIMEOUT="${ELF_SEC_TIMEOUT:-600}"
export ROOT HELPERS

# WARN 登记台账（2026-12-12，用户指令「拆门禁耦合、扁平化管理」）：唯一登记面 =
# versions/doctor-warn-register.tsv，唯一匹配实现 = scripts/doctor-warn-register.py。
# 命中且未过期的 `[warn]` 行降为 `[ok] 已登记豁免（…）` 计数行；过期自动退回 warn；台账格式坏 ⇒ FAIL。
DOMAINS_FILE="${DOCTOR_DOMAINS:-$ROOT/versions/doctor-domains.tsv}"
WARNREG="$ROOT/versions/doctor-warn-register.tsv"
WARNREG_HELPER="$SELFDIR/doctor-warn-register.py"

# 子门清单：按输出顺序排列（数字 = 与旧版 §N 对齐）。
# 2026-12-12 加 64（r90 多入口盘点 reports/human-entries-audit-20261212.md）：`TASKS/HUMAN.md` 声称是人工项唯一真源，
#   但实测写入面 = 8 个物理文件 + 1 个 ledger（H/B/T 三套编号、3 种行格式、1 处编号复用），此前 **0 道一致性门**；
#   实测后果 = 已办 21 行长期留在 §A/§B 当在办、INDEX §0 各轮段「待你 = Hxx」被当现状读（本轮才归档）。
#   判据本体 = scripts/human-ledger-check.py（A 格式 / B 归档律 / C 跨入口 WARN；自证 5/5：格式漂移与已办未归档必红、
#   「✅ 部分裁定」不误红、缺件 rc=2 不当绿、跨入口过期必 WARN）。纯文本扫描 ⇒ 进 fast 档。
ALL="04-retired.sh 05-vk.sh 05e-manifest.sh 05f-abi.sh 06-hygiene.sh s07-08-docs.py 09-sessions.sh 10-history.sh 11-hooks.sh 12-modular.sh 13-assets.sh 14-layout.sh 15-timeline.sh s16-tasks-counts.py 17-shell-hygiene.sh 18-flashpkg-geometry.sh 19-slotattr-selftest.sh 20-rootfs-image.sh 21-write-precheck.sh 22-desktop-chain.py 23-out-manifest.sh 24-scripts-index.sh 25-out-status.sh 26-vbmeta-b-chain.sh 27-bootimg-cmdline.sh 28-soft-bl-selftest.sh 29-out-candidate-sha.sh 30-tasks-routing.py 31-reports-index.sh 32-userland-mirror.sh 33-reports-orphan.sh 34-apk-install.sh 35-sysroot-lock.sh 36-firmware-manifest.sh 37-board-dts-pure-upstream.sh 38-repo-boundaries.sh 39-mail-subscriptions.sh 40-style-calibration.sh 41-session-archive.sh s38-upstream-ledger.py 42-send-preflight.sh 43-desktop-baseline.py 44-payload-kconfig.py 45-user-display-leak.py 46-device-deployed.py 47-single-dm.py 48-cell-overrides.sh 49-serial-evidence.sh 50-pending-ledger.sh 51-close-txn.sh 52-host-queue.sh 53-device-job.sh 54-build-slot.sh 55-lane-scope.sh 56-plans-hygiene.sh 57-comm-monitor.sh 58-doc-sink.sh 59-mail-ledger.sh 60-no-send-claim.sh 61-firmware-swap.sh 62-tree-lease.sh 63-local-ledger.sh 64-human-ledger.sh 65-sessions-window.sh 66-promise-check.sh"
# 2026-11-29 加 36（P3 固件清单化）：设备 /lib/firmware 手工注入件台账双向门（versions/firmware-manifest.tsv ↔
#   设备只读 sha 对账，判定器 = scripts/firmware-audit.sh --check/--selftest；设备不可达 rc=77 诚实 SKIP 为 warn。
#   --check 需 ssh elden-root（~2 s，设备侧只读），只进全量档（fast 档保持纯 host）。详见子门头注释。
# 2026-11-28 加 33（doc-drift 审计 S7）：同一「reports/ 无孤儿」判据曾有两套实现、结论相反 ——
#   §8f（s07-08-docs.py）语料 = 全仓任意 md/sh/py/tsv（连 reports/README.md 这个机器全量目录都算
#   指针）⇒ 恒 [ok] 判别力≈0；专职门 reports-orphan-check.py 用角度层语料 + 反作弊 ⇒ 同时刻 rc=1。
#   现在真值只认 §33（FAIL 级），§8f 在措辞上降级为「粗筛」（判据本体未改、仍只 WARN）。
#   §33 实测 2.4 s（759 篇角度语料扫描）+ 0.04 s 自测 ⇒ 只进全量档（fast 总预算 6 s，加进来会恒响墙钟 WARN）。
# 2026-11-27 加 32（arch-audit A9/A10）：用户态镜像一致性门 + packaging verify.sh --offline 接线，只进全量档。
# 2026-11-26 加 31（架构审计 A17）：reports/README.md 生成索引过期门（694 篇的唯一查全入口，此前无门、实测漂 60 篇），--check 只读标题 ~1 s，只进全量档。
# 2026-11-20 加 25（arch-audit P1#6）：out/ 生命周期账本门（active/verified/superseded/pending ↔ 磁盘），全量 du 一遍 out/ ~2 s，只进全量档。
# 2026-11-21 加 26（TASKS §4 P1 AVB 债）：b 槽自签链门（顶层 key + chain boot:3 + 整链验签 + 翻字节反作弊），~1 s，只进全量档。
# 2026-11-21 加 27：S5 取证件链的 cmdline 改写器自检（合成镜像 4 正例 + 4 反例，~1 s，纳入 fast）。
# 2026-11-20 加 24（arch-audit P1#3 收尾件）：scripts/README.md 生成索引过期门，--check 全量重建 ~5 s，只进全量档。
#   （2026-11-27 改走 --check-struct 廉价结构指纹路径，判据不变，实测本门 ~1.5 s；详见子门头注释。）
# 2026-11-20 加 23（arch-audit P0#2）：out/ 大件/多镜像 ↔ 报告账本门，纯静态 ~1 s，纳入 fast。
# fast 档 = 旧版 --staged-fast 的语义（§7/§8/§9 + 其后的廉价段）**减去 §12**：
# 文档/索引提交与内核 .config 无关，那 3.2 s 是纯浪费；手改 .config 的拦截交给收尾轮全量 doctor。
# 2026-11-07 加 s16（PITFALLS #548）：TASKS §0 手写数字漂移门，只读两个文件 ~0.04 s，纳入 fast。
# 2026-11-14 加 15（M1）：INDEX §0 核对日期落后于最新会话证据 ⇒ WARN（时间序裁决的门，见 INDEX §2）。
# 2026-12-03 加 44（T101 事故固化）：payload 拷进树的 .c 「有没有人编译它」门（检测器 = scripts/payload-kconfig-coverage.py，
#   只查相对 base 新增件；无登记 ⇒ 编译期零报错、运行期面板 bridge 恒 -ENODEV ⇒ DSI 不 component_add ⇒ 整机无 card0，
#   两轮上机才定位）。**只进全量、不进 FAST**：它要 `git diff`/`git show` 扫 build/（gitignored、可再生）下的 payload 树，
#   成本随 payload 提交数增长，放 pre-commit 档等于让 commit 依赖一棵不在版本控制下的树。实测单跑墙钟 0.34 s
#   （A1 自测 0.05 + A2 真树 0.08 + A4 钉点 0.07 + 反作弊 0.15），远低于 FAST 剩余预算（总 6 s / 现 3.7 s）——
#   即「不进 FAST」的理由是**依赖形状**而非墙钟，实测与两态读数 = archive/20261219-reports-old/t101-payload-kconfig-gate-20261203.md。
#   无树机器上 A2/A4 走诚实 SKIP（warn，rc=0，口径同 §36/§43）；反作弊 16 条（含红→绿两态与接线副本）。
# 2026-12-04 加 46（用户要求「设备部署 = 进度最新且功能最全」）：在机内核 ↔ vk 账本 + 功能矩阵门
#   （判定本体 = scripts/check-device-deployed.py：一次只读 ssh 取全 12 项，落 out/device-deployed/<UTC>.json；
#   设备不可达 = 诚实 SKIP（warn，rc=0，口径同 §36/§43）。**只进全量、不进 FAST**（需要 ssh）。
#   反作弊 9 条（落后 vk / 缺 fastrpc / 缺音频 sink / SMR 越界 / video 计数 / vermagic / 模块树 / 离线 SKIP）。
#   判据表/真机读数 = archive/20261219-reports-old/device-deployed-gate-20261204.md。
# 2026-12-04 加 45（PITFALLS #833 事故固化）：「测试窗口弹到用户 `:0` 桌面」的机检门（全局规则 16 的机检化）。
#   A 层只读 /proc（现查 0.02–0.03 s）：`WAYLAND_DISPLAY=wayland-0` 或 `DISPLAY=:0` + 判决 provenance（env 指向项目路径 /
#   exe 在 ~/.local/atl-* / argv0 是本项目建窗二进制）；**「cwd 在仓库内」经实测降级为报表证据** —— pi 自己起的每条
#   bash/timeout/python3 都满足它，拿它判决会让 fast 档恒红（数字与复现 = archive/20261219-reports-old/gate-user-display-leak-20261204.md §3）。
#   B 层扫 scripts/**/*.sh|py + .pi/skills/**/SKILL.md + .pi/plans/**/*.md（564 文件，~0.85 s）：命令位的建窗二进制 /
#   `$VAR/bin/android-translation-layer` / 带路径的 *.apk，±3 行无 vscreen·env -u·unset·xvfb-run 即红；
#   设备侧件与注释/散文行按「非宿主会话 / 非命令行」计数抑制（不静默放过）。反作弊 17 条（B 红绿两态 + A 正/负/不可判 + 夹具零残留）。
#   纳入 FAST 的理由 = 纪律必须守到提交前档；代价 = 内联自测让整门 3.2–4.4 s（判定段本身 0.82 s、自测段 2.1 s），
#   重载时刻 fast 总墙钟会响「>6 s」的软 WARN（实测 5.60 s 那次即如此）。若判定预算优先：从 FAST= 去掉本 token 即可，
#   本门 C2 会自己 WARN 提醒，不会静默失守。判据表/标定/盲区 = archive/20261219-reports-old/gate-user-display-leak-20261204.md。
# 2026-12-02 加 43（T88/T89 基线固化）：forky 桌面栈基线不变量门（V1–V5 + mesa 钉值 + /usr/local 覆盖层）。
#   一次 ssh 只读取全（device-ctl ssh，LOCK_WAIT=900，实测 ~1 s）⇒ 只进全量档；设备离线 = 诚实 SKIP（warn，rc=0，
#   口径同 §36）。静态面带反作弊 8 连（含白名单过期自毁）；设计/实测/边界 = archive/20261219-reports-old/desktop-baseline-gate-20261202.md。
# 2026-11-29 加 35（T47 / 工具门禁债）：sysroot lock 一致门（pkgs↔lock↔debs；无 sysroot 时闭包核验与
#   .pc 抽检诚实 SKIP 为 warn，不判 FAIL；纯文本 + 夹具自检 ~0.1 s，纳入 fast）。详见子门头注释。
FAST="s07-08-docs.py 09-sessions.sh 10-history.sh 11-hooks.sh 13-assets.sh 14-layout.sh 15-timeline.sh s16-tasks-counts.py 17-shell-hygiene.sh 18-flashpkg-geometry.sh 19-slotattr-selftest.sh 21-write-precheck.sh 22-desktop-chain.py 23-out-manifest.sh 27-bootimg-cmdline.sh 28-soft-bl-selftest.sh 30-tasks-routing.py 34-apk-install.sh 35-sysroot-lock.sh 38-repo-boundaries.sh s38-upstream-ledger.py 39-mail-subscriptions.sh 40-style-calibration.sh 41-session-archive.sh 45-user-display-leak.py 50-pending-ledger.sh 51-close-txn.sh 52-host-queue.sh 53-device-job.sh 54-build-slot.sh 56-plans-hygiene.sh 58-doc-sink.sh 59-mail-ledger.sh 60-no-send-claim.sh 62-tree-lease.sh 63-local-ledger.sh 64-human-ledger.sh 65-sessions-window.sh 66-promise-check.sh"

PROFILE=full
ONLY=""
DOMAIN=""
_dom_list=0
JSON=0
while [ $# -gt 0 ]; do
  case "$1" in
    --staged-fast|--fast) PROFILE=fast ;;
    --full) PROFILE=full ;;
    --only) ONLY="${2:?--only 需要节号/文件名}"; shift ;;
    --only=*) ONLY="${1#--only=}" ;;
    --domain) DOMAIN="${2:?--domain 需要域名（见 --domains）}"; shift ;;
    --domain=*) DOMAIN="${1#--domain=}" ;;
    --domains) _dom_list=1 ;;
    --json) JSON=1 ;;
    --list)
      for s in $ALL; do
        case " $FAST " in *" $s "*) p="full+fast" ;; *) p="full" ;; esac
        printf '%-18s %s\n' "$s" "$p"
      done
      exit 0 ;;
    -h|--help) sed -n '2,69p' "$0"; exit 0 ;;   # 到「验收用环境变量」块结束（含 38–46 的档位登记）
    *) echo "check-doctor: 未知参数 $1（支持 --staged-fast / --only N / --list / --json）" >&2; exit 2 ;;
  esac
  shift
done

# --only：接受 `6` / `06` / `06-hygiene.sh` / `s07-08-docs.py` / 唯一子串
# ---- 按域局部检查（2026-12-12 用户指令：不强行扁平化，改成按域局部检查）----
# 域表 = versions/doctor-domains.tsv（domain<TAB>sections<TAB>purpose）；覆盖性与唯一性每次自校验。
_domain_names() { awk -F'\t' '!/^#/ && NF>=2 && $1!="" {printf "%s ", $1}' "$DOMAINS_FILE"; }
_domain_sections_raw() { awk -F'\t' -v d="$1" '!/^#/ && $1==d {print $2; exit}' "$DOMAINS_FILE"; }
_list_from() { # $1 = 候选门（空格分隔）⇒ 按 ALL 顺序输出交集
  local want="$1" out="" s
  for s in $ALL; do case " $want " in *" $s "*) out="$out $s" ;; esac; done
  printf '%s' "$out"
}
_list_intersect() { # $1 ∩ $2（都按词比较）
  local a="$1" b="$2" out="" s
  for s in $a; do case " $b " in *" $s "*) out="$out $s" ;; esac; done
  printf '%s' "$out"
}
_domain_validate() { # → "OK" 或 "BAD:<明细>"（① 门不在 ALL ② 门重复分域 ③ ALL 有门未分域）
  local out="" s d
  declare -A _seen=()
  while IFS=$'\t' read -r d secs; do
    [ -n "$d" ] || continue
    for s in $secs; do
      case " $ALL " in *" $s "*) ;; *) out="$out $d:$s(不在 ALL)" ; continue ;; esac
      if [ -n "${_seen[$s]:-}" ]; then out="$out $s(重复:${_seen[$s]}+$d)"; else _seen[$s]="$d"; fi
    done
  done < <(awk -F'\t' '!/^#/ && NF>=2 && $1!="" {print $1"\t"$2}' "$DOMAINS_FILE")
  for s in $ALL; do [ -n "${_seen[$s]:-}" ] || out="$out $s(未分域)"; done
  if [ -z "$out" ]; then echo OK; else echo "BAD:$out"; fi
}

if [ "$_dom_list" = 1 ]; then
  echo "== 域 ↔ 子门（versions/doctor-domains.tsv）=="
  while IFS=$'\t' read -r d secs purpose; do
    case "$d" in ''|'#'*) continue ;; esac
    n=$(printf '%s' "$secs" | wc -w)
    printf '  %-7s %2d 门  %s\n           %s\n' "$d" "$n" "$(printf '%s' "$secs" | cut -c1-110)" "$purpose"
  done < <(awk -F'\t' '!/^#/ && NF>=2 && $1!="" {print $1"\t"$2"\t"$3}' "$DOMAINS_FILE")
  exit 0
fi

if [ -n "$ONLY" ] && [ -n "$DOMAIN" ]; then
  echo "check-doctor: --only 与 --domain 互斥（局部检查用 --domain，单门调试用 --only）" >&2; exit 2
elif [ -n "$ONLY" ]; then
  SEL=""
  for s in $ALL; do
    case "$s" in
      "$ONLY"|"$ONLY".*|*"$ONLY"*) SEL="$s"; break ;;
    esac
  done
  [ -n "$SEL" ] || { echo "check-doctor: 没有匹配 '$ONLY' 的子门（用 --list）" >&2; exit 2; }
  LIST="$SEL"
elif [ -n "$DOMAIN" ]; then
  _secs=$(_domain_sections_raw "$DOMAIN")
  [ -n "$_secs" ] || { echo "check-doctor: 未知域 '$DOMAIN'（可用：$(_domain_names)；表 = versions/doctor-domains.tsv）" >&2; exit 2; }
  _want="$_secs"
  [ "$PROFILE" = fast ] && _want=$(_list_intersect "$_secs" "$FAST")
  LIST=$(_list_from "$_want")
  [ -n "$LIST" ] || { echo "check-doctor: 域 '$DOMAIN' 在 --fast 档没有门（去掉 --fast 或换域）" >&2; exit 2; }
elif [ "$PROFILE" = fast ]; then
  LIST="$FAST"
else
  LIST="$ALL"
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/doctor.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

if [ "$JSON" != 1 ]; then
  if [ "$PROFILE" = fast ] && [ -z "$ONLY" ]; then
    echo "== elden check-doctor (--staged-fast: 纯文本档，跳过 §4/§5/§5d/§5e/§5f/§6/§12/§33) — $ROOT =="
  else
    echo "== elden check-doctor — $ROOT =="
  fi
fi

# ---- 并发调度：子门互不共享状态（§5 只读镜像 / §6+§7/8 只读文本 / §12 只在 mktemp 里跑
#      olddefconfig / §5f 只读 vmlinux），因此可全部同时起。输出各自落盘后按固定顺序拼接，
#      所以并发不会打乱报告顺序，也不会让某一段的输出插进另一段。
# 2026-11-27 加墙钟观测（30 子门后 full 已拖到 24 s，文档还写 1.4 s ⇒ 静默回归 18 倍无人知）：
#   逐子门计时（后台启动前取 t0、wait 后取 t1），① `== <子门> ==` 行尾追加秒数（人读）；
#   ② 汇总行加总墙钟；③ --json 加 "secs"/{…} 与 "total"；④ 软预算 WARN（只 WARN 不 FAIL）。
#   预算口径（2026-11-27 父进程复核后校正）：分**单子门**与**总墙钟**两道 —— 两种静默回归
#   形态不同：①单门自发膨胀（历史实例 §24 2 s → 23 s）；②总墙钟被新子门拖走（30 子门时期
#   full 24 s）而每门都看着正常。单门预算取「该门正常浮动上限」而不是「健康值」：§05-vk
#   （vk 镜像扫描）11–12 s、§05f（pahole 核 vmlinux）14–15 s 是常驻重件，写 10 s 会让每次
#   full 都喊 WARN（恒响的告警等于没告警，正是本轮要拆的「过防御」形态）。
# 2026-12-02 加 38–42（lane A：把 2026-12-01 的六条新要求从「一次性产物」接成门）：
#   背景 = 那六条要求当天落成脚本/台账，但除 37 外一个都没接进 doctor（grep 0 命中）⇒ 不跑就漂。
#   实测单跑墙钟（本轮现测）：38 0.70 s / 39 0.18 s / 40 0.13 s / 41 0.15 s / 42 0.07 s。
#   FAST 预算 = 总 6 s（现基线 3.0 s）：并发调度下这几门只占各自的时间，固把 38–41 纳入 fast
#   （各自 ≤0.7 s 且都有反作弊）；42 只进全量档 —— 它守投递链，而一旦 FORCE=1 跑全量 --self-test
#   就要 18 s（会让 full 档每次多两条恒响的单门墙钟 WARN）。逐门反作弊口径写在各子门头注释。
#   未接线项（本期做不了的，缺口登记在 archive/20261219-reports-old/gate-matrix-refresh-20261202.md）：
#   mailctl / patch-claim-check 不在本 lane 文件面内。
#   判定契约不变：判据仍只看子门输出的 [ok]/[FAIL]/[warn] 行。
declare -A START_NS SECS_MS
T_ALL0=$(date +%s%N)
pids=""
for s in $LIST; do
  f="$SELFDIR/doctor/$s"
  out="$TMP/$s.out"
  if [ ! -f "$f" ]; then
    printf '\n== %s ==\n  [FAIL] 子门脚本缺失: %s\n' "$s" "$f" > "$out"
    SECS_MS[$s]=0
    continue
  fi
  # 2026-12-08：模式位闸。59/60 曾以 100644 入库 ⇒ `timeout "$f"` 报 Permission denied、
  # 段内只有两行 timeout 错误，调度器只对「空文件」报子门无输出 ⇒ 两门**从未执行却计绿**。
  # 现在非可执行一律 FAIL（大声红），不再依赖 stdout 是否为空
  if [ ! -x "$f" ]; then
    printf '\n== %s ==\n  [FAIL] 子门脚本不可执行（模式位缺 +x，本段未运行）: %s\n' "$s" "$f" > "$out"
    SECS_MS[$s]=0
    continue
  fi
  START_NS[$s]=$(date +%s%N)
  # 结束时刻由子门自己的后台子 shell 落盘（不能用「wait 返回后取 now」：先 wait 完长件后，
  # 早退件的 wait 立即返回，那样量出来的是「轮到它的时间」而不是它自己的耗时，实测全被拖成总墙钟）
  ( cd "$ROOT" && { timeout "$SEC_TIMEOUT" "$f"; date +%s%N > "$TMP/$s.end"; } ) > "$out" 2>&1 &
  pids="$pids $!|$s"
done
for p in $pids; do
  wait "${p%|*}"
  s="${p#*|}"
  if [ -s "$TMP/$s.end" ]; then
    SECS_MS[$s]=$(( ($(cat "$TMP/$s.end") - ${START_NS[$s]}) / 1000000 ))
  else
    SECS_MS[$s]=$(( ($(date +%s%N) - ${START_NS[$s]}) / 1000000 ))   # 被 SIGKILL 等异常：退化近似
  fi
done
TOTAL_MS=$(( ($(date +%s%N) - T_ALL0) / 1000000 ))
case "$PROFILE" in
  fast) THR_MS=5000;  TOT_MS=6000 ;;    # fast：单门 5 s（§27/§28 现 0.3–4.4 s）、总 6 s（现 3.0–4.6 s）
  *)    THR_MS=16000; TOT_MS=20000 ;;   # full：单门 16 s（§05f/§05-vk 常驻 11–15 s）、总 20 s（现 11–15 s）
esac
THR_S=$((THR_MS / 1000)); TOT_S=$((TOT_MS / 1000))

# ---- 按固定顺序输出 + 统计 ----
fail=0
warn=0

# ---- WARN 台账自校验（先于段输出：台账坏了就是判据失效，必须大声红）----
WARNREG_ACTIVE=0
WARNREG_OUT="$TMP/warnreg.out"
WARNREG_HITS="$TMP/warnreg.hits"
: > "$WARNREG_OUT"
: > "$WARNREG_HITS"
export WARNREG_HITS
if [ -f "$WARNREG_HELPER" ] && [ -f "$WARNREG" ] && command -v python3 >/dev/null 2>&1; then
  WARNREG_ACTIVE=1
  if ! ( cd "$ROOT" && timeout 60 python3 "$WARNREG_HELPER" --validate --register "$WARNREG" --known "$ALL" ) >> "$WARNREG_OUT" 2>&1; then
    printf '  [FAIL] WARN 台账自校验非零（见上一行；修 scripts/doctor-warn-register.py 或 versions/doctor-warn-register.tsv 再跑）\n' >> "$WARNREG_OUT"
  fi
fi
for s in $LIST; do
  out="$TMP/$s.out"
  if [ ! -s "$out" ]; then
    printf '\n== %s ==\n  [warn] 子门无输出（超时 %ss 或异常退出？单独跑一次看）\n' "$s" "$SEC_TIMEOUT" > "$out"
  fi
  ms="${SECS_MS[$s]:-0}"
  # 软阈值：只 WARN 不 FAIL（防「下次再静默回归 18 倍」；计入口径与子门自身的 [warn] 相同）
  if [ "$ms" -gt "$THR_MS" ]; then
    printf '  [warn] 子门墙钟 %d.%03ds > 单门预算 %ds（只提醒不拦截；历史实例：§24 2 s → 23 s）\n' \
      "$((ms / 1000))" "$((ms % 1000))" "$THR_S" >> "$out"
  fi
  if [ "$JSON" != 1 ]; then
    secs=$(printf '%d.%03d' "$((ms / 1000))" "$((ms % 1000))")
    # 段头行尾追加秒数（兼容 `== … ==` 与 `== …==` 两种标题尾；判据行不动）
    sed -i "0,/^== /s/^== \(.*[^ ]\) *==$/== \1 ==（${secs}s）/" "$out"
  fi
  # ---- WARN 台账降级（放在墙钟追加之后：墙钟 warn 也要能被 `*` 段登记）----
  if [ "$WARNREG_ACTIVE" = 1 ]; then
    if ( cd "$ROOT" && timeout 60 python3 "$WARNREG_HELPER" --section "$s" --register "$WARNREG" --stdin-file "$out" ) > "$out.reg" 2>/dev/null; then
      mv -f "$out.reg" "$out"
    else
      rm -f "$out.reg"
      printf '  [warn] WARN 台账处理器失败（%s 未被降级；单独跑一次看）\n' "$s" >> "$out"
    fi
  fi
  cat "$out"
  fail=$((fail + $(grep -c '^  \[FAIL\]' "$out")))
  warn=$((warn + $(grep -c '^  \[warn\]' "$out")))
done

# ---- 域表自校验（按域局部检查的判据完整性；坏表 ⇒ FAIL）----
if [ -f "$DOMAINS_FILE" ] && [ -f "$DOMAINS_FILE" ]; then
  _dv=$(_domain_validate)
  case "$_dv" in
    OK) printf '\n== 域表（versions/doctor-domains.tsv）==\n  [ok]   域表覆盖全部 %d 门且每门恰好一域（--domain 可用）\n' "$(printf '%s' "$ALL" | wc -w)" ;;
    *)  printf '\n== 域表（versions/doctor-domains.tsv）==\n  [FAIL] 域表不合法：%s\n' "${_dv#BAD:}"; fail=$((fail + 1)) ;;
  esac
else
  printf '\n== 域表（versions/doctor-domains.tsv）==\n  [warn] 缺域表 ⇒ --domain 不可用（局部检查退化）\n'
  warn=$((warn + 1))
fi

# ---- WARN 台账段（固定放在所有子门之后）----
if [ "$WARNREG_ACTIVE" = 1 ]; then
  # 反假绿：登记行必须真的命中本轮 warn 行（否则是僵尸台账，不是豁免）
  _full_flag=""
  [ "$LIST" = "$ALL" ] && _full_flag="--require-full"
  ( cd "$ROOT" && timeout 60 python3 "$WARNREG_HELPER" --summary --register "$WARNREG" --hits "$WARNREG_HITS" $_full_flag ) >> "$WARNREG_OUT" 2>&1 || true
  # 反作弊：台账处理器自身三态（未登记仍 warn / 已登记未过期降 ok / 已过期退回 warn / 坏台账四连）
  if _st=$( cd "$ROOT" && timeout 60 python3 "$WARNREG_HELPER" --selftest 2>&1 ); then
    printf '  [ok]   反作弊自检：%s\n' "$_st" >> "$WARNREG_OUT"
  else
    printf '  [FAIL] 台账处理器反作弊自检失败（%s ⇒ warn 降级不可信，台账在静默吞 warn）\n' "$(printf '%s' "$_st" | head -2 | tr '\n' ' ')" >> "$WARNREG_OUT"
  fi
fi
if [ -s "$WARNREG_OUT" ]; then
  printf '\n== WARN 台账（versions/doctor-warn-register.tsv）==\n'
  cat "$WARNREG_OUT"
  fail=$((fail + $(grep -c '^  \[FAIL\]' "$WARNREG_OUT")))
  warn=$((warn + $(grep -c '^  \[warn\]' "$WARNREG_OUT")))
fi

if [ "$JSON" = 1 ]; then
  secs=""
  json_secs=""
  for s in $LIST; do
    secs="$secs${secs:+,}\"$s\""
    ms="${SECS_MS[$s]:-0}"
    json_secs="$json_secs${json_secs:+,}\"$s\":$(printf '%d.%03d' "$((ms / 1000))" "$((ms % 1000))")"
  done
  printf '{"fail":%d,"warn":%d,"profile":"%s","total":%s,"secs":{%s},"sections":[%s]}\n' \
    "$fail" "$warn" "$PROFILE" \
    "$(printf '%d.%03d' "$((TOTAL_MS / 1000))" "$((TOTAL_MS % 1000))")" \
    "$json_secs" "$secs"
else
  echo
  if [ "$TOTAL_MS" -gt "$TOT_MS" ]; then
    printf '  [warn] 总墙钟 %d.%03ds > 总预算 %ds（只提醒不拦截；历史实例：30 子门时期 24 s 无人知）\n' \
      "$((TOTAL_MS / 1000))" "$((TOTAL_MS % 1000))" "$TOT_S"
    warn=$((warn + 1))
  fi
  echo "== 汇总: FAIL=$fail  WARN=$warn  墙钟=$(printf '%d.%03d' "$((TOTAL_MS / 1000))" "$((TOTAL_MS % 1000))")s（预算：单门 ${THR_S}s / 总 ${TOT_S}s，只 WARN） =="
  for s in $LIST; do   # 逐子门秒数（固定顺序；段头没接上秒数的（如一体多节件）在这里兜底可见）
    ms="${SECS_MS[$s]:-0}"
    printf '  %s %d.%03ds\n' "$s" "$((ms / 1000))" "$((ms % 1000))"
  done
fi
[ "$fail" -eq 0 ] && exit 0 || exit 1
