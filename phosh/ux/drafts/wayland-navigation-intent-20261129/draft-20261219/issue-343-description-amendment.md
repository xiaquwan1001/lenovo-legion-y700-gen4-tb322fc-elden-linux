# #343 description amendment draft — NOT SENT (local only)

Purpose: the pending replacement text from
`reports/wayland-343-reconcile-toolkit-plan-20261219.md` §1.6 (fixes I1
toplevel → surface, I2 event vocabulary), checked against the final XML
(`navigation-intent-v1.xml` = `xdg-nav-v2.xml`, sha256 `be305b06…80ef60b`,
same wording in the `xx_` copy).

## 1. What §1.6 said (verbatim quote from the reconcile report)

> 若将来要改 #343 描述（对应 I1/I2），只改这一段（替换现描述第 2 段）：

```text
The shape Guido proposed on 2026-12-03 is what I would like to specify: an intent event,
`back` or `forward`, delivered to the surface the input was delivered to, plus a per-surface
availability telling the compositor whether that action would do anything. Gesture recognition
is not part of this proposal; whether a toolkit handles the touches itself, or a compositor
claims the edge and emits the event, stays policy.

If availability reports `back` as unavailable, a compositor may use that swipe for something
else, such as closing the view. Thresholds, timing, and whether a sequence is claimed at all
are also compositor policy; the protocol fixes only the event and the state. A view that spans
several surfaces reports the same availability on each of them; what a compositor does when
they disagree is unspecified.
```

## 2. Inconsistencies found between §1.6 and the final XML / current issue text

| # | Issue | Evidence | Fix applied below |
|---|---|---|---|
| A1 | §1.6 says "替换现描述第 2 段", but its block has **3 paragraphs**: revised para 2 + **current para 3 verbatim** + new cross-surface paragraph. Replacing only paragraph 2 with the whole block would duplicate the "If availability reports…" paragraph. | current description (read 2026-12-19, `GET /api/v4/projects/2891/issues/343`, 3 paragraphs, 1159 chars / 178 words); §1.6 block = 824 chars / 134 words | Apply as: replace para 2 with block para 1, keep current para 3 unchanged, append block para 3 as new para 4 (= replace all 3 paragraphs with the 4-paragraph text in §3). |
| A2 | §1.6 block has "reports the same availability **on each of them**" (indicative); XML has "**should** report the same availability **for all of them**". XML is RFC 2119-conformant (`should` is a keyword). | `navigation-intent-v1.xml` `set_availability` description: "A client whose view spans several surfaces should report the same availability for all of them; what a compositor does with objects that disagree is unspecified." | Aligned para 4 to the XML wording (`should report … for all of them`). |
| A3 | §1.6 block has "what a compositor does **when they disagree**"; XML says "what a compositor does **with objects that disagree**". | same XML sentence | Aligned to XML wording. |
| A4 | §1.6 block / current para 3 says "a compositor may use **that swipe** for something else"; XML says "may use **the input** for its own purpose" and the top description says neither message is a gesture ("an edge swipe, a hardware back key, a mouse back button … equally valid triggers"). "swipe" narrows the trigger set in a paragraph that talks about policy. | XML top description + `set_availability` description | Left as the existing published sentence in §3 (it is the text already online and §1.6 explicitly keeps it); optional alignment noted: "may use that input for something else". Not required for consistency with the XML, just narrower wording. |
| A5 | §1.6 text names no interface/namespace (`wp_` vs `xx_` undecided). | XML interface names `wp_navigation_intent_*` / derived `xx_navigation_intent_*` | No change: keeping the description namespace-neutral is correct while the prefix is open. |

Everything else in §1.6 matches the XML:
- "an intent event, `back` or `forward`" ↔ `<event name="intent">` with `enum direction { back, forward }` (fixes I2; no `navigate(action)` left).
- "delivered to the surface the input was delivered to" ↔ `wp_navigation_intent_v1` description ("the surface the input was delivered to, whether that surface is a toplevel, a popup or an input-method surface").
- "a per-surface availability telling the compositor whether that action would do anything" ↔ `<request name="set_availability">` + `enum availability { unavailable, available }` (fixes I1: no "toplevel" in the XML at all).
- "If availability reports `back` as unavailable, a compositor may use that swipe for something else, such as closing the view" ↔ "Until this request has been sent for a direction, the compositor must assume that direction is unavailable, and may use the input for its own purpose instead of sending an intent."
- "Gesture recognition is not part of this proposal … stays policy" / "Thresholds, timing, and whether a sequence is claimed at all are also compositor policy" ↔ top description ("Neither of them is a gesture … compositor policy") and `intent` description ("carries no distance, velocity, progress or phase").

## 3. Ready-to-paste text (fixed; 4 paragraphs, 1329 chars / 206 words / 7 lines)

Paragraph 1 is unchanged from the current issue description; paragraph 2 is
the §1.6 revision; paragraph 3 is unchanged; paragraph 4 is the new
cross-surface paragraph with the A2/A3 alignment.

```text
The compositor already has to interpret edge swipes: core Wayland lets it claim a touch stream as a global gesture (`wl_touch.cancel` in [wayland.xml](https://gitlab.freedesktop.org/wayland/wayland/-/blob/main/protocol/wayland.xml)). There is nowhere to send the result. Closing the view is the only shell-side action available, and that is wrong for any client with a history of its own; a hardware back key or a mouse back button has no navigation meaning in any protocol either.

The shape Guido proposed on 2026-12-03 is what I would like to specify: an intent event, `back` or `forward`, delivered to the surface the input was delivered to, plus a per-surface availability telling the compositor whether that action would do anything. Gesture recognition is not part of this proposal; whether a toolkit handles the touches itself, or a compositor claims the edge and emits the event, stays policy.

If availability reports `back` as unavailable, a compositor may use that swipe for something else, such as closing the view. Thresholds, timing, and whether a sequence is claimed at all are also compositor policy; the protocol fixes only the event and the state.

A client whose view spans several surfaces should report the same availability for all of them; what a compositor does with objects that disagree is unspecified.
```

If the author prefers §1.6 verbatim (no A2/A3 alignment), the 4th paragraph
reads instead:

```text
A view that spans several surfaces reports the same availability on each of them; what a compositor does when they disagree is unspecified.
```

Budget check: 1329 chars / 7 lines (issue body hard line in
`upstream-pr-etiquette`: ≤1600 chars / ≤40 lines). Word count rises from 178
to 206 because of the added cross-surface sentence — noted, the 180-word
figure was the 12-03 redescription's self-imposed cap, not an upstream rule.
