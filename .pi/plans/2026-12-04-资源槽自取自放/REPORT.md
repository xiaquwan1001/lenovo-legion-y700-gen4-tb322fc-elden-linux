# REPORT: 2026-12-04 资源槽自取自放（Q5）— 验收读数

## 0. 交付件

| 件 | 作用 |
|---|---|
| `scripts/env-build.sh`（`kbuild()`） | 取槽（`--jobs ${JOBS:-nproc}`、`--pid $$`）→ 用**授予值**编 → 结束（含失败）`drop`；`ELDEN_NO_SLOT=1` 跳过、`ELDEN_SLOT_STRICT=1` 拿不到就不编 |
| `scripts/env-build-slot-selftest.sh` | 离线自检 **16/16**（桩 build-slot + 只 echo MAKEFLAGS 的迷你 Makefile） |
| `scripts/build-droidloom-userland-crates.sh` | `mem-slot take --mb 6000 --pid $$` + `trap drop`；拿不到额度**拒绝起 cargo**；`ELDEN_NO_MEM_SLOT=1` 跳过 |
| `AGENTS.md`（构建抢槽位一条） | 口径从「人开编前 take/drop」改为「kbuild 自动取放 + 两个开关」 |

## 1. 验收读数

| # | 判据 | 命令 | 读数 |
|---|---|---|---|
| 1 | 自检 | `bash scripts/env-build-slot-selftest.sh` | **16/16 PASS** |
| 2 | lane S 门 | `...gate.sh --lane s` | **rc=0**（含 A2 drop 顺序、X 反作弊、S2 真槽冒烟） |
| 3 | 真槽冒烟 | 临时 Makefile + 真 `build-slot` | 编译中 `build-slot list` 命中 owner；结束后消失（手工两次读数） |
| 4 | 授予值 < 申请 | 桩 `STUB_GRANT=3` + `JOBS=9` | 打印「申请 -j9，实得 -j3」，实编 `-j3` |
| 5 | 无余量（非严格） | 桩 take rc=3 | WARNING + 按 `-j5` 编（不静默提速） |
| 6 | 无余量（严格） | `ELDEN_SLOT_STRICT=1` | rc=1 且**一次都没编** |
| 7 | make 失败 | Makefile `exit 1` | rc≠0 但 **drop 仍执行**（槽位不泄漏） |
| 8 | 关掉开关 | `ELDEN_NO_SLOT=1` | `build-slot` 一次都没被调用 |

## 2. 关键设计点

- **落点选 `kbuild()`**：全仓内核构建（`build-kernel`/`iterate`/`mod-loop`/打包）都走它 → 改一处覆盖全部，
  避免第三次「忘了接入」。`grep -l build-slot scripts/*.sh` 的人工路径从此只服务非内核构建。
- **无余量默认照编 + 几何提示**：`build-slot` 自己在「预约满但实测很闲」时会按实测放行（borrow），
  所以「拿不到」只在真的没容量时出现；此时把选择权交给调用方（严格档 opt-in），
  因为「编不了」比「编了但踩满全机」更糟。
- **反作弊**：gate 把 `kbuild()` 换回裸 `make -j$(nproc)` 的副本喂给自检，**必须红** —— 证明 16/16 不是恒绿。

## 3. 未做 / 边界

- **不改 `build-slot` / `mem-slot` 本体**（跨项目件，`~/.local/bin/`）。
- **mem-slot 只接了一个真正有内存风险的脚本**（droidloom cargo 件）；并发链接/测试类脚本未逐个接，
  因为它们的峰值内存尚未测量（不猜额度）。
- **内核构建没接 mem-slot**：实测峰值未测，按「不猜额度」口径先不接。
