[The libssc job](https://gitlab.freedesktop.org/xuqianhui/iio-sensor-proxy/-/jobs/120405005) installs the generated mock, then runs the missing `./ssc-server` from `libssc/mocking`. The [earlier job for !415](https://gitlab.freedesktop.org/janbrummer/iio-sensor-proxy/-/jobs/113146744) shows the same error. I reproduced 23/25 on both this MR and its unchanged parent: compass and light timed out in `start_daemon()`, before any Claim or Release.

On trixie with QRTR available, both revisions passed 25/25 in each run using:

```sh
/usr/local/libexec/installed-tests/libssc/ssc-server 'meson dist -C _build && meson test --verbose -C _build'
```

The job also reports `QRTR bus unavailable`. In a separate network namespace the mock exited 77. In a slower VM with its own QRTR bus, both revisions hit the startup race tracked in !415; applying !415 locally gave 25/25 in both runs on each revision. I’ve kept both changes out of this MR. Is there a runner with AF_QIPCRTR available?

Assisted-by: pi coding agent (LLM)
