# 工单 G：`scripts/device-ctl` 接入清单（只读盘点，2026-11-30）

# Research: 仓内哪些设备验证判据该改走 `scripts/device-ctl`

## Summary

按工单给的 grep（`ssh .*root@192.168.7.1|TAB=|grim|uinput-touch|ydotool`）在 `scripts/`+`packaging/`+`RUNBOOK-BRINGUP/` 扫出 **124 处命中 / 69 个文件**，逐条判断后：**属于「设备验证判据」的候选共 12 处（P1 5 处 / P2 7 处 / 不做见 §4）**，其余 112 处是 TA B 默认值定义、`lib-*` 单一实现、构建刷写、设备侧脚本（在设备上跑，不在宿主侧）或已 RETIRED 的一次性取证件。

**前置事实（工单描述与仓库实态的时间差，必须写清）**：

- **HEAD 版**（`git show HEAD:scripts/device-ctl`）子命令 = `ssh / ps / grab / tap / swipe / arc / key / type / wait-ssh / wait-fastboot / boot-bootloader / --install-uinput`，**没有** `windows` / `assert-window` / `unlock` / `assert-color`。
- **工作区版**（本报告写作时 `git diff --stat scripts/device-ctl` = `+194 −3`，**未 commit**）已新增这 4 个子命令：`cmd_windows()` @267（`wlrctl toplevel list`）、`cmd_assert_window()` @284（对 windows 输出 `grep -E`）、`cmd_unlock()` @335（探测 `LockedHint`，锁屏则注入 `ydotool key 57`（Space）并轮询 ≤`UNLOCK_WAIT`=15 s；**不输 PIN**，T79 裁决 PIN 留人工）、`cmd_assert_color()` @385（`grim -g "X,Y 1x1"` 取单像素 + 宿主 python3/PIL，逐通道 `|Δ| ≤ tol`，默认 16）；`case` 分发 @590-593。
- 这 4 个是**并发 worker 在本轮写作期间落进工作区的**（我开工时 grep 为 0 命中）⇒ 下表凡写「缺子命令」的行，均已按**工作区版**重估；提交前请以 `git diff` 为准复核一次（并发写同一文件的活口仍在）。

因此「把『必须人看』升级成机器断言」的路已经打开，但**仍不是等价替换**：`assert-color` 只对**单像素**断言，`assert-window` 只证 toplevel 存在，`unlock` 只解「无密码锁屏」（PIN/人脸仍人工）——详见 §3 的判据强度分级与表 2。

## Findings

### 0. 结论先数字

| 项 | 数 |
|---|---|
| 原始 grep 命中 / 涉及文件 | 124 / 69 |
| 判为「设备验证判据」的候选 | **12**（表 1） |
| ├ P1（本轮就接，零语义变更） | **5** |
| ├ P2（下一轮 / 阻塞于缺子命令或缺锁改造） | **7** |
| 明确「不该接」（判据必须人，或接了就变假绿） | 8（表 2） |
| 不做：设备侧脚本 / 已 RETIRED / TA B 默认值 / lib 单一实现 | 其余 104 处（§4.3） |

### 1. 表 1 — 候选接入清单（12 处，文件:行 已回查原文，见附录 A）

| # | 文件:行 | 现在怎么判定 | 可换成的 device-ctl 子命令 | 风险（会不会把「必须人看」伪装成机器判定） | 优先级 |
|---|---|---|---|---|---|
| 1 | `scripts/trial.sh:274-275` | 自己写轮询 `for .. S 'echo up' 6 .. sleep 5`，预算 `MAXWAIT`（默认 300 s） | `device-ctl wait-ssh <secs>` | **低**。语义相同（都是「ssh 能 echo up」）；不涉及任何视觉/手感判据。注意 `trial.sh run` 已在 242 行持锁并 `export DEVICE_LOCK_HELD=1`，子进程继承 ⇒ 不会自锁死（`scripts/lib-device-lock.sh:21`） | **P1** |
| 2 | `scripts/deploy-desktop-shell.sh:359-361` | `runuser … grim /tmp/desk-deploy.png` + `stat -c %s` + `> 20000` 字节 | `device-ctl grab`（自带「失败→ydotool mousemove 唤醒→重抓」）+ 本地 `wc -c`；可选叠加 `assert-color` 取顶栏一个定点 | **低**。判据仍是字节门，**没有**把「非黑底转圈」升级成机器断言——grab 只换通道。副作用：`grab` 可能注入一次鼠标移动叫醒屏（原来没有），对「只读检查」是状态扰动，但无持久影响。若叠 `assert-color`，必须先用“正常桌面/黑底转圈”两类样本标定坐标+颜色+容差，否则等于换个形式的盲判（#769：scale 3.0 下坐标不可靠） | **P1** |
| 3 | `scripts/deploy-desktop-shell.sh:348-352`（`--check` 分支） | **完全没有截图判据**：只查 `greetd active` + `ps -eo comm` 计数（3 个进程名正则） | 加一条 `device-ctl grab` + 字节门（与 #2 同判据） | **低到中**。这不是「换通道」而是「补判据」；补上后 `--check` 的绿色会变严格（可能立刻暴露现存 FAIL）。同时修掉文档与实现不一致（见矛盾 1） | **P1** |
| 4 | `scripts/zero-to-desktop-check.sh:83` | `if ! out=$("${SSH[@]}" 'uname -r; …')` 作可达性门；**全脚本 0 处 device_lock**（`grep -c device_lock` = 0） | `device-ctl wait-ssh`（附带 `device-lock` 串行化） | **低**。只读；唯一行为变化 = 设备被别的 agent 持锁时会等 `LOCK_WAIT`（默认 300 s）而不是硬闯 | **P1** |
| 5 | `RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md:261` | 文档层「# 6) 截图目视（非黑底转圈 = 桌面壳活着）」+ `scp root@…:/tmp/desk-deploy.png` | 文档改成 `scripts/device-ctl grab out/<ts>.png`（人看本地 PNG） | **低**。判据仍然是「人看」，只是把取样通道统一；**不得**在文档里把它写成「grab 成功即桌面正常」（grab 成功 ≠ 非黑底） | **P1** |
| 6 | `scripts/deploy-desktop-shell.sh:348, 356` | `ps -eo comm \| grep -cE "^(phoc\|phosh\|phosh-osk-st(ub\|evi))$"` ≥3 | `device-ctl ps phoc` / `ps phosh` / `ps phosh-osk-stevia`（3 次）或 `device-ctl ssh 'ps -eo comm'` | **低**。`device-ctl ps` 就是 `ps -eo comm \| grep -x`，与现写法同源（PITFALLS 设备侧口径）。代价 = 3 次往返换 1 次 | **P2** |
| 7 | `scripts/deploy-desktop-shell.sh:37` | 注释声称「设备写入走 `scripts/device-lock.sh` 串行」，但**实测 0 处 `device_lock` 调用**、177 处 `"${SSH[@]}"` | **不建议**逐点换 device-ctl（177 处）；建议顶部加 `. "$ROOT/scripts/lib-device-lock.sh"; device_lock_acquire` 一行 | **低**，但这是**纪律断言为假**：两个 agent 同时跑 `--check` 会互撞。这是本轮最该修的结构性项，且「接 device-ctl」不是它的正解 | **P2**（建议同轮做，成本 1 行） |
| 8 | `scripts/trial.sh:82, 92` | `device_gate` 用 `S 'echo up'` + `S 'python3 /usr/local/sbin/slot-attr.py show'`；**`gate` 子命令不取锁**（`run` 才在 242 行取） | `device-ctl ssh`（拿锁）或 `device-ctl ps`（`slot-attr.py` 不行，仍需 ssh 逃生口） | **低**。判据（succ/retry/unbootable 三字段）不动。风险仅在退出码映射：`trial.sh` 用 0/3/1 表 OK/WARN/FAIL，`device-ctl` 用 0/1/2/3 表另套语义 ⇒ **必须显式转码**，否则 WARN 会被读成「需要 --yes」 | **P2** |
| 9 | `scripts/ime-candidates-check.sh:83` | 拼一段 `remote` 脚本 + `timeout 60 ssh -o BatchMode=yes … "$HOST" "$remote"`（单次往返，只读体检） | `device-ctl ssh '<同段脚本>'` | **低**。+ 获锁、+ `out/device-ctl/<ts>/cmd.log` 留证。注意该脚本默认 `HOST=elden-root`（ssh config 别名）≠ `TAB`，接入时要么统一 `TAB`、要么保留 `HOST` 覆盖 | **P2** |
| 10 | `scripts/autotest-cycle.sh:158-159`（`linux_up()` 见 67 行） | `while waited < BOOT_TMO; if linux_up; …`（每 3 s 一次 `dev_run 'echo up'`） | `device-ctl wait-ssh <BOOT_TMO>` | **低**。已持锁（101 行 `device_lock_acquire`）；纯去重。注意该脚本的 `dev_run` 还带 probe（`probe_builtin`），只有「等 up」这一处可换 | **P2** |
| 11 | `scripts/wake-screen.sh:49-56` | 设备侧脚本，判据 = `grim "$SHOT"` 成功且非空（「出帧才算亮」，DPMS sysfs 会误判） | 不换子命令：**合并实现** —— 宿主侧统一走 `device-ctl grab`（`cmd_grab` 内已内置同样的 wake 逻辑：`grim` 失败 → `ydotool mousemove 520/480` → 重抓） | **低**。判据等价（出帧 vs 不出帧）。风险是重复实现漂移（两处 wake 逻辑各改各的） | **P2** |
| 12 | `scripts/ime-single-stack.sh:252` | 明文写「人工判据（唯一无法自动判的一条）：解锁桌面 → 点任意输入框 → 键盘应弹出；打 nihao 应出候选」 | 工作区版已可拼：`device-ctl unlock`（无密码锁屏）+ `tap <输入框>` + `assert-window 'osk'`（wlrctl toplevel） | **高，仍是 P2**。三件现已齐（见前置事实），但**判据不等价**：`assert-window` 只证「有 toplevel」，不证 OSK 真弹出、也不证按键进入应用；PITFALLS #755/#760/#799 已实测注入触摸到不了宿主 OSK 层 / 列表行不激活 / 滑动不触发 phoc 手势 ⇒ 现在硬接会把「键盘没弹」判成「OSK 坏了」（假阴性）。可接的只到「窗口存在」这一层，且**必须**在输出里标注「≠ 按键链通」 | **P2（可开工，判据必须是「窗口存在」而非「输入可用」）** |

### 2. 表 2 —「不该接」清单（8 处，接了就降级判据）

| # | 文件:行 | 为什么必须是人 |
|---|---|---|
| B1 | `scripts/suspend-drain-rate.sh:104-107` | 「s2idle 下 RTC 自动唤醒无效（已实测），唤醒只能人工按电源键」。挂起期间 SSH 已断，`device-ctl key/type` 必须走 SSH ⇒ **机制上不可达**；写成机器判据只能变成「等超时后猜」。 |
| B2 | `scripts/q28-por-rounds.sh:56`、`scripts/q32-arm.sh:179`、`scripts/q28-disp-ab-sample.sh:13` | 冷起样本要求**真断电**（长按电源 ~10 s）。`device-ctl boot-bootloader` 是软路径（暖复位），PITFALLS #166 明写暖复位会粘 NOCARD ⇒ 拿软路径替 POR = 样本作废。**这条永远是人。** |
| B3 | `scripts/arm-window-hunt.sh:51`、`scripts/b3b-session-retry.sh:13` | 「设备停在该臂上，请目视面板」「★用户目视（唯一可信，PITFALLS #275）」。坏发窗口的判据是**面板真出画**，串口/进程计数只能证「像健康」。两个脚本均已 RETIRED，本条作为「若复活也不许自动判」的备忘。 |
| B4 | `RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md:219` | 「上机后是锁屏（向上滑动以解锁）；没有 `/dev/uinput` ⇒ 解锁必须人手滑」。**该判据已过时**（PITFALLS #715：`CONFIG_INPUT_UINPUT=m` 在、`ydotoold`/`grim` 都在），但**不能因此改判为可自动**：PITFALLS #760 实测 `uinput-touch` 「能点不能滑」、从 x=3 起手横滑 897 px 不触发 phoc 手势 ⇒ 解锁手势（= 左缘/中部上滑）仍然只能真手指。当前正确写法 = 「通道在，但手势类注入已被证伪；解锁仍需人，除非先用真手比对过一次」。 |
| B5 | `RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md:243` | 「pixman 软合成同机明显掉帧，用户目视即『帧率很低』」。`glmark2` 分数（Score 2594）≠ 手感流畅度。**不要**用分数替代「撕裂/掉帧/首绘卡顿」的人眼判据。 |
| B6 | `scripts/ime-single-stack.sh:232`、T78（`TASKS/next/T78.md`） | 「震动手感为人工判据」「余 = 震动等级手感」。FF/aw86927 只能证「节点在、fd 打开、D-Bus 触发返回 0」，强度/颗粒感/是否发麻必须手上感觉。 |
| B7 | `scripts/gui-freeze-watch.sh:35-38`（及全文 `S()`） | 这是**看门狗**：专门采「整机 wedged、SSH 同时不通」那一刻的现场。若改成 `device-ctl ssh`（先抢 `device-lock`，默认等 300 s），它会在自己监测的故障里阻塞在锁上 ⇒ 工具自我失效。**看门狗必须锁外运行**（read-only 心跳 + 串口）。 |
| B8 | `scripts/trial.sh:299` | `$SSH 'sh -s' < scripts/q28-devprobe.sh` —— **stdin 重定向**把本地脚本喂给远端。`device-ctl ssh` 的 `rrun()` 走 `ssh -n`（`scripts/device-ctl:118` 附近），`-n` 会吃掉 stdin ⇒ 换过去探针直接空跑并「成功」。这是「接了反而静默降级」的典型，保留裸 ssh 并在注释里写明原因。 |

### 3. 为什么 P1 只有 5 处（判据强度视角）

工单的风险列问的是「会不会把『必须人看』伪装成机器判定」。按判据强度分三档：

- **A 档（判据本来就是机器，换通道零风险）**：候选 #1/#4/#5/#6/#9/#10 —— 判据是 ssh 可达 / 进程名 / 文件字节，`device-ctl` 只是把「裸 ssh + 各自 timeout」换成「锁 + timeout -k + cmd.log」。P1 只取了其中**收益最直接**的 5 处。
- **B 档（补判据，机器化但仍是代理量）**：候选 #2/#3 —— 字节门是「非黑底」的**代理**，不是等价物（黑底转圈实测 ~33 KB，与正常桌面 60–97 KB 有重叠区）。P1 允许接，但**必须**在报告/脚本注释里保留「>20 KB 只是代理，顶栏/内容仍需人眼或将来 `assert-color`」。
- **C 档（判据本身是人，机器化 = 降级）**：表 2 全部。**这 8 处一律不接**。

### 4. 其余 104 处为什么不列（分类依据）

1. **TA B 默认值定义**（`TAB=${TAB:-root@192.168.7.1}` 一类，约 45 处）：这是 ssh 目标的**单一真源**，`device-ctl` 自己也复用同一默认（`lib-ssh.sh`），不是判据，不能动。
2. **`lib-*` 单一实现**（`lib-ssh.sh` / `lib-device-lock.sh` / `lib-soft-bootloader.sh` / `lib-wait.sh` / `lib-boot-ready.sh` / `lib-fastboot.sh`）：`device-ctl` 正**依赖**它们（`scripts/device-ctl:39-40` source），改它们 = 改 device-ctl 自身。
3. **设备侧脚本**（在设备上 `sh -s` 或 `scp` 后执行，宿主侧无 ssh）：`phoc-059-deploy.sh:41-52`、`droidloom-54-upgrade.sh:151-157`、`phosh-gesture-metrics.sh`、`wake-screen.sh`（判据部分见候选 #11）、`display-drop-forensics.sh`、`q28-clkdiag.sh`、`bt-link-test.sh`、`driver-snapshot.sh`。**接不了**——`device-ctl` 是宿主侧 CLI。
4. **构建与刷写**（`to-fastboot.sh` / `slot-switch.sh` / `flash-*.sh` / `kexec-boot.sh` / `esp-put-loader.sh` / `build-*.sh`）：工单明示「否，别动」。它们需要的确认门是 `--yes` 类血缘（`boot-bootloader` 已有 rc=3 语义），与「判据」无关。
5. **已 RETIRED 的一次性取证件**：`q26-recheck.sh`（Q26 已关闭、输入件不在盘，`:24-27`）、`arm-window-hunt.sh`、`device-window-collect.sh`（已走 `device-lock.sh`，`:38`）、`b3b-session-retry.sh`、`t5-q24-capture.sh`。留作历史判据参考，**不接入**。

### 5. 矛盾与不确定

- **矛盾 1（文档 vs 实现）**：`RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md:214` 把「`grim` 截图 > 20 KB」列进 `deploy-desktop-shell.sh --check` 的判据表（`deploy-desktop-shell.sh:28` 注释同样声称），但 **`--check` 分支里没有 grim**（`348-352` 只查 greetd + 进程数），grim 只在 `run` 分支（`359-361`）。即：`--check` 现在**不能**证明「屏上有桌面」。候选 #3 正是修这个。
- **矛盾 2（纪律 vs 实现）**：`deploy-desktop-shell.sh:37` 声称走 `device-lock`，实测 0 调用（候选 #7）。
- **矛盾 3（文档过时）**：`ZERO-TO-DESKTOP.md:219` 的「没有 `/dev/uinput`」与 PITFALLS #715 直接冲突（见 B4）。方向上不影响「解锁仍需人」，但**理由**已变（从「没通道」变成「手势注入被证伪」），照旧抄会误导下一轮。
- **缺失证据**：`scripts/check-device.sh` **不存在**（工单第 2 条列了它）；等价物是 `scripts/zero-to-desktop-check.sh`（S5–S12 只读自检）+ `deploy-desktop-shell.sh --check`（S11）。本报告按后者处理。
- **缺失能力（按 HEAD 计）**：HEAD 版无 `windows` / `assert-window` / `unlock` / `assert-color`；但**工作区已由并发 worker 补上**（未 commit，见前置事实）⇒ 本报告按工作区版评估，提交状态需复核。
- **活口风险（本轮实测）**：`scripts/device-ctl` 在我盘点期间被另一 worker 改动（`git diff --stat` = +194/−3），同一目录还多出未跟踪件 `scripts/atspi-probe.py` / `scripts/atspi-probe.sh`。因此本报告的行号引用**仅对写作时的 working tree 成立**；若后续 `device-ctl` 继续增长，行号会漂。

## Sources

- Kept: `scripts/device-ctl`（411 行，`case` 子命令表在末段；`cmd_grab` 的 wake 逻辑在 `cmd_grab()`）— 判定「能换成什么」的唯一真源。
- Kept: `scripts/lib-device-lock.sh:20-31`（`DEVICE_LOCK_HELD=1` 导出 ⇒ 嵌套调用不自锁死）— 判断「接入会不会死锁」的关键依据。
- Kept: `scripts/trial.sh`、`scripts/deploy-desktop-shell.sh`、`scripts/zero-to-desktop-check.sh`、`scripts/ime-candidates-check.sh`、`scripts/autotest-cycle.sh`、`scripts/wake-screen.sh`、`scripts/ime-single-stack.sh`、`scripts/suspend-drain-rate.sh`、`scripts/q28-por-rounds.sh`、`scripts/gui-freeze-watch.sh` — 表 1/表 2 的原始行。
- Kept: `PITFALLS/README.md`（#715 / #755 / #760 / #769 / #799 / #275 / #166）— 「注入触摸/坐标盲打不可信」的直接证据，决定风险列。
- Kept: `RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md:214/219/243/261` — 文档层候选 + 三处矛盾。
- Rejected: `archive/20261219-reports-old/device-automation-inventory-20261130.md`（已有的能力盘点，按缺口组织；本工单要的是按**文件:行**的接入清单，不重复其内容，只引其结论方向）。
- Rejected: `scripts/README.md`（脚本索引，只用来确认 `device-ctl` 的登记状态与「2 = 有设备依赖」分级）。

## Next steps

1. **先给新落地的四个子命令做「判据标定」，再谈接入**（否则等于把盲判包装成断言）：`assert-color` 需先用「正常桌面 / 黑底转圈 / 熄屏」三类 `grab` 样本定坐标+RGB+容差（并记住 #769：scale 3.0 下坐标要标定）；`unlock` 需和真手滑解一次对比（本机无密码，Space 可行；有 PIN/人脸则必须留人）；`assert-window` 只能断言「toplevel 存在」，不得写成「输入可用」（#755/#760/#799）。`assert-window`（`wlrctl toplevel list` 解析）是其中风险最低、可先上的一件。
2. **先修矛盾 1 和 2**（1 行锁 + `--check` 补 grab），这两个不需要新能力，且影响每个日常检查的真实性。
3. **`trial.sh gate` 加锁 + `wait-ssh` 落地**（候选 #1/#8）：trial 是所有设备实验的闸门，退出码 0/3/1 与 `device-ctl` 0/1/2/3 的转码要写一次、写死。

---

## 附录 A — 随机 5 条候选回查原文（`sed -n '<行>p'` 原样）

回查命令与输出（`cut -c1-160` 只截显示宽度，文件未改）：

```
$ sed -n '274p' scripts/trial.sh
		_wait=${MAXWAIT:-300}; _it=$(( _wait / 5 )); [ "$_it" -lt 1 ] && _it=1
$ sed -n '275p' scripts/trial.sh
		ok=0; for _ in $(seq 1 "$_it"); do [ "$(S 'echo up' 6)" = up ] && { ok=1; break; }; sleep 5; done

$ sed -n '359p' scripts/deploy-desktop-shell.sh
	"${SSH[@]}" 'runuser -u xuqianhui1001 -- env XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 grim /tmp/desk-deploy.png' &&

$ sed -n '348p' scripts/deploy-desktop-shell.sh
	"${SSH[@]}" 'systemctl is-active greetd; ps -eo comm 2>/dev/null | grep -cE "^(phoc|phosh|phosh-osk-st(ub|evi))$"' | paste -sd' ' - | {

$ sed -n '83p' scripts/zero-to-desktop-check.sh
if ! out=$("${SSH[@]}" 'uname -r; . /etc/os-release; echo "$PRETTY_NAME"' 2>&1); then

$ sed -n '252p' scripts/ime-single-stack.sh
	echo "人工判据（唯一无法自动判的一条）：解锁桌面 → 点任意输入框（Firefox 地址栏最省事）→ 键盘应弹出；打 nihao 应出候选。"
```

同时回查了表 2 的 3 条（防「不该接」判据误抄）：

```
$ sed -n '106p' scripts/suspend-drain-rate.sh
echo "======================== 请按电源键唤醒设备 ========================"
$ sed -n '56p' scripts/q28-por-rounds.sh
	echo "→ 请现在做【物理断电】：长按电源键 ~10 s 关机，然后短按电源开机（不要用 reboot！）"
$ sed -n '219p' RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md
- 上机后是**锁屏**（「向上滑动以解锁」）；没有 `/dev/uinput`（内核未开 `CONFIG_INPUT_UINPUT`）⇒ **解锁必须人手滑**。
```

## 附录 B — 盘点口径（可复现）

```sh
cd ~/y700-elden
grep -rn "ssh .*root@192.168.7.1\|TAB=\|grim\|uinput-touch\|ydotool" \
  scripts/ packaging/ RUNBOOK-BRINGUP/ --include='*.sh' --include='*.py' --include='*.md' | wc -l   # 124
grep -rl "ssh .*root@192.168.7.1\|TAB=\|grim\|uinput-touch\|ydotool" \
  scripts/ packaging/ RUNBOOK-BRINGUP/ --include='*.sh' --include='*.py' --include='*.md' | wc -l   # 69
grep -n "windows\|assert-window\|unlock\|assert-color\|wlrctl" scripts/device-ctl
#   HEAD 版：0 命中；本报告写作时的工作区：6 命中（cmd_* @267/284/335/385 + case @590-593）
git diff --stat scripts/device-ctl                                                                     # +194 −3（并发 worker 未提交改动）
grep -c device_lock scripts/deploy-desktop-shell.sh                                                  # 0
grep -c 'SSH\[@\]' scripts/deploy-desktop-shell.sh                                                   # 177
ls scripts/check-device.sh                                                                           # 不存在
```

---

## 附录 C — 「已接入」节（2026-11-30 执行记录，P1 5 处全落地）

本节只记**实际落地的 diff 与实测**；上面表 1 的判据强度分级仍然有效（P1 全是 A/B 档，无一处把「必须人看」升级成机器断言）。改动 = 4 文件（+ 本报告）：`scripts/trial.sh`、`scripts/deploy-desktop-shell.sh`、`scripts/zero-to-desktop-check.sh`、`RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md`。**未 commit、未刷写设备。**

### C.1 逐处 before → after（一行式）

| # | 文件:行（改前 → 改后） | before | after |
|---|---|---|---|
| 1 | `scripts/trial.sh:274-275` → `:275-279` | `_it=$((_wait/5)); ok=0; for _ in $(seq 1 "$_it"); do [ "$(S 'echo up' 6)" = up ] && { ok=1; break; }; sleep 5; done` | `timeout -k 5 $(( _wait + 60 )) "$ROOT/scripts/device-ctl" wait-ssh "$_wait" && ok=1`（rc 语义不变：0=up，非 0 → 原 `VERDICT=NOROUTE` 分支一字未改；`DEVICE_LOCK_HELD=1` 由 `:242` 继承 ⇒ 不自锁） |
| 2 | `scripts/deploy-desktop-shell.sh:359-361` → `:378-384` | `ssh runuser … grim /tmp/desk-deploy.png && stat -c %s && [ >20000 ]` | `timeout -k 5 120 device-ctl grab /tmp/desk-deploy.png` 成功 → 本地 `wc -c` 字节门 > 20000；device-ctl 失败 → 原样 `no "grim 截图失败"` |
| 3 | `scripts/deploy-desktop-shell.sh` check 分支（`:348-352` 后新增 `:362-371`） | 只查 greetd + 三进程（**无截图**，与 `:28` 判据表/手册矛盾 1） | 加 `device-ctl grab /tmp/desk-check.png` + 字节门：`sz>20000` → `ok "截图 ${sz}B…"`；否则 `warn "截图过小/失败…"`。**不新增任何 `no`** ⇒ `--check` 红色判据集不变（新增 `warn()` + `WARN` 计数，末尾只在 `WARN>0` 时打一行提醒，**不进 `missing`、不改退出码**） |
| 4 | `scripts/deploy-desktop-shell.sh:59`（MODE 解析后）新增 | 只有注释声称走 device-lock（`grep -c device_lock` = 0，矛盾 2） | `. "$ROOT/scripts/lib-device-lock.sh"; device_lock_acquire`（用库现有 API，lib 内先查 `DEVICE_LOCK_HELD` ⇒ 嵌套调用不自锁） |
| 5 | `scripts/zero-to-desktop-check.sh:83` → `:84-89` | `if ! out=$("${SSH[@]}" 'uname -r; …')` 作可达性门（全脚本 0 处锁） | 前置 `timeout -k 5 330 "$ROOT/scripts/device-ctl" wait-ssh 20`，不通 → 原样 `exit 3`；**后面那条 `SSH` 取 uname/os-release 一字未改** |
| 6 | `RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md:262` → `:263-265` | `scp root@192.168.7.1:/tmp/desk-deploy.png /tmp/desk.png` | `TS=$(date +%Y%m%d-%H%M%S); scripts/device-ctl grab "out/zero-to-desktop-$TS.png"` + 明写「★grab 成功 ≠ 非黑底转圈，PNG 仍需人看」 |

阈值含义**一律未改**：trial 的 `MAXWAIT`（默认 300 s，`--max-wait` 可调）、截图的 20 000 B 门、`--check` 的 MISS 集合、zero-to-desktop 的 exit 3 / MISS 计数全部原样。

### C.2 实测（原始输出，2026-11-30 本机 + 设备在线 root@192.168.7.1）

a) 语法

```
$ bash -n scripts/trial.sh scripts/deploy-desktop-shell.sh scripts/zero-to-desktop-check.sh; echo rc=$?
rc=0
```

b) trial 离线自测（不碰设备）

```
$ bash scripts/trial.sh selftest; echo rc=$?
selftest OK json: selftest vk64
selftest OK index: 2 行
selftest PASS
rc=0
```

c) zero-to-desktop `--dry-run`

```
$ bash scripts/zero-to-desktop-check.sh --dry-run | tail -5; echo rc=$?
  S10 日用基线（49 包 MISS=0，委托 daily-baseline） [主机] bash scripts/mobian-daily-baseline.sh --check
  S11 桌面壳（greetd+三进程+截图，委托 deploy-desktop-shell） [主机] bash scripts/deploy-desktop-shell.sh --check
  S12 GPU（phoc 打开 renderD128）                [设备] ls -l /proc/$(pidof phoc)/fd 2>/dev/null | grep -c renderD128

  8 步；真跑请去掉 --dry-run（只读，不改设备）
rc=0
```

d) deploy `--check`（只读路径；run 路径会写设备，按要求**未跑**。设备在线 ⇒ 真实走了 §9 新截图门）

```
$ bash scripts/deploy-desktop-shell.sh --check 2>&1 | tail -12; echo rc=${PIPESTATUS[0]}
  ok    elden-vosk-bridge 用户服务 active
  ok    桥件 --selftest 绿（RESULT PASS 16/16）
  ok    unit Environment 含 ELDEN_VOSK_PARTIAL=1
  ok    unit Environment 含 ELDEN_VOSK_MODEL=/var/lib/elden/voice/small-q8_0.bin
  ok    unit Environment 含 ELDEN_VOSK_PARTIAL_MODEL=/var/lib/elden/voice/base-q8_0.bin
  ok    unit Environment 含 ELDEN_VOSK_PARTIAL_INTERVAL=1.2

结果: 未达标（MISS=2）
rc=1
```

新 §9 判据实测（同一跑）：

```
== 9) 会话现态 ==
  ok    greetd active
  ok    phoc/phosh/osk 三进程在（3）
  ok    截图 325645B（/tmp/desk-check.png；字节门只是代理，顶栏仍需人看）
```

**MISS 数 before/after 相等**（用 `git show HEAD:scripts/deploy-desktop-shell.sh` 存到 `/tmp` 跑同一 `--check`）：

```
改前：MISS  A/B mark-successful 未就绪（…脚本 sha 设备=5e36a428… 仓内=1792037…）
改前：MISS  RIME 候选后端未就绪（缺件数=1，gsettings user-data=查不到…）
改前：结果: 未达标（MISS=2）      rc=1
改后：同上两行 MISS，一字不差；结果: 未达标（MISS=2）  rc=1
```

warn 分支（把 check 分支的 grab 换成 `false` 的 `/tmp` 副本跑，验证「不转红」）：

```
== 9) 会话现态 ==
  ok    greetd active
  WARN  截图失败（grab 非 0）— 不代表桌面坏，但请人看
提醒: 1 条 WARN（不影响达标判定与退出码；多为需人看的代理判据）
结果: 未达标（MISS=2）           # MISS 仍是原来的 2，warn 没进 missing
```

新接入的 device-ctl 判据本身：

```
$ scripts/device-ctl --selftest | tail -1
== device-ctl selftest 26/26 PASS ==
$ scripts/device-ctl wait-ssh 10; echo rc=$?
[lock] acquired（1 pid=…）
ssh up（0s，root@192.168.7.1）
rc=0
$ scripts/device-ctl grab /tmp/desk-deploy.png; echo rc=$?; wc -c </tmp/desk-deploy.png
[lock] acquired（1 pid=…）
grabbed: /tmp/desk-deploy.png (323918 bytes)
rc=0
323918
```

设备锁真的生效（另一个进程持锁 + `LOCK_WAIT=2`）：

```
$ ( flock 9; sleep 6 ) 9>/tmp/elden-device-root_192_168_7_1.lock & sleep 1
$ LOCK_WAIT=2 bash scripts/deploy-desktop-shell.sh --check; echo rc=$?
[lock] device busy — another agent holds it
rc=1
$ DEVICE_LOCK_HELD=1 LOCK_WAIT=1 scripts/device-ctl wait-ssh 5; echo rc=$?   # trial.sh run 的形态
ssh up（0s，root@192.168.7.1）
rc=0                                            # 已持锁 ⇒ 不等待、不自锁
```

e) 改动面

```
$ git diff --stat
 RUNBOOK-BRINGUP/ZERO-TO-DESKTOP.md |  4 +++-
 archive/20261219-reports-old/device-ctl-20261130.md     |  8 +++++++-     ← 并发 worker 的未提交改动（本工单未碰）
 scripts/deploy-desktop-shell.sh    | 38 +++++++++++++++++++++++++++++++-------
 scripts/trial.sh                   |  8 ++++++--
 scripts/zero-to-desktop-check.sh   |  7 +++++++
 5 files changed, 54 insertions(+), 11 deletions(-)

$ git diff --cached --stat      # 空（未 stage、未 commit）
```

§22 静态门回归（链件/坑号/手册步不漂移）：

```
$ python3 scripts/doctor/22-desktop-chain.py | tail -3; echo rc=$?
  [ok]   反作弊自检：未改副本 FAIL=0（门不是死门）
  [ok]   反作弊自检通过（5/5）
rc=0
```

### C.3 哪些判据仍然必须人看（本轮**没有**机器化）

1. **屏上是不是真桌面**：`--check` / `run` / 手册第 6 步的字节门（>20 KB）只是「非黑底」的**代理量**，黑底转圈 ~33 KB 与正常 60–97 KB 有重叠区 ⇒ 顶栏出没出来、有没有转圈，仍要人看 PNG。
2. **解锁 / 手势**：`/dev/uinput` 通道在，但 `uinput-touch` 能点不能滑（#760），解锁手势仍只能真手指（表 2 B4）；`device-ctl unlock` 只解「无密码锁屏」，PIN/人脸绝对留人（T79）。
3. **手感/帧率/触觉强度**：`glmark2` 分数 ≠ 流畅度（B5），FF 只能证「节点在、触发返回 0」（B6）——本工单一个字都没动它们。
4. **冷起样本（POR）**：`trial.sh run --reset por` 的物理断电仍是用户动作；本轮只把「部署后等 SSH 回来」换成 wait-ssh，**不触碰** POR 语义。
5. **trial.sh `gate` 子命令仍然不持锁**（表 1 候选 #8 / P2）：本轮按 approved 范围不动它 ⇒ 两个 agent 同时 `gate` 仍会并发读槽属性（只读，风险低）。
6. **`zero-to-desktop-check.sh` 后半段仍裸 `SSH`**：可达性门拿了锁但进程退出即释放 ⇒ 后续 8 步不持锁（原来就没有）；如需全程串行化是另一处改造（P2）。

### C.4 已知副作用 / 残留

- `--check` 新增的 grab 会在**设备**上写 `/tmp/desk-check.png`，且 `grim` 失败时 `device-ctl grab` 会注入一次 `ydotool mousemove` 叫醒屏（原 `--check` 无此扰动，无持久影响；表 1 候选 #2 已登记同类副作用）。
- 三个脚本新加调用全部套了 `timeout -k`；`deploy-desktop-shell.sh` 现**自己持锁** ⇒ `--check` 与 `run` 都会等 `LOCK_WAIT`（默认 300 s）而不是硬闯。
- `archive/20261219-reports-old/device-ctl-20261130.md` 在 `git diff --stat` 里出现，是**并发 worker** 的未提交改动（§8 章节），本工单未触碰、也未 commit。

---

## 附录 D — 候选 #6 / #11 去重执行记录（2026-11-30 本轮，只读 + 宿主侧改动）

范围 = 工单允许改的三件（`scripts/deploy-desktop-shell.sh`、`scripts/wake-screen.sh`、`scripts/device-ctl` 的 `cmd_grab`）+ 本文件追加。**未 commit、未改设备**。

### D.1 候选 #6（`deploy-desktop-shell.sh` §9 的 `ps` 往返）before → after

先说时间差：#6 写作时（表 1 行）§9 `--check` 分支已是**一次往返**——`b7ce39c37`（P1 接入那轮）就把
`systemctl is-active greetd; ps -eo comm | grep -cE … | paste -sd' ' -` 合成一条了。因此本轮真正能合并的
只剩 `run` 分支：

```
改前（run 分支，§9 = 3 次 ssh）：
  372  "${SSH[@]}" 'systemctl reset-failed greetd … restart greetd; sleep 20; systemctl is-active greetd'
  373  act=$("${SSH[@]}" 'systemctl is-active greetd')
  374  n=$("${SSH[@]}" 'ps -eo comm 2>/dev/null | grep -cE "^(phoc|phosh|phosh-osk-st(ub|evi))$"')

改后（run 分支，§9 = 2 次 ssh；373+374 → 一条，写法与 --check 分支逐字同源）：
  372  （未变）
  376  "${SSH[@]}" 'systemctl is-active greetd; ps -eo comm … | grep -cE "^(phoc|phosh|phosh-osk-st(ub|evi))$"' | paste -sd' ' - | {
  377    read -r act n
  378    [ "$act" = active ] && ok "greetd active" || no "greetd=$act（journalctl -u greetd）"
  379    [ "${n:-0}" -ge 3 ] && ok "会话进程在（$n）" || no "会话进程数=$n（<3）"
  380  }
```

- **文案与阈值一字未改**：`greetd active` / `greetd=$act（journalctl -u greetd）` / `会话进程在（$n）` / `会话进程数=$n（<3）`，阈值仍 `≥3`。
- **顺带修掉的隐性问题**：原来 `act` 与 `n` 是两次取样，中间有窗口（进程可能在两次之间起落）；合并后 = 同一时刻的**同一份**会话现态。
- 计数语义不变：远端仍是 `ps -eo comm | grep -cE`（PITFALLS 设备侧口径，不用 `-f`）；`grep -c` 命中 0 时远端 rc=1 也不影响（宿主侧 `paste`/`read` 只看文本）。

### D.2 候选 #11（`wake-screen.sh` vs `cmd_grab` 的唤醒段）—— 判定：设备侧脚本，**不硬改**

**它是设备侧脚本，不是宿主侧脚本**（工单要求「先判断它在哪跑」）：

1. 判据读设备本地 `/sys/class/drm/card0-DSI-1/{dpms,status}`、`/sys/class/backlight/*/bl_power`、`/run/user/1001/.ydotool_socket`；
2. 用 `setpriv --reuid=1001` + `grim` + `ydotool` 在**设备**上执行（宿主上既无这些 sysfs 也无合成器会话）；
3. 更硬的证据：它被 `deploy-desktop-shell.sh` §18 当作**设备件 SSOT** —— `EW_SRC=$ROOT/scripts/wake-screen.sh`，
   `scp` 到设备 `/usr/local/bin/elden-wake`，判据 ④ = 设备件 sha **逐字节等于仓内脚本**（本轮 `--check` 实测：
   `ok /usr/local/bin/elden-wake 在位可执行且与 scripts/wake-screen.sh 一致`）。`scripts/README.md:126` 同口径。

⇒ 两条硬结论：

- **`wake-screen.sh` 不可能调宿主侧统一入口**：`device-ctl` 是宿主侧 CLI（`lib-ssh.sh` + `lib-device-lock.sh`），
  设备上只有它的对端，没有 `scripts/`；反过来设备侧唤醒也不需要 SSH（它本身就是 SSH 唤醒的**服务端**，见 `elden-wake.path`）。
- **改 `wake-screen.sh` 会当场把门变红**：§18 ④ 是 sha 相等判据 ⇒ 仓内一改、设备副本即不等 ⇒ 下一次 `--check` 多一条 MISS，
  直到重跑 `deploy-desktop-shell.sh`（`run`，写设备）。本轮纪律是「不改设备 + MISS 数不变」，所以**不动该文件**（`git diff scripts/wake-screen.sh` 为空）。
  这也正是工单第 3 条说的「两份必要」的现实约束，不是偷懒。

因此本轮对 #11 的落地 = **在 `cmd_grab` 里做零语义变更的小重构 + 把漂移写成可查的注释**（不改行为）：

```
local wake_x1=520 wake_y1=520 wake_x2=480 wake_y2=480 wake_settle=1   # 新：常量有名
body=$(printf 'R=$1; grim "$R" || { ydotool mousemove -- %d %d; … }' …)  # 生成的远端串与改前逐字节相同
```

逐字节等价已实测（改前取 `git show HEAD:scripts/device-ctl` 里的字面串，改后取 `printf` 渲染结果）：

```
OLD=R=$1; grim "$R" || { ydotool mousemove -- 520 520; ydotool mousemove -- 480 480; sleep 1; grim "$R"; }; test -s "$R"
NEW=R=$1; grim "$R" || { ydotool mousemove -- 520 520; ydotool mousemove -- 480 480; sleep 1; grim "$R"; }; test -s "$R"
IDENTICAL
$ scripts/device-ctl --dry-run grab /tmp/dry.png    # 远端命令串（与改前一致）
[dry-run] ssh -n root@192.168.7.1 'setpriv … bash -c '\''R=$1; grim "$R" || { ydotool mousemove -- 520 520; ydotool mousemove -- 480 480; sleep 1; grim "$R"; }; test -s "$R"'\'' _ /tmp/device-ctl-grab-2677005.png'
```

**两份实现到底差多少**（写进 `cmd_grab` 注释，下一轮别再靠猜）：

| 维度 | `device-ctl cmd_grab`（宿主侧内联） | `wake-screen.sh do_wake`（设备侧 SSOT） |
|---|---|---|
| 触发 | 首次 `grim` 失败（`|| { … }`） | 先 `framebuffer_ok` 预判，失败才注入 |
| 指针注入 | `520 520` → `480 480`，两次之间**不等待** | `520 520` → `sleep 0.3` → `480 480` |
| 稳定/重试 | `sleep 1` 后**重抓一次** | 最多 **10 次 × 0.5 s** 循环探测 |
| 判据 | `test -s`（非空 PNG） | `framebuffer_ok` = grim 成功 **且 > 60 000 B**（粗筛全黑） |
| 失败返回 | rc=1 + 「屏幕可能已熄」提示 | rc=3（唤醒后仍不出帧 ⇒ 不是 idle 熄屏） |

⇒ 现在**不是**同一套常量：坐标同源，但 sleep/重试/字节门三处不同（上表）。把它们「提到一处」的具体方案（下一轮，需逐条批准）：

1. **给 `wake-screen.sh` 加一个只扫一次的原子口径**（`--sweep`：只做两次 `ydotool mousemove`（含 0.3 s 间隔）+ 打印 `sweep ok`，
   不 grim、不做字节门、不重试），常量（`520 520` / `480 480` / 间隔 / 重试上限）**只留在它里面**，仍由此文件承载、仍受 §18 sha 门保护。
2. **`cmd_grab` 改成远端调用它**：`R=$1; grim "$R" || { /usr/local/bin/elden-wake --sweep; sleep 1; grim "$R"; }; test -s "$R"` ——
   宿主侧不再持有坐标常量，漂移面归零。
3. **落地代价（必须写进批准单）**：① `wake-screen.sh` 一改 ⇒ §18 ④ sha 门变红，必须同轮跑一次 `deploy-desktop-shell.sh`（`run`，写设备）；
   ② `grab` 从「只依赖 `ydotool`」变成「依赖设备件 `/usr/local/bin/elden-wake`」⇒ 老根/半装根上 `grab` 会直接失败，
   故方案 2 要带一条显式降级：`command -v elden-wake >/dev/null || { 内联旧串 + 打一行 stderr 说明降级 }`（降级窗口本身即漂移窗口，须在报告登记）。
4. **不建议的方案**：直接让 `cmd_grab` 调 `elden-wake`（默认模式）——它的 `framebuffer_ok` 60 KB 字节门 + 10×0.5 s 重试会
   改变 `grab` 的耗时与成功判据（`grab` 是 P1 已验证路径，改语义等于重新验收），且真熄屏时会多花 ~5 s。本轮据此否决。

### D.3 验证（原始输出）

```
$ for f in scripts/deploy-desktop-shell.sh scripts/wake-screen.sh scripts/device-ctl; do bash -n "$f"; echo "$f rc=$?"; done
scripts/deploy-desktop-shell.sh rc=0
scripts/wake-screen.sh rc=0
scripts/device-ctl rc=0
$ sh -n scripts/wake-screen.sh; echo rc=$?
rc=0

$ bash scripts/deploy-desktop-shell.sh --check 2>&1 | grep -E '== 9\)|greetd|三进程|截图'
== 5) greetd appliance 配置 ==
  ok    greetd drop-in 在
== 9) 会话现态 ==
  ok    greetd active
  ok    phoc/phosh/osk 三进程在（3）
  ok    截图 323938B（/tmp/desk-check.png；字节门只是代理，顶栏仍需人看）
```

改前 / 改后同一命令的 `--check` 结果对比（`/tmp/check-before.log` vs `/tmp/check-after.log`，只把截图字节数归一化后 `diff`）：

```
$ diff <(sed 's/[0-9]\+B（/NB（/' /tmp/check-before.log | sed 's#/tmp/desk-check.png#/tmp/X#') \
       <(sed 's/[0-9]\+B（/NB（/' /tmp/check-after.log  | sed 's#/tmp/desk-check.png#/tmp/X#'); echo rc=$?
rc=0                               # 除截图字节数外，125 行输出一字不差
改前：MISS=2  rc=1（A/B mark-successful、RIME 候选后端 —— 与本轮无关的两条存量）
改后：MISS=2  rc=1（同样两条，文本一字不差）
```

`run` 分支不跑（写设备：restart greetd / mask unit），改为**只读单测那条合并后的往返**（同一条 ssh 串，设备在线）：

```
$ "${SSH[@]}" 'systemctl is-active greetd; ps -eo comm 2>/dev/null | grep -cE "^(phoc|phosh|phosh-osk-st(ub|evi))$"' \
    | paste -sd' ' - | { read -r act n; … }
parsed: act=[active] n=[3]
ok greetd active
ok 会话进程在（3）
```

`device-ctl` 未受影响：

```
$ scripts/device-ctl --selftest 2>&1 | tail -1
== device-ctl selftest 26/26 PASS ==
```

### D.4 残留 / 风险

1. **`run` 分支的合并只做了等价单测，没有端到端跑**（它会 restart greetd + mask unit ⇒ 写设备，本轮禁止）。杀掉的唯一「只有 run 才走到」的风险是 `set -uo pipefail` 下管道进 `{ }` 的变量可见性 —— 该形态已在 `--check` 分支跑了多轮（本轮也跑到），且 `ok`/`no` 在同一 shell 内累加 `missing`（实测 MISS=2 两边相等即证）。
2. **`--check` 总耗时波动**（改前 24.5 s / 改后 34.4 s）来自 `device-ctl grab` 的远端取帧 + scp（熄屏时会先唤醒），**与本次 `ps` 合并无关**（改前改后 §9 的 `--check` 分支往返数都是 1）。
3. **#11 仍是两份实现**（本轮只登记未消重）：坐标同源、策略不同（D.2 表）。消重方案见 D.2 第 1–3 条，落地要连带一次 `deploy-desktop-shell.sh run`（§18 sha 门）。
4. `wake-screen.sh` **零改动**（`git diff` 为空）⇒ 设备 `/usr/local/bin/elden-wake` 的 sha 门仍绿；本轮未跑它的 `--selftest` 也就不构成遗漏（任务单要求「若改了才跑」）。
5. **工作区里 `scripts/device-ctl` 还有别的 worker 的改动**（a11y 三子命令 `a11y-dump`/`a11y-act`/`assert-a11y`，`git diff` 的 5 个 hunk 中 4 个不是本轮的）。本轮在该文件里**只动了 `cmd_grab` 一个 hunk**（`git diff -U0 scripts/device-ctl` 里 `@@ -174 +196,11 @@ cmd_grab()`），其余逐字是别人未提交的工作；`--selftest 26/26` 是含这些改动一起跑出来的。
   同理 `archive/20261219-reports-old/device-ctl-integration-20261130.md` 的追加只到本附录 D 为止（上文的 A/B/C 附录不是本轮产物）。

---

## 附录 D — 工单 O：P2 剩余项落地（2026-11-30，候选 #8/#9/#10/#12）

范围 = 表 1 的 P2 行中**不依赖并发 worker 文件**的四行。改动 = 3 脚本（`scripts/trial.sh`、`scripts/ime-candidates-check.sh`、`scripts/autotest-cycle.sh`）+ 1 脚本文字（`scripts/ime-single-stack.sh`）+ 本节。**未 commit、未 stage、未刷写设备**；`scripts/device-ctl` 与 `scripts/deploy-desktop-shell.sh` **一字未动**（其他 worker 在改，`git status` 里它们的 ` M` 是别人未提交的改动）。

### D.1 逐处 before → after

| # | 文件（改前 → 改后） | before | after |
|---|---|---|---|
| 8 | `scripts/trial.sh` `gate)` 分支（`:176` 后新增 4 行注释 + 1 行取锁） | `gate` 子命令**不取锁**，直接 `S 'echo up'` + `S 'python3 …/slot-attr.py show'`（`device_gate` @82/92）；只有 `run` 在 `:242` 取锁 | `. "$ROOT/scripts/lib-device-lock.sh"; device_lock_acquire`（库内先查 `DEVICE_LOCK_HELD` ⇒ 与 `run` 嵌套不自锁）。**判据与退码映射一字未改**：仍 0=OK / 3=WARN / 1=FAIL，**没有**换成 device-ctl 的 0/1/2/3。取锁失败落 `[lock] device busy` + rc=1（= FAIL 侧，与「不能读槽属性就不算绿」一致） |
| 9 | `scripts/ime-candidates-check.sh:83` → `:86-96` | `out=$(timeout 60 ssh -o BatchMode=yes -o ConnectTimeout=8 "$HOST" "$remote" 2>&1)` | `fetch_remote()`：未显式覆盖 HOST（`HOST_SET` 空）或 `HOST = TAB` → `S_TIMEOUT=60 "$ROOT/scripts/device-ctl" ssh "$remote"`（获设备锁 + `timeout -k` + `out/device-ctl/<ts>/cmd.log` 留证）；**HOST 被 env/`-H` 显式覆盖且 ≠ TAB → 保留原裸 ssh**（device-ctl 只认 `TAB`，换过去会静默查错目标；注释已写明原因）。`S_TIMEOUT=60` 保住原来的 60 s 单次预算（device-ctl 默认 10 s，直接换会把体检判成超时）。远端脚本正文、所有 PASS/FAIL/WARN/DEFER 判据与阈值**一字未动** |
| 10 | `scripts/autotest-cycle.sh:67` | `linux_up() { [ "$(dev_run 'echo up' 12 2>/dev/null)" = up ]; }`（每 3 s 一次单发 ssh） | `linux_up() { timeout -k 5 90 "$ROOT/scripts/device-ctl" wait-ssh 12 >/dev/null 2>&1; }`（单次探针预算仍 12 s）。外层 `while waited < BOOT_TMO` / `sleep 3` / `state()` / `probe_builtin` / 「回落 BL vs 无通道」判读**一字未改**。`:101` 已 `device_lock_acquire` 且 export ⇒ 子进程 device-ctl 不自锁；`--state`（早于取锁）由 device-ctl 自己取 |
| 12 | `scripts/ime-single-stack.sh:252` | `echo "人工判据（唯一无法自动判的一条）：解锁桌面 → 点任意输入框 → 键盘应弹出；打 nihao 应出候选。"` | 拆成「机器旁证 + 人看判据」两行：`scripts/device-ctl unlock && scripts/device-ctl assert-window 'osk|OSK'`，紧跟一行 ★「这只证 osk toplevel 在、**不**证键盘真弹出/按键进入应用——输入框不收键/候选窗不出它照样 PASS」；人看部分原句保留。**判据强度不变**（`ok/no/fail` 计数、`FAIL=0` 出口条件、C1–C9 全部原样） |

每处都加了指向本报告候选号的注释（`#8`/`#9`/`#10`/`#12` 见对应 diff 注释行）。

### D.2 实测（原始输出，2026-11-30，设备在线 = `7.3.6-debug-vk189-suspend`，本机宿主侧）

a) 语法（四脚本）

```
$ for f in scripts/trial.sh scripts/ime-candidates-check.sh scripts/autotest-cycle.sh scripts/ime-single-stack.sh; do bash -n "$f" && echo "OK $f"; done; echo rc=$?
OK scripts/trial.sh
OK scripts/ime-candidates-check.sh
OK scripts/autotest-cycle.sh
OK scripts/ime-single-stack.sh
rc=0
```

b) `trial.sh selftest`（离线，不碰设备）

```
$ bash scripts/trial.sh selftest; echo rc=$?
selftest OK json: selftest vk64
selftest OK index: 2 行
selftest PASS
rc=0
```

c) `autotest-cycle.sh`（无 `--dry-run` 子命令 ⇒ 用 `--help` + 真跑只读的 `--state` 覆盖 `linux_up()`）

```
$ bash scripts/autotest-cycle.sh --help >/dev/null; echo rc=$?
rc=0

$ bash scripts/autotest-cycle.sh --state; echo rc=$?
state=linux
7.3.6-debug-vk189-suspend-ga6726a2def8f
#4 SMP PREEMPT Sun Nov 29 19:50:30 CST 2026
up 20 hours, 53 minutes
rc=0
```

（`--state` 走的就是新 `linux_up()`；对应留证 = `out/device-ctl/<ts>/cmd.log` 里 `== device-ctl wait-ssh 12 ==` + `ssh -n root@192.168.7.1 :: echo up`。）

d) `ime-candidates-check.sh --help` + 真跑 + **与 HEAD 版输出逐行等价**

```
$ bash scripts/ime-candidates-check.sh --help; echo rc=$?
# ime-candidates-check.sh — 中文候选窗「可出候选」判据的只读体检（2026-11-15 立）
#
# 用途：一条命令现查「这一版设备到底满不满足出候选词的三件套」。
#      判据来源 = PITFALLS #618（GTK_IM_MODULE 遮蔽）/ #619（新 IC 取 Items/0 + 必须 CurrentUI=kimpanel）
#                / #653（focusd State==0 闸门）/ #660（fcitx5 两条启动路径 / profile 写回）
#      台账 = TASKS/sessions/2026-11-15-IME候选回归台账.md
#
# 只读：不发 D-Bus 请求、不启停 unit、不写 profile、不碰 /sys。
#       （注意：任何 `fcitx5-remote` 调用都可能 D-Bus 拉起 fcitx5 —— 本脚本一律不调它，见 #660）
#       （同样禁 `busctl --user status <name>`：对 org.kde.impanel 这类名会触发 D-Bus 激活，
#         而 .service 里 Exec 没带 --disable waylandim → 拉起第二个实例（2026-11-15 实测发生）。
#         查 owner 一律用 `busctl --user list`（走 ListNames，不激活）。）
#
# 用法：scripts/ime-candidates-check.sh [-H ssh目标] [-q]
#   默认 HOST=elden-root；-q 只打汇总行。exit 0 = 全部 PASS，1 = 有 FAIL。
#   取远端体检输出默认走 scripts/device-ctl ssh（设备锁 + timeout -k + out/device-ctl/<ts>/cmd.log）；
#   -H 或 env HOST 覆盖成其它目标（≠ TAB）时走原裸 ssh。
rc=0

$ bash scripts/ime-candidates-check.sh -q; echo rc=$?
WARN  systemd unit ExecStart 取不到               -
WARN  org.kde.impanel 无 owner（kimpanel 未注册） (busctl list 无此名)
WARN  systemd unit fcitx5 非 active                 inactive（进程在跑即可，但两条启动路径不一致）
---
汇总: PASS=4 FAIL=0 DEFER=5  （策略 OSK_FIRST=1；判据正文 = PITFALLS #618/#619/#653/#660）
      DEFER = 2026-11-21 用户裁决「先要键盘能弹、中文组词延后」下暂不判的项；要旧口径用 OSK_FIRST=0 重跑
rc=0

$ git show HEAD:scripts/ime-candidates-check.sh > /tmp/ime-head.sh
$ bash /tmp/ime-head.sh -q > /tmp/ime-head.out 2>&1; echo head_rc=$?
head_rc=0
$ bash scripts/ime-candidates-check.sh -q > /tmp/ime-new.out 2>&1; diff /tmp/ime-head.out /tmp/ime-new.out && echo "DIFF=空（输出等价）"
DIFF=空（输出等价）
```

（新路径的留证：`out/device-ctl/20261130-165337/cmd.log`，102 行 = 整段远端体检脚本原文。）

e) `trial.sh gate`：退码映射不变 + 真拿到锁

```
$ bash scripts/trial.sh gate; echo rc=$?
[trial] GATE=WARN 读不到 boot_b 槽属性（slot-attr.py 缺失？）line=''
rc=3                       # WARN 仍是 3；HEAD 版同一条 rc=3（下面 f 项）

$ L=/tmp/elden-device-root_192_168_7_1.lock; ( flock -x 9; sleep 8 ) 9>>"$L" & sleep 1; LOCK_WAIT=2 bash scripts/trial.sh gate; echo rc=$?
[lock] device busy — another agent holds it
rc=1                       # 别人持锁 ⇒ 拒跑（FAIL 侧），不再硬闯读槽属性

$ DEVICE_LOCK_HELD=1 bash scripts/trial.sh gate >/dev/null; echo rc=$?
rc=3                       # 已持锁（run/autotest 嵌套）⇒ 库自己跳过，不自锁死
```

f) HEAD 对照（证明 gate 行为差异只有「加锁」，判据/退码没漂）

```
$ git show HEAD:scripts/trial.sh > /tmp/trial-head.sh
$ bash /tmp/trial-head.sh gate; echo rc=$?
[trial] GATE=WARN 读不到 boot_b 槽属性（slot-attr.py 缺失？）line=''
rc=3
```

### D.3 仍然是人工的部分（本轮**未**机器化，判据强度未升）

1. **`assert-window 'osk|OSK'` 之外的输入链**（候选 #12）：键盘真弹出、按键进入应用、候选窗出词——三件都仍是人看。机器那行只证 wlrctl toplevel 存在；PITFALLS #755/#760/#799 已证注入触摸到不了宿主 OSK 层/列表行不激活，**禁止**把它写成「输入可用」。
2. **解锁**：`device-ctl unlock` 只解「无密码锁屏」（注入 Space）；PIN/人脸仍必须人（T79 裁决）。
3. **`trial.sh gate --fix` 仍写设备槽属性**：加锁只解决并发写撞车，不改变「该不该 fix」的人判断；`GATE=WARN/FAIL` 的处置（救援、换槽）仍由人做。
4. **槽属性读不到的根因仍要人修**（见 D.4 第 1 条）。
5. **`ime-candidates-check.sh` 的 -H 自定义目标路径**：裸 ssh，无设备锁——刻意保留（device-ctl 只认 TAB），修它需要 device-ctl 支持 `--target`，不在本工单范围。

### D.4 残留风险 / 本轮顺手发现

1. **设备侧 `slot-attr.py` 现在是坏的**（`python3 /usr/local/sbin/slot-attr.py show` → `Traceback … main()`，pre-existing，**与本轮改动无关**）⇒ `trial.sh gate` 恒 `GATE=WARN`（rc=3）。HEAD 版与改后版同一条输出，已用 f) 项对照确认是存量问题；修它属另一件事。
2. `ime-candidates-check.sh` 的 `-q` 真跑时 `PASS=4 FAIL=0 DEFER=5` 与 HEAD 完全一致，但**新路径会等设备锁**：另一 agent 持锁时最长等 `LOCK_WAIT`（默认 300 s）而不是 60 s 硬超时 ⇒ 「FAIL 不可达」文案已改成同时提示「设备锁等待超时」并指向 cmd.log。
3. `autotest-cycle.sh` 的 `linux_up()` 现在单次最坏 ~20 s（wait-ssh 12 s 内每 2 s 一探，每次 rrun 上限 8 s）+ 外层 `timeout -k 5 90`；外层轮询粒度仍是 3 s，`BOOT_TMO` 语义不变但**总耗时上限略松**（与原来「每次 ssh ConnectTimeout=5 一次」相比逐步探得更密）。
4. 每个 `linux_up()` 都建一个 `out/device-ctl/<ts>/` 日志目录（`--state`、每轮轮询各一次）⇒ `out/` 会多出小目录（已 gitignore，`.gitignore:48 /out/*`）。
