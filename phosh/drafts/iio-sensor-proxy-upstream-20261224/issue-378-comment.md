Data points from iio-sensor-proxy 3.9 for the polling-frequency/one-shot part of this issue, from a phone shell that only needs rotation suggestions:

- The IIO poll and buffer accelerometer drivers read on a fixed 700 ms timer (`src/drv-iio-poll-accel.c:90`, `src/drv-iio-buffer-accel.c:142`), while `iio_fixup_sampling_frequency()` clamps a kernel `sampling_frequency` below 10 Hz up to a supported value of at least 10 Hz (`src/iio-buffer-utils.c:653-657`).
- With SSC sensors, `ClaimAccelerometer()` only connects libssc's `measurement` signal and opens the sensor (`src/drv-ssc-accel.c:113-116`); the report stream type and rate come from the firmware sensor attributes, so a client cannot ask for a lower rate or for on-change.
- The first Claim is only replied to after the first reading arrives (`src/iio-sensor-proxy.c:529-536`), but that value carries no age/freshness, and if the sensor stays quiet the reply waits; the reporter in #432 describes that same stall.

Could this issue also cover an optional per-sensor sampling interval (including a low-power/0 Hz mode) alongside the one-shot read? A configurable interval or on-change request would let rotation-only clients trade update latency for power instead of the fixed 700 ms / >=10 Hz rates.

Assisted-by: pi coding agent (LLM); reviewed and edited by the author.
