Would you accept a separate MR to report skipped SSC tests as `SKIP` rather than `OK` in Meson, without changing which tests run or how the mock starts?

In the [libssc job on master](https://gitlab.freedesktop.org/hadess/iio-sensor-proxy/-/jobs/120424393), Meson reports all 26 tests as passing, but the verbose output for each of the four SSC tests says `Ran 0 tests` and `OK (skipped=1)`.

Assisted-by: pi coding agent (LLM)
