# MR description — NOT SENT (local only)
Title: Draft: experimental: add xx-navigation-intent-v1 protocol (alt: staging)
Labels: New Protocol; 30d discussion; acks/impls/review
---

No protocol-level way to deliver a back/forward request exists: core Wayland only lets a compositor claim the touch stream (wl_touch.cancel). A back key or mouse back button has no navigation meaning; only the client knows if "back" does anything.

Two messages:

  xx_navigation_intent_manager_v1.get_navigation_intent(wl_surface) -> xx_navigation_intent_v1
  xx_navigation_intent_v1.set_availability(direction, availability)  C->S
  xx_navigation_intent_v1.intent(direction)  S->C

direction={back,forward}, availability={unavailable,available}, default unavailable; per-surface; intent goes to the input surface; no shell dependency.

Related: !229 (wm-gestures) = C->S decoration gestures, no availability; !526 (ext_input_trigger) = global actions/triggers, no per-window availability.

Out of scope: gesture recognition, thresholds, timing, claiming, fallback; no distance/progress/serial.

Status: RFC. One compositor prototype, a minimal client WIP.

Written with an LLM coding agent, reviewed by the author.
