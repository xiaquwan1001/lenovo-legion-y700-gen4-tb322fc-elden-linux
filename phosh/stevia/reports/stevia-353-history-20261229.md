# Stevia !353：为什么 Phosh 要求走 queue_draw，GTK4 准备怎样接管提交

2026-12-29（UTC）｜只读调查：GNOME GitLab 的讨论、提交与固定版本源码；设备数字复用本仓旧记录，本次未上机。

**两轮真实断连、一次被关闭的同类优化、两代 GTK 的同类补交机制。** [Stevia !353](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/353) 找到了旋转停顿的一条具体原因：键盘已经画好新尺寸，收到同尺寸确认后发了 `ack_configure`，却没有下一次 `wl_surface.commit`。但补丁在**每一次** ack 后都直接提交，连还没有新 buffer 的那一次也包括在内。Phosh 的教训是：**不新贴 buffer，也能把旧 buffer 和新 scale 一起提交，导致合成器断开连接。**

用户记忆中的 GTK 讨论存在。Guido Günther 本人从 [GTK #2132](https://gitlab.gnome.org/GNOME/gtk/-/issues/2132) 追到 [GTK !10010](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010)，并在 [Phosh #65](https://gitlab.gnome.org/World/Phosh/phosh/-/issues/65#note_2780073) 亲自把两边串起来。提案让**客户端提供 Wayland 角色，GDK 管首帧、布局与提交时机**，不是 GTK 向 Phoc 开放一个 Phosh 专用协议。当前仍是 Draft，Stevia 的公开迁移分支也没有接入。

## 1. Guido 在 !353 说了什么，没说什么

12-29 07:54 开 Draft；08:01 [Guido 的唯一一条人工评论 #2978679](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/353#note_2978679)：

> Check the discussions on the phosh side, we can't ack configures. They need to go through queue-draw.

- **明言**：回看 Phosh 讨论，走 `queue-draw`。他没有点名哪张单，也没有在这里要求等 GTK4，或指定何时发协议 ack。
- **代码事实**：[原版回调](https://gitlab.gnome.org/World/Phosh/stevia/-/blob/cd4d168b00187bdbc9cb702b6e3ee04ff9c53765/src/contrib/layersurface.c#L75-106) 已是 `gtk_window_resize()` → `zwlr_layer_surface_v1_ack_configure()`；[!353 的 5 行增量](https://gitlab.gnome.org/World/Phosh/stevia/-/commit/f91a0df0063883fe1d0ccd9f719870d5aec75895) 只新增注释和一次直接 commit，位于尺寸比较之前。[Phosh 自己的回调](https://gitlab.gnome.org/World/Phosh/phosh/-/blob/a97dca58c9b3440cdded8b73d756a3f76307b654/src/layersurface.c#L84-116) 至今也直接发 ack，只有尺寸变化才发本地 `configured` 信号。
- **据此判读**：最有依据的理解是不要绕过 GTK 的绘制时序自行完成这次响应。不能据此删掉协议 ack，也不能说 Phosh 已把所有 ack 延迟到 `draw` 内。**何时发 ack、谁来触发后续 commit，是两个问题。**

两边确实同源。Stevia [初始代码](https://gitlab.gnome.org/World/Phosh/stevia/-/commit/6aa81622b2c17415b9cba68c6bbeca945883e907) 来自 Phosh；[2023-01-26 同步](https://gitlab.gnome.org/World/Phosh/stevia/-/commit/5663d5de4f47bad44eae1cd6abcbaa75b61b9f70) 到 Phosh `811c5520` 后，`src/contrib/layersurface.c` 在 !353 前没有新改动。但以下两轮 Phosh 改的是 **home/top-panel 的调用点**，不是能直接同步过来的公共回调补丁。

## 2. 最符合这句提醒的 Phosh 历史

| 时间 | 一手记录 | 发生了什么 |
|---|---|---|
| 2019-09-04 | [home 动画 655e6dcd](https://gitlab.gnome.org/World/Phosh/phosh/-/commit/655e6dcde0db2104103049d2e34a1e0df6c166ef) | 为避免开发板折叠动画掉速，去掉 `gtk_widget_queue_draw()`，认为只需 commit。是当时的性能取舍，不是所有回调都安全的证明。 |
| 2024-04 → 09 | [#1050](https://gitlab.gnome.org/World/Phosh/phosh/-/issues/1050) · [Guido 的协议记录](https://gitlab.gnome.org/World/Phosh/phosh/-/issues/1050#note_2082992) · [!1405](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1405) | 输出 scale 2 → 2.1。记录里 `set_buffer_scale(3)` → `set_drag_handle(252)` → `commit()`，中间没贴新 buffer；合成器报 `1920x1016` 不能被 3 整除，断连。Guido 的 [ddcbac41](https://gitlab.gnome.org/World/Phosh/phosh/-/commit/ddcbac412f925ae72b47c56087c397f3bfeb1c8f) 把两个面板的 `on_configure_event` 等改为排队重绘，明确承认代价是整面重画。 |
| 2025-01 | [#1171](https://gitlab.gnome.org/World/Phosh/phosh/-/issues/1171) · [!1602 解释 #2313669](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1602#note_2313669) | 2.75 → 1.25 又断连：`1176x2547` 不能被 2 整除。Guido 将 [home](https://gitlab.gnome.org/World/Phosh/phosh/-/commit/09377dedfbf23cba204b91b2ef0052476be7d02e) 和 [top-panel](https://gitlab.gnome.org/World/Phosh/phosh/-/commit/2a76bab32be2b837017a83191b57f24a9dc83a84) 剩余 `update_drag_handle` 直接提交改为 `queue_draw`，补了[模式切换集成测试](https://gitlab.gnome.org/World/Phosh/phosh/-/commit/6243246df888af75dcbdbe9eab83d1c32e9d2db9)。理由是让 GTK 决定何时交出匹配的新 buffer。 |
| 2026-10 → 11 | [!1986](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1986) · [Guido 要求试 queue_draw](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1986#note_2914799) · [作者复测](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1986#note_2915426) · [关单](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1986#note_2923343) | 在 `shell.c` 主输出变化后立即提交 top-panel 的 `set_size`，Moto G10 每版 12 转，中位 1.510 → 1.235 s。改排队重绘没有加速；Guido 以不能冒 shell 崩溃风险关单，称 GTK4 会有更多选择。12-16 他还在 [Phoc #438](https://gitlab.gnome.org/World/Phosh/phoc/-/issues/438#note_2968452) 引用此例说明 GTK3 出新 buffer 慢。 |

**!1986 问新 buffer 能否更快到；!353 问新 buffer 已经到过时，还会不会再有 commit。** 前案的性能负结果不回答后一个问题。更有力的安全依据是前两次实报。GTK3 [更新尺寸和 scale 的代码](https://gitlab.gnome.org/GNOME/gtk/-/blob/15b9e5772eac60d41ae1e073c243266d82bb4baa/gdk/wayland/gdkwindow-wayland.c#L429-459) 会先发 `wl_surface_set_buffer_scale`，再使绘图区失效；插入裸 commit 就可能抢在重画之前。所谓 *state-only* 只是这次调用没有另发 `attach`，不是“只提交 ack”。这也修正了[本仓早期方案 §2](../../phoc/phoc-838/reports/t136-osk-timeout-attribution-20261226.md) 对无 attach 的安全推断。

## 3. 为什么 Y700 的 3 秒是真问题，但实验不能给 !353 放行

[Stevia 随附的 layer-shell 协议](https://gitlab.gnome.org/World/Phosh/stevia/-/blob/cd4d168b00187bdbc9cb702b6e3ee04ff9c53765/protocol/wlr-layer-shell-unstable-v1.xml#L300-345) 规定：响应 configure 的提交之前要 ack；允许合并多个 configure，提交前最后一个 ack 才表明响应哪次；**不要求 ack 后立即提交**。另有[建面时无 buffer 的初始提交](https://gitlab.gnome.org/World/Phosh/stevia/-/blob/cd4d168b00187bdbc9cb702b6e3ee04ff9c53765/protocol/wlr-layer-shell-unstable-v1.xml#L43-58)，不要与旋转中已经映射的键盘混淆。

1. [12-26 原始归属 §3.2](../../phoc/phoc-838/reports/phoc-3s-osk-ack-attribution-20261226.md)：`configure(189,950×244)` → ack → 键盘按内容请求高度 268，贴 `3800×1072`（逻辑 `950×268`，buffer scale 4）并提交 → `configure(194,950×268)` → `ack(194)` → 到下一转 3.5 s 内无 commit。反方向确需再换 buffer 的两次，末 ack 后 62/64 ms 有提交，没有超时。这里“同尺寸”是**相对已画的 buffer**，不是相对上一次 configure；两次通知本身高度不同。
2. [wlroots 0.20.2 对照](stevia-osk-ack-commit-20261228.md) 中，ack 已到服务端，只写 `pending.configure_serial`，commit 才推进到 `current`。Phoc [发送时更新 pending_serial](https://gitlab.gnome.org/World/Phosh/phoc/-/blob/51808950fc4fb2cf3fc4c22d1d608b5ee9038fe9/src/layer-surface.c#L737-752)，[处理 commit 时](https://gitlab.gnome.org/World/Phosh/phoc/-/blob/51808950fc4fb2cf3fc4c22d1d608b5ee9038fe9/src/layer-surface.c#L284-289) 才比较 `current.configure_serial >= pending_serial`。所以不是“没收到 ack”，也不是 [Phoc !838](https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/838) 才引入的等待。
3. [Phoc !619](https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/619) 的[原意](https://gitlab.gnome.org/World/Phosh/phoc/-/commit/28f1107e4c675ceeb4e7087ca7068ffb105081ad)是等与配置匹配的新 buffer 再撤过渡遮罩；[!643](https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/643) [改为超时中止事务](https://gitlab.gnome.org/World/Phosh/phoc/-/commit/0b30e2b1debb486caeb7675a80dbdf61baf17135)。但以上比较只验 serial，不验此次是否带新 buffer。抢先提交可能让事务过早结束。
4. [12-28 上机记录 §0、§3.3–3.4](stevia-osk-ack-commit-device-20261228.md)：stock Phoc 0.59.0-1，同序列每轮 11 转，在役非原包 E0 有 3 次超时、3 次断言；实验件 E1/E3 各 0 次。E3 的 6/6 次二次 ack 后 3–6 μs 就有提交；**首轮也 6/6 立即提交**，到新 attach 尚隔约 27–60 ms。单输出、构建还带 split-layout，不是独立 !353 的干净 A/B；已回滚。瞬时旧图、跨 scale、跨屏安全性未证实。

## 4. 比性能讨论更直接的先例：GTK 自己也漏过这次提交

| 上游 | 无重绘时怎么做 | 与 Stevia 的关系 |
|---|---|---|
| 2020 GTK4 开发线 [!2588](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/2588) / [4200936f](https://gitlab.gnome.org/GNOME/gtk/-/commit/4200936f21d88bd8fc4a71f6a3b067fe3059f79b) | Jonas Ådahl 为 xdg configure 引入 `has_uncommitted_ack_configure`：画帧已提交就清标志，否则 `after-paint` 补一次。随后 [!2696](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/2696) 补隐藏时清标志，防止帧结束时访问已销毁的 surface。 | **!10010 复用的正是这套机制**，不是首次发明。 |
| 2024 GTK3 `gtk-3-24` [!7139](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/7139) | 同一作者明确描述“配置没改变任何东西，只 ack，可能永远不 commit”。[xdg 回调](https://gitlab.gnome.org/GNOME/gtk/-/blob/15b9e5772eac60d41ae1e073c243266d82bb4baa/gdk/wayland/gdkwindow-wayland.c#L1917-1935) 置 `pending_commit` 并请求 `AFTER_PAINT`，[帧末](https://gitlab.gnome.org/GNOME/gtk/-/blob/15b9e5772eac60d41ae1e073c243266d82bb4baa/gdk/wayland/gdkwindow-wayland.c#L715-770) 提交，GL 路径避免和 swap 双交。 | [Stevia 创建 custom surface](https://gitlab.gnome.org/World/Phosh/stevia/-/blob/cd4d168b00187bdbc9cb702b6e3ee04ff9c53765/src/contrib/layersurface.c#L273-334)，自己监听 `zwlr_layer_surface_v1`，不走 GTK 的 xdg 回调。光升级到含 !7139 的 GTK3 不会把这个 ack 自动登记进去。 |

这里借鉴的是**帧末兜底**，不是把 xdg-shell 规范套给 layer-shell，也不是说 GTK3 应用只请求一个 `AFTER_PAINT` 就够了：上面的 GTK3 后端还检查自己的 `pending_commit`。另一个易混项 [GTK !1633](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/1633) 只处理 GTK3 custom surface 不应等待 GTK 自己收不到的首个 configure。

## 5. Guido 的 GTK4 线：要开放的是角色接口

- **2019–2023**：[GTK !713 的讨论](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/713#note_593350) 后，Guido 于 2019-09-05 建 [#2132「GTK4 and Wayland shells」](https://gitlab.gnome.org/GNOME/gtk/-/issues/2132)，因 GTK4 移除 `gdk_wayland_surface_set_use_custom_surface()`；GTK3 实际函数名是 [`gdk_wayland_window_set_use_custom_surface()`](https://gitlab.gnome.org/GNOME/gtk/-/blob/15b9e5772eac60d41ae1e073c243266d82bb4baa/gdk/wayland/gdkwindow-wayland.c#L5389-5445)。[早期设计讨论](https://gitlab.gnome.org/GNOME/gtk/-/issues/2132#note_760600) 建议分离公共 Wayland surface 和具体角色。[!4335](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/4335) 原型没合入，作者[指出难点](https://gitlab.gnome.org/GNOME/gtk/-/issues/2132#note_1734005)还在 GTK 如何支持不是 `GtkWindow` 的根控件。
- **2024–2025**：Guido 在 [Phosh #65 给出自用原型](https://gitlab.gnome.org/World/Phosh/phosh/-/issues/65#note_2126136)，[解释 Phoc 附加协议](https://gitlab.gnome.org/World/Phosh/phosh/-/issues/65#note_2126806)要让面板可拖拽。到 [Phosh !1563 #2378792](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1563#note_2378792)，他说自己未完的 p-o-s 键盘移植试过 `gtk4-layer-shell`，那个场景可用，也建议 Phosh 先试。随后解释 [map/unmap 不能代替反复 configure](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1563#note_2402867)：几何变化还要调拖拽边距，而 GTK 不公开 xdg configure；[也提过从尺寸请求入手](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1563#note_2402879)。[堆叠后崩溃](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1563#note_2488592)是移植作者的报告，不是 Guido 对 !353 的诊断。
- **2026**：Guido [3 月指出事件/焦点处理仍假设 GtkWindow](https://gitlab.gnome.org/GNOME/gtk/-/issues/2132#note_2700949)，6 月在 [Phosh #65](https://gitlab.gnome.org/World/Phosh/phosh/-/issues/65#note_2780073)、7 月在 [GTK #2132](https://gitlab.gnome.org/GNOME/gtk/-/issues/2132#note_2800788) 都指向他提交的 [GTK !10010](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010)。12-17 他在 [!1563 #2969324](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1563#note_2969324) 明确反对在陈旧分支和不准备采用的路径上继续绕行，说正在做 GTK 侧方案。此话针对那次迁移工作，不是对所有外部库的否定；[Sophie Winter 表示会继续维护 gtk4-layer-shell](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010#note_2828500)。

**Stevia 自己走到哪？** Guido 的 [!278「Draft: Port to GTK4」](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/278) 于 2026-03-06 开，03-25 最后更新，0 条人工评论。[5 个提交](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/278/commits)、[9 个文件](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/278/diffs) 只涉及构建依赖、keypad、completion bar、char popup 等；[分支头 badcc26c 的 layersurface.c](https://gitlab.gnome.org/World/Phosh/stevia/-/blob/badcc26c5fd4a170f11ec60258dd141195316924/src/contrib/layersurface.c#L273-334) 仍是 2023 年那份 GTK3 实现。**公开 MR 两种方案都没接入**；不能把他早年的实验分支等同于 !278，也不能据此断定私下分支的现状。

### !10010 v0.4：ack 真的被调用了吗？是否等到绘制才发？

[Benjamin Otte 提议用 GtkPlain 封装私有 API](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010#note_2801474)。旧版去掉 `gdk_display_sync()` 后，[Guido 实测](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010#note_2825957)首次测量宽度为 0，甚至在首个 configure 前提交 buffer；[Otte 要求设计上杜绝这个顺序](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010#note_2827486)，并[要求用不同原型验证抽象](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010#note_2827493)。[12-17 的设备反馈](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010#note_2968855)也是旧版，不能当作 v0.4 的测试。

**12-18 [Guido #2970180](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10010#note_2970180) 描述的 v0.4**：`GtkPlain` 是 final 容器，应用实现 `GdkSurfaceRoleInterface`（`map/unmap/request_size/ack_configure`），后端实现 `GdkCustomSurfaceInterface`。以下按固定头 `4718cff0` 追调用，不按早期 MR 描述猜测：

1. [首次 present](https://gitlab.gnome.org/GNOME/gtk/-/blob/4718cff0bccc38ec3b80141c0f1643979b05923a/gdk/wayland/gdkcustomsurface-wayland.c#L254-288)：GDK 冻结更新，调用角色的 map，先做一次无 buffer 的初始提交，以取得 configure。首个 configure 到来才解冻更新。
2. [示例的 layer listener](https://gitlab.gnome.org/GNOME/gtk/-/blob/4718cff0bccc38ec3b80141c0f1643979b05923a/demos/custom-surface/custom-layer-surface.c#L98-109) 把 serial 和尺寸传给 `gdk_custom_surface_configure()`。[后端存宽高](https://gitlab.gnome.org/GNOME/gtk/-/blob/4718cff0bccc38ec3b80141c0f1643979b05923a/gdk/wayland/gdkcustomsurface-wayland.c#L291-307)，交给[公共 Wayland 处理器](https://gitlab.gnome.org/GNOME/gtk/-/blob/4718cff0bccc38ec3b80141c0f1643979b05923a/gdk/wayland/gdksurface-wayland.c#L1174-1207)存 `pending.serial`。若另外冻结了状态就等[解冻](https://gitlab.gnome.org/GNOME/gtk/-/blob/4718cff0bccc38ec3b80141c0f1643979b05923a/gdk/wayland/gdksurface-wayland.c#L203-225)；否则当场处理，置 `has_uncommitted_ack_configure`。
3. [custom handler](https://gitlab.gnome.org/GNOME/gtk/-/blob/4718cff0bccc38ec3b80141c0f1643979b05923a/gdk/wayland/gdkcustomsurface-wayland.c#L129-141) 更新待布局尺寸，请求 layout，随即用该 serial 回调角色；[示例角色确实发出 `zwlr_layer_surface_v1_ack_configure`](https://gitlab.gnome.org/GNOME/gtk/-/blob/4718cff0bccc38ec3b80141c0f1643979b05923a/demos/custom-surface/custom-layer-surface.c#L192-208)。**不是空接口，也不是一律等画完才发 ack。**
4. [layout 请求](https://gitlab.gnome.org/GNOME/gtk/-/blob/4718cff0bccc38ec3b80141c0f1643979b05923a/gdk/gdksurface.c#L1340-1354) 会排入帧时钟；[帧时钟包含 after-paint](https://gitlab.gnome.org/GNOME/gtk/-/blob/4718cff0bccc38ec3b80141c0f1643979b05923a/gdk/gdkframeclock.c#L1242-1267)。[帧末检查](https://gitlab.gnome.org/GNOME/gtk/-/blob/4718cff0bccc38ec3b80141c0f1643979b05923a/gdk/wayland/gdksurface-wayland.c#L588-610)：正常绘制已通知提交则清标志；若更新未冻结且仍欠提交，GDK 补一次 commit。另有[角色属性变更的 `force_next_commit` + `queue_render`](https://gitlab.gnome.org/GNOME/gtk/-/blob/4718cff0bccc38ec3b80141c0f1643979b05923a/demos/custom-surface/custom-layer-surface.c#L86-109)，不是每次 configure 直接提交。

这就是与 !353 最直接的联系：把原本绕开 GDK 的协议事件接回它已有的**帧末补交**路径。仍属静态判断，未证实能消除 Stevia 的 3 秒等待。Guido 还在征询 map/realize 生命周期和接口是否过于 Wayland 化；[!9851](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/9851) 仍是 Draft，[!10387](https://gitlab.gnome.org/GNOME/gtk/-/merge_requests/10387) 只是代码拆分，v0.4 [该次 CI](https://gitlab.gnome.org/GNOME/gtk/-/pipelines/1168066) 有 [3 个阻断项](../../gtk/gtk-10010/reports/gtk-10010-pipeline-1168066-trace-20261223.md)。不能把接口上的版本标注当成发布承诺。

## 6. 后续路线与投递判据

**2026-12-29 本人确认：GTK3 先做本地实验，不等 GTK4；GTK4 只跟踪和做下游验证。** 取代此前“等 GTK4 明确再评估”的本地安排。两条路线互不阻塞。登记待办不等于已实施、已放行设备试验或已授权外发。

**为什么只把 GTK3 当作近期投递候选？** [!353 的反馈](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/353#note_2978679) 给了具体方向，我们能用真实设备回答一个窄问题：同尺寸回报后缺失的提交能否由 GTK 安全补上。相反，[!1563 的反馈](https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1563#note_2969324) 指出，围绕旧分支和平行方案反复介入会占用维护者时间。GTK4 由上游主导；我们提供缺少的复现或测量，不要求维护者评审另一套架构。

### 6.1 GTK3：用同一基线测缺失的提交

- [x] **P2 主机与嵌套验证**（[43 组对照：可见单屏有效，缺帧与撤屏未解；设备暂不放行](stevia-353-host-20261229.md)） · 任务 `t-20261229-80b163`。复核上游现状，固定同一 Stevia main SHA、工具链、GTK 和 Phoc 版本，排除 split-layout、swipe 等额外改动。记录各构建差异、产物哈希、单测与嵌套结果。先排除跨 scale 断连；C 有回归或前置证据不全则不放行设备任务。
- [x] **P2 设备验证（可见单屏）** · 任务 `t-20261229-5bda9c`，按[设备操作单](stevia-353-device-plan-20261229.md)完成 A/C 单屏对照，实测与边界见[设备报告](stevia-353-device-20261230.md)。A 两轮基线及正/反向 3.5 s 均 3/11 超时/断言，1.5 s 为 2/11 超时但 3/11 echo 缺交；C 55 转 0/0，9/9 echo 52.773–76.067 ms 补交。双屏/撤屏未上机；B 只作隔离对照，未上机。待本人确认是否进入审阅/上游材料，未外发。

| 构建 | 仅有的变量 | 用来回答什么 |
|---|---|---|
| A | 上游原版 | 干净 main 能否复现？旧在役件的 3/11 不代替这一步。 |
| B | 只加 !353 的直接 commit | 提前推进 serial 有什么效果与风险？不作投递候选。 |
| C | 保留原有 resize 和协议 ack，将 B 新增的直接提交换成 `gtk_widget_queue_draw (GTK_WIDGET (self))` | 让 GTK 决定提交时机，能否补交而不抢交？这是待测假设，不先加尺寸猜测、定时器或新状态机。 |

三个判据，正负结果均需落盘：

1. **能补交吗？** 同一基线只改一个变量：保留协议 ack，改为请求 GTK 重绘。按 surface 和 serial 追踪末 ack 后的首个 commit、是否有新 attach、事务何时结束；不能只看有无 `configured` 信号或 GTK 窗口大小。
2. **会抢交吗？** 重放 #1050 / #1171 的跨整数 scale、旋转和跨屏，核对每个 commit 生效时的 buffer 与 scale，以及遮罩是否早于新画面撤下。测完整重绘的成本；[Stevia !349](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/349) 专门减少输入指示器引发的全表面重画。
3. **帧不来怎么办？** 区分可见、完全离屏、隐藏销毁和重新映射。[Stevia !324](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/324) 已为 GTK3 缺帧回调加动画兜底；[Phoc !831](https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/831) 提议向离屏层发送 frame-done。这是独立的调度风险，不是本次可见键盘超时的既定原因。

### 6.2 GTK4：只在有变化时验证

- [ ] **P3 条件待办** · 任务 `t-20261229-7ca443`。复用[上游观察表](../../../upstream/versions/upstream-watch.tsv#L10)的 `gtk-gtk4-shell-api`，不加定时轮询。以 !10010 v0.4 `4718cff0` 为基线；角色接口或相关实现有实质变动、维护者明确征测，或 [Stevia !278](https://gitlab.gnome.org/World/Phosh/stevia/-/merge_requests/278) 开始接入角色时再评估。无变化不启动，不把普通 CI 变化当成介入理由。

先比对 §5 的首帧限制、重复 configure、ack 后帧末兜底、隐藏清理。接口趋稳且 demo 可运行后，再规划用真实 Phoc 验证“无新内容也能提交、正常绘制不重复提交、隐藏后不访问旧 surface”。不重基 !1563，不替 !278 做平行移植，不另设 API 或接管他人的 Draft 和 CI。只有收到征测或握有新的、可独立复现的故障时才考虑反馈。

### 6.3 对外门槛

只有 A 可重复复现、C 的协议追踪显示补交有效、无新增断连或明显性能退化，且说明未覆盖场景后，才准备给本人审阅的**现有 !353** 最小更新：小补丁、复现序列、前后 trace 摘要、跨 scale 结果、一次针对 Guido 的简短回应。若成本低且稳定，可附回归测试。不另开重复 MR/issue；不复现、C 无效、证据不足或代价过高时，只留本地记录，不连续投递替代猜测。

**本轮不回帖、不改远端。** 任何对外更新仍需本人二次核对、披露 AI 辅助并通过发送门禁；[署名事项](../../reports/outbound-20261229-D.md)由本人在下次实质更新时分别核对提交和正文，代理不得代签。
