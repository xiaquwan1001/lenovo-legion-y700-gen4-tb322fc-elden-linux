# 第七十五轮（2026-12-11）派单 — 两封上游来信的后续处置

> 起点：用户贴入两封原信（Dmitry 12-10T12:17Z / Marco 12-10T16:40Z），要求「规划待办并派发，一个子代理处理邮件」。
> **现态核对（L0，2026-12-11T02:40Z = 10:40 CST）**：这两封**已在 r74 于 2026-12-11T02:11:45Z / 02:11:50Z 各回一封**
> （`out/mail-r74/SENT.md` §1，MID `<179695510556…>` / `<179695511008…>`，两封都在 lore 在档）。
> ⇒ 本轮**不重复回信**；剩的是两封信里承诺出去、还没做的**行为**：
> ① Dmitry：`audioreach-topology` 的 PR（我们回信已声明会提）；
> ② Marco：`aw88261` trigger 拆分的对表 + 本板播放回归（我们回信已承诺「测完给结果或补丁」）。
> 外加一条台账事实：`TASKS/UPSTREAM.md` N4 仍写「等 linux-firmware 维护者」，要改口（L0 做）。

## Lane 表

| lane | 角色/代理 | 边界（只写这些路径） | 资源 | gate | 依赖 |
|---|---|---|---|---|---|
| **M** 邮件复核 | `mail-io` | `reports/mail-triage-20261211-b.md`、`out/mail-r75/**` | 无 | `gate.sh --lane m` | 无 |
| **U** TPLG PR 备料 | `worker` | `out/audioreach-topology-pr-20261211/**`（+`/tmp`） | 无 | `gate.sh --lane u` | 无（与 M 并行） |
| **T** trigger 对表+上机 | `physical-exec` | `reports/aw88461-trigger-r75-20261211.md`、`patches/upstream/aw88461-trigger-split-20261211/**`、`/tmp` | 设备（只读+播放） | `gate.sh --lane t` | 无 |

互斥：三条 lane 的写路径无交集；M 只读 IMAP，T 独占设备（播放测试，不写盘），U 纯主机侧。
L0（本会话）保留：`TASKS/UPSTREAM.md` N4 改口、`TASKS/HUMAN.md`、`INDEX.md` §0、本目录 `gate.sh`。

## 逐 lane 任务与完成判据

### M（mail-io）— 不重复回信，先证明「已回」再报新增
1. 只读拉取窗口 `2026-12-11T00:00:00Z → now`（`scripts/mailctl.py inbox --days 1 --mailbox all`），
   挑出 In-Reply-To/References 含我方地址或 To/Cc 含我们的封，逐封分类。
2. 复核 r74 两封 MID 在 lore 归档（`mailctl.py lore alsa-devel|linux-firmware <mid>`），把命中 URL/大小写进报告。
3. **判据**：报告里必须出现 `待回=N` 的数字行；N>0 时逐封给一行判词 + 是否需要草稿；N=0 时写「零待回」。
   任何新待回信只出草稿（`out/mail-r75/`），**不实发**。
4. 不做：不发信、不写 `versions/`、不碰 `TASKS/`、不改 `out/mail-r74/`。

### U（worker）— audioreach-topology PR 备料到「只差点按钮」
1. `git clone https://github.com/linux-msm/audioreach-topology.git` 到 `out/audioreach-topology-pr-20261211/repo`（浅克隆即可，
   但需 `993a17dcb672357998a463a73f120064d6c74f4f` 这枚基点可达；不可达就记录并改用 `git fetch --depth` 取该 commit）。
2. 建分支 `sm8750-lenovo-y700-gen4`：新增 `sm8750/SM8750-Lenovo-Y700-Gen4.m4`（源 = 本仓 `scripts/audio-tplg/SM8750-Lenovo-Y700-Gen4.m4`
   或 r65 报告指明的那份，逐字节复制），`CMakeLists.txt` 的 `TPLGS` 加一行（**沿用仓内既有排序/命名风格**，先读 3 个现有条目）。
3. **硬判据（复现二进制）**：仓内既有 build 路径（`m4` + `alsatplg`）重建出的 `audioreach-tplg.bin` 必须是
   **18236 B、sha256 `c6fffdbc86fbc063d609ecbd8adddc232d07d246cbc00d15cfb466166b73eb42`**；不等就停，报差异（别改判据）。
4. 写 `PR-BODY.md`（英文 ≤30 行：目的、与 linux-firmware 撤回的关系、上表 sha/size 证据、AI 披露一句）、
   `README.md`（本地复跑命令）、`SHA256SUMS`、`0001-*.patch`（`git format-patch -1`）与 `BUILD-LOG.txt`。
5. **不 push、不建 PR、不发任何邮件**。回报 ≤20 行：commit sha、重建 sha256/字节数、PR 标题与 body 路径、还差什么。
6. 不做：不写 `patches/upstream/`、不改 `TASKS/`、不动 `versions/`。

### T（physical-exec）— Marco 那条线索的实测
1. 逐项对表（上游 aw88261 v2 `8b9cb258abf6` 的拆分点 vs 我们 `aw88461.c`）：PWDN / I2S 时钟与格式 / PLL 配置 /
   PLL lock 轮询 / AMPPD / SYSST 校验 / feedback / unmute —— 每项写「上游在哪层 / 我们哪层 / 文件:行」。
2. **本板上机播放回归**（在机 vk205，`aw88461` builtin 有符号，card0 在）：用 `aplay`/`speaker-test` 实际播一段，
   取 `aplay` rc、`dmesg`（`aw88461` / `start failure` / `-1`）、`/proc/asound/card0/pcm0p/sub0/status` 快照；
   判「本板是否存在 DAPM 无 trigger 上电的路径」（即开始播放时位时钟是否先于 trigger 到达）。**零写盘**。
3. 结论三选一并写进报告：① 等价、只需一句回信；② 需要对齐拆分 ⇒ 出增量补丁草案（`patches/upstream/aw88461-trigger-split-20261211/`，
   `checkpatch --strict` + `msg-style-check` 自跑，**不实发**）；③ 测试拿不到判别力 ⇒ 写清缺什么。
4. 判据：报告必须含 8 行对表 + 播放原始读数（命令 + 输出） + 明确结论行；设备侧任何写操作都不做。

## 门（`gate.sh`）
`--lane m|u|t` 分别查：报告存在且含数字判据行 / PR 目录四件套+重建 sha 一致 / 对表 8 行+播放读数+结论行。
产物缺失或读数为空 ⇒ FAIL 或 SKIP（不许因文件存在就 PASS）；`--all` 汇总。

## 本轮不做（显式）
- 不重发任何回信（两封已回，重发 = 刷屏）。
- 不实发 aw88461 11 枚系列（等 H35 一句批准；本轮 U/T 不碰它）。
- 不 push 任何外部仓 / 不开 PR（新仓不属 §7 常设授权，等用户一句「可以提」）。
