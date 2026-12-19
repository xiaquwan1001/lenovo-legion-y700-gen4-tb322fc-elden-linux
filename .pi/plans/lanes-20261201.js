// 2026-12-01 仓库整理与重构 — 六 lane 并行派发
// 用法：subagent({ workflow: "./.pi/plans/lanes-20261201.js", args: { repo: "/home/xuqianhui/y700-elden" } })
const REPO = (args && args.repo) || "/home/xuqianhui/y700-elden";

const common = "\n\n通用纪律（所有 lane 共用）：\n" +
  "- 仓库 = " + REPO + "，全宿主侧，不做设备操作。\n" +
  "- 只写自己工单列出的文件；不改 scripts/README.md、AGENTS.md、.pi/AGENT-OPS.md、TASKS/README.md（父代理统一改）。\n" +
  "- 不 git commit；不跑 scripts/check-doctor.sh 全量门 / docs-health 全量（父代理串行跑）。\n" +
  "- 外部命令一律套 `timeout -k 5`；网络失败按「降级 + 如实记录」处理，不反复重试、不猜凭据。\n" +
  "- 中文汇报：数字结论先行，每个数字必须能指回一条命令或文件；最后给 Verify 命令的原始输出 + 交付路径。\n" +
  "- 单轮 wall ≤25 min；超时先落「半成品 + 明确待办」再收尾。\n";

const lanes = [
  {
    key: "L1-boundary",
    label: "测绘上游化子仓库边界",
    agent: "researcher",
    model: "custom.ustc-pool/ustc-glm",
    cwd: REPO,
    task:
"任务：把本项目所有「上游化」子仓库/子树的边界测绘清楚，产出唯一文档 + 机检台账。\n\n" +
"背景：仓库 " + REPO + "（TB322FC/elden 设备研究仓，主线 Linux 上游化）。顶层有多个内核树克隆与上游项目工作区：linux/、geekidos-linux/、Y700-elden-linux/、wt/linux-7.4-rc3、wt/linux-gs-7.4-rc3、wt/t84-rotation-suggest、wt/nt36536-20261201、wt/fastrpc-sensorspd-test、build/（含 replay-* / daily / m1-upstream 等）、external/（qcom-linux-sdm670-7.3、phoc-work、mesa-out、alpine-sysroot、ext-repos 等）、patches/upstream/（118 个系列目录）、patches-userland/。\n\n" +
"要做的事：\n" +
"1. 对每一棵树/每一个上游面实测取值：绝对路径、它是什么（上游 pristine / 下游 payload / 我方 fork / 一次性 worktree / 构建产物）、`git remote -v`、当前分支与 HEAD sha、是否与另一棵树同源（`git rev-parse --git-dir`、remote URL、HEAD sha；linux/ 与 geekidos-linux/ 同 HEAD 但可能是两个克隆，用 `du -sh` + `ls -ld .git` 判明）、被谁消费（`git grep -l <dir>` 在 patches/upstream/*/SENT.md、reports/、TASKS/UPSTREAM.md 的引用）、能否删除/归档。\n" +
"2. 产出 " + REPO + "/REPOS.md（根目录唯一入口，中文，≤200 行）：三节 =（a）内核补丁面：pristine 基线是哪棵树、下游 payload 在哪、patches/upstream 系列如何对应；（b）用户态上游面：phosh/phoc/stevia/gmobile/droidloom/iio-sensor-proxy 各自的源码树与 MR 落点；（c）研究/一次性面：worktree 与 external 的可弃性。每条给路径 + 判据命令 + 「谁可改/谁只读」。\n" +
"3. 产出 versions/repo-boundaries.tsv：TAB 分隔，表头 `path<TAB>kind<TAB>upstream_remote<TAB>branch<TAB>head<TAB>writable<TAB>evidence<TAB>note`，每路径一行（现查值，不猜）。\n" +
"4. 产出 scripts/repo-boundary-check.py：读该 TSV，逐行断言路径存在、HEAD 与表一致（`--update` 重写 head 列）、kind 合法；`--check` 默认只读；`--selftest` 含 ≥3 条阴性对照（不存在的路径 / head 故意改错 / kind 非法 ⇒ rc=1）。纯标准库。\n" +
"5. 报告 archive/20261219-reports-old/repo-boundary-map-20261201.md（中文，表格化，含现查命令与原始输出片段，≤150 行）。\n" +
"Verify（自己跑并贴原始输出）：`python3 scripts/repo-boundary-check.py --check`；`python3 scripts/repo-boundary-check.py --selftest`；`wc -l REPOS.md versions/repo-boundaries.tsv`。" + common
  },
  {
    key: "L2-mailctl",
    label: "统一读信与归档查询脚本",
    agent: "worker",
    model: "custom.ustc-pool/ustc-glm",
    cwd: REPO,
    task:
"任务：做一个稳定统一的读信/查归档脚本，替代「每次现写脚本」以及「被 lore 反爬卡住」。\n\n" +
"现状（先读，别重复造）：scripts/read-mail-outlook.sh（himalaya + `ortie token show -a microsoft-imap-smtp`，含 Outlook `Sent Items` alias 坑修正与 `--selftest` stub 注入）、scripts/lore-fetch-raw.py（复用 ~/.local/bin/lore-query.py 过 lore 的 Anubis PoW，cookie 缓存 /tmp/lore-cookies.txt）、scripts/mail-rcpt-check.py、scripts/mail-append-sent.py、.pi/skills/upstream-mail-ustc/SKILL.md、archive/20261219-reports-old/mail-channel-hardening-20261201.md。USTC 邮箱 = xiaqinghuan@mail.ustc.edu.cn（IMAP mail.ustc.edu.cn:993），历史上用 imaplib + keyring 取密码（无图形会话时 keyring 锁死 ⇒ 必须优雅失败并给下一步，绝不重试猜密码）。\n\n" +
"要做的事：\n" +
"1. 写 scripts/mailctl.py（纯 python3 标准库）子命令：\n" +
"   - inbox / unread / search / show / fetch 覆盖两个账号（`--account ustc|outlook`，默认 ustc），只读 BODY.PEEK（不得置 \\Seen）；Outlook 走 himalaya 包装（复用 read-mail-outlook.sh 的 alias 修正与 timeout），USTC 走 imaplib。\n" +
"   - `lore <list> <msgid...>` / `lore-search <query>`：委托 scripts/lore-fetch-raw.py 与 lore-query.py；失败自动逐级降级：lore raw → lore 页面 → patchwork API（https://patchwork.kernel.org/api/1.2/patches/?q=…）→ HyperKitty（mailman.alsa-project.org / lists.linaro.org）→ 明确打印「全部通道不可达，原因 X，下一步 Y」。退出码区分：0 命中 / 3 通道不可达 / 4 凭据不可用。\n" +
"   - `selftest`：stub 注入（假 IMAP、假 lore 响应、假 patchwork JSON）+ ≥6 条阴性对照（凭据缺失、Anubis 404、空结果、超时、Message-ID 带尖括号、列表别名错），全部不动真实账号。\n" +
"   - 统一 `--json` 输出。\n" +
"2. 凭据纪律：不得把任何密码/token 写入仓库或记忆文件；keyring 不可用时只打印诊断 + 提示（图形会话运行 or `ortie token show`），退出码 4。\n" +
"3. 更新 .pi/skills/upstream-mail-ustc/SKILL.md：加「统一入口 = scripts/mailctl.py」一节，列子命令、降级链、退出码表；旧的一次性脚本写法标为弃用。\n" +
"4. 报告 archive/20261219-reports-old/mailctl-20261201.md：设计取舍、Anubis/patchwork/HyperKitty 三通道现测结果（允许失败但如实记录）、selftest 输出。\n" +
"Verify：`python3 scripts/mailctl.py selftest`；一条真实 lore 查询（失败也贴）；`python3 -m py_compile scripts/mailctl.py`。" + common
  },
  {
    key: "L3-subcheck",
    label: "列表订阅确认机制",
    agent: "worker",
    model: "custom.ustc-pool/ustc-dsf",
    cwd: REPO,
    task:
"任务：为内核子系统邮件列表建立机器可判的订阅确认机制，避免「以为订阅了其实 nonmember hold」这类静默扣审（事故 = PITFALLS #815：alsa-devel 从未订阅却投了 9 封全被 hold）。\n\n" +
"先读：PITFALLS/README.md 的 #815/#814/#808 条目、archive/20261219-reports-old/mail-channel-hardening-20261201.md、archive/20261219-reports-old/mail-triage-20261201.md、scripts/mail-rcpt-check.py、scripts/send-preflight.sh、patches/upstream/SEND-TEMPLATE.sh、versions/mail-rcpt-blacklist.tsv、.pi/skills/upstream-mail-ustc/SKILL.md。\n\n" +
"要做的事：\n" +
"1. 只读摸清事实：本项目已投/待投的列表有哪些（grep patches/upstream/*/SENT.md 的 To/Cc + out/mail-*/SENT.md），对每个列表判机制类别：① lore 归档型（vger.kernel.org / lists.linux.dev / lists.infradead.org，判据 = 投递后 N 分钟内在 lore 出现自己的 MID）；② Mailman3/HyperKitty 型（alsa-devel@alsa-project.org、lists.linaro.org、lists.freedesktop.org）；③ 其它（GitHub/GitLab MR 评论）。\n" +
"2. 写 versions/mail-subscriptions.tsv：`list<TAB>kind<TAB>status<TAB>since<TAB>evidence<TAB>note`。status 只允许 confirmed|unconfirmed|unknown|not-needed；confirmed 必须有可复现证据串（Welcome 回执的箱/UID/时间、本人归档命中 URL、HyperKitty 会员页证据）。没证据写 unknown，不许猜。\n" +
"3. 写 scripts/mail-sub-check.py：`--list <addr>` / `--all` 给确认路径与动作；`--verify <addr>` 只读探测（lore 检索本人地址命中 / HyperKitty 只读搜索 / 不发信不登录）；`--preflight <series-dir>` 读该系列 SEND.sh 收件人，任一列表 status 非 confirmed/not-needed ⇒ rc=1 并打印「先订阅 + 拿 Welcome 回执」；`--selftest` stub 注入 + ≥8 条阴性对照（unknown 要拦、假 confirmed 缺 evidence 要拦、lore 命中但地址不是本人要拦、HyperKitty 空结果、网络不可达必须降级 unknown 而非 confirmed、TSV 列数错、status 非法、黑名单地址同命中）。判据硬线：确认只能来自回执/归档命中；网络不可达 ⇒ unknown 且 rc=5。\n" +
"4. 在 scripts/send-preflight.sh 加最小一段（10–15 行）：既有 G1–G5 之后加 G6「订阅状态」调用 mail-sub-check.py --preflight，失败即整体 rc=1 且不打印 PREFLIGHT_OK；不得重排既有门。\n" +
"5. 报告 archive/20261219-reports-old/mail-sub-check-20261201.md：列表清单与分类表、每个 unknown 的下一步动作（谁做、要什么回执）、selftest 原始输出。\n" +
"禁止：不真发订阅请求（只出动作清单）；不写凭据。\n" +
"Verify：`python3 scripts/mail-sub-check.py --selftest`；`python3 scripts/mail-sub-check.py --all`；`bash scripts/send-preflight.sh <任一 patches/upstream 系列目录> 2>&1 | tail -20`（失败也贴，证明 G6 生效）。" + common
  },
  {
    key: "L4-calibration",
    label: "评审批评抽检与风格校准",
    agent: "worker",
    model: "custom.ustc-pool/ustc-glm",
    cwd: REPO,
    task:
"任务：把「定期抽检 reviewer 对补丁的批评反馈 → 本地风格校准」做成可重复脚本 + 台账。\n\n" +
"先读：scripts/upstream-context-mining.py（已有 167 MR/273 note 语境提取）、scripts/msg-style-check.py、.pi/skills/upstream-kernel-style/SKILL.md、versions/send-calibration.tsv、INDEX.md §0 里 2026-12-01 两封拒信（Luca Weiss「completely bogus… different source tree」、Konrad Dybcio「slop」）、reports/ 里 upstream-style-* / review-* / out/mail-*/SENT.md。\n\n" +
"要做的事：\n" +
"1. 写 scripts/style-calibration.py 子命令：\n" +
"   - collect：从两类来源抽 review 意见：(a) lore 线程（复用 scripts/lore-fetch-raw.py / ~/.local/bin/lore-query.py，取我们发过的系列 MID 的 t.mbox.gz）；(b) 仓内已归档评审文本（reports/、out/mail-*、patches/upstream/*/SENT.md 的 reviewer 原文）。必须离线可跑：`--from-local` 只用仓内文本；联网失败降级不崩。\n" +
"   - classify：每条批评落固定分类（claim-bogus / wrong-tree / no-consumer / style-verbose / product-name-leak / duplicate-post / missing-tests / dt-binding / other），并抽「触发它的我方原文片段」。\n" +
"   - report：Markdown（Top N 高频问题 + 每条对应一条可机检规则或人工判据）。\n" +
"   - --selftest：内置 10 条 gold 样本（含正例与干扰句如 +1/acked-by/礼貌寒暄），断言分类正确率 100%；再含 3 条阴性对照（规则改坏 ⇒ rc=1）。\n" +
"2. 落台账 versions/style-calibration.tsv：`date<TAB>source<TAB>reviewer<TAB>category<TAB>my_snippet<TAB>rule<TAB>status`，从现有仓内证据回填 ≥6 条已发生批评（Luca bogus claims、Konrad slop、Venkat 重复投递、sashiko High/Medium、guidog keysym、stevia「别新建 file type」）。每行必须指回可核文件:行 或 MID。\n" +
"3. 在 .pi/skills/upstream-kernel-style/SKILL.md 加「定期抽检 cadence」一节：频率、命令、判据（新批评 24 h 内进台账；同 category 重复 ≥2 次必须升级成 msg-style-check.py 规则或技能硬线）。\n" +
"4. 报告 archive/20261219-reports-old/style-calibration-20261201.md：抽检结果、Top 类、对 msg-style-check.py 的建议（只提建议，不改它）。\n" +
"Verify：`python3 scripts/style-calibration.py --selftest`；`python3 scripts/style-calibration.py collect --from-local | head -20`；`wc -l versions/style-calibration.tsv`。" + common
  },
  {
    key: "L5-slim",
    label: "文档精简与旧会话压缩",
    agent: "worker",
    model: "custom.ustc-pool/ustc-dsf",
    cwd: REPO,
    task:
"任务：按既有清单执行文档精简（不是再出清单），并建立「旧对话 tag + 压缩」机制，防止旧会话被错误检索。\n\n" +
"唯一依据：.pi/plans/2026-12-01-文档精简候选清单.md（§1 = 8 条低风险高收益项，≈80 KB）与 .pi/plans/2026-11-29-仓库精简清单-b.md（风险线）。\n\n" +
"A. 文档精简（执行 §1 的 8 条）：形态一律 = 原文逐字搬到 archive/topics/ 或 TASKS/sessions/（新建文件，文件名按清单建议）+ 原位留一行指针；不做语义删改；不动表格行首 `|` 结构；INDEX.md:23（含 `核对日期：` 与「在机 vkNN」字面量）与 INDEX.md:314-315 规则行逐字保留。清单 §1 中涉及 TASKS/UPSTREAM.md:6 的那条跳过（该文件本轮由父代理/L6 处理）。做完必跑：`python3 scripts/reports-orphan-check.py --check`、`python3 scripts/reports-index.py --check`、`bash scripts/check-doc-assets.sh`、`bash scripts/check-progress-counts.sh --selftest`，必须 0 孤儿、计数仍 36/38 与 10/13。\n\n" +
"B. 旧对话 tag+压缩：现状 = ~/.pi/agent/sessions ≈2.5 GB 原始 jsonl；" + REPO + "/.pi/sessions ≈1 GB（481 个 .jsonl.gz 镜像）；SESSIONS/ 只有策展文档。写 scripts/session-archive.py：扫描 .pi/sessions/**/*.jsonl.gz，对超过 N 天（默认 14）的会话生成标签行（从首条 user 消息 + 末条 assistant 结论抽关键词，默认 --dry-run）→ 写 SESSIONS/ARCHIVE-INDEX.tsv（`date<TAB>session_id<TAB>tags<TAB>summary<TAB>bytes<TAB>path`）→ 由父代理裁定后 --apply 移动进 SESSIONS/archive/<yyyy-mm>/（决不 rm，mv + SHA256SUMS + 可逆 ROLLBACK.sh）。--selftest 含 ≥5 条阴性对照（空会话、损坏 gz、未来时间戳、标签重复、路径越界）。输出可压缩体量现测数字；~/.pi/agent/sessions 属 pi 自身目录，只出建议不擅动。\n\n" +
"C. superseded patch 目录：patches/upstream/ 现 118 个目录，含大量 -v9/-v17 历史代次。只做判定与 dry-run，产出迁移清单 + 每件引用检查（`git grep -l <dir>`），不实际 mv。清单落 .pi/plans/2026-12-01-patch-dir-archive-candidates.md。\n" +
"禁止：不删任何文件；不改 TASKS/UPSTREAM.md、AGENTS.md、.pi/AGENT-OPS.md。\n" +
"Verify：`python3 scripts/session-archive.py --selftest`；`python3 scripts/session-archive.py --dry-run | head -30`；A 段四条门命令原样输出；`git status --porcelain`。" + common
  },
  {
    key: "L6-gates",
    label: "门禁分级与台账漂移复验",
    agent: "worker",
    model: "custom.ustc-pool/ustc-glm",
    cwd: REPO,
    task:
"任务：① 把仓库门禁做成分级验收标准以缩短等待时间；② 把之前只出清单未执行的「待办台账漂移」审计落地并复验。\n\n" +
"先读：.pi/plans/2026-12-01-待办漂移清单.md（§1「必须改 9 条」= ② 的作业单）、.pi/plans/2026-11-29-台账漂移清单.md（重叠以前者为准）、scripts/check-doctor.sh 与 scripts/doctor/*.sh、TASKS/README.md §0、TASKS/NEXT.md、TASKS/next/T*.md。\n\n" +
"A. 漂移落地（按清单 §1 逐条改并复验）：9 条 = T81/T72/T29/T74/T79 五行状态、TASKS/UPSTREAM.md 的 M3-DTS 代次 v9→v10 与 M2 追加 v3 已投、TASKS/next/T69.md 去掉「未投递」、INDEX.md §0 的「核对日期」文字。注意：INDEX.md §0 沿革块由 L5 同时改，你只改「核对日期：…」那一处文字；若发现冲突就只出 patch 文本不要落盘，写进报告让父代理合。每条给「清单原句 → 新句 → 证据文件:行」。\n\n" +
"B. 门禁分级（核心交付）：写 scripts/gate-matrix.py，`--measure` 串行跑 `check-doctor.sh --only <N>` 逐项计时（每项 `timeout -k 5 300`），输出 TSV `N<TAB>name<TAB>cold_s<TAB>warm_s<TAB>tier<TAB>deps<TAB>note`；`--plan` 打印建议分档；`--selftest` 用假计时数据断言分档逻辑（阴性对照：超阈值仍判 FAST ⇒ rc=1）。不要重复跑全量门（跑单项，全量汇总由父代理做）；总时长 ≤15 min，超时跳过并诚实标 SKIP（不许估数）。\n" +
"产出 archive/20261219-reports-old/gate-acceptance-matrix-20261201.md：① 三档定义（FAST ≤30 s 日常必跑 / STANDARD ≤3 min 投递构建前 / FULL ≤15 min 收尾与投递前）+ 每档必须包含的检查项清单（按实测耗时排布）；② 「等待时间从哪来」量化：各档串行总时长 vs 可并行项（写明哪些只读可并行、哪些必须串行）；③ 三态语义与诚实 SKIP 规则（ok/fail/skip，skip 必须带原因与责任人）；④ 新增检查的接入流程（NN-*.sh 命名、ALL/FAST 档位登记、--selftest 要求）。\n" +
"若发现 check-doctor.sh 档位登记缺口（高频但慢的检查只在 ALL），只出建议不改本体。\n" +
"Verify：`python3 scripts/gate-matrix.py --selftest`；`python3 scripts/gate-matrix.py --plan`；改台账后 `bash scripts/check-progress-counts.sh --selftest` 与 `python3 scripts/doctor/30-tasks-routing.py`。" + common
  }
];

const results = await runs.all(lanes);
return results.map(function (r) {
  return {
    key: r.key,
    label: r.label,
    status: r.status,
    runId: r.runId,
    output: r.output
  };
});
