# 主线 Linux 内核上游化验收门禁脚本（2026-12-19）

> 依据：`archive/20261219-denial-line/denial-mainline-lessons-20261219.md` §2（L1–L10）+ §2.1（G1–G16），主线原文取本机 `~/src/qcom-for-next`（v7.4-rc1 `1745cacf8`）。
> 范围：只把**可机械检查**的条目落成门禁脚本，不可机检项收敛为 `--checklist` 人工清单；不改两份既有报告（`archive/20261219-denial-line/denial-mainline-lessons-20261219.md`、`archive/20261219-denial-line/review-denial-mainline-lessons-20261219.md`）任何结论、不改现有门禁语义。
> 本轮只读约束：不联网、不外发、不碰设备、不 git commit。
> 2026-12-19 修订：按复核报告（`.pi/sessions/subagent-artifacts/outputs/0e794761-5891-4f53-87a8-a461c3700129/reports/review-mainline-upstream-gate-scripts-20261219.md`）修完 P1=3 / P2=5，逐条见 §9。
> 2026-12-19 第二轮复核修订：按 `reports/review-mainline-upstream-gate-scripts-20261219.md`（第二轮）修 P2-2..P2-5（P2-6 仅登记调用侧建议、不改语义），逐条见 §10。

## 0. 结论

- 新增门禁：**`scripts/gate-upstream-series.py`**（1656 行，可执行；`--selftest` / `--checklist`）。
- 机检覆盖：**L1（可机检面）/ L2 / L10 / G1 / G2 / G3（经 dt_binding_check）/ G4 / G6 / G7 / G8 / G9 / G10 / G13（help）/ G14（提示）**；**L3** 经 `--dt-checks` 在 `--tree` 内先 `make defconfig` 再 `make CHECK_DTBS=1`（`.dts` 与 `.dtsi` 都纳入，`.dtsi` 先扫 include 它的板级 `.dts` 映射，找不到再回落 `BOARD_DTBS`）。
- `--selftest` 实测：**36/36 PASS，rc=0**（13 例 rc=0 = 11 正例 + checklist + AI WARN 对照；18 例 FAIL 阴性；5 例 SKIP 阴性）。`--checklist` rc=0（人工清单 15 项，74 行）。
- 覆盖口径诚实声明：**`--dt-checks` 的 DTS/DTSI → `CHECK_DTBS=1` 路径已在本机主线树真跑**（§5.3，40 s 冷启动，产出 3 条树既有诊断）；**binding → 全量 `make dt_binding_check` 未在本机主线树真跑**（约 10 min），只由 selftest 假树的正/负例验证命令接口与 FAIL/PASS 判定；报告不声称已真跑 G1/G3。
- 未覆盖/未机检项在 §5 与脚本 `--checklist` 逐条列出，并指回主线条文。

## 1. 脚本与用法

- 脚本：`scripts/gate-upstream-series.py`
- 退出码（三态，按本仓 `gate-upstream-dtbs.sh` 同口径）：`0 = PASS（SKIP 项逐条打印、不计 PASS）`｜`1 = FAIL`｜`2 = SKIP/未判定（空输入、核心工具缺失、用法错、`--dt-checks` 请求但树/dtc/映射缺失）`。
- `--selftest` 合成夹具只在临时目录造（git init + `git format-patch` 输出 + 假 `make` 树），零写仓库、零联网、零设备。

常用命令：

```bash
# 1) 对 git format-patch 输出目录（含 0000-cover-letter.patch）跑门
scripts/gate-upstream-series.py <patches-dir> [--tree ~/src/qcom-for-next]

# 2) 对 commit 范围 + 树跑门（format-patch -1 --stdout 展开，只读）
scripts/gate-upstream-series.py --range HEAD~3..HEAD --tree <git-tree> [--checkpatch <checkpatch.pl>]

# 3) 在已含该系列改动的主线树内真跑 dt_binding_check / dtbs_check（走 build-slot）
scripts/gate-upstream-series.py <patches-dir> --tree <kernel-tree> --dt-checks \
    [--dt-obj <缓存 obj 目录>] [--arch arm64] [--cross-compile aarch64-linux-gnu-] \
    [--dt-w1] [--dt-baseline N] [--jobs N] [--dt-timeout S]

# 4) 人工核对清单 / 自测
scripts/gate-upstream-series.py --checklist
scripts/gate-upstream-series.py --selftest
```

其它参数：`--no-maintainer`（跳过 G14）、`--checkpatch <path>`（默认 `<tree>/scripts/checkpatch.pl`）、`--dtc <path>`。

## 2. L/G 机检覆盖矩阵

| 编号 | 机检内容 | 脚本位置（行） | 判定 |
|---|---|---|---|
| L1 | 补丁可解析（From/Subject/diff）；binding 独立成枚、位于 driver 之前；DTS 置于系列末尾（否则 WARN）；defconfig 与 driver/DTS 混枚 WARN | `check_format`:391、`check_binding_layout`:481 | FAIL / WARN |
| L2 | 逐枚 `checkpatch.pl --no-tree --strict`：`ERROR=0` 硬项；`WARNING` 逐条列出 + 合计行 | `_run_checkpatch`:692 | FAIL / WARN |
| L3 | `--dt-checks`：`.dts` 映射同名 dtb、`.dtsi` 先扫 `arch/<arch>/boot/dts/**.dts` 中 include 它的全部板级 dtb，找不到再回落 `BOARD_DTBS`；先 `make defconfig` 建 `.config`，再 `make CHECK_DTBS=1 <dtb...>`（默认不加 `W=1`，`--dt-w1` 可选）；诊断行计数 ≤ `--dt-baseline`（默认 0）；未请求/无树/缺 dtc/无映射 → `[SKIP]` 不判 PASS；defconfig 失败/构建失败/诊断超基线 → FAIL | `_boards_including_dtsi`:795、`_dtbs_for_paths`:826、`check_dt`:868 | FAIL / SKIP |
| L10 | 每枚非 cover 补丁必须有 `Signed-off-by:`（DCO） | `check_sob_and_ai`:406 | FAIL |
| G1 | `--dt-checks`：`make dt_binding_check` rc=0（树 + dtc + dt-doc-validate 齐才跑，否则 SKIP）；同系列 DT 未映射时早退挪到 binding 检查之后，G1 仍真跑/打印 | `check_dt`:868 | FAIL / SKIP |
| G2 | 新 binding（`Documentation/devicetree/bindings/**.yaml`）必须精确匹配 `GPL-2.0-only OR BSD-2-Clause`（不接受 `AND`，允许外层括号） | `check_binding_license`:542、`DUAL_LICENSE_RE`:103 | FAIL |
| G3 | 由 `make dt_binding_check` 的 style 阶段覆盖；未跑时 SKIP（dt-check-style strict 手核见 checklist #12） | `check_dt`:868 | FAIL / SKIP |
| G4 | AI/agent 身份出现在 `Signed-off-by:` → FAIL（`coding-assistants.rst:34-41`）；检出 AI 标识但无披露句 → WARN（`generated-content.rst:72-83`）。强标识（厂牌/模型/域/粘连词）任意面可判；裸 `claude|gemini|codex` 需搭配 AI 厂牌域或 `agent/bot/assistant/model` 上下文，不误伤 `Claude Dubois`/`Gemini Liu`/`Ai Zhang`/gmail/maintainer；marker 扫描面 = author+trailers（完整判据）+ 正文（只强标识），主线 `gemini` 平台名不误 WARN | `check_sob_and_ai`:406、`AI_IDENT_RE`:77、`has_ai_ident`:88、`AI_DISCLOSURE_RE`:97 | FAIL / WARN |
| G6 | `Fixes:` 格式须 `≥12 位 hex + ("标题")`；疑似修复无 Fixes → WARN | `check_fixes`:601 | FAIL / WARN |
| G7 | `(cherry picked from commit <40hex>)` 检出记 PASS；疑似 backport 无此痕迹 → WARN | `check_cherry_pick`:627 | WARN |
| G8 | 系列补丁数 ≤15（不含 cover）；多枚必须有 cover letter | `check_series_shape`:448 | FAIL |
| G9 | 多枚系列必须有 `base-commit:` trailer（`format-patch --base=auto`） | `check_series_shape`:448 | FAIL |
| G10 | binding patch subject：`dt-bindings:` 前缀、≤80 字符、禁 `Documentation/doc/YAML/binding` | `check_binding_subject`:573 | WARN |
| G13 | 新增 `config` 必须有 `help` / `---help---`（菜单顺序/default 见 checklist #14） | `check_kconfig`:648 | FAIL |
| G14 | `scripts/get_maintainer.pl` 收件人提示；含 DT 改动时校验 `devicetree@vger.kernel.org` | `check_get_maintainer`:730 | PASS / WARN / SKIP |

## 3. 已有设施复用边界（已有覆盖 / 新增）

先盘点仓库既有上游检查设施，本脚本只补「主线 L/G 通用验收清单」缺口，不重造构建/投递门：

| 已有设施 | 已有覆盖（位置） | 与本脚本关系 |
|---|---|---|
| `scripts/send/preflight.sh` | 仓内待发系列：G1 apply、G2 claim、G3 checkpatch、G5 msg-style、G6 列表订阅、G7 blob-drift、G8 send-rate、G9 clean-check、G11 dup-check（头注释 :18–:70） | 服务于**本仓 `patches/upstream/` 的发送前预检与 receipt**；本脚本是**主线通用 L/G 检查清单**（任意 format-patch 系列/commit 范围），不写 receipt、不判收件人/审批/频率；checkpatch 判据同为 `--no-tree --strict`，未改其语义 |
| `scripts/gate-upstream-dtbs.sh` | 仓内 DTS 系列：G1 apply、G2 checkpatch、G3 `make dt_binding_check`、G4 `CHECK_DTBS=1`、G5 DTB md5（:14–:19） | 其 DTS/binding 构建口径被复用（`dt_binding_check` 全量跑、`CHECK_DTBS=1` 前先 `defconfig`、按诊断行计数、走 build-slot）；本脚本按**任意主线系列**的 binding/DTS/DTSI 改动做同类检查，`--dt-checks` 默认关闭，避免重复/无槽位构建 |
| `scripts/gate-board-dts-pure-upstream.sh` | 纯上游 schema 板级 DTS 诊断数基线账（T82） | 仍在原地，未改；本脚本不碰基线账 |
| `scripts/msg-style-check.py` | commit message 风格门（Konrad 判据，退出码 :10） | 未改；本脚本只查 DCO/AI 署名/Fixes/backport/series 形态等主线成文规则，不复制风格词表 |
| `scripts/upstream-clean-check.py` / `upstream-dup-check.py` / `upstream-blob-drift.sh` | 干净补丁（混枚/私有改动）、发前重复、blob 漂移 | 未改；本脚本的「一逻辑一 patch」只做可机检的 binding/DTS/defconfig 拆分类 |
| `scripts/send-gate.sh` + `scripts/send/*` | 投递硬序（preflight receipt/批准/频率/record） | 未改；本脚本不发送、不审批、不写台账 |
| 主线树自带 `scripts/checkpatch.pl` / `scripts/get_maintainer.pl` | 上游原版工具 | 直接调用（只读），无自实现规则替代 |
| `scripts/lib-gate-report.sh` | 报告契约（字节下限 + pattern） | 未改 |
| `scripts/doctor/{24,31,33}-*` | 索引/孤儿真值门 | 仅按规则补指针与重新生成索引（见 §7） |
| 技能 `acceptance-gate-design` / `criterion-self-proof` / `upstream-contribution-gate` | 三态、诚实 SKIP、阴性对照、上游投递口径 | 本脚本按前两条落地（三态 + 返回码 + `--selftest` 负控）；规则正文未改 |

**新增（此前无对应机械门）**：主线 L/G 中可机检项的通用清单门 + 一页人工核对清单：
- 系列形态：≤15 枚、cover letter、`base-commit:`、`Fixes:` 格式、cherry-pick -x 痕迹（G6/G7/G8/G9）
- DCO/AI 署名：缺 SoB、AI 自加 SoB、AI 披露（L10/G4）
- binding：独立/顺序（L1）、双许可（G2）、subject（G10）
- Kconfig 新选项 help（G13）、get_maintainer 提示（G14）、`--dt-checks` 的 dt_binding_check/dtbs_check（L3/G1/G3）

## 4. selftest 实测（原始输出 + rc）

命令：`python3 scripts/gate-upstream-series.py --selftest`（2026-12-19 修订后，本机，checkpatch = `~/src/qcom-for-next/scripts/checkpatch.pl`，commit `1745cacf8`），实测 rc=0。

```text
  [selftest] PASS good/good-sample: rc=0 期望 rc=0
  [selftest] PASS neg/no-sob: rc=1 期望 rc=1
  [selftest] PASS neg/ai-sob: rc=1 期望 rc=1
  [selftest] PASS neg/binding-not-split: rc=1 期望 rc=1
  [selftest] PASS neg/binding-no-dual-license: rc=1 期望 rc=1
  [selftest] PASS neg/series-over-15: rc=1 期望 rc=1
  [selftest] PASS neg/checkpatch-error: rc=1 期望 rc=1
  [selftest] PASS neg/no-cover-letter: rc=1 期望 rc=1
  [selftest] PASS neg/no-base-commit: rc=1 期望 rc=1
  [selftest] PASS neg/bad-fixes-tag: rc=1 期望 rc=1
  [selftest] PASS neg/kconfig-no-help: rc=1 期望 rc=1
  [selftest] PASS neg/binding-after-driver: rc=1 期望 rc=1
  [selftest] PASS neg/empty-fixture: rc=2 期望 rc=2
  [selftest] PASS neg/missing-checkpatch: rc=2 期望 rc=2
  [selftest] PASS neg/dt-missing-dtc: rc=2 期望 rc=2
  [selftest] PASS checklist: rc=0 期望 rc=0
  [selftest] PASS good/get-maintainer: rc=0 期望 rc=0
  [selftest] PASS neg/ai-marker-no-disclosure: rc=0 期望 rc=0
  [selftest] PASS good/ai-disclosed: rc=0 期望 rc=0
  [selftest] PASS pos/ai-name-and-gmail: rc=0 期望 rc=0
  [selftest] PASS neg/binding-license-and: rc=1 期望 rc=1
  [selftest] PASS good/range-mode: rc=0 期望 rc=0
  [selftest] PASS good/dt-dts-check: rc=0 期望 rc=0
  [selftest] PASS neg/dt-defconfig-fail: rc=1 期望 rc=1
  [selftest] PASS neg/dt-no-config: rc=1 期望 rc=1
  [selftest] PASS neg/dt-dts-diag: rc=1 期望 rc=1
  [selftest] PASS good/dt-dtsi-check: rc=0 期望 rc=0
  [selftest] PASS neg/dt-dtsi-no-board-dts: rc=2 期望 rc=2
  [selftest] PASS good/dt-binding-check: rc=0 期望 rc=0
  [selftest] PASS neg/dt-binding-check-fail: rc=1 期望 rc=1
  [selftest] PASS pos/ai-human-names: rc=0 期望 rc=0
  [selftest] PASS pos/gemini-platform-name: rc=0 期望 rc=0
  [selftest] PASS neg/ai-glued-codexbot: rc=1 期望 rc=1
  [selftest] PASS good/dt-dtsi-include-scan: rc=0 期望 rc=0
  [selftest] PASS neg/dt-binding-unmapped-dts: rc=2 期望 rc=2
SELFTEST: PASS=36 FAIL=0
```

计数：`SELFTEST: PASS=36 FAIL=0`，rc=0。其中 rc=0 共 13 例（11 正例 + checklist + AI WARN 对照）、rc=1 共 18 例（FAIL 阴性，含新增 `neg/ai-sob-bare-model`：`Signed-off-by: Claude <claude@example.com>` 必 FAIL G4）、rc=2 共 5 例（SKIP 阴性；空夹具/缺 checkpatch/缺 dtc/dtsi 无板级 .dts 源/binding+未映射 DT 同系列）。

阴性/阳性对照覆盖：
- 原 17 例全部保留：无 SoB（`[FAIL] L10`）、AI 自加 SoB（`[FAIL] G4`，含"不得自加 SoB"）、binding 未拆（`[FAIL] L1`）、缺双许可（`[FAIL] G2`）、系列 16 枚（`[FAIL] G8`）、checkpatch ERROR（`[FAIL] L2` 且 `ERROR=1`）、缺 cover letter（G8）、缺 base-commit（G9）、Fixes 格式错（G6）、Kconfig 缺 help（G13）、binding 排在 driver 之后（L1）；空夹具 rc=2 且无 `VERDICT: PASS`；缺 checkpatch rc=2；`--dt-checks` 缺 dtc rc=2 且 dt 面不出现 `[PASS]`；`get-maintainer` 现断言 `[PASS] G14`。
- P1-1 新增：`good/dt-dts-check`（假树先 defconfig 再 CHECK_DTBS=1 单 dtb → `[PASS] L3`）、`neg/dt-defconfig-fail`（前置 defconfig 失败 → `[FAIL] L3` + "前置 defconfig 失败"）、`neg/dt-no-config`（defconfig 不产出 `.config` ⇒ 构建失败必 FAIL，不是假飞）、`neg/dt-dts-diag`（诊断 1 条 > 基线 0 → `[FAIL] L3`）、`good/dt-binding-check` / `neg/dt-binding-check-fail`（dt_binding_check 正/负）。
- P1-2 新增：`good/dt-dtsi-check`（仅改 `sm8750.dtsi` → 映射 `qcom/sm8750-lenovo-elden.dtb` 并 `[PASS] L3`，`must_not` 含 `[N/A] L3`）、`neg/dt-dtsi-no-board-dts`（树内无板级 .dts 源 → `[SKIP] L3`、rc=2，不是 PASS/FAIL）。
- P1-3 新增：`neg/ai-marker-no-disclosure`（`Co-developed-by: John Doe <john@gmail.com>` + `Co-developed-by: Claude <...>` 无披露句 → `[WARN] G4`，不得 `[PASS] G4`）、`good/ai-disclosed`（同标识 + 正文披露句 → `[PASS] G4`）、`pos/ai-name-and-gmail`（`Signed-off-by: Ai Zhang <zhang@example.com>` + `Co-developed-by: Maintainer <m@kernel.org>` + gmail → `[N/A] G4`，不 FAIL/WARN/PASS）。
- P2-4 新增：`neg/binding-license-and`（`GPL-2.0-only AND BSD-2-Clause` → `[FAIL] G2`）。
- P2-5 新增：`good/range-mode`（临时 git 仓 `--range HEAD~1..HEAD` → `[PASS] L1` + `commit 范围模式`）；清理 `ai-sob` 冗余替换与 `bad_driver` 无操作行。
- 第二轮（2026-12-19）新增 5 例：
  - P2-2：`pos/ai-human-names`（`Signed-off-by: Claude Dubois <claude.dubois@example.org>` + `Signed-off-by: Gemini Liu <gem@example.com>` → `[N/A] G4`，不 FAIL/WARN/PASS）、`pos/gemini-platform-name`（正文含主线平台名 `gemini` → `[N/A] G4`，不 WARN）、`neg/ai-glued-codexbot`（`Signed-off-by: CodexBot <bot@example.com>` → `[FAIL] G4` + "不得自加 SoB"）；真 AI 自加 SoB 由既有 `neg/ai-sob`（`Claude <noreply@anthropic.com>`，`[FAIL] G4`）继续覆盖。
  - P2-3：`good/dt-dtsi-include-scan`（假树 3 板 `sm8750-lenovo-elden/mtp/qrd` 均 `#include "sm8750.dtsi"`，仅改 `.dtsi` → `[PASS] L3` 且输出含 3 个 dtb 目标；回落 `BOARD_DTBS` 由既有 `good/dt-dtsi-check` 覆盖）。
  - P2-4：`neg/dt-binding-unmapped-dts`（binding + `arch/arm/boot/dts/vendor/foo.dts` 同系列、`--arch arm64` → rc=2，输出同时含 `[SKIP] L3` 与 `[PASS] G1`，不再整块漏印 G1）。

另：`python3 scripts/gate-upstream-series.py --checklist` rc=0，输出 74 行 / 15 项人工清单。

## 5. 其它实测样例（读数 + rc）

1. **好样本（合成夹具，4 枚 + cover，`/tmp/upstream-gate-demo/good/patches`）**：`python3 scripts/gate-upstream-series.py /tmp/upstream-gate-demo/good/patches --no-maintainer --tree ~/src/qcom-for-next` → **rc=0**，`PASS=14 FAIL=0 WARN=4 SKIP=2 N/A=3`；`VERDICT: PASS（含 SKIP 未核项 2 条，见上）`（SKIP = G14 按 `--no-maintainer` 关闭、dt 检查未请求；该好样本含 binding，故 dt SKIP 文案为「系列触及 binding/DT，但未加 --dt-checks」）。
2. **仓内真 series（只读）**：`python3 scripts/gate-upstream-series.py patches/upstream/aw88461-followup-fix-20261213 --no-maintainer --tree ~/src/qcom-for-next` → **rc=0**，`PASS=4 FAIL=0 WARN=2 SKIP=2 N/A=7`；`[WARN] G6 疑似修复提交未见 Fixes: 标签：1 枚`、`[WARN] G9 单枚补丁未带 base-commit`、`[PASS] L2 ... checkpatch ERROR=0 WARNING=0 CHECK=0`。与 `archive/20261219-denial-line/denial-mainline-lessons-20261219.md:46-47` 同口径。
3. **本机主线树真跑 `--dt-checks`（DTS / DTSI → `CHECK_DTBS=1`，2026-12-19）**：
   - 夹具：`/tmp/upstream-gate-dt-real/dts/patches`（仅改 `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden.dts` 路径）与 `/tmp/upstream-gate-dt-real/dtsi2/patches`（仅改 `arch/arm64/boot/dts/qcom/sm8750.dtsi` 路径）；主线树 `~/src/qcom-for-next`（`1745cacf8`）只读，`O=` 用临时 `/tmp/upstream-gate-dt-obj`（`--dt-obj`），走 build-slot。
   - 命令（DTS）：`python3 scripts/gate-upstream-series.py /tmp/upstream-gate-dt-real/dts/patches --tree ~/src/qcom-for-next --dt-checks --no-maintainer --checkpatch ~/src/qcom-for-next/scripts/checkpatch.pl --dt-obj /tmp/upstream-gate-dt-obj --jobs 12 --dt-timeout 1400`
   - 冷启动首次实测：**rc=1，耗时 40.6s**，输出 `[FAIL] L3 dtbs_check 诊断 3 条 > 基线 0（qcom/sm8750-lenovo-elden.dtb）`，3 条诊断（均为树既有）：
     - `...sm8750-lenovo-elden.dtb: /soc@0/geniqup@8c0000/i2c@888000/pmic@2f: failed to match any schema with compatible: ['willsemi,wl2868c']`
     - `...sm8750-lenovo-elden.dtb: watchdog@16410000 (qcom,apss-wdt-sm8750): compatible: 'oneOf' conditional failed, one must be fixed:`
     - `...sm8750-lenovo-elden.dtb: /soc@0/watchdog@16410000: failed to match any schema with compatible: ['qcom,apss-wdt-sm8750', 'qcom,kpss-wdt']`
     - 说明：`defconfig` 与 dtb 构建均成功（不再有 `Configuration file ".config" not found!`），L3 真跑并如实报诊断。
   - 复用 `--dt-obj` 复跑（同一命令）：修复前曾得到 `诊断 0 条` 假绿（已存在 dtb 被 make 判 up-to-date 跳过校验）；修复为「运行前删除目标 dtb 强制重建/重新校验」后，复跑 **rc=1，耗时 7.3s，仍为 `诊断 3 条 > 基线 0`**，不再假绿。
   - DTSI 夹具命令：`python3 scripts/gate-upstream-series.py /tmp/upstream-gate-dt-real/dtsi2/patches --tree ~/src/qcom-for-next --dt-checks --no-maintainer --checkpatch ~/src/qcom-for-next/scripts/checkpatch.pl --dt-obj /tmp/upstream-gate-dt-obj --dt-baseline 3 --jobs 12 --dt-timeout 600` → **rc=0，耗时 7.3s**，`[PASS] L3 dtbs_check 诊断 3 条 ≤ 基线 3（qcom/sm8750-lenovo-elden.dtb；…）`；`PASS=6 FAIL=0 WARN=2 SKIP=1 N/A=8`。证明 `.dtsi` 改动不再落入 N/A，并映射到板级 dtb 真跑。
4. **commit 范围模式**：selftest `good/range-mode` 覆盖（临时 git 仓 `--range HEAD~1..HEAD` → rc=0，`[PASS] L1` + `commit 范围模式` WARN）；该模式无 cover letter/base-commit 实体，G8/G9 给 WARN（未做机检），不伪造 PASS。
5. **AI 正则直接对照**（`import` 脚本调用 `AI_IDENT_RE` / `AI_DISCLOSURE_RE`）：
   - `Co-developed-by: John Doe <john@gmail.com>` → ident=False, disclosure=False
   - `Co-developed-by: Maintainer <m@kernel.org>` → ident=False, disclosure=False
   - `Signed-off-by: Ai Zhang <zhang@example.com>` → ident=False, disclosure=False
   - `Signed-off-by: Claude <noreply@anthropic.com>` → ident=True, disclosure=False
   - `Co-developed-by: Claude <noreply@anthropic.com>` → ident=True, disclosure=False
   - 第二轮新增（`has_ai_ident` 直接对照，`ident` = 完整判据 / `body` = 正文强标识面）：
     - `Signed-off-by: Claude Dubois <claude.dubois@example.org>` → ident=False, body=False
     - `Signed-off-by: Gemini Liu <gem@example.com>` → ident=False, body=False
     - `Signed-off-by: CodexBot <bot@example.com>` → ident=True, body=True
     - `Signed-off-by: Codex Agent <x@example.com>` → ident=True, body=True
     - `Signed-off-by: Gemini <gemini@anthropic.com>` → ident=True, body=True
     - `arm: gemini: convert to platform remove callback returning void` → ident=False, body=False

## 6. 未覆盖项 / 已知限制

- **只做人工**（脚本 `--checklist` 逐条打印，15 项）：L5、L6、L7、L8、L9、L4（含 module_param 文档化）、G5、G11、G12、G15、G16、G3 的 dt-check-style strict 面、L2 的 WARNING justification、G13 的菜单/default 规则、L1 的 SoC dtsi/板 DTS 拆分（维护者惯例）。
- **机检的部分面**：
  - L1 只判「binding 独立/顺序、DTS 末尾、defconfig 混枚」；一逻辑一 patch 的语义拆分无法机械判定。
  - G3 只经 `make dt_binding_check`（--dt-checks）覆盖 style 阶段；未跑时 SKIP，不判 PASS。**全量 dt_binding_check 未在本机主线树真跑**（只由假树 selftest 正/负例验证命令接口；主线真跑只覆盖了 DTS/DTSI 的 `CHECK_DTBS=1`）。
  - L3 只按诊断总数与 `--dt-baseline` 比较（默认 0）；**继承自 DTSI 的既有 warning 归属分类**未机检（G12 人工）。本机树上 `sm8750-lenovo-elden.dtb` 当前基线是 3 条既有诊断（§5.3），它不是 0；用 `--dt-baseline 0` 会 FAIL，这是诚实读数而非脚本缺陷。
  - `--dt-checks` 默认不加 `W=1`（与 `gate-upstream-dtbs.sh:406` 同口径）；`W=1` 作为 `--dt-w1` 开关，按其严格面可能多出非强制 warning。
  - G14 只是 `get_maintainer.pl` 提示（不校验收件人是否正确、不联网）。
  - G13 只查 help 文本；`default` 与菜单顺序未查。
- **环境依赖**：
  - 无 `scripts/checkpatch.pl`（默认 `~/src/qcom-for-next`，可用 `--tree`/`--checkpatch` 覆盖）→ L2 `[SKIP]` + 整体 rc=2，不判 PASS。
  - `--dt-checks` 需要主线树 + `dtc` + `make` + `dt-doc-validate`（binding 面）；构建走 `build-slot`，默认不跑（避免未持槽/数分钟构建）；缺任一件或 DT 路径无映射 → `[SKIP]` 且整体 rc=2。
  - `--dt-checks` 对 `.dtsi` 的板级映射：先扫 `arch/<arch>/boot/dts/**.dts` 的 `#include` 找全部板级 `.dts`（可多板，如本机树 `sm8750.dtsi` → `sm8750-lenovo-elden/mtp/qrd.dts` 三块板）；找不到再回落 `BOARD_DTBS["arm64"] = ("qcom/sm8750-lenovo-elden.dtb",)`；`--arch` 非 arm64 时无板级映射 → `.dtsi` 改动给 SKIP（不 N/A、不静默通过）。
  - 本机 `~/src/qcom-for-next` 是 shallow（`git rev-list --count HEAD` = 1），无法用 `--range` 在它上面取历史；范围模式由 selftest 临时 git 仓验证。
- **边界**：不改现有门禁语义（未动 `send-gate`/`preflight`/`gate-upstream-dtbs`/`doctor` 子门）；新增脚本只读补丁与主线树，不发送、不落台账。
- **默认路径提示（P2-6，沿用上一轮意见、本轮不改语义）**：系列触及 binding/DT 但未加 `--dt-checks` 时，L3/G1/G3 是 `[SKIP]`（文案明说「系列触及 binding/DT，但未加 --dt-checks…投递前应补跑」），按三态约定整体仍 `rc=0` 且 `VERDICT: PASS（含 SKIP 未核项 N 条）`；不把 SKIP 计 PASS。**调用侧建议**：投递前一律显式带 `--dt-checks`（或 `--dt-obj` 复用缓存）；若调用脚本只看 rc，须另外检查输出中是否含 `[SKIP] L3/G1/G3`，含则不得当作已核 DT。

## 7. 变更文件（本轮）

- 新增：`scripts/gate-upstream-series.py`（门禁脚本；2026-12-19 第一轮 P1/P2 + 第二轮 P2-2..P2-5 修订）
- 新增：`reports/mainline-upstream-gate-scripts-20261219.md`（本报告；2026-12-19 修订）
- 合规指针（§33 孤儿门）：`TASKS/README.md:67` 新增 1 行（本轮只补最小一条）
- 生成索引（§24 / §31 门要求重新生成）：`scripts/README.md`、`reports/README.md`
- 未改：`archive/20261219-denial-line/denial-mainline-lessons-20261219.md`、`archive/20261219-denial-line/review-denial-mainline-lessons-20261219.md` 及现有门禁脚本语义。

## 8. 验证命令与读数

| 命令 | 读数 |
|---|---|
| `python3 scripts/gate-upstream-series.py --selftest`（第二轮修订后） | `SELFTEST: PASS=36 FAIL=0`，rc=0（原 30 条全保留 + 5 条新增 + 1 条 P2 收尾裸模型名 SoB 阴性） |
| `python3 scripts/gate-upstream-series.py --checklist` | 74 行 / 15 项，rc=0 |
| `python3 scripts/gate-upstream-series.py /tmp/upstream-gate-demo/good/patches --no-maintainer --tree ~/src/qcom-for-next` | rc=0，`PASS=14 FAIL=0 WARN=4 SKIP=2 N/A=3` |
| `python3 scripts/gate-upstream-series.py patches/upstream/aw88461-followup-fix-20261213 --no-maintainer --tree ~/src/qcom-for-next` | rc=0，`PASS=4 FAIL=0 WARN=2 SKIP=2 N/A=7` |
| `python3 scripts/gate-upstream-series.py /tmp/upstream-gate-dt-real/dts/patches --tree ~/src/qcom-for-next --dt-checks --no-maintainer --checkpatch ~/src/qcom-for-next/scripts/checkpatch.pl --dt-obj /tmp/upstream-gate-dt-obj --jobs 12 --dt-timeout 1400` | rc=1（冷启动 40.6s；缓存复跑 7.3s），`[FAIL] L3 dtbs_check 诊断 3 条 > 基线 0（qcom/sm8750-lenovo-elden.dtb）`，`PASS=5 FAIL=1 WARN=2 SKIP=1 N/A=8` |
| `python3 scripts/gate-upstream-series.py /tmp/upstream-gate-dt-real/dtsi2/patches --tree ~/src/qcom-for-next --dt-checks --no-maintainer --checkpatch ~/src/qcom-for-next/scripts/checkpatch.pl --dt-obj /tmp/upstream-gate-dt-obj --dt-baseline 3 --jobs 12 --dt-timeout 600` | rc=0（7.3s），`[PASS] L3 dtbs_check 诊断 3 条 ≤ 基线 3（qcom/sm8750-lenovo-elden.dtb）`，`PASS=6 FAIL=0 WARN=2 SKIP=1 N/A=8` |
| `python3 scripts/gen-scripts-index.py` / `reports-index.py`（§24/§31 要求） | 写出 `scripts/README.md`（627 个入口，`gate-upstream-series.py` 描述已为头注释文字、引用 31）/ `reports/README.md`（1718 篇）；两者 `--check` rc=0 |
| `scripts/check-doctor.sh --only 24` / `--only 31` / `--only 33` | 逐门 rc=0，`FAIL=0 WARN=0`（第二轮复跑：24 墙钟 1.171s / 31 0.110s / 33 5.371s） |
| `scripts/check-doctor.sh` | **rc=0**，`== 汇总: FAIL=0  WARN=16  墙钟=13.982s`；16 条 WARN 全部是存量 `out/...img 没有任何 sha 记录`（与本轮新增文件无关），无新增 FAIL/WARN。WARN 数与墙钟相关：复核时独立复跑曾见 `WARN=17`（多 1 条「总墙钟 > 20s」，非本轮引入） |

## 9. 复核意见（P1=3 / P2=5）逐条处置

> 注：本节行号与读数记录于第一轮修订时；后续修订后的现行行号/读数见 §2 与 §10。

| 编号 | 复核结论 | 处置 | 证据（代码 / 实测） |
|---|---|---|---|
| P1-1 | `--dt-checks` 的 dtbs_check 正路径恒红（新 `O=` 无 `.config`），且报告声称覆盖但未真跑 | **已修**：`check_dt` 在 `CHECK_DTBS=1` 前先 `make defconfig`（失败/超时显式 `[FAIL] L3`，不静默）；`--dt-obj` 复用缓存时先删目标 dtb 强制重新校验；报告改为只声称已真跑的 DTS/DTSI 路径，G1/G3 明确未真跑全量 `dt_binding_check` | 代码 `check_dt`:815（defconfig 前置、crash 检测、目标 dtb 清理）；selftest `good/dt-dts-check`、`neg/dt-defconfig-fail`、`neg/dt-no-config`、`neg/dt-dts-diag`；主线真跑 §5.3（40.6s，3 条既有诊断，不再报 `.config` 缺失） |
| P1-2 | `check_dt` 只收 `.dts`，仅改 `.dtsi` 被静默 N/A | **已修**：`check_dt` 同时收集 `.dts`/`.dtsi`；`_dtbs_for_paths` 把 `.dtsi` 按 `BOARD_DTBS`（`qcom/sm8750-lenovo-elden.dtb`，与 `gate-upstream-dtbs.sh:53` 同口径）映射到板级 dtb；N/A 只留给「未改任何 binding/DTS/DTSI」；无法映射/树内无板级 `.dts` 源 → 诚实 SKIP | 代码 `BOARD_DTBS`:88、`_dtbs_for_paths`:774、`check_dt`:815；selftest `good/dt-dtsi-check`（must_not `[N/A] L3`）、`neg/dt-dtsi-no-board-dts`（rc=2 SKIP）；主线 dtsi 真跑 §5.3（`[PASS] L3 … qcom/sm8750-lenovo-elden.dtb`） |
| P1-3 | G4 `AI_DISCLOSURE_RE` 的 `co-developed-by:.*(?:ai|llm)` 无边界子串被 gmail/maintainer 击穿（假 PASS）；`AI_IDENT_RE` 的 `a\.?i\.?` 把 `Ai Zhang` 误判（假 FAIL） | **已修**：删除 `co-developed-by:.*(?:ai|llm)`；`AI_IDENT_RE` 改为显式名字/`AI/LLM + agent/assistant/model/tool` 且全部词边界，去掉裸 `a\.?i\.?`；`AI_DISCLOSURE_RE` 限定披露句短语并加词边界 | 代码 `AI_IDENT_RE`:74、`AI_DISCLOSURE_RE`:78；selftest `neg/ai-marker-no-disclosure`（WARN，不 PASS）、`good/ai-disclosed`、`pos/ai-name-and-gmail`（`[N/A] G4`）；§5.5 正则直接对照 5 行 |
| P2-1 | 报告「12 条阴性对照」计数错；doctor WARN 数时钟相关 | **已修**：§0/§4 改为精确计数（30 例 = rc=0 10 例 + FAIL 16 例 + SKIP 4 例）；§8 注明 `WARN=16` 为墙钟 13.982s 时读数，复核复跑曾见 17（多 1 条墙钟 WARN，非本轮引入） | 本报告 §0/§4/§8；实测 `/tmp/final-selftest.txt` 与 `/tmp/doctor-full.txt` |
| P2-2 | `--dt-checks` 每次冷启全量 + 写死 ARCH/CROSS_COMPILE | **已修**：加 `--dt-obj` 复用缓存 obj（默认仍临时目录并清理）、`--arch`（默认 arm64）、`--cross-compile`（默认 `aarch64-linux-gnu-`）；DTS/DTSI 映射按 `--arch` 过滤，非 arm64 无映射给 WARN/SKIP | 参数 `main`:1470 起；`check_dt`:815；主线实测 `--dt-obj` 缓存复跑 7.3s（§5.3） |
| P2-3 | `W=1` 严格面与主线口径需对齐（可能把非强制 warning 计 FAIL） | **已修**：默认**不加** `W=1`（与 `gate-upstream-dtbs.sh:406` 对齐），`W=1` 改为 `--dt-w1` 开关；报告 §2/§6 注明口径 | 代码 `check_dt`:815（`["W=1"] if opts.dt_w1`）；`main` 参数 `--dt-w1`；主线真跑默认无 `W=1` 仍产出 3 条既有诊断 |
| P2-4 | G2 只做子串同时含两词，会放过 `AND` | **已修**：`DUAL_LICENSE_RE` 精确匹配 `GPL-2.0-only OR BSD-2-Clause` / `BSD-2-Clause OR GPL-2.0-only`（允许括号、大小写不敏感），`AND` 判红 | 代码 `DUAL_LICENSE_RE`:84、`check_binding_license`:521；selftest `neg/binding-license-and`（`[FAIL] G2`）与好样本 `[PASS] G2` |
| P2-5 | selftest 死代码/弱断言；`--range` 与 `--dt-checks` 正例缺自证；DT 系列不给 `--dt-checks` 仍绿需提示 | **已修**：清理 `ai-sob` 冗余替换与 `bad_driver` 无操作行；`get-maintainer` 断言改为 `[PASS] G14`；补 `good/range-mode`、`good/dt-dts-check`、`good/dt-dtsi-check`、`good/dt-binding-check` 等正例与相应负例；未加 `--dt-checks` 且触及 binding/DT 时 SKIP 文案明确「投递前应补跑」，报告 §6 显式提示默认路径与退出码口径 | 代码 `run_selftest`:1186 起；selftest 30/30；本报告 §4/§6 |

## 10. 第二轮复核意见（P2-2..P2-6）逐条处置（2026-12-19）

依据：`reports/review-mainline-upstream-gate-scripts-20261219.md`（第二轮，P0=0 / P1=0 / P2=6；P2-1 的 `TASKS/README.md:67` 数字已在父会话改为 30/30，后随本轮 selftest 增至 35/35 再同步）。

| 编号 | 复核结论 | 处置 | 证据（代码 / 实测） |
|---|---|---|---|
| P2-2 | `AI_IDENT_RE` 对裸 `claude|gemini|codex` 误伤（`Claude Dubois`/`Gemini Liu` 假 FAIL；正文主线平台名 `gemini` 假 WARN）；`CodexBot` 漏检 | **已修**：`AI_IDENT_RE` 拆为强标识（显式厂牌/模型/域/粘连词，含 `codexbot` 与 `(claude|gemini|codex)[-_ ]?(bot|agent|assistant|model)`）；裸名字由 `has_ai_ident` 要求同文本出现 AI 厂牌域或 `agent|bot|assistant|model|llm|ai` 上下文；marker 扫描面 = author+trailers（完整判据）+ 正文（`strong_only=True` 只认强标识） | 代码 `AI_IDENT_RE`:77、`AI_NAME_RE`:84、`AI_NAME_CONTEXT_RE`:85、`has_ai_ident`:88、`check_sob_and_ai`:406；selftest `pos/ai-human-names`、`pos/gemini-platform-name`、`neg/ai-glued-codexbot`（+既有 `neg/ai-sob` 真 AI 仍 FAIL）；§5.5 直接对照 6 行 |
| P2-3 | `.dtsi` 板级映射固定只映射 elden（`sm8750.dtsi` 实为 3 板共用，mtp/qrd 漏检） | **已修**：新增 `_boards_including_dtsi`，扫 `arch/<arch>/boot/dts/**.dts` 的 `#include` 找全部板级 dtb；找不到再回落 `BOARD_DTBS` | 代码 `_boards_including_dtsi`:795、`_dtbs_for_paths`:826；selftest `good/dt-dtsi-include-scan`（3 板全映射 `[PASS] L3`）+ 既有 `good/dt-dtsi-check`（回落后仍映射 elden） |
| P2-4 | `check_dt` 早退在 binding 检查前，同系列含 binding 时整块漏印 G1 | **已修**：早退拆两步——无 binding 时保留原早退；有 binding 时把 L3 未映射 SKIP 挪到 binding 检查之后，G1 仍真跑 | 代码 `check_dt`:868；selftest `neg/dt-binding-unmapped-dts`（rc=2，输出同时含 `[SKIP] L3` 与 `[PASS] G1`） |
| P2-5 | `scripts/README.md:629` 描述为 `(无头注释)`（`ast.parse` 只读 64 KiB 截断，docstring 解析失败） | **已修**：文件顶部 shebang 后补 2 行 `#` 注释（`gen-scripts-index.py` 在 docstring 解析失败时回落取注释块），重生成索引 | `scripts/gate-upstream-series.py:2-3`；`scripts/README.md` 现为 `主线 Linux 上游化验收门禁（L/G 可机械检查项）`（引用 31）；`gen-scripts-index.py --check` rc=0 |
| P2-6 | DT 系列不带 `--dt-checks` 默认路径仍 rc=0 `VERDICT: PASS（含 SKIP）` | **保持现状（不改语义）**：三态约定与 SKIP 文案已在 §6 文档化；本轮把「调用侧建议」写清（投递前显式带 `--dt-checks`，或调用侧另查输出是否含 `[SKIP] L3/G1/G3`） | 本报告 §6「默认路径提示（P2-6…）」；无代码改动 |

第二轮验证读数（2026-12-19，本机）：`--selftest` `SELFTEST: PASS=36 FAIL=0` rc=0；`--checklist` 74 行/15 项 rc=0；真实 series `patches/upstream/aw88461-followup-fix-20261213 --no-maintainer --tree ~/src/qcom-for-next` → rc=0，`PASS=4 FAIL=0 WARN=2 SKIP=2 N/A=7`（与修订前一致，无回归）；`gen-scripts-index.py --check` rc=0（627 入口）；`reports-index.py --check` rc=0（1718 篇）；`check-doctor.sh --only 24/31/33` 逐门 rc=0 FAIL=0 WARN=0（1.171s / 0.110s / 5.371s）。


### 10.1 第三轮 P2 收尾（2026-12-19）

- `scripts/gate-upstream-series.py`：`check_sob_and_ai` 对 trailer display name 恰为单 token 模型名（`claude|gemini|codex`，忽略域）判 AI 自加 SoB（FAIL G4；`Claude Dubois`/`Gemini Liu` 仍不误伤）；`_dtbs_for_paths` 的 `.dtsi` 无直接 include 回落 `BOARD_DTBS` 时加 `[WARN] L3`（不再静默假绿）；selftest 新增 `neg/ai-sob-bare-model` → `SELFTEST: PASS=36 FAIL=0` rc=0；真实 series 无回归（`PASS=4 FAIL=0 WARN=2 SKIP=2 N/A=7` rc=0）。
- 报告计数修正：rc=0 分项 13 = 11 正例 + checklist + AI WARN 对照；§9 加注「行号/读数为第一轮修订时」。
- 第三轮 reviewer 复核记 `reports/review-mainline-upstream-gate-scripts-20261219.md`（PASS-WITH-NOTES，P0=0/P1=0，新 4 条 P2 皆 report-only 且本条已收 3 项）。
