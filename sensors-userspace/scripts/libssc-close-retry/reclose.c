/* Device A/B probe: one public sensor object per process, open -> close ->
 * close -> open -> close with no reopen between the two closes. Observe the
 * SSCClient report stream and the public measurement signal, so a raw packet
 * alone does not count as a usable reopen. No mock server runs on the tablet. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdio.h>
#include <libqmi-glib.h>
#include "libssc.h"
#include "libssc-sensor-magnetometer.h"

#define NOW g_get_monotonic_time()
static guint64 high, low;
static guint raw, delivered, events;

static void report(GObject *client, guint id, guint64 h, guint64 l, GArray *bytes, gpointer ctx)
{
    (void)client; (void)bytes; (void)ctx;
    if (id == 1025 && h == high && l == low) raw++;
    if (id == 130) {
        events++;
        g_print("EVENT id=130 target=%d\n", h == high && l == low);
    }
}

/* Emission hook is attached to this signal id for the whole process; only one
 * sensor object exists here, so count every emission without reading args
 * (light emits a float, compass a double, accelerometer three doubles). */
static gboolean measurement(GSignalInvocationHint *hint, guint n, const GValue *args, gpointer data)
{
    (void)hint; (void)args; (void)data;
    if (n) delivered++;
    return TRUE;
}

static void watch(guint ms)
{
    gint64 end = NOW + ms * 1000;
    while (NOW < end) {
        g_main_context_iteration(NULL, FALSE);
        g_usleep(1000);
    }
}

#define OPS(name) \
    static gpointer name##_new(GError **e) { return ssc_sensor_##name##_new_sync(NULL, e); } \
    static gboolean name##_open(gpointer s, GError **e) { return ssc_sensor_##name##_open_sync(s, NULL, e); } \
    static gboolean name##_close(gpointer s, GError **e) { return ssc_sensor_##name##_close_sync(s, NULL, e); }
OPS(accelerometer)
OPS(light)
OPS(magnetometer)
OPS(compass)
#define ENTRY(name) { #name, name##_new, name##_open, name##_close }
static const struct Ops {
    const char *name;
    gpointer (*create)(GError **);
    gboolean (*open)(gpointer, GError **);
    gboolean (*close)(gpointer, GError **);
} sensors[] = { ENTRY(accelerometer), ENTRY(light), ENTRY(magnetometer), ENTRY(compass) };

int main(int argc, char **argv)
{
    const struct Ops *ops = NULL;
    if (argc != 2) return 2;
    for (guint i = 0; i < G_N_ELEMENTS(sensors); i++)
        if (g_str_equal(argv[1], sensors[i].name)) ops = &sensors[i];
    if (!ops) return 2;
    setvbuf(stdout, NULL, _IONBF, 0);
    Dl_info info;
    if (!dladdr(ssc_sensor_accelerometer_new_sync, &info)) return 3;
    g_print("START sensor=%s lib=%s glib=%u.%u.%u\n", ops->name, info.dli_fname,
            glib_major_version, glib_minor_version, glib_micro_version);
    qmi_utils_set_traces_enabled(TRUE);
    g_autoptr(GError) error = NULL;
    g_autoptr(GObject) sensor = ops->create(&error);
    if (!sensor || error) {
        g_printerr("NEW_FAILED %s\n", error ? error->message : "unknown");
        return 4;
    }
    g_autoptr(GObject) client = NULL;
    g_autofree gchar *type = NULL;
    g_object_get(sensor, SSC_SENSOR_CLIENT, &client, SSC_SENSOR_DATA_TYPE, &type,
                 SSC_SENSOR_UID_HIGH, &high, SSC_SENSOR_UID_LOW, &low, NULL);
    g_print("TARGET type=%s h=%" G_GUINT64_FORMAT " l=%" G_GUINT64_FORMAT "\n", type, high, low);
    gulong handler = g_signal_connect(client, "report", G_CALLBACK(report), NULL);
    guint signal = g_signal_lookup("measurement", G_OBJECT_TYPE(sensor));
    gulong hook = g_signal_add_emission_hook(signal, 0, measurement, sensor, NULL);
    int rc = 0;
    for (int cycle = 1; cycle <= 2; cycle++) {
        g_print("BEGIN cycle=%d us=%" G_GINT64_FORMAT "\n", cycle, NOW);
        if (!ops->open(sensor, &error) || error) {
            g_printerr("OPEN_FAILED %s\n", error ? error->message : "unknown");
            rc = 5;
            break;
        }
        raw = delivered = 0;
        g_print("OPEN us=%" G_GINT64_FORMAT "\n", NOW);
        watch(600);
        g_print("LIVE raw=%u public=%u\n", raw, delivered);
        if (!raw || !delivered) rc = 6;
        /* No delay, open, context iteration or client recreation between these calls. */
        for (int i = 1; i <= (cycle == 1 ? 2 : 1); i++) {
            g_print("CLOSE n=%d us=%" G_GINT64_FORMAT "\n", i, NOW);
            gboolean ok = ops->close(sensor, &error);
            g_print("RETURN us=%" G_GINT64_FORMAT " ok=%d error=%s\n", NOW, ok,
                    error ? error->message : "none");
            if (!ok || error) rc = 7;
            g_clear_error(&error);
        }
        watch(150); /* drain already queued idle emissions before checking quiet */
        raw = delivered = 0;
        g_print("DRAIN us=%" G_GINT64_FORMAT "\n", NOW);
        watch(350);
        g_print("END us=%" G_GINT64_FORMAT " raw=%u public=%u events=%u\n", NOW, raw, delivered, events);
        if (raw || delivered || events) rc = 8;
    }
    g_signal_remove_emission_hook(signal, hook);
    g_signal_handler_disconnect(client, handler);
    return rc;
}
