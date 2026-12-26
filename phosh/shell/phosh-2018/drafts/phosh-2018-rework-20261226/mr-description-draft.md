Draft: rotation-manager: add a sensor-suggest mode

Add `PHOSH_ROTATION_MANAGER_MODE_SENSOR_SUGGEST`: the accelerometer stays
claimed, orientation changes become a read-only `suggested-transform`
(300 ms hold, 5 s expiry) and a corner button applies it. Quick settings
cycles off/sensor/sensor-suggest; `orientation-lock` keeps meaning "never
rotate". Claim/Release handle delayed replies and stale callbacks.

`suggestion-inhibited` lets shell policy (landscape fullscreen toplevels,
not locked/overview) release the sensor and clear the suggestion, mode
unchanged. Four commits: claim/release, sensor-suggest + helper, rotate
button, shell inhibit.

Tests: build 1025/1025, rotation-suggestion 20/20, rotate-button-geometry
10/10. On-device (this head, TB322FC, kernel 7.4.0-rc6): 7/7 checks pass,
journalctl free of warnings (hold/expire, accept, inhibit+release, one
phosh). Sensor input was injected via gdb and the button fired through its
clicked handler, so physical rotation and real touch are untested.
Lock-screen default (note 2975580) still open.
Closes #1165
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Assisted-by: pi coding agent (LLM) — reviewed by the author.
