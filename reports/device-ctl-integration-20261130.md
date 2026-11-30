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
- Rejected: `reports/device-automation-inventory-20261130.md`（已有的能力盘点，按缺口组织；本工单要的是按**文件:行**的接入清单，不重复其内容，只引其结论方向）。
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
 reports/device-ctl-20261130.md     |  8 +++++++-     ← 并发 worker 的未提交改动（本工单未碰）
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
- `reports/device-ctl-20261130.md` 在 `git diff --stat` 里出现，是**并发 worker** 的未提交改动（§8 章节），本工单未触碰、也未 commit。
