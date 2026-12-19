# phosh 锁屏「上滑解锁」定因 + IME popup T2/T3/T5 复测 — 2026-11-29 22:0x

> lane E 叶级产物。全程 `scripts/device-lock.sh -w 900` 整段持锁；未重启整机/fastboot/写任何分区；
> 未改 bundle 内容、用户持久 gsettings、TASKS/INDEX/DEVICE/RESOURCES/PITFALLS/AGENTS。
> 中途总管改令（22:06）：会话已被用户解锁（22:05 grim=浏览器+OSK，无锁屏）⇒ 上滑采集作废、
> 不做 phoc wrapper A/B、触屏定因只留静态侧；改为执行 popup T2/T3/T5「解锁后一条龙」。

## ① 结论

**三分类均无实锤故障点（未证实），且现场已自愈**：触屏链路静态全绿（驱动/节点/libinput 正常），
合成器手势路径与锁屏上滑**不在同一条代码路径**（见 ②），锁屏组件逻辑正常（无密码时翻页即解锁）；
用户最终自己回到了解锁态（22:05），故障窗口 21:24–22:05 无法回溯取证。
**附带重要新事实：popup T2 首次在在役 phoc 上打通**（`im.activate` 立即到达 + popup 创建提交成功），
前一轮 lane「phoc 从不发 activate」的结论被**推翻**（条件差异见 ⑤/§popup）。

三分类判据：
| 分类 | 判定 | 依据 |
|---|---|---|
| 触屏链路（硬件/驱动/raw） | **未证实有故障**（静态全绿；raw 动态未取到用户操作样本） | §② 1–3 行 |
| 合成器手势（phoc gesture/drag） | **未证实**；且锁屏上滑走 GTK HdyCarousel，不经过在役补丁改动的 drag 路径 | §② 4–6 行 |
| 锁屏组件（phosh） | **未证实故障**；无密码配置下 `require_unlock=false`，翻到 unlock 页即自动 emit unlock，组件 alive | §② 7 行 |

## ② 判据矩阵（期望 / 实测 / 原始行）

| # | 期望 | 实测 | 判定 | 原始行（`reports/artifacts/lockscreen-swipe-20261129/`） |
|---|---|---|---|---|
| 1 | 触屏设备在 /proc/bus/input/devices | 在：`NVTCapacitiveTouchScreen`，handlers `mouse0 event4`，`B: ABS=661800001000003`（含 ABS_MT），PROP=DIRECT | PASS | 01-input-devices.txt |
| 2 | 驱动在 | 内建 `novatek-nvt36xxx-spi`（非模块，lsmod/modinfo 无 = 正常）；点屏时固件重载成功：`panel prepared → firmware boot-ready asserted`（t=2475s ≈ 22:05:57，与灭屏→点亮对应） | PASS | 03-dmesg-touch.txt |
| 3 | 90 s raw 采到触摸事件（用户轻点+上滑） | **0 事件**（仅 DEVICE_ADDED 行）；但用户是否触摸未确认（父代理回复「完成后未知」）⇒ 无法区分「没摸」vs「事件丢」 | 未证实 | popup-t2t3t5/../18；设备 /tmp/touch-capture-1.log |
| 4 | 锁屏上滑链路 = phoc draggable layer surface（会被在役补丁影响） | **否**：phosh 0.46 锁屏解锁 = HdyCarousel 页滑动（GTK 触摸事件）→ `carousel_page_changed_cb`；在役补丁改的 `gesture-edge-swipe.c`/`layer-shell-effects.c`（drag 插桩）服务 home-bar/top-panel drag，不在锁屏路径 | PASS（链路判明） | 源码 `/tmp/ph046/phosh-0.46.0/src/lockscreen.c` |
| 5 | 锁屏上滑→解锁条件 | `lockscreen.c:526-533`：page==UNLOCK 且 `!priv->require_unlock` ⇒ `g_signal_emit(LOCKSCREEN_UNLOCK)`（:532）→ `lockscreen-manager.c:198 on_lockscreen_unlock`。与截图「无密码输入框」一致 ⇒ 唯一路径就是 carousel 上滑 | PASS（源码） | 同上 |
| 6 | phoc 手势阈值参考 | phoc 侧 `DRAG_ACCEPT_THRESHOLD_DISTANCE 16`（layer-shell-effects.c:22，判定 :1489）——仅适用于 home-bar drag，**不**适用于锁屏 carousel | 参考 | hostprep 报告 §2.1 |
| 7 | 锁屏组件 alive | `pgrep phosh`=1（72363），22:05 后会话可用（父代理 grim：浏览器+OSK） | PASS | 08-sessions.txt |
| 8 | 非物理解锁三路 | `loginctl unlock-session 285` → `Failed to issue method call: Session does not support lock screen`（rc=1）；`org.gnome.ScreenSaver GetActive` = `b false`（DBus 层自认未激活，SetActive 无意义）；`sm.puri.phosh` 服务名仍不存在 | 与 #652 一致 | 10/11/14-*.txt |

## ③ 需要用户配合的动作与时刻

- 本轮：22:05:56 起 90 s 采集窗已请求父代理转告（轻点 3–5 次 + 上滑 2 次）；回复「完成后未知」，
  且 22:06 总管裁示上滑采集作废 → **本轮未拿到用户触摸样本**。
- 下次锁屏再现时（一次性 60 s 取证，无写入）：持锁跑
  `ssh elden-root 'timeout 60 libinput debug-events --device /dev/input/event4 > /tmp/swipe.log 2>&1'`
  同时请用户**真手指**从锁屏底部上滑 2 次。判读：有 `TOUCH_DOWN/MOTION` 行 = raw 通、问题在手势/组件层；
  0 行 = raw 丢失 → `dmesg | grep novatek` + `grep -i spi /proc/interrupts`（前后差分）定位驱动/中断。

## ④ 恢复选项（均未执行，仅预案）

- **A（raw 丢失时，优先级从低到高）**：① 电源键灭屏→再点亮（触发 nvt 固件重传，dmesg 出
  `boot-ready` 行）再试上滑；② `systemctl restart greetd`（回滚级会话重置，**非整机重启**，21:24 用过一次有效）。
  不建议刷件：无任何硬件/固件故障证据。
- **B（若坐实手势回归）**：wrapper 指回 phoc059 bundle 三行 + 代价 ——
  `ssh elden-root "sed -i 's|phoc-ime-20261129|phoc059|' /usr/bin/phoc && systemctl restart greetd"`，
  回滚 = 改回 `phoc-ime-20261129`。代价：IME popup 0001/0002 与 U3U4 插桩下线（OSK popup 消失）。
  **但静态分析表明锁屏上滑不经过这些补丁路径 ⇒ 此回滚预期无效**，仅当 ② 取证显示 raw 正常、
  且 foot/GTK 触摸事件到 phoc 后丢失时才值得试。
- **C（锁屏组件崩）**：本轮不成立（phosh alive）。若再现：`systemctl restart greetd`；
  持久禁锁屏（需用户拍板，本轮未改）：`gsettings set org.gnome.desktop.screensaver lock-enabled false`
  （注意 15-gsettings 里 `sm.puri.phosh` schema 在该用户环境不可见，`org.gnome.desktop.screensaver` 可用）。

## ⑤ 设备现态（收尾实测 22:1x）

- phoc：`pgrep -c`=1，真身 `/usr/local/lib/phoc-ime-20261129/phoc`（`/proc/exe` + sha `7acff84d046b312e`，
  与部署记录一致）；**wrapper 未动**（`/usr/bin/phoc` sha `d5d86efe…` → 指向在役 bundle）。
- 探针/foot 进程 0 残留；phosh-osk-stevia 由 gnome-session 自拉回（pid 95262）。
- gsettings：`idle-delay=300`、`lock-enabled=true`（注：22:06 临时 set 因 `su`→dconf 权限失败
  **未生效**，原值从未被改，无需还原，见 popup-t2t3t5/run-*.log 的 dconf-WARNING）。
- `droidloomctl status`：`cell u1001 is running; Android is ready` ✓。DSI-1 Enabled yes（165 Hz）。

## ⑥ popup T2/T3/T5 复测（总管 22:06 改令新增；配方 = phoc-ime-popup-probe 报告「解锁后一条龙」）

前置变化：kill phosh-osk-stevia 释放 IM 座位（gnome-session 自拉回，未杀浏览器窗口）。

| 用例 | 判定 | 证据（/tmp/t2b.log、t2c.log，已取回） |
|---|---|---|
| T2 popup 创建+映射 | **协议层 PASS ×2 / 可视层未证实** | 两次均：bind → `im.activate (serial done=0)` **立即到达**（7512.295 / 7574.194，先于 foot 启动）→ `T2-EVIDENCE: popup requested + buffer attached + committed 320x96` → `im.done serial=1`，无 protocol error。但两张 grim（t2b/t2c-popup.png）**md5 完全相同** `b0f24e9f`，屏上无棋盘块 ⇒ popup 已提交、未被观测到（疑被 foot 遮挡或无锚定位未上屏） |
| T3 cursor rectangle | **未证实** | 两次均无 `T3-EVIDENCE: popup.text_input_rectangle` 行；popup 在 activate 即建，phoc 未把聚焦 text-input 的 rect（foot 客户端自报 164,0,6,14）转发给 IM |
| T5 teardown | **PASS（destroy 半程）** | `T5-EVIDENCE: destroying popup surface (zwp_input_popup_surface_v2.destroy)` + `clean exit` ×2；「foot 仍收键」子项未验 |

**对前一轮结论的更正**：「phoc 从不发 im.activate」被推翻——本轮 IM 座位空闲时 bind，
activate 在同一毫秒到达（且 popup 创建被 phoc 全链接受）。与前轮差异 = ①新 greeter 会话
（21:24:43 起，phoc pid 72224）②bind 时座位空闲且已有聚焦 text-input。activate 的真实触发时机
（bind 时 vs text-input enable 时）仍待受控复测。
**popup 0001/0002 与手势的关系**：0001 只改 `input-method-relay.{c,h}`，0002 只改 `output.{c,h}`+`render.c`
（`git show --stat a097410 1cd6c73`，树 `build/sync-phoc-20261129`）——**未触碰 gesture/drag 文件**；
在役补丁集 50968fa 虽含 `layer-shell-effects.c` 改动，但为 U3U4 只读插桩 + accept 起点平滑，不改阈值语义，
且不在锁屏路径上（②#4）。

## 产物

- 本报告 + `reports/artifacts/lockscreen-swipe-20261129/`：
  `01-input-devices.txt` `02-sysfs-input.txt` `03-dmesg-touch.txt` `04-lsmod.txt` `05-tools.txt`
  `06-phoc-proc.txt` `07-bundles.txt` `08-sessions.txt` `10–16-*.txt`（解锁/DBus/gsettings/journal/randr）
  `17-journal-gesture.txt` `18-final-state.txt` `popup-t2t3t5/{run-*.log, variant2-*.log, t2b.log, t2c.log, t2b-popup.png, t2c-popup.png}`
- 设备侧留存（易失）：`/tmp/{touch-capture-1.log,t2b.log,t2c.log,t2b-popup.png,t2c-popup.png}`

## 复现

```sh
scripts/device-lock.sh -w 900 bash -c '
  ssh elden-root "timeout 60 libinput debug-events --device /dev/input/event4 > /tmp/swipe.log 2>&1 &"
  # 用户真手指锁屏上滑 ×2，然后：
  ssh elden-root "wc -l /tmp/swipe.log; grep -c TOUCH /tmp/swipe.log"'
```
