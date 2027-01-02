/* Standalone GTK4 observation. Run only via run.py in a private session. */
#include <gtk/gtk.h>
#include <stdio.h>
#include <string.h>

/* These are weak; the only extra owning reference is held by main(). */
static GtkWindow *original, *parent;
static GtkWidget *child;
static unsigned seq, cycle, requests;
static gint64 start;

static void event(GtkWindow *w, const char *name)
{
    printf("%02u %" G_GINT64_FORMAT " r%u %s same=%d requests=%u",
           ++seq, g_get_monotonic_time() - start, cycle, name, w == original, requests);
}

static unsigned membership(GtkWindow *w)
{
    GListModel *windows = gtk_window_get_toplevels();
    unsigned count = 0;
    for (guint i = 0; i < g_list_model_get_n_items(windows); ++i) {
        gpointer item = g_list_model_get_item(windows, i);
        count += item == w;
        g_object_unref(item);
    }
    return count;
}

static void snapshot(GtkWindow *w, const char *name)
{
    GtkWidget *widget = GTK_WIDGET(w);
    GdkSurface *surface = gtk_native_get_surface(GTK_NATIVE(w));
    event(w, name);
    printf(" hide=%d visible=%d mapped=%d realized=%d surface=%d top=%u total=%u"
           " parent=%u transient=%d child=%d child-vmr=%d%d%d\n",
           gtk_window_get_hide_on_close(w), gtk_widget_is_visible(widget),
           gtk_widget_get_mapped(widget), gtk_widget_get_realized(widget),
           surface ? gdk_surface_get_mapped(surface) : -1, membership(w),
           g_list_model_get_n_items(gtk_window_get_toplevels()), membership(parent),
           parent && gtk_window_get_transient_for(w) == parent,
           child && gtk_window_get_child(w) == child && gtk_widget_get_parent(child) == widget,
           child && gtk_widget_is_visible(child), child && gtk_widget_get_mapped(child),
           child && gtk_widget_get_realized(child));
}

static gboolean on_close(GtkWindow *w, gpointer unused)
{
    (void)unused;
    ++requests;
    snapshot(w, "close-request");
    return FALSE;  /* Never call back into close, dispatch, or schedule work. */
}

static void on_signal(GtkWidget *widget, gpointer name)
{
    event(GTK_WINDOW(widget), name);
    putchar('\n');
}

static gboolean quit_loop(gpointer loop)
{
    g_main_loop_quit(loop);
    return G_SOURCE_REMOVE;
}

static void pump(guint ms)
{
    GMainLoop *loop = g_main_loop_new(NULL, FALSE);
    g_timeout_add(ms, quit_loop, loop);
    g_main_loop_run(loop);
    g_main_loop_unref(loop);
    gdk_display_sync(gdk_display_get_default());
}

int main(int argc, char **argv)
{
    g_autofree char *cwd = g_get_current_dir();
    g_autofree char *address = g_strconcat("unix:path=", cwd, "/bus", NULL);
    g_autofree char *auth = g_build_filename(cwd, "Xauthority", NULL);
    if (argc != 2 || (strcmp(argv[1], "default") && strcmp(argv[1], "hide")) ||
        g_strcmp0(g_getenv("GTK_A11Y"), "none") || !g_getenv("DISPLAY") ||
        g_strcmp0(g_getenv("GDK_BACKEND"), "x11") || g_strcmp0(g_getenv("XAUTHORITY"), auth) ||
        g_strcmp0(g_getenv("DBUS_SESSION_BUS_ADDRESS"), address) ||
        g_strcmp0(g_getenv("DBUS_SYSTEM_BUS_ADDRESS"), address) ||
        g_strcmp0(g_getenv("HOME"), cwd) || g_strcmp0(g_getenv("XDG_RUNTIME_DIR"), cwd))
        return 2;
    setvbuf(stdout, NULL, _IONBF, 0);
    start = g_get_monotonic_time();
    GDBusConnection *bus = g_bus_get_sync(G_BUS_TYPE_SESSION, NULL, NULL);
    if (!bus || !g_dbus_connection_get_unique_name(bus) || !gtk_init_check())
        return 3;
    GdkDisplay *display = gdk_display_get_default();
    if (strcmp(G_OBJECT_TYPE_NAME(display), "GdkX11Display") ||
        g_strcmp0(gdk_display_get_name(display), g_getenv("DISPLAY")))
        return 4;
    printf("arm=%s gtk=%u.%u.%u display=X11 bus=connected clock=us\n", argv[1],
           gtk_get_major_version(), gtk_get_minor_version(), gtk_get_micro_version());

    g_set_weak_pointer(&parent, GTK_WINDOW(gtk_window_new()));
    gtk_window_present(parent);
    GtkWindow *const w = g_object_ref(GTK_WINDOW(gtk_window_new()));
    g_set_weak_pointer(&original, w);
    gtk_window_set_transient_for(w, parent);
    g_set_weak_pointer(&child, gtk_label_new("child"));
    gtk_window_set_child(w, child);
    if (strcmp(argv[1], "hide") == 0)
        gtk_window_set_hide_on_close(w, TRUE);
    const char *signals[] = {"realize", "map", "unmap", "unrealize", "destroy"};
    for (size_t i = 0; i < G_N_ELEMENTS(signals); ++i)
        g_signal_connect(w, signals[i], G_CALLBACK(on_signal), (gpointer)signals[i]);
    g_signal_connect(w, "close-request", G_CALLBACK(on_close), NULL);

    for (cycle = 1; cycle <= 2; ++cycle) {
        snapshot(w, "present");
        gtk_window_present(w);
        pump(500);
        snapshot(w, "close");
        gtk_window_close(w);
        snapshot(w, "returned");
        pump(1500);
        snapshot(w, "settled");
    }
    cycle = 2;
    pump(1000);
    snapshot(w, "tail");

    /* Outside both measurement intervals. Don't destroy a removed toplevel twice. */
    cycle = 0;
    snapshot(w, "teardown");
    gtk_widget_set_visible(GTK_WIDGET(w), FALSE);
    if (membership(w))
        gtk_window_destroy(w);
    else if (gtk_widget_get_realized(GTK_WIDGET(w)))
        gtk_widget_unrealize(GTK_WIDGET(w));
    snapshot(w, "release");
    g_object_unref(w);
    gtk_window_destroy(parent);
    pump(250);
    printf("%02u %" G_GINT64_FORMAT " r0 end requests=%u weak-window=%d weak-parent=%d"
           " weak-child=%d total=%u\n", ++seq, g_get_monotonic_time() - start, requests,
           original != NULL, parent != NULL, child != NULL,
           g_list_model_get_n_items(gtk_window_get_toplevels()));
    g_object_unref(bus);
    return original || parent || child || g_list_model_get_n_items(gtk_window_get_toplevels());
}
