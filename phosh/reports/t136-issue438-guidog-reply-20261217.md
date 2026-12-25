# T136 · phoc#438 Guido 回复解读与下一步（2026-12-17）

> 来源：`World/Phosh/phoc#438` note 2968452（guidog，2026-12-16T18:07:39Z）；
> 链接 `World/Phosh/phosh!1986`（已关闭）。
> 2026-12-17 更新：已按回复完成本地备料（`patches-userland/phoc-upstream-draft-20261217/`，5 枚，chroot 构建 PASS）并回帖 #438（note **2968796**，2026-12-17T02:40:32Z，回读 `body.strip()` 与本地草稿相等，仅末尾换行被平台去掉）。

## §0 一页结论

1. **落点获确认**：Guido 明确「Phoc is the right place for smoother transitions between modes」。
2. **但当前 4 枚 draft 序列不能原样提 MR**，需处理回复里的 4 点：
   - 不止旋转，还要处理 mode change（或显式区分 rotation / mode change）；
   - 大概率要 **per-output layout transaction**（现为全局单例）；
   - **不要硬编码动画时长**（现为 `ROTATION_ANIM_MS 350.0` 常量）；
   - GTK3 phosh 新 buffer 慢（引 phosh!1986），动画若额外拉长等待会像回归，"you can try"。
3. **链接 phosh!1986 = 不可复用的可行性论据**：该 MR 已由 guidog 关闭（2026-11-05），因 GTK3 不能安全地立即提交 top-panel 尺寸（错尺寸 buffer 风险），等 GTK4；实测旋转中位 1.510 s → 1.235 s（Moto G10）。即上游短期无法缩短约 1.2–1.5 s 等待。
4. **建议顺序**：先回帖对齐（per-output 事务单独 prep MR + 区分 mode/transform + 去硬编码时长 + 附设备延迟测量），再重排补丁序列并补测量，最后开 Draft MR。

## §1 Guido 回复原文（note 2968452）

> Note that for that you not only need to handle rotation but also mode changes (or distinguish between the two). You also likely need to split the transactions per output.
>
> Phoc is the right place for smoother transitions between modes, we shouldn't code an animation length. I also think it will likely not be feasible as GTK3 phosh is too slow to give you new buffers (see https://gitlab.gnome.org/World/Phosh/phosh/-/merge_requests/1986) so dragging this on longer than it already is will likely look like a regression but you can try.

## §2 链接 phosh!1986 读数

- 标题：`shell: Commit top-panel size changes immediately`；作者 michaelmcallister；**closed**（2026-11-05T10:12:49Z，closed_by guidog），未合入。
- 描述：Moto G10、Phosh 0.57.0，12 次旋转，中位 1.510 s → 1.235 s，方差变小；但黑屏等待仍约 1.2 s。
- 评审（guidog）：立即 commit 可能提交尺寸错误的 buffer，GTK3 原本用 `gtk_queue_draw()` 避免此问题；要求改 `gtk_queue_draw()` 试。
- 作者复测：`gtk_widget_queue_draw (GTK_WIDGET (priv->top_panel))` **没有改善**，同意关闭；等 GTK4。
- 判读：Guido 引用它说明 **GTK3 phosh 侧新 buffer 慢且短期不可解**，因此 phoc 动画不能做成“事务结束后再固定延长几百毫秒”的体感回归。

## §3 对照当前草稿的缺口

| Guido 点 | 当前状态 | 缺口 |
|---|---|---|
| 处理 mode change 或区分 | freeze 触发于 `MODE\|SCALE\|TRANSFORM`；动画入口只看 `pending.transform != wlr_output->transform` | mode/scale 会冻结但无过渡；需显式分类与策略 |
| per-output transactions | `layout-transaction.{c,h}` 为全局单例 `phoc_layout_transaction_get_default()`，所有 output 共用计数器/超时/generation | 需改 per-output 实例（涉及 `layer-surface.c`、`output.c`、`layout-transaction.*`），宜独立 prep MR |
| 不硬编码动画时长 | `#define ROTATION_ANIM_MS 350.0`、`ROTATION_ANIM_ZOOM 0.06` | 复用 phoc 现有 `PhocTimedAnimation` / shield 动画机制（`PHOC_ANIM_DURATION_SHIELD_MS=250`）或 GSettings；并回帖确认期望 |
| 延迟回归 | 未测 transform→新 buffer/事务结束耗时；未 A/B 总旋转时长 | 需设备测量 + A/B（freeze-only vs animation），超过阈值可跳过/缩短，不额外拉长 |

## §3.1 已完成备料（2026-12-17）

- 目录：`patches-userland/phoc-upstream-draft-20261217/series/`（5 枚，基座 main `51808950fc`）：
  1. `layout-transaction: Track layout transactions per output`（新增 prep，per-output 事务）；
  2. 既有 prep：不等永不 ack 的 configure（改成 per-output）；
  3. 既有 prep：folded drag margin；
  4. 既有 feature：freeze 旧帧替黑 shield；
  5. `output: Add output transition animation`（区分 transform/mode/scale 三类变化并都支持过渡，旧帧按新尺寸 fit/1:1；新增 gschema `output-transition-duration` 默认 250 ms、0 关闭，去硬编码 350 ms；零原生 GL/readback）。
- 构建：`elden-chroot-build /tmp/phoc-r120 --name t136-upstream-prep-r120 …` → **RESULT: PASS**（712 targets）。
- 已回帖 #438（note 2968796）说明四点改动与延迟测量计划；下一步 = 开 per-output 事务 prep Draft MR + 设备侧延迟测量。
- **2026-12-17 追补**：prep Draft MR **!838** 已开（fork `layout-transaction-per-output`，sha `f356af96…`，2 commits 对应序列 0001+0002）；链接 https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/838 。SENT 账 = `out/t136-mr-prep-20261217/SENT.md`。
- **专项调研（子代理）**：`reports/t136-gtk3-gtk4-buffer-latency-20261217.md`（!1986 已关/GTK3 错尺寸 buffer/GTK4 仍未落/延迟数字）已完成。

## §4 下一步建议

1. **回帖 #438**（草稿见 `patches-userland/phoc-upstream-draft-20261216/reply-to-438.md`，本轮未发）：确认落点与四点计划，问清“不硬编码时长”期望的配置/默认口径，并说明会附设备测量。
2. **拆补丁序列**（建议 5–6 枚）：
   - 新增 prep：per-output layout transaction；
   - 既有 prep：不等永不 ack 的 configure（0002）；
   - 既有 prep：folded drag surface 跟新 folded margin（0003，可独立 MR）；
   - 既有 feature：freeze 旧帧替黑 shield（0001）；
   - 重做 feature：rotation transition（区分 mode/transform、去硬编码时长、延迟兜底）。
3. **设备测量**（人工/上机窗）：`wlr-randr --transform` 到 layout transaction 结束耗时分布；freeze-only vs 动画 A/B 总时长与目视。
4. **再开 Draft MR**：先 prep MR，animation 等测量与口径确认后再投。
