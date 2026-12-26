---
status: draft
verified_at: 2026-12-23
review_after: 2027-01-22
source_commit: 472974ecc6
---
# 草案：全仓上游修复跟进与下游退役闭环（upstream-watch，2026-12-23）

> 性质：**设计草案**，给下一个会话拆 `.pi/plans/<slug>/` + 派实施/复核子代理用；本轮不实现代码。
> 动机实证：phosh App 网格首滑抖动（`phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-20261223.md`）暴露上游 `!2007`（2026-12-09 合入）、`!2022`（2026-12-22 合入）时，设备包 2026-11-15 构建、无人触发跟进，直到用户 2026-12-23 反馈才查。

## 0. 目标（判据）

把「上游状态变化 → 建待办 → 上机验证 → 退役下游补丁/override」做成可机检闭环，适用于整个 `y700-elden`（kernel / phosh / ime / atl / droidloom / waydroid / gaming / device）。

1. **及时发现**：每周 + 上游 release/Debian 包更新后，确定性扫描一次；有变化必须在 taskboard 产生可领取待办，无变化不产生噪声，通道不可达不得静默判绿。
2. **减少下游维护**：任何下游 patch / 自编替代件都能回答「上游是否已有 fix / 何时可退役」；新补丁无上游引用或退役条件被门禁拒收，旧存量用棘轮只减不增。
3. **口径唯一**：跟踪对象与下游 artifact 在同一张清单里有唯一行；不靠报告正文里散落的 MR 号口头追踪。

## 1. 非目标 / 红线

- 不做自动外发（评论/MR/邮件/push 上游）；外发仍走 `upstream-gate` + 用户放行。
- 不自动删补丁、不自动改设备、不自动部署；watcher 只读，退役动作仍由 worker 改 + reviewer 复核 + gate 验。
- 不引入 LLM 判别：扫描是确定性脚本；只有阅读/裁定交给会话。
- 不在会话里 `sleep`/跨天 timer；定时走 systemd user timer 或既有 pi-auto/auto_bg 入口（见 AGENTS 规则 11/13/28）。
- 不存/不打印凭据；只读 token 从既有来源读（`glab` 配置 / `~/.config/pi-auto/tokens.env`），无图形时禁碰 keyring（防锁死）。
- 第一阶段不批量改 84 枚存量 patch 本体；只登记 + 棘轮冻结。

## 2. 现状盘点（2026-12-23 只读）

| 项 | 数字/事实 | 来源 |
|---|---|---|
| 下游存量 | `phosh/patches` 84 枚 patch、`phosh/drafts` 30 目录、`phosh/reports` 37 篇 md | 实查命令 |
| 有上游引用文件 | 仅 40 个文件命中 upstream/MR/issue | `grep` |
| 在役清单 | `phosh/versions/phosh-inservice-manifest-20261219.tsv` 是时间点快照，无上游状态/退役字段 | 文件 |
| 设备现态 | `phosh 0.59.0-1+b1` / `phoc 0.59.0-1` / `pms/stevia 0.59.0-1`；`dpkg -V` 无输出（当前为 stock Debian 包，存旧 `/usr/libexec/phosh.dpkg-dist`） | ssh 只读 |
| 机制缺口 | `upstream-gate` 只管外发前；无「合并后回流/退役」检查；hf 上游修复 2 枚均为 v0.59.0 后合入、设备包未含 | 本仓 + 上游 API |

## 3. 术语与分层

- **上游跟踪项（watch item）**：上游仓库的 issue / MR / commit / release，或 Debian 包版本线；回答「上游修了没」。
- **下游退役项（retire item）**：本地 patch / draft / 自编替代件 / divert override；回答「我们这边何时能删/回归 stock」。
- 下游项只允许三类：
  1. `upstream-pending`：已投/待投上游（必须带 issue/MR/commit 链接，上游合入后进退役队列）；
  2. `temporary`：临时回移/规避（必须有 `retire_when` + `review_after`，默认在下一基线升级前复核）；
  3. `device-only`：设备/机型 profile、构建参数、硬件数据（不往通用上游面塞，留设备仓/对应 topic 边界内）。
- 禁止类：既无上游引用、又无退役条件、又非 `device-only` 的长期沉淀补丁。

## 4. 数据模型（落点建议）

### 4.1 唯一清单位置

- `upstream/versions/upstream-watch.tsv`：人工维护声明式清单（入仓、可 review、无时间戳抖动）。
- 运行产物/缓存：`device/out/upstream-watch/<ts>/...`（已在 `.gitignore`，不污染 git）；只有 actionable 结果落 taskboard 或报告。
- 工具：`upstream/scripts/upstream-watch.py`（跨 topic 通用）；如需薄包装可另加 `upstream/scripts/upstream-watch.py`；同名 `--selftest` 与 `--help`。

理由：`device/versions/` 已有 `repo-boundaries.tsv` / `feature-registry.tsv` / `out-artifacts.tsv` 等全仓 manifest；`device/scripts/` 已是通用脚本落点；无需新开根目录。

### 4.2 `upstream-watch.tsv` 列（表头必填）

| 列 | 含义 | 例 |
|---|---|---|
| `id` | 唯一 slug（`[a-z0-9][a-z0-9._-]*`） | `phosh-app-grid-first-scroll` |
| `topic` | 目录/topic：仓库主题目录（`kernel|phosh|ime|atl|droidloom|waydroid|gaming|device|sensors-userspace|integrity|android|distro|uefi|forensic|hostnet`；顶层 `Android/` 写作 `android`） | `phosh` |
| `component` | 组件名 | `phosh` / `phoc` / `pms` / `stevia` / `gtk` / `mesa` / `linux` |
| `local_baseline` | 本仓/设备基线（tag/版本/commit） | `v0.59.0` / `0.59.0-1+b1` |
| `provider` | `gitlab|github|lore|debian|manual` | `gitlab` |
| `upstream_project` | host + path（或 project id） | `gitlab.gnome.org/World/Phosh/phosh` |
| `watch_refs` | 逗号分隔的 `issue#`/`mr!`/`commit:`/`release:`/`branch:main` | `issue#607,mr!2022,commit:c7d8f097` |
| `watch_paths` | 逗号分隔路径前缀/glob（commit 过滤） | `src/app-grid-button.c,src/stylesheet/common.css` |
| `local_artifacts` | 下游 patch/draft/自编件/tsv 指针（可空） | `phosh/patches/...;phosh/versions/...tsv` |
| `state` | `watch|upstream-pending|temporary|device-only|retired` | `temporary` |
| `retire_when` | 可机检的退役条件（可空但 `temporary` 必填） | `phosh>=0.60` |
| `review_after` | 复核日期 `YYYY-MM-DD`（`temporary` 必填） | `2027-01-31` |
| `notes` | 短人读备注（不放凭据/长文） | — |

- 字段校验：必填/枚举/日期格式/路径存在；坏行 rc=2 并报行号（空清单 = SKIP 不是 PASS）。
- 旧存量补丁的 `local_artifacts` 可先由生成脚本扫 `phosh/patches/**` 生成待登记清单，不要求首轮全部人工填完（见 §6 棘轮）。

### 4.3 状态判定（确定性）

每行扫描返回：
- `UNCHANGED`：refs 状态未变、watch_paths 无新 commit、baseline 版本未变；
- `ACTIONABLE`：出现任一：(a) 跟踪 MR `merged`、(b) issue `closed` 且带修复链接/新 note、(c) watch_paths 在 baseline 之后有新 commit（含 commit 消息命中 `Fixes/Closes`）、(d) 上游新 tag/release 或 Debian 包版本进入目标范围、(e) `review_after` 已过；
- `ERROR`：provider 不可达/401/406/格式坏（rc=3/4，绝不 fallback 成 UNCHANGED）；
- `SKIP`：清单为空或全是 `manual` 未配置（rc=6，明确 SKIP，不算绿）。

## 5. 工具接口与门禁设计

### 5.1 `upstream/scripts/upstream-watch.py` CLI（草案）

```
upstream-watch.py [--manifest FILE] [--only-topic T] [--json] [--cache-dir DIR]
                  [--baseline-ref REF] [--check] [--emit-tasks] [--dry-run]
                  [--date YYYY-MM-DD] [--selftest]
```

- 默认只读扫描并打印表；`--json` 输出结构化 receipt（每行状态 + 证据 url/sha）。
- `--check`：给 CI/定时用；返回码语义：
  - `0` 扫描完成且无 actionable（且至少 1 行真正被检查，非空）
  - `10` 有 actionable（不是错误，供 wrapper 决定建待办/通知）
  - `2` 用法/清单校验错（坏值必红）
  - `3` 网络/provider 不可达（超时/5xx）
  - `4` 凭据缺失或认证失败（无 token/401/406）
  - `6` SKIP（空清单/全 manual）——wrapper 不得把 6 当绿
- `--emit-tasks`：对每个 ACTIONABLE 调 `taskboard create --draft --key upstream-watch:<id>:<fingerprint> ...`（幂等 key，避免重复建单）；`--dry-run` 只打印命令不执行；selftest 禁止真调 taskboard。
- `--selftest`：固定夹具（不走网络）覆盖：
  1. 空清单 → rc=6 SKIP；
  2. 坏行（缺列/日期非法/枚举非法）→ rc=2 红；
  3. MR merged / issue closed / watch_paths 新 commit → rc=10 ACTIONABLE；
  4. 全不变 → rc=0；
  5. 401/403 → rc=4；超时/5xx → rc=3；
  6. 输出不泄漏 token（夹具 token 字符串不回显）。
- provider 最小实现：
  - `gitlab`：读 API `/projects/:id/merge_requests/:iid`、`/issues/:iid`、`/repository/commits?ref_name=main&path=...&since=...`、`/repository/tags`；凭据按 host 取（`gitlab.gnome.org` 需走 IPv6 直连/no_proxy，见 pitfall #866；`gitlab.freedesktop.org`/`git.ustc.edu.cn` 用既有 token 源）。
  - `github`：`gh api` 或 REST（已有 `GH_TOKEN`）；先只读 issue/PR/commits。
  - `lore`/`debian`/`manual` 可先只做 schema 占位 + 显式 SKIP（第二阶段再接 `mailctl.py lore-search` / Debian tracker）。
- 网络/超时：单请求 10s、总超时受外层 `timeout -k` 约束；不重试超过 1 次；错误要带 HTTP code/原因。

### 5.2 退役门禁（棘轮，第二阶段）

- `upstream/scripts/upstream-retire-check.py`（或 watcher 子命令）：
  - 输入：`upstream-watch.tsv` + `upstream/versions/upstream-patch-baseline.tsv`（旧存量白名单，初始由仓内 `*/patches/**`/`*/drafts/**` 清单生成）；
  - 规则：新增/改动的下游 patch 路径必须能在清单中找到 `local_artifacts` 行且有 `state`+`retire_when`（或 `device-only`）；未登记新增 → FAIL（坏样本必红）；
  - 棘轮：旧存量只准从 allowlist 删除，不准新增；--check 输出 `registered / unregistered / retirable` 数字；
  - `retirable`：`state in (upstream-pending)` 且上游 ref 已 merged/closed，或 `temporary` 且 `retire_when` 满足/`review_after` 过期；不直接红，产出待办。
  - 基线升级检查前必须先跑退役清单；不允许版本 bump 提交顺带新增未登记下游件。
- 接入：`proj-audit --check` 脚本登记；`shipcheck` 只接轻量 `--selftest`/清单校验（不连网络的腿不得放进强制收尾网络门，或带 SKIP 明示）；新脚本补 README/登记表。

### 5.3 调度与通知（第三阶段）

- 定时：user systemd timer（周扫 + 手动 `systemctl --user start` 立即扫）或既有 pi-auto 调度入口，执行 `upstream-watch.py --check --emit-tasks`；有 ACTIONABLE 建 `--draft` taskboard 任务（state=new）并 `mailbox-send` 摘要；不自动 claim/pump 避免风暴。
- 上游外发联动：每次 `upstream-gate` 通过/实际外发后，把新 issue/MR 加进 manifest（可作后续 `upstream-gate` 的提醒项，不强制反向依赖）。
- 复核节奏：每周查看 `--check` 报告；每轮基线升级（phosh/phoc/Debian 包、kernel 版本）前强制跑退役清单。

## 6. 分阶段落地建议（供下一会话拆 lane）

| 阶段 | 内容 | 验证 |
|---|---|---|
| P1 MVP（先做） | 落 `upstream-watch.tsv` 初版（≥12 行种子，覆盖 phosh/phoc/pms/stevia/gtk/mesa/wayland/kernel/atl/ime/droidloom 至少各 1）；落 `upstream-watch.py`（gitlab 只读 + 夹具 selftest + `--check` rc 语义 + `--json`）；`device/README`/scripts 登记 | `--selftest` 全绿且坏样本/空夹具按 rc 语义红/SKIP；对真实清单只读扫一遍出数字；红线词 grep=0 |
| P2 退役门禁 | 生成旧存量 baseline + `upstream-retire-check.py` 棘轮；新补丁登记检查；与 `proj-audit`/`shipcheck`/版本 bump 清单接线 | 新增未登记 patch 坏样本必红；retirable 报告能列出首滑抖动两枚候选及已有 merged 项 |
| P3 自动化 | taskboard `--key` 幂等建单 + systemd timer/mailbox 摘要；可选 GitHub/lore/debian provider | dry-run 不建真单；重复扫描同事件只建 1 单；断网/401 必红不绿 |

### 6.1 建议初始种子（至少这些，其余实现 lane 现查）

- `phosh`：`issue#607,mr!2022,commit:c7d8f097`、`mr!2007,commit:0c31539a`（`local_artifacts` 指 `phosh/ux/app-grid-jitter/reports/ux-app-grid-jitter-20261223.md` + 如有回移补丁）；
- `phosh`：`issue#966`（已收口，state=retired/notes 归档）、`pms mr!418,issue#26`、`phoc issue#438,mr!838`、`stevia mr!350`、`gmobile mr!131`、`wayland-protocols issue#343`、`gtk mr!10837,issue#8610`；
- `mesa`：`commit:2061a5ee,commit:78f9b71d`（上游已含；核 26.3/backport 26.2 退役条件）；
- `kernel`：至少 1 条在轨上游系列（取 `kernel/<subsys>/drafts/` 下有 SENT/review 的最近一项）；
- `atl`/`ime`/`droidloom`：各至少 1 条已投/已开上游 MR/issue 的现有跟踪对象（实现 lane 只读查仓内 SENT/UPSTREAM-NOTE 后填）。

## 7. 验收标准（下一会话的本轮交付）

1. 草案 → `.pi/plans/upstream-watch-20261223/`（或下一会话定的 slug）有 `PLAN.md` + `gate.sh` + `LANE.md`（如多 lane）并通过 `gateplan check`；
2. 按 lane 派 worker 实施（不写 `model:`、不用退役/严 allowlist 工具面），产出按文件边界分 lane；
3. 独立 `reviewer` 子代理（产出方之外）重跑 gate/selftest 并抽查种子清单/脚本行为，给出 rc + 数字 + 风险；父会话只核 4 个廉价锚点；
4. 门绿后 commit（带 `Progress/Evidence/Verify/Status/Task` trailer）+ 双远端推送；taskboard 状态更新；最终报告指针落 `device/reports/` 或 `phosh/reports/`（不建纯进度文档）；
5. 未完成/未证实项显式写「未解/未证实」并留待办，不得用空夹具/网络失败当绿。
