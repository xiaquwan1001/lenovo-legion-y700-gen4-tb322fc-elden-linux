Draft: rotation-manager: add a sensor-suggest mode

Add `PHOSH_ROTATION_MANAGER_MODE_SENSOR_SUGGEST`: the accelerometer stays
claimed, orientation changes become a read-only `suggested-transform`
(300 ms hold, 5 s expiry) and a corner button applies it. Quick settings
cycles off/sensor/sensor-suggest; `orientation-lock` keeps meaning "never
rotate". Claim/Release handle delayed replies and stale callbacks; sensor
updates feed suggestions.

`suggestion-inhibited` lets shell policy (landscape fullscreen toplevels,
not locked/overview) release the sensor and clear the suggestion, mode
unchanged. Commits: claim/release, sensor-suggest, rotate button, shell
inhibit.

Tests: build 1026/1026, rotation-suggestion 20/20, rotate-button-geometry
10/10. On-device (TB322FC): fixture F0-F8 passes (timing, directions,
uinput tap, inhibit boundaries, jitter, clean journal, restore 9/9);
rework script 7/7. Sensor orientation came from a SensorProxy stand-in;
the physical accelerometer path (HIL) and manual rotation are untested.
Lock-screen default (note 2975580) open.
Closes #1165
Signed-off-by: Qianhui Xu <xiaqinghuan@mail.ustc.edu.cn>
Assisted-by: pi coding agent (LLM) — reviewed by the author.
