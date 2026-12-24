With automatic rotation, the screen follows the accelerometer; with it off a rotated device can only be reset from quick settings. Android shows a rotate button; this does the same.
Add `PHOSH_ROTATION_MANAGER_MODE_SENSOR_SUGGEST`: an orientation change persisting ~300 ms becomes a read-only `suggested-transform` (NORMAL = none, 5 s expiry) and a corner button applies it. Quick settings cycles off/sensor/sensor-suggest; `orientation-lock` still means never rotate.
Claim/Release use a weak ref and last desired state: changes during a pending Claim still Release, stale callbacks are ignored, no cached orientation before claim.
`suggestion-inhibited` (default FALSE) is a shell policy input: in sensor-suggest mode it releases the sensor and clears suggestion without changing mode; Shell sets it for an activated fullscreen toplevel on a landscape monitor when not locked/overview.
Tests: build 993/993, rotation 2/2; full meson 46/50 (4 env failures on baseline). On device P0/P1 PASS: landscape fullscreen app sets inhibited=1 and releases claim; closing restores.
Closes #1165
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Assisted-by: pi coding agent (LLM) — reviewed by author.
