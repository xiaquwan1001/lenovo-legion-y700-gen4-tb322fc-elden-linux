In iio-sensor-proxy master, when the last client releases a sensor before its first measurement, client_release() (src/iio-sensor-proxy.c:426) stops polling but leaves the pending Claim() invocation in sensor_startup_dbus_invocations_delayed[]. That reply then waits for another Claim() or the 25 s D-Bus timeout. On a Lenovo Y700 with the SSC accelerometer, 3 of 20 Claims timed out at +25.002/+25.001/+25.444 s (#442).

Drain that sensor's delayed batch in client_release() and return org.freedesktop.DBus.Error.Failed ("Sensor released while waiting for it to start up") before driver_set_polling(FALSE). This settles the batch before a synchronous stop can dispatch a new Claim().

Non-last releases, other sensor types, discovery and hotplug paths are unchanged. #441 and !415 are untouched.

Host regression on master (ca0d5b08) with the real iio-sensor-proxy.c in a harness: 8/8 scenarios pass on both sides. Baseline reproduces the 25 s timeout (25000.61 ms); patched rejects stale Claims in 1.10-3.78 ms.

Fixes #442
Assisted-by: pi coding agent (LLM)
