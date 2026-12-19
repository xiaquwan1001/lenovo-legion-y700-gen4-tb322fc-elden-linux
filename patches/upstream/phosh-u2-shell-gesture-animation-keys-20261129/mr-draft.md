<!-- U2 — issue 正文草案（World/Phosh/phosh）。**未发送**。
     目标：特性请求，不是 MR。语气按 archive/20261219-reports-old/phosh-replies-20261128.md 的维护者口径：
     短、无设计长文、能贴一条实测就贴一条、末尾 AI 披露。
     发之前必须确认 §6 门结论里那条：用户 2026-11-28 已裁决「保持默认即可」⇒ 是否仍要发需放行。 -->

Title: Make the home drag threshold and animation durations configurable

Body:

Hi, this is a feature request, not a bug report.

Phosh has no knob for any gesture or animation parameter, unlike `osk-unfold-delay`,
which is exactly the shape I'd propose. On 0.46 (and still on `main` as far as I
can tell) these are compile-time constants:

- `src/home.c:31` `#define PHOSH_HOME_DRAG_THRESHOLD 0.3` — how far you must drag
  up from the home bar before it unfolds; used at `src/home.c:730`.
- `src/home.c` `PHOSH_HOME_BAR_HEIGHT` (`src/home.h:16`, 15 px) — the handle area.
- `src/revealer.c:194` `self->transition_duration = 400;`
- `src/app-grid.c:783` `hdy_deck_set_transition_duration (…, 200);`

The only gate is `org.gnome.desktop.interface enable-animations`
(`src/animation.c:223`), i.e. all-or-nothing.

What I'd like to discuss:

1. `mobi.phosh.shell` key `home-drag-threshold` (double, default 0.3) replacing the
   constant at `src/home.c:31`, in the same shape as `osk-unfold-delay`
   (`data/mobi.phosh.shell.gschema.xml`, double, documented range in the
   description).
2. `mobi.phosh.shell` key `animation-speed` (double multiplier, default 1.0)
   applied to the 400 ms / 200 ms durations above. This is separate from #1198
   (that one is about the fades not obeying `enable-animations` at all); a
   multiplier would let people slow things down or speed them up without turning
   everything off.

Phoc side would be a separate change and a separate key (`PHOC_ANIM_DURATION_WINDOW_FADE`
in `src/view.c`, `CAPTURE_THRESHOLD_MS` in `src/gesture-swipe.c`) — I'm not asking
for that here, just noting the parameter set is currently split across the two
projects.

On the device I checked (`Lenovo Legion Y700 Gen4`, 1904x3040, phosh 0.46.0-3+deb13u1,
phoc 0.46.0-1, `enable-animations` true), the drag threshold works out to ~912 px,
which is a long drag for one-handed use — but that's a preference, hence the request
for a key rather than a different default. Defaults would stay exactly as they are;
`meson test` screenshot comparison should show no diff.

If this is out of scope I'm happy to hear it — I mainly want to know whether the
"no configuration knobs" stance is deliberate, so we stop re-litigating it on our
side.

Assisted-by: pi coding agent (LLM)

---

## 发前自检（投递前逐条打勾）

- [ ] 用户/父代理放行（本机动机已被 2026-11-28 裁决关闭，见 README §6 门结论）
- [ ] 引用 #1198 的差异说清（obey-or-not vs 倍率），避免被并单
- [ ] `main` 上真实的 `src/home.c` 行号复核（本稿行号来自 0.46.0 tarball；报告记 main 为 `:37`）
- [ ] 不写「我们需要」「我们的产品」这类本机立场，只留可复核事实
- [ ] 不承诺代码（这是 issue；若维护者要，再开 MR，代码量 < 50 行）
