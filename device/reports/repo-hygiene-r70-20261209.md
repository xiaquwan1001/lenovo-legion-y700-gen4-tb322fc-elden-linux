# r70 仓库整理报告（L1 汇总）— 2026-12-09

- 编排：L1（仓库整理域负责），4 条 lane 各 1 个叶子 writer（`custom.ustc-pool/ustc-dsf`），计划与 gate = `.pi/plans/2026-12-09-仓库整理/{PLAN.md,gate.sh}`。
- lane 权威全文：`out/repo-hygiene-r70/lane-{scripts,docs,src,build}/findings.md`（同目录 `report.md` 为同内容副本，raw 读数同在）。
- gate 自检：**ALL-PASS**（4 份 findings 存在 + LANE-x 数字头 + bash -n 造坏阴性对照；`bash .pi/plans/2026-12-09-仓库整理/gate.sh` 可复跑）。
- 硬约束遵守：INDEX.md/TASKS/PITFALLS/versions/patches/AGENTS.md/.pi/AGENT-OPS.md 零改动；禁改豁免件（cell-egress-proxy.sh、t113-*/wcn7861-*、第七十轮 plans）零触碰；未 commit/push/rm；未启后台进程；设备操作全部 `device-lock.sh -w 60` 前台（3 次取证均 free→acquired，无 SKIP）；未重跑 `vk-identity.py`。

## Lane A 脚本整理

**结论数字**：工具面 541 件（scripts 424 sh + 117 py）；死脚本 30（全仓 0 引用 = 0，全部只剩历史目录引用）；重复组 6；`bash -n` 错 **0**（554 sh 全扫）；缺 --help 103/541；sh 缺 set -e 净 297/410。已修 0（无语法错可修）；已移 5（scripts/tools 下 5 个 `__pycache__`，672 KB → `.pi/trash/2026-12-09-repo-hygiene/lane-scripts/`）。

**check-doctor §6 漏判根因**（新发现，实证）：`static-scan.py` ①「被历史文本提过 = 活」（30 件全有 reports/PITFALLS/HISTORY 引用）；②扫描面仅 `scripts/[^/]+\.sh`（doctor/、子目录、全部 .py 不判死，30 件里 9 件掉缝）；本 lane 30 件里 25 件在其 inventory 里是 `HIST-ONLY` 而非 DEAD。

**高优建议（未执行）**：B 类 4 件（`device-ctl-selftest.sh` 头注称被门调但门内 0 命中——文档自相矛盾，最高优；`lib-dump-verdict.sh`、`droidloom-composer-diff/{calls2,rel}.sh`）；C 类 7 件活手工入口缺注册点（`serial-console.sh`、`gate-matrix.py` 等，补受管指针不删）；E 类 4 件已被取代（`droidloom-57-upgrade.sh` 等，加 RETIRED 头注）；F 类 13 件一次性轮次件（结论已落 reports，RETIRED+归档）；重复组 1 = droidloom 7 版 upgrade 脚本 Jaccard 0.59–0.98；组 2 = `.pi/plans` 123 份轮次 gate.sh 无回收机制；组 6 = `serial-*` 10 件同职能（真源 serial-tap.py）。G 类 `gpt-restore-tb322fc.py` 勿删，需注册。

## Lane B 文案/文档整理

**结论数字**：扫 2350 篇；死链 8（真死链，另有 106 条「设计性出仓/外部路径」不计）；过期口径 5；重复段 0（机械命中逐条判为有意）。**已修 8 处 / 5 文件**（死链精确修，目标先 `ls`/`git ls-files` 验过）：`RUNBOOK-BRINGUP/LINUX-STATE-REPRO.md:335`、`.pi/agents/uefi.md:14`、`.pi/reports/disk-audit-2026-11-15.md:98,179`、`.pi/plans/2026-10-10-E4a-FIX1-DT.md:113`、`.pi/memory/MEMORY.md:12,18`；改后 docs-health 0F/0W、doctor §7/§8/§13 全绿，`LIVE moved` 54→47。

**门盲区（新发现）**：§13 `check-doc-assets.sh` 是唯一查 backtick 路径的门，但 token 前缀表不含 `../`、`backup/`、`.pi/` 其余子目录；扫描面不含 `TASKS/HUMAN.md`、`RUNBOOK-BRINGUP/**`、`PROGRESS.md`、`.pi/**` —— 本轮 8 条里 3–4 条正从这两缝漏过。

**高优建议（未执行，多为禁改面/需裁决）**：P0「已出仓件」在活文档里的统一写法（54 条直写旧路径，账/回滚副本已有，缺口径，需上层定）；P0 门禁扩面（`PAT` 加 `../|backup|.pi/`，`default_files()` 加 HUMAN/RUNBOOK/.pi 面，先补 allowlist 再开闸）；P1 `mail-io.md:18`/`TASKS/HUMAN.md:51` 旧 send-mail 路径（#871 族）、`TASKS/dim/D6.md:7` 目录名错；P2 `DEVICE/README.md:98`「现役 vk192」措辞过期等。

## Lane C 源码整理

**结论数字**：orig/rej 残留 4（`*.orig` 2 tracked、`*.rej` 0、`patches/*.bak` 2 未跟踪已移）；临时树 0（唯一目录级生成件 `patches-userland/phoc-ime-popup-20261129/probe/gen/` 为 tracked，只登记）；build 可归档 6（未登记 repo-boundaries、无引用、可再生）；wt/ 健康（1 快照，0 陈旧 worktree）。**已移 7**（5 × `.o` + 2 × `.bak`，其中一份 .bak 与 tracked 件 md5 相同 = 零信息损失）→ `.pi/trash/2026-12-09-repo-hygiene/lane-src/`（MANIFEST.md 含还原命令）。被引用面全部只登记不动：patches-userland 14 脚本引用、patches/upstream 被 doctor §42/s38 引用、`wt/t84-rotation-suggest` 被 rotate-suggest-test.sh 硬依赖。

**建议**：2 个 tracked `*.orig` 删除（`patches-userland/**`、`patches/local/**` 各 1）；`build/` 6 件按 `versions/repo-boundaries.tsv` 流程归档；`probe/gen/` 加 .gitignore 或删后由 wayland-scanner 重建。

## Lane D 编译情况整理（重点）

**结论数字**：① 三列对齐 **FAIL（12 行里 1 行错）**——**在机内核本身三列 PASS**（uname+build stamp ↔ 台账 kbin `b0af85aa7943`=vk200 行 ↔ 设备 `boot_b` 整分区 sha `7bb214c4…`，前 85848064 B = `backup/out-history-20261205/boot-elden-vk200.img` 字节同一）；FAIL 行 = `(unversioned)`↔`out/boot-elden.img`：实物实为 **T101 `lts72-dsc-20261203` 实验内核（7.2.15-sm8750+）**，不是台账写的 vk199 payload——本 L1 独立复核 sha256（`2c876cf89ac6…` = lts72 件逐字节相同）证实。成漏网原因 = `vk-identity.py:749` 显式排除 (unversioned) 行 + `build-boot.sh:123` 用 `cp -a` 保留源 mtime（内容换了账面无痕）。② 过时/错误构建命令残留 **8 处**（现役 7 处/4 文件：`deploy-v4l2loopback.sh:64` 裸 `-j26` 绕 kbuild、`rambuild.sh:244` source 了 env-build.sh 却不用 kbuild()、`gunyah-rm-bringup.sh:25`、`gate-upstream-dtbs.sh:336/374/384`、`gate-board-dts-pure-upstream.sh:279`；死 1 处 `sd-variant-build.sh`）+ 入口漂移 2 点。③ check-doctor §5 FAIL=0/WARN=6，但在机内核的构建树不在盘（复现缺口，geekidos-linux 缺失）。④ 设备 **OK**：无编译进程/构建 timer/failed unit/bash_history 构建命令；`/lib/modules` 9 个 UTS 目录仅 1 个有效（清理建议 P2）。

**高优建议（未执行）**：P0-1 修正 `versions/vk-kernel-identity.tsv` 的 `(unversioned)` 行（禁改面，需父会话/人工）；P0-2 `build-boot.sh:123` 改 `cp` 去保 mtime + doctor §5d 加 (unversioned) kbin 实测对账；P1-1 七处现役 make 改 `kbuild()`/补 build-slot；P1-2 `INDEX.md:57` 身份句两处口径不精确（分区 sha vs 镜像文件 sha）；P2-1 在机内核源码树复现缺口二选一（恢复 slim bundle / 标「永久不可复现」）。

## 给父会话的处置建议（≤10 行）

1. **必须进 TASKS**：D-① `(unversioned)` 台账行失真（在机≠默认产物名上的件）+ `build-boot.sh cp -a` 修法 + doctor §5d 对账门；A-§6 的 `device-ctl-selftest.sh` 文档/门不一致；「已出仓件指针统一写法」与 check-doc-assets 扩面（先 allowlist 后开闸）。
2. **建议进 PITFALLS**：「只凭 uname -r 不可判定内核身份（同串 12 行 4 kbin，须 build stamp/kbin）」；「cp -a 保 mtime 使 (size,mtime) 缓存判据被骗」；「static-scan.py 死脚本判据两处漏（历史引用=活、扫描面仅顶层 .sh）」。
3. 建议人工/父会话执行的禁改面修：`vk-kernel-identity.tsv` 行、`INDEX.md:57`、`AGENTS/AGENT-OPS` 内 3 处死链；设备 `/lib/modules` 旧 UTS 清理（P2，先确认无 kexec 回滚需求）。
4. 七处绕 kbuild 的脚本改造可拆成下一轮小任务，逐文件做，先改 `deploy-v4l2loopback.sh`（唯一会撞在机内核并发面的）。

## 已执行改动总账（全部有 before/after）

- Lane B 精确 edit：5 文件 8 处死链（上表 §Lane B，`git diff --stat` = 7+/7-）。
- Lane A 移件：5 个 `__pycache__`（672 KB）→ trash。
- Lane C 移件：7 件（5 `.o` + 2 `.bak`）→ trash（MANIFEST.md 可还原）。
- Lane A 语法修：0（bash -n 全绿，无事可做）。
- 其余全部为建议（lane 报告内带优先级与精确 patch/命令片段）。
