<!-- U4 — issue 评论草案（World/Phosh/phoc #293）。**未发送**。
     状态：BLOCKED —— <<<...>>> 是必须替换成实测值的硬占位符。
     #293 自 2023-12-11 起 2 条 note、2 年半无动作 ⇒ 先问定性再给数据，别写成「请支持分数缩放」。 -->

Target: https://gitlab.gnome.org/World/Phosh/phoc/-/issues/293
Type: comment with reproduction data + one scope question
Length budget: <= 10 lines of substance

---

Body (draft, placeholders must be filled):

One more data point in case it helps, from a display where the scale is not
chosen by hand: Lenovo Legion Y700 Gen4, 1904x3040, `scaling-factor` 0
(automatic, actual scale <<<S>>>), phoc 0.46.0-1 / wlroots 0.18.2-3.

Measured during a linear touch drag injected with a fixed trajectory
(<<<M>>> px over <<<T>>> ms): the dragged surface advances in steps of
<<<step_px>>> output px (<<<step_px / S>>> logical px), and the steps are
<<<constant / speed dependent>>>. Pointer motion over a GTK3 client on the same
output behaves <<<same / differently>>>.

Scope question, so we know what to record on our side: is this considered a
design choice (integer output pixels in the transform) or a defect worth
chasing? If it's by design, feel free to close this as wontfix — we'd then just
document it as a known limitation for this panel.

Assisted-by: pi coding agent (LLM)

---

## 硬占位符清单（未替换 = 不发）

| 占位符 | 需要什么 |
|---|---|
| `<<<S>>>` | 实际缩放值（`wlr-randr` 现查） |
| `<<<M>>> / <<<T>>> / <<<step_px>>>` | 注入轨迹参数 + 量到的台阶（B1 或 B2） |
| `<<<constant / speed dependent>>>` | 台阶是否随速度变化（判 by-design vs 可修） |
| `<<<same / differently>>>` | GTK 客户端是否同样被量化（B2） |

## 检查

- [ ] 不要求「支持分数缩放」这类大命题；只问定性
- [ ] 不提本机产品诉求
- [ ] 不冒充复现了 #293 的原始报告（那是别人的设备/环境），只说「另一块面板上的数据」
- [ ] 若最终没做测量 ⇒ 整条作废（README §6 门结论：优先级最低）
