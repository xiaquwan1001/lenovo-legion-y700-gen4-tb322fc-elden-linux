Firmware data points measured on device for the sampling-interval request (iio-sensor-proxy 3.9, Debian arm64 phone, libssc 0.4.4-2.1):
- icm4x6xa accelerometer attributes are fixed at `stream-type: continuous`, `sample-rate: 25.000000 Hz`.
- Requesting 5 Hz or 1 Hz continuous (alone, iio-sensor-proxy and relay stopped) still reports ~25 Hz and the configuration response still says 25.000000 Hz.
- Requesting 100 Hz continuous reports ~99.68 Hz (n=404, 10.03 ms average), while the response still prints 25.000000 Hz.
- Requesting `stream-type: on-change` produces an unhandled SSC message 130 (payload 08 03; once 08 02), no configuration update, no measurements, and open_sync hangs until timeout.
So this firmware does not accept a lower continuous rate and accel on-change is not usable; the API gap in #378 remains on the client side.

Assisted-by: pi coding agent (LLM) — reviewed and edited by the author.
