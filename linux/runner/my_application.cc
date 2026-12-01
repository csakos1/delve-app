#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  // Quick ask (Delve): the small window, an application of its own
  gboolean quick;
  // `delve/launch`: a chat to open, from a later launch (Delve)
  FlMethodChannel* launch;
  // `delve/quick`: Quick ask's window follows its content's height (Delve)
  FlMethodChannel* quick_channel;
  // the height asked for last and the one applied; the timeout that
  // applies it (a streaming answer asks many times a second)
  gint quick_wanted;
  gint quick_applied;
  guint quick_resize_source;
  // `--quick --region` (Delve): the window stays hidden until the region is
  // cut out (the Dart side shows it); after a `show` the next resize brings
  // it to the front as well
  gboolean quick_region_start;
  gboolean quick_focus_pending;
};

// The id of the main window's application and of Quick ask's (Delve).
#define QUICK_APPLICATION_ID APPLICATION_ID ".quick"

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static gboolean quick_apply_resize(gpointer user_data);

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  // Quick ask started with `--region` (Delve): hidden while the region is
  // chosen, the Dart side shows it (`delve/quick` show)
  if (self->quick_region_start) return;
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
  // a height asked for before the window showed (Quick ask) is applied now
  if (self->quick && self->quick_wanted > 0 &&
      self->quick_resize_source == 0) {
    self->quick_resize_source = g_timeout_add(60, quick_apply_resize, self);
  }
}

// Quick ask's place (Delve): its top at 28 % of the monitor's height, the
// window's bottom at most at 88 % (it grows downwards, then scrolls).
#define QUICK_TOP_PERCENT 28
#define QUICK_MAX_PERCENT 60

// The monitor Quick ask is on (the primary one before it is shown).
static GdkMonitor* quick_monitor(GtkWindow* window) {
  GdkDisplay* display = gtk_widget_get_display(GTK_WIDGET(window));
  GdkWindow* gdk_window = gtk_widget_get_window(GTK_WIDGET(window));
  GdkMonitor* monitor =
      gdk_window != nullptr
          ? gdk_display_get_monitor_at_window(display, gdk_window)
          : nullptr;
  if (monitor == nullptr) monitor = gdk_display_get_primary_monitor(display);
  if (monitor == nullptr) monitor = gdk_display_get_monitor(display, 0);
  return monitor;
}

// The height Quick ask may grow to: 60 % of its monitor's height (Delve).
static gint quick_max_height(GtkWindow* window) {
  GdkMonitor* monitor = quick_monitor(window);
  if (monitor == nullptr) return 480;
  GdkRectangle geometry;
  gdk_monitor_get_geometry(monitor, &geometry);
  return MAX(200, geometry.height * QUICK_MAX_PERCENT / 100);
}

// Applies the height Quick ask asked for last (Delve). GTK asks the
// compositor; Hyprland does not take a size from a floating window's client,
// so under Hyprland the window is resized by its class as well and put back
// in its place – centred, its top at 28 % (a resize alone moves it up).
// Errors do not matter.
static gboolean quick_apply_resize(gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  self->quick_resize_source = 0;
  GList* open = gtk_application_get_windows(GTK_APPLICATION(self));
  if (open == nullptr) return G_SOURCE_REMOVE;
  GtkWindow* window = GTK_WINDOW(open->data);
  const gint wanted = self->quick_wanted;
  if (wanted <= 0 || wanted == self->quick_applied) return G_SOURCE_REMOVE;
  if (!gtk_widget_get_visible(GTK_WIDGET(window))) return G_SOURCE_REMOVE;
  self->quick_applied = wanted;
  const gboolean focus = self->quick_focus_pending;
  self->quick_focus_pending = FALSE;
  gint width = 0;
  gint height = 0;
  gtk_window_get_size(window, &width, &height);
  gtk_window_resize(window, width, wanted);
  GdkMonitor* monitor = quick_monitor(window);
  if (g_getenv("HYPRLAND_INSTANCE_SIGNATURE") != nullptr && monitor != nullptr) {
    GdkRectangle geometry;
    gdk_monitor_get_geometry(monitor, &geometry);
    const gint x = geometry.x + (geometry.width - width) / 2;
    const gint y = geometry.y + geometry.height * QUICK_TOP_PERCENT / 100;
    // shown again after a region (`show`): focused as well
    g_autofree gchar* batch = g_strdup_printf(
        "dispatch resizewindowpixel exact %d %d,class:^(%s)$ ; "
        "dispatch movewindowpixel exact %d %d,class:^(%s)$%s%s%s",
        width, wanted, QUICK_APPLICATION_ID, x, y, QUICK_APPLICATION_ID,
        focus ? " ; dispatch focuswindow class:^(" : "",
        focus ? QUICK_APPLICATION_ID : "", focus ? ")$" : "");
    const gchar* argv[] = {"hyprctl", "--batch", batch, nullptr};
    g_spawn_async(nullptr, (gchar**)argv, nullptr,
                  (GSpawnFlags)(G_SPAWN_SEARCH_PATH |
                                G_SPAWN_STDOUT_TO_DEV_NULL |
                                G_SPAWN_STDERR_TO_DEV_NULL),
                  nullptr, nullptr, nullptr, nullptr);
  }
  return G_SOURCE_REMOVE;
}

// `delve/quick` (Delve): `resize <height>` sets the window's height to its
// content's (the width stays; at most 16 times a second), `maxHeight` says
// how tall it may grow; `hide` and `show` take it off the screen while a
// region is cut out (Ú2b) and bring it back. The runner calls the Dart side
// on the same channel: `region` (a later `--quick --region`), `focusOut`.
static void my_application_quick_call(FlMethodChannel* channel,
                                      FlMethodCall* call,
                                      gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  GList* open = gtk_application_get_windows(GTK_APPLICATION(self));
  GtkWindow* window = open != nullptr ? GTK_WINDOW(open->data) : nullptr;
  const gchar* method = fl_method_call_get_name(call);
  g_autoptr(FlMethodResponse) response = nullptr;
  if (window == nullptr) {
    response = FL_METHOD_RESPONSE(
        fl_method_error_response_new("no_window", "no window", nullptr));
  } else if (g_strcmp0(method, "resize") == 0) {
    FlValue* args = fl_method_call_get_args(call);
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_INT) {
      self->quick_wanted =
          CLAMP((gint)fl_value_get_int(args), 40, quick_max_height(window));
      if (self->quick_resize_source == 0) {
        self->quick_resize_source =
            g_timeout_add(60, quick_apply_resize, self);
      }
    }
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (g_strcmp0(method, "maxHeight") == 0) {
    g_autoptr(FlValue) max = fl_value_new_int(quick_max_height(window));
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(max));
  } else if (g_strcmp0(method, "hide") == 0) {
    gtk_widget_hide(GTK_WIDGET(window));
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (g_strcmp0(method, "show") == 0) {
    self->quick_region_start = FALSE;
    gtk_widget_show(GTK_WIDGET(window));
    gtk_window_present(window);
    // mapped again: the window rule places it, the size and the place are
    // applied once more and the window is focused (Hyprland)
    self->quick_applied = 0;
    self->quick_focus_pending = TRUE;
    g_clear_handle_id(&self->quick_resize_source, g_source_remove);
    self->quick_resize_source = g_timeout_add(120, quick_apply_resize, self);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }
  fl_method_call_respond(call, response, nullptr);
}

// Quick ask lost the focus (Delve): the Dart side decides (it closes while
// nothing was asked yet, Ú2b).
static gboolean quick_focus_out_cb(GtkWidget* widget, GdkEvent* event,
                                   gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if (self->quick_channel != nullptr) {
    fl_method_channel_invoke_method(self->quick_channel, "focusOut", nullptr,
                                    nullptr, nullptr, nullptr);
  }
  return FALSE;
}

// The `region` action (Delve): a later `delve --quick --region` asks the
// running Quick ask to cut out a region (Ú2b).
static void my_application_region(GSimpleAction* action, GVariant* parameter,
                                  gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  if (self->quick_channel != nullptr) {
    fl_method_channel_invoke_method(self->quick_channel, "region", nullptr,
                                    nullptr, nullptr, nullptr);
  }
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  // One instance (Delve): a second launch activates this one - its window
  // comes to the front, no second window and no second engine.
  GList* open = gtk_application_get_windows(GTK_APPLICATION(application));
  if (open != nullptr) {
    gtk_window_present(GTK_WINDOW(open->data));
    return;
  }
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));

  // Use a header bar when running in GNOME as this is the common style used
  // by applications and is the setup most users will be using (e.g. Ubuntu
  // desktop).
  // If running on X and not using GNOME then just use a traditional title bar
  // in case the window manager does more exotic layout, e.g. tiling.
  // If running on Wayland assume the header bar will work (may need changing
  // if future cases occur).
  gboolean use_header_bar = TRUE;
#ifdef GDK_WINDOWING_X11
  GdkScreen* screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    const gchar* wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif
  // Hyprland tiles: no client-side title bar (Delve)
  if (g_getenv("HYPRLAND_INSTANCE_SIGNATURE") != nullptr) {
    use_header_bar = FALSE;
  }
  const gchar* title = self->quick ? "Delve - Quick ask" : "Delve";
  if (use_header_bar) {
    GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    gtk_widget_show(GTK_WIDGET(header_bar));
    gtk_header_bar_set_title(header_bar, title);
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  } else {
    gtk_window_set_title(window, title);
  }

  // Quick ask: the palette's width and the field's height; it grows with
  // the answer (`delve/quick` resize), under Hyprland its window rule
  // floats and places it
  if (self->quick) {
    gtk_window_set_default_size(window, 660, 52);
  } else {
    gtk_window_set_default_size(window, 1100, 860);
  }

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  // a chat to open from a later launch (Quick ask's Continue in Delve)
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  g_clear_object(&self->launch);
  self->launch = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)), "delve/launch",
      FL_METHOD_CODEC(codec));

  if (self->quick) {
    g_autoptr(FlStandardMethodCodec) quick_codec =
        fl_standard_method_codec_new();
    g_clear_object(&self->quick_channel);
    self->quick_channel = fl_method_channel_new(
        fl_engine_get_binary_messenger(fl_view_get_engine(view)),
        "delve/quick", FL_METHOD_CODEC(quick_codec));
    fl_method_channel_set_method_call_handler(
        self->quick_channel, my_application_quick_call, self, nullptr);
    g_signal_connect(window, "focus-out-event",
                     G_CALLBACK(quick_focus_out_cb), self);
  }

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// The `open-chat` action (Delve): a later `delve --open-chat <id>` asks the
// running app to open that chat; its window comes to the front.
static void my_application_open_chat(GSimpleAction* action,
                                     GVariant* parameter,
                                     gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  const gchar* id = g_variant_get_string(parameter, nullptr);
  if (self->launch != nullptr && id != nullptr && id[0] != '\0') {
    g_autoptr(FlValue) arg = fl_value_new_string(id);
    fl_method_channel_invoke_method(self->launch, "openChat", arg, nullptr,
                                    nullptr, nullptr);
  }
  GList* open = gtk_application_get_windows(GTK_APPLICATION(self));
  if (open != nullptr) gtk_window_present(GTK_WINDOW(open->data));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);
  // `--open-chat <id>` (Delve): the chat to open (Quick ask's Continue in
  // Delve); the Dart side reads it from its arguments on a first start
  const gchar* chat = nullptr;
  gboolean region = FALSE;
  for (gchar** arg = *arguments + 1; *arg != nullptr; arg++) {
    if (g_strcmp0(*arg, "--open-chat") == 0 && arg[1] != nullptr &&
        chat == nullptr) {
      chat = arg[1];
    }
    // `--quick --region` (Ú2b): Quick ask starts by cutting out a region
    if (g_strcmp0(*arg, "--region") == 0 && self->quick) region = TRUE;
  }

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  const gboolean remote = g_application_get_is_remote(application);
  // the running app opens the chat (its action runs over D-Bus there)
  if (remote && chat != nullptr && chat[0] != '\0') {
    g_action_group_activate_action(G_ACTION_GROUP(application), "open-chat",
                                   g_variant_new_string(chat));
  }
  // a region: the running Quick ask hides itself and cuts it out, then
  // shows itself again – nothing to bring to the front now; a first start
  // stays hidden until then
  if (region) {
    if (remote) {
      g_action_group_activate_action(G_ACTION_GROUP(application), "region",
                                     nullptr);
      *exit_status = 0;
      return TRUE;
    }
    self->quick_region_start = TRUE;
  }
  g_application_activate(application);
  // One instance (Delve): this was a second launch, the running one has been
  // told to show its window. A Wayland compositor may refuse that without an
  // activation token (Hyprland marks the window urgent instead), so under
  // Hyprland the window is focused by its class; errors do not matter.
  if (remote && g_getenv("HYPRLAND_INSTANCE_SIGNATURE") != nullptr) {
    g_autofree gchar* focus = g_strdup_printf(
        "hyprctl dispatch focuswindow class:^(%s)$",
        self->quick ? QUICK_APPLICATION_ID : APPLICATION_ID);
    g_spawn_command_line_async(focus, nullptr);
  }
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);

  // the main window's app opens a chat for a later launch (Delve)
  if (!self->quick) {
    g_autoptr(GSimpleAction) open_chat =
        g_simple_action_new("open-chat", G_VARIANT_TYPE_STRING);
    g_signal_connect(open_chat, "activate",
                     G_CALLBACK(my_application_open_chat), self);
    g_action_map_add_action(G_ACTION_MAP(application), G_ACTION(open_chat));
  } else {
    // Quick ask cuts out a region for a later `--quick --region` (Ú2b)
    g_autoptr(GSimpleAction) region = g_simple_action_new("region", nullptr);
    g_signal_connect(region, "activate", G_CALLBACK(my_application_region),
                     self);
    g_action_map_add_action(G_ACTION_MAP(application), G_ACTION(region));
  }
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_object(&self->launch);
  g_clear_object(&self->quick_channel);
  g_clear_handle_id(&self->quick_resize_source, g_source_remove);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new(gboolean quick) {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name. Quick ask has
  // an id of its own (Delve): a window class for Hyprland's rule, one
  // instance of it beside the main window.
  const gchar* id = quick ? QUICK_APPLICATION_ID : APPLICATION_ID;
  g_set_prgname(id);

  MyApplication* app = MY_APPLICATION(
      g_object_new(my_application_get_type(), "application-id", id, "flags",
                   G_APPLICATION_DEFAULT_FLAGS, nullptr));
  app->quick = quick;
  return app;
}
