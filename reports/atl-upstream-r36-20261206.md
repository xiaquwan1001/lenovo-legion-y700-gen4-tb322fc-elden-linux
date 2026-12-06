# ATL 上游化 lane 第一轮（r36）：台账补全 + 查重 + 备料（**零外发**，2026-12-06）

> 落点 = `gitlab.com/android_translation_layer/*`（`scripts/atl-p0-build.sh` 的 clone 源）。pin：ATL `b87f0455f`、
> bionic_translation `6253dec`、art_standalone `381138f5`。
> 本轮**不发**任何东西（不 push / 不开 issue/MR / 不发邮件），只做：判定 → 查重 → 备料 → 读贡献要求。
> 备料 = `patches-userland/atl-upstream-20261206/`；台账 = `TASKS/next/T109.md`。

## 0. 结论行

**该提 2 条（都在 `android_translation_layer`，且是同一文件族之外的两件事，须分轮）；不该提 6 类（逐条有理由）。**
- **该提**：① `libandroid` 补两枚缺失输入访问器（`AKeyEvent_getAction`、`AInputEvent_getDeviceId`）—— 上游缺 API；
  ② `bionic_vkCreateAndroidSurfaceKHR` 空句柄校验 —— 上游 bug（NULL display 交给 ICD，驱动 SIGSEGV `0x968`）。
- **不该提**：r22 pthread 非法 mutex 启发式（撞 bionic `!28`/`#7`）、r25 输入 trace（一次性诊断）、
  OpenSLES shim（上游已有 `libopensles-standalone`，且文档面撞 `!246`）、`atl-sandbox.sh`/`atl-run.sh` 沙箱特例、
  `atl-wrap-repro.sh`/`atl-opensles-install.sh`（下游判据/部署工具）。
- **台账初版有三处口径要改**：两条输入补丁的落点是 ATL **不是** bionic_translation；Vulkan 两 hunk **此前根本没有补丁文件**
  （只在报告与前缀里）；OpenSLES「可提文档建议」这条已被 `!246` 占位。

## 1. 查重读数（`state=all`，issues 与 MR 两处；2026-12-06 现查）

全量落盘后本地 grep（title + description，等效于 `search=` 且更全）：
ATL **issues 127 条 / MR 367 条**；bionic **issues 8 / MR 30**；art_standalone **issues 12 / MR 56**。

| 待提项 | 关键词 | 命中 | 判定 |
|---|---|---|---|
| ① 输入访问器 | `AKeyEvent` / `AInputEvent` / `getDeviceId` | issues 0 / MR 0（三词各 0） | 新开 MR |
| ② Vulkan 空句柄 | `vkCreateAndroidSurfaceKHR` | 0 / 0 | 新开 MR |
| ② 同族词 | `Vulkan` | issue `!2`（closed 2024，「Build failure」，无关）；MR `!334`（Java 触摸事件传播，提到 Vulkan）、`!60`（SkArea→GskCanvas） | 无撞车 |
| 不提项·pthread | `pthread` / `mutex`（bionic） | issue `#7 pthread wrapper cleanup`（opened）、MR `!28`（opened，把 `IS_MAPPED` 的 mincore 改成指针区间判定）、`!25`（Draft） | **撞车，不改也不提** |
| 不提项·OpenSLES 文档 | `libOpenSLES` | issue `!75`；MR **`!246 Trying to improve Build.md`（opened 2026-03-01）** | **撞车 ⇒ 只去 `!246` 留言，不新开件** |

**旁证（不是查重，是硬事实）**：上游 `master` 的 `src/libandroid/input.c` 里 `grep` 只有 `AKeyEvent_getKeyCode`，
两枚访问器都没有；`src/libandroid/native_window.c` 仍是「直接把 `x11_display`/`egl_window` 塞进 create-info」，零校验。
⇒ 两条都不是「上游已修但我们没跟上」。

**取不到的**：定向 `search=` 在第 ~30 次 API 调用后触发未认证限流（`Rate limit exceeded`，HTTP 429）；
已用先落盘的全量列表覆盖（含 closed），无缺口。

## 2. 该提的两条（备料已就绪，逐条一行）

| # | 目标 | 类型 | 标题 | 状态 |
|---|---|---|---|---|
| 1 | ATL（`android_translation_layer`） | 上游缺 API（2 提交） | `libandroid: add AKeyEvent_getAction` + `libandroid: add AInputEvent_getDeviceId` | 备好待发；查重 0/0 |
| 2 | ATL（`android_translation_layer`） | 上游 bug（1 提交） | `libandroid: refuse a Vulkan surface without native handles` | 备好待发；查重 0/0 |

门禁（全实跑）：

- `git apply --check` 对 `git archive b87f0455f` 的干净树：**3/3 OK**（0002 在 0001 之上 OK）。
  ※ 顺带发现：仓库里旧的 `patches-userland/atl-20261205/*.patch` **`git apply` 会报「第 31 行只有垃圾数据」**
  （`+++` 行后多一个空行），只能用 `patch -p1` 打；新目录里的补丁是 `format-patch` 正规输出，两种工具都能用。
- 补丁产物与 `~/.local/atl-20261205-patched`（跑过 5/5 矩阵、A/B 对照的那个前缀）**逐字节 IDENTICAL** ⇒ 备料 = 已实测件。
- 上游 CI lint：从 `android_translation_layer/clang-format` 的 `atl_changes` 工件下载**CI 同版本 clang-format 22.1.0-rc3**，
  用仓内 `src/.clang-format` 跑 `-Werror --dry-run`：`input.c` / `native_window.c` 改后 **CLEAN**，改前也 CLEAN（零噪声）。
- commit 形态：`<subsystem>: <祈使句>` + 3 段以内「为什么/实测」+ `Assisted-by: pi coding agent (LLM)`；
  上游抽查 6+6 条 commit **无 SOB/DCO** ⇒ 本系列不带 SOB。

## 3. 不该提的（及理由一句话）

| 下游件 | 性质 | 为什么不提 |
|---|---|---|
| `atl-20261205-r22`（pthread 非法 mutex 早拒，`EINVAL`） | 防御性启发式 | bionic 同面有在途 `!28`（替换 `IS_MAPPED` 的全套指针判定）+ `#7` 清理计划；我们的「`<0x10000` 或未对齐」是它的子集，且**只改死法不改寿命**（`atl_rc=10` 仍在） |
| `atl-r25-20261205`（`ATL_INPUT_TRACE` 全量打印） | 诊断桩 | 一次性取证（结论「输入链路本来是对的」），无用户面收益；上游有 `ANDROID_LOG_TAGS` 面可用 |
| `atl-opensles-audio-20261205`（shim `.so`） | 已被上游覆盖 + 本地兜底 | ATL 自带 `src/libopensles-standalone`（`doc/Build.md:84`）；装真库即解（第三十六轮机判）；文档缺口撞 `!246` |
| `scripts/atl-opensles-install.sh` / `atl-wrap-repro.sh` | 下游部署/判据工具 | 是「怎么装、怎么判」，与上游代码无关；后者价值 = 生成 issue 附件证据 |
| `scripts/atl-sandbox.sh`（`cfg.d` 映射探测、`LD_PRELOAD` 兜底、`OPENSLES_MODE=auto`、`nv=` 剥离） | 本地夹具 | bwrap + vscreen profile + 归因判据全是本项目私事 |
| `scripts/atl-run.sh` 的 ATL 特例（前缀探测、`Gdk-WARNING` 剥离、六类归因） | 本地夹具 | 同上；且判据缺陷类（`PITFALLS #838/#839`）属我们自己的夹具演化 |

**T105 §2 两条口径对齐**：决策③「不自研 Vulkan WSI」**不**否定第 2 条——本件不实现 WSI，只让「没有句柄」干净失败；
决策⑧「每修一处真墙先开/回一个上游件」= 本 lane 的职责，台账已按此重排。

## 4. 批准后怎么发（下一轮，同仓每轮 ≤1 条）

**第 1 条（建议先发）** — 项目 `android_translation_layer/android_translation_layer`，MR → `master`
- 标题：`libandroid: add AKeyEvent_getAction and AInputEvent_getDeviceId`
- 命令：`git -C <fork> checkout -b libandroid-input-accessors b87f0455f && git -C <fork> am <两枚 .patch>` → push fork → 开 MR（描述整段复制 `01-.../mr.md`，AI 披露行保留）
- 发后核：MR iid + `lint` pipeline（`.gitlab-ci.yml` 只对 MR 跑 `clang-format -Werror --dry-run`）转绿；无回复 7 天后再读一次
**第 2 条** — 同项目、同流程，分支 `libandroid-vk-null-handles`，标题 `libandroid: refuse a Vulkan surface without native handles`；
与第 1 条**不同轮**（避免「同仓短时间多件」被判 slop）。
**第 3 条（可选、可能永不发）** — 不新开件；若 `!246` 仍在 open，去那里贴 `03-.../README.md` 的 3 行留言。

报备口径 = 发完当轮把 MR iid + 链接 + pipeline 读数 + 描述全文写进本报告续节与 `TASKS/next/T109.md`。

> `TASKS/HUMAN.md` **未新增 ATL 行**：按 2026-12-06 新口径（ATL = 默认允许、发完报备），A 类表头部已注明不在此列。

## 5. 残余风险

1. **两条 MR 的 reviewer 期待未知**（尤其第 2 条的「拒绝 vs 默认建 X11 子窗」，两条路线都有上游风格依据）。
2. **`clang-format` 只核了两份文件**；若上游 CI 升级版本，格式门可能变（本轮用的是 `atl_changes` 分支当前工件）。
3. 第 1 条的两枚访问器是 **stub**（返回 0 / 0 / -1）；若维护者要真实现，成本 = 在 `on_event` 里合成 key 事件（一轮）。
4. 未认证 API 限流（429）意味着**不能**在同一轮内做第二遍全量查重；下轮发前需重查一次（每股 ≤10 次调用）。
