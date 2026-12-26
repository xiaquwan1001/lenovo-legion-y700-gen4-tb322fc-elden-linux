Adds `PhocGestureEdgeSwipe`: a horizontal single-finger swipe starting within
`edge-width` (default 16 layout px) of the left or right edge claims the touch
sequence and cancels it, then runs the "close" keybinding action on the focused
view. See the commit message for the threshold and the finger reset.

Kept as a draft: as noted in #125 there is no shared "back" in Wayland yet, so
a compositor-side gesture cannot mean anything consistent. The open questions
(what carries a navigation intent — an xdg-shell request, an injected keysym
such as `XF86Back`, or nothing; and whether the compositor or the toolkit acts
on it) belong in #125, not here. This branch only shows that the touch side
works: the client does not see the motion events after the edge swipe.

Compiled on x86_64 and aarch64. On a Lenovo Legion Y700 Gen4 the swipe closes
the topmost window and Firefox no longer scrolls while it is in progress.

Assisted-by: pi coding agent (LLM)
