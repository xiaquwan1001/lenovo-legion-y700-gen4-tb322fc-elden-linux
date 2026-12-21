# G1-38 断点归属判定（2026-12-08，范式迁移 §5-B-2 裁决执行）

> 性质：**只读收束**——2026-12-06 第二十七轮 lane e 的两轮上机取证（`archive/2026-12-21-old-reports/g1-38-osk-autoshow-relay-20261206.md`、
> `TASKS/next/T98.md` ★2026-12-06 两节）已经把证据链跑完，本报告只把盘点报告的三候选问题收敛成单一归属。
> 本轮零新实验、零外发；派发史 = 子代理三次启动均败于网关瞬断（connection×2 / headers-timeout×1，网关本身
> 200=260/0 错），按全局规则 21 由父代理自己做。

## 判定问题（盘点 §5-B-2 原文）

`activate()` 未发断在 compositor ⇒ 归 ①我们 phoc rebase 件缺陷（B）②上游 phoc input-method-relay 缺陷（A）③其他？

## 结论：①②都不成立——phoc 行为**符合规范**；缺陷面在 **GTK3 客户端侧**（③）

**证据链（全部为 2026-12-06 已落盘的实测读数，出处逐条附）**：

1. 协议层断点确认：GTK3 客户端（`WAYLAND_DEBUG=1 zenity --entry`）确实发出
   `zwp_text_input_v3.enable()+set_content_type+commit()`；stevia 侧只收到
   `deactivate()+text_change_cause(0)+done()`，`activate()` 零次
   （`archive/2026-12-21-old-reports/g1-38-osk-autoshow-relay-20261206.md` §2 (a)(b) 两段原始日志）。
2. 渲染面/判据面对照正常：`sm.puri.OSK0.SetVisible true` 立即出完整键盘、`false` 收起
   （同报告 §2 对照段）——排除 stevia 与 D-Bus 链。
3. **在役 phoc 源码定位**：`src/input-method-relay.c:270-291`（树 `~/elden-cache/wt/phoc-059-rebase-20261202`）
   `handle_text_input_enable()` 对 **`zwp_text_input_v3` 版本 ≥ 2** 的客户端直接 `return`——
   规范要求 v2 客户端用 `show_input_panel()` 显式请求键盘，phoc **有意不在 `enable()` 上激活 IM**
   （`TASKS/next/T98.md` ★2026-12-06「同日第二轮」节，含行号）。
4. **双端对照实证**（同节）：GTK3（zenity）binds v2、`enable()`×1、`show_input_panel()`=**0** ⇒ 不弹；
   GTK4（gnome-text-editor）binds v2、`enable()`×1、`show_input_panel()`=**1** ⇒ **弹**（`Visible=true`）。
   同一 compositor、同一 IM，差异变量只剩客户端是否发 `show_input_panel()` ⇒ 缺陷在 GTK3 侧。
5. 排除我们 rebase 件引入：该 early-return 是 phoc 的**规范分支**（非本地补丁改写）；且 2026-11-13
   A/B 臂实测发行版 phoc 原件与本仓件 OSK 行为一致（`TASKS/G1.md` G1-38 行 2026-11-13 段，
   `PITFALLS #653`）。

## 迁移建议（供台账落行）

- **主案（A 类，UPSTREAM 新行）**：`GTK3 text-input-v3 v2 客户端不发 show_input_panel()`——上游 GTK 缺陷
  面候选；阶段 = **缺口**（未调查上游是否已有 issue/已修，动因 = 先查 GTK GitLab 再定投递，符合「能力缺口默认上游化」）。
  源指针 = 本报告 + `archive/2026-12-21-old-reports/g1-38-osk-autoshow-relay-20261206.md`。
- **备选（B 类，本地兼容分支）**：phoc 加「v2 收到 enable 后短期内无 show_input_panel 也 activate」兼容分支
  （2026-12-06 报告三修法之①）；只作上游未动作前的本地手段，不替代立项（项目原则：规避不替代立项）。
- **並行可用**：修法③「只推 GTK4 版样本」不依赖任何上游动作，G1-38 的四类样本验收可先用 GTK4 走通。

## 未决（明说）

- 「press-activate」补丁（T98 的 phoc/stevia 两件套）**未被证伪也未被证实**：本轮 tap 全落在错坐标
  （`PITFALLS #849`，uinput-touch 坐标换算缺陷），须先修坐标再复测——归 `lane-osk-autoshow` PLAN 的开放项，
  不影响本归属结论（本结论只判「首激活」链）。
