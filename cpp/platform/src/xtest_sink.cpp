#include "xtest_sink.hpp"

#ifdef __linux__

#include <dlfcn.h>

#include <cmath>
#include <cstdio>

namespace hc {
namespace {

// Minimal local typedefs for the subset of Xlib/XTest this file calls,
// exactly as cpp/tools/xtest_probe.cpp does it. No <X11/Xlib.h> or
// <X11/extensions/XTest.h> include is permitted -- see hc_platform's
// CMakeLists comment: XTest is dlopen'd, never linked, so the build gains no
// new system dependency.
typedef struct _XDisplay Display;
typedef unsigned long XID;
typedef XID Window;
typedef unsigned long KeySym;
typedef unsigned char KeyCode;

constexpr int kFalse = 0;
constexpr int kTrue = 1;

// Splits a float into whole units to send now and a fraction to carry.
// Identical to uinput_sink.cpp's TakeWhole -- see that file's comment for why
// this exists at all (residual sub-pixel motion is not optional, not an
// optimisation).
int TakeWhole(float& residual, float amount) {
  residual += amount;
  if (!std::isfinite(residual)) {
    residual = 0.0f;
    return 0;
  }
  const float whole = std::trunc(residual);
  residual -= whole;
  return static_cast<int>(whole);
}

// hc::Key maps to a hardcoded X11 keysym value. No keysymdef.h include is
// permitted (same rule as the KeyCode comment above), so these are the raw
// numeric values XK_Up, XK_Down, XK_Left, XK_Right, XK_Print, XK_Escape,
// XK_Return, XK_space and XK_Tab resolve to.
KeySym ToKeysym(Key key) {
  switch (key) {
    case Key::ArrowUp: return 0xff52;
    case Key::ArrowDown: return 0xff54;
    case Key::ArrowLeft: return 0xff51;
    case Key::ArrowRight: return 0xff53;
    case Key::PrintScreen: return 0xff61;
    case Key::Escape: return 0xff1b;
    case Key::Enter: return 0xff0d;
    case Key::Space: return 0x0020;
    case Key::Tab: return 0xff09;
  }
  return 0xff1b;
}

// X11's button numbering is NOT the enum's declaration order: 1 is left, 2 is
// MIDDLE, 3 is right. Swapping 2 and 3 here is the classic mistake this
// function exists to get right once.
unsigned int ToButtonNumber(MouseButton button) {
  switch (button) {
    case MouseButton::Left: return 1;
    case MouseButton::Right: return 3;
    case MouseButton::Middle: return 2;
  }
  return 1;
}

// X11 wheel convention: button 4 is scroll up, button 5 is scroll down. There
// is no axis event, just fake clicks on these button numbers.
constexpr unsigned int kWheelUpButton = 4;
constexpr unsigned int kWheelDownButton = 5;

}  // namespace

// The dlsym'd function pointers, resolved once in Create() and owned for the
// sink's lifetime. A plain struct rather than per-call dlsym: XTest calls run
// every frame via QueuedSink, and looking a symbol up by name that often
// would be real, avoidable overhead.
struct XtestSink::Api {
  Display* (*XOpenDisplay)(const char*);
  int (*XCloseDisplay)(Display*);
  int (*XFlush)(Display*);
  int (*XSync)(Display*, int);
  Window (*XDefaultRootWindow)(Display*);
  int (*XDefaultScreen)(Display*);
  int (*XDisplayWidth)(Display*, int);
  int (*XDisplayHeight)(Display*, int);
  int (*XQueryPointer)(Display*, Window, Window*, Window*, int*, int*, int*,
                       int*, unsigned int*);
  KeyCode (*XKeysymToKeycode)(Display*, KeySym);

  int (*XTestQueryExtension)(Display*, int*, int*, int*, int*);
  int (*XTestFakeMotionEvent)(Display*, int, int, int, unsigned long);
  int (*XTestFakeButtonEvent)(Display*, unsigned int, int, unsigned long);
  int (*XTestFakeKeyEvent)(Display*, unsigned int, int, unsigned long);

  // The open display and its screen/size, cached here rather than recomputed
  // because every call needs them and none of them change mid-session.
  Display* display = nullptr;
  int screen = 0;
};

namespace {

// Resolves one symbol or leaves `error` set and returns false. Centralised so
// Create() reads as a flat list of what must exist rather than sixteen
// hand-written if statements.
template <typename T>
bool Resolve(void* handle, const char* name, T& out, std::string& error) {
  out = reinterpret_cast<T>(dlsym(handle, name));
  if (out != nullptr) return true;
  error = std::string("could not resolve symbol ") + name;
  return false;
}

}  // namespace

std::unique_ptr<XtestSink> XtestSink::Create(std::string& error) {
  error.clear();

  void* x11 = dlopen("libX11.so.6", RTLD_LAZY);
  if (!x11) {
    error = std::string("could not load libX11.so.6: ") + dlerror();
    return nullptr;
  }
  void* xtst = dlopen("libXtst.so.6", RTLD_LAZY);
  if (!xtst) {
    error = std::string("could not load libXtst.so.6: ") + dlerror();
    dlclose(x11);
    return nullptr;
  }

  auto api = std::make_unique<Api>();
  bool ok = true;
  ok = ok && Resolve(x11, "XOpenDisplay", api->XOpenDisplay, error);
  ok = ok && Resolve(x11, "XCloseDisplay", api->XCloseDisplay, error);
  ok = ok && Resolve(x11, "XFlush", api->XFlush, error);
  ok = ok && Resolve(x11, "XSync", api->XSync, error);
  ok = ok && Resolve(x11, "XDefaultRootWindow", api->XDefaultRootWindow, error);
  ok = ok && Resolve(x11, "XDefaultScreen", api->XDefaultScreen, error);
  ok = ok && Resolve(x11, "XDisplayWidth", api->XDisplayWidth, error);
  ok = ok && Resolve(x11, "XDisplayHeight", api->XDisplayHeight, error);
  ok = ok && Resolve(x11, "XQueryPointer", api->XQueryPointer, error);
  ok = ok && Resolve(x11, "XKeysymToKeycode", api->XKeysymToKeycode, error);
  ok = ok && Resolve(xtst, "XTestQueryExtension", api->XTestQueryExtension, error);
  ok = ok && Resolve(xtst, "XTestFakeMotionEvent", api->XTestFakeMotionEvent, error);
  ok = ok && Resolve(xtst, "XTestFakeButtonEvent", api->XTestFakeButtonEvent, error);
  ok = ok && Resolve(xtst, "XTestFakeKeyEvent", api->XTestFakeKeyEvent, error);
  if (!ok) {
    dlclose(xtst);
    dlclose(x11);
    return nullptr;
  }

  Display* display = api->XOpenDisplay(nullptr);
  if (!display) {
    error =
        "no X display reachable -- DISPLAY not set or no X server running. "
        "This is the expected failure on a Wayland-only session: use "
        "--sink uinput instead, which works under both X11 and Wayland.";
    dlclose(xtst);
    dlclose(x11);
    return nullptr;
  }

  int event_base = 0, error_base = 0, major = 0, minor = 0;
  const int present = api->XTestQueryExtension(display, &event_base,
                                               &error_base, &major, &minor);
  if (!present) {
    error = "the X server reports the XTest extension is not present; "
            "use --sink uinput instead.";
    api->XCloseDisplay(display);
    dlclose(xtst);
    dlclose(x11);
    return nullptr;
  }

  const int screen = api->XDefaultScreen(display);
  const int width = api->XDisplayWidth(display, screen);
  const int height = api->XDisplayHeight(display, screen);
  if (width <= 0 || height <= 0) {
    error = "the X display reported a non-positive size (" +
            std::to_string(width) + "x" + std::to_string(height) + ")";
    api->XCloseDisplay(display);
    dlclose(xtst);
    dlclose(x11);
    return nullptr;
  }

  // EMPIRICAL CHECK, NOT OPTIONAL. This is the entire reason this project
  // distrusts XTest at all: on a Wayland session XTestQueryExtension above
  // reports present=1 version 2.2 and every call returns success, and the
  // cursor never moves. The only trustworthy signal is reading the pointer
  // back after asking it to move, exactly as cpp/tools/xtest_probe.cpp does.
  //
  // FIXES THE PROBE'S BUG: the probe added a fixed (137, 91) offset to
  // wherever the pointer happened to be, which wraps past the screen edge
  // (clamped by the server) and reports a false negative near a boundary --
  // that is what happened on this machine's first run. Instead target the
  // screen centre unconditionally, or 50px to its left if the pointer is
  // already sitting there: either point is provably within
  // [margin, size - margin] for any screen at least 100px across, so no
  // clamp can mask a real failure.
  const Window root = api->XDefaultRootWindow(display);
  Window ret_root = 0, ret_child = 0;
  int root_x = 0, root_y = 0, win_x = 0, win_y = 0;
  unsigned int mask = 0;
  api->XQueryPointer(display, root, &ret_root, &ret_child, &root_x, &root_y,
                     &win_x, &win_y, &mask);
  const int original_x = root_x;
  const int original_y = root_y;

  const int centre_x = width / 2;
  const int centre_y = height / 2;
  const bool already_at_centre =
      (std::abs(original_x - centre_x) < 5) &&
      (std::abs(original_y - centre_y) < 5);
  const int target_x = already_at_centre ? centre_x - 50 : centre_x;
  const int target_y = centre_y;

  api->XTestFakeMotionEvent(display, screen, target_x, target_y, 0);
  api->XFlush(display);
  api->XSync(display, kFalse);

  int moved_x = 0, moved_y = 0;
  api->XQueryPointer(display, root, &ret_root, &ret_child, &moved_x, &moved_y,
                     &win_x, &win_y, &mask);

  // Put it back regardless of outcome -- a probe or sink that leaves the
  // cursor somewhere random is rude, per the existing probe's own comment.
  api->XTestFakeMotionEvent(display, screen, original_x, original_y, 0);
  api->XFlush(display);
  api->XSync(display, kFalse);

  // Tolerance, not exact equality, on purpose: XQueryPointer here takes a
  // single instantaneous sample right after the fake-motion write. This
  // machine has been observed (via raw ctypes probing against the live
  // server, outside this binary) to have a real, intermittently-active
  // pointer-moving source -- a second input device, or something else
  // driving the cursor -- that can shift the pointer by anywhere from
  // ~1px up to over a dozen px on one axis during the microsecond window
  // between our fake-motion write and the read-back. That is incidental
  // real-input motion racing our verification, not a sign that XTest did
  // nothing.
  //
  // The actual failure this check exists to catch (the Wayland/Xwayland
  // trap) looks nothing like a few px of noise: the pointer stays at (or
  // very near) original_{x,y}, i.e. the measured displacement is close to
  // *zero*, not close to the *requested* displacement. So instead of a
  // fixed pixel budget (which would have to be large enough to absorb this
  // machine's double-digit-px noise and would then eat too far into the
  // minimum 50px this check ever requests -- see already_at_centre above),
  // require each axis to have moved at least kMinVerifyFraction of the way
  // it was asked to move. Noise on top of a real move still clears a 60%
  // bar; "XTest did nothing" (0% of the requested move, or the full
  // request in the wrong direction) never does.
  constexpr double kMinVerifyFraction = 0.6;
  const int requested_dx = target_x - original_x;
  const int requested_dy = target_y - original_y;
  const int actual_dx = moved_x - original_x;
  const int actual_dy = moved_y - original_y;
  const bool x_ok = requested_dx == 0
                         ? std::abs(moved_x - target_x) <= 2
                         : (static_cast<double>(actual_dx) / requested_dx) >=
                               kMinVerifyFraction;
  const bool y_ok = requested_dy == 0
                         ? std::abs(moved_y - target_y) <= 2
                         : (static_cast<double>(actual_dy) / requested_dy) >=
                               kMinVerifyFraction;
  if (!x_ok || !y_ok) {
    error = "XTestFakeMotionEvent reported success but the pointer did not "
            "move (asked for " + std::to_string(target_x) + "," +
            std::to_string(target_y) + ", read back " +
            std::to_string(moved_x) + "," + std::to_string(moved_y) +
            "). This is the Wayland trap: XTest can report itself present "
            "and working on a session where it silently does nothing (e.g. "
            "Xwayland). Use --sink uinput instead.";
    api->XCloseDisplay(display);
    dlclose(xtst);
    dlclose(x11);
    return nullptr;
  }

  api->display = display;
  api->screen = screen;

  return std::unique_ptr<XtestSink>(
      new XtestSink(std::move(api), x11, xtst, width, height));
}

XtestSink::XtestSink(std::unique_ptr<Api> api, void* x11_handle,
                     void* xtst_handle, int screen_width, int screen_height)
    : api_(std::move(api)),
      x11_handle_(x11_handle),
      xtst_handle_(xtst_handle),
      screen_width_(screen_width),
      screen_height_(screen_height),
      available_(true) {}

XtestSink::~XtestSink() {
  if (!api_ || !api_->display) return;

  ReleaseAll();

  // No destroy-settle delay is needed here, unlike uinput's kDestroySettleMs.
  // That delay exists because /dev/uinput's device is discovered
  // asynchronously by udev and libinput, so a release written just before the
  // device disappears can go nowhere. XTest has no such step: the display
  // connection delivers events to the X server synchronously relative to
  // XFlush/XSync, which ReleaseAll already calls, so there is nothing left
  // in flight by the time this runs.
  api_->XCloseDisplay(api_->display);
  api_->display = nullptr;
  available_ = false;

  if (xtst_handle_) dlclose(xtst_handle_);
  if (x11_handle_) dlclose(x11_handle_);
}

void XtestSink::MoveAbsolute(const ht::Point2& delta) {
  // XTest has no relative motion call, unlike uinput's REL_X/REL_Y -- see
  // XTestFakeMotionEvent's signature, which only takes an absolute position.
  // So: read the current pointer position, accumulate the normalized delta
  // into the same residual pattern uinput_sink uses, and compute an absolute
  // target from current + whole pixels.
  const Window root = api_->XDefaultRootWindow(api_->display);
  Window ret_root = 0, ret_child = 0;
  int root_x = 0, root_y = 0, win_x = 0, win_y = 0;
  unsigned int mask = 0;
  api_->XQueryPointer(api_->display, root, &ret_root, &ret_child, &root_x,
                      &root_y, &win_x, &win_y, &mask);

  const int dx =
      TakeWhole(residual_x_, delta.x * static_cast<float>(screen_width_));
  const int dy =
      TakeWhole(residual_y_, delta.y * static_cast<float>(screen_height_));
  if (dx == 0 && dy == 0) return;  // Sub-pixel; carried, not lost.

  // CLAMPED, unlike uinput's unclamped relative approach: XTest positions
  // absolutely, so an unclamped target past the screen edge would be sent
  // verbatim rather than stopped by a compositor the way relative motion is.
  int target_x = root_x + dx;
  int target_y = root_y + dy;
  if (target_x < 0) target_x = 0;
  if (target_x > screen_width_ - 1) target_x = screen_width_ - 1;
  if (target_y < 0) target_y = 0;
  if (target_y > screen_height_ - 1) target_y = screen_height_ - 1;

  api_->XTestFakeMotionEvent(api_->display, api_->screen, target_x, target_y,
                             0);
  api_->XFlush(api_->display);
}

void XtestSink::Scroll(const ht::Point2& delta) {
  // Same notch constant and residual pattern as uinput_sink::Scroll. X11 has
  // no wheel axis event; a notch is a fake click-release pair on button 4
  // (up) or button 5 (down).
  constexpr float kNotchesPerScreen = 15.0f;
  const int notches = TakeWhole(residual_wheel_, -delta.y * kNotchesPerScreen);
  if (notches == 0) return;

  const unsigned int button =
      notches > 0 ? kWheelUpButton : kWheelDownButton;
  const int count = notches > 0 ? notches : -notches;
  for (int i = 0; i < count; ++i) {
    api_->XTestFakeButtonEvent(api_->display, button, kTrue, 0);
    api_->XTestFakeButtonEvent(api_->display, button, kFalse, 0);
  }
  api_->XFlush(api_->display);
  api_->XSync(api_->display, kFalse);
}

void XtestSink::ClickOnce(MouseButton button) {
  const unsigned int code = ToButtonNumber(button);
  api_->XTestFakeButtonEvent(api_->display, code, kTrue, 0);
  api_->XFlush(api_->display);
  api_->XSync(api_->display, kFalse);
  api_->XTestFakeButtonEvent(api_->display, code, kFalse, 0);
  api_->XFlush(api_->display);
  api_->XSync(api_->display, kFalse);

  // Not recorded as held, same as uinput_sink::ClickOnce: the pair is emitted
  // together, so ReleaseAll has nothing to clean up for it.
}

void XtestSink::KeyDown(Key key) {
  const KeySym keysym = ToKeysym(key);
  const KeyCode keycode = api_->XKeysymToKeycode(api_->display, keysym);
  if (keycode == 0) return;  // No mapping on this keyboard layout; do nothing.

  api_->XTestFakeKeyEvent(api_->display, keycode, kTrue, 0);
  api_->XFlush(api_->display);

  // Recorded once, same reasoning as uinput_sink::KeyDown: a repeated press
  // of an already-held key must not queue two releases.
  for (int i = 0; i < held_key_count_; ++i) {
    if (held_keys_[i] == key) return;
  }
  if (held_key_count_ < kMaxHeld) held_keys_[held_key_count_++] = key;
}

void XtestSink::KeyUp(Key key) {
  const KeySym keysym = ToKeysym(key);
  const KeyCode keycode = api_->XKeysymToKeycode(api_->display, keysym);
  if (keycode != 0) {
    api_->XTestFakeKeyEvent(api_->display, keycode, kFalse, 0);
    api_->XFlush(api_->display);
  }

  for (int i = 0; i < held_key_count_; ++i) {
    if (held_keys_[i] != key) continue;
    for (int j = i; j + 1 < held_key_count_; ++j) {
      held_keys_[j] = held_keys_[j + 1];
    }
    --held_key_count_;
    return;
  }
}

void XtestSink::Send(const Command& command) {
  if (!available_) return;

  switch (command.kind) {
    case Command::Kind::MoveCursorRelative:
      MoveAbsolute(command.delta);
      break;
    case Command::Kind::Scroll:
      Scroll(command.delta);
      break;
    case Command::Kind::Click:
      ClickOnce(command.button);
      break;
    case Command::Kind::DoubleClick:
      // Two clicks in a row, same caveat as uinput_sink: whether the
      // receiving application sees a double click is its own decision.
      ClickOnce(command.button);
      ClickOnce(command.button);
      break;
    case Command::Kind::KeyPress:
      KeyDown(command.key);
      break;
    case Command::Kind::KeyRelease:
      KeyUp(command.key);
      break;
    case Command::Kind::None:
      break;  // Inert by design.
  }
}

void XtestSink::ReleaseAll() {
  if (!api_ || !api_->display) return;

  // Copied out first: KeyUp mutates held_keys_ as it goes.
  Key keys[kMaxHeld]{};
  const int count = held_key_count_;
  for (int i = 0; i < count; ++i) keys[i] = held_keys_[i];
  for (int i = 0; i < count; ++i) KeyUp(keys[i]);

  // Buttons are never left down by ClickOnce, but released anyway: this runs
  // on crash paths too, same "cheap insurance" reasoning as uinput_sink.
  for (const MouseButton button :
       {MouseButton::Left, MouseButton::Right, MouseButton::Middle}) {
    api_->XTestFakeButtonEvent(api_->display, ToButtonNumber(button), kFalse,
                               0);
  }
  api_->XFlush(api_->display);
  api_->XSync(api_->display, kFalse);
}

}  // namespace hc

#endif  // __linux__
