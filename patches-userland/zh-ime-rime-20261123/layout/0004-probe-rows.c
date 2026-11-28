/* Layout probe: does adding the layout-menu row change the other rows / how much
 * does the keypad grid grow?  Mirrors keypad.ui's grid (row/column homogeneous,
 * digit rows = two stacked labels, sys row = one line, new row = 16px icon). */
#include <gtk/gtk.h>

static GtkWidget *
mk_digit (const char *digit, const char *letters)
{
  GtkWidget *btn = gtk_button_new ();
  GtkWidget *box = gtk_box_new (GTK_ORIENTATION_VERTICAL, 0);

  gtk_box_pack_start (GTK_BOX (box), gtk_label_new (digit), FALSE, FALSE, 0);
  if (letters)
    gtk_box_pack_start (GTK_BOX (box), gtk_label_new (letters), FALSE, FALSE, 0);
  gtk_container_add (GTK_CONTAINER (btn), box);
  return btn;
}

static void
dump (GtkWidget *grid, const char *tag)
{
  GtkWidget *w;
  GList *children, *l;
  gint min, nat;

  gtk_widget_get_preferred_height (grid, &min, &nat);
  g_print ("%s: grid preferred height min=%d nat=%d\n", tag, min, nat);
  children = gtk_container_get_children (GTK_CONTAINER (grid));
  for (l = children; l; l = l->next) {
    gint top, left, h, wd;
    w = l->data;
    gtk_container_child_get (GTK_CONTAINER (grid), w, "top-attach", &top,
                             "left-attach", &left, NULL);
    gtk_widget_get_preferred_height (w, &min, &h);
    gtk_widget_get_preferred_width (w, NULL, &wd);
    {
      GtkAllocation a;
      gtk_widget_get_allocation (w, &a);
      g_print ("  cell(%d,%d) pref %dx%d alloc %dx%d\n", left, top, wd, h, a.width, a.height);
    }
  }
  g_list_free (children);
}

int
main (int argc, char **argv)
{
  GtkWidget *win, *grid, *menu;
  static const char *digits[] = {"1", "2ABC", "3DEF", "4GHI", "5JKL", "6MNO",
                                 "7PQRS", "8TUV", "9WXYZ", "∗", "0+", "#"};

  gtk_init (&argc, &argv);
  win = gtk_window_new (GTK_WINDOW_TOPLEVEL);
  gtk_window_set_default_size (GTK_WINDOW (win), 400, 600);
  grid = gtk_grid_new ();
  g_object_set (grid, "row-homogeneous", TRUE, "column-homogeneous", TRUE,
                "hexpand", TRUE, "row-spacing", 0, "column-spacing", 0, NULL);
  gtk_container_add (GTK_CONTAINER (win), grid);

  for (int i = 0; i < 12; i++)
    gtk_grid_attach (GTK_GRID (grid), mk_digit (digits[i], NULL), i % 3, i / 3, 1, 1);
  gtk_grid_attach (GTK_GRID (grid), mk_digit ("ABC", NULL), 3, 0, 1, 1);
  gtk_grid_attach (GTK_GRID (grid), mk_digit (".", NULL), 3, 1, 1, 1);
  gtk_grid_attach (GTK_GRID (grid), mk_digit ("⌫", NULL), 3, 2, 1, 1);
  gtk_grid_attach (GTK_GRID (grid), mk_digit ("↵", NULL), 3, 3, 1, 1);
  gtk_widget_show_all (win);
  for (int i = 0; i < 3; i++) {
    while (gtk_events_pending ())
      gtk_main_iteration ();
    gtk_main_iteration_do (TRUE);
  }
  dump (grid, "four rows (upstream)");

  menu = gtk_button_new_from_icon_name ("layout-menu-symbolic", GTK_ICON_SIZE_MENU);
  gtk_grid_attach (GTK_GRID (grid), menu, 0, 4, 4, 1);
  gtk_widget_show_all (win);
  for (int i = 0; i < 3; i++) {
    while (gtk_events_pending ())
      gtk_main_iteration ();
    gtk_main_iteration_do (TRUE);
  }
  dump (grid, "five rows (with layout menu key)");
  return 0;
}
