In iio-sensor-proxy 3.9 the accelerometer rate is fixed per driver: both the poll and buffer drivers read on a 700 ms userspace timer (`src/drv-iio-poll-accel.c:90`, `src/drv-iio-buffer-accel.c:142`), and the buffer path also raises kernel `sampling_frequency` to at least 10 Hz (`src/iio-buffer-utils.c:653-657`). SSC accel has no timer: each libssc report is forwarded as it arrives (`src/drv-ssc-accel.c:52-71`), with the sensor opened at `src/drv-ssc-accel.c:116`.

A global coalescing/rate-limit point would give one place to throttle or configure this; on our side the use case is a shell that only wants accelerometer rotation updates (also discussed in #378). Would you keep 700 ms as the global default, and make it a configurable interval instead of a per-driver constant?

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
