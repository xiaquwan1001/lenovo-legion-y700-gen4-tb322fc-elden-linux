# 复核：主线上游化门禁脚本（第二轮 · 同一条门复跑）

复核对象：`scripts/gate-upstream-series.py`（1547 行，可执行）、`reports/mainline-upstream-gate-scripts-20261219.md`（209 行）、附带变更 `TASKS/README.md`（+1 行 `:67`）/`scripts/README.md`/`reports/README.md`（生成索引）。
上一轮报告：`.pi/sessions/subagent-artifacts/outputs/0e794761-5891-4f53-87a8-a461c3700129/reports/review-mainline-upstream-gate-scripts-20261219.md`（P1=3 / P2=5）。
复核性质：只读；未改仓库、未 commit、未联网、未碰设备；自造样本与临时 obj 均在 `/tmp` 且已清理（复核结束 `git status --short` 与开始时完全一致：3 个 M + 2 个 ??）。

## Review

**Verdict: PASS-WITH-NOTES**（P0=0 / P1=0 / P2=6；可以提交，建议顺手改 `TASKS/README.md:67` 的陈旧数字）

### 摘要（≤20 行）

- 上一轮 3 条 P1 全部真修好，已用独立复跑 + 自造样本逐条验证（非采信 worker 自报）：
  - **P1-1 已修**：`check_dt` 在 `CHECK_DTBS=1` 前先 `make defconfig`（`scripts/gate-upstream-series.py:887-896`，失败/超时显式 `[FAIL] L3`），复用 `--dt-obj` 时先删目标 dtb 强制重新校验（`:903-908`）。我在本机主线树 `~/src/qcom-for-next`（`1745cacf8`）用**新建** `/tmp` obj 真跑 `.dtsi` 夹具：**41.7 s 冷启动，rc=1，`[FAIL] L3 dtbs_check 诊断 3 条 > 基线 0`**，3 条诊断文本与报告 §5.3 逐字一致（wl2868c / apss-wdt-sm8750 两条），不再出现 `Configuration file ".config" not found!`；同一 obj 复跑 **7.4 s**，仍报 3 条（**不再假绿**）。
  - **P1-2 已修**：`.dtsi` 纳入（`:820-823`）+ 板级映射（`BOARD_DTBS`:88、`_dtbs_for_paths`:774-813）。自造「只改 `arch/arm64/boot/dts/qcom/sm8750.dtsi`」样本：`--dt-checks --dt-baseline 3` → `[PASS] L3 … qcom/sm8750-lenovo-elden.dtb` rc=0（真跑 41.7 s/7.6 s）；不给 `--dt-checks` → `[SKIP] L3/G1/G3 系列触及 binding/DT，但未加 --dt-checks`（**不再 N/A**）；`--arch arm` 不匹配 → `[SKIP] L3 DT 改动未映射…` **rc=2**（不给 PASS）；缺 dtc / 缺树同样 `[SKIP]` **rc=2**。
  - **P1-3 已修**：正则重写（`AI_IDENT_RE`:74-77、`AI_DISCLOSURE_RE`:78-81）。实测（import 脚本直测 + 端到端自造补丁）：`Co-developed-by: John Doe <john@gmail.com>` → ident=False/disc=False，端到端 `[N/A] G4`（不再被 gmail 击穿成假 PASS）；`Co-developed-by: Claude <noreply@anthropic.com>` → `[WARN] G4`；`Signed-off-by: Ai Zhang <zhang@example.com>` → `[N/A] G4`（不再假 FAIL）；`Good` 披露句（`prepared with Claude` 等 12 条正例）全命中。
- 上一轮 5 条 P2 均逐条落地并复核：P2-1 计数已改（我实测 rc=0 10 例 / rc=1 16 例 / rc=2 4 例 = 30，与报告 §0/§4 完全一致）；P2-2 `--dt-obj`/`--arch`/`--cross-compile`（`:1483-1487`）；P2-3 `--dt-w1` 默认关、默认与 `gate-upstream-dtbs.sh:406` 同口径（`:909`）；P2-4 `DUAL_LICENSE_RE` 精确 `OR`（`:84-85`）+ selftest `neg/binding-license-and`；P2-5 死代码已清（无 `replace("if","if")`）、`get-maintainer` 断言 `[PASS] G14`、`good/range-mode` 已加、默认路径提示写进 §6。
- `--selftest` 我实跑：**`SELFTEST: PASS=30 FAIL=0`，rc=0**（与报告 §4 的 30 行原始输出逐行一致）。
- 报告数字复核：`--checklist` 74 行/15 项 rc=0 ✓；demo 好样本 `PASS=14 FAIL=0 WARN=4 SKIP=2 N/A=3` rc=0 ✓；仓内 `patches/upstream/aw88461-followup-fix-20261213 --no-maintainer` `PASS=4 FAIL=0 WARN=2 SKIP=2 N/A=7` rc=0 ✓；`gen-scripts-index.py --check` 627 ✓ / `reports-index.py --check` 1717 ✓；`check-doctor.sh --only 24/31/33` 逐门 rc=0 FAIL=0 WARN=0 ✓；全量 `check-doctor.sh` **rc=0 FAIL=0 WARN=16 墙钟 16.101s** ✓（§8 的「时钟相关 17」已注明）。
- **诚实声明核对**：`make dt_binding_check` 未真跑已在 §0/§6/§13 明确写出；我另用 60 s 限时直跑 `make -C ~/src/qcom-for-next O=/tmp/... ARCH=arm64 dt_binding_check` 观察到进程正常推进到 `DTEX`（无 `.config` 报错，证明 G1 路径可行，非恒红），并确认 `~/src/qcom-for-next` 仍 clean。`--dt-baseline 0` 默认对存量 3 条诊断会 FAIL 已在 §6 写清（我用 `--dt-baseline 0` 复跑得 rc=1，与声明一致）。
- 新发现问题均为 P2（见 Findings）：`TASKS/README.md:67` 指路行仍写「selftest 17/17 PASS」（陈旧数字，应为 30/30）；`AI_IDENT_RE` 对裸 `claude|gemini|codex` 仍有误伤（`Signed-off-by: Claude Dubois` → 假 FAIL；正文里主线真实 SoC 名 `gemini` → 假 WARN）；`.dtsi` 板级映射固定只映射 elden（`sm8750.dtsi` 实为 3 板共用）；`check_dt:854` 早退会漏印 G1 SKIP；`scripts/README.md:629` 索引描述为 `(无头注释)`。
- 是否可提交：**可提交**（P0=0/P1=0）。建议提交前顺手把 `TASKS/README.md:67` 的 `17/17` 改为 `30/30`（一行改动，不必重开复核）。

### Correct（已核正确，独立复跑）

- 三态退出码与 SKIP 不冒充 PASS：自造 `.dtsi` 无 `--dt-checks` → `[SKIP] L3/G1/G3 …` 且 rc=0 但 `VERDICT: PASS（含 SKIP 未核项 2 条）`；缺 dtc/缺树/`--arch` 不匹配 → `[SKIP]` **rc=2**；`--checklist` rc=0。
- `check_dt` 走 build-slot（`_slot_take`:752-763 持槽 `--jobs/--pid/--quiet`、`_slot_drop`:765-771）且 `finally` 里 drop + 清临时 obj（`:933-936`）；`keep_obj` 时保留（`:860-865`）。
- 真实主线树只读：我跑完全部 dt 检查后 `git -C ~/src/qcom-for-next status --short` 为空。
- `--dt-w1`、`--dt-baseline`、`--dt-timeout`、`--jobs`、`--dtc` 参数齐（`:1478-1494`）；`dt_binding_check` 缺 `dt-doc-validate` → `[SKIP] G1` core（`:870-872`）。
- 报告 §2 的脚本行号索引逐条对得上（372/387/427/460/521/552/580/606/627/671/709/774/815、:74/:78/:84/:88）。
- 索引门与孤儿门：`gen-scripts-index.py --check` rc=0（627 入口）、`reports-index.py --check` rc=0（1717 篇）、doctor 24/31/33 逐门 rc=0 FAIL=0；`git diff` 只含 `TASKS/README.md:67`(+1)、`scripts/README.md`、`reports/README.md` 与两个新增件，未改既有门禁脚本。
- `scripts/gate-upstream-series.py` 可编译（`py_compile` OK）、可执行位在；selftest 夹具走 `_run_gate` 真子进程 + 临时 git 仓 `GIT_CONFIG_GLOBAL=/dev/null` + `finally: shutil.rmtree`（`:1186-1465`），零写仓库。

### Findings（全部 P2，report-only）

**Finding: P2-1 — `TASKS/README.md:67` 指路行的 selftest 数字陈旧（17/17 vs 实测 30/30）**
- 位置：`TASKS/README.md:67`（本轮新增行）：「…`--checklist` 人工清单，selftest 17/17 PASS）：`reports/mainline-upstream-gate-scripts-20261219.md`。」
- 依据：我实跑 `SELFTEST: PASS=30 FAIL=0`；报告 §0/§4/§8 也写 30/30。该行是上一轮的旧数字，修订时未同步。
- 最小修法：`17/17` → `30/30`（一字改动，不动索引门）。

**Finding: P2-2 — `AI_IDENT_RE` 对裸 `claude|gemini|codex` 有残留误伤（假 FAIL / 假 WARN）**
- 位置：`scripts/gate-upstream-series.py:74-77`（`AI_IDENT_RE`）；使用点 `:395`（SoB→FAIL）、`:412`（marker→WARN）。
- 依据（import 脚本直测 + 端到端自造补丁）：
  - `Signed-off-by: Claude Dubois <claude.dubois@example.org>` → `AI_IDENT_RE.search` True，端到端输出 `[FAIL] G4 AI/agent 自加 Signed-off-by：1 处`（rc=1，**假 FAIL**）；`Signed-off-by: Gemini Liu <gem@example.com>` 同样 `[FAIL] G4`（我自造，见 c4 样本）。
  - 主线真实平台名 `gemini`（`MAINTAINERS:2953 ARM/CORTINA SYSTEMS GEMINI ARM ARCHITECTURE`、`arch/arm/mach-gemini/`、`drivers/crypto/gemini/`）：提交正文写 `arm: gemini: convert to platform remove callback returning void` → `AI_IDENT_RE.search` True → 会给 `[WARN] G4 检出 AI 标识…无披露句`（**假 WARN**，不阻塞但误导）。
  - 反向漏检：`Signed-off-by: CodexBot <bot@example.com>` → False（`\bcodex\b` 不吃粘连词），轻微。
- 说明：方向是保守（假 FAIL/WARN，不是假 PASS），且报告 §2 只声称「不误伤 gmail/maintainer 与 Ai Zhang」（已实测成立）。故记 P2 而非 P1。
- 最小修法：裸 `claude|gemini|codex` 仅在同时出现 AI 厂牌域（`anthropic.com|openai.com|gemini.google.com|…`）或 `agent|bot|assistant|model` 词时才判 ident；`marker` 扫描面收窄到 author+trailers（正文只看显式披露句/强标识），避免主线 `gemini` SoC 误 WARN。

**Finding: P2-3 — `.dtsi` 板级映射固定只映射 elden，主干 dtsi 的其它板漏检**
- 位置：`scripts/gate-upstream-series.py:88`（`BOARD_DTBS = {"arm64": ("qcom/sm8750-lenovo-elden.dtb",)}`）、`:796-802`。
- 依据：`~/src/qcom-for-next/arch/arm64/boot/dts/qcom` 下 `sm8750.dtsi` 被 **3** 块板 include：`sm8750-lenovo-elden.dts` / `sm8750-mtp.dts` / `sm8750-qrd.dts`（`grep -l "sm8750.dtsi" *.dts` 实测）。只映射 elden ⇒ mtp/qrd 上的 dtbs_check 诊断不计入 `--dt-baseline` 比较。
- 说明：与 `scripts/gate-upstream-dtbs.sh:53` 同口径且报告 §6 已披露「固定为 BOARD_DTBS」，对本仓（唯一板 elden）可接受；属覆盖边界。
- 最小修法（可选）：把固定元组换成「扫 `arch/<arch>/boot/dts/**.dts` 里 include 该 `.dtsi` 的板列表」，找不到再回落 `BOARD_DTBS`。

**Finding: P2-4 — `check_dt:854` 早退会整块跳过 G1（只印 L3 SKIP，不印 `[SKIP] G1`）**
- 位置：`scripts/gate-upstream-series.py:853-857`（`if dt_paths and not dtbs: out.skip("L3", ...); return`）在 binding 检查（`:867-885`）**之前**。
- 依据（自造样本：一枚补丁同时改 `Documentation/devicetree/bindings/foo/bar.yaml` + `arch/arm/boot/dts/vendor/foo.dts`，`--dt-checks --arch arm64` 于假树）：输出只有 `[SKIP] L3 DT 改动未映射…`，**完全没有 G1 行**（既不 PASS 也不 SKIP）。属「未核项不打印」的诚实性小缺口，非假 PASS。
- 最小修法：把早退挪到 binding 块之后，或早退前补一行 `out.skip("G1", "同系列 DT 路径未映射，本次未跑 dt_binding_check", core=True)`。

**Finding: P2-5 — 索引里新脚本描述为 `(无头注释)`**
- 位置：`scripts/README.md:629`（`| scripts/gate-upstream-series.py | (无头注释) | 1 |`）；全表仅 3/627 条如此（另两条为 `bot-review-check.py`、`vk-identity.py`）。
- 依据：`gen-scripts-index.py` 取 `#` 头注释，本脚本只有 docstring。
- 最小修法（可选）：文件顶部补 1-2 行 `#` 注释（如 `# gate-upstream-series.py — 主线 L/G 门禁（L1/L2/L3/G1–G4/G6–G10/G13/G14）`），重生成索引。

**Finding: P2-6 — DT 系列不带 `--dt-checks` 的默认路径仍 rc=0 `VERDICT: PASS`（已文档化，沿用上一轮意见）**
- 位置：`script:826-833`；报告 §6「默认路径提示」。
- 依据：自造 `.dtsi` 样本不带 `--dt-checks` → rc=0、`PASS=6 FAIL=0 WARN=1 SKIP=2 N/A=8`、`VERDICT: PASS（含 SKIP 未核项 2 条）`，SKIP 文案含「投递前应补跑」。
- 说明：符合本仓三态约定且报告已写明；如需更严可在调用侧检查输出是否含 `[SKIP] L3/G1/G3`。（仅登记，非新问题。）

### 上一轮逐条核验表

| 编号 | 上一轮结论 | 本轮复核 | 证据 |
|---|---|---|---|
| P1-1 | `--dt-checks` 正路径恒红（新 O= 无 `.config`），且未真跑 | **已修** | 真跑：新建 obj 41.7 s、rc=1、3 条既有诊断；缓存复跑 7.4 s 仍 3 条（不假绿）；`make dt_binding_check` 60 s 限时跑到 DTEX（G1 路径可行） |
| P1-2 | 改 `.dtsi` 静默 N/A | **已修** | `_dtbs_for_paths`:774-813；自造 dtsi 样本 → `[PASS] L3`/`qcom/sm8750-lenovo-elden.dtb`；无 `--dt-checks` → SKIP；`--arch` 错→ SKIP rc=2 |
| P1-3 | G4 披露/署名正则假 PASS + 假 FAIL | **已修** | `:74-81`；直测+端到端 4 组样本；残留 Claude/Gemini 误伤见 P2-2 |
| P2-1 | 阴性计数错 / doctor WARN 时钟相关 | **已修** | 实测 30 = 10+16+4；doctor 复跑 FAIL=0 WARN=16 墙钟 16.101s，§8 已注明 17 的由来 |
| P2-2 | 冷启全量 + 写死 ARCH/CROSS | **已修** | `--dt-obj`/`--arch`/`--cross-compile`（:1483-1487）、`:860-865`、`:788-793` 按 arch 过滤 |
| P2-3 | `W=1` 口径 | **已修** | `:909` 默认不加、`--dt-w1` 开关；报告 §2/§6 注明 |
| P2-4 | G2 只做子串（放过 `AND`） | **已修** | `DUAL_LICENSE_RE`:84-85 + `check_binding_license`:537；selftest `neg/binding-license-and` rc=1 |
| P2-5 | selftest 死代码/弱断言、`--range`/dt 正例缺自证 | **已修** | 无 `replace("if","if")`；`good/range-mode`、4 个 dt 正例 + 5 个 dt 负例；`good/get-maintainer` 断言 `[PASS] G14`；§6 默认路径提示 |

### 未执行 / 限制
- 未跑全量 `make dt_binding_check`（只 60 s 限时观察到推进到 DTEX，O= 在 `/tmp`，主线树保持 clean）；未跑设备/联网/commit；未改任何仓内文件。
- 我自造的 `/tmp` 样本、临时 obj（`/tmp/upstream-gate-dt-obj-rv`、`/tmp/rv-*`）已全部删除；`scripts/__pycache__/gate-upstream-series.cpython-314.pyc`（我 `py_compile` 生成，gitignored）已删除。
- 建议 supervisor 提交前顺手：`TASKS/README.md:67` `17/17` → `30/30`；如需更稳可同轮做 P2-2/P2-4 的 2 行收紧。

**Merge verdict: OK with notes**（P0=0、P1=0、P2=6；可提交）
