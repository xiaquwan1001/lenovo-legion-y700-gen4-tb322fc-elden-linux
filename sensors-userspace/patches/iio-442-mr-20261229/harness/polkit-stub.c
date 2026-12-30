/* Host-only test shim for polkit-gobject-1, see include/polkit/polkit.h. */
#include <polkit/polkit.h>

PolkitAuthority *
polkit_authority_get_sync (GCancellable *cancellable, GError **error)
{
	(void) cancellable;
	(void) error;
	return g_object_new (G_TYPE_OBJECT, NULL);
}

PolkitSubject *
polkit_system_bus_name_new (const gchar *name)
{
	PolkitSubject *subject;

	(void) name;
	subject = g_new0 (PolkitSubject, 1);
	subject->ref = 1;
	return subject;
}

PolkitAuthorizationResult *
polkit_authority_check_authorization_sync (PolkitAuthority *authority,
					   PolkitSubject *subject,
					   const gchar *action_id,
					   GVariant *details,
					   gint flags,
					   GCancellable *cancellable,
					   GError **error)
{
	PolkitAuthorizationResult *result;

	(void) authority;
	(void) subject;
	(void) action_id;
	(void) details;
	(void) flags;
	(void) cancellable;
	(void) error;
	result = g_new0 (PolkitAuthorizationResult, 1);
	result->authorized = TRUE;
	return result;
}

gboolean
polkit_authorization_result_get_is_authorized (PolkitAuthorizationResult *result)
{
	return result != NULL && result->authorized;
}
