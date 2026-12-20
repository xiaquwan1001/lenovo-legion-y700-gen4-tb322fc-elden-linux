<!-- U3 — MR 评论草案（World/Phosh/phoc !828）。**未发送**。
     状态：BLOCKED —— 正文里 <<<...>>> 是必须替换成实测数据的硬占位符；
     任一占位符没被替换，这条评论就**不许发**（无声明的「我们也跳」= 噪音）。
     口径：维护者 2026-11-28 的要求 —— 短、无长文、能贴一条实测就贴一条。 -->

Target: https://gitlab.gnome.org/World/Phosh/phoc/-/merge_requests/828
(also relevant: https://gitlab.gnome.org/World/Phosh/phoc/-/issues/374)
Type: comment with reproduction data (NOT a competing MR)
Length budget: <= 12 lines of substance

---

Body (draft, placeholders must be filled):

Tested this on a different display/scale combination, in case it widens the
evidence: Lenovo Legion Y700 Gen4, 1904x3040 touch panel, `scaling-factor` 0,
phoc 0.46.0-1 / wlroots 0.18.2-3, phosh 0.46.0-3+deb13u1.

Acceptance offset measured as <<<jump_px = N px at scale <<<S>>>, drag started
<<<M>>> px from the bottom edge>>>: without the compensation the surface offset at
acceptance equals the finger travel accumulated during the acceptance window
(<<<X>>> px, `CAPTURE_THRESHOLD_MS` 150 in `src/gesture-swipe.c`); with this MR it
is <<<Y>>> px. Method: <<<hold-swipe injected with a fixed trajectory (uinput) +
minimal layer-shell client using zphoc_draggable_layer_surface_v1, sampling
surface offset vs. finger offset; or WAYLAND_DEBUG on the shell's layer surface>>>.

Subjectively: <<<not noticeable / slight / clearly visible>>> on this panel.

Not asking for anything here — just data, since the high-DPI + automatic-scaling
combination does not seem to be covered by the current testing surface
(cf. #293).

Assisted-by: pi coding agent (LLM)

---

## 硬占位符清单（未替换 = 不发）

| 占位符 | 需要什么 | 来源 |
|---|---|---|
| `<<<jump_px / X / Y / S / M>>>` | 数值 + 缩放 | 设备窗 B1/B2 任一条（README §5-B） |
| `<<<方法论一句>>>` | 具体跑了哪条路径 | 同上（B1 或 B2，写明哪条） |
| `<<<主观档>>>` | 人目视一句 | README §5-C |

## 其它检查

- [ ] 不写「我们也要这个功能」「我们的用户抱怨」这类本机立场
- [ ] 不提供与本 MR 竞争的补丁
- [ ] 引 #293 时只作为「缩放维度未被覆盖」的旁证，不宣称复现了 #293
- [ ] 若我们最终没有做测量 ⇒ 这条评论**整体作废**（README §6 门结论：建议不进投递队列）
