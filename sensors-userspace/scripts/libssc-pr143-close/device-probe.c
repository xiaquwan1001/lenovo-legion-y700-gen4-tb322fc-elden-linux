/* Test-only observer linked to the PR's original libssc object files. */
#include <stdio.h>
#include "libssc-client-private.h"
#include "libssc-sensor-accelerometer.h"

static const char *phase = "init";
static guint n_samples, n_errors;
static gint64 start;
static guint64 high, low;

static gint64 elapsed(void) { return g_get_monotonic_time() - start; }

/* Observe (do not replace) the real Control result and optional SSC response. */
QmiMessageSscControlOutput *__real_qmi_client_ssc_control_finish(QmiClientSsc *, GAsyncResult *, GError **);
QmiMessageSscControlOutput *__wrap_qmi_client_ssc_control_finish(QmiClientSsc *c, GAsyncResult *r, GError **e)
{
    QmiMessageSscControlOutput *out = __real_qmi_client_ssc_control_finish(c, r, e);
    guint32 response = 0;
    gboolean present = out && qmi_message_ssc_control_output_get_response(out, &response, NULL);
    g_print("OBS us=%" G_GINT64_FORMAT " phase=%s result=%s response=", elapsed(), phase,
            !out ? "none" : qmi_message_ssc_control_output_get_result(out, NULL) ? "success" : "failure");
    if (present) g_print("%u\n", response);
    else g_print("absent\n");
    return out;
}

static void report(SSCClient *client, guint id, guint64 h, guint64 l, GArray *bytes, gpointer data)
{
    (void)client;
    (void)data;
    if (id == SSC_MSG_REPORT_MEASUREMENT && h == high && l == low) n_samples++;
    if (id == SSC_MSG_EVENT_ERROR) {
        n_errors++;
        g_print("EVENT us=%" G_GINT64_FORMAT " phase=%s id=130 target=%d samples=%u bytes=",
                elapsed(), phase, h == high && l == low, n_samples);
        for (guint i = 0; i < bytes->len; i++) g_print("%02x", g_array_index(bytes, guint8, i));
        g_print("\n");
    }
}

static void watch(guint ms)
{
    gint64 end = elapsed() + ms * 1000;
    while (elapsed() < end) {
        g_main_context_iteration(NULL, FALSE);
        g_usleep(1000);
    }
    g_print("WINDOW us=%" G_GINT64_FORMAT " phase=%s samples=%u errors=%u\n",
            elapsed(), phase, n_samples, n_errors);
}

static void begin(const char *name)
{
    phase = name;
    n_samples = n_errors = 0;
    g_print("BEGIN %s us=%" G_GINT64_FORMAT "\n", phase, elapsed());
}

static void ready(GObject *object, GAsyncResult *r, gpointer data)
{
    g_autoptr(GError) error = NULL;
    gboolean ok = ssc_client_send_finish(SSC_CLIENT(object), r, &error);
    g_print("SEND phase=%s ok=%d error=%s\n", phase, ok, error ? error->message : "none");
    *(gboolean *)data = TRUE;
}

static void extra(SSCClient *c, const char *name, guint id, guint64 h, guint64 l, GArray *payload, guint ms)
{
    gboolean done = FALSE;
    begin(name);
    ssc_client_send(c, h, l, id, payload, NULL, ready, &done);
    while (!done) g_main_context_iteration(NULL, TRUE); /* external timeout */
    watch(ms);
}

int main(int argc, char **argv)
{
    const char *mode = argc == 2 ? argv[1] : "normal";
    gboolean idle = g_str_equal(mode, "idle");
    gboolean invalid = g_str_equal(mode, "extra514");
    gboolean control = g_str_equal(mode, "control");
    gboolean payload = g_str_equal(mode, "payload");
    if (argc > 2 || !(idle || invalid || control || payload || g_str_equal(mode, "normal"))) return 2;
    setvbuf(stdout, NULL, _IONBF, 0);
    start = g_get_monotonic_time();
    qmi_utils_set_traces_enabled(TRUE);
    g_autoptr(GError) error = NULL;
    g_autoptr(SSCSensorAccelerometer) sensor = ssc_sensor_accelerometer_new_sync(NULL, &error);
    if (!sensor) { g_printerr("NEW_FAILED %s\n", error ? error->message : "unknown"); return 3; }
    g_autoptr(SSCClient) client = NULL;
    g_object_get(sensor, SSC_SENSOR_CLIENT, &client, SSC_SENSOR_UID_HIGH, &high, SSC_SENSOR_UID_LOW, &low, NULL);
    gulong signal_id = g_signal_connect(client, "report", G_CALLBACK(report), NULL);
    if (!idle) {
        begin("open");
        if (!ssc_sensor_accelerometer_open_sync(sensor, NULL, &error)) {
            g_printerr("OPEN_FAILED %s\n", error ? error->message : "unknown");
            return 4;
        }
        watch(500);
    }
    if (control) { begin("control"); watch(3000); }
    if (invalid) extra(client, "extra514", SSC_MSG_REQUEST_ENABLE_REPORT_ON_CHANGE, high, low, NULL, 3000);
    if (payload) {
        g_autoptr(GArray) bytes = g_array_new(FALSE, FALSE, 1);
        guint8 value = 0x7b;
        g_array_append_val(bytes, value);
        extra(client, "payload", SSC_MSG_REQUEST_DISABLE_REPORT, high, low, bytes, 1500);
    }
    begin("close");
    gint64 before = elapsed();
    gboolean ok = ssc_sensor_accelerometer_close_sync(sensor, NULL, &error);
    g_print("RETURN ok=%d error=%s\n", ok, error ? error->message : "none");
    g_print("DURATION close_us=%" G_GINT64_FORMAT "\n", elapsed() - before);
    watch(1500);
    if (control) extra(client, "repeat", SSC_MSG_REQUEST_DISABLE_REPORT, high, low, NULL, 1500);
    if (idle) extra(client, "unknown-uid", SSC_MSG_REQUEST_DISABLE_REPORT, 0xdeadbeef, 0xdeadbeef, NULL, 1500);
    g_signal_handler_disconnect(client, signal_id);
    return 0; /* the return and trace, not exit(0), record the API result */
}
