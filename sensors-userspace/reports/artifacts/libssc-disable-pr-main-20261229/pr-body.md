A successful QMI result can still carry a nonzero SSC response status (TLV 0x11). For disable requests, return a GError with that status instead of reporting success. A missing or zero status still succeeds, and QMI errors take precedence.

The mock tests cover a missing status, 0, 1 and 7. On the tested baseline (61d3f467), `close_sync()` wrongly succeeds for 1 and 7; with the change it returns an `ssc-client` error containing the value.

Testing: the mock suite passes on x86_64 (19/19) and emulated ARM64 (19/19), and 20/20 combined with #143; the new tests also pass under ASan/UBSan. On a Lenovo Y700 (SM8750), 60/60 real disable replies returned QMI success with status 0, so nonzero statuses were only exercised in the mock and in-process simulation.

Follow-up to [the discussion in #143](https://codeberg.org/DylanVanAssche/libssc/pulls/143#issuecomment-30889577).

Assisted-by: pi coding agent (LLM)
