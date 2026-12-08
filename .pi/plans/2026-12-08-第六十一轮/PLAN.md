# 第六十一轮（2026-12-08）PLAN —— 三条「用户已选」的 host lane

> 来源：第六十轮收口后我给的三条推荐，用户 2026-12-08 会话内「可以，都按照推荐选。派发」。
> 写面互斥（补丁目录不同、脚本只有一条 lane 碰、设备只有一条 lane 碰）；`gate.sh` 在本目录。

| lane | 目标 | 执行者 | 写面 | gate |
|---|---|---|---|---|
| **G** | **dwc3 那 5 条差集的上游 patch 备料**：按 `reports/t82-dt-diffset-attribution-r60-20261208.md` 的收口清单，针对 `qcom,snps-dwc3` 顶层 `unevaluatedProperties` 拒掉 `dr_mode`/`phys`/`snps` 组 + 本地四属性的 5 条诊断，判断「该改我们的 DT」还是「该提上游 binding patch」，并按判断出件（补丁 + 说明），跑 `dt_binding_check` / `msg-style-check` | worker（`custom.ustc-pool/ustc-glm`） | `patches/upstream/dwc3-dt-*`、`reports/t82-dwc3-upstream-r61-20261208.md` | `gate.sh --lane g` |
| **H** | **T86 nt36536 `reset-gpios` 可选化**：系列 core 强制 `devm_gpiod_get("reset")` ⇒ 唯一 in-tree 用户（本机）probe 不起。出「驱动 optional 路线」补丁 + 上机验证（`evtest` 出事件即算 probe 成功；真手指坐标仍归人） | worker（`custom.ustc-pool/ustc-dsf`） | `patches/upstream/nt36536-*`、`reports/t86-reset-optional-r61-20261208.md` | `gate.sh --lane h` |
| **I** | **R2/R4/R6 三条风格规则**做进 `scripts/msg-style-check.py`（词袋复述、跨文件实现复述、重复注释块），一律 warn 级、不改 BLOCK 语义；每条要 NEG/POS + 全量双跑比对 | worker（`custom.ustc-pool/ustc-dsf2`） | `scripts/msg-style-check.py`、`reports/msg-style-r246-r61-20261208.md` | `gate.sh --lane i` |

## 判据

- **G**：① 5 条诊断逐条给结论（改 DT / 提上游），附 `docs`/schema 行号证据；② 若判上游 ⇒ 出**可直接投**的 binding patch（`dt_binding_check` 通过、`msg-style-check` 无 RED、`git apply --check` 在 pristine 树可落）；③ 若判改 DT ⇒ 出 DTS patch 并跑 `dtbs_check`；④ 明写**不投递**。
- **H**：① 补丁按「驱动 optional」路线（不动 DT 是底线；若两条都可行要给理由选一）；② `git am` 落 pristine 树 rc=0 + 模块 `W=1 -Werror` 编译 rc=0；③ 上机：装模块/重启后 `evtest` 命名能出事件（或 `dmesg` probe 成功证据），失败要如实写；④ 明写不投递。
- **I**：① 每条规则 NEG（必命中）+ POS（不误报）；② `--selftest` 全绿（含既有 12 例）；③ 对 `patches/upstream/*/` 全量双跑（改前 HEAD 版 vs 改后）**RED 集合必须相同**、只允许新增 WARN；④ 明写不改 BLOCK 语义。

## 边界

- G 只写 `patches/upstream/dwc3-dt-*` 与自己报告；不动 `arch/arm64/boot/dts/qcom/sm8750-lenovo-elden*`（要改也只在补丁里体现，不动仓内 DT）。
- H **独占设备**（本轮只有它连设备）；不动仓内 DT；内核树一律用 worktree（`build/replay-20261129/pristine-7.3.6` 是新 worktree 起点，不要在该树上直接改）。
- I 只碰 `scripts/msg-style-check.py`；全量双跑用 `git show HEAD:scripts/msg-style-check.py`（注意本轮之前它已被改过，比对基准 = 本 lane 开局时的 HEAD 版本）。
- 三条都零外发、不 `git commit`、不 push。
