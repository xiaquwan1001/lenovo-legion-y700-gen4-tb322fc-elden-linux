# PLAN: 2026-12-10 第七十三轮 — Mobian 动向/7.3 rebase 预演 · T114 上游成品 · phosh 管线判读 · 通信闸门 · T120 最小修

用户交办（2026-12-10 14:2x CST，逐字）：「核实进度，规划任务并派发。需要关注：1.mobian上游动向；2.✖ Pipeline #1161145 has failed! 3.上一轮用户建议的部分草案；4.邮件io；5.其他任何待办」。

L0 开工读数（本轮现查，见 `reports/round-73-summary-20261210.md` 生成前）：
- HEAD `f266480973`，工作区 clean；`check-doctor` **FAIL=0 WARN=22**（存量）。
- 设备在线 Linux `7.3.6-debug-vk189-suspend-ga6726a2def8f`；`adb` 侧只有他人机（禁写）。
- 主机负载 4.42（Limbus 197% CPU）、build-slot 已预约 22/26（可用 -j4）、mem 可用 16 GB。
- 12-10 已有 1 封实发（B14 回 Konrad `01:14:13Z`）⇒ 今日频门口径已用，本轮**零外发**。

## 1. 已核实的对外事实（L0 现查，lane 不必重推）

| 项 | 读数 | 出处 |
|---|---|---|
| Pipeline **1161145** = `failed` 的性质 | **陈旧件**：sha `ba689419f4`（改 commit subject 前的旧提交），唯一失败 job = `commit-log-check`（`7496772` script_failure，2026-12-08T01:05:10Z，错误原文「Commit description in commit message subject should be properly Capitalized」）；该 sha 已被 force-push 取代 | `GET /projects/41528/pipelines/1161145`（fork `xuqianhui1001/phosh`） |
| 替代管线 | **`1161994`**（sha `aed8d787f6`）= 18 success / 0 failed / **2 manual**（`abi-compliance-checker`、`unit-test:native-alpinelinux-edge`）；MR `!2018` `state=opened`、`detailed_merge_status=unchecked`（因 manual job 未跑） | 同上 `pipelines/1161994/jobs`、`World/Phosh/phosh!2018` |
| Mobian 上游动向 | per-device 分支已整体迁到 **7.3**（`mobian-{sdm845,sdm670,sc7280,sm6350}-7.3` 最新到 **7.3.8**，12-06/12-07；7.2 线停在 11-01/11-02）；**新增 `mobian-milos-7.3`**（`Linux 7.3.7`，11-30 建）+ 新 draft MR **`!65` `7.3-milos`**（12-05，0 评论）、`!63 7.3-sm6350`、`!56 6.18-sm7150` | salsa API `projects/88694/branches`、`merge_requests` |
| issue **#61** | 仍 `opened`、`user_notes_count=3`（全部我方，末条 12-07T12:52Z）⇒ **维护者零回复 6 天** | salsa API `issues/61/notes` |
| 我方 fork | `xuqianhui/qcom-linux` 只有 `mobian-sm8750-7.2`（`064079b8`，12-03）、最后一次 pipeline `1229766` success（12-04）⇒ **无回归** | salsa API |
| 邮件 | 12-09T22:35Z 之后**无新的我方线程来信**（关键词扫 1159 封，最新匹配仍 12-08 那批；最新一封全箱 = 12-09T23:49 无关帖）；`send-log` 最新 = B14 `2026-12-10T01:14:13Z` | `scripts/mailctl.py --json inbox --days 2 --limit 4000` → `/tmp/inbox-now2.json` |

## 2. lane 表（文件面互斥；本轮无设备 lane、零外发、零 push）

| lane | 域 | 标签:模型 | 允许写的文件面 | gate |
|---|---|---|---|---|
| **a** | Mobian 动向盘查 + 7.3 迁移证据 + issue #61 追评稿（**不外发**） | researcher:custom.ustc-pool/ustc-dsf | `reports/mobian-upstream-survey-r73-20261210.md`、`out/mobian-r73/**` | `gate.sh --lane a` |
| **b** | `mobian-sm8750-7.3` **本地 rebase 预演**（不出网推送、不 build 整核） | worker:custom.ustc-pool/ustc-glm | `~/elden-cache/build/replay-20261129/pristine-7.2.15`（只新建分支）、`out/mobian-r73/rebase/**`、`reports/mobian-7.3-rebase-preflight-r73-20261210.md` | `gate.sh --lane b` |
| **c** | **T114 上游化成品**：phoc 上游形状补丁 + issue 正文 + MR 正文 + 可编译验证 | impl-worker:custom.ustc-pool/ustc-qwen | `patches/upstream/phoc-osk-activate-intent-20261210/**`（只增）、`out/phoc-t114-upstream-r73/**`、`reports/phoc-t114-upstream-r73-20261210.md` | `gate.sh --lane c` |
| **d** | phosh 平台面判读：`!2018` 状态/评审、manual job 是否值得 play、`#1165`/`!2013`/`phoc#125` 与 `H25/H26` 待裁项现态 | researcher:custom.ustc-pool/ustc-dsf2 | `reports/phosh-pipeline-r73-20261210.md`、`out/phosh-r73/**` | `gate.sh --lane d` |
| **e** | 通信闸门：收信分诊 + 12-11→12-21 逐日频门复核 + aw88461 三封回信齐备度 + CALENDAR 更新建议（**零外发**） | mail-io:custom.ustc-pool/ustc-dsf | `out/mail-r73/**`、`reports/d10-monitor-r73-20261210.md`、`out/mail-20261209/**`（只读为优先，必要时只改尾注行） | `gate.sh --lane e` |
| **f** | T120 最小修：phosh 抽屉 handle 几何 / 展开态 `drag_mode` 出件（**不部署**，只出补丁 + 判据 + 编译） | worker:custom.ustc-pool/ustc-glm | `patches-userland/phosh-T120-drag-r73/**`、`out/phosh-t120-r73/**`、`reports/phosh-t120-drag-r73-20261210.md` | `gate.sh --lane f` |

**禁止面（全部 lane）**：不 `git push`、不 `git commit`（L0 统一提交）；不改 `INDEX.md` / `TASKS/**` / `PITFALLS/**` / `AGENTS.md` / `versions/**` / `out/mail-20261209/CALENDAR.tsv` 的**日期行**（只允许追加尾注或写建议文件）；不改别的 lane 的文件面；**不写设备**（ssh 只读命令也先问 L0，本轮不派设备 lane）；不建可见窗口（`vscreen` 唯一入口）；**零外发**（邮件/MR/issue 评论一律不投）。

## 3. lane 任务书要点

### a — Mobian 动向 + 追评稿
1. 现查（salsa API，CERNET IPv6 出口 `curl -6 --noproxy '*'`，token 见 `~/.config/pi-auto/tokens.env` 的 `GITLAB_TOKEN_SALSA`）：
   `Mobian-team/devices/kernels/qcom-linux` 全分支矩阵（名/最后提交/内核版本）、`merge_requests?state=opened&per_page=50`（谁在改什么）、
   `Mobian-team/packaging-tools`（模板是否变更：`ci/` 下 `*ci.yml` 最后提交）、issue #61 现状（若维护者已回，**立刻**把原文摘进报告并标 STALE）。
2. 解剖 **`mobian-milos-7.3` / `wip/tiol/7.3-milos`** 作为「新设备入 7.3」的**唯一现成范本**：`debian/` 全清单、`debian/config/<dev>.config` 与 `mobian.config`/`debian.config` 的关系、
   `debian/README.<dev>-linux`、`Source:` 命名（`linux-7.3-<dev>`）、`d/changelog` 版本串、`gbp.conf` 是否有差异、树内 payload 还是 quilt。**逐条给文件路径 + 行号/原文**。
3. 结论必须落成三句可执行判据：① 7.2 还是 7.3（带证据）；② 分支名（`mobian-sm8750-7.3`？）；③ payload 形态（树内 vs quilt）。
4. 出 **issue #61 追评草稿**（≤20 行，含 AI 披露、只问还剩什么没答、附「我们按 7.3 per-device 形态准备好了」一句），存 `out/mobian-r73/issue-61-followup-draft.md`；**不外发**。
5. 报告落 `reports/mobian-upstream-survey-r73-20261210.md`：每条事实带「命令 + 原始输出摘录」。

### b — 7.3 rebase 预演（本地）
1. 树 = `~/elden-cache/build/replay-20261129/pristine-7.2.15`（12 GB，**不要**动 `mobian-sm8750-7.2` 指针；新建分支 `wip/mobian-sm8750-7.3`）。
2. 取上游 tag：先查 salsa 上 `v7.3.8` 的 peeled sha（`repository/tags` 或 `refs`），再
   `timeout -k 30 2400 git fetch --no-tags ssh://git@salsa.debian.org/xuqianhui/qcom-linux refs/tags/v7.3.8:refs/tags/salsa-v7.3.8`（历史实测首次 300 s 会超时，必须 ≥1800 s；**用 `auto_bg` 或分段跑**）。
3. 把 tag 之后**全部 6 枚自有提交**按 `git cherry-pick -x` 重放（L0 2026-12-10 订正：原写「3 枚」漏了 payload 基座 `63b11105`）：
   `63b111053ec5`（elden payload v2 基座）→ `af711f67`（DSI PHY）→ `fa13c024`（dirty-16 续 + iris 7.3-API 适配）→ `48bccc69`（debian/ 22 文件）→ `064079b8`（debian/watch 7.x，按 7.3 模板去重）→ `ea73ed5609cf`（panel nt36536，7.3 上应撤销「drop DSC flag」半句）；
   冲突逐个记录「文件:行 + 裁决 + 理由」；后两枚允许改内容但必须在报告里逐条写明原 commit 与为何改。
4. 判据：① 分支上 `git log --oneline` 形状（base + 3）；② `git diff --stat salsa-v7.3.8..HEAD` 尾行与 7.2 期基线 `salsa-v7.2.15..48bccc69` 的 184/`+41197 −719` 对比（差异必须逐条解释）；③ `debian/changelog` 版本串与 milos 范本一致。
   **不做**：不整核编译（本轮资源不够）、不 push、不动 7.2 分支。
5. 报告 `reports/mobian-7.3-rebase-preflight-r73-20261210.md`（含「下一手就是 push + MR」的清单与风险）。

### c — T114 上游化成品
1. 输入：`patches/upstream/phoc-osk-activate-intent-20261210/{README.md,proposal.md,check.sh}`、本机实现 `patches-userland/phoc-t114-tap-r72/`、读数 `reports/phoc-t114-tap-r72-20261210.md`、定因 `reports/ux-ime-line-r72-20261210.md` §①1。
2. 产出：
   - `0001-*.patch`：**上游形状**（对 phoc `main` 0.59.0 基线；能复用 `PhocGesture` 就复用，别自造并行框架；不改 `im_activate()` 语义；commit message 按 `upstream-kernel-style` 口径只写直接相关内容、不出现机型名）。
   - `issue-body.md`（≤25 行）+ `mr-body.md`（≤30 行）+ `SEND-PLAN.md`（投递三步与门的清单）。
   - `check.sh` 必须能对**新补丁**跑：`scripts/msg-style-check.py`（含产品名/空话词表）+ `git apply --check` 到干净 phoc 树 + `gcc -fsyntax-only` 或 chroot 编译。
3. 编译验证：`sudo -n /usr/local/sbin/elden-chroot-build <phoc 树> --name phoc-t114up -- <meson 参数>`（**先** `build-slot take y700-elden:phoc-t114 --jobs 4`，结束 `drop`）；拿不到槽位就降级为宿主 `-fsyntax-only` 并**如实 SKIP 编译项**。
4. **不外发**：phosh/phoc 面的回帖口径等 `TASKS/HUMAN.md` H25 裁定（researcher lane d 会读数）。

### d — phosh 平台面判读
1. `World/Phosh/phosh!2018`：最新评论者/时间、`head_pipeline`、`detailed_merge_status` 与 `unchecked` 的成因；`!2013`（closed）、`#1165`、`phoc#125` 各自「谁在等谁」。
2. 判读 `abi-compliance-checker`（job `7503413`，`rules: when: manual` 且无 `allow_failure`）⇒ 它在 MR 合并检查里是否**真的阻塞**；给出「play / 不 play」建议 + 若 play 的耗时与失败风险（可只读 `meson` 配置，不真跑）。
3. 读 `H25`/`H26` 两个待裁项在仓内的最新状态（`TASKS/HUMAN.md`、`reports/phosh-phoc-follow-r69-20261209.md`、`TASKS/next/T35.md`、`T85.md`），写「现在能替用户省掉哪一步」。
4. 报告 `reports/phosh-pipeline-r73-20261210.md`；**不改 MR、不发评论**。

### e — 通信闸门（零外发）
1. 收信分诊：`mailctl.py --json inbox --days 2 --limit 4000`，只报与我方线程相关（关键词同 r72），人类/机器人分开计数，逐封给「要回？/动作」。
2. 发送闸门复核：对 12-11 → 12-21 **逐日**跑
   `python3 scripts/send-rate.py --check --to … --cc … --series … --date <day>`（订单在 `out/mail-20261209/CALENDAR.tsv` + `.pi/pending/ledger.jsonl` B17/B21/B16/B15），
   产出「哪天能发哪封」的真表；**不许**假设，全部 rc 现取。
3. `patches/upstream/aw88461-followup-20261210/` 三封回信 + 10 枚补丁的**齐备度复核**：`check.sh`/`msg-style` 门现跑，`send-preflight.sh` dry-run 一次（不 `--send`），列出「缺哪件才能发」。
4. 报告 `reports/d10-monitor-r73-20261210.md` + 日历建议 `out/mail-r73/calendar-proposal.md`（L0 决定是否写进 `CALENDAR.tsv`）。

### f — T120 最小修（不部署）
1. 输入：`TASKS/next/T120.md` 定因（`phosh:src/home.c:159,178-188` handle 值、`home.h:16` 15 px、`home.c:170-175` 展开态 `drag_mode=NONE`；`layer-shell-effects.c:1362/1424`）。
2. 只做**一处**最小改：让鼠标能从顶栏/底栏把手拖动抽屉（建议 = 折叠态 handle 带对 pointer 放宽 + 展开态给出新的 `drag_mode`，具体以实现可行性为准），改动 ≤40 行、不新增 gschema key。
3. 产物：`patches-userland/phosh-T120-drag-r73/0001-*.patch`（干净基线 apply 通过）+ 编译（`-Dtests=false`，走 `elden-chroot-build`，`build-slot` 先 take `-j4`）+ 判据脚本 `scripts/t120-drag-probe.sh`（三态 + `--selftest`，能造红）。
4. **不部署**、不重启会话；报告写清「上机验收所需的两个动作 + 回滚命令」。
5. `T124`（GPU 挂死）本轮**不开 lane**：需 ≥30 min 真实使用守候，已确认无主机会话可用；L0 在收口写进 HUMAN。

## 4. 收口（L0）
- `gate.sh --all` 独立复跑（L0 自己跑，不采信 lane 自报）；只核廉价锚点：报告存在/关键数字能复算/门自证。
- 回填：`TASKS/next/{T41,T106,T114,T120}.md`、`TASKS/HUMAN.md`（新人工门）、`INDEX.md` §0 一行、`TASKS/NEXT.md` §4 指针块。
- `check-doctor` FAIL=0 才收尾；WARN 逐条归类。
