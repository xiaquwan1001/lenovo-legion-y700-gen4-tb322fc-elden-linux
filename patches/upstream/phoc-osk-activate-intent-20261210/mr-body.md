Title: input-method: Activate on tap, not on touch down

Hiding the OSK does not change keyboard focus, so a client that keeps focus
never re-sends `enable` and the keyboard cannot be brought back by tapping the
text field. Sending `activate` on every touch down where text input is enabled
restores that path but pops up the keyboard on every drag-to-scroll: a scroll
gesture and a tap share the same touch-down event.

Record the touch-down position and time; activate only when the touch ends
within PHOC_TAP_MAX_DISTANCE logical pixels and PHOC_TAP_MAX_DURATION_MS.
A pointer press activates immediately - a mouse click is unambiguous, a touch
down is not.

The compositor cannot defer this to the client: `zwp_input_method_v2` carries
no visibility state, `deactivate` is not sent when the input method hides
itself, and `zwp_text_input_v3.show_input_panel` is a hint whose repeated
calls are ignored for a client that still holds focus.

Rejected alternative: a protocol event (hide_input_panel notification from IM
to client) would be cleaner but is missing from text-input-v3 today; it needs
a wayland-protocols change and coordinated client updates (GTK, Qt), so it
cannot close this in one patch.

To test: focus an entry, dismiss the keyboard, drag three screens - the
keyboard stays hidden; tap the entry - it shows again. 10 logical px is well
below a deliberate scroll; 400 ms is below a long press.

Assisted-by: AI language model for initial draft; all technical claims verified by hand.
