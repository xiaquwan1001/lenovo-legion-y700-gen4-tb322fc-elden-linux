/* Mock only: two consecutive public closes, then reopen. No firmware requests. */
#include <stdio.h>
#include "libssc.h"
#include "libssc-sensor-magnetometer.h"

static guint samples;
static void report(GObject *client, guint id, guint64 h, guint64 l, GArray *bytes, gpointer ctx)
{
    (void)client; (void)h; (void)l; (void)bytes; (void)ctx;
    if (id == 1025 || id == 769) samples++;
}

/* Count deliveries to a consumer, independently of raw SSCClient reports. */
static gboolean delivered(GSignalInvocationHint *hint, guint n, const GValue *args, gpointer data)
{
    (void)hint; (void)n; (void)args;
    (*(guint *)data)++;
    return TRUE;
}

static void watch(void)
{
    gint64 until = g_get_monotonic_time() + 350000;
    while (g_get_monotonic_time() < until) {
        g_main_context_iteration(NULL, FALSE);
        g_usleep(1000);
    }
}

#define SELECT(name) \
    if (g_str_equal(argv[1], #name)) { \
        sensor = G_OBJECT(ssc_sensor_##name##_new_sync(NULL, &error)); \
        open_sensor = name##_open; close_sensor = name##_close; \
    }
#define WRAPPERS(name) \
    static gboolean name##_open(gpointer s, GError **e) { return ssc_sensor_##name##_open_sync(s, NULL, e); } \
    static gboolean name##_close(gpointer s, GError **e) { return ssc_sensor_##name##_close_sync(s, NULL, e); }
WRAPPERS(accelerometer)
WRAPPERS(light)
WRAPPERS(magnetometer)
WRAPPERS(compass)
WRAPPERS(proximity)

int main(int argc, char **argv)
{
    if (argc != 3) return 2;
    setvbuf(stdout, NULL, _IONBF, 0);
    g_autoptr(GError) error = NULL;
    g_autoptr(GObject) sensor = NULL;
    g_autoptr(GObject) client = NULL;
    gboolean (*open_sensor)(gpointer, GError **) = NULL;
    gboolean (*close_sensor)(gpointer, GError **) = NULL;
    SELECT(accelerometer)
    SELECT(light)
    SELECT(magnetometer)
    SELECT(compass)
    SELECT(proximity)
    g_assert_no_error(error);
    g_assert_nonnull(sensor);
    g_object_get(sensor, SSC_SENSOR_CLIENT, &client, NULL);
    guint public = 0;
    g_signal_connect(client, "report", G_CALLBACK(report), NULL);
    guint signal = g_signal_lookup("measurement", G_OBJECT_TYPE(sensor));
    gulong hook = g_signal_add_emission_hook(signal, 0, delivered, &public, NULL);
    g_assert_true(open_sensor(sensor, &error));
    watch();
    g_assert_cmpuint(samples, >, 0);
    g_assert_cmpuint(public, >, 0);
    gboolean fail = g_str_equal(argv[2], "reject");
    gboolean ok = close_sensor(sensor, &error);
    g_print("FIRST ok=%d error=%s\n", ok, error ? error->message : "none");
    if (fail) {
        g_assert_false(ok);
        g_assert_error(error, g_quark_from_static_string("ssc-client"), 2);
        g_assert_cmpstr(error->message, ==, "SSC disable request failed: response 7");
        g_clear_error(&error);
    } else {
        g_assert_true(ok);
        g_assert_no_error(error);
    }
    /* Drain any already scheduled idle callbacks before measuring. */
    watch();
    samples = public = 0;
    watch();
    g_print("BETWEEN raw=%u public=%u\n", samples, public);
    if (fail) g_assert_cmpuint(samples, >, 0);
    else g_assert_cmpuint(samples, ==, 0);
    g_assert_cmpuint(public, ==, 0);
    g_assert_true(close_sensor(sensor, &error));
    g_assert_no_error(error);
    g_print("SECOND ok=1\n");
    watch();
    samples = 0;
    watch();
    g_assert_cmpuint(samples, ==, 0);
    g_assert_true(open_sensor(sensor, &error));
    watch();
    g_assert_cmpuint(samples, >, 0);
    g_assert_true(close_sensor(sensor, &error));
    g_assert_no_error(error);
    g_signal_remove_emission_hook(signal, hook);
    g_assert_cmpuint(public, >, 0);
    g_print("REOPEN raw=%u public=%u close=1\n", samples, public);
    return 0;
}
