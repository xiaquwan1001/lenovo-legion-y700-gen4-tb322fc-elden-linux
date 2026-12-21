## Review

**Verdict: PASS-WITH-NOTES**（P0=0 / P1=0 / P2=4；可提交）

### 摘要（≤15 行）

- 独立复跑全部与 worker 报数一致：`--selftest` **PASS=35 FAIL=0 rc=0**（13×rc=0 / 17×rc=1 / 5×rc=2）；`--checklist` 74 行/15 项 rc=0；真实 series `PASS=4 FAIL=0 WARN=2 SKIP=2 N/A=7` rc=0；`gen-scripts-index.py --check` rc=0（627）；`reports-index.py --check` rc=0（1718）；doctor `--only 24/31/33` 逐门 rc=0 FAIL=0 WARN=0。
- P2-2..P2-5 逐条用**自造样本**（独立 git 夹具 + 自写假 make 树，未复用 selftest helper）复核，全部真修好：人名 `Claude Dubois`/`Gemini Liu` → `[N/A] G4`；正文 `gemini` 平台名 → `[N/A] G4`；`CodexBot`/`Claude <noreply@anthropic.com>`/`GPT-4 <gpt@openai.com>` → `[FAIL] G4`；3 板 include 扫描 → 3 个 dtb 目标；无直接 include → 回落 `BOARD_DTBS`；binding+未映射 DT 同系列 → 同时出现 `[PASS] G1` 与 `[SKIP] L3`，rc=2；`scripts/README.md:162` 描述已是头注释文字（非「无头注释」）。
- P1 项无回归：`--dt-checks` 缺省 → `[SKIP] L3/G1/G3`；缺 dtc → rc=2；gmail/`Ai Zhang` 不误判；`Co-developed-by: Claude` 无披露 → `[WARN] G4`，有披露 → `[PASS] G4`。
- 报告 §2/§10 的脚本行号（77/88/97/103/406/795/826/868/391/481/692/542/601/627/448/573/648/730）逐条与源码一致；§10 的 `ast.parse` 64 KiB 截断根因与 `gen-scripts-index.py:122,154` 一致。
- 新发现 4 条全为 P2（见 Findings）：① `.dtsi` 只被别的 `.dtsi` include 时静默回落 elden.dtb（假绿风险，实测 `[PASS] L3（qcom/sm8750-lenovo-elden.dtb）`）；② 裸模型名 SoB 无 AI 域时漏检（`Signed-off-by: Claude <claude@example.com>` → `[N/A] G4`）；③ 报告 §0/§4 的 13 例 rc=0 分项加总为 14；④ §9 历史表行号/读数已过期。
- 是否可提交：**可提交**（P0=0/P1=0）；建议顺手改 ②（1 行判据）与 ③④（文档两处）。

---

### 依据与复核范围

- 复核对象：`scripts/gate-upstream-series.py`（1656 行）、`reports/mainline-upstream-gate-scripts-20261219.md`（240 行，新增 §10）、`scripts/README.md`（重生成）、`TASKS/README.md:67`。
- 依据：第一轮复核 `reports/review-mainline-upstream-gate-scripts-20261219.md` 的 P2-2..P2-6。
- 执行约束：只读；未 commit、未联网、未碰设备；自造夹具/假树在 `/tmp/rv2`（已删），导入脚本生成的 `scripts/__pycache__/gate-upstream-series.cpython-314.pyc` 已删；`git status --short` 前后一致（4 个 M，无新增/修改）；`~/src/qcom-for-next` `git status --short` 为空。

### Correct（已独立复核，非采信自报）

- **worker 报数核对**：`--selftest` 35/35 rc=0（13 rc=0 / 17 rc=1 / 5 rc=2，总数 35 与报告 §0/§4 一致）；`--checklist` 74 行 / 15 项 rc=0；真实 series `patches/upstream/aw88461-followup-fix-20261213 --no-maintainer --tree ~/src/qcom-for-next` → `PASS=4 FAIL=0 WARN=2 SKIP=2 N/A=7` rc=0；`gen-scripts-index.py --check` rc=0（627 入口）；`reports-index.py --check` rc=0（1718 篇）；`check-doctor.sh --only 24/31/33` 逐门 rc=0 FAIL=0 WARN=0（1.171s / 0.112s / 5.389s，与 §8 报数在计时噪声内）。
- **P2-2 已修**（`scripts/gate-upstream-series.py:77-95`、`:406-433`）：自造端到端样本 + `has_ai_ident` 直接对照 14 组全部符合预期；报告 §5.5 的 6 条 `has_ai_ident` 对照逐条复现一致。
- **P2-3 已修**（`:795-824`、`:826-866`）：假树 3 板（elden/mtp/qrd）均 `#include "sm8750.dtsi"` → `[PASS] L3 …（qcom/sm8750-lenovo-elden.dtb,qcom/sm8750-mtp.dtb,qcom/sm8750-qrd.dtb）`；无 include 时回落 `BOARD_DTBS` 仍映射 elden；对真实主线树直调 `_boards_including_dtsi(tree,"arm64","qcom/sm8750.dtsi")` 返回 3 板（与 `grep -l` 一致）。
- **P2-4 已修**（`:946-951`）：自造「binding + `arch/arm/boot/dts/vendor/foo.dts`（arch≠arm64）」同系列 → 输出同时含 `[WARN] L3 未映射`、`[PASS] G1 make dt_binding_check rc=0`、`[SKIP] L3 …` 且 rc=2，不再整块漏印 G1；纯 binding 样本 `[PASS] G1` rc=0；纯未映射 DT 样本无 G1（不适用）且 rc=2。
- **P2-5 已修**：`scripts/gate-upstream-series.py:2-3` 两行 `#` 头注释；`scripts/README.md:162` 现为 `主线 Linux 上游化验收门禁（L/G 可机械检查项）`（引用 31，不再 `(无头注释)`）；根因核对：`gen-scripts-index.py:122,154` 只读 64 KiB，文件 79859 B > 65536 致 `ast.parse` 失败 → 回退 `comment_block`（`:159-166,172-196`），描述取第一条注释并剥掉 `名字 —` 前缀，与实际一致。
- **P1 无回归**：`.dtsi` 无 `--dt-checks` → `[SKIP] L3/G1/G3 …系列触及 binding/DT`；缺 dtc → `[SKIP] L3/G1/G3` rc=2 且无 `[PASS] L3`；`Co-developed-by: Claude` 无披露 → `[WARN] G4`（不 PASS），有披露 → `[PASS] G4`；`Ai Zhang`/gmail → `[N/A] G4`。
- 报告 §2/§10 行号与源码定义行逐条吻合（`AI_IDENT_RE`:77、`AI_NAME_RE`:84、`AI_NAME_CONTEXT_RE`:85、`has_ai_ident`:88、`AI_DISCLOSURE_RE`:97、`DUAL_LICENSE_RE`:103、`check_sob_and_ai`:406、`check_dt`:868、`_boards_including_dtsi`:795、`_dtbs_for_paths`:826 等）；§0「1656 行」与 `wc -l` 一致。

### Findings（全部 P2，report-only）

**Finding: P2-1 — `.dtsi` 只被另一 `.dtsi` include 时静默回落到无关板 `elden.dtb`，给出 `[PASS] L3` 假绿**
- 位置：`scripts/gate-upstream-series.py:851-856`（`mapped = _boards_including_dtsi(...) or BOARD_DTBS.get(arch, ())`，回落无 WARN）。
- 证据：自造假树（`sm8750-lenovo-elden.dts`→`sm8750.dtsi`；`msm8916-mtp.dts`→`msm8916-pm8916.dtsi`→`msm8916.dtsi`），补丁只改 `arch/arm64/boot/dts/qcom/msm8916.dtsi`，`--dt-checks --dtc /bin/true` → `[PASS] L3 dtbs_check 诊断 0 条 ≤ 基线 0（qcom/sm8750-lenovo-elden.dtb…）` rc=0，**无任何未映射 WARN**。真实主线树扫描有 28 个 dtsi 无直接板级 include（如 `pm8916.dtsi`、`sm7125.dtsi`、`sc7180-trogdor-detachable.dtsi`、`nord.dtsi`、`qcs404.dtsi`）。
- 说明：非本轮回归（P2-3 之前所有 `.dtsi` 都固定映射 elden，§2/§6/§10 已披露回落口径），但新扫描使「有直接 include → 正确多板」与「无直接 include → 静默换板」形成不对称；若改的是他 SoC 的 dtsi，检查打在无关板（当前主线树会给假 FAIL 3 条或基线 3 时假 PASS）。
- 最小修法：回落分支加一条 `out.warn("L3", "未扫到直接 include 该 .dtsi 的板级 .dts，回落 BOARD_DTBS", [...])`（或回落前校验目标板 `.dts` 文本含该 dtsi，否则 `out.skip("L3", ..., core=True)`）；较小增强是让 `_boards_including_dtsi` 递归展开中间 dtsi。

**Finding: P2-2 — 裸模型名 SoB 配非 AI 域时漏检（P2-2 修复的残留假阴性）**
- 位置：`scripts/gate-upstream-series.py:84-95`（`has_ai_ident` 裸名字需同文本有 AI 上下文）。
- 证据：直调 `has_ai_ident`：`Signed-off-by: Claude <claude@example.com>` / `Signed-off-by: Claude <noreply@example.com>` / `Signed-off-by: Gemini <gemini@example.com>` / `Signed-off-by: Codex <codex@example.com>` / `Co-developed-by: Claude <x@example.com>` 均 `False` → 这些会被判 `[N/A] G4` 而非 `[FAIL] G4`（`Claude <noreply@anthropic.com>`、`ChatGPT`、`GitHub Copilot` 仍 `True`）。
- 说明：为躲开 `Claude Dubois`/`Gemini Liu` 假 FAIL 而做的取舍，方向是漏检（弱假阴性）；selftest 未覆盖此面。属边界，记 P2。
- 最小修法：在 `check_sob_and_ai` 判 SoB 身份时，display name 为**单 token** 且等于 `claude|gemini|codex`（无姓氏，不看域）即判 AI；`Claude Dubois`/`Gemini Liu` 仍安全。或把该残留写进 §6 限制。

**Finding: P2-3 — 报告 §0/§4 的 selftest rc=0 分项加总不等于 13**
- 位置：`reports/mainline-upstream-gate-scripts-20261219.md:12`、`:131`：「13 例 rc=0 = 10 正例 + checklist + AI WARN 对照 + 2 例人名/平台名不误判」→ 10+1+1+2=14。
- 证据：实测 rc=0 共 13 例（逐一核对 selftest 原始输出），其中正例类（不含 checklist、`neg/ai-marker-no-disclosure`）= 11 例（含新增 `pos/ai-human-names`、`pos/gemini-platform-name`、`good/dt-dtsi-include-scan`）。17+5+13=35 总数正确。
- 最小修法：改为「13 例 rc=0 = 11 正例 + checklist + AI WARN 对照」（两处同改）。

**Finding: P2-4 — §9 历史表的脚本行号与读数在修订后已过期**
- 位置：`reports/mainline-upstream-gate-scripts-20261219.md:210-222`：`AI_IDENT_RE:74`/`AI_DISCLOSURE_RE:78`/`DUAL_LICENSE_RE:84`/`BOARD_DTBS:88`/`check_binding_license:521`/`_dtbs_for_paths:774`/`check_dt:815`/`main:1470`/`run_selftest:1186`/「selftest 30/30」。
- 证据：现行定义行分别为 77/97/103/107/542/826/868/1579/1248，selftest = 35/35（§2/§10 已更新，§9 未动）。
- 最小修法：§9 标题/首行加一句「（本节为第一轮修订时行号与读数；现行见 §2/§10）」，不必逐条重写。

### 逐条核验表（本轮任务要求）

| 项 | 复核动作 | 结论 | 证据 |
|---|---|---|---|
| selftest 35/35 | 独立复跑 | ✓ | `SELFTEST: PASS=35 FAIL=0` rc=0 |
| `--checklist` | 独立复跑 | ✓ | 74 行 / 15 项 rc=0 |
| 真实 series | 独立复跑 | ✓ | rc=0，`PASS=4 FAIL=0 WARN=2 SKIP=2 N/A=7` |
| `gen-scripts-index.py --check` / `reports-index.py --check` | 独立复跑 | ✓ | 627 / 1718，均 rc=0 |
| doctor `--only 24/31/33` | 独立复跑 | ✓ | 逐门 rc=0 FAIL=0 WARN=0 |
| P2-2 | 14 组直调 + 6 组端到端自造 | 已修（残留 P2-2） | 见 Correct / Findings |
| P2-3 | 自写假树 3 板 + 回落 + 真实树直调 | 已修（残留 P2-1） | 3 板全映射；回落生效 |
| P2-4 | 自造 binding+未映射 DT 同系列 | 已修 | `[PASS] G1` + `[SKIP] L3` rc=2 |
| P2-5 | 索引行 + 生成器根因核对 | 已修 | `scripts/README.md:162`；`gen-scripts-index.py:122,154-171` |
| P1 不回归 | 3 项端到端 + selftest 原 30 例 | ✓ | 见 Correct |
| 报告 §10 数字/覆盖声称 | 逐项对照实测 | 一致（除 P2-3 分项加总） | §10 本机读数列与实测逐项相同 |
| 未实测声称 | 核对 §0/§6 未声称真跑全量 `dt_binding_check` | ✓ | 本轮也未声称；§10 只引 G1 假树正/负例 |

### 未执行 / 限制

- 未跑真实主线树的 `make dt_binding_check` / `CHECK_DTBS=1`（本轮 P2 修订不触及该路径，且上一轮已真跑；我仅用自写假 make 树验证 G1 命令接口与打印）；`~/src/qcom-for-next` 保持 clean。
- 未跑全量 `check-doctor.sh`（只跑任务指定的 24/31/33）；未联网、未碰设备、未 commit。
- `/tmp/rv2` 夹具与 `scripts/__pycache__/gate-upstream-series.cpython-314.pyc` 已清理；仓内 `git status --short` 与开始时一致（4 个 M）。

**Merge verdict: OK with notes**（P0=0、P1=0、P2=4；**可提交**；建议提交前顺手做 Finding P2-2 的 1 行判据收紧与 P2-3/P2-4 两处文档小改，均不阻塞）