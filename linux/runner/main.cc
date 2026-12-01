#include "my_application.h"

int main(int argc, char** argv) {
  // Quick ask (Delve): `--quick` runs the small window, an application of
  // its own beside the main one
  gboolean quick = FALSE;
  for (int i = 1; i < argc; i++) {
    if (g_strcmp0(argv[i], "--quick") == 0) quick = TRUE;
  }
  g_autoptr(MyApplication) app = my_application_new(quick);
  return g_application_run(G_APPLICATION(app), argc, argv);
}
