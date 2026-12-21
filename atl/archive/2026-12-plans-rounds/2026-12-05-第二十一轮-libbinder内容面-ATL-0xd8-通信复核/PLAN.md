# PLAN: 2026-12-05 第二十一轮 — limbus `libbinder` 内容面 + ATL `fault 0xd8` + D10/上游复核

> 骨架 = `scripts/round-new.sh`（lane a–c）。账 = `.pi/plans/2026-12-05-第二十一轮-libbinder内容面-ATL-0xd8-通信复核/`。
> 承接第二十轮各 lane 的唯一下一步。常设授权覆盖 备料/编译/上机/简洁草案/可复现/diff+回滚；两闸仍在（外发 `send-approval` / 写槽位 `device-lock`）。**本轮零外发**。

## 0. 开工实测（父代理）

| 项 | 读数 | 命令 |
|---|---|---|
| 仓 | HEAD `acbab4a51a`，worktree clean，双远端同点 | `git log --oneline -1` |
| 上一轮 | 第二十轮 gate a–d 全 rc=0；`check-doctor` rc=0 | `.pi/plans/2026-12-05-第二十轮-.../` |
| limbus | 属性面 brand/flavor/device 三键**全阴性** ⇒ 下一档 = **`libbinder` 内容面**（`DROIDLOOM_CELL` / `u:r:droidloom_unconfined:s0` 串） | `reports/limbus-keys3-20261205.md` §0 |
| ATL | 默认档 5/5 全绿；残留 `fault addr 0xd8` @ `libpthread_bio.so.0`（不致命） | `reports/atl-default-arch-20261205.md` §2 |
| 上游 | 12-09 批次清单已出（A2/P3/pas/camss），DTS v10 delta 已备料（dry-run OK，未发） | `reports/upstream-batch-20261209-20261205.md`、`reports/dts-delta-prep-20261205.md` |
| 设备 | 在线 Linux；adb 仅 P40pro（禁碰） | `scripts/device-ctl who` |
| 网关 | 上一轮两个 worker 被 `litellm.APIConnectionError` 掐死（非任务问题） | 事件记录 |

## 1. lane 表

| lane | 角色 | 模型 | 文件边界（互斥） | gate | 资源槽 |
|---|---|---|---|---|---|
| a | worker | `custom.ustc-pool/ustc-glm` | `out/limbus-libbinder-20261205/`、`reports/limbus-libbinder-surface-20261205.md`、`patches-userland/droidloom-libbinder-neutral-20261205/` | `gate.sh --lane a` | `device-job.sh`（整笔） |
| b | worker | `custom.ustc-pool/ustc-dsf2` | `out/atl-t111-20261205/`、`reports/atl-pthread-0xd8-20261205.md`、`scripts/atl-pthread-probe.sh`(新) | `gate.sh --lane b` | vscreen `lob-remake` |
| c | researcher | `custom.ustc-pool/ustc-glm` | 只读；`reports/d10-monitor-20261205-d.md`、`reports/upstream-recheck-20261205.md` | `gate.sh --lane c` | 无 |
| P | 收口 | — | SSOT + commit/push | `close-txn.sh` | — |

## 2. 各 lane 判据要点

### a — limbus `libbinder` 内容面（单变量：中性化品牌串）
1. **先只读取证**：确认 `libbinder.so` 里两串的位置与来源（`grep -aob` 偏移 + 所属 section），并确认该库是 cell 里被 app 加载的那一份（`/proc/<pid>/maps` 或 `ld.so` 路径）。
2. **单变量改动**：把 `DROIDLOOM_CELL`、`u:r:droidloom_unconfined:s0` **等长替换**为中性串（长度必须一致，避免偏移破坏），只改这一份库文件；改前备份原件 + sha256。
3. 重启 cell → 前置门 `resolve-activity` → launch limbus → 判据：`.hkr` `Root_Detection` ∧ `Kill Process` 计数 ∧ 存活秒数；**阴性对照** = 回滚该库后仍 kill。
4. 若等长替换后 cell 起不来（链接/符号异常），**立刻回滚**并如实写「该面不可用此法测」。
5. 硬线：零分区/零槽位写入；释放设备锁；报告写锁窗与回滚 sha。

### b — ATL `fault addr 0xd8`（`libpthread_bio.so.0`）
1. 目标：把默认档残留的 `signal 11 … fault addr 0xd8`（pc = `libpthread_bio.so.0` 内）定因到 **函数级/调用点级**，并判定「是否影响正确性」（当前进程存活、窗口出）。
2. 手法：读 `bionic_translation` 的 `libpthread_bio` 源码（`out/atl-20261204/src/...` 只读）→ 在 `out/atl-t111-20261205/` 写最小 C 桩（`scripts/atl-pthread-probe.sh` 驱动）复现 → 给 `file:line` 与修法（**不必改 ATL 树**）。
3. 判据：`sample_unity` 默认档日志里 `0xd8` 崩点的调用栈函数名 + 源码 `file:line` 对应；并给「不影响正确性 / 影响」的判据（例如崩溃后进程继续、窗口内容与 DIRECT_EGL 档一致）。
4. 不回归：默认档 5 枚仍全 `5-window ran_ok`（复跑一次矩阵）。
5. 硬线：`~/.local/atl-20261204`、`atl-20261205-patched` 只读；GUI `vscreen exec lob-remake`；禁 `:0`。

### c — D10 通信 + 上游到期复核（只读）
1. 窗口 = 第二十轮收尾（16:5x）→ 本轮开工；两面向：邮件（INBOX/Sent 增量，keyring 锁死则写 SKIP 并给替代取证）+ GitLab/GitHub 对象增量（phosh `!2005`、phoc `#125`/`!829`、stevia `#127`/`!344`、p-m-s、droidloom `#74`/`#79`、hexagonrpc）。
2. 上游到期复核：A2 / P3 / `pas dtbfw` / camss 四项在 12-09 的动作是否需要提前（现查 patchwork state 与树中 marker）。
3. 判据：每条读数带命令与原始摘录；「需我方动作」逐条列；**不回复、不外发、不推 MR**。

## 3. 不改动声明

- 零外发（lane c 只读；lane a/b 只本机）。
- 设备仅 lane a，整笔持锁、零槽位/分区写入、`adb -s`、`MDX5T…` 禁碰。
- GUI 仅 lane b（`vscreen exec lob-remake`）。
- 各 lane 不碰 SSOT 主干；不 `git commit`/`push`。

## 4. 复核安排

| lane | 复核 |
|---|---|
| a | 独立重跑 gate + 亲自 `ssh elden` 核 libbinder sha 与 `.hkr` 现值 + 核回滚 |
| b | 独立重跑 gate + 亲自看 `0xd8` 栈原文与源码 file:line + 复跑默认档矩阵 |
| c | 抽 3 条读数回查（patchwork/GitLab API） |

**阴性对照**：三条 lane 桩报告必红；a 另加「不等长替换」必须被门拦（报告须给「替换串长度相等」的实证）；c 另加「无命令/无摘录条目」判红。

## 5. 裁定记录

| 时间 | lane | 决定 | 依据 |
|---|---|---|---|
| 2026-12-05 16:5x | — | 3 lane（比上轮减一，因网关上一轮掐死两个 worker，先降并发压力） | 观测到的 `APIConnectionError` |
| 2026-12-05 16:5x | a | 用「等长中性化」单变量，不重编 cell 镜像 | 改动面最小、可逐字节回滚 |
| 2026-12-05 16:5x | b | 只出定因与修法，不改 ATL 树 | 保持只读基线 |
