// 第二十八轮 7 lane 派发：a/b/c/d 主机并行；e→f→g 设备 lane 串行
const PLAN = "/home/xuqianhui/y700-elden/.pi/plans/2026-12-06-第二十八轮-精简与通信核查-ATL-droidloom-limbus-自动化验收/PLAN.md";
const GATE = "/home/xuqianhui/y700-elden/.pi/plans/2026-12-06-第二十八轮-精简与通信核查-ATL-droidloom-limbus-自动化验收/gate.sh";
const LANES = "/home/xuqianhui/y700-elden/.pi/plans/2026-12-06-第二十八轮-精简与通信核查-ATL-droidloom-limbus-自动化验收/lanes";
const MODEL = "custom.ustc-pool/ustc-dsf";

const COMMON = [
  "仓 = /home/xuqianhui/y700-elden（唯一工作目录，不要换 cwd）。",
  "开工先读：" + PLAN + " 与 " + GATE + "；gate 就是验收，收工必须 `bash " + GATE + " --lane <你的 lane>` rc=0（红了就修到绿，不许改 gate 迁就）。",
  "硬禁区：① 不得发任何邮件（不跑 SEND.sh --send / send-approval / mailctl 发信 / SMTP 探针）；② 不写 TASKS/README.md、TASKS/NEXT.md、TASKS/GAPS.md、TASKS/UPSTREAM.md、INDEX.md、PITFALLS/*、DEVICE/*、RESOURCES/*（父代理收口同步）；③ 不 git commit、不 git gc/prune；④ 不在用户 :0 建窗。",
  "纪律：外部命令一律套 `timeout -k`；构建先 `build-slot take <项目>:<任务> --jobs N` 收工 `drop`；大内存先 `mem-slot take`/`drop`；adb/fastboot 一律 `-s <serial>`；设备侧脚本只写 POSIX sh、整文件 scp 到 /tmp 再 sh。",
  "交付：报告与原始读数按 gate 检查的路径落盘；另写 " + LANES + "/<lane>.md（≤40 行：命令、原始读数、判据、回滚）。",
  "汇报只给：gate rc + 3–8 个数字 + 产物路径。遇到需要人做物理动作、外发、改 SSOT、或超出 PLAN 授权的写入，停下写清原因。"
].join("\n");

const a = COMMON + "\n\n" + [
  "你是 lane a = 仓库精简（主机，唯一写者）。",
  "起点（先读）：.pi/plans/2026-12-02-仓库精简清单.md 的 §0/§5（A/B/C 分类）、.pi/plans/lean-audit-20261203.md 的 A–E 表。",
  "目标：**真实回收 ≥400 MB 磁盘**（df 前后差值，不是「预计」），且零入库文件删除、零文档断链。",
  "可做（按性价比挑，至少凑够 400 MB）：① out/ 内 sha256 相同的重复大件做硬链接去重（`hardlink` 或手动 ln+rm，只动 .gitignore 的未跟踪件，保留每个版本账至少一条路径）；② reports/artifacts 老件 zstd --rm（保留 .sha256 与还原命令）；③ 已冻结的 .pi/sessions 旧 jsonl 归档压缩（**不要**删当前会话/最近 3 天）；④ PITFALLS/README.md 那条 `%20` 死链修真名（改前先 `ls PITFALLS/sessions | grep 632` 取真名）；⑤ TASKS/sessions 孤儿名单落盘（只出名单，不搬）。",
  "禁止：C 类（backup/official-rom-*、在机件、上游在飞、用户裁决保留）一律不碰；不删 git 跟踪文件；不 `rm -rf` 目录；不动 backup/ 里的原厂证据；不用 out-archive.py 处理非 out/*.img 的东西。",
  "产物：out/repo-slim-r28-20261206/reclaim.tsv，列 = path<TAB>bytes<TAB>action<TAB>evidence（evidence 写还原命令或归档路径，必须是可执行的）；报告 reports/repo-slim-r28-20261206.md 必须含：开工/收工两次 `df -h .` 原文、回收合计 MB（与 reclaim.tsv 一致）、每类动作的风险与回退、以及「未做项 + 原因」（C 类只列一行汇总）。",
  "验收：`bash " + GATE + " --lane a` rc=0；另外自己跑 `git status --porcelain` 确认没有跟踪文件被删/改（除 versions/*.tsv 与报告外应为空）。"
].join("\n");

const b = COMMON + "\n\n" + [
  "你是 lane b = 邮件频率与收件人防重核查（主机，只读 + 只加工具，零外发）。",
  "起点（先读）：scripts/send-rate.py 顶部 docstring（频率三键口径）、versions/send-log.tsv（43 行）、out/mail-20261209/README.md 与 ping-01..04、scripts/mail-draft-check.py docstring、reports/mail-round-20261206.md。",
  "频率面：跑 `scripts/send-rate.py --self-test`、`--stats --days 7`（输出存 out/mail-audit-20261206/rate/stats.tsv）、`--backfill`（默认 dry-run；只报告不写）。对账：扫 patches/upstream/*/logs/sent-*.txt 与 out/mail-*/SENT.md，凡是「真发过但 send-log.tsv 没有」的用 `--record` 补记（写版本账是授权动作），把对账口径与条数写进 out/mail-audit-20261206/rate/reconcile.tsv（列：series<TAB>evidence<TAB>in_log<TAB>action）。",
  "防重面：**新建** scripts/mail-rcpt-dedup.py（可执行、纯离线、纯静态）：`--check <草稿或 SEND.sh…>` 解析 RFC 822 折行后判 ①To∩Cc ②同址大小写/显示名归一后重复 ③同收件人域同日重复（需从 Date 或 --date 取日；无 Date 时给 SKIP）④列表 vs 个人域分开；退出码 0=绿/1=红/2=用法错；必须带 `--self-test`（≥6 断言，含「交集必须红」「折行地址必须被看见」两条 NEG）。",
  "产物：out/mail-audit-20261206/rate/{stats.tsv,reconcile.tsv,dedup.tsv}、报告 reports/mail-rate-rcpt-audit-20261206.md（必须含「零外发」声明 + 4 封草稿逐封 To/Cc 计数 + 所有红项逐条解释）。",
  "验收：`bash " + GATE + " --lane b` rc=0；不许改草稿内容，不许联网。"
].join("\n");

const c = COMMON + "\n\n" + [
  "你是 lane c = 邮件投递目标复核（主机，严格只读：不改草稿、不改 SEND.sh）。",
  "对象：out/mail-20261209/ping-01..04 四封（A2 battmgr / P3 gamma LUT / camss v2 / dwc3 v17）+ 在飞系列 patches/upstream/*/SEND.sh（只核对目标面，不碰正文）。",
  "动作：每封信逐地址回答「为什么是它」：个人地址 → 内核树 MAINTAINERS 的 `file:line`（无本地内核树时用 `git ls-remote` 取不到就用 lore/上游 MAINTAINERS 副本，必须写清来源与取证命令）；列表地址 → 该子系统标准列表（linux-arm-msm / devicetree / linux-kernel / dri-devel / linux-sound / linux-bluetooth 等）与补丁子系统匹配；系列基线 → BASELINE.tsv 的 tree_ref。三类错配必须逐项计数：错配 / 缺收件人 / 多发列表。",
  "产物：out/mail-audit-20261206/targets/targets.tsv（列：series<TAB>addr<TAB>role(To|Cc|list)<TAB>source<TAB>verdict），≥4 系列 × 每系列 ≥3 行；报告 reports/mail-target-review-20261206.md 含：逐封目标表、MAINTAINERS 证据行（≥5 处）、列表地址集合、三类错配计数（0 或逐条红 + 修正建议）。",
  "注意：这是**免外发**复核 —— 不跑 mail-rcpt-check.py 的 SMTP 探针、不发信；发现问题只写报告由父代理裁。",
  "验收：`bash " + GATE + " --lane c` rc=0。"
].join("\n");

const d = COMMON + "\n\n" + [
  "你是 lane d = ATL 第二处真墙（GLES / SurfaceView，主机 GUI 虚拟屏）。",
  "起点（先读）：TASKS/next/T105.md §5（P1 三处真墙现态）、TASKS/next/T107.md 文末（音频面已收口）、reports/atl-native-wrap-20261205.md、reports/atl-opensles-real-r27-20261206.md、scripts/atl-sandbox-matrix.sh / atl-sandbox.sh / atl-run.sh / atl-audio-probe.sh 的 --help 与自检。",
  "目标：把 gles3jni / sample_sdl2_app 的 `3-native gl` 变成可判决 —— 要么推进到 `5-window ran_ok`，要么给 `ROOTCAUSE: <文件:行> <一句机制>` + 原始错误日志 out/atl-r28-20261206/gles-diag.txt（不许只写「GL 不行」）。先重跑矩阵拿到当前基线，再做最小诊断（EGL surface / GLES 版本 / SurfaceView 生命周期 / wlroots 后端）。",
  "纪律：一律 `vscreen exec <profile>`（可用 `vscreen list`；禁 :0，PITFALLS #833）；~/.local/atl-* 前缀只读，补丁/自编走 patches-userland/atl-* 与 out/atl-r28-20261206/；自编先 build-slot take y700-elden:atl-r28。",
  "产物：out/atl-r28-20261206/summary.tsv（列：apk<TAB>stage<TAB>verdict<TAB>note，≥6 行）、gles-diag.txt（若未跨过）、报告 reports/atl-gles-r28-20261206.md（必须记录 :0 隔离与至少一次 A/B 或阴性对照）。",
  "验收：`bash " + GATE + " --lane d` rc=0；无回归 = demo_app 与 sample_sdl2_app 仍 ran_ok、ndk_sample_endless_tunnel 不退化。"
].join("\n");

const e = COMMON + "\n\n" + [
  "你是 lane e = limbus 反作弊单变量矩阵（设备，只读优先；设备 lane 第一棒，后接 f、g）。",
  "起点（先读）：TASKS/next/T57.md 最后两节（R0/R1 否证 + ro.product.name 单键阴性）、reports/limbus-single-key-20261205.md（实验步骤/前置门/回滚口径）、archive/20261219-reports-old/t57-r1-mounts-20261130.md。",
  "设备：本机平板在线（Linux）ssh root@192.168.7.1；cell adb 串 = 10.177.0.2:5555（先 `scripts/device-ctl who` + `adb devices` 确认，所有 adb 一律 -s）。整笔持 `scripts/device-lock.sh -w 300` 或 `scripts/device-job.sh`。",
  "本轮动作：从剩余单键矩阵里挑**下一条**（建议 `ro.build.flavor` 或 `ro.product.device`；fingerprint 前两段有 init 自动派生混淆，若选它须在报告里写清如何隔离）。流程：前置门 `resolve-activity` 能解析 limbus launcher → 只改一个键（补丁出件到 patches-userland/droidloom-single-key-<key>-20261206/，附 ROLLBACK 与改前 sha）→ 重启 cell → `.hkr` 三判据（Root_Detection / ErrCode 20059 / 存活秒数 + Kill Process 计数）→ **逐字节回滚并复验 cell `Android is ready`**。",
  "若某键无法在不破坏 PM 的前提下单改：不要硬来，转为只读取证（kprobe/sched trace 继续收窄），给「下一条该测什么 + 为什么」的判决，同样算完成。",
  "纪律：不写 /system、不 pm clear、不重装 image、不改宿主内核；tracefs 用完写 `TRACE_CLEANED`；宿主上正在跑的 LimbusCompany 与 Steam 不要碰。",
  "产物：out/limbus-r28-20261206/matrix.tsv（列：channel<TAB>decision<TAB>evidence，≥5 行，含本轮与历史通道）、≥3 件原始证据文件、报告 reports/limbus-singlekey-r28-20261206.md（含 TRACE_CLEANED、基线回读、回滚 sha 对照）。",
  "验收：`bash " + GATE + " --lane e` rc=0。时间盒 ≈90 分钟；做不完就交只读判决 + 证据（gate 仍须绿）。"
].join("\n");

const f = COMMON + "\n\n" + [
  "你是 lane f = droidloom 代次排障（主机分析 + 设备；设备 lane 第二棒）。",
  "起点（先读）：TASKS/next/T104.md、archive/20261219-reports-old/droidloom-58-device-20261204.md（三档全挂 + 五步计划）、archive/20261219-reports-old/droidloom-7479-device-20261204.md、scripts/droidloom-{55,57,58,59,61}-upgrade.sh 与 scripts/droidloom-58-vendor-only.sh 的头部说明。",
  "先做主机侧差分（不许先上机乱试）：55 正常 vs 57/58/59/61 的 runtime / base / image 三面逐项对照（版本号、ABI/GLIBC、property 默认值、init 顺序、framework 就绪信号），产出一张「哪一面是唯一变量」的可判决表。",
  "再上机最小变量（每次只改一个维度）：① 官方-only 件；② 只换 runtime、保留 55 vendor/image；③ 非阻塞 ready 判据（journal/adb 独立信号，不用会阻塞 250 s 的 `droidloomctl status` 单次调用）。判据 = `Android is ready` + `adb -s 10.177.0.2:5555 get-state` = device；失败必须走官方脚本自动回滚 55，并复验 55 健康。",
  "设备：ssh root@192.168.7.1；整笔持 scripts/device-lock.sh -w 300；不 pm clear、不写账号、不改 boot/槽位、不解锁桌面。",
  "产物：out/droidloom-r28-20261206/generations.tsv（列：gen<TAB>runtime<TAB>base<TAB>verdict<TAB>evidence，≥3 行）、报告 reports/droidloom-generation-r28-20261206.md（含回滚记录、`droidloomctl status`/`--failed` 回读、若未就绪必须 `ROOTCAUSE:` + 判据工具缺陷修正）。",
  "验收：`bash " + GATE + " --lane f` rc=0；设备收尾必须是 55 健康（`Android is ready`、`--failed`=0）。时间盒 ≈90 分钟。"
].join("\n");

const g = COMMON + "\n\n" + [
  "你是 lane g = 自动化验收（触屏/音频/输入法）建立与补完（设备 lane 第三棒 + 主机）。",
  "起点（先读）：PITFALLS #849（device-ctl tap 坐标系错）、scripts/device-ctl 的 tap/type/unlock 与 scripts/device-ctl-selftest.sh、scripts/device-regression.sh --quick、scripts/audio-path-verdict.sh、scripts/atl-audio-probe.sh（NEG 口径）、TASKS/next/T80.md、reports/g1-38-osk-autoshow-relay-20261206.md。",
  "建立：**新建** scripts/acceptance-automation.sh：子命令 `touch|audio|ime|--all`，三态退出码 0=PASS/1=FAIL/2=SKIP 或用法错，**诚实 SKIP**（缺设备/锁屏时不许假绿），`--self-test` 必须离线可跑且含 NEG（例如故意传坏参数/空读数必须红）。",
  "补完三条：① 触屏 = 修 device-ctl tap 坐标轴（PITFALLS #849），加「点靶子开 / 点空白不开」阳性+阴性对照，判据可重复两次一致；② 音频 = 复用「听见三段」判据，有声档 RMS 超阈、静音档低于阈（NEG 必红），在设备上用 parec 取原始读数；③ 输入法 = 复用 G1-38 协议读数（客户端 `zwp_text_input_v3.enable()` / IM 侧 `activate()` / `SetVisible`），自动弹出链至少给两条原始行或明确断点。",
  "设备纪律：ssh root@192.168.7.1 + `adb -s 10.177.0.2:5555`；整笔持 device-lock。若桌面锁屏，允许 `systemctl restart greetd` + `scripts/device-ctl key space` 解锁（会重置 droidloom 会话，本 lane 在 f 之后所以可接受），收工复原 `idle-delay 300` / `lock-enabled true` / `ignore-hw-keyboards true` / OSK unit active、`systemctl --failed` 空；不改 boot/槽位、不 pm clear、不写账号。",
  "产物：out/acceptance-r28-20261206/run.tsv（列：case<TAB>verdict<TAB>reading<TAB>evidence，≥3 行且无 FAIL）、原始读数文件、报告 reports/acceptance-automation-r28-20261206.md（含复原读数与阴性对照）。",
  "验收：`bash " + GATE + " --lane g` rc=0；`scripts/device-regression.sh --quick` 无回归。时间盒 ≈100 分钟。"
].join("\n");

const board = await runs.lanes([
  { key: "repo-slim", stages: [{ key: "a", label: "仓库精简实测回收", agent: "worker", model: MODEL, task: a }] },
  { key: "mail-rate", stages: [{ key: "b", label: "邮件频率与收件人防重核查", agent: "worker", model: MODEL, task: b }] },
  { key: "mail-target", stages: [{ key: "c", label: "邮件投递目标复核", agent: "worker", model: MODEL, task: c }] },
  { key: "atl", stages: [{ key: "d", label: "ATL GLES 真墙判据", agent: "worker", model: MODEL, task: d }] },
  {
    key: "device",
    stages: [
      { key: "e", label: "limbus 反作弊单变量矩阵", agent: "worker", model: MODEL, task: e },
      { key: "f", label: "droidloom 代次排障", agent: "worker", model: MODEL, task: f },
      { key: "g", label: "自动化验收触屏音频输入法", agent: "worker", model: MODEL, task: g }
    ]
  }
]);

return board.map((lane) => ({
  key: lane.key,
  state: lane.state,
  failedStage: lane.failedStage,
  stages: lane.stages.map((stage) => ({
    key: stage.key,
    state: stage.state,
    ok: stage.ok,
    runId: stage.runId,
    verdict: stage.verdict
  }))
}));
