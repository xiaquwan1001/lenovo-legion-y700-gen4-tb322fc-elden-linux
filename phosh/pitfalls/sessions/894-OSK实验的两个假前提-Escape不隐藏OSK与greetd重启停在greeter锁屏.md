## #894 OSK 实验的两个「看起来该成立、实际不成立」的前提：Escape 不隐藏 OSK；greetd 重启后停在 greeter 锁屏

**症状（2026-12-10 第七十三轮，OSK A/B/C 三面实测）**

- 探针按设计用 `wtype -k Escape` 收起 OSK，实测**收不起来**：`sm.puri.OSK0 Visible` 仍 `true`，
  后续「收起后再拖拽」整段读数因此作废（lane 前半段两次 s1 就是这么废掉的）。
- 换 phoc 件后 `systemctl restart greetd`，会话起来停在「向上滑动以解锁」页（phosh greeter），
  此时 tap 任何地方都没反应、`phoc` 在跑但 `phosh` 不在 ⇒ 正向对照必然失败。

**真因 1（有源码依据）**：`phoc:src/keyboard.c:191` 的 `XKB_KEY_Escape` 分支只做
`wlr_seat_{pointer,keyboard,touch}_end_grab()` + `phoc_seat_end_compositor_grab()`，**不隐藏 OSK**，
且函数返回 `false` 把事件继续透传（与 `TASKS/next/T120.md` 的「Esc 不能当返回」同源）。
⇒ 「Escape 收起键盘」是**我们自编件/别家合成器的行为**，不是 phoc 0.59 的行为。

**真因 2**：greeter 的解锁是靠**上滑手势**（`向上滑动以解锁`）；本机触摸坐标映射在
`Transform 270` + 非整数缩放下标定未收敛（`PITFALLS #893`），注入的上滑手势点不中把手。
实测**键盘按键能过这道闸**：`wtype -k space` / `Return` / `Escape` 各一次后桌面回来。

**处置（已写进 `scripts/osk-face-run.sh`）**

- 收起路径改成 **Super（进 overview，焦点离开 ⇒ OSK 隐藏）→ Escape（回应用）**；三面实测都能稳定
  `collapse=false`。若确实要测「IM 自己收起」，直接 kill/重启 OSK 进程比找按键更可靠（但要在报告里写明）。
- 每次 `restart greetd` 之后先过 greeter 闸：`space` → `Return` → `Escape`，**再**拉客户端、**再**做正向对照；
  正向对照必须是硬闸（不过就判 SKIP，不许当阴性引用）。

**预防**

- 任何依赖「某键执行某动作」的探针，先去被测量的代码里确认那行真的这么干（本项目已两次栽在
  「按经验以为 Escape/Esc 会干活」上）。
- 会话重启类实验一律把「会话真的起来了」写成机检（`pgrep -x phosh` + `sm.puri.OSK0` 可读），
  别拿截图亮度/画面内容当就绪判据（`PITFALLS #892` 同族）。
