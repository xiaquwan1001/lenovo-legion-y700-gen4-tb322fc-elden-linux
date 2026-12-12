# PLAN: 2026-12-04 资源槽自取自放（Q5）

来源：瓶颈分析 Q5。动机（数字）：`build-slot` 只有 **2 个**脚本接入、`mem-slot` **0 个**；
内核构建全仓都走 `scripts/env-build.sh` 的 `kbuild()`（唯一 choke point），却一直是裸
`make -j${JOBS:-$(nproc)}` ⇒ 「多 agent 同时编合计 52 线程踩满」靠 L0 现场记账（全局硬规则 17）。

## 0. 现状读数

| 项 | 读数 | 命令 |
|---|---|---|
| build-slot 接入 | 2 个脚本 | `grep -l build-slot scripts/*.sh \| wc -l` |
| mem-slot 接入 | **0** | `grep -l mem-slot scripts/*.sh \| wc -l` |
| 内核构建唯一入口 | `kbuild()`（`build-kernel`/`iterate`/`mod-loop`/打包脚本全走它） | `grep -n 'kbuild\ ' scripts/*.sh` |
| 内存事故基准 | 2026-11-26 `cargo test --tests` 14 个 rust-lld 峰值 ~24 GB，整机停等 1.5 h | `mem-slot` 头注 |

## 1. lane 表

| lane | 角色 | 文件边界 | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| **S**（CPU 槽） | parent | `scripts/env-build.sh`（`kbuild()`）、`scripts/env-build-slot-selftest.sh`（新建） | `bash .pi/plans/2026-12-04-资源槽自取自放/gate.sh --lane s` | — | 自检不编译、不占真槽 |
| **M**（内存槽 + 接线） | parent | `scripts/build-droidloom-userland-crates.sh`、`AGENTS.md`（构建抢槽位一行）、`scripts/README.md`（重生成） | `...gate.sh --lane m` | S | 无 |

## 2. 不改动声明

- **不改 build-slot / mem-slot 本体**（`~/.local/bin/*`，跨项目件）：只消费其 CLI。
- **不默认 --force / 不绕过预算**：拿不到槽时**不静默提速**，按原 `-j` 编并打印一行 WARNING；
  要「拿不到就别编」用 `ELDEN_SLOT_STRICT=1`。
- **自检不真编译、不真占槽**：`build-slot` 用桩，Makefile 只 echo `MAKEFLAGS`。

## 3. 判据

| 面 | 判据 |
|---|---|
| 取槽 | `kbuild()` 默认 `build-slot take "<owner>" --jobs <JOBS> --pid $$`，**用授予值编**，make 结束（含失败）后 `drop --owner` |
| 授予 < 申请 | 打印「申请 -jX，实得 -jY」提示（协调的意义就在这） |
| 无余量（take rc=3） | 非严格：WARNING + 按原 `-j` 编；`ELDEN_SLOT_STRICT=1`：rc=1 且不编 |
| 关闭开关 | `ELDEN_NO_SLOT=1` 完全跳过（A/B 测量、复现旧行为） |
| 内存槽 | `build-droidloom-userland-crates.sh`：`mem-slot take ... --pid $$` + `trap drop`；拿不到额度**拒绝起 cargo**；`ELDEN_NO_MEM_SLOT=1` 跳过 |
| 自检 | `scripts/env-build-slot-selftest.sh` **16/16**；反作弊（删掉槽逻辑的副本）必须红 |

## 4. 复核安排

| 产出 | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| S | 父代理独立复跑 | `env-build-slot-selftest.sh` + gate X（把 `kbuild` 的槽段删掉的副本 ⇒ 自检必红） | 16/16 + rc |
| S | 父代理真机冒烟 | 临时 Makefile + 真 `build-slot`：编译中 `build-slot list` 命中 owner、结束后消失 | 两次数 |
| M | 父代理 | 静态 + 伪造 `mem-slot` 返回非 0 ⇒ 脚本拒绝起 cargo（rc=1） | rc |

**阴性对照**：take rc=3 + 严格 ⇒ 不编；make 失败 ⇒ 仍 drop（槽位不泄漏）；`ELDEN_NO_SLOT=1` ⇒ 一次都不调 build-slot。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-04 | S | 落点在 `kbuild()` 而不是逐个 build 脚本 | 全仓内核构建都走它；改一处覆盖全部，避免第三次「忘了接入」 |
| 2026-12-04 | S | 无余量时默认「警告 + 照编」，严格档 opt-in | 「编不了」比「编了但踩满全机」更糟；但要能按需切换 |
| 2026-12-04 | M | cargo 件默认 `--mb 6000` 且拿不到就拒绝 | 2026-11-26 的内存事故就是「先起了再说」；swap 不算额度 |
