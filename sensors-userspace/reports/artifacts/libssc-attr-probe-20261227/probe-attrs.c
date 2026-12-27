/* Temporary read-only probe: discover accelerometer + GET_ATTRIBUTES only.
 * Calls ssc_sensor_accelerometer_new_sync() which stops after the attribute
 * response (no open/enable), prints the parsed properties, then exits. */
#include <glib.h>
#include <gio/gio.h>
#include "libssc-sensor-accelerometer.h"

int
main (void)
{
	GError *err = NULL;
	SSCSensorAccelerometer *acc = ssc_sensor_accelerometer_new_sync (NULL, &err);

	if (acc == NULL) {
		g_printerr ("PROBE new_sync failed: %s\n", err ? err->message : "unknown");
		return 1;
	}

	gchar *name = NULL, *vendor = NULL, *dtype = NULL, *stype = NULL, *srate = NULL, *avail = NULL;
	g_object_get (acc,
		      SSC_SENSOR_NAME, &name, SSC_SENSOR_VENDOR, &vendor,
		      SSC_SENSOR_DATA_TYPE, &dtype, SSC_SENSOR_STREAM_TYPE, &stype,
		      SSC_SENSOR_SAMPLE_RATE, &srate, SSC_SENSOR_AVAILABLE, &avail, NULL);
	g_print ("PROBE name=%s vendor=%s data-type=%s stream-type=%s sample-rate=%s available=%s\n",
		 name ? name : "(null)", vendor ? vendor : "(null)", dtype ? dtype : "(null)",
		 stype ? stype : "(null)", srate ? srate : "(null)", avail ? avail : "(null)");
	g_object_unref (acc);
	return 0;
}
