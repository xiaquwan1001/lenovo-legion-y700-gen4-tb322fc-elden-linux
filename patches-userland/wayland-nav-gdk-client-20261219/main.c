/*
 * nav-gdk-client — minimal GTK4 app exercising the patched GDK navigation-intent API.
 *
 * Unlike wayland-nav-toy-gtk-20261219 (which binds wp_navigation_intent_manager_v1 itself on
 * GDK's wl_display and would hit error.navigation_intent_exists on patched GDK), this client
 * only uses the public GDK surface added by
 * 0001-gdk-wayland-add-wp-navigation-intent-v1.patch:
 *   - GdkSurface::navigation-intent(direction) signal
 *   - gdk_surface_set_navigation_availability(surface, direction, availability)
 *   - GdkNavigationDirection / GdkNavigationAvailability enums
 *
 * Two pages: page 0 (back unavailable, forward available), page 1 (back available, forward
 * unavailable). Switching pages reports the new availability through GDK; an incoming
 * navigation-intent signal switches pages and is logged.
 *
 * On a compositor without wp_navigation_intent_manager_v1 GDK never creates a per-surface
 * protocol object and gdk_surface_set_navigation_availability() is a silent no-op; the app
 * must stay alive and keep logging its calls.
 */
#include <gtk/gtk.h>

typedef struct {
  GtkWidget *window;
  GtkWidget *label;
  GdkSurface *surface;
  guint attach_id;
  guint set_calls;
  guint intent_events;
  int page;
} NavGdkClient;

static const char *page_names[] = {
  "page 0 (back unavailable)",
  "page 1 (forward unavailable)",
};

static const char *
navigation_direction_name (GdkNavigationDirection direction)
{
  return direction == GDK_NAVIGATION_DIRECTION_BACK ? "back" : "forward";
}

static const char *
availability_name (GdkNavigationAvailability availability)
{
  return availability == GDK_NAVIGATION_AVAILABILITY_AVAILABLE ? "available" : "unavailable";
}

static void nav_gdk_client_update_availability (NavGdkClient *self);

static void
nav_gdk_client_update_label (NavGdkClient *self)
{
  char *text = g_strdup_printf ("%s\nback=%s forward=%s\nsurface=%s\n"
                                "set_availability calls=%u intent events=%u",
                                page_names[self->page],
                                self->page > 0 ? "available" : "unavailable",
                                self->page < 1 ? "available" : "unavailable",
                                self->surface ? "attached" : "not attached",
                                self->set_calls, self->intent_events);

  gtk_label_set_text (GTK_LABEL (self->label), text);
  g_free (text);
}

static void
nav_gdk_client_update_availability (NavGdkClient *self)
{
  GdkNavigationAvailability back, forward;

  if (!self->surface)
    {
      g_message ("set_navigation_availability: no GdkSurface attached; skipped");
      return;
    }

  back = self->page > 0 ? GDK_NAVIGATION_AVAILABILITY_AVAILABLE
                        : GDK_NAVIGATION_AVAILABILITY_UNAVAILABLE;
  forward = self->page < 1 ? GDK_NAVIGATION_AVAILABILITY_AVAILABLE
                           : GDK_NAVIGATION_AVAILABILITY_UNAVAILABLE;

  gdk_surface_set_navigation_availability (self->surface,
                                           GDK_NAVIGATION_DIRECTION_BACK,
                                           back);
  gdk_surface_set_navigation_availability (self->surface,
                                           GDK_NAVIGATION_DIRECTION_FORWARD,
                                           forward);
  self->set_calls++;

  g_message ("set_navigation_availability: back=%s forward=%s (surface=%p, call #%u)",
             availability_name (back), availability_name (forward),
             (void *) self->surface, self->set_calls);
}

static void
nav_gdk_client_set_page (NavGdkClient *self, int page)
{
  if (page < 0)
    page = 0;
  if (page > 1)
    page = 1;
  if (page == self->page)
    return;

  self->page = page;
  g_message ("page changed to %d", self->page);
  nav_gdk_client_update_availability (self);
  nav_gdk_client_update_label (self);
}

static void
on_navigation_intent (GdkSurface            *surface,
                      GdkNavigationDirection direction,
                      gpointer               data)
{
  NavGdkClient *self = data;

  (void) surface;
  self->intent_events++;
  g_message ("GdkSurface::navigation-intent: direction=%s (events=%u)",
             navigation_direction_name (direction), self->intent_events);

  if (direction == GDK_NAVIGATION_DIRECTION_BACK)
    nav_gdk_client_set_page (self, self->page - 1);
  else
    nav_gdk_client_set_page (self, self->page + 1);
}

static gboolean
nav_gdk_client_attach_surface (gpointer data)
{
  NavGdkClient *self = data;
  GdkSurface *surface;

  if (!self->window || self->surface)
    return G_SOURCE_CONTINUE;

  surface = gtk_native_get_surface (GTK_NATIVE (self->window));
  if (!surface)
    return G_SOURCE_CONTINUE;

  self->surface = surface;
  g_signal_connect (surface, "navigation-intent", G_CALLBACK (on_navigation_intent), self);
  g_message ("attached GdkSurface %p and connected ::navigation-intent", (void *) surface);

  nav_gdk_client_update_availability (self);
  nav_gdk_client_update_label (self);
  return G_SOURCE_REMOVE;
}

static gboolean
nav_gdk_client_report (gpointer data)
{
  NavGdkClient *self = data;

  g_message ("post-start check: page=%d surface=%s set_availability_calls=%u intent_events=%u "
             "(GDK setter is a no-op when the compositor lacks wp_navigation_intent_manager_v1)",
             self->page,
             self->surface ? "attached" : "not attached",
             self->set_calls, self->intent_events);
  return G_SOURCE_REMOVE;
}

static void
on_map (GtkWidget *widget, gpointer data)
{
  (void) widget;
  nav_gdk_client_attach_surface (data);
}

static void
on_window_destroy (GtkWidget *widget, gpointer data)
{
  NavGdkClient *self = data;

  (void) widget;
  g_clear_handle_id (&self->attach_id, g_source_remove);
  self->surface = NULL;
  self->window = NULL;
}

static void
on_previous_clicked (GtkButton *button, gpointer data)
{
  NavGdkClient *self = data;

  (void) button;
  nav_gdk_client_set_page (self, self->page - 1);
}

static void
on_next_clicked (GtkButton *button, gpointer data)
{
  NavGdkClient *self = data;

  (void) button;
  nav_gdk_client_set_page (self, self->page + 1);
}

static void
on_activate (GtkApplication *app, gpointer data)
{
  NavGdkClient *self = data;
  GtkWidget *box, *previous, *next;

  self->window = gtk_application_window_new (app);
  gtk_window_set_title (GTK_WINDOW (self->window), "nav-gdk-client");
  gtk_window_set_default_size (GTK_WINDOW (self->window), 360, 240);
  g_signal_connect (self->window, "destroy", G_CALLBACK (on_window_destroy), self);
  g_signal_connect (self->window, "map", G_CALLBACK (on_map), self);

  box = gtk_box_new (GTK_ORIENTATION_VERTICAL, 12);
  gtk_widget_set_margin_top (box, 12);
  gtk_widget_set_margin_bottom (box, 12);
  gtk_widget_set_margin_start (box, 12);
  gtk_widget_set_margin_end (box, 12);
  gtk_window_set_child (GTK_WINDOW (self->window), box);

  self->label = gtk_label_new ("");
  gtk_box_append (GTK_BOX (box), self->label);

  previous = gtk_button_new_with_label ("previous page");
  next = gtk_button_new_with_label ("next page");
  g_signal_connect (previous, "clicked", G_CALLBACK (on_previous_clicked), self);
  g_signal_connect (next, "clicked", G_CALLBACK (on_next_clicked), self);
  gtk_box_append (GTK_BOX (box), previous);
  gtk_box_append (GTK_BOX (box), next);

  nav_gdk_client_update_label (self);
  gtk_window_present (GTK_WINDOW (self->window));

  g_message ("GTK %u.%u.%u, GDK backend=%s",
             gtk_get_major_version (), gtk_get_minor_version (), gtk_get_micro_version (),
             G_OBJECT_TYPE_NAME (gdk_display_get_default ()));

  self->attach_id = g_timeout_add (100, nav_gdk_client_attach_surface, self);
  g_timeout_add (1500, nav_gdk_client_report, self);
}

int
main (int argc, char **argv)
{
  NavGdkClient self = { .page = 0 };
  GtkApplication *app;
  int status;

  app = gtk_application_new ("org.example.NavGdkClient", G_APPLICATION_DEFAULT_FLAGS);
  g_signal_connect (app, "activate", G_CALLBACK (on_activate), &self);
  status = g_application_run (G_APPLICATION (app), argc, argv);
  g_object_unref (app);
  return status;
}
