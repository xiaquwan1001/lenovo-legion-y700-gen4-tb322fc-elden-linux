# MR description draft — NOT SENT (local only)

Title (GitLab `Draft:` prefix per upstream README; RFC stage):
- Primary (experimental/xx_): `Draft: experimental: add xx-navigation-intent-v1 protocol`
- Alternative (staging/wp_): `Draft: staging: add navigation-intent-v1 protocol`

Hard-line budget used by `upstream-pr-etiquette`: ≤1200 chars / ≤30 lines for
the MR body. Current body: 1165 chars / 24 lines. Labels requested (template
auto-label block in `.gitlab/merge_request_templates/New protocol.md`):
`~"New Protocol" ~"In 30 day discussion period" ~"Needs acks" ~"Needs
implementations" ~"Needs review"`.

---

A compositor that recognises a back/forward request has no protocol-level
place to deliver it: core Wayland lets it claim a touch stream
(wl_touch.cancel), but the only shell-side action left is closing the view.
A hardware back key or mouse back button has no navigation meaning in any
protocol either, and only the client knows whether "back" does anything.

Two messages only:

  xx_navigation_intent_manager_v1.get_navigation_intent(wl_surface)
      -> xx_navigation_intent_v1
  xx_navigation_intent_v1.set_availability(direction, availability)  C->S
  xx_navigation_intent_v1.intent(direction)                          S->C

direction = {back, forward}, availability = {unavailable, available},
default unavailable. intent goes to the surface the input arrived on; the
object is per wl_surface, no shell dependency.

Out of scope: gesture recognition, thresholds, timing, whether a sequence
is claimed, and the fallback action; no distance, progress or serial.

Status: RFC. One compositor prototype exists, a minimal client is in
progress. Feedback on per-surface availability and naming is welcome.

Written with an LLM coding agent, reviewed by the author.
