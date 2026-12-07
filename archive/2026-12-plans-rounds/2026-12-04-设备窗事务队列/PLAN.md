# PLAN: 2026-12-04 设备窗事务队列（Q2）— `scripts/device-job.sh` + 设备锁单一真源修复

来源：本轮瓶颈分析结论「Q2 设备窗事务队列 = 收益最大」。动机（数字）：设备是**唯一真串行资源**，
但每轮设备窗都是 L0 现场手敲 3–5 步（第十轮 3 步 / 第十一轮 5 步），失败在中途就得从头再来；
且 **114 个脚本**提到设备地址、只有 **39 个**持锁 ⇒ 隐性串行冲突靠人记。

## 0. 现状读数（开工实测）

| 项 | 读数 | 命令 |
|---|---|---|
| 设备相关脚本 / 持锁 | 114 / 39（`device-ctl` 27） | `grep -l '192\.168\.7\.1\|elden-root' scripts/*` / `grep -l 'lib-device-lock\|device_lock_acquire'` |
| 锁文件 | **两个同时存在**：`…_1.lock`（lib）与 `…_1_.lock`（device-lock.sh） | `ls -l /tmp/elden-device-*` |
| 已有编排件 | `trial.sh run`（门→部署→探针→record），`device-regression --quick`（9 项 5.8 s），`device-ctl`（27 子命令，统一持锁） | 各自头注 |
| 只读回归现态 | 8 PASS / 0 FAIL / 2 SKIP；**今日 18:13 起截图项红**（屏已熄屏，`lock-state=yes`，`wake-screen.sh` 后仍不出帧） | `scripts/device-regression.sh --quick` |

## 1. lane 表

| lane | 角色 | 文件边界 | gate 命令 | 依赖 | 资源槽 |
|---|---|---|---|---|---|
| **D**（runner） | parent | `scripts/device-job.sh`（新建）、`.pi/device-jobs/*.json`（两笔示例） | `bash .pi/plans/2026-12-04-设备窗事务队列/gate.sh --lane d` | — | 无（自检不碰设备） |
| **L**（锁单一真源） | parent | `scripts/lib-device-lock.sh`（加 `device_lock_path()`）、`scripts/device-lock.sh`、`PITFALLS/sessions/834-*.md`、`PITFALLS/README.md`（索引一行） | `...gate.sh --lane l` | — | 无（用假 TAB 隔离） |
| **W**（接线） | parent | `.pi/AGENT-OPS.md` §2（设备窗入口一句）、`scripts/README.md`（生成器重生成）、`.pi/pending/ledger.jsonl`（新增一条 D5 门债：截图项红） | `...gate.sh --lane w` | D, L | 无 |

## 2. 不改动声明

- **runner 不自造设备通道**：spec 的 `argv` 只许调既有入口（`device-ctl` / `device-regression` / `trial.sh` / 造件脚本）；
  脚本内 `grep -c 'ssh\|fastboot\|192\.168\.7\.1'` 必须为 0（gate A2）。
- **不自动做物理动作**：按键/插拔/断电不进 spec（属于用户），spec 只放可执行动作。
- **不修改设备状态**：本轮示例 job 全是只读（`who` / `ssh uname -r` / `ssh systemctl --failed` / 只读回归）。
- 锁的路径计算**只许**在 `lib-device-lock.sh` 里（新增 `device_lock_path()`），别处一律调用。

## 3. 判据（runner 契约）

| 面 | 判据 |
|---|---|
| spec schema | `id`/`steps` 必填；`argv` 必须非空数组；`box`/`box_total` 正数；坏 spec ⇒ validate rc=2 |
| 串行 | `needs_device:true` ⇒ runner **全程持 device-lock**（lib fd 9）；两笔并发时后到者等锁后失败（`[lock] device busy`，rc=1） |
| 幂等/续跑 | 成功的步骤写入 `state.json:done[]`；重跑默认跳过（打印 `[skip done]`），`--from-scratch` 重跑；**judge 每次必跑不缓存** |
| 截止 | 每步 `timeout -k 5 <box>`；整笔 `box_total` 超时即停并记 124 |
| 阻断 | `pre` 任一非 0 ⇒ 整笔不执行（不动设备），rc=1 |
| 落盘 | `out/device-jobs/<id>/<ts>/{journal.jsonl,summary.json,steps/*.log}` |
| 退出码 | 0 全绿 / 1 有失败（含持锁超时）/ 2 用法或 spec 错 |

## 4. 复核安排（全局规则 7）

| 产出 | 复核者 | 方式 | 必须回报 |
|---|---|---|---|
| D | 父代理独立复跑 | `--selftest`（28 断言）+ gate lane d 的反向控制 | 28/28 + rc |
| D | **真设备一次** | `scripts/device-job.sh run 20261204-readonly-sample` | rc=0 + journal 4 条 + 二次运行全 `[skip done]` |
| L | 父代理独立复跑 | gate lane l 的**双向互斥**（lib 家族持锁 ⇒ `device-lock.sh --status`=BUSY；反向 ⇒ lib 阻塞） | 两向读数 |
| W | 父代理 | 全量 `check-doctor` | FAIL=0 |

**阴性对照**：① `pre` 失败 ⇒ 不跑 steps（自检）；② 旧口径锁路径的副本 ⇒ `--status` 看不到 BUSY（gate lane l 的反作弊）；
③ 两笔 job 并发 ⇒ 后到者 `[lock] device busy`。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-04 | D | 用 `jq` 解析 spec，`argv` 用数组 | 拼字符串会引入引号地狱（设备侧命令常含管道/引号） |
| 2026-12-04 | D | 持锁失败退码 **1**（不是 3） | `lib-device-lock.sh` 的 `device_lock_acquire` 直接 `exit 1`；改 lib 会波及 27+ 调用方，不值 |
| 2026-12-04 | L | 锁路径加 `device_lock_path()` 而不是在两处「各改一个字」 | 只有单一计算点才能防第三次漂移（`grep -rn 'elden-device-'` 应收敛到 lib + 注释） |
| 2026-12-04 | W | 截图项红登记为 pending 台账 D5（门债） | 屏熄屏/出帧属设备态，不在本轮修；登记后收尾会一直提醒 |
