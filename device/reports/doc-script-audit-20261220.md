# 文档/脚本精简审计（只读）— 2026-12-20

> 审计快照：**2026-12-20 12:18→12:43 CST**，HEAD=`2f33375670`。
> **重要：审计期间有 peer 在并发整理**（working tree 在 12:34–12:40 出现 `M INDEX.md`、`M TASKS/HUMAN.md`、`M TASKS/README.md`、`M TASKS/UPSTREAM.md`、`M DEVICE/README.md` 与 untracked `TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md`）。本报告对同一事项同时给「HEAD 基线」与「12:41 working tree 现值」，未碰任何 peer 文件与设备，零外发。
> 证据目录：`out/doc-script-audit-20261220/`（`wc-head-vs-wt.txt`、`doc-sink-verify-current.txt`、`check-doc-assets-current.txt`、`script-candidates.tsv`、`scripts-index.tsv`、`commands.md`）。

## §0 数字结论

| 项 | 数字 | 证据 |
|---|---|---|
| 文档体量（HEAD） | 12 文件合计 **3,331 行 / 723,848 B**（`wc-head-vs-wt.txt`） | 直接证据 |
| `INDEX.md` HEAD 基线 | 428 行 / 81,908 B；§0（18–211 行）55,710 B | `git show HEAD:INDEX.md` |
| `INDEX.md` 现值（12:39，peer 已下沉） | **249 行 / 29,552 B**（−179 行 / −52,356 B，字节 −63.9%）；sink 件 `TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md` 56,604 B（12:34，untracked） | `wc`、`ls -la` |
| 若由本审计独立执行的最小下沉方案（HEAD 基线模拟） | 下沉 12–17 + 77–205 行 = **135 行 / 36,378 B（占 44.4% 字节）**；保留 294 行 / 45,766 B；`doc-sink-verify --negctl` **rc=0**（已在 /tmp 夹具验证） | `doc-sink-verify` 直接证据 |
| 当前下沉验证（peer 结果） | `--baseline-rev HEAD:INDEX.md --current INDEX.md --sink TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md --negctl` → **rc=0，missing=0，negctl ok** | `doc-sink-verify-current.txt` |
| 脚本索引全集 | `scripts/` 索引项 **616**（`ls scripts \| wc -l` = 547 项含目录）；`versions/scripts-inventory.tsv` = 665 LIVE / **34 HIST-ONLY** / **3 UNREFERENCED**（含 rootfs 5 条；scripts 内 HIST-ONLY 29 + UNREF 3） | `scripts/README.md`、`scripts-inventory.tsv` |
| 脚本候选计数 | **A 类 = 6**；**B 类 = 25**（22 条来自 HIST-ONLY/UNREF + 3 条断路径；另附 droidloom 升级链组 8 条待裁）；**C 类 = 其余 585**（含 41 条退役台账件、201 门禁类、5 兼容 wrapper、67 个 `scripts/doctor/*`） | `script-candidates.tsv` |
| 退役台账现状 | `versions/retired-scripts.tsv` 41 行；自报 `# RETIRED`（top-level）37 件；**自报未入账 0**；doctor §4 绿（41 行标记在位、无活代码引用） | `bash scripts/doctor/04-retired.sh` |
| 计划目录 | `.pi/plans/` 36 目录（14 个 12-10..12-12 旧日期目录，均有外部引用）+ 67 单层 md；doctor §56 **绿** | `bash scripts/doctor/56-plans-hygiene.sh` |

## §1 文档下沉方案（已由 peer 执行；以下是验证、缺口与回滚）

**现状（直接证据）**：peer 已把 2026-12-07→2026-12-19 的旧 §0 轮次块整体下沉到 `TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md`，`INDEX.md` 新 §0 只留 `2026-12-20 12:3x` 的「进度总览」9 条（`INDEX.md:12–26`）+ 历史指针（`INDEX.md:9,25,28,30,31`）。验证命令与结果：
```bash
python3 scripts/doc-sink-verify.py --baseline-rev HEAD:INDEX.md \
  --current INDEX.md --sink TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md --negctl
# baseline lines=429 distinct=369 | union distinct=387 | missing=0
# negctl: ok（删 1 行 ⇒ missing=1、rc=1） ; rc=0
```
**若由本审计从 HEAD 独立执行的最小方案（供回滚/复核）**：
- 下沉区间 = `INDEX.md` HEAD `12–17`（12-07 第三十九轮块，6 行 1,143 B，行首 `> **★ 2026-12-07`）+ `77–205`（2026-12-18 23:5x → 2026-12-13 11:0x，129 行 35,234 B，行首 `> **★ 2026-12-1`）；保留 `1–11`、`18–76`（§0 头 + 12-19 全部块，18,917 B）、`206–211`（设备现态行 + 3 条既有指针，1,143 B）。
- 在保留区插入 1 行指针：`> **📚 2026-12-07 第三十九轮 + 2026-12-13→12-18 各轮 ★ 逐字下沉** → \`TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md\``。模拟结果 294 行 / 45,766 B，`doc-sink-verify --negctl` rc=0。
- **不要改既有指针行/锚点**（`INDEX.md:9/10` `INK-§0-20261205-轮次下沉` 被 `gates/_common.sh` grep；`INDEX.md:7` 现仍写「本文件只留最近 1 段 = 2026-12-07 第三十九轮」，与 peer 已下沉事实矛盾——若要改它，基线行会丢，必须先把旧行附进 sink 文件或等本次提交后以新 HEAD 为 baseline）。
- **回滚**：`git checkout -- INDEX.md && rm -f TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md`（peer 未提交，sink 为 untracked）；若已提交则 `git revert <commit>`。

**下沉后的 2 个遗留缺口（直接证据，建议父代理处理）**：
1. `scripts/check-doc-assets.sh` 默认扫描面**未包含新 sink 件**（只列了 12-08/12-12 两个旧 sink，`scripts/check-doc-assets.sh:53` 附近）⇒ 迁出 INDEX 的 35KB+ 资产指针失去机器校验面。建议在 `default_files()` 增加 `[ -f TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md ] && printf ...`（与既有口径一致）。
2. 当前 `bash scripts/check-doc-assets.sh` **rc=1 / FAIL=2**：`MISSING reports/progress-consolidated-20261220.md`（`INDEX.md:14`、`DEVICE/README.md:46`、`TASKS/HUMAN.md:6`）。12:39 时还缺 `reports/maintainer-mail-kernel-20261220.md`（`INDEX.md:21`），12:42 已出现（peer 在补写）⇒ 需在收尾前补齐 `progress-consolidated` 重跑门。

## §2 过时内容表（file:line + 现状证据 + 建议改法）

| # | 位置 | 问题/现状证据 | 建议改法 | 置信 |
|---|---|---|---|---|
| 1 | `INDEX.md:7` | 指针写「本文件只留最近 1 段 = 2026-12-07 第三十九轮」，但 peer 已把 12-07→12-19 全下沉（`INDEX.md:25` 新指针） ⇒ 自相矛盾 | 更新为「旧轮次全量见 `2026-12-20-INDEX-s0历史下沉.md`」；改前把旧行 7 附进 sink（保 doc-sink-verify 多重集）或提交后以新 HEAD 为 baseline | 高（直接） |
| 2 | `INDEX.md:14`、`DEVICE/README.md:46`、`TASKS/HUMAN.md:6` | `reports/progress-consolidated-20261220.md` 不存在；`check-doc-assets.sh` FAIL=2 | 补写该报告（或把指针改到现存报告）后重跑 `check-doc-assets.sh` | 高（直接） |
| 3 | `INDEX.md:21` | `reports/maintainer-mail-kernel-20261220.md` 在 12:39 不存在、12:42 已出现（peer 在飞） | 核对文件已落盘并 tracked/可被 check-doc-assets 解析 | 中（时序） |
| 4 | `TASKS/UPSTREAM.md:7` | 列口径把「静默天数」钉死在「→ 2026-12-08」，已过 12 天 | 改为「现查/由 `reports/upstream-status-*` 生成」或刷新基准日 | 高 |
| 5 | `TASKS/UPSTREAM.md:27` | 「当前一页 = archive/2026-12-21-old-reports/upstream-status-20261205.md」并写「patches 135 目录 198 枚」；12:41 实测 `ls -d patches/upstream/*/ \| wc -l` = **162** | 刷新快照或改指最新报告；旧页降为沿革 | 高（计数直接） |
| 6 | `TASKS/UPSTREAM.md:79` | M11 下一动作写「12-17 按 CALENDAR 发 ping……到期 2026-12-17」；`TASKS/HUMAN.md:93`（现「已完成」）与 H13 原文写 M11 末封 ping 排 **2026-12-23 UTC**（r112 顺延） | 按 H13/CALENDAR 改 12-23；静默天数刷新 | 高 |
| 7 | `TASKS/HUMAN.md:6` 等 | 12:18 快照时「最后核对 2026-12-15 08:5x」且 §A/§B/§C 尚有已完成行 H19/H58/H44/H23/H55/H57/H13/H54；**12:39 已由 peer 归档到「已完成」87–94 行并刷新 12-20 12:3x** | 已修；收尾只需复核新行与 check-doc-assets | 高（已核现值） |
| 8 | `TASKS/G1.md:34`、`DEVICE/README.md:52–59,108,119,143,196,322,367`、`RESOURCES/README.md:155–159,168,280–281,301–306,333–334,368–370,376,384`、`PITFALLS/README.md:533` | 反引号路径在盘上不存在（如 `build/vk151`、`out/boot-elden-vk19x.img`、`scripts/send-mail-ustc.py`、`build/m3v2-7.3rc7`、`backup/out-history-20261105`）。多为已清理的 `out/`/`backup/` 历史造件或已退役脚本 | 按「历史指针」统一标注「已清理/见 archive」或改指 archive 路径；不要为了过门而只加 allowlist | 中（路径检查直接；语义为解释） |
| 9 | `scripts/droidloom-supervisor-repro.sh:28`、`scripts/stress/host-mem-build-stress.sh:40`、`scripts/droidloom-61-stage.sh:23` | 默认路径指向不存在的 `build/{droidloom-54-src,m3v2-7.3rc7,droidloom-61-src}`（`build` = symlink→`~/elden-cache/build`，三个子目录实测缺失） | 改默认到现存树或 fail-fast 提示；或归 B 类退役 | 高（实测） |
| 10 | `.pi/plans/` 14 个 12-10..12-12 旧日期目录 | 目录均有外部引用（reports/ 或 TASKS/NEXT\|HUMAN；如 `2026-12-12-r86` 6 处、`2026-12-11-第七十五轮` 4 处含 HUMAN）；§56 现状绿 | **不自动归档**。若归 `archive/2026-12-plans-rounds`：必须同步 `MANIFEST.tsv` + 改写 TASKS/NEXT\|HUMAN 指针 + 跑 `check-doc-assets` + §56；建议单独一轮 | 高 |

## §3 脚本候选表（A=可安全退役；B=疑似过时待裁；C=不得动）

**口径先声明（重要）**：本项目退役口径 = **保留文件 + 首行/头注释 `# RETIRED <date>` + `versions/retired-scripts.tsv` 台账行**，不是删文件（`scripts/doctor/04-retired.sh` 头注 + §24 `24-scripts-index.sh` 判据）。故 A 类建议动作 = **加 `# RETIRED 2026-12-20：<理由>` + 补台账行 + 重新生成 `scripts/README.md`/`scripts-inventory.tsv`**；**不建议 `git rm`**（会令台账行悬空、违背已记录口径；且 §4 R1 因 `[ -f ]` 守卫会对缺文件静默通过，等于绕过口径）。证据全集见 `out/doc-script-audit-20261220/script-candidates.tsv`。

### A 类 = 6 件（零活引用 + 非门禁/非 doctor/hook/packaging + 未入退役台账 + 一次性/被取代）

| 路径 | 证据 | 建议动作 |
|---|---|---|
| `scripts/t120-drag-device-probe.sh` | inventory HIST-ONLY；live 引用仅 `scripts/README.md`；T120 已收口（H38 结论改写 → 新立项 T125） | 加 RETIRED 头 + 台账（理由：T120 收口/被 T125 取代）+ 重生索引 |
| `scripts/denial-droidloom-evidence.sh` | inventory UNREFERENCED（0 live/0 hist）；12-18 一次性 Denial droidloom 67 取证（报告/产物已在 `out/denial-droidloom-20261218`） | 同上（一次性取证已出结果） |
| `scripts/ath12k-scan-rescue-matrix.sh` | inventory HIST-ONLY；live 仅 README；触发面实验已被 `wifi-assoc-scan-rescue.sh`（r125/r126 PASS）与驱动内候选取代 | 同上（被取代） |
| `scripts/droidloom-composer-diff/calls2.sh` | inventory HIST-ONLY；同目录 `run.sh` 未调用它；r31 一次性分析助手 | 同上（一次性） |
| `scripts/droidloom-composer-diff/rel.sh` | inventory HIST-ONLY；零调用（同目录 `run.sh` 只调 calls/surface/extract2） | 同上（一次性） |
| `scripts/droidloom-symbol-matrix.sh` | inventory HIST-ONLY；头注「第三十二轮定因工具」；现 droidloom 已到 67 | 同上（一次性） |

### B 类 = 25 件（需人工裁定；其中 22 条来自 HIST-ONLY/UNREFERENCED，3 条为断路径）

| 路径 | 证据 | 建议动作 |
|---|---|---|
| `scripts/build-cursor-capture.sh`、`scripts/build-sim-tools.sh` | HIST-ONLY；T127 工具构建器，源码 `tools/cursor-capture.c` 仍在 | 保留（可复现构建）或标注 one-shot；由 owner 裁 |
| `scripts/check-ime-candidates.sh`、`scripts/device-ctl-selftest.sh` | HIST-ONLY；零活引用，但属自检类 | 评估是否接入门/手册；否则 RETIRED |
| `scripts/denial-sensors-verify.sh`、`scripts/denial-x86-install.sh`、`scripts/denial-x86-steam.sh`、`scripts/denial-droidloom-stage.sh` | HIST-ONLY/UNREFERENCED；Denial 线 12-19「停止推进」但未封档 | 保留待 Denial 线最终裁决 |
| `scripts/dev/aw88461-i2c.py`、`scripts/host-nat-up.sh`、`scripts/host-touch-play.py`、`scripts/pitfalls-id.sh` | HIST-ONLY/UNREF；操作/调试小工具，零活引用 | 保留为手册工具或加 README 指针 |
| `scripts/doctor/ab-bench.sh`、`scripts/gate-matrix.py` | HIST-ONLY；一次性/元工具；未列入 `check-doctor.sh` ALL | 保留（人工 bench）不删；不要误当门禁 |
| `scripts/droidloom-57-upgrade.sh`、`scripts/droidloom-rb-fetch.py` | HIST-ONLY；旧代次升级器/下载器；与 54/55/58/59/61/64/66/67 升级链并存 | **整链组**裁定：历史升级件是否统一归档（组 8 条待裁） |
| `scripts/lib-dump-verdict.sh`、`scripts/lib-gate-report.sh` | HIST-ONLY；零 source 引用（现行 `dump-verdict.py`/`doc-sink-verify.py` 等） | 人工确认无外部 source 后 RETIRED |
| `scripts/qemu-kdump-initrd-rehearse.sh`、`scripts/qemu-kdump-initrd-smoke.sh` | HIST-ONLY；T134 kdump 预检一对；kdump 已上机 | 保留（回归闸）或合并；待裁 |
| `scripts/serial-console.sh` | HIST-ONLY；自称「唯一仲裁入口」但零引用 | 确认是否弃用；勿在未确认前退役 |
| `scripts/trim2-20261205-rollback.sh` | HIST-ONLY；仅 `doc-assets-allowlist.txt` 引用；12-05 精简回滚 | 保留作回滚凭证或移 archive |
| `scripts/droidloom-supervisor-repro.sh`（+`scripts/stress/host-mem-build-stress.sh`、`scripts/droidloom-61-stage.sh`） | 默认路径指向已不存在的 `build/...`（见 §2#9） | 改路径或标 B/退役；先修默认路径 |

### C 类（不得动，明确清单）

- **41 条 `versions/retired-scripts.tsv` 台账件**（含 `build-athm-probe.sh`/`build-boot-slim.sh`/`q26-recheck.sh`/`retire-reboot2.sh` 等非自报但已入账）：保持 `# RETIRED` 头与文件；§4 R1/R2 + §24 覆盖判据依赖。
- **5 个兼容 wrapper**：`scripts/send-gate.sh`（唯一入口薄 wrapper）、`scripts/send-approval.sh`、`scripts/send-preflight.sh`、`scripts/send-rate.py`、`scripts/lane.sh`（都打印 DEPRECATED 并转发；文档大量引用）。
- **`scripts/doctor/*` 67 件**（check-doctor §04–§66 全套；`RLS` 冻结面）。
- **`.githooks/pre-commit` 接线件**（`scripts/check-doctor.sh --staged-fast`、`scripts/check-sessions.sh`）。
- **packaging/hooks 引用面**：`scripts/deploy-desktop-shell.sh`、`scripts/gen-pinyin-aux.py`（`packaging/elden-userland/files/usr/local/bin/elden-pinyin-completer` 注释引用）、`scripts/partlun.py`、`scripts/slot-attr.py`、`scripts/start-desktop.sh`、`q28-watchdog.sh`、`abl-log.sh`、`osk-flows.sh` 等（`grep -rn scripts/ packaging/` 直接证据；动了会断 §32 userland-mirror/打包）。
- **活跃/安全工具**：`scripts/reports-archive-old.py`（12-19 新立旧报告归档机制，待接线，不是死件）、`scripts/gpt-restore-tb322fc.py`（fail-closed GPT 恢复工具）、`scripts/check-ime-candidates.sh`（若并入门则移出 B）。
- **生成物**：`scripts/README.md`（`gen-scripts-index.py`）、`versions/scripts-inventory.tsv`（`static-scan.py --inventory`）—— 只许重新生成，不许手改。

## §4 不得动清单（汇总）

1. `scripts/doctor/**` + `scripts/check-doctor.sh` + `scripts/doctor/_lib.sh`（门禁本体）。
2. `.githooks/**`（pre-commit / commit-msg）与 `scripts/check-sessions.sh` 等被 hook 直接调用件。
3. `packaging/**` 的 MANIFEST/`files/`/`extra/` 及被 §32 对账的 `scripts/deploy-*`/`packaging` 源件；`rootfs/debian/**` 在用件。
4. `versions/retired-scripts.tsv` 41 条 + 对应脚本文件（保留标记口径；删前必须同步台账与文档至少一轮批准）。
5. 兼容 wrapper：`send-gate.sh` / `send-approval.sh` / `send-preflight.sh` / `send-rate.py` / `lane.sh`。
6. `scripts/send/**`（`gate.sh`/`preflight.sh`/`approval.sh`/`rate.py`/`selftest.sh` 真源）。
7. `scripts/README.md` 与 `versions/scripts-inventory.tsv`（生成器产物，只重生成）。
8. `scripts/lib-dump-verdict.sh`/`lib-gate-report.sh` 在人工裁定前不动（有历史 source 文档）。
9. `.pi/plans` 归档判据（§56 A3：进 `MANIFEST.tsv` 与磁盘不得双在；A4 新日期目录用单层 md）—— 不要手搬破坏门。

## §5 复现命令 / 证据

```bash
# 1) 体量与 HEAD↔现值（快照文件 out/doc-script-audit-20261220/wc-head-vs-wt.txt）
git show HEAD:INDEX.md | wc -lc; wc -lc INDEX.md
# 2) 下沉验证（当前 rc=0）
python3 scripts/doc-sink-verify.py --baseline-rev HEAD:INDEX.md --current INDEX.md \
  --sink TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md --negctl
# 3) 当前资产门（当前 rc=1 / missing=2）
bash scripts/check-doc-assets.sh
# 4) 门禁现状
bash scripts/doctor/04-retired.sh; bash scripts/doctor/56-plans-hygiene.sh; bash scripts/doctor/15-timeline.sh
python3 scripts/static-scan.py --root . --tsv      # 当前输出 BASHISM - / DEAD -
# 5) 脚本清单与分类
python3 scripts/gen-scripts-index.py --tsv > out/doc-script-audit-20261220/scripts-index.tsv
awk -F'\t' '$NF=="HIST-ONLY"||$NF=="UNREFERENCED"{print $1"\t"$NF}' versions/scripts-inventory.tsv
cat out/doc-script-audit-20261220/script-candidates.tsv   # A/B/C 分类 + 断路径行
# 6) 断路径
ls -ld build geekidos-linux
for p in /home/xuqianhui/elden-cache/build/{droidloom-54-src,droidloom-61-src,m3v2-7.3rc7}; do [ -e "$p" ] || echo "MISSING $p"; done
```
证据文件：`out/doc-script-audit-20261220/{wc-head-vs-wt.txt,doc-sink-verify-current.txt,check-doc-assets-current.txt,script-candidates.tsv,scripts-index.tsv,commands.md}`。

**未证实/注意**：① peer 正在并发编辑，`INDEX.md`/`HUMAN.md`/`DEVICE` 的最终形态以提交为准；② `reports/maintainer-mail-kernel-20261220.md` 在 12:39→12:42 之间由缺变有（peer 在飞），本报告按快照记录；③ 旧 `out/`/`backup/` 路径是否全部按已清理处理未逐条人工确认语义；④ 未运行完整 `check-doctor.sh`（会触碰临时探针/耗时），只跑了 04/56/15 与 check-doc-assets、static-scan。

```acceptance-report
{
  "criteriaSatisfied": [
    {
      "id": "criterion-1",
      "status": "satisfied",
      "evidence": "Report written to reports/doc-script-audit-20261220.md and authoritative output path task-3.md; §0 numbers, §1 sink scheme+verify, §2 stale table, §3 A/B/C table, §4 do-not-touch, §5 repro commands + evidence in out/doc-script-audit-20261220/."
    }
  ],
  "changedFiles": [
    "reports/doc-script-audit-20261220.md",
    "out/doc-script-audit-20261220/wc-head-vs-wt.txt",
    "out/doc-script-audit-20261220/doc-sink-verify-current.txt",
    "out/doc-script-audit-20261220/check-doc-assets-current.txt",
    "out/doc-script-audit-20261220/script-candidates.tsv",
    "out/doc-script-audit-20261220/scripts-index.tsv",
    "out/doc-script-audit-20261220/commands.md",
    ".pi/sessions/subagent-artifacts/outputs/1af8e302-9fe6-4a0c-868e-480b48dbb5d5/.pi/sessions/subagent-artifacts/outputs/f010611d-3abb-41ea-8194-df9b2a4da571/task-3.md"
  ],
  "testsAddedOrUpdated": [],
  "commandsRun": [
    {
      "command": "python3 scripts/doc-sink-verify.py --baseline-rev HEAD:INDEX.md --current INDEX.md --sink TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md --negctl",
      "result": "passed",
      "summary": "rc=0; baseline distinct=369, union distinct=387, missing=0, negctl ok"
    },
    {
      "command": "bash scripts/check-doc-assets.sh",
      "result": "failed",
      "summary": "rc=1; 2 missing (reports/progress-consolidated-20261220.md in INDEX.md and DEVICE/README.md) at 12:42 snapshot (peer in-flight)"
    },
    {
      "command": "bash scripts/doctor/04-retired.sh",
      "result": "passed",
      "summary": "retired ledger 41 rows: markers in place, no live-code refs"
    },
    {
      "command": "bash scripts/doctor/56-plans-hygiene.sh",
      "result": "passed",
      "summary": "36 plan dirs compliant (PLAN.md, executable gate.sh, no archive resurrection) + 67 flat md"
    },
    {
      "command": "bash scripts/doctor/15-timeline.sh",
      "result": "passed",
      "summary": "at 12:2x snapshot: WARN INDEX §0 date 2026-12-19 behind latest session 2026-12-20; cross-doc vk212 consistent (peer later refreshed to 12-20 12:3x)"
    },
    {
      "command": "python3 scripts/static-scan.py --root . --tsv",
      "result": "passed",
      "summary": "BASHISM - / DEAD -"
    }
  ],
  "validationOutput": [
    "doc-sink-verify: baseline lines=429 distinct=369 | union distinct=387 | missing=0 | negctl ok | rc=0",
    "check-doc-assets: checked=2106 missing=2 skipped=48 files=276 | FAIL rc=1 (reports/progress-consolidated-20261220.md absent)",
    "scripts-inventory: 665 LIVE / 34 HIST-ONLY / 3 UNREFERENCED",
    "static-scan: BASHISM - / DEAD -"
  ],
  "residualRisks": [
    "Peer was editing INDEX.md/TASKS/*.md/DEVICE/README.md concurrently during the audit (12:34-12:42); line numbers and missing-path counts are point-in-time snapshots.",
    "check-doc-assets currently FAIL=2 on reports/progress-consolidated-20261220.md (peer in-flight; may resolve before commit).",
    "New INDEX sink file is not yet in check-doc-assets default_files, so moved asset pointers lose gate coverage unless added.",
    "Full check-doctor was not run (time-box); only §04/§56/§15 + static-scan + check-doc-assets were run.",
    "Old out/backup paths in DEVICE/RESOURCES/G1/PITFALLS are existence-checked but semantic disposition (archived vs deleted) not individually confirmed."
  ],
  "noStagedFiles": true,
  "diffSummary": "Read-only audit artifacts only: new report reports/doc-script-audit-20261220.md, evidence under out/doc-script-audit-20261220/, and mandated task-3.md copy; no tracked repo files modified.",
  "reviewFindings": [
    "blocker: check-doc-assets.sh currently rc=1 (missing reports/progress-consolidated-20261220.md referenced by INDEX.md:14, DEVICE/README.md:46, TASKS/HUMAN.md:6) - caused by peer in-flight edit, must resolve before commit.",
    "warning: INDEX.md:7 pointer still says only 2026-12-07 round remains, contradicting the completed 12-20 sink pointer at INDEX.md:25.",
    "warning: scripts/check-doc-assets.sh default_files lacks the new TASKS/sessions/2026-12-20-INDEX-s0历史下沉.md sink.",
    "warning: 3 scripts default to deleted build/ subdirs (droidloom-supervisor-repro.sh:28, stress/host-mem-build-stress.sh:40, droidloom-61-stage.sh:23)."
  ],
  "manualNotes": "A-class script candidates = 6 (retire via RETIRED header + versions/retired-scripts.tsv row + regenerate index, NOT git rm, per repo 04-retired.sh convention); B = 25 (+8 droidloom upgrade-chain group); C = rest 585. INDEX sink was already executed by peer at 12:34 and verified rc=0. Evidence in out/doc-script-audit-20261220/."
}
```
