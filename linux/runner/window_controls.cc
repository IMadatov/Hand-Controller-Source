#include "window_controls.h"

#include <algorithm>

static constexpr char kChannelName[] = "dev.handcontroller/window";
static constexpr gint kNormalMinWidth = 1024;
static constexpr gint kNormalMinHeight = 680;
static constexpr gint kDefaultNormalWidth = 1280;
static constexpr gint kDefaultNormalHeight = 800;

struct WindowBridgeState {
  GtkWindow* window;
  bool in_overlay;
  bool saved_valid;
  bool saved_maximized;
  gint saved_x;
  gint saved_y;
  gint saved_w;
  gint saved_h;
  bool overlay_pos_saved;
  gint overlay_x;
  gint overlay_y;
};

static GdkRectangle get_workarea(GtkWindow* window) {
  GdkRectangle area = {0, 0, 1920, 1080};
  GdkDisplay* display = gtk_widget_get_display(GTK_WIDGET(window));
  if (display == nullptr) return area;

  GdkMonitor* monitor = nullptr;
  GdkWindow* gdk_win = gtk_widget_get_window(GTK_WIDGET(window));
  if (gdk_win != nullptr) {
    monitor = gdk_display_get_monitor_at_window(display, gdk_win);
  }
  if (monitor == nullptr) {
    monitor = gdk_display_get_primary_monitor(display);
  }
  if (monitor != nullptr) {
    gdk_monitor_get_workarea(monitor, &area);
  }
  return area;
}

static void set_overlay_mode(WindowBridgeState* state,
                             bool enabled,
                             gint width,
                             gint height) {
  GtkWindow* window = state->window;
  if (enabled) {
    const bool entering = !state->in_overlay;
    if (entering) {
      state->saved_maximized = gtk_window_is_maximized(window);
      if (state->saved_maximized) {
        gtk_window_unmaximize(window);
      }
      gtk_window_get_position(window, &state->saved_x, &state->saved_y);
      gtk_window_get_size(window, &state->saved_w, &state->saved_h);
      if (state->saved_w < kNormalMinWidth || state->saved_h < kNormalMinHeight) {
        state->saved_w = kDefaultNormalWidth;
        state->saved_h = kDefaultNormalHeight;
      }
      state->saved_valid = true;
      state->in_overlay = true;
    }

    GdkGeometry geometry = {};
    geometry.min_width = width;
    geometry.min_height = height;
    geometry.max_width = width;
    geometry.max_height = height;
    gtk_window_set_geometry_hints(
        window, nullptr, &geometry,
        static_cast<GdkWindowHints>(GDK_HINT_MIN_SIZE | GDK_HINT_MAX_SIZE));
    gtk_window_set_resizable(window, FALSE);
    gtk_window_resize(window, width, height);
    gtk_window_set_keep_above(window, TRUE);
    gtk_window_stick(window);

    const GdkRectangle area = get_workarea(window);
    constexpr gint kMargin = 24;
    if (entering) {
      const gint target_x = state->overlay_pos_saved
                                ? state->overlay_x
                                : (area.x + area.width - width - kMargin);
      const gint target_y = state->overlay_pos_saved
                                ? state->overlay_y
                                : (area.y + area.height - height - kMargin);
      gtk_window_move(window, target_x, target_y);
    } else {
      gint cur_x = 0, cur_y = 0;
      gtk_window_get_position(window, &cur_x, &cur_y);
      const gint max_y = area.y + area.height - height - kMargin;
      if (cur_y > max_y) {
        gtk_window_move(window, cur_x, std::max(area.y + kMargin, max_y));
      }
    }
  } else if (state->in_overlay) {
    gtk_window_get_position(window, &state->overlay_x, &state->overlay_y);
    state->overlay_pos_saved = true;
    state->in_overlay = false;

    gtk_window_set_keep_above(window, FALSE);
    gtk_window_unstick(window);

    GdkGeometry geometry = {};
    geometry.min_width = kNormalMinWidth;
    geometry.min_height = kNormalMinHeight;
    gtk_window_set_geometry_hints(window, nullptr, &geometry,
                                  GDK_HINT_MIN_SIZE);
    gtk_window_set_resizable(window, TRUE);

    const gint target_w =
        state->saved_valid ? state->saved_w : kDefaultNormalWidth;
    const gint target_h =
        state->saved_valid ? state->saved_h : kDefaultNormalHeight;
    gtk_window_resize(window, target_w, target_h);
    if (state->saved_valid) {
      gtk_window_move(window, state->saved_x, state->saved_y);
      if (state->saved_maximized) {
        gtk_window_maximize(window);
      }
    }
  }
}

// Starts a window move from the pointer's current position.
//
// GTK owns the drag once this is called: it talks to the compositor and the
// window follows the pointer until the button is released. Tracking the
// pointer ourselves and calling gtk_window_move would fight the compositor
// and does not work on Wayland at all.
static void begin_drag(GtkWindow* window) {
  GdkDisplay* display = gtk_widget_get_display(GTK_WIDGET(window));
  GdkSeat* seat = gdk_display_get_default_seat(display);
  GdkDevice* pointer = gdk_seat_get_pointer(seat);
  if (pointer == nullptr) return;

  gint x = 0, y = 0;
  gdk_device_get_position(pointer, nullptr, &x, &y);

  // Button 1 and time 0: the press has already happened on the Flutter side,
  // so this continues the gesture rather than starting a new one.
  gtk_window_begin_move_drag(window, 1, x, y, GDK_CURRENT_TIME);
}

static void method_call_cb(FlMethodChannel* channel,
                           FlMethodCall* method_call,
                           gpointer user_data) {
  WindowBridgeState* state = static_cast<WindowBridgeState*>(user_data);
  GtkWindow* window = state->window;
  const gchar* method = fl_method_call_get_name(method_call);

  g_autoptr(FlMethodResponse) response = nullptr;

  if (g_strcmp0(method, "startDrag") == 0) {
    begin_drag(window);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (g_strcmp0(method, "minimize") == 0) {
    gtk_window_iconify(window);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (g_strcmp0(method, "toggleMaximize") == 0) {
    if (gtk_window_is_maximized(window)) {
      gtk_window_unmaximize(window);
    } else {
      gtk_window_maximize(window);
    }
    // Reports the state AFTER the toggle, so the button can draw the right
    // icon without asking again.
    g_autoptr(FlValue) maximized =
        fl_value_new_bool(gtk_window_is_maximized(window));
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(maximized));
  } else if (g_strcmp0(method, "isMaximized") == 0) {
    g_autoptr(FlValue) maximized =
        fl_value_new_bool(gtk_window_is_maximized(window));
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(maximized));
  } else if (g_strcmp0(method, "setOverlayMode") == 0) {
    bool enabled = false;
    gint width = 320;
    gint height = 236;
    FlValue* args = fl_method_call_get_args(method_call);
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_MAP) {
      FlValue* en_val = fl_value_lookup_string(args, "enabled");
      if (en_val != nullptr && fl_value_get_type(en_val) == FL_VALUE_TYPE_BOOL) {
        enabled = fl_value_get_bool(en_val);
      }
      FlValue* w_val = fl_value_lookup_string(args, "width");
      if (w_val != nullptr && fl_value_get_type(w_val) == FL_VALUE_TYPE_INT) {
        width = static_cast<gint>(fl_value_get_int(w_val));
      }
      FlValue* h_val = fl_value_lookup_string(args, "height");
      if (h_val != nullptr && fl_value_get_type(h_val) == FL_VALUE_TYPE_INT) {
        height = static_cast<gint>(fl_value_get_int(h_val));
      }
    }
    set_overlay_mode(state, enabled, width, height);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (g_strcmp0(method, "close") == 0) {
    gtk_window_close(window);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }

  g_autoptr(GError) error = nullptr;
  if (!fl_method_call_respond(method_call, response, &error)) {
    g_warning("Failed to respond to %s: %s", method, error->message);
  }
}

void window_controls_register(FlView* view, GtkWindow* window) {
  FlEngine* engine = fl_view_get_engine(view);
  FlBinaryMessenger* messenger = fl_engine_get_binary_messenger(engine);

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  FlMethodChannel* channel = fl_method_channel_new(
      messenger, kChannelName, FL_METHOD_CODEC(codec));

  WindowBridgeState* state = g_new0(WindowBridgeState, 1);
  state->window = window;
  g_signal_connect_swapped(window, "destroy", G_CALLBACK(g_free), state);

  // The channel outlives this call and is owned by the engine; the window
  // outlives both. No ref is taken, deliberately — a ref here would keep the
  // window alive past its own close.
  fl_method_channel_set_method_call_handler(channel, method_call_cb, state,
                                            nullptr);
}
