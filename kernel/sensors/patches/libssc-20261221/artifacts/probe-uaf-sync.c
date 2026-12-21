/* Probe: mimic libssc 0.4.4 sensor_open_ready() error path where the task's
 * completion callback propagates and frees @error synchronously, then the
 * caller logs error->message after g_task_return_error(). */
#include <gio/gio.h>
#include <stdio.h>

static void
child_cb (GObject *src, GAsyncResult *res, gpointer data)
{
	GError *e = NULL;
	gboolean ok = g_task_propagate_boolean (G_TASK (res), &e);

	if (!ok && e != NULL)
		g_error_free (e);	/* what light_open_ready()'s g_autoptr does */
}

static gboolean
trigger (gpointer data)
{
	GTask *task = data;
	GError *error = NULL;

	g_set_error (&error, G_IO_ERROR, G_IO_ERROR_FAILED, "Sensor enable request failed");
	g_task_return_error (task, error);
	g_clear_object (&task);
	/* unpatched libssc 0.4.4 does this after g_task_return_error(): */
	printf ("after g_task_return_error: %s\n", error->message);
	return G_SOURCE_REMOVE;
}

int
main (void)
{
	GTask *task = g_task_new (NULL, NULL, child_cb, NULL);

	g_timeout_add (10, trigger, task);
	while (g_main_context_iteration (g_main_context_default (), TRUE))
		;
	return 0;
}
