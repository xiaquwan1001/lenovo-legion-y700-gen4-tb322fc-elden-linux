## #822 熄屏时触摸点不亮：phoc 在 output disabled 时**先 return 再 notify_activity**（触摸事件被整条丢弃）

- 事实（2026-12-02 实测 + phoc v0.59.0 源码直读）：`src/seat.c` `handle_touch_down()` 开头就过滤，
  **活动通知在过滤之后**：
  ```c
  if (output && !output->wlr_output->enabled) {
      g_debug ("Touch event ignored since output '%s' is disabled.", output->wlr_output->name);
      return;                              /* ← 熄屏时在这里就返回 */
  }
  phoc_seat_notify_activity (cursor->seat); /* ← 于是这一行熄屏时永远走不到 */
  ```
  ⇒ 熄屏（`dpms=Off`）后触摸屏事件**既不到 seat 也不产生 `ext-idle-notify` 的 resumed**，
  phosh 侧任何基于 `org.gnome.Mutter.IdleMonitor` 的唤醒逻辑（我们补偿件原先唯一的源）也一并失聪。
  表现就是：**电源键能点亮、触摸绝对点不亮**（`phosh` 0.59 本身又没有「按键→点亮」的代码，见 `TASKS/next/T90.md`）。
- 反向判据（怎么确认是这条而不是别的原因）：
  - 熄屏态 `device-ctl tap` 或真手指触摸 ⇒ `journalctl -b` 里 **0 条** `elden-unblank: watch … fired`；
  - 熄屏态 `device-ctl key 116`（注入 `KEY_POWER`）⇒ 立刻 `watch … fired -> SetActive(false)`、`dpms=On`。
  两条一比就把范围锁到「触摸这一类事件在合成器入口被丢」。
- 本机规避（不重编 phoc）：补偿件 `tools/elden-unblank` 增加**第二活动源**——直接读触摸屏 evdev
  （`/dev/input/eventN`，按 `/sys/class/input/*/device/name` 含 `touch` 选，`ELDEN_UNBLANK_EVDEV` 可覆盖；
  5 s 热插拔重扫），收到 `EV_KEY`/`EV_ABS` 就去抖点亮。实测 `evdev event7 -> SetActive(false)` + 屏亮。
  `xuqianhui1001` 在 `input` 组（gid 994）里，`/dev/input/event*` 660 root:input 可直接读。
- 正解（上游）：把那两行的顺序换过来（先 `notify_activity` 再判 disabled），或至少在 disabled 分支里补一次
  `phoc_seat_notify_activity()`。**不发信期间不投**，记在 `TASKS/next/T90.md` §7。
- **后续实测（2026-12-02 22:1x）**：按上面的规避加了 evdev 源、用 `event7` 验证代码路径 OK，但**真机 `/dev/input/event4`
  在熄屏期 0 条事件**（用户真手指点过后 `journalctl | grep -c "evdev event4"` 仍 = 0）⇒ 该机型上触摸控制器在熄屏时
  干脆不产事件，规避对 event4 空转；且保留会带来幽灵触摸误亮的副作用 ⇒ **已撤掉 evdev 源**，
  用户裁定「触摸点亮无所谓，电源键能亮就可以」。触摸点亮的正解只能等上游改 phoc。
- 一般化：**「事件被丢弃」和「事件被处理但没生效」是两级不同故障**；先找「日志里有没有那一条 debug」，
  有 debug 说明代码走到了那里（我们这次连 debug 都没打出来 —— 因为 `g_debug` 默认不显示）。
  判「某一类输入是否真的到达合成器」用另一类输入做对照（本例 = 键盘注入 vs 触摸注入），别只测一种。
