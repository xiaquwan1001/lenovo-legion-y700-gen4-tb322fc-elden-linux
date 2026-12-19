# PLAN: lane-osk-autoshow — 2026-12-08

> 判类 = **B（工程面）**。来源 = `reports/paradigm-migration-inventory-20261208.md` §3 行 `G1-38`。
> 本文件只登记该 B 项的剩余工程动作；本次迁移轮不动 `TASKS/` 下任何文件（指针行由 Lane E 统一处理）。

## 1. 现状一句话

主链已通；**2026-12-06 上机把「四类边角样本」改写成一条链路段并定位断点**：
链 = `client enable → phoc relay activate → stevia show`；协议层实测**第一段通**（GTK3 `zwp_text_input_v3.enable()+commit()`）、
**第三段通**（`sm.puri.OSK0.SetVisible true` 立刻出完整键盘）、**断在第二段**（compositor 发给 stevia 的只有 `deactivate()+done()`，`activate()` 一次没发）
⇒ **不再是「需真人做四类样本」**（`TASKS/HUMAN.md` H6 已过期）。

## 2. 开放项清单

- ① ~~断点归属与修法~~ **已判定（2026-12-08）**：①②都不成立——phoc 的 early-return 是规范分支（`input-method-relay.c:270-291`，v2 客户端须显式 `show_input_panel()`），双端对照实证缺陷在 GTK3 侧；结论与证据链 = `reports/g138-breakpoint-attribution-20261208.md` ⇒ A 行已落台账（G-E3）。
- ①′ **新开放项（归属结论的执行面）**：查上游 GTK GitLab 是否已有 `show_input_panel` 缺陷/修复（G-E3 的下一动作）；press-activate 补丁仍待坐标修复后复测（`PITFALLS #849`：uinput-touch 忽略命令行 W/H，验收 = 点「确定」能关窗）。
- ② 远程解锁判据缺陷（同轮设备侧事实更正，待修）：`device-ctl unlock` 的 `LockedHint` 判据在真锁屏上误报 `already unlocked`；
  可用替代 = `systemctl restart greetd` + `device-ctl key space`。源：同段末句。
- ③ `/dev/uinput` 现已存在（`CONFIG_INPUT_UINPUT=m`）⇒ `device-ctl tap`/`type` 可用（本 lane 的注入前置已具备）。源：同段。
- ④ 桥与源码四改的**维持性回归**（先决已上机项不得回退）：`/etc/systemd/user/elden-ime-focusd.service`、
  零矩形 2 s 确认 / `Enable(false)` 即收 / `State==-1` 宽限 5 s / `PropertiesChanged` 本地可见性 + 兜底超时 `ELDEN_IME_IDLE_SEC=300`。
  源：G1-38 行状态列前段。
- **＋A 片（已落地）**：归属判为 GTK3 客户端侧（非 phoc）⇒ A 行 **G-E3** 已建于 `UPSTREAM.md` §7 缺口台账（2026-12-08）。

## 3. 判据

- 断点判据（源：`reports/g1-38-osk-autoshow-relay-20261206.md` 三条候选各自判据）：能在 compositor→stevia 方向观测到 `activate()` 且 stevia 起键盘；
  验收 = Firefox URL 栏真 IC 自动弹 + 自动收。
- 上机判据（2026-11-12 已过，回归基线）：`is-active`=active、`busctl --user status org.kde.impanel` PID 对得上、`kill -9` 后 5 s 自愈、
  `SetRelativeSpotRect(10,20,100,40)` ⇒ `Visible=true`、`State=0` ⇒ false、`bash scripts/daily-baseline.sh --check` → `MISS=0`。
- 收起延时读数口径：42 991 → 2 183 ms（`PITFALLS #644`）；候选词判据 `Items/0=rime`（`PITFALLS #643`）。
- 证据门：一切结论必须有设备侧可复查证据（协议层 trace / 截图），不得用「四类样本未验」这类旧口径结项。

## 4. 指针

- 源：`TASKS/G1.md` G1-38 行（L38，含「★2026-12-06 上机」段）；`TASKS/HUMAN.md` H6（**已过期**，勿迁回人）。
- 报告：`reports/g1-38-osk-autoshow-relay-20261206.md`、`archive/20261219-reports-old/ime-osk-lifecycle-20261112.md`；
  沿革 `TASKS/sessions/2026-11-14-TASKS-1-G1-37-38沿革.md`；`PITFALLS #619/#624/#643/#644/#645`。
- 迁移盘点：`reports/paradigm-migration-inventory-20261208.md` §3（G1-38 行）、§5-B2（归属裁决）、§6-5（H6 过期）。
