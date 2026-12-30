/* Host-only test shim: minimal subset of polkit-gobject-1 used by
 * src/iio-sensor-proxy.c. The real polkit development headers are not
 * installed on the build host; the harness links polkit-stub.c instead and
 * always authorizes net.hadess.SensorProxy.claim-sensor. Nothing here is
 * part of the shipped patch. */
#pragma once

#include <gio/gio.h>

#define POLKIT_CHECK_AUTHORIZATION_FLAGS_NONE 0

typedef GObject PolkitAuthority;
typedef struct _PolkitSubject PolkitSubject;
typedef struct _PolkitAuthorizationResult PolkitAuthorizationResult;

struct _PolkitSubject {
	guint ref;
};

struct _PolkitAuthorizationResult {
	gboolean authorized;
};

PolkitAuthority *polkit_authority_get_sync (GCancellable *cancellable, GError **error);
PolkitSubject *polkit_system_bus_name_new (const gchar *name);
PolkitAuthorizationResult *polkit_authority_check_authorization_sync (PolkitAuthority *authority,
								      PolkitSubject *subject,
								      const gchar *action_id,
								      GVariant *details,
								      gint flags,
								      GCancellable *cancellable,
								      GError **error);
gboolean polkit_authorization_result_get_is_authorized (PolkitAuthorizationResult *result);

G_DEFINE_AUTOPTR_CLEANUP_FUNC (PolkitSubject, g_free)
G_DEFINE_AUTOPTR_CLEANUP_FUNC (PolkitAuthorizationResult, g_free)
G_DEFINE_AUTOPTR_CLEANUP_FUNC (PolkitAuthority, g_object_unref)
