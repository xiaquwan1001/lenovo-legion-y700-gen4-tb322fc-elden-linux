Update after building a prototype, in case it changes the trade-off.

Image side: five files added to `vendor.raw.img` (sensors HAL, its init `.rc`, a VINTF fragment, plus `libfmq.so` / `liblog.so`, which the current image does not carry), nothing changed or removed. The HAL is built from `hardware/interfaces/sensors/aidl/default` with the AIDL generated statically, so it does not need the interface `.so` from the system image.

Data path: getting it working did not require a broker change. A runtime directory that `cell.json` already supports (`android_runtime_directories`) carries a host socket into the cell; the HAL reads the sensor list and samples from a small host process fed by `iio-sensor-proxy` (accelerometer, ambient light, proximity) and by libssc for raw accelerometer axes. Cell values match the host values at the same instant, around 5 Hz.

Readings with it deployed: `dumpsys sensorservice` lists three hardware sensors (accelerometer, light, proximity) and samples flow; with the host process stopped the list is empty and no samples arrive, while `devInitCheck` stays 0 in both cases. `devInitCheck : -19` turns out to only mean "no service registered", and not registering hangs boot in `AServiceManager_waitForService()`, so "not registered" is not a usable failure mode for a HAL that depends on a broker.

I also narrowed the compatibility file to the three sensor features the host can back; compass and gyroscope have no data source here.

So my question above is narrower than I framed it: the endpoint still looks like the right way to carry list and samples, and it is what I would send first, but a HAL can reach the host without it. Either order works for me — endpoint patch as offered, or the HAL build if you would rather have that in the image.

Note: I did this with AI assistance; the readings are mine and reproducible.
