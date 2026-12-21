// 第三十轮：3 条 lane 并行（a 离线 ABI / b 设备单键 / c 磁盘余量）
const BASE = "/home/xuqianhui/y700-elden/.pi/plans/2026-12-06-第三十轮-composer-ABI-limbus-bootimage-磁盘余量";
const PLAN = BASE + "/PLAN.md";
const GATE = BASE + "/gate.sh";
const LANES = BASE + "/lanes";
const MODEL = "custom.ustc-pool/ustc-dsf";

const COMMON = [
  "仓 = /home/xuqianhui/y700-elden（唯一工作目录，不要换 cwd）。",
  "开工先读：" + PLAN + "、" + GATE + "、你自己的 " + LANES + "/<lane>.md（里面已有全部背景/命令/判据）。",
  "收工必须 `bash " + GATE + " --lane <你的 lane>` rc=0（红了修到绿；不许改 gate 迁就自己）。",
  "硬禁区：① 零外发（不跑 SEND.sh --send / send-approval / mailctl / SMTP 探针、不产生 SENT.md）；② 不写 TASKS/README.md、INDEX.md、PITFALLS/*、DEVICE/*、RESOURCES/*、TASKS/NEXT.md、TASKS/next/T*.md（父代理收口同步）；③ 不 git commit / gc / prune；④ 不在 :0 建窗；⑤ 不碰 `.pi/sessions/`。",
  "纪律：外部命令套 `timeout -k`；构建先 `build-slot take y700-elden:<任务> --jobs N`（或走脚本自带），收工 `drop`；大内存先 `mem-slot take`。",
  "其它 lane 同时在跑：a=out/droidloom-composer-abi-20261206、b=out/limbus-bootimage-r30-20261206、c=out/repo-slim3-r30。**只写自己的目录**。",
  "汇报只给：gate rc + 3–8 个数字 + 产物路径。命中人工/审批/物理动作 gate ⇒ 停下写清楚。"
].join("\n");

const a = COMMON + "\n\n" + [
  "你是 lane a = droidloom 61 composer dylib 55 vs 61 的 ABI/依赖差分（**纯主机离线**；设备只允许 `ssh elden` 只读 `ls/cat /usr/lib/droidloom/runtime/lib64/`，严禁 root 写、systemctl、droidloomctl）。",
  "输入已在 out/droidloom-composer-abi-20261206/：composer-55.dylib.so（eb3787b0…，103 864 B）、composer-61.dylib.so（f39934fa…，103 928 B）。61 整包 runtime/lib64 在 ~/.cache/pi-tmp/dl61/pkg/image/usr/lib/droidloom/runtime/lib64/。",
  "按 lanes/a.md 的 6 步做：readelf -d（DT_NEEDED/SONAME/RPATH/FLAGS）差分 → nm -D/objdump -T 符号与版本需求差分 → .comment/build-id/段大小 → strings 差分 → **交叉核验 61 的每个 DT_NEEDED 在 55 runtime 树里是否存在同名 SONAME** → abi.tsv（≥10 行、含 verdict）+ 报告（**必须有 `ROOTCAUSE:` 或 `NO-DIFF:` 一行** + ≤3 条可检验下一步）。",
  "禁推测当结论：每个 verdict 必须指回一条命令与其输出（落 out/droidloom-composer-abi-20261206/ 下）。",
  "交付：out/droidloom-composer-abi-20261206/{abi.tsv,needed.tsv,readelf-*.txt,symbols-*.txt,strings-diff.txt}、reports/droidloom-composer-abi-r30-20261206.md、lanes/a.md 已存在（不要覆盖，可在文末追加 ≤15 行结果）。",
  "验收：`bash " + GATE + " --lane a` rc=0。"
].join("\n");

const b = COMMON + "\n\n" + [
  "你是 lane b = limbus 单键实验（**唯一可写设备的 lane**）：只加 `ro.bootimage.build.fingerprint`（值取 `ro.build.fingerprint`）的存在性，跑完必须回滚。完整流程、命令骨架、判据表都在 " + LANES + "/b.md —— 严格照它做。",
  "要点复述：① 整笔 `scripts/device-lock.sh -w 900 bash <driver>`，driver 自带 `trap rollback EXIT INT TERM`，已回滚 = `/usr/bin/droidloom-supervisor` sha `0f175d5c…`；② 源码树 `build/droidloom-54-src`，改 `development.rs` 的 `bind_product_properties()` 一个 hunk；③ 构建 `OUT=$PWD/out/limbus-bootimage-r30-20261206 bash scripts/droidloom-supervisor-repro.sh --build` —— **脚本末尾 check() 会因 sha 不等于期望而 rc=1，这是预期**，以产物存在 + build.log `Finished` 为准；④ 部署后**必须**证 `getprop ro.bootimage.build.fingerprint` 非空且 == `ro.build.fingerprint`，否则判 INVALID 立刻回滚（不许按阴性记账）；⑤ 判据 launch 用 `droidloomctl launch com.ProjectMoon.LimbusCompany`，记录 task 号 + `logcat -s AppSealing | grep 'Kill Process'` 时间戳 + 每秒 pidof 至 t+70 + 新 `.hkr` 三判据；⑥ 回滚后做**阴性对照** launch（应仍 20059）；⑦ 源码树还原到 sha `536c1287…` 且 `git status` 与开工逐行一致。",
  "设备命令通道：`ssh elden`（普通用户：droidloomctl / systemctl --user / adb）、`ssh elden-root`（root：install / 读 .hkr / 读 /root）。adb 只用 `adb -s 10.177.0.2:5555`。",
  "交付：out/limbus-bootimage-r30-20261206/（gate 列的全部文件 + drive.sh + lock-window.txt）、reports/limbus-singlekey-bootimage-r30-20261206.md、patches-userland/droidloom-single-key-bootimage-20261206/{0001-*.patch,README.md}。",
  "如果失败/被环境挡住：**先回滚再汇报**，报告里写清「设备已回滚、sha=…、cell ready」，不要为了出结果而放宽判据或跳过回滚。",
  "验收：`bash " + GATE + " --lane b` rc=0。"
].join("\n");

const c = COMMON + "\n\n" + [
  "你是 lane c = 磁盘/文档余量第三刀（纯主机）。按 " + LANES + "/c.md 做：① `SESSIONS/archive`（127M，已 gitignore）移到 `~/elden-cache/out-of-repo/SESSIONS-archive-20261206/`（MANIFEST.sha256 + README 还原命令；`SESSIONS/ARCHIVE-INDEX.tsv` 留仓；仓内加 `SESSIONS/archive-MOVED.md`）；② 复制 `out/repo-slim2-r29/slim-artifacts.py` 到 `out/repo-slim3-r30/slim-artifacts3.py`（只改 OUTDIR/TSV 常量），先 dry-run 再 `--apply`，抽查 3 件 zstd 完整性；③ 收尾门 `scripts/reports-index.py --check`、`scripts/reports-orphan-check.py --check`、`~/.pi/agent/bin/docs-health --brief`、`git status --porcelain | grep '^ D '`。",
  "禁止：动 `.pi/sessions/`（需用户裁决）、删 git 跟踪件、放宽压缩规则（跟踪件/被引用件/媒体不压）、`rm -rf` 目录。",
  "交付：out/repo-slim3-r30/{slim-artifacts3.py,plan.txt,reclaim3.tsv,df-before.txt,df-after.txt,verify-zst.txt,archive-move.txt}、SESSIONS/archive-MOVED.md、reports/repo-slim3-r30-20261206.md（结论数字先行，每数指回命令；写清「无跟踪件删除」「.pi/sessions 未动待裁决」）。",
  "验收：`bash " + GATE + " --lane c` rc=0。"
].join("\n");

const board = await runs.lanes([
  { key: "composer-abi", stages: [{ key: "a", label: "composer 55v61 ABI 差分", agent: "worker", model: MODEL, task: a }] },
  { key: "limbus-bootimage", stages: [{ key: "b", label: "limbus bootimage 单键", agent: "worker", model: MODEL, task: b }] },
  { key: "slim3", stages: [{ key: "c", label: "磁盘余量第三刀", agent: "worker", model: MODEL, task: c }] }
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
