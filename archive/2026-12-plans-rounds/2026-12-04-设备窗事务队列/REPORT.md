# REPORT: 2026-12-04 设备窗事务队列（Q2）— 验收读数

## 0. 交付件

| 件 | 行数 | 作用 |
|---|---|---|
| `scripts/device-job.sh` | 430 | 设备窗事务 runner：`new/run/list/status/validate/--selftest`；整笔持 device-lock、逐步 `timeout -k`、journal、`--resume`、`--dry-run` |
| `.pi/device-jobs/20261204-readonly-sample.json` | — | 只读最小闭环（who → uname → failed-units → who），**真设备已跑绿** |
| `.pi/device-jobs/20261204-quick-verify.json` | — | 只读回归（9 项）；**当前红**＝屏熄屏不出帧（真实设备态，已登记 pending D5） |
| `scripts/lib-device-lock.sh` | +12 | 新增 `device_lock_path()`：锁路径的**唯一**计算口径 |
| `scripts/device-lock.sh` | 改 3 行 | 用 `device_lock_path()`，不再自拼（PITFALLS #834） |
| `PITFALLS/sessions/834-*.md` + 索引行 464 | — | #834：两把锁互不互斥（含双向互斥判据与规则） |
| `.pi/AGENT-OPS.md` §2 | +4 行 | 设备窗入口 → `device-job.sh` |
| `.pi/pending/ledger.jsonl` | +1 条 | D5：截图项红（设备态门债） |

## 1. 验收读数

| # | 判据 | 命令 | 读数 |
|---|---|---|---|
| 1 | runner 自检 | `bash scripts/device-job.sh --selftest` | **28/28 PASS** |
| 2 | lane D 门 | `...gate.sh --lane d` | **rc=0**（16 项，含真设备运行证据 S3） |
| 3 | lane L 门 | `...gate.sh --lane l` | **rc=0**（10 项，含双向互斥与反作弊） |
| 4 | lane W 门 | `...gate.sh --lane w` | **rc=0**（6 项，含全量 doctor FAIL=0） |
| 5 | 真设备运行 | `device-job.sh run 20261204-readonly-sample` | **rc=0**：`[lock] acquired` → 3 步 → judge，journal 4 条 |
| 6 | 续跑 | 同上再跑一次 | 两步均 `[skip done]`，judge 仍真跑（`rc=0, 469ms`） |
| 7 | 片段取证 | `out/device-jobs/20261204-quick-verify/20261204T181518/steps/steps-regression-quick.log` | 6 PASS / 2 FAIL / 2 SKIP（screenshot、topbar-color），`lock-state=yes` |

## 2. 关键发现：PITFALLS #834（两把锁 ⇒ 设备串行化形同虚设）

本轮以「两笔并发应当失败」为阴性对照去验 runner 的持锁，结果**runner 顺利拿到锁**，追下去发现：

```
lib-device-lock.sh : printf '%s' "$TAB" | tr -c 'A-Za-z0-9' '_'   → /tmp/elden-device-root_192_168_7_1.lock
device-lock.sh     : $(echo "$TAB"  | tr -c 'A-Za-z0-9' '_')      → /tmp/elden-device-root_192_168_7_1_.lock
```

`echo` 的尾换行被 `tr` 换成下划线 ⇒ **两个锁文件**（`ls -l /tmp/elden-device-*` 两者并存即物证）。
后果：父代理「用 `device-lock.sh` 串住整轮设备窗」这条纪律**从未挡住并行的 `device-ctl`**（27+ 脚本走 lib）。
修法与判据见 PITFALLS #834；gate lane L 用**反向副本**（把 `device-lock.sh` 换回 `echo` 口径）证明
「旧口径看不到 BUSY」⇒ 这条门有判别力，不是恒绿。

双向互斥实测（本轮现跑）：

| 持锁方 | 被挡方 | 读数 |
|---|---|---|
| `flock -x 9` on lib 路径 | `device-lock.sh --status` / `device-lock.sh true` | `BUSY` / `[lock] device busy`（rc=1） ✅ |
| `device-lock.sh bash -c 'sleep 5'` | `lib + device_lock_acquire` | `[lock] device busy`（rc=1） ✅ |

## 3. 阴性对照（门会红）

| 对照 | 做法 | 实测 |
|---|---|---|
| `pre` 断言失败 | spec 的 `pre` 返 1 | rc=1、**steps 未执行**、文案「未动设备」✅（自检 + gate X） |
| 步骤失败 | 第 2 步返 1 | rc=1，state 只记成功的前序，`--resume` 从失败步继续 ✅ |
| judge 不符 | `expect_rc:7` 而实际 0 | rc=1 且文案含 `want rc=7`；每轮必跑（不缓存）✅ |
| 坏 spec ×6 | 空 steps / 缺 id / 缺 argv / 空 argv / box=0 / 非 JSON | 全部 rc=2 ✅ |
| 旧口径锁副本 | 用 `echo` 口径跑 `--status` | 看不到 BUSY ⇒ #834 的机制真实存在 ✅ |

## 4. 未做 / 已知边界

- **持锁超时退码 = 1（不是 3）**：`device_lock_acquire` 直接 `exit 1`；改它要动 27+ 调用方，不在本轮范围（已写进 PLAN §5 裁定）。
- **不做物理动作**：按键/插拔/断电不进 spec（用户做）。
- **不带 `--flash` 类写盘步骤的现成 job**：本轮只落两笔只读 job；刷写 job 由后续轮按 spec 现写（`argv` 直接调 `scripts/flash-b.sh` 即可）。
- **截图项红未修**：属设备态（屏熄屏/出帧），已登记 `.pi/pending/ledger.jsonl` D5，收尾会持续提醒。
