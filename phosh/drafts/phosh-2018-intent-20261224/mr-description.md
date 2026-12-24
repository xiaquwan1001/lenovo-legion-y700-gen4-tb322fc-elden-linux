With automatic rotation on, the screen follows the accelerometer. With it off,
the screen stays as it is, and a rotated device can only be turned back through
quick settings. Android shows a rotate button in that case; this does the same.

The rotation manager gains `PHOSH_ROTATION_MANAGER_MODE_SENSOR_SUGGEST`: an
AccelerometerOrientation change that persists for ~300 ms becomes a read-only
"suggested-transform" (NORMAL = none; an untouched suggestion expires after
5 s) and a layer surface shows a button in that corner; tapping applies it.

Whether the sensor is claimed and the button may show is driven by the
`suggestion-inhibited` property (default FALSE), a shell policy input. In
sensor-suggest mode setting it releases the sensor and clears the suggestion
without changing the mode; the button follows the same state instead of
duplicating shell checks, so shell policy can later suppress suggestions
(e.g. a landscape-only fullscreen app). `orientation-lock` still means "never
rotate"; quick settings cycles off -> sensor -> sensor-suggest.

Claim/Release are serialized with a weak reference and the last desired state,
so a state change while a Claim reply is pending still releases and stale
callbacks are ignored. No cached orientation is consumed before a claim
completes (iio-sensor-proxy replies to Claim after the first reading).
Tests: build [993/993], 2/2 pass; lifecycle, placement, and mode/lock/blank/
inhibited hint states.

Closes #1165

Assisted-by: pi coding agent (LLM) — written by me, reviewed by my coding agent
(pi) for API/pattern mistakes; I can explain every change.
