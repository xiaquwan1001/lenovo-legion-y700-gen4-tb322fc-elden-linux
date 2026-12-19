# AGENT-OPS — agent 行为与开发规范（唯一入口）

> **本文件是「agent 该怎么做事」的唯一入口。** 项目描述见根目录 `AGENTS.md`；技术踩坑/经验见 `PITFALLS/README.md`；
> 并发细则见 `.pi/CONCURRENCY.md`；设备上机步骤见 `RUNBOOK-BRINGUP/README.md`；状态/进度见 `INDEX.md` → `TASKS/README.md`。
> 领域层事实与档案证据不被本文件复述，只被引用。
> 状态：2026-10-06 立；同日用户定**自主优先**口径（风险先备份，异常才上报）。

---

## 0. 开工三件事（2026-11-14 立，硬规则）

**每次开工先把这三件做完再动手；不允许"先干活再说"。**

1. **核实最近 2–3 轮会话进度 vs 文档**：`scripts/recent-sessions.sh 3`（收尾结论 + 证据指针）
   加 `ls -t */sessions/*.md | head -3`。**不一致时以会话里有实测证据（命令 + 原始输出）的那条为准**，
   并**顺手把文档改成一致**（同一个提交内改完，不留两套说法）——具体裁决规则见 `INDEX.md` §2「时间序裁决」，
   **阅读顺序与权重**见同节「入口阶梯」（最近会话 = 第 1 位，`reports`/`archive`/`SESSIONS`/`PROGRESS` 只作沿革）。
2. **先查本地既有结论**（PITFALLS 零号纪律 1）：引导链/反复出现的问题先 `grep` `PITFALLS`/`archive/topics/`/`.pi/skills/*/references/`；
   命中则本轮只做「确认或推翻」，不从头重推。
3. **确认设备与网络现态**：`DEVICE/README.md` §1.1 首条（在机内核/槽位）+ `adb devices`/`fastboot devices`/`ip route`。
   宿主网络断/设备不在机 = **先标记阻塞**，不反复试错（全局硬规则 1/3）。

**这条规则为什么是硬规则**：2026-11-13…14 实测过多次「文档写 A、会话里已实测为 B」，
由人肉发现再回头改；每轮代价是几十分钟考古 + 一次可能基于旧结论的设备实验。
门：`scripts/check-doctor.sh` §15 比「`INDEX.md` §0 核对日期」与最近会话证据日期，落后就 WARN。

---

## 1. 执行原则（自主优先；风险就备份；异常才上报）

**默认：agent 先自主执行。** 不再逐条请示，也不再把「谁执行」按动作类别禁止。
判据顺序：**是否会破坏当前可用系统 → 是否已备份 → 是否可回退 → 是否可观测**。

| 情形 | 行为 |
|---|---|
| 主机侧一切（构建/打包/编译/静态分析/检索/脚本/基准）+ 设备侧只读探测 + **常规设备写操作**（含 fastboot/EDL、分区/槽/固件写入、经 `scripts/device-lock.sh` 的串行访问） | **直接执行**，不必逐条请示 |
| **有写坏风险的写入**（分区/GPT/boot 槽/dtbo/vbmeta/固件，以及任一次 `fastboot` 写前） | **先备份**（将覆盖分区 + GPT 双表 dump + 记录回退路径；**备份手段 = 设备侧 `dd if=/dev/disk/by-partlabel/<part>` 后取回 / 官方线刷包解出 / EDL 读回——本机 ABL 无 `fastboot fetch`，`PITFALLS` #290**），**再执行**；写后读回校验 |
| **物理上必须人做**（按键组合进 fastboot/EDL、插拔线缆/耳机、断电、EDL 短接） | 停下，给精确步骤与预期现象，**请用户操作**（agent 无法代做） |
| 执行中出现**超出预期的错误**（失败模式与 `PITFALLS`/`RUNBOOK` 已知项不符、设备不回退、无可用通道、反复重启） | **停止重试**，保留现场（日志/slot/镜像 hash），给用户可执行的检查/恢复步骤 |
| 凭据/账号/权限/隐私 | 属外部干预，直接上报用户（全局 `~/.pi/agent/AGENTS.md`「硬性规则」第 2 条，不在本仓库） |
| **权限/交互终端缺口**（`sudo_exec` 报 requires an interactive session、命令不在 NOPASSWD、需密码/交互终端） | **立即停止并上报用户**；不得用旧镜像/旧产物/旧报告命令/降级通道绕过（2026-12-19 #948–#950） |

- **「预期」的基准** = `PITFALLS` + `RUNBOOK` 的已知失败模式；与此不符即升级到用户。
- **★设备写授权默认开（2026-12-13 用户原话：「可以安装。设备写授权默认开。」）**：装包（`apt-get install`）/部署文件/
  重启服务/重启会话**不再逐次请示**（= 上表「常规设备写操作」那一行）；仍需人 = 物理动作（按键/插拔/断电）与
  **真手指演示类验收**（手势/框选，`PITFALLS #760`）。回退动作必须同轮写进报告（装包 = `apt-get remove`，部署件 = 旧件路径/sha）。
- **一次正反判断**（全局硬规则见 `~/.pi/agent/AGENTS.md`「硬性规则」第 6 条）：同一失败不反复试错；先诊断基础设施（限流/代理/网络）。
- **fastboot 拆单条**：该机对批量/连续命令容错差，命令逐条跑（技术事实，见 `PITFALLS` #3）。
- 用户自订底线已按 2026-10-06 指示放宽：**自主执行优先**；原「复杂刷写/GUI 由用户操作」不再是硬边界。

---

## 2. 设备安全纪律

- **不跨容量档复用 GPT 二进制**；每单元现 dump（`scripts/gpt-dump.sh`），手术读实际 GPT 参数。
- 动分区/刷写前：备份将覆盖分区（**设备侧 `dd` / 线刷包解出 / EDL 读回；`PITFALLS` #290**）+ GPT 双表 dump；**写后读回校验**（不看「传输完成」）。
- 默认只动 **b 槽 + LUN0 GPT**；`fastboot --set-active` 属写操作，按「先备份 GPT + 记当前 slot → 再执行」处理（不再绝对禁止）；恢复步骤见 `RUNBOOK-BRINGUP/README.md`。
- 覆盖 a 槽前确认真机对照取证已归档（2026-10-11 主体已采，指针 `TASKS/README.md §5` Q5）；回收 Android 专属分区需 G1 全绿 + EDL 备份在手。
- **零写盘优先** `fastboot boot`；严格区分 **`-ram` 纯 RAM 变体（无桌面/服务）** 与**持久变体（RAM 内核 + 磁盘根）**——功能/服务级测试必须用持久变体（`PITFALLS` #92/#93）。
- **设备窗 = 一笔事务**：`scripts/device-job.sh run <id>`（spec 在 `.pi/device-jobs/*.json`；**整笔持 device-lock**、
  逐步 `timeout -k`、逐步落 `out/device-jobs/<id>/<ts>/journal.jsonl`、失败可 `--resume` 续跑、`--dry-run` 只打印）。
  L0 不再逐条手敲上机步骤；`pre` 任一断言失败即整笔不执行（不动设备）。真读两笔现成件：
  `20261204-readonly-sample`（只读最小闭环）、`20261204-quick-verify`（只读回归，屏熄屏时截图项会红＝真实设备态）。
- **入口优先 / 少走 EDL**（2026-12-18 a 槽流程退化复盘 = `reports/android-aslot-process-regression-20261218.md`）：设备写操作先查 `scripts/` 既有入口（`slot-switch.sh` / `linux-gpt-apply.sh` / `gpt-slot-*.py` / `recover-lun4-slotguid.sh` / `to-fastboot.sh` / `edl-peek.sh`）；**能用 fastboot 完成的不进 EDL**；一次性刷写脚本禁只落 `out/`（须入库 `scripts/` 或 `reports/artifacts/`）；`out/`、`backup/` 下归档 `.img` 禁跑原地改写工具（`fsck.f2fs -l` 会改写镜像、硬链接会连带毁两件）——先操作副本。
- **会话接力也要收尾**：`session_handoff`/收工前不要求跑全量 `close-txn`，但至少确认本轮产物已落盘、`reports/` 新报告有指针、`scripts/check-doctor.sh` 本域无新增 FAIL；未收尾项写进 brief（不许把 dirty/未入账推到�下一轮"设备复位后"）。
- **封装脚本**：主机侧构建/打包脚本可跑；**刷写/EDL 命令一律拆单条**（该机对批量/连续命令容错差，见 `PITFALLS` #3）。
  **进 fastboot 的首选路径 = `ssh elden-root 'sync; systemctl reboot --reboot-argument=bootloader'`**
  （★2026-11-24 实机：现役根 systemd 257 **移除了 reboot 位置参数**，`systemctl reboot bootloader` 报 `Too many arguments.` 且设备不动；
  唯一实现 `scripts/lib-soft-bootloader.sh` 会探测 systemctl 能力自动选形态）（`PITFALLS` #712，2026-11-23 同启动内对照实测；
  **不需要** vendor RESTART2 钩子，无钩子的 vk192 上也 ~21 s 进 fastboot）。唯一实现 = `scripts/lib-soft-bootloader.sh`
  （`soft_to_bootloader [wait_s]`；`scripts/to-fastboot.sh`、`slot-switch.sh`、`q26-recheck.sh`、`arm-window-hunt.sh`、
  `n5b-vk64-death-rate.sh` 都 source 它）。**`PITFALLS` #690/#701 的「无钩子 ⇒ 软路径不存在 / 只能物理键」已作废**，
  别再写 fail-closed 门。`reboot2 bootloader`、`cycle.sh --fastboot/--soft`（sysrq 暖复位）仍不使用；
  `eldroid-bootctl` 已随 Alpine 根退场（现役根无 python3）。
  **软路径真失败才转手工**：长按电源 10 s 断电 → 音量下 + 电源进 fastboot（用户 2026-10 实操记录，`.pi/memory`）；停手判据 = 发出后 25 s 内 `fastboot devices` 空 +
  `lsusb` 无 `18d1/05c6/1d6b` + SSH 不通 ⇒ 停，不重试，请用户长按电源断电。

---

## 3. 研发纪律

- **先查本地既有结论**：引导链（BL/AVB/降级/GPT/EDL）及反复出现的问题，先 `grep` 技能 `references/` + `archive/topics/` + `PITFALLS`；命中则本轮只做「确认或推翻」，差量重推（`PITFALLS` #87）。
- **判据在设备侧**：主机侧构建/编译/能进 BDS 一律只算「未上机验证」；**无设备证据不得写「已修复/已解决」**（`PITFALLS` §0 纪律 4）。间歇性故障**单次样本无效**（须同口径量化 + 单变量 + 长时窗）。
- **上机结论必须落 record**：一次设备实验 = `scripts/trial.sh` 一条机器可读记录（`reports/trials/`）；**无 record 不得写 verdict**；`--reset` 类型必填（`por`/`cold`/`warm`），复位敏感问题（如 Q28）禁暖复位样本。构建产物身份由打包前硬门 `scripts/assert-kernel-sane.sh` + `check-doctor §5e` 保证。
- **设备验证统一入口 = `scripts/device-ctl`**（`wait-ssh / grab / windows / assert-window / assert-color / ps / tap / swipe / arc / key / type / unlock / a11y-dump / a11y-act`）：
  取锁（`lib-device-lock.sh`）+ `timeout -k` + `out/device-ctl/<ts>/cmd.log` 一体，`--dry-run`/`--selftest` 离线可验。
  新脚本不得再手写裸 ssh 轮询、grim 失败唤醒逻辑（唯一实现 = `cmd_grab`）或坐标盲点：能用 `assert-window`/`assert-color`/`a11y-*` 断言的就不用「人看」。
  **语义不得降级**：`grab` 成功 ≠ 桌面正常；`assert-window` 只证 toplevel 存在 ≠ 输入链通（`TASKS/next/T80.md`、`PITFALLS #799`）。
  **设备写文件一律 `device-ctl put <src> <dst>`**（scp→`.dctl-new`→两侧 sha256 比对→原子 mv→复核；0 字节源直接拒），读回用 `get`；**禁** `ssh 'cat > f'`（`ssh -n` 不转发 stdin ⇒ 静默写空文件，`PITFALLS #800`）。
  **日常一次过 = `scripts/device-regression.sh --quick`**（9 项只读，5.8 s；`--ui` 加 GTK4 行激活项；退码 0/1/3 + `--json`），别再逐条手敲。
- **报告必须被引用**：新落盘的 `reports/*.md` **不得成为孤儿** —— 至少从对应角度的 `README.md`
  （如 `TASKS/README.md` §5 的 Q 行）或 `PITFALLS` 条目链过去；否则结论会随文件沉底
  （2026-10-15 实例：`archive/20261219-reports-old/q24-causal-audit-20261015.md` 既未入 git 也无人引用）。
- **入库前门**：`.githooks/pre-commit` 会跑 `scripts/check-doctor.sh --staged-fast`（§7 入口文档
  完整性 / §8 索引↔磁盘对账 / §9 SESSIONS 快照 / §10–§11 / §13–§14，实测 ~0.4 s）。
  **§12（驱动模块化 config 门）不在这一档**——它与文档/索引提交无关，却要跑两遍 `make olddefconfig`
  （旧版正是它让每次提交白付 3.2 s）；手改 `.config` 由收尾轮**全量** doctor 兜住。
  **提交被拦时先修，不要习惯性 `--no-verify`**；确需绕过用 `ELDEN_HOOK_SKIP=1`（如大批量归档搬迁）。
  收尾仍要跑**全量** `scripts/check-doctor.sh`（并发子门，稳态 ~1.4 s；见 `archive/20261219-reports-old/script-audit-20261105.md`）。
  > 2026-11-27 复测现值：30 子门规模下旧数已失效（争用口径实测 full 24.1 s / fast 12.3 s，同机另有
  > lane 占 -j22）；同日门禁改造后（§24 廉价结构指纹路径 + §28 selftest 桩 + §27 verify 并发）：
  > full **14.5 s**（load1=35）／fast **3.0 s**（load1=35）；idle: not-measured。逐子门秒数与软阈值
  > WARN（fast>5 s／full>10 s 只 WARN）已打进 doctor 输出与 `--json`（secs/total），防止再次静默回归。
- **归因分层**：报「驱动/内核坏」前先分清 initramfs/rootfs 打包（C）与用户态配置（D）（`PITFALLS` #115）。
- **提交+推送绑定**（2026-11-26 用户定，硬规则）：本地 commit 后**必须同轮推送**（github + origin 双远端），不留领先提交过夜——背景 = 本机多次资产丢失事故（`build/`、`m1/*` refs 未随迁等）。收尾门含「`git log --oneline @{u}..main` = 0」。批量积压时按主题分批推（每批推送前后对账 hash）。
- **主线优先**（服务上游化）：厂商私有 compatible 先找主线等效驱动，只补 DT/config/固件命名；主线没有则分「架构性不可做 / 私有 / 可自研」，只立第三类。
- **上游化三问门**（写代码前）：① 有对应主线子系统 → 必须用其框架；② 有同类芯片驱动 → 复用/扩展而非新写；③ 硬件事实进 DT/数据表、软件策略才进 C。红线框架表、违例清单与下游隔离清单见 `archive/20261219-reports-old/upstream-policy-20261013.md`。
- **一次正反判断**：同一方案/推理/建议只做一次正反判断，不重复论证（正文口径；全局同 `~/.pi/agent/AGENTS.md`「硬性规则」第 6 条）。
- **失败先复盘**：长任务反复失败无进展时，先落盘复盘（操作史/根因/文件清单）再换方案（同全局 `~/.pi/agent/AGENTS.md`）。
- 不硬编码其他机器的 home 路径；用 `~` 与项目相对路径。
- **内核/上游一次性树一律 `scripts/tree-lease.sh take <owner> <tag> --base <repo>`**：树根 = `~/elden-cache/trees/active/`（lease 状态在 `~/elden-cache/trees/.leases/`，收尾 `tree-lease gc` 复核）；**`/tmp` 只放可随时删的中间产物**（日志/obj/临时探针），文档里的 `/tmp/<name>` 是历史复现路径、不是现行约定（策略与判据 = `reports/tmp-tree-policy-20261208.md` §4/§6，门 = `scripts/doctor/62-tree-lease.sh`）。
  **租约根随树根的地方**（典型 = `rambuild.sh` 的 `/dev/shm/elden`，`LEASE_ROOT=$RAM_ROOT`）用 `tree-lease list|gc --path <根>` 或 `TREE_LEASE_EXTRA_ROOTS=<根>` 才看得见；§62 默认就扫 `/dev/shm/elden`（读数 = `reports/tree-lease-path-and-62-cleanup-20261208.md`）。

---

## 4. 文档与写入权限（文档 v2：文件夹＝角度）

- **结构**：唯一入口 `INDEX.md`（文件）；7 个**角度文件夹** `DEVICE/` `TASKS/` `RESOURCES/` `RUNBOOK-BRINGUP/` `PITFALLS/` `SESSIONS/` `HISTORY/`，
  每个内 `README.md`（策展 SSOT，唯一维护面）+ `sessions/`（**以会话为单位**的进度，命名 `YYYY-MM-DD-<主题>.md`）。
- **记录时的区分度**（取代旧的自检计数/死链检查）：写入时就靠 文件夹(角度) + 文件名(日期+主题) + pi 会话 id 区分；
  会话身份/检索用 **pi 原生项目会话**（`.pi/sessions/*.jsonl`）：**`scripts/sess.sh`** 或 `/resume`，不手抄索引表。
  （全局 `sess` 默认扫 `~/.pi/agent/sessions`，**扫不到本项目**——项目 `sessionDir=.pi/sessions`；必须用 `scripts/sess.sh`。）
- **一次会话写什么**：唯一 8 条规则在 `INDEX.md` §2「★ 会话结束时写什么」，本节不复述。
- **单写者**：任何时刻一个文件只有一个写者。**各角度 `README.md` + `.githooks` + `versions/` = 父 agent 专属**；
  子 agent 只写被指派的 `sessions/` 新文件，一般不碰 README（被显式指派重建某角度文件夹时，该角度对本次派工单写者）。
- **并入流程**：`sessions/` 里的「★SSOT 待并入」由宿主择机并进同角度 `README.md`，随后移除该标记。
- `archive/` **追加为主**：允许为更正/回填做带日期的最小修订（不改写既有结论口径）；结论以角度 `README.md` 为准，archive 不得被引用为「当前结论」。
- 结论可反转：保留推翻记录（见 `ATTRIBUTION-AUDIT-2026-10-06.md` 的分层更正）。

---

## 5. 汇报与时间盒

- 汇报**先数字结论、后细节，一页内**。长跑设**自动截止时间盒**（`timeout -k <秒>`）并用 `ps`/`pgrep` 核实结束——均为全局硬规则，见 `~/.pi/agent/AGENTS.md`「硬性规则」第 3/4 条。
- ~~不要写 summary / 总结 / 摘要~~ —— **该禁令已作废（2026-10-19，用户裁定）**：它只会让 pi agent 的文本流解析异常，是错误归因，不是解决方案。现在**允许并要求**写收尾短报，但**内容仍以「产物路径 + 关键数字」为主**，不复述过程叙事。派工单里可以正常要求回执摘要（`agents.run({task})` 的 `task`、`.pi/agents/*.md` 均不受限；`.pi/missions/` 已于 2026-12-08 退役）。**落盘仍是硬要求**：报告/证据/补丁必须进 `reports/`、`sessions/`、`patches/`，回复只是索引。
- 状态词只允许「未解 / 未证实 / 未上机」；失败与半成品必落盘。
- **汇报渠道（用户 2026-10-31 定）：后续进度一律在微信端汇报** —— 微信请求按 `wechat-system-rules` 写（先结论、短段落、无表格/无嵌套、需要拍板时用正文编号提问并结束本轮）；**落盘与 SSOT 纪律不变**（微信回报只是索引，不是收尾）。发起请求来自电脑 TUI 时仍按 TUI 格式回答，不强行套用微信排版。
- **收尾的定义（不是写总结）**：① 产物/证据落文件（`reports/`、`sessions/`、`patches/`）；② 同步 SSOT（`DEVICE`/`TASKS`/`PITFALLS` 口径）；③ 设备留在安全态并写明（可选但推荐：设备可达时顺带跑 `scripts/device-regression.sh --quick` —— 只读 5.8 s，PASS/FAIL/SKIP 表直接进收尾汇报；`--ui` 会开 cc，只在需要时跑）；④ `scripts/check-doctor.sh` **FAIL=0**（含 §10 HISTORY 对账、§11 钩子生效性、**§33 reports/ 孤儿真值门**；落后先跑 `scripts/gen-history.sh`）—— **reports/ 孤儿只以专职门 `python3 scripts/reports-orphan-check.py --check`（doctor §33，FAIL 级）为准，§8f 只是粗筛（只 WARN、绿了不算无孤儿）**；⑤ `git commit` 且工作区干净。五项做完才叫收尾；只回一段总结 = **未收尾**（2026-10-18 实例：上一会话收了尾前先写了总结就停）。
- **按域局部检查（2026-12-12 用户指令）**：改哪一域只跑哪一域 = `scripts/check-doctor.sh --domain {kernel|device|docs|mail|ledger|host}`（`--domains` 看映射，表 = `versions/doctor-domains.tsv`，每门恰好一域且每次自校验）。实测：mail 0.2 s / host 0.6 s / device 3.5 s / kernel 4.8 s / ledger 5.1 s / docs 9.9 s（全量 10.6 s）。**局部跑不能代替收尾的全量**，但能在编辑过程中快速反馈；`--domain X --fast` 是「域 ∩ 廉价档」。
  **★一条命令版（2026-12-04 起，本清单不废止）**：`scripts/close-txn.sh` 把上面 ①–⑤ 的顺序与判据固化成一次事务 —— 默认只读跑 preflight/gens/counts/doctor（不写任何文件），`--fix` 重生成派生件，`--device` 加设备只读回归，`--commit`/`--push` 才写 git；三态退码 `0` 全绿 / `1` 有 FAIL / `3` 判据绿但有待人工项（未提交 / 未推送 / 待批台账到期 / 设备未跑）。离线自检 = `scripts/close-txn-selftest.sh`（70/70）。
  **待批/等待项的真值 = `.pi/pending/ledger.jsonl`**（schema 与纪律见 `.pi/pending/README.md`，求值器 `scripts/pending-queue.py --due|--brief|--check`）：**日期触发器不再靠人重读散文 md**；到期只代表「该做」，执行仍走各条 `gate`（外发补丁/信件一律 `scripts/send-approval.sh --request/--approve`）。散文版 `reports/pending-approvals-*.md` 降为沿革。
  **★设备在机时的串口探针（T129 选 A，2026-12-12）**：§49 A3「日志 600 s 不新鲜」在设备**空闲**时是假红（没 printk ⇒ mtime 不动，与「通道真断」同签名）；收尾前发一条 kmsg 探针 `scripts/device-lock.sh bash -c 'ssh root@192.168.7.1 "echo elden-serial-probe $(date +%s) > /dev/kmsg"'`，判据 = 日志字节数增长 **且** mtime 前进；探针也刷不动才当通道真断。
  **★机械巡检不靠记性（Q4，2026-12-04）**：`scripts/host-queue.sh`（spec `.pi/host-queue/queue.json`，出口 `systemd --user` timer `elden-host-queue.timer` 每 15 min 唤醒、节流在 `every_minutes`）只跑**确定性只读**件（机器人评审全扫 / 待批台账到期 / reports 孤儿），digest 落 `out/host-queue/latest.md`；**不调 LLM、不碰设备、不外发、不写 SSOT** —— 「该派通信轮 / 该上机 / 这信怎么回」仍归 agent，但不用再靠记性想起。
  ⑥ **磁盘减重（可选，按需）**：仓库体量盘点与归档走 `scripts/repo-slim.py`（默认 dry-run、**绝不 rm**、`--domain out|backup|wt|runs`、`--selftest` 阴性对照；`--apply` 需 `--confirm-zero-ref`）——注意 **mv 到 `backup/` 在同盘上净释放 0 字节**，真回收 = `tar.zst` 后由用户裁定删原件；清单口径见 `.pi/plans/2026-11-29-仓库精简清单-b.md`。

---

## 6. 协作与并发

- 需要并发时走 `.pi/CONCURRENCY.md`（基线+fork、单写者、提交 trailer、vk registry、入口 `scripts/lane.sh`）。
  **派发轮骨架 = `scripts/round-new.sh <slug> --lanes a,b`**（生成 `PLAN.md` lane 表 + `gate.sh` 三态骨架到 `.pi/plans/<date>-<slug>/`；模板里只有 `fail "未填写判据"` 占位 ⇒ 未填即红，空门不许绿；不覆盖已存在目录；`selftest` 18/18）。
- **三层编排（2026-10-31 起）只读 `.pi/ORCHESTRATION.md`**：总管（对话/约束/复核）→ 一级角色卡
  （`physical-exec` / `doc-audit-lead` / `mail-io` / `code-boundary`）→ 可选二级叶级（`impl-worker` / `verify-worker`
  或既有专题卡）。角色卡在 `.pi/agents/`，Fabric 按 `name` 直接读取，正文作子代理 systemPrompt。
- 子代理 = `subagent` 工具（pi-subagents），**无守护进程**；pi-fabric 已于 2026-11-21 卸载、2026-10-12 曾短暂替代 pi-subagents 的旧口径作废。
- **中断/超时/被 SIGSEGV 杀掉后先 `agents.resume({id})`，不要直接重派**（2026-11-17 起本机已开 `agents.childSession`）：同 runId 续接子代理自己的 transcript，它记得已做的调研与已写的文件；要换模型/换工具/改 cwd、或 run 目录已没（`/tmp` 被清、跨会话、`retainRuns:false` 的会话已关）才重派。细节见全局已归档的 fabric 派发技能（`_archive/skills/fabric-dispatch-checklist-20261121/`；现行 `subagent-dispatch`） 第 12 步。
- **worker 自报成功不可信**：编排者必须独立重跑测试与全量回归；二级产物由一级 `ls`/`read` 验证，一级回执由总管复核。
- **并发上限 / 递归深度 / 树内配额只读 `.pi/ORCHESTRATION.md` §3**（配置真值 = `~/.pi/agent/settings.json` 的 `subagents` 段 + `.pi/settings.json`；`fabric.json` 已于 2026-11-21 随 pi-fabric 卸载删除，2026-11-26 审计 A12 清掉本项目残留件；改后 `/reload`）。
- **派工单（2026-10-19 起）**：可以要求子代理回执摘要；但仍优先要求**产物落盘 + 最小回执字段（路径 + 关键数字 + 复现命令）**，避免只回一段话而无文件（旧「禁止 summary」条款已作废，理由见 §5）。
- 子代理的**行为标准一律以本文件为准**；`.pi/agents/*.md` 只写角色专属补充，不另行定义自主/授权边界。
- **子代理模型路由与工具白名单只读 `.pi/ORCHESTRATION.md` §4**（一律 ustc 池；派工时显式传 `provider/model`；`tools` 是完整白名单）。
- **子代理自报“已写报告”必须由编排者 `ls`/`read` 验证**：2026-10-19 实例——lane-b 返回 `status=completed` 且自称已写 33 KB 报告，实际文件根本不存在，重派后才有。

---

## 7. 外发审批与常设授权（2026-12-05 从 AGENTS.md 下沉）

  **★外发策略（2026-12-01 用户再改，覆盖 11-27 的「默认一律允许」）：内核补丁与上游信件在发送前必须显式通知用户做二次核对** ——
  运行 `scripts/send-approval.sh --request --series <目录>` 生成待发摘要（含逐枚 Subject、收件人、preflight receipt、内容指纹），
  把摘要呈给用户；得到批准后 `--approve --by <user>` 才允许发（`SEND-TEMPLATE.sh` 会硬校验 approved 行 + 指纹一致）。
  批准记录落 `versions/send-approvals.tsv`，规则性反馈落 `versions/send-calibration.tsv`（校准台账）。
  **issue 评论 / 回信**（非新补丁）不在本闸内，仍按原「默认允许、发完报备」。

  **★发信频率/节奏闸（三条硬线，`scripts/send/rate.py`（实件；`scripts/send-rate.py` = 兼容 wrapper）；preflight 的 G8 门自己跑）**：
  ① **每天**：同一收件人域 / 同一邮件列表 / 同一系列族 ≤1 次投递（2026-12-05，Marcel Holtmann 点名）。
  ② **节奏层**（2026-12-10 用户指令，Marco Giunta 反馈）：同一**目标子系统列表**（linux-sound / linux-bluetooth /
  linux-input …）**7 天内 ≤2 次**；同一系列族两版之间 **≥2 天**（48 h）。全仓广播列表（lkml / devicetree /
  arm-msm / dri-devel / arm-kernel）**不计**（每封都 Cc，按它们算等于把上游线全卡死）；
  个人域的频率由 ① 管（DT 三位维护者 7 天各收 12 个 series 是常态，按人卡会押死整条 DT 线）。
  ③ **答复不受 ①② 限**（`mail-*` / `reply-*` / `*-reply` 类别；逐条回应是维护者要的行为），只按**地址**限 ≤3 封/天。
  口径开关：`--pace-cap` / `--pace-window-days` / `--family-gap-days` / `--reply-cap`；**绕过必须留审计** =
  `--override-reason "<≥12 字：对方要求加快 / 真坏了>"` 写进 `versions/send-log-overrides.tsv`。
  Marco 原话（aw88461，INBOX 12052）：「you sent 3 series in the span of 2 days. Please don't do that. …
  please give actual humans time to look into the code before resubmitting, unless something is seriously broken.」
  ⇒ **sashiko 反馈本身不构成立刻重投的理由**；自检 `scripts/send/rate.py --self-test`（42/0，含 NEG）。

  **★常设授权（2026-12-05 用户口述：「备料+编译上机+简洁草案+可复现+diff+可回滚——以后都这样，无需等人授权。atl都可以做」）**：
  这六类动作（备料 / 编译 / 上机 / 简洁草案 / 可复现脚本 / diff+回滚方案）**一律不必逐次请示**，也**不受“发信暂停期”限制**；
  ATL 路线（构建/沙箱/补丁/上机验证）全线自主推进。**仍保留的两道闸**：① 真正**发出**内核补丁/上游信件前跑 `send-approval.sh --request` 并把摘要呈给用户（上条未废）；
  ② 任何会**写设备槽位/分区**的动作仍走 `device-lock.sh` + 显式回滚命令，并写进报告。

  **★ATL 上游化常设授权（2026-12-06 用户口述：「可以，默认允许、发完报备即可。发之前先看这个仓库对贡献的要求以及是否有类似 issue/pr」）**：
  上游 `gitlab.com/android_translation_layer/{android_translation_layer,bionic_translation,art_standalone}` 的 **issue / MR 投递默认允许**，
  不再逐条请示（台账 = `TASKS/next/T109.md`）。**发前必须三件**：① 逐字读过目标仓的贡献要求（`CONTRIBUTING*` / `.gitlab/` issue-MR 模板 / MR 描述规范）；
  ② 查重——同类 issue 与 MR（含 closed）都要查到，命中就回帖而不是新开；③ AI 辅助披露 + 每条论断的可复现证据（技能 `upstream-pr-etiquette`）。
  发完**同一轮**把链接、iid、发送时间、以及“已核贡献要求/已核查重”的读数写进 `TASKS/next/T109.md` 台账与 `reports/`。频率：同一仓每轮 ≤1 条（`PITFALLS #847` 同类理由）。
  注意：本条**不覆盖**内核补丁/上游信件（那些仍走上一条 `send-approval.sh` 闸），也不覆盖其他 GitLab/GNOME 项目。

  **★口头支票检查点（2026-12-16 用户定；Krzysztof「Really, where? I see no such code.」触发）**：
  凡在外发回信/邮件里许诺「in the next revision / in vN / will be posted」而该修订尚未投递，必须登记
  `versions/promise-ledger.tsv`（列/schema 见文件头；evidence = 承诺原文 `path:line`，artifact = 待投目录，scheduled = 最早可投日）。
  判据 = `scripts/promise-check.py`，检查点 = `scripts/doctor/66-promise-check.sh`（`--domain mail` / fast 档）：
  **排期未到而仍未投 + escalation=none ⇒ FAIL**（必须上报用户裁决是否提前排期：`escalation=human:Hxx` 或 `pending:Bxx`；
  用户裁决后改 `user:<date>:<裁决>`）；逾期/当日到期仍 open 也 FAIL；open 但 artifact 已出现实发痕迹（SENT.md）也 FAIL。
  另外自动扫描最近 7 天 `out/mail*/` 文本里的强承诺句式，未登记台账 ⇒ WARN 提醒登记。

---

## 8. 项目描述细则（2026-12-11 自 AGENTS.md 下沉）

> 起因：全局 `docs-health` 有「项目 AGENTS.md ≤8 KB」门（常驻层只留禁/必须/命令入口/判据口径）。
> 本节承接从 `AGENTS.md` 移出的操作细节；`AGENTS.md` 只留一到两行 + 指到这里的节号。

### 8.1 chroot 构建免密入口（2026-12-07 用户授权）

- 入口只有一条：`sudo -n /usr/local/sbin/elden-chroot-build <源树> --name <名> [--test <名>…] -- <meson 参数…>`。
  该脚本 root 拥有，sudoers 只放行这一条命令；chroot 内构建降权 **uid 1000**；源树白名单 = `~/y700-elden`、`~/elden-cache`、`~/src`、`/tmp`。
- 仓库侧封装 = `scripts/build-phosh-fork-tests.sh`（`--detach` 转后台）。
- **不要再写 `sudo bash scripts/...`**——那条不在免密面内，会卡在密码提示（非交互会话直接死等）。
- 适用范围：phosh/phoc/stevia 这类要 sid 依赖齐的 chroot 构建。内核（aarch64-linux-gnu 交叉）与 musl 用户态不走这条。

### 8.2 上机之前先过 QEMU

- 判据：凡是要烧设备 / 人肉看屏 / 进 `fastboot` 的验证，先补一条 QEMU 对照（`scripts/qemu-full-chain-smoke.sh`，单轮 ~35 s）并配负数对照；
  QEMU 判不了的面（真外设、EFI-stub 差异、电源域）必须在报告里**显式写「需上机」**，不得用 QEMU 绿冒充上机绿。
- 配方与边界：`archive/20261219-reports-old/qemu-usage-survey-20261112.md`（`-M virt,acpi=off`；`ramfb` 能出字、`virtio-gpu` 不能）。

### 8.3 能力缺口默认上游化（2026-11-25 用户定）

- 触发面：上游缺能力 / 驱动 / 控制链 / 接口（范例 = 数据线 SDP 只 100 mA，mainline 无 charger 控制链）。
- 默认动作三步：① 查上游是否已有人在做（issue / MR / 邮件列表）；② 按 `TASKS/README.md` §7 口径**尝试**提 PR/MR/issue；
  ③ 把缺口写成台账待办行，与「本机规避」并列记录，**不得用规避替代立项**。
- 闸不变：投递走 §7（`scripts/send-approval.sh --request`）；立项、备料、门禁、文本起草**不等放行**。

### 8.4 G1 上游化分级（M 系列）

- 分级与顺序**只认 `TASKS/README.md` §7**（M 系列），循环里引用必须带章节号；checkpatch / DTC / `dtbs_check` 绿是出件前置。

### 8.5 G2 验收口径（推导链）

- 路线裁决与推翻条件 = `archive/20261219-reports-old/android-compat-route-decision-20261128.md`；路线表 = `TASKS/ANDROID-COMPAT.md` §6。
- 验收一律按「取证判定」写：GMS 登录 / Play Integrity / SafetyNet / Widevine 各自做到哪一级，附可复现证据；
  不预设「不可能」，也不承诺结果（`RESOURCES/README.md` §1.3）。

### 8.6 构建槽位与 A/B 测量（AGENTS.md 只留一行的那条）

- 内核构建统一走 `kbuild()`（`scripts/env-build.sh`）：开编自动 `build-slot take`、结束（含失败）自动 `drop`，并行度用**授予值**。
- 开关：`ELDEN_NO_SLOT=1` 关掉自动槽位（A/B 测量用）、`ELDEN_SLOT_STRICT=1` 改成「拿不到就不编」。
- 非 kbuild 的构建才手动 `slots run`（预算口径 = 全局 `~/host-budget/BUDGETS.md`）；手动 `build-slot take/drop` 只留给非 kbuild 场景。

### 8.7 `proj-audit` 通用检查基线的已知接受项（2026-12-11 收紧，附理由）

- `shim-fat` = `scripts/ux-capture.sh` / `scripts/camera-frame-gate.sh` / `scripts/touch-calib.sh`：三者都是**自带子命令的独立入口**（采样器 / 相机取帧门 / 触摸落点标定），
  引用 `device-ctl` 是设计要求（标定要反核 `touch_native()` 的一致性），不是该退化的薄封装。
- `junk` = `patches*/droidloom-*/development.rs.orig`：**有意保留的证据件**（`RETIRED.md` 已写理由，勿删勿上机）。
- 口径：新增项仍必红；理由变了就在 `--reset-check-baseline` 前改本节。
