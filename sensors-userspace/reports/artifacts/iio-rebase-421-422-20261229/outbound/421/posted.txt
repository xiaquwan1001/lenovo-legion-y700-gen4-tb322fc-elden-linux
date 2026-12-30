Rebased onto master without changing the patch. Both jobs in the [MR pipeline](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/pipelines/1833287) passed. The [libssc job](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/jobs/120449396) skipped all four SSC tests because QRTR was unavailable. On Debian Forky with QRTR, I also ran the same job locally: compass and light passed, while accel and proximity kept their existing skips.

I reran the D-Bus regression for #442 on both revisions. Releasing the last client before the first reading still left Claim waiting for 25 s on master. With this patch it returned org.freedesktop.DBus.Error.Failed in 1.14 ms.

Assisted-by: pi coding agent (LLM)
