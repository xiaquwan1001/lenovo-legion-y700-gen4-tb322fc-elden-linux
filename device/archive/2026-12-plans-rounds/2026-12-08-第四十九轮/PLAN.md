# 第四十九轮（2026-12-08）PLAN —— 四条只读/主机侧 lane：limbus 反作弊静态取证 · ATL 能力覆盖面 · droidloom 上游跟进 · 通信 lane

> 用户指令（2026-12-08）：**至少调查 limbus 反作弊、ATL 层能力覆盖面、droidloom 跟进上游**。
> 本轮**零设备写入、零外发**：A/B/C 三条都是主机侧（A 静态 RE、B headless `vscreen`、C 只读 `gh`/`git fetch`），
> D = 常设通信 lane（只读 IMAP/IGitLab/GitHub + 机器人评审复扫）。设备锁不需要（不碰设备）。

## lane 表

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **A** | **Limbus 反作弊静态取证**：对 `out/limbus-howto-20261205/split.arm64_v8a.apk` 里的 `libcovault-appsec.so` 做只读 RE（符号/字符串/调用的 libc 面/`Root_Detection` 结论位写点），并与外部逆向资料（Appsealing-Reversal 等）对账；产出「可达性四分类表」= 已阴性 / 免重编可改 / 须重建 image / 架构性不可达，逐行带 `偏移或 file:line` | L1 researcher（`custom.ustc-pool/ustc-dsf`） | `reports/limbus-appsealing-static-r49-20261208.md`、`out/limbus-static-r49-20261208/` | `gate.sh --lane a` |
| **B** | **ATL 层能力覆盖面**：① 在 `vscreen lob-remake` 里跑全语料（`out/atl-20261204/src/atl_test_apks` 19 枚 + `out/apk/spic-v1.4.0.apk` + `~/apk/Moonlight.V+.12.14.18.apk`）出 stage/归因矩阵；② 静态面：ATL `libandroid` 导出符号 + Java 侧类面的 implemented/stub/missing 三分与分母；③ 交叉 = 每枚 APK 的 dex/原生需求落到哪一档缺口 | L1 worker（`custom.ustc-pool/ustc-glm`） | `reports/atl-capability-coverage-r49-20261208.md`、`out/atl-coverage-r49-20261208/` | `gate.sh --lane b` |
| **C** | **droidloom 跟进上游**：`~/src/droidloom` fetch/fetch tags 后，对 `v0.1.0-63` 之后的新代次/提交、`#106`/`#74`/`#79`/`#65` 状态与评论、以及 T110 台账 7 条 keep 逐条复核（`merge-base --is-ancestor` + `git grep held/key_target`），给下一动作 | L1 worker（`custom.ustc-pool/ustc-glm`） | `reports/droidloom-upstream-follow-r49-20261208.md`、`TASKS/next/T110.md`（**只追加**轮次记录） | `gate.sh --lane c` |
| **D** | **常设通信 lane（D10）**：INBOX 窗口 + Mobian/phosh/phoc/droidloom 我方圆桌的 MR/issue 回复 + 机器人评审复扫（`--cache-ttl 1800`）；只读不回复 | L1 `mail-io` | `reports/comm-lane-r49-20261208.md` | `gate.sh --lane d` |

## 判据（逐 lane 可机检，gate.sh 实现）

- **A**：报告存在 ∧ 四分类表 ≥8 行且每行有可达性判词 ∧ `out/limbus-static-r49-20261208/` 内含 ≥2 件原始证据（符号表/字符串/反汇编片段/调用点） ∧ 记录 `.so` sha256 且与 `40-apk-sha.txt` 口径一致 ∧ 明写「未触碰设备、未改任何补丁」。
- **B**：`matrix.tsv` ≥ **12 行**、列含 `apk/stage/attribution`；报告给出**带分母**的覆盖面读数（语料 n、ran_ok 比例、六类归因分布、符号 implemented/stub/missing 计数）；列出**本轮新增的缺口**并逐条给判据命令；两个既有夹具 `--self-test` 读数照抄（`atl-run.sh` / `atl-wrap-repro.sh --check`）。
- **C**：报告含 ①`v0.1.0-63` 之后的新 tag/提交计数（`git rev-list --count` 口径）②四个 issue 的最新状态+首句结论 ③T110 七条 keep 的逐条判词（retire/keep/unknown 三选一，retire 必须带 sha 或报告指针）④下一动作 ≤2 条。
- **D**：报告含窗口时刻、INBOX 人类增量计数、逐 MR/issue 读数、`bot-review-check.py --series-dir patches/upstream --cache-ttl 1800` 的退出码与未处理计数；**不含任何外发动作**。

## 边界

- 任何 lane **不写设备**（不上机、不 `device-ctl put`、不重启 cell）；B 的 APK 运行只许走 `vscreen`（禁 `:0`）。
- **不改** `TASKS/NEXT.md`/`INDEX.md`/`G2.md`（收口与指针由 L0 本轮末统一写）；C 只许追加 `TASKS/next/T110.md` 的轮次记录。
- 构建/下载：A 若需 `objdump/strings` 不必抢槽；C 的 `git fetch` 走默认代理 env，禁 `--noproxy '*'`；所有外部命令带 `timeout -k`。
- 判据纪律：A 的静态命中 ≠ 判据（与历轮同口径）；B 的 `ran_ok` 不允许把 `signal`/`atl_rc` 计数据当否决项（既有口径）。

## 资源

- A：无重活（~1.8 MB .so，`nm/strings/objdump` 秒级）。
- B：`vscreen` 串行跑 21 枚 APK，估 20–40 min；GPU 走 lavapipe 与传统一档（`ATL_PREFIX=~/.local/atl-wrap-20261205`，默认档）。
- C/D：网络只读，串行 ≤10 请求/轮（D 的 lore 面）。

## 收尾（L0）

`bash gate.sh --all` ⇒ rc=0；`docs-health --brief`；`check-doctor.sh` FAIL=0；WARN 逐条归类；`git commit`。
