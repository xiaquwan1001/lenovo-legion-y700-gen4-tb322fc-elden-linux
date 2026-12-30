/* Local observation only: use libssc's public accelerometer API unmodified. */
#include <stdio.h>
#include <libqmi-glib.h>
#include "libssc-sensor-accelerometer.h"

int main (void)
{
    g_autoptr (GError) err = NULL;
    g_autoptr (SSCSensorAccelerometer) sensor = NULL;
    gint64 started;
    gint64 elapsed;
    const gchar *domain = "none";

    setvbuf (stdout, NULL, _IONBF, 0);
    qmi_utils_set_traces_enabled (TRUE);

    sensor = ssc_sensor_accelerometer_new_sync (NULL, &err);
    if (!sensor || !ssc_sensor_accelerometer_open_sync (sensor, NULL, &err)) {
        g_printerr ("setup failed: %s\n", err ? err->message : "unknown");
        return 1;
    }

    g_print ("BEGIN close\n");
    started = g_get_monotonic_time ();
    gboolean ok = ssc_sensor_accelerometer_close_sync (sensor, NULL, &err);
    elapsed = g_get_monotonic_time () - started;
    if (err)
        domain = g_quark_to_string (err->domain);
    g_print ("RETURN ok=%d domain=%s code=%d elapsed_us=%" G_GINT64_FORMAT " error=%s\n",
             ok, err ? domain : "none", err ? err->code : 0, elapsed,
             err ? err->message : "none");

    /* Observe late indications without adding any wait to close itself. */
    gint64 end = g_get_monotonic_time () + 350000;
    while (g_get_monotonic_time () < end) {
        g_main_context_iteration (NULL, FALSE);
        g_usleep (1000);
    }
    return 0;
}
