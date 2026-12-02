#pragma once

// The X11 output sink, via the XTest extension.
//
// WHY THIS EXISTS NOW, AFTER uinput_sink SAID NOT TO BOTHER. uinput_sink's
// header tells the true story of the ORIGINAL development machine: GNOME 50,
// Wayland only, no Xorg session reachable at all, and `cpp/tools/xtest_probe`
// proving that on THAT machine XTestFakeMotionEvent returns success and moves
// nothing. That is still true on a Wayland session and always will be --
// XTest is an X11 extension, and Wayland compositors that expose Xwayland do
// not wire a pointer-warp request on the wire protocol through to the real
// compositor input stack the way a genuine X server does.
//
// This machine is different and it matters: $XDG_SESSION_TYPE=x11,
// $DISPLAY=:0, $WAYLAND_DISPLAY empty -- a real Xorg session, not Xwayland
// under a Wayland compositor. Re-running xtest_probe here (after moving the
// cursor off the screen edge, which was the probe's one bug -- see the
// comment in Create() below) gave `RESULT: XTest ACTUALLY MOVES THE CURSOR`.
// On a session where the extension is real, there is no reason to keep
// refusing it, and it has one advantage uinput does not: X11 lets any client
// inject input with no permission at all, so there is no /dev/uinput
// udev-rule setup step. --sink uinput remains the one that also works on
// Wayland; this is the one with zero setup on X11.
//
// Nothing is linked, same rule as uinput_sink and the probe it was copied
// from: libX11 and libXtst are dlopen'd, not linked, so hc_platform's
// CMakeLists gains no new target_link_libraries. See cpp/tools/xtest_probe.cpp
// for the pattern this file follows for the subset of the API it dlsym's.
//
// Create() does NOT trust XTestQueryExtension's answer, for the same reason
// the probe does not: it is exactly the signal that lied on the Wayland
// machine. It empirically moves the pointer a measured amount and reads it
// back via XQueryPointer before declaring the sink available, and restores
// the original position either way.

#include <memory>
#include <string>

#include "hc/command.hpp"
#include "hc/output_sink.hpp"

namespace hc {

#ifdef __linux__

class XtestSink : public IOutputSink {
 public:
  // Opens the default X display, loads libX11/libXtst via dlopen, and proves
  // XTest actually moves the pointer before returning anything.
  //
  // Returns nullptr and writes a human-readable reason to `error` when:
  //   - libX11.so.6 or libXtst.so.6 cannot be dlopen'd,
  //   - any required symbol cannot be dlsym'd,
  //   - XOpenDisplay(nullptr) returns null (no X server reachable -- the
  //     expected failure on a Wayland-only session; the message points at
  //     --sink uinput),
  //   - XTestQueryExtension reports the extension absent, or
  //   - the empirical move-and-read-back check fails: XTest reported success
  //     but the pointer did not land where it was sent (the Wayland trap,
  //     possibly reachable here too via Xwayland -- so it is checked even
  //     though this machine is a real Xorg session).
  static std::unique_ptr<XtestSink> Create(std::string& error);

  // Releases every held key and button, then closes the display connection.
  ~XtestSink() override;

  XtestSink(const XtestSink&) = delete;
  XtestSink& operator=(const XtestSink&) = delete;

  void Send(const Command& command) override;

  void ReleaseAll() override;

  bool Available() const override { return available_; }

 private:
  // Opaque function-pointer table resolved once in Create(). Defined in the
  // .cpp so this header names no X11 type beyond the three minimal typedefs
  // every dlopen-based translation unit in this project repeats rather than
  // including <X11/Xlib.h>.
  struct Api;

  XtestSink(std::unique_ptr<Api> api, void* x11_handle, void* xtst_handle,
            int screen_width, int screen_height);

  void MoveAbsolute(const ht::Point2& delta);
  void Scroll(const ht::Point2& delta);
  void ClickOnce(MouseButton button);
  void KeyDown(Key key);
  void KeyUp(Key key);

  std::unique_ptr<Api> api_;
  void* x11_handle_;
  void* xtst_handle_;

  int screen_width_;
  int screen_height_;
  bool available_;

  // Leftover sub-pixel motion and wheel notches, carried to the next frame.
  // Mirrors uinput_sink's residual_x_/residual_y_/residual_wheel_ exactly --
  // see that header's comment on why this is not an optimisation.
  float residual_x_ = 0.0f;
  float residual_y_ = 0.0f;
  float residual_wheel_ = 0.0f;

  // Press order, not a set, so ReleaseAll's output order is deterministic.
  // Mirrors uinput_sink's held_keys_/kMaxHeld/held_key_count_.
  static constexpr int kMaxHeld = 16;
  Key held_keys_[kMaxHeld]{};
  int held_key_count_ = 0;
};

#endif  // __linux__

}  // namespace hc
