/*
 * nav-toy-gtk — minimal GTK4 client for wp_navigation_intent_v1 (wayland-protocols #343 draft).
 *
 * Purpose: test vehicle for the per-surface protocol shape (get_navigation_intent(wl_surface),
 * set_availability request, intent event). It deliberately does NOT patch GTK/GDK: it binds the
 * global on GDK's own wl_display connection (same connection as the wl_surface objects GDK
 * created) and tracks the window's GdkSurface lifecycle.
 *
 * Three pages: page 0 (Back unavailable), page 1 (Back+Forward available), page 2 (Forward unavailable).
 * Button state maps to set_availability(back/forward, unavailable/available).
 */
#include <gtk/gtk.h>
#include <gdk/wayland/gdkwayland.h>
#include <wayland-client.h>
#include <string.h>
#include "nav-client.h"

typedef struct {
  GtkWidget *window;
  GtkWidget *label;
  GdkSurface *surface;
  gulong map_id;
  gulong unmap_id;
  struct wl_display *wl_display;
  struct wl_registry *registry;
  struct wp_navigation_intent_manager_v1 *manager;
  struct wp_navigation_intent_v1 *nav;
  guint retry_id;
  int page;
} NavToy;

static const char *page_names[] = { "page 0 (back unavailable)", "page 1 (back+forward available)", "page 2 (forward unavailable)" };

static void nav_send_availability (NavToy *self);

static void
nav_update_label (NavToy *self)
{
  char *text = g_strdup_printf ("%s\nback=%s forward=%s\n%s",
                                page_names[self->page],
                                self->page > 0 ? "available" : "unavailable",
                                self->page < 2 ? "available" : "unavailable",
                                self->nav ? "protocol object bound" : "protocol object NOT bound (no compositor support?)");
  gtk_label_set_text (GTK_LABEL (self->label), text);
  g_free (text);
}

static void
nav_set_page (NavToy *self, int page)
{
  if (page < 0)
    page = 0;
  if (page > 2)
    page = 2;
  if (page == self->page)
    return;
  self->page = page;
  nav_send_availability (self);
  nav_update_label (self);
  if (self->wl_display)
    wl_display_flush (self->wl_display);
}

static void
nav_handle_intent (void *data, struct wp_navigation_intent_v1 *nav, uint32_t direction)
{
  NavToy *self = data;
  g_message ("intent: %s", direction == WP_NAVIGATION_INTENT_V1_DIRECTION_BACK ? "back" : "forward");
  if (direction == WP_NAVIGATION_INTENT_V1_DIRECTION_BACK)
    nav_set_page (self, self->page - 1);
  else
    nav_set_page (self, self->page + 1);
}

static const struct wp_navigation_intent_v1_listener nav_listener = {
  .intent = nav_handle_intent,
};

static void
nav_send_availability (NavToy *self)
{
  if (!self->nav)
    return;
  wp_navigation_intent_v1_set_availability (self->nav,
      WP_NAVIGATION_INTENT_V1_DIRECTION_BACK,
      self->page > 0 ? WP_NAVIGATION_INTENT_V1_AVAILABILITY_AVAILABLE
                     : WP_NAVIGATION_INTENT_V1_AVAILABILITY_UNAVAILABLE);
  wp_navigation_intent_v1_set_availability (self->nav,
      WP_NAVIGATION_INTENT_V1_DIRECTION_FORWARD,
      self->page < 2 ? WP_NAVIGATION_INTENT_V1_AVAILABILITY_AVAILABLE
                     : WP_NAVIGATION_INTENT_V1_AVAILABILITY_UNAVAILABLE);
}

static void
nav_teardown_object (NavToy *self)
{
  if (self->nav)
    {
      wp_navigation_intent_v1_destroy (self->nav);
      self->nav = NULL;
    }
  self->surface = NULL;
  nav_update_label (self);
}

static gboolean
nav_try_bind (gpointer data)
{
  NavToy *self = data;

  if (!self->window || !self->manager)
    return G_SOURCE_CONTINUE;
  if (self->nav)
    return G_SOURCE_CONTINUE;

  GdkSurface *surface = gtk_native_get_surface (GTK_NATIVE (self->window));
  if (!surface || !gdk_wayland_surface_get_wl_surface (surface))
    return G_SOURCE_CONTINUE;

  self->surface = surface;
  self->nav = wp_navigation_intent_manager_v1_get_navigation_intent (self->manager,
                                                                      gdk_wayland_surface_get_wl_surface (surface));
  wp_navigation_intent_v1_add_listener (self->nav, &nav_listener, self);
  nav_send_availability (self);
  wl_display_flush (self->wl_display);
  g_message ("bound wp_navigation_intent_v1 for window surface");
  nav_update_label (self);
  return G_SOURCE_CONTINUE;
}

static void
registry_handle_global (void *data, struct wl_registry *registry, uint32_t name,
                        const char *interface, uint32_t version)
{
  NavToy *self = data;
  if (strcmp (interface, wp_navigation_intent_manager_v1_interface.name) == 0)
    {
      self->manager = wl_registry_bind (registry, name, &wp_navigation_intent_manager_v1_interface, 1);
      g_message ("compositor offers %s v%u", interface, version);
    }
}

static void
registry_handle_global_remove (void *data, struct wl_registry *registry, uint32_t name)
{
  (void) data; (void) registry; (void) name;
}

static const struct wl_registry_listener registry_listener = {
  .global = registry_handle_global,
  .global_remove = registry_handle_global_remove,
};

static void
on_window_destroy (GtkWidget *widget, gpointer data)
{
  NavToy *self = data;
  g_clear_handle_id (&self->retry_id, g_source_remove);
  nav_teardown_object (self);
  if (self->registry)
    {
      wl_registry_destroy (self->registry);
      self->registry = NULL;
    }
  if (self->manager)
    {
      wp_navigation_intent_manager_v1_destroy (self->manager);
      self->manager = NULL;
    }
  self->window = NULL;
}

static void
on_prev_clicked (GtkButton *button, gpointer data)
{
  nav_set_page (data, ((NavToy *) data)->page - 1);
}

static void
on_next_clicked (GtkButton *button, gpointer data)
{
  nav_set_page (data, ((NavToy *) data)->page + 1);
}

static gboolean
nav_report_manager (gpointer data)
{
  NavToy *self = data;
  g_message ("post-start check: manager=%s nav_object=%s",
             self->manager ? "present" : "absent",
             self->nav ? "bound" : "unbound");
  return G_SOURCE_REMOVE;
}

static void
on_activate (GtkApplication *app, gpointer data)
{
  NavToy *self = data;
  GtkWidget *box, *prev, *next;

  self->window = gtk_application_window_new (app);
  gtk_window_set_title (GTK_WINDOW (self->window), "nav-toy-gtk");
  gtk_window_set_default_size (GTK_WINDOW (self->window), 360, 240);
  g_signal_connect (self->window, "destroy", G_CALLBACK (on_window_destroy), self);

  box = gtk_box_new (GTK_ORIENTATION_VERTICAL, 12);
  gtk_widget_set_margin_top (box, 12);
  gtk_widget_set_margin_bottom (box, 12);
  gtk_widget_set_margin_start (box, 12);
  gtk_widget_set_margin_end (box, 12);
  gtk_window_set_child (GTK_WINDOW (self->window), box);

  self->label = gtk_label_new ("");
  gtk_box_append (GTK_BOX (box), self->label);

  prev = gtk_button_new_with_label ("previous page");
  next = gtk_button_new_with_label ("next page");
  g_signal_connect (prev, "clicked", G_CALLBACK (on_prev_clicked), self);
  g_signal_connect (next, "clicked", G_CALLBACK (on_next_clicked), self);
  gtk_box_append (GTK_BOX (box), prev);
  gtk_box_append (GTK_BOX (box), next);

  nav_update_label (self);

  gtk_window_present (GTK_WINDOW (self->window));

  if (!GDK_IS_WAYLAND_DISPLAY (gdk_display_get_default ()))
    {
      g_message ("not a Wayland display; protocol object will not be bound");
      return;
    }

  g_message ("Wayland display, binding registry listener");
  self->wl_display = gdk_wayland_display_get_wl_display (gdk_display_get_default ());
  self->registry = wl_display_get_registry (self->wl_display);
  wl_registry_add_listener (self->registry, &registry_listener, self);
  wl_display_flush (self->wl_display);

  self->retry_id = g_timeout_add (100, nav_try_bind, self);
  g_timeout_add (1500, nav_report_manager, self);
}

int
main (int argc, char **argv)
{
  NavToy self = { .page = 0 };
  GtkApplication *app;

  app = gtk_application_new ("org.example.NavToy", G_APPLICATION_DEFAULT_FLAGS);
  g_signal_connect (app, "activate", G_CALLBACK (on_activate), &self);
  int status = g_application_run (G_APPLICATION (app), argc, argv);
  g_object_unref (app);
  return status;
}
