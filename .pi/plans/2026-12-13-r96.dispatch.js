// 第九十六轮（2026-12-13 r96）派发器 — 扁平 1 层（worker/researcher；不写 model:，沿用全局 ustc-dsf）
// 用法：subagent_workflow({ script: <本文件内容>, cwd: "/home/xuqianhui/y700-elden", async: true })
const REPO = "/home/xuqianhui/y700-elden";
const DIR = REPO + "/.pi/plans/2026-12-13-r96";
const PLAN = DIR + "/PLAN.md";
const GATE = DIR + "/gate.sh";

const COMMON = [
  "仓 = " + REPO + "（唯一 cwd，不要换目录）。开工先读 " + PLAN + " 与 " + GATE + "。",
  "收工硬门：`bash " + GATE + " --lane <你的 lane>` rc=0（红了修到绿；不许改 gate 迁就自己）。",
  "硬禁区：① 不发任何邮件（不跑 SEND.sh --send / send-approval / mailctl / SMTP 探针）；GitHub/GitLab 的 issue/评论可按 PLAN 授权投，投完立刻把正文副本与回读落盘；",
  "② 不写 TASKS/README.md、TASKS/NEXT.md、INDEX.md、PITFALLS/*、DEVICE/*、RESOURCES/*（父会话收口同步），TASKS/next/*.md 只有 PLAN 明确授权的 lane 才能追加；",
  "③ 不 git commit / gc / prune；④ 不在 :0 建窗（要 GUI 走 `~/bin/vscreen exec <profile> -- …`）；⑤ 设备动作只在 D lane，且必须 `scripts/device-lock.sh` 串行。",
  "纪律：外部命令套 `timeout -k`；编译走 `scripts/env-build.sh` 的 kbuild（自动抢 build-slot）或 `slots run`；大内存先 mem-slot。",
  "回执四段固定：结论(PASS/FAIL/未证实) / 产物路径 / 关键数字（命令输出原值）/ 最小复现命令。汇报只要 gate rc + 3–8 个数字 + 路径。"
].join("\n");

const ph = COMMON + "\n\n" + [
  "你是 lane PH（worker）。",
  "目标：按 **guido 2026-12-13T13:24Z 对 pms #26 的三条评审**改实现，并在 issue 里逐条回帖（**不开 MR**，等一句认可）；顺带把 stevia 横屏分栏键盘 §9 三条产品裁决做成「选项 / 影响 / 推荐」表。",
  "已知（本轮现查，别重推）：形态评论已于 2026-12-13T07:41Z 投出（note id 2964821，out/t133-pms/SENT.md）；guido 13:24Z 回：① app 面板不该只谈 adaptive，应是「应用相关设置」总面板；② `reset to default` 是整体回默认，不是 per-app；③ 行尾用 `>` 而非对勾；④ 代码结构要能再加 portal 与 notification 权限。源码树 ~/src/pms-133-adaptive（分支 applications-panel-26，基于 main@193e5e1）；改前 C1–C6 全 PASS 的真源 = reports/t133-pms-adaptive-apps-20261213.md；构建入口 `sudo -n /usr/local/sbin/elden-chroot-build <源树> --name <名> [--test <名>…] -- <meson 参数>`；设备件替换沿用 dpkg-divert + apt-mark hold（PITFALLS #654）。",
  "做法：① 改代码（面板泛化 / reset 语义 / `>` / 结构预留），单测扩到覆盖新结构；② chroot 构建 rc=0 + 单测全过；③ 上机复验 C1–C6（**必须 `scripts/device-lock.sh`，排在 D lane 之后**；起不来或条件不允许就写「需上机」并留命令）；④ 回帖：正文写 out/pms-26/reply-body.txt，用 `glab api --hostname gitlab.gnome.org POST /projects/21486/issues/26/notes`（token 已就位，实测可读），然后**回读逐字比对**（note id + body sha + UTC）写 reports/pms-26-review-r96-<date>.md 与 patches-userland/pms-applications-panel-26/SENT.md。",
  "上游礼仪：读技能 upstream-pr-etiquette；回帖逐条回应、不写套话、不附无证据论断；正文禁含本机路径/机型（/home/xuqianhui、TB322FC、Lenovo Legion、elden 均算泄漏）。",
  "② 分栏键盘三条裁决输入 = reports/stevia-split-kbd-20261213.md §9 + reports/stevia-split-kbd-v3-20261213.md；出 reports/stevia-split-kbd-decisions-r96-<date>.md，**只出表不实现**。",
  "验收：`bash " + GATE + " --lane ph` rc=0。"
].join("\n");

const k = COMMON + "\n\n" + [
  "你是 lane K（researcher，主机侧，不上机）。",
  "目标三件：① 现查上游最新基线（7.4-rc7 / 7.5-rc1 任一已发布就用它，v7.4 tag 也行）与在役 `g06781135f`（v7.4-base + 16 枚 + 0017/0018）的**逐面差量**；② 按 reports/upstream-divergence-plan-20261210.md 的 S3「7.5 清件」把本地件逐条判「等 / 删 / 换上游」，并给出可执行清单；③ 给下一枚 vk 出件（构建 + 门禁 + 阴性对照，**不上机**）。",
  "已知（别重推）：在役内核串现查 = 7.4.0-rc6-debug-vk189-suspend-rustbinder-g06781135f（scripts/device-ctl who）；永久本地件真源 = versions/kernel-local-ledger.tsv（§1b = a830 chip id 降级 / 板级 &gpu compatible / &gpu_zap_shader firmware-name 等「上游形状变更跟随」）；T130 走 Rust binder（7.4 已删 C binder）；S2 上机终读数 = reports/s2-74-device-20261211.md；a830 可删面 ≈330 行 = archive/20261219-reports-old/a830-upstream-diff-20261129.md。",
  "产出：reports/kernel-delta-r96-<date>.md（差量表：文件 / 上游 commit / 本地 commit / 判「等·删·换」）与 reports/kernel-local-cleanup-r96-<date>.md（清件表必须带「替代」列：上游 commit 或永久本地理由，**不许无替代删**）。",
  "门禁：`dtbs_check` 该板 0 新 WARN（先取基线再比）、`git apply --check` rc=0、`arm64 defconfig`（或本仓在役 config fragment）编译 rc=0，外加一枚**阴性对照**（故意漏改一处应红）。构建走 kbuild，别裸 make。",
  "禁区：不上机/不刷机/不 kexec；不动 TASKS/README.md §0 数字；不改 versions/kernel-src-archive.tsv 归档行。",
  "验收：`bash " + GATE + " --lane k` rc=0。"
].join("\n");

const d = COMMON + "\n\n" + [
  "你是 lane D（worker，设备串行 lane，30–45 min）。",
  "目标：droidloom **64 → v0.1.0-66**（上游最新，2026-12-12T16:57:07Z 发布；65 也顺次发了）升级并上机验证。",
  "已知：设备在役 = 64（reports/droidloom-64-land-r89-20261212.md）；第一次 64 升级曾因设备在 `apply:install` 中途复位失败，回滚只备 3 件 ⇒ 7 个 `/usr/bin/droidloom*` 留 0 字节（PITFALLS #913）；回滚脚本已改「按写入面全量备份 + 装后非空不变量」，本轮**必须复核这两条仍在脚本里**再跑。",
  "步骤：① 备件 out/droidloom-66/（`git -C ~/src/droidloom fetch --tags` 后取 v0.1.0-66；在役 local keep 两件 = text_input `held` + `key_target` 键路由，见 TASKS/next/T110.md #8/#9，须确认在 66 上仍可移植且 patch 干净）；② 上机：`scripts/device-lock.sh -w 1800` 包住升级脚本，失败自动回滚；③ 取五项基线（framework 服务数 / `am start -W` 的 Status+TotalTime / DRM 三处 / 相机设备数 / 传感器台数）**升级前后各一份**。",
  "必须报的数字：release（期望 66）、`systemctl --failed`、`droidloomctl status`（Android is ready）、`adb -s 10.177.0.2:5555` 可达、相机 = 1、`/usr/bin/droidloom*` 无 0 字节、失败时回滚 rc + 回滚后 sha。",
  "边界：不装 GApps；不动 cell 镜像（本轮只升 supervisor/ctl 面）；不并行任何设备动作；audio 两条 doctor FAIL（PITFALLS #922）**本轮无权重启**，如实记录。",
  "产物：reports/droidloom-66-land-r96-<date>.md（含回滚段）+ out/droidloom-66/runtime-bins/。验收：`bash " + GATE + " --lane d` rc=0。"
].join("\n");

const atl = COMMON + "\n\n" + [
  "你是 lane ATL（worker，编译活）。",
  "目标两件：① T109 上游回流：`patches-userland/atl-*` 逐件判「可提 / 上游已含 / 自留」，并投 1–2 条 issue 或评论（上游落点 = gitlab.com/android_translation_layer/*）；② P1 真墙择一推进——**优先「OpenXR 伪造返回值」**（成本低、判据清晰），其次 GLES/SurfaceView。",
  "已知：T105 P0/P1/P2 全绿；覆盖率 12/16（reports/atl-gap-r69-20261209.md）；OpenXR 桩已 fail-fast 但 `atl_rc` 仍 139，因该 APK 不查 XrResult，只认「真 runtime」或「伪造返回值」两条路（reports/atl-openxr-failfast-r87-20261212.md，r86 预测已被证伪）；构建入口 scripts/atl-p0-build.sh；夹具 scripts/atl-run.sh（六类归因）+ scripts/atl-sandbox.sh。",
  "② 实验判据：`atl_rc != 139` 且 `atl-run` 的 stage 前进（改前/改后读数逐项对账）；**允许结论是「此路不通」**，但必须给证据（strace/日志/返回值序列）。",
  "边界：产物进 out/atl-r96/，源码改动只进 patches-userland/atl-*/；不碰 droidloom / phoc / phosh / OSK；外发内容不含本机路径/机型，投前查重（同句已存在则回帖不新开）。",
  "产物：reports/atl-<topic>-r96-<date>.md（含覆盖率与归因前后对账）+ out/atl-r96/。验收：`bash " + GATE + " --lane atl` rc=0。"
].join("\n");

const lb = COMMON + "\n\n" + [
  "你是 lane LB（researcher，轻活，~1 h，**零设备写、零外发**）。",
  "目标：用酷安 MCP + XDA 搜「怎么过 Limbus Company（林布斯）的 AppSealing 反作弊检测」的社区经验，建检测面台账，并与 T57 已有取证面逐条对账，产出可单变量实验的候选清单（按成本排序）。",
  "酷安通道（本轮已实测，直接用）：bridge **已在跑**（`127.0.0.1:47654`，pid 见 `ss -ltnp | grep 47654`），token 在 `~/.local/share/com.coolapk.desktop/agent-bridge.json` 的 `token` 字段；MCP 只有 POST（GET 返 405）。已验证的调用形：\n  `TOK=$(python3 -c \"import json;print(json.load(open('$HOME/.local/share/com.coolapk.desktop/agent-bridge.json'))['token'])\")`\n  `curl -s -m 40 -H \"Authorization: Bearer $TOK\" -H 'content-type: application/json' -d '{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"tools/call\",\"params\":{\"name\":\"coolapk_search\",\"arguments\":{\"q\":\"limbus\"}}}' http://127.0.0.1:47654/mcp`\n  **坑（实测）**：参数名是 **`q`**（写 `keyword` 返 400「缺少参数 q」）；**不要传 `type:\"feed\"`**（实测返空数组，省略 type 才有结果）；feed 详情用 `coolapk_feed_detail`（参数 feed id），评论 `coolapk_feed_replies`。工具共 46 个（`tools/list` 可列）。客户端若退出，起法 = 用户手动开 or `timeout -k 5 60 ~/bin/vscreen exec lob-remake -- coolapk_desktop`。",
  "检索词（中英各跑，全量落盘）：`林布斯 反作弊`、`limbus 闪退 root`、`Limbus Company AppSealing`、`limbus 模拟器 检测`、`AppSealing 检测`；XDA：`Limbus Company AppSealing detection`、`AppSealing root detection bypass`、`limbus emulator detected`。",
  "产出：out/limbus-intel-r96/intel.tsv（列：source / url 或 feed_id / 原文摘录 / 声称的检测面 / 可信度）+ reports/limbus-intel-r96-<date>.md，报告必须有：① 「已排除」对账（mounts 文本已排除、属性面六键否证、maps 阴性、子进程 0 exec、SELinux 结构不可达、.hkr 23 键无判据 —— 真源 TASKS/next/T57.md）；② 四档分类（已排除 / 未测 / 结构不可达 / 新线索）；③ 每条新线索的单变量实验（前置门 → 单键 → .hkr 三判据 → 回滚）与成本估计。",
  "纪律：**情报 ≠ 判据**（命中 = 需实验，不许直接下结论）；本 lane 禁止上机、禁止改设备、禁止外发；T57 只许追加一节（`TASKS/next/T57.md`）。",
  "验收：`bash " + GATE + " --lane lb` rc=0。"
].join("\n");

// 批 1：4 lane 并发（设备动作 = D 优先，PH 的上机复验排在 D 之后，靠 device-lock 排队）
const batch1 = await runs.lanes([
  { key: "ph",  stages: [{ key: "ph",  label: "pms#26 guido 三条评审改实现 + 回帖", agent: "worker",     task: ph }] },
  { key: "k",   stages: [{ key: "k",   label: "内核差量与 7.5 清件",               agent: "researcher", task: k }] },
  { key: "d",   stages: [{ key: "d",   label: "droidloom 64→66 上机",              agent: "worker",     task: d }] },
  { key: "lb",  stages: [{ key: "lb",  label: "Limbus 反作弊社区情报",             agent: "researcher", task: lb }] }
]);

// 批 2：ATL（批 1 结束后起，避开同时两个重编译 lane）
const batch2 = await runs.lanes([
  { key: "atl", stages: [{ key: "atl", label: "ATL 上游回流 + OpenXR 返回值实验", agent: "worker", task: atl }] }
]);

return [batch1, batch2].flat().map((lane) => ({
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
