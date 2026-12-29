/* Host-only reentrancy harness for iio-sensor-proxy.
 * Derived from the #442 harness (patches/iio-442-20261229/harness), but the
 * fake driver models real SSC sync calls: driver->set_polling() pumps the
 * default GMainContext while "waiting for firmware", so the next Claim()/
 * Release() pipelined on the same main loop turn is dispatched from inside
 * set_polling() and recurses into driver_set_polling() (libssc's
 * ssc_common_wait_sync_context() does exactly this with GMainContext).
 *
 * The daemon is included unchanged; only discovery, the two hardware drivers
 * and the system bus are replaced. Snapshots print:
 *   clients delayed polling readings depth max_depth poll_calls toggles
 * where depth/max_depth are the nesting of the fake driver's set_polling(). */
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <glib-unix.h>

#define main iio_daemon_main_unused
#include "iio-sensor-proxy.c"
#undef main

typedef struct {
	gboolean polling;
	gboolean pump;
	guint readings;
	guint depth;
	guint max_depth;
	guint poll_calls;
	guint toggles;
} TestSensor;

static SensorDevice *
test_open (GUdevDevice *unused)
{
	SensorDevice *device = g_new0 (SensorDevice, 1);
	device->priv = g_new0 (TestSensor, 1);
	device->name = g_strdup ("Controlled sensor");
	return device;
}

static void
test_close (SensorDevice *device)
{
	g_free (device->priv);
	g_free (device);
}

static void
test_poll (SensorDevice *device, gboolean state)
{
	TestSensor *sensor = device->priv;
	guint guard = 0;

	sensor->poll_calls++;
	/* Real SSC driver returns early when the requested state already
	 * matches its measurement handler state (idempotent). */
	if (sensor->polling == state)
		return;

	sensor->toggles++;
	sensor->depth++;
	if (sensor->depth > sensor->max_depth)
		sensor->max_depth = sensor->depth;
	fprintf (stderr, "POLL state=%d depth=%u\n", state ? 1 : 0, sensor->depth);
	sensor->polling = state;

	/* Model ssc_sensor_accelerometer_{open,close}_sync(): the sync wait
	 * pumps the default main context, dispatching any pipelined D-Bus
	 * method call that is ready on this same main loop turn. */
	if (sensor->pump) {
		while (g_main_context_pending (NULL) && guard++ < 64)
			g_main_context_iteration (NULL, FALSE);
	}
	sensor->depth--;
}

static SensorDriver sensors[] = {
	{ .driver_name = "Test accel", .type = DRIVER_TYPE_ACCEL,
	  .open = test_open, .set_polling = test_poll, .close = test_close },
	{ .driver_name = "Test light", .type = DRIVER_TYPE_LIGHT,
	  .open = test_open, .set_polling = test_poll, .close = test_close },
};

/* a/l: snapshot. A/L: emit one reading then snapshot. p/x: pump on/off. */
static gboolean
control (gint fd, GIOCondition condition, gpointer user_data)
{
	SensorData *data = user_data;
	SensorDevice *device;
	TestSensor *sensor;
	DriverType type;
	char op;

	if (read (fd, &op, 1) != 1) {
		g_main_loop_quit (data->loop);
		return G_SOURCE_REMOVE;
	}
	g_assert (strchr ("alALpxwg", op) != NULL);
	if (op == 'w') {
		/* Barrier: block before dispatching D-Bus calls so the client can
		 * queue a whole same-turn pipeline in the default context. */
		char go;

		puts ("BARRIER");
		while (read (fd, &go, 1) == 1 && go != 'g')
			;
		puts ("GO");
		return G_SOURCE_CONTINUE;
	}
	type = (op == 'l' || op == 'L') ? DRIVER_TYPE_LIGHT : DRIVER_TYPE_ACCEL;
	device = data->devices[type];
	sensor = device->priv;
	if (op == 'p')
		sensor->pump = TRUE;
	if (op == 'x')
		sensor->pump = FALSE;
	if (op == 'A' || op == 'L') {
		AccelReadings accel = { .accel_y = 10 };
		LightReadings light = { .level = 100.0, .uses_lux = TRUE };

		g_assert (sensor->polling);
		sensor->readings++;
		set_accel_scale (&accel.scale, 1.0);
		device->callback_func (device, op == 'A' ? (gpointer) &accel : (gpointer) &light, data);
	}
	printf ("%u %u %d %u %u %u %u %u\n", g_hash_table_size (data->clients[type]),
		data->sensor_startup_dbus_invocations_delayed[type]->len,
		sensor->polling, sensor->readings,
		sensor->depth, sensor->max_depth, sensor->poll_calls, sensor->toggles);
	return G_SOURCE_CONTINUE;
}

/* Count actual outgoing replies by destination + request serial. */
static GDBusMessage *
trace_reply (GDBusConnection *connection, GDBusMessage *message,
	     gboolean incoming, gpointer unused)
{
	GDBusMessageType type = g_dbus_message_get_message_type (message);
	if (!incoming && (type == G_DBUS_MESSAGE_TYPE_METHOD_RETURN ||
			  type == G_DBUS_MESSAGE_TYPE_ERROR))
		fprintf (stderr, "REPLY %s %u %s\n", g_dbus_message_get_destination (message),
			 g_dbus_message_get_reply_serial (message),
			 type == G_DBUS_MESSAGE_TYPE_ERROR ? g_dbus_message_get_error_name (message) : "ok");
	return message;
}

static void
ready (GDBusConnection *connection, const gchar *name, gpointer user_data)
{
	puts ("READY");
}

static void
lost (GDBusConnection *connection, const gchar *name, gpointer user_data)
{
	g_error ("Lost %s", name);
}

int
main (int argc, char **argv)
{
	SensorData *data;
	g_autoptr(GError) error = NULL;
	g_autoptr(GBytes) bytes = NULL;
	g_autoptr(GDBusConnection) connection = NULL;
	guint object_id, i;

	if (argc != 2 || !g_str_has_prefix (argv[1], "unix:")) {
		fprintf (stderr, "Expected the private test bus address\n");
		return 2;
	}
	setvbuf (stdout, NULL, _IOLBF, 0);
	connection = g_dbus_connection_new_for_address_sync (argv[1],
		G_DBUS_CONNECTION_FLAGS_AUTHENTICATION_CLIENT |
		G_DBUS_CONNECTION_FLAGS_MESSAGE_BUS_CONNECTION, NULL, NULL, &error);
	g_assert_no_error (error);
	g_dbus_connection_add_filter (connection, trace_reply, NULL, NULL);

	data = g_new0 (SensorData, 1);
	data->connection = g_object_ref (connection);
	data->loop = g_main_loop_new (NULL, FALSE);
	data->previous_orientation = ORIENTATION_UNDEFINED;
	data->previous_tilt = TILT_UNDEFINED;
	data->uses_lux = TRUE;
	data->auth = polkit_authority_get_sync (NULL, NULL);
	bytes = g_resources_lookup_data ("/net/hadess/SensorProxy/net.hadess.SensorProxy.xml",
					 G_RESOURCE_LOOKUP_FLAGS_NONE, &error);
	g_assert_no_error (error);
	data->introspection_data = g_dbus_node_info_new_for_xml (g_bytes_get_data (bytes, NULL), &error);
	g_assert_no_error (error);
	for (i = 0; i < NUM_SENSOR_TYPES; i++) {
		data->clients[i] = create_clients_hash_table ();
		data->pending_claims[i] = g_ptr_array_new_with_free_func (pending_claim_free);
		data->sensor_startup_dbus_invocations_delayed[i] = g_ptr_array_new ();
	}
	for (i = 0; i < G_N_ELEMENTS (sensors); i++) {
		DriverType type = sensors[i].type;
		data->drivers[type] = &sensors[i];
		/* driver_open checks for non-NULL; test_open ignores the handle. */
		data->devices[type] = driver_open (&sensors[i], (GUdevDevice *) data,
						  driver_type_to_callback_func (type), data);
		g_assert_nonnull (data->devices[type]);
		((TestSensor *) data->devices[type]->priv)->pump = TRUE;
	}
	object_id = g_dbus_connection_register_object (connection, SENSOR_PROXY_DBUS_PATH,
		data->introspection_data->interfaces[0], &interface_vtable, data, NULL, &error);
	g_assert_no_error (error);
	data->name_id = g_bus_own_name_on_connection (connection, SENSOR_PROXY_DBUS_NAME,
		G_BUS_NAME_OWNER_FLAGS_NONE, ready, lost, NULL, NULL);
	g_unix_fd_add (STDIN_FILENO, G_IO_IN | G_IO_HUP, control, data);
	g_main_loop_run (data->loop);
	g_dbus_connection_flush_sync (connection, NULL, &error);
	g_assert_no_error (error);
	g_dbus_connection_unregister_object (connection, object_id);
	free_sensor_data (data);
	return 0;
}
