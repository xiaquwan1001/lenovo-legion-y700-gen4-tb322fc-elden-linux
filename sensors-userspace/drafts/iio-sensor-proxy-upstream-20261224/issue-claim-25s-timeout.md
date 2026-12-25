In iio-sensor-proxy 3.9 a ClaimAccelerometer can stay unanswered for the full GLib 25 s D-Bus timeout when ReleaseAccelerometer arrives before the first measurement.

Details: name_acquired_handler() calls driver_open(), then appends the Claim invocation to sensor_startup_dbus_invocations_delayed[type] (src/iio-sensor-proxy.c:529-536). If Release arrives in the same main-loop turn, client_release() only calls driver_set_polling(FALSE) (src/iio-sensor-proxy.c:418-431) and does not drain that array; the SSC driver clears its measurement handler before close (src/drv-ssc-accel.c:120-129), so the stored invocation is never answered. A later first measurement can steal and answer it via maybe_notify_sensor_startup_finished() (src/iio-sensor-proxy.c:828-846).

Observed on device (Debian arm64 phone, iio-sensor-proxy 3.9-1, SSC accel): 3 of 20 Claims failed at +25.002/+25.001/+25.444 s and 4 late callbacks were discarded as stale; a standalone repro with no other accel client showed 3 pending invocations answered together on a later claim. This path was added with the delayed startup reply in da8bee3 (3.6); it is not #437/#441.

Suggestion: drain and reply pending startup invocations on path=0 in client_release(), or complete them when the last client leaves. I have not sent a patch.

Assisted-by: pi coding agent (LLM); edits checked by author.
