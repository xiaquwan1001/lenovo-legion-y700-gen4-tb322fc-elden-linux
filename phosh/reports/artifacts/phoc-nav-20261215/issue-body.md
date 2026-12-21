Following up on #125 and the draft !829.

As you noted, "back" is not something Wayland exposes today, so the compositor-side
gesture cannot mean anything consistent until the protocol/toolkit layer is sorted
out. I started that discussion in wayland-protocols:

https://gitlab.freedesktop.org/wayland/wayland-protocols/-/work_items/343

Summary so far: the gesture itself and its thresholds stay compositor policy; the
protocol would carry a back/forward intent plus a per-window availability state so
the compositor knows whether back is meaningful before consuming the swipe. The
open questions are the exact object scope (per-surface vs per-toplevel), and whether
toolkits actually want to consume such an event — I have not had toolkit feedback yet.

How does this relate to phoc? I have the touch-gesture side working in !829 (edge
swipe claims the touch sequence so the client stops scrolling, then sends a clean
cancel). Once there is a protocol shape, the phoc side would be a small consumer of
it rather than a private "close the focused view" action.

Is this direction worth tracking here, and would a phoc-side prototype/consumer be
welcome once the wayland-protocols discussion converges? Or is there an existing
effort/protocol you would rather see used for this?

Prepared with AI assistance (pi coding agent); reviewed and edited by me.
