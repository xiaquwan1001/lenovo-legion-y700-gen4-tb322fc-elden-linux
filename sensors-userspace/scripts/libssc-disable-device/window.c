/* Public API A/B. Keep the SSCClient observer separate from the sensor's listener. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdio.h>
#include <libqmi-glib.h>
#include "libssc.h"
#include "libssc-sensor-magnetometer.h"

static guint64 high, low;
static guint samples, errors;
static gint64 last;
#define NOW g_get_monotonic_time()

static void report(GObject *client, guint id, guint64 h, guint64 l, GArray *bytes, gpointer unused)
{
    (void)client;
    (void)unused;
    if (id == 1025 && h == high && l == low) {
        samples++;
        last = NOW;
    }
    if (id == 130) {
        errors++;
        g_print("EVENT us=%" G_GINT64_FORMAT " target=%d bytes=", NOW, h == high && l == low);
        for (guint i = 0; i < bytes->len; i++) g_print("%02x", g_array_index(bytes, guint8, i));
        g_print("\n");
    }
}

static void watch(guint ms)
{
    gint64 end = NOW + ms * 1000;
    while (NOW < end) {
        g_main_context_iteration(NULL, FALSE);
        g_usleep(1000);
    }
}

#ifdef TEST_FAULT
/* Separate executable only: don't change the reply, request, or any shared library.
 * Only substitute the getter's local value after a genuine present zero. */
static guint n_get, inject;
gboolean __real_qmi_message_ssc_control_output_get_response(QmiMessageSscControlOutput *, guint32 *, GError **);
gboolean __wrap_qmi_message_ssc_control_output_get_response(QmiMessageSscControlOutput *out, guint32 *value, GError **error)
{
    gboolean present = __real_qmi_message_ssc_control_output_get_response(out, value, error);
    if (present && value && !*value && inject) {
        g_print("LOCAL raw=0 substitute=%u\n", inject);
        *value = inject;
        n_get++;
    }
    return present;
}
#endif

/* Use typed wrappers rather than casting incompatible function pointers. */
typedef struct {
    const char *name;
    gpointer (*create)(GError **);
    gboolean (*open)(gpointer, GError **);
    gboolean (*close)(gpointer, GError **);
} Ops;
#define DEFINE(name) \
    static gpointer name##_new(GError **e) { return ssc_sensor_##name##_new_sync(NULL, e); } \
    static gboolean name##_open(gpointer s, GError **e) { return ssc_sensor_##name##_open_sync(s, NULL, e); } \
    static gboolean name##_close(gpointer s, GError **e) { return ssc_sensor_##name##_close_sync(s, NULL, e); }
DEFINE(accelerometer)
DEFINE(light)
DEFINE(magnetometer)
DEFINE(compass)
#define OPS(name) { #name, name##_new, name##_open, name##_close }
static const Ops sensors[] = { OPS(accelerometer), OPS(light), OPS(magnetometer), OPS(compass) };

int main(int argc, char **argv)
{
    const Ops *ops = NULL;
    if (argc != 3) return 2;
    for (guint i = 0; i < G_N_ELEMENTS(sensors); i++)
        if (g_str_equal(argv[1], sensors[i].name)) ops = &sensors[i];
    if (!ops) return 2;
    gboolean cycles = g_str_equal(argv[2], "cycles");
    gboolean hold = g_str_equal(argv[2], "hold");
    if (!(cycles || hold || g_str_equal(argv[2], "once"))) return 2;
    setvbuf(stdout, NULL, _IONBF, 0);
    Dl_info info;
    if (!dladdr(ssc_sensor_accelerometer_new_sync, &info)) return 3;
    g_print("START sensor=%s mode=%s lib=%s\n", ops->name, argv[2], info.dli_fname);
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
    for (int i = 1; i <= (cycles ? 3 : 1); i++) {
        samples = errors = 0;
        last = 0;
        g_print("BEGIN cycle=%d us=%" G_GINT64_FORMAT "\n", i, NOW);
        if (!ops->open(sensor, &error) || error) {
            g_printerr("OPEN_FAILED %s\n", error ? error->message : "unknown");
            return 5;
        }
        g_print("OPEN us=%" G_GINT64_FORMAT "\n", NOW);
        watch(hold ? 2200 : 500);
        g_print("LIVE samples=%u last=%" G_GINT64_FORMAT " errors=%u\n", samples, last, errors);
        samples = errors = 0;
#ifdef TEST_FAULT
        inject = (i % 2) ? 1 : 7;
#endif
        gint64 start = NOW;
        g_print("CLOSE us=%" G_GINT64_FORMAT "\n", start);
        gboolean ok = ops->close(sensor, &error);
        gint64 end = NOW;
        g_print("RETURN us=%" G_GINT64_FORMAT " ok=%d domain=%s code=%d error=%s\n", end, ok,
                error ? g_quark_to_string(error->domain) : "-", error ? error->code : 0,
                error ? error->message : "none");
#ifdef TEST_FAULT
        g_autofree gchar *msg = g_strdup_printf("SSC disable request failed: response %u", inject);
        if (ok || n_get != (guint)i || !g_error_matches(error, g_quark_from_static_string("ssc-client"), 2) ||
            !g_str_equal(error->message, msg)) return 6;
        inject = 0;
#endif
        guint in_flight = samples;
        samples = 0;
        watch(500);
        g_print("END us=%" G_GINT64_FORMAT " inflight=%u post=%u errors=%u\n", NOW, in_flight, samples, errors);
        g_clear_error(&error);
#ifndef TEST_FAULT
        if (!ok) break;
#endif
    }
    g_signal_handler_disconnect(client, handler);
    return 0;
}
