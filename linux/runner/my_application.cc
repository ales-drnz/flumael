#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif
#ifdef GDK_WINDOWING_WAYLAND
#include <gdk/gdkwayland.h>
#endif

#include "flutter/generated_plugin_registrant.h"

// The header bar icon's size, GTK_ICON_SIZE_LARGE_TOOLBAR's. Scaled by the
// widget's scale factor before loading, so HiDPI gets real pixels.
static constexpr int kHeaderIconSize = 24;

struct _MyApplication {
  GtkApplication parent_instance;
  char **dart_entrypoint_arguments;

  // The app's own link it was last opened with, until Dart takes it
  // (lib/shared/services/app_links.dart), and the channel that says so.
  char *link;
  FlMethodChannel *links;

  // Whether the window can be seen (watch_sight), and the channel on which
  // Flutter hears it.
  FlBasicMessageChannel *lifecycle;
  GtkWidget *window;
  guint sight_timer;
  gboolean asked_to_paint;
  gboolean out_of_sight;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Draws the light or the dark icon in the header bar, whichever goes with the
// desktop theme: its text is light on a dark bar. Runs again when the theme or
// the scale changes. The taskbar's icon is the desktop entry's and stays light.
static void update_header_icon(GtkWidget *icon, gpointer unused) {
  GtkStyleContext *style = gtk_widget_get_style_context(icon);
  GdkRGBA text;
  gtk_style_context_get_color(style, gtk_style_context_get_state(style), &text);
  const gboolean dark =
      0.2126 * text.red + 0.7152 * text.green + 0.0722 * text.blue > 0.5;

  g_autofree gchar *exe_path = g_file_read_link("/proc/self/exe", nullptr);
  if (exe_path == nullptr) return;
  g_autofree gchar *exe_dir = g_path_get_dirname(exe_path);
  g_autofree gchar *path =
      g_build_filename(exe_dir, "data", "icons",
                       dark ? "header-dark.png" : "header-light.png", nullptr);

  const gint scale = gtk_widget_get_scale_factor(icon);
  g_autoptr(GError) error = nullptr;
  g_autoptr(GdkPixbuf) pixbuf = gdk_pixbuf_new_from_file_at_size(
      path, kHeaderIconSize * scale, kHeaderIconSize * scale, &error);
  if (pixbuf == nullptr) {
    g_warning("Failed to load the header bar icon %s: %s", path, error->message);
    return;
  }
  cairo_surface_t *surface =
      gdk_cairo_surface_create_from_pixbuf(pixbuf, scale, nullptr);
  gtk_image_set_from_surface(GTK_IMAGE(icon), surface);
  cairo_surface_destroy(surface);
}

static void header_icon_scale_cb(GtkWidget *icon, GParamSpec *pspec,
                                 gpointer unused) {
  update_header_icon(icon, nullptr);
}

#ifdef GDK_WINDOWING_WAYLAND
// How often the window is looked for, in seconds.
static constexpr guint kSightInterval = 3;

static void send_lifecycle(MyApplication *self, const gchar *state) {
  g_autoptr(FlValue) value = fl_value_new_string(state);
  fl_basic_message_channel_send(self->lifecycle, value, nullptr, nullptr,
                                nullptr);
}

// The window was painted: it is in sight, or it is again.
static gboolean painted_cb(MyApplication *self, cairo_t *cr,
                           GtkWidget *window) {
  self->asked_to_paint = FALSE;
  if (self->out_of_sight) {
    self->out_of_sight = FALSE;
    send_lifecycle(self, gtk_window_is_active(GTK_WINDOW(window))
                             ? "AppLifecycleState.resumed"
                             : "AppLifecycleState.inactive");
  }
  return FALSE;
}

static gboolean look_for_sight_cb(gpointer user_data) {
  MyApplication *self = MY_APPLICATION(user_data);
  if (self->asked_to_paint) {
    // Said again each time: Flutter's own word on the focus may have come
    // after it.
    self->out_of_sight = TRUE;
    send_lifecycle(self, "AppLifecycleState.hidden");
  } else {
    self->asked_to_paint = TRUE;
    gtk_widget_queue_draw_area(self->window, 0, 0, 1, 1);
  }
  return G_SOURCE_CONTINUE;
}

static void window_destroyed_cb(MyApplication *self) {
  g_clear_handle_id(&self->sight_timer, g_source_remove);
  self->window = nullptr;
}

// On Wayland GTK 3 does not know that a window is minimised, on another
// desktop or behind a lock, and Flutter would go on drawing it 60 times a
// second for nobody. The compositor asks such a window for no frame, though:
// so one point of it is painted every few seconds, and where that has not
// happened by the next time the window is out of sight.
static void watch_sight(MyApplication *self, GtkWidget *window) {
  if (self->sight_timer != 0 ||
      !GDK_IS_WAYLAND_DISPLAY(gtk_widget_get_display(window))) {
    return;
  }
  self->window = window;
  g_signal_connect_object(window, "draw", G_CALLBACK(painted_cb), self,
                          G_CONNECT_SWAPPED);
  g_signal_connect_object(window, "destroy", G_CALLBACK(window_destroyed_cb),
                          self, G_CONNECT_SWAPPED);
  self->sight_timer =
      g_timeout_add_seconds(kSightInterval, look_for_sight_cb, self);
}
#endif

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication *self, FlView *view) {
  GtkWidget *window = gtk_widget_get_toplevel(GTK_WIDGET(view));
  gtk_widget_show(window);
#ifdef GDK_WINDOWING_WAYLAND
  watch_sight(self, window);
#endif
}

// Dart asks for the link that waits, once.
static void links_method_call_cb(FlMethodChannel *channel,
                                 FlMethodCall *method_call,
                                 gpointer user_data) {
  MyApplication *self = MY_APPLICATION(user_data);
  g_autoptr(FlMethodResponse) response = nullptr;
  if (g_strcmp0(fl_method_call_get_name(method_call), "take") == 0) {
    g_autoptr(FlValue) link = self->link != nullptr
                                  ? fl_value_new_string(self->link)
                                  : fl_value_new_null();
    g_clear_pointer(&self->link, g_free);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(link));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }
  fl_method_call_respond(method_call, response, nullptr);
}

// The "link" action: this launch's link, or one of a second launch, which
// hands it over and ends.
static void link_activated_cb(GSimpleAction *action, GVariant *parameter,
                              gpointer user_data) {
  MyApplication *self = MY_APPLICATION(user_data);
  g_free(self->link);
  self->link = g_variant_dup_string(parameter, nullptr);
  if (self->links != nullptr) {
    fl_method_channel_invoke_method(self->links, "link", nullptr, nullptr,
                                    nullptr, nullptr);
  }
}

// Implements GApplication::activate.
static void my_application_activate(GApplication *application) {
  MyApplication *self = MY_APPLICATION(application);

  // A second launch: the window that is open comes forward. One still hidden
  // is shown by its first frame.
  GList *windows = gtk_application_get_windows(GTK_APPLICATION(application));
  if (windows != nullptr) {
    GtkWindow *open = GTK_WINDOW(windows->data);
    if (gtk_widget_get_visible(GTK_WIDGET(open))) gtk_window_present(open);
    return;
  }

  GtkWindow *window =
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
  GdkScreen *screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    const gchar *wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif
  if (use_header_bar) {
    GtkHeaderBar *header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    // Showing the window does not show its title bar: without this there are
    // no title and no window buttons.
    gtk_widget_show(GTK_WIDGET(header_bar));
    gtk_header_bar_set_title(header_bar, "Flumael");
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    // GtkHeaderBar shows no app icon by default, and a client-side-decorated
    // Wayland window has no other way to show one in its own title bar.
    GtkWidget *app_icon = gtk_image_new();
    gtk_header_bar_pack_start(header_bar, app_icon);
    // A child packed into the header bar is not visible until explicitly
    // shown — showing the toplevel does not recurse into custom children
    // (only gtk_widget_show_all would, which the runner deliberately avoids).
    gtk_widget_show(app_icon);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
    g_signal_connect(app_icon, "style-updated", G_CALLBACK(update_header_icon),
                     nullptr);
    g_signal_connect(app_icon, "notify::scale-factor",
                     G_CALLBACK(header_icon_scale_cb), nullptr);
    update_header_icon(app_icon, nullptr);
  } else {
    gtk_window_set_title(window, "Flumael");
  }

  // Name-based window icon — consumed by X11 server-side title bars, the
  // window switcher (alt-tab), and any WM reading the icon name. On Wayland
  // the compositor already resolves the icon via the app_id → .desktop file.
  gtk_window_set_icon_name(window, APPLICATION_ID);

  gtk_window_set_default_size(window, 1280, 720);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView *view = fl_view_new(project);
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

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->links = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "flumael/links", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->links, links_method_call_cb,
                                            self, nullptr);

  g_autoptr(FlStringCodec) words = fl_string_codec_new();
  self->lifecycle = fl_basic_message_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "flutter/lifecycle", FL_MESSAGE_CODEC(words));

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication *application,
                                                  gchar ***arguments,
                                                  int *exit_status) {
  MyApplication *self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  // Where another copy runs, both go to it: this one opens nothing.
  g_application_activate(application);
  for (char **argument = self->dart_entrypoint_arguments; *argument != nullptr;
       argument++) {
    if (g_str_has_prefix(*argument, "flumael://") &&
        g_utf8_validate(*argument, -1, nullptr)) {
      g_action_group_activate_action(G_ACTION_GROUP(application), "link",
                                     g_variant_new_string(*argument));
      break;
    }
  }
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication *application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication *application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject *object) {
  MyApplication *self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_pointer(&self->link, g_free);
  g_clear_object(&self->links);
  g_clear_handle_id(&self->sight_timer, g_source_remove);
  g_clear_object(&self->lifecycle);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass *klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication *self) {
  g_autoptr(GSimpleAction) link =
      g_simple_action_new("link", G_VARIANT_TYPE_STRING);
  g_signal_connect(link, "activate", G_CALLBACK(link_activated_cb), self);
  g_action_map_add_action(G_ACTION_MAP(self), G_ACTION(link));
}

MyApplication *my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  // One copy at a time: the data's folders follow the id, so two would write
  // the same database. A second launch goes to the first. No flag at all: its
  // name changed in GLib 2.74, and the old one warns.
  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     static_cast<GApplicationFlags>(0), nullptr));
}
