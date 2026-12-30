The libssc job still starts `./ssc-server &` in `libssc/mocking`, but libssc now [generates it from a template](https://codeberg.org/DylanVanAssche/libssc/commit/14f8f25621616814912a504b51bda16fbb74dea6). The shell continues after the background command fails. See the [!415 job](https://gitlab.freedesktop.org/janbrummer/iio-sensor-proxy/-/jobs/113146744) and the [!421 job](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/jobs/120405005).

Run both Meson commands under the installed mock instead. This starts the server before the tests and propagates its exit status. A runner without AF_QIPCRTR will now stop at the mock (exit 77) rather than timing out in the two SSC tests.

On Debian trixie with QRTR and [libssc main](https://codeberg.org/DylanVanAssche/libssc/commit/cbc717593c6f7b8c3c1c8cf7530803e750ed3e65), `meson dist` and `meson test` each reported 25/25 on master with this change, both with and without !415. The startup race remains separate.

Assisted-by: pi coding agent (LLM)
