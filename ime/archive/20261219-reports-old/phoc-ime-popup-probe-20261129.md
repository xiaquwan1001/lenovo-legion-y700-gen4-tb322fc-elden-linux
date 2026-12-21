# phoc IME popup 探针 lane 报告 — 2026-11-29 晚

> 叶级 lane 产物。交付：`patches-userland/phoc-ime-popup-20261129/probe/`
> （popup-probe.c / build.sh / probe-run.sh / README.md）。**未改 TESTPLAN.md、
> 未改既有报告、未 commit 主仓。**

## 结论

> **★2026-11-29 22:0x 更正（lane E 复测 + 父代理复核）= 本报告「phoc 从不发 `im.activate`」作废**：在**新 greeter 会话（21:24:43 起）+ IM 座位空闲 + 已有聚焦 text-input** 的条件下，`im.activate` 与 `bind` **同毫秒到达**（`[7512.295] im.activate (serial done=0)`），popup 创建+提交被 phoc **全链接受**，T2 = **协议层 PASS ×2**、T5 destroy = PASS；新结论 = 先前失败是**会话/座位时序条件**，不是补丁不发 activate。仍未闭合的是**可视层**（两张 grim md5 完全相同 `b0f24e9f`，屏上无 popup）与 **T3**（`text_input_rectangle` 未到达）。证据 `reports/artifacts/lockscreen-swipe-20261129/popup-t2t3t5/{t2b.log,t2c.log,t2b-popup.png}`；后续定因 = `archive/20261219-reports-old/phoc-ime-popup-visible-20261129.md`。下表保留原始判定（历史）。

| 用例 | 结论 | 一句话 |
|---|---|---|
| T2（popup 创建+映射） | **未证实** | 探针成功 bind IM（协议行在案），但 phoc 从未发 `im.activate` ⇒ popup 无法创建 |
| T3（cursor rectangle 定位） | **未证实** | 依赖 T2 的 activate 链；`text_input_rectangle` 未到达。foot 侧 `set_cursor_rectangle(164,0,6,14)` 客户端证据在案（foot3/foot5 WAYLAND_DEBUG） |
| T5（deactivate 后 popup 消失） | **未证实** | 前置 T2 未达成；探针 SIGTERM 干净退出（destroy popup+IM，协议行/退出码在案）可作 teardown 半程证据 |

另附两条**已证实**的中间结论（非 TESTPLAN 用例）：
- 探针可稳定 bind `zwp_input_method_manager_v2` 并 `get_input_method`（多次，含抢
  stevia 释放窗口的 retry 版）；
- IM 座位排他语义实测：后到者收 `zwp_input_method_v2.unavailable`（含 stevia 与探针
  互斥两种方向都观察到）。

## 产物 / 关键数字

- `probe/popup-probe.c`（~430 行）+ `build.sh` + `probe-run.sh` + `README.md`
- `popup-probe`：aarch64 pie，**75,248 B**（父代理复核实测；lane 回执原记 75,144 B 系笔误；未 strip）；NEEDED = `libwayland-client.so.0`
  + `libc.so.6`（**无 RPATH/RUNPATH**，链接目标 = 设备系统 libwayland-client 1.23.1，
  sysroot = out/sysroot-trixie-arm64）
- sha256：主机与设备一致 `70d03bda1d24ec542188c342e20a0859cfb5caae4cbc33ffd1b213d8392479ab`
- qemu 冒烟：`qemu-aarch64 -L out/sysroot-trixie-arm64 popup-probe --badflag` → usage 正常
- 构建槽位 take/drop 正常（id 211212-1417187）
- 协议行客观证据（设备侧 /tmp/t2.log 等）：
  - `PROBE: bound zwp_input_method_manager_v2 (global 27 v1)`
  - `PROBE: get_input_method sent; entering dispatch loop`
  - 探针 `im.unavailable` retry 序列（stevia 占座时）
  - foot 客户端侧：`zwp_text_input_v3#21.enter → enable → set_content_type(0,13) →
    set_cursor_rectangle(164,0,6,14) → commit`（/home/xuqianhui1001/foot3.log、foot5.log）
  - stevia 客户端侧：`get_input_method → unavailable`（stevia.log，21:22 座位被占实证）

## 「phoc 不发 activate」的源码定因（未完全闭合，诚实记录）

触发链（build/phoc-mr-20261128 src/input-method-relay.c）：
`text_input commit`（wlroots wlr_text_input_v3.c:227，enable 是 pending 态，commit 才 emit
enable 信号）→ `handle_text_input_enable`（relay.c:271）⇒ 条件 = ①relay->input_method
非空 ②`text_input_is_focused`（focused_surface 非空）③resource version<2 ⇒
`activate_osk`（relay.c:258）→ `wlr_input_method_v2_send_activate`。
focused_surface 只由 relay 的 `wlr_text_input_v3_send_enter`（relay.c:538/669）置位。

**在役二进制反汇编**（/usr/local/lib/phoc-ime-20261129/phoc，sha 7acff84d…，即
_b-t28b 产物）：`handle_text_input_enable` = [container+24]（relay->input_method）非空 →
[input+16]（focused_surface）非空 ⇒ `b activate_osk`；**无 version 门**（与当前工作树
源码不同，deployed 更宽松）⇒ 理论上 foot enter+enable 必触发 activate。

实测矛盾：foot 收到 enter（⇒ focused_surface 已置位）、发出 enable+commit（客户端
WAYLAND_DEBUG 在案），探针已 bind（无 unavailable）⇒ activate 仍未到达探针；
同场景下 stevia 作 IM 也不弹 OSK（/tmp/osk-test.png，锁屏前截图无键盘）。
已排除：在役件非补丁 build（/proc/exe+sha 复核）、wrong-seat 告警（journal 无）、
探针事件回路（unavailable 可正常收到）。

**未闭合点**：compositor 侧 runtime 状态（enable 瞬间 relay->input_method 是否为探针
IM、focused_surface 是否仍置位）无 gdb / 无 G_MESSAGES_DEBUG 无法在役观测。定性：
**不是探针缺步**（探针协议序列完整且 foot 提供了完整 text_input 侧输入），疑似 phoc
relay 运行态问题或未观测到的状态覆盖；建议后续 `systemctl restart greetd` 前给
greetd session 注入 `G_MESSAGES_DEBUG=phoc-input-method-relay` 后复跑取证。

## 环境阻塞（本未证实的另一半原因）

- 会话在实验中途进入 phosh 锁屏。非物理解锁三条路径全部失败（按裁决各试一次）：
  1. `loginctl unlock-sessions` → rc=0 但 no-op（grim 复核仍锁屏）
  2. `gdbus org.gnome.ScreenSaver.SetActive false`（用户 session bus）→ `()` no-op
  3. `busctl --user introspect sm.puri.phosh /sm/puri/phosh` → 服务名不存在
  - 注入滑动不解锁是已知坑 #760（能点不能挥），未再重试。
- 期间 `systemctl restart greetd` 一次（回滚级会话重置，非设备重启）；新会话仍是
  锁屏首态。

## 设备现态（收尾复核 21:30）

- phoc：1 个，真身 `/usr/local/lib/phoc-ime-20261129/phoc`（`/proc/pid/exe` + sha
  `7acff84d046b312e` 与部署记录一致），wrapper/bundle **未动**
- 探针进程 0 残留（`pgrep -x popup-probe` 空）；foot 全部退出；无新增开机项
- stevia：1 个在跑（gnome-session 自拉）；droidloomctl：`Android is ready` ✓
- 会话设置改动已还原：`idle-delay=300`、`screensaver lock-enabled=true`
  （实验中曾设 0/false）
- 证据文件留存（易失区，不回收）：设备 `/tmp/{popup-probe,t2.log,base.png,
  osk-test.png,t2-popup.png}`、`/home/xuqianhui1001/{foot*.log,stevia.log,nested-phoc.log}`
- 屏态：DSI-1 Enabled: yes

## 复现命令（解锁后一条龙）

```sh
# 前置：人工上滑解锁（注入滑动无效，#760）；wlr-randr 确认 DSI-1 Enabled: yes
cd /home/xuqianhui/y700-elden
scripts/device-lock.sh -w 900 bash -c '
ssh root@192.168.7.1 "p=\$(pgrep phosh-osk-stev|head -1); [ -n \"\$p\" ] && kill \$p
  XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 setsid /tmp/popup-probe --popup \
    > /tmp/t2.log 2>&1 & echo \$! > /tmp/probe.pid
  sleep 2
  su xuqianhui1001 -c \"XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 foot --working-directory=/tmp &\"
  sleep 10
  XDG_RUNTIME_DIR=/run/user/1001 WAYLAND_DISPLAY=wayland-0 grim /tmp/t2-popup.png
  kill -TERM \$(cat /tmp/probe.pid)"
ssh root@192.168.7.1 "grep -E \"T2-EVIDENCE|T3-EVIDENCE|T5-EVIDENCE|PROBE:\" /tmp/t2.log"'
```

判据映射：T2 = `T2-EVIDENCE: popup requested` 且无 protocol error 且 grim 出现棋盘块；
T3 = `T3-EVIDENCE: popup.text_input_rectangle` 数值 ≈ foot 光标 rect（客户端自报
164,0,6,14）映射到 popup 原点；T5 = `T5-EVIDENCE: destroying popup surface` +
WAYLAND_DEBUG 的 `zwp_input_popup_surface_v2.destroy` + grim 无棋盘块 + foot 仍收键。
