# REPORT: 2026-12-04 收尾事务队列（Q1）— 验收读数

> lane 目录：`.pi/plans/2026-12-04-收尾事务队列/`；规划与 lane 表 = `PLAN.md`；可执行门 = `gate.sh`。

## 0. 交付件

| 件 | 行数 | 作用 |
|---|---|---|
| `scripts/close-txn.sh` | 462 | 收尾六步事务（preflight / gens / counts / doctor / device / git），三态退码 0/1/3 + 用法 2 |
| `scripts/close-txn-selftest.sh` | 300 | 离线自检（7 个桩替掉全部被调件），**56/56 PASS** |
| `.pi/plans/2026-12-04-收尾事务队列/gate.sh` | 152 | lane C/D 可执行门（A 静态 + S 分层自测 + X 反向控制） |
| `.pi/AGENT-OPS.md` §5 | +1 段 | 收尾定义新增「一条命令版」指针（原五项清单不废止） |
| `scripts/README.md` | 生成器重生成 | 新入口注册（`--check-struct` rc=0） |

## 1. 验收读数（父代理独立复跑，命令可复现）

| # | 判据 | 命令 | 读数 |
|---|---|---|---|
| 1 | 自检 | `bash scripts/close-txn-selftest.sh` | **56/56 PASS**，rc=0 |
| 2 | lane C 门 | `bash .pi/plans/2026-12-04-收尾事务队列/gate.sh --lane c` | **rc=0**，16 项全 ok |
| 3 | lane D 门 | `...gate.sh --lane d` | 见 §4 |
| 4 | 真仓只读试跑 | `bash scripts/close-txn.sh` | rc=**3**（判据绿 + 待人工）：`doctor fail=0 warn=17`、`dirty=5`、`github/main+93 origin/main+26` |
| 5 | 真仓修复档 | `bash scripts/close-txn.sh --fix --only gens` | rc=0，12.7 s（`gen-history` 补 2 条、`scripts/README.md` 重生成） |
| 6 | doctor 全量 | `bash scripts/check-doctor.sh` | FAIL=0（WARN 存量 17） |

## 2. 阴性对照（门会红，不是恒绿）

| 对照 | 做法 | 期望 | 实测 |
|---|---|---|---|
| doctor 红 | 桩 `CTX_DOCTOR` 输出 `{"fail":2}` 且 rc=1 | 主件 rc=1 且 JSON `"fail":1` | ✅（gate X 项） |
| dirty 未提交 | 桩 git `status` 2 行、不给 `--commit` | rc=3（ATTN 不是 FAIL） | ✅（自检 ④） |
| 未推送 | 桩 ahead=3、不给 `--push` | rc=3 且 detail 含 `github/main+3` | ✅（自检 ⑥） |
| https 远端 | 桩 url=`https://…` + `--push` | rc=1，0 次 push | ✅（自检 ⑦） |
| 设备不可达 | 桩 rc=3 | 判 SKIP、总 rc 不因此变红 | ✅（自检 ⑧） |
| dry-run | `--dry-run --device --push` | 桩 0 次调用、不建日志目录、工作区不变 | ✅（自检 ⑨ + gate S2） |

## 3. 过程中修掉的自身缺陷（都属「门自己制造假绿/假红」一类）

1. `--only` 的 `case` 模式引号写错 ⇒ `bash -n` 直接语法错（第一次跑即暴露）。
2. `preflight` 用 ATTN 表达 dirty/领先 ⇒ `--commit --push` 场景下「已处理项」被重复算进退出码（自检 ⑤⑥ 抓到，实测 rc=3 假红）。改成 preflight 只观测、判决只由 `git` 步出。
3. 设备关闭态曾记成 `PASS`（语义降级：没跑 = 绿）。改为独立 `SKIP` 态。
4. 自检桩的环境变量名 `gen_history` 小写 ⇒ `--fix` 路径永远不被触发（假绿）。改用 `tr 'a-z-' 'A-Z_'` 生成 `STUB_GEN_HISTORY_STALE`。

## 4. lane D 读数

（`gate.sh --lane d` 结果见下方追加行；含全量 doctor。若有 FAIL 一律记在此处，不吞。）

## 5. 未做（明确留口，不做隐性承诺）

- **不接 `check-doctor`**：新增「收尾事务」门需要先有跨轮稳定性样本，否则又是一条「门自己制造假 FAIL」。
  `close-txn` 目前是**使用者显式调用**的入口，不进 doctor。
- **不自动推送**：`--push` 只推 `main` 到 `github`/`origin`（SSH），禁 force；本轮积压的 93/26 条由使用者决定何时推。
- **不替代 Q2（设备窗队列）/ Q3（待批触发器）/ Q4（夜间只读队列）**：本件只吃掉「收尾」这一段认知负载。
