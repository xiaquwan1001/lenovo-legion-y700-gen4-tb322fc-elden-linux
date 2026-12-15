/* scratch harness (r107 lane B): exercise the POS_TEST_LAYOUT path of
 * pos_input_surface_constructed without a phosh compositor */
#include "pos-input-surface.c"

#include <glib.h>


int
main (int argc, char *argv[])
{
  g_autoptr (PosCompleterManager) cm = NULL;
  PosInputSurface *self;
  GtkWidget *child;
  const char *test_layout = argc > 1 ? argv[1] : "us-split";

  g_setenv ("POS_TEST_LAYOUT", test_layout, TRUE);
  gtk_init (&argc, &argv);
  pos_init ();

  cm = pos_completer_manager_new ();
  PosInputMethod *im = (PosInputMethod *) g_type_create_instance (POS_TYPE_INPUT_METHOD);
  self = g_object_new (POS_TYPE_INPUT_SURFACE,
                       "input-method", im,
                       "completer-manager", cm,
                       NULL);
  child = hdy_deck_get_visible_child (self->deck);
  if (child && POS_IS_OSK_WIDGET (child))
    g_print ("RESULT layout=%s visible-child=%s layout-id=%s display-name=%s osks=%u\n",
             test_layout,
             pos_osk_widget_get_name (POS_OSK_WIDGET (child)),
             pos_osk_widget_get_layout_id (POS_OSK_WIDGET (child)),
             pos_osk_widget_get_display_name (POS_OSK_WIDGET (child)),
             self->osks->len);
  else
    g_print ("RESULT layout=%s visible-child=%s osks=%u\n",
             test_layout,
             child ? "not-an-osk" : "(null)",
             self->osks->len);

  return 0;
}
