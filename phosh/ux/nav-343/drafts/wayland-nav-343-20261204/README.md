# `xdg-nav-intent-v1` — fd.o `wayland-protocols#343` 备料草案（2026-12-04）

> 目录内容：`xdg-nav-intent-v1.xml`（协议草案）、`SELF-CHECK.md`（自查 6 条勾选）。
> 上游目标路径：`staging/xdg-nav-intent/xdg-nav-intent-v1.xml`（提交前还须 `meson.build` + 协议级 `README.md`，见 `SELF-CHECK.md` 第 6 条）。
> **零外发**：本目录只备料，未评论、未提 MR、未发信、未 push。

## ① 线程时间线要点（`discussions.json`，15 notes，全 GET）

| note id | 时间 (UTC) | 谁 | 要点 |
|---|---|---|---|
| 3817974 | 2026-11-30T03:41:42Z | orowith2os | 建议阈值化、"不该绑 xdg-shell，可以更通用" |
| 3818251 | 2026-11-30T07:52:53Z | agx | **手势本身不进协议**；触发方式属合成器；协议只表达 "go back/forward"，否则 toolkit 会把手势实现强加给合成器 |
| 3818255 | 2026-11-30T07:53:51Z | agx | 纯阈值方案"out of question"（合成器不知道 `back` 此刻是否有用）；需要一个 client 告知 action 是否可用的通道，命名举例 **`xdg-nav`** |
| 3818950 | 2026-11-30T12:29:23Z | 我方 | 接受：丢手势进度、只 intent；availability 建模为 client 上报的状态 |
| 3819264 | 2026-11-30T14:08:02Z | agx | **不确定 `back` 是 per-surface 还是 per-toplevel**，建议等 toolkit 维护者反馈 |
| 3819658 | 2026-11-30T14:46:13Z | 我方 | availability=窗口属性、事件按 surface 投递（`wp_fractional_scale_v1` 形状）；否定 keysym 路线 |
| 3821031 | 2026-12-01T01:08:44Z | RAOF | 与 `!526`（全局 input trigger 扩展）相近、流向相反；质疑为何绑 toplevel，而不是投给有焦点的 client |
| 3821089 | 2026-12-01T01:44:09Z | 我方 | `!526` 是全局 action 订阅，缺 target 与 state；触屏手势的地址是"手指下的 surface"，不是焦点 |
| 3828383 | 2026-12-03T09:35:29Z | RAOF | 反对式提问：触屏坐标与 surface 同空间，客户端本可自己解释手势，为何要合成器介入 |
| 3828425 | 2026-12-03T09:59:34Z | agx | phoc/phosh 链接 404（描述已删） |
| **3828435** | **2026-12-03T10:06:46Z** | **agx** | **两分法（本草案的契约）**：① `nav-forward`/`nav-back` 事件需要合成器；② 同义手势可完全在 toolkit 侧做。只要 ① 暴露足够信息，合成器就能实现"`nav-back` 不可用时边滑关应用" |
| 3830979 | 2026-12-04T06:31:13Z | 我方 | 按两分法重写 issue 描述（`3830978` system note 同刻），承诺 ack 后写 XML |

## ② 设计取舍：逐条对齐 agx 两分法

- **只有 intent**：协议里唯一的传入事件是 `navigate(action)`，`action` 只有 `back`/`forward`。事件描述明确写"是什么触发的不可从本事件辨识"，这样 toolkit 不必知道、也无权规定合成器的触发策略。
- **不放阈值**：无距离/速度/时间窗/边缘条，也没有 `begin`/`update`/`end`/`cancelled` 相位 —— 相位是手势进度的载体，正是 3828435 划到 ②（toolkit 侧）的东西。合成器在识别完成、决定"这是一次导航"之后才发事件。
- **不绑 xdg-shell**：对象建在 `wl_surface` 上（`get_nav_intent(id, wl_surface)`），不引用 `xdg_surface`/`xdg_toplevel`，回应 orowith2os 3817974 与 agx 3818251。
- **availability 是 client→compositor 的状态**：`set_availability(action, availability)`，`availability` 用 `unavailable`/`available` 枚举而非裸 bool（无既有 bool 惯例可抄，枚举避免歧义）。默认 unavailable；客户端在导航栈变化时更新。
- **合成器怎么消费**：可用 → 发 `navigate`；不可用 → 同一个触发可自选回退（关窗、切窗、不管），这正是 agx 3828435 说的"expose enough information"，也是他关心的 `nav-back` 不可用场景。事件描述另写明 client 收到自己无法执行的 action 时按 no-op 处理（可用性报告允许陈旧）。
- **与 2026-11-29 旧稿的实质差异**：`patches/upstream/wayland-navigation-intent-20261129/xdg-nav-v1.xml` 是两分法**之前**的版本（`xdg_surface` 依赖 + `phase` 枚举 + 无上游要求的 staging 免责声明）。本草案是在 `#343` 达成一致后的替换稿，旧稿不应再作为 base。

## ③ 查重：`ext-`/`xdg-` 里有没有 nav 类协议

检索面 = 上游树 `/tmp/wp-src`（git `ee78491`，`build: bump version to 1.49`），`stable/ staging/ unstable/ experimental/` 共 **65** 个 XML：

```
find stable staging unstable experimental -name '*.xml' | wc -l                  → 65
grep -rn 'interface name="[a-z_]*nav[a-z_]*' --include=*.xml .                    → 0 hit
grep -rln 'nav-back\|nav_back\|nav-forward\|nav_forward' --include=*.xml .        → 0 hit
grep -rin 'navigat' --include=*.xml stable staging unstable experimental          → 3 hit，全是散文
grep -rn 'interface name="[^"]*\(trigger\|global\)' --include=*.xml .             → 0 hit
```
3 条 `navigat` 命中均为无关散文：`unstable/xdg-shell/xdg-shell-unstable-v5.xml:573`（子菜单导航）、`unstable/text-input/text-input-unstable-v3.xml:544`（逐字导航 hint）、`experimental/xx-text-input/xx-text-input-v3.xml:502`（URL 导航 hint）。

**结论：树内无重叠。** 相邻但不同层：`zwp_pointer_gesture_swipe_v1`（`unstable/pointer-gestures/`）自述是 indirect input device（触摸板）手势，无导航语义；`!526`（全局 input trigger 扩展）未进树，按 3821089 的读法是 action 订阅、无 availability 状态、不作手势锚定。

## ④ 未决问题（需 `agx`/`RAOF` ack，3 条）

1. **availability 的归属层**（agx 3819264 明说不确定）：本稿把对象建在 `wl_surface` 上以避 xdg-shell 依赖，但描述里写明 availability 是"该 surface 所属窗口的导航栈"属性。是否应改为只允许 toplevel surface、或允许 per-toplevel 对象？
2. **命名空间 `xdg_` vs `wp_`**：`agx` 3828435 前后用的是 `xdg-nav`，本稿照抄；但上游 `README.md` 写 `xdg_` 用于"allowing clients to configure how their windows are managed"，本协议只转发意图+报状态、不配置任何东西，按该条判据更像 `wp_`。这条需维护者定，改前缀会改文件名与全部 interface 名。
3. **`#343` 是否该缩到 `!526` 之下**：RAOF 3828383 的"为何要合成器介入"已被 agx 3828435 分为两层，但"①是否就是 `!526` 的 trigger 机制 + 一个 availability 状态"仍需 RAOF 确认；若答"是"，本协议可能只应作为 `!526` 的补充件提出。

**本草案是否建议提交**：agx 没有任何"不接受新协议/要求并入既有协议"的表态（相反 3828435 明确 ① 需要合成器，且 3818255 主动给了 `xdg-nav` 命名），因此**建议提交**——但按我方 2026-12-04 的承诺，提交前提是 agx/RAOF 对上述 1、2 的 ack，且首次投递用 `Draft:` MR（上游 `README.md` 的 RFC 惯例）。

## ⑤ 零外发声明

本目录为**本地备料**：本次工作只有 `curl`/`git`/`grep`/`wayland-scanner`/`python3` 的只读操作，**没有**在 `#343` 或任何 MR/issue 上评论、**没有**新建或推送 MR/补丁、**没有**发邮件、**没有** `git commit`/`push`，也未触碰设备。任何外发须另行批准（`scripts/send-approval.sh` 口径）。
