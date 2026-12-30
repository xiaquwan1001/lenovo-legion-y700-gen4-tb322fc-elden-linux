/* probe-orient.c — 只读 SSC 探针（2026-12-29）
 *
 * 按 data_type 走 libssc 的 SUID 发现 + GET_ATTRIBUTES：
 *   - 只发 SSC_MSG_REQUEST_SUID(enable_updates=false) 与 GET_ATTRIBUTES；
 *   - 不 open()、不发 513/514（enable/disable），不改服务/配置；
 *   - data_type="" 时 patched libssc 打印所有 SUIDRESP，由外部 timeout 结束（rc=124 正常）。
 * 退出码：0=发现并取到属性；2=未发现/不可用；1=其他错误；64=用法。
 */
#include <glib.h>
#include <gio/gio.h>
#include "libssc-sensor.h"

typedef struct {
	GMainLoop *loop;
	gint rc;
	const gchar *requested;
} ProbeCtx;

static gchar *
fmt_prop (GObject *obj, const gchar *name)
{
	GValue v = G_VALUE_INIT;
	g_object_get_property (obj, name, &v);
	gchar *s;
	if (G_VALUE_HOLDS_STRING (&v))
		s = g_strdup (g_value_get_string (&v) ? g_value_get_string (&v) : "(null)");
	else if (G_VALUE_HOLDS_FLOAT (&v))
		s = g_strdup_printf ("%g", (double) g_value_get_float (&v));
	else if (G_VALUE_HOLDS_DOUBLE (&v))
		s = g_strdup_printf ("%g", g_value_get_double (&v));
	else if (G_VALUE_HOLDS_INT64 (&v))
		s = g_strdup_printf ("%" G_GINT64_FORMAT, g_value_get_int64 (&v));
	else if (G_VALUE_HOLDS_UINT64 (&v))
		s = g_strdup_printf ("%" G_GUINT64_FORMAT, g_value_get_uint64 (&v));
	else if (G_VALUE_HOLDS_INT (&v))
		s = g_strdup_printf ("%d", g_value_get_int (&v));
	else if (G_VALUE_HOLDS_BOOLEAN (&v))
		s = g_strdup (g_value_get_boolean (&v) ? "true" : "false");
	else
		s = g_strdup ("(unset)");
	g_value_unset (&v);
	return s;
}

static void
ready_cb (GObject *source, GAsyncResult *res, gpointer user_data)
{
	ProbeCtx *ctx = user_data;
	GError *err = NULL;
	(void) source;
	SSCSensor *s = ssc_sensor_new_finish (res, &err);

	if (s == NULL) {
		g_printerr ("PROBE data_type=%s result=unavailable error=%s\n",
			    ctx->requested[0] ? ctx->requested : "(all)",
			    err ? err->message : "unknown");
		g_clear_error (&err);
		ctx->rc = 2;
		g_main_loop_quit (ctx->loop);
		return;
	}
	gchar *name = fmt_prop (G_OBJECT (s), SSC_SENSOR_NAME);
	gchar *vendor = fmt_prop (G_OBJECT (s), SSC_SENSOR_VENDOR);
	gchar *dtype = fmt_prop (G_OBJECT (s), SSC_SENSOR_DATA_TYPE);
	gchar *stype = fmt_prop (G_OBJECT (s), SSC_SENSOR_STREAM_TYPE);
	gchar *srate = fmt_prop (G_OBJECT (s), SSC_SENSOR_SAMPLE_RATE);
	gchar *avail = fmt_prop (G_OBJECT (s), SSC_SENSOR_AVAILABLE);
	gchar *ulo = fmt_prop (G_OBJECT (s), SSC_SENSOR_UID_LOW);
	gchar *uhi = fmt_prop (G_OBJECT (s), SSC_SENSOR_UID_HIGH);
	g_printerr ("PROBE data_type=%s result=found name=%s vendor=%s reported-data-type=%s "
		    "stream-type=%s sample-rate=%s available=%s uid-high=%s uid-low=%s\n",
		    ctx->requested[0] ? ctx->requested : "(all)", name, vendor, dtype,
		    stype, srate, avail, uhi, ulo);
	g_free (name); g_free (vendor); g_free (dtype); g_free (stype);
	g_free (srate); g_free (avail); g_free (ulo); g_free (uhi);
	g_object_unref (s);
	ctx->rc = 0;
	g_main_loop_quit (ctx->loop);
}

int
main (int argc, char **argv)
{
	if (argc != 2) {
		g_printerr ("usage: probe-orient <data_type>   (empty string = enumerate all data types)\n");
		return 64;
	}
	ProbeCtx ctx = { g_main_loop_new (NULL, FALSE), 1, argv[1] };
	g_printerr ("PROBE_START requested_data_type=%s mode=%s\n",
		    ctx.requested[0] ? ctx.requested : "(all)",
		    ctx.requested[0] ? "lookup+get_attributes" : "wildcard-enumerate");
	ssc_sensor_new (g_strdup (ctx.requested), NULL, ready_cb, &ctx);
	g_main_loop_run (ctx.loop);
	g_main_loop_unref (ctx.loop);
	return ctx.rc;
}
