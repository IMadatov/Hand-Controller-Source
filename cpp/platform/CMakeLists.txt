# hc_platform — the per-system layer. The only layer in the project allowed
# to link OpenCV. X11/XTest is never LINKED at all -- see xtest_sink.hpp --
# it is dlopen'd at runtime, same rule as uinput. SendInput is the one real
# system dependency reserved for later, behind #ifdef _WIN32.
#
# Its single responsibility is platform effects: get frames in from a real
# device, put pixels out on a real screen, and (from the phase 2 injection
# tasks) put events out to a real OS. It holds no logic of its own. Deciding
# what a gesture means and what command it maps to happens below, in portable
# code, so that there is exactly one copy of that decision rather than one
# per operating system.
#
# A reader looking for "where does Linux differ from Windows" should find the
# answer entirely inside this directory.
add_library(hc_platform STATIC
  src/opencv_frame_source.cpp
  src/overlay.cpp
  # Windows only, and empty on every other platform: the whole file sits
  # behind #ifdef _WIN32, so here it compiles to nothing at all. Listed
  # anyway, because a source file excluded by CMake is a file nobody
  # remembers exists.
  src/sendinput_sink.cpp
  # Linux only, behind #ifdef __linux__ for the same reason. This is the one
  # injection backend verified to actually work on the development machine --
  # see uinput_sink.hpp for why it is uinput and not XTest.
  src/uinput_sink.cpp
  # Linux only, behind #ifdef __linux__. Dlopen's libX11/libXtst at runtime --
  # see xtest_sink.hpp for why that is safe to build everywhere once XTest's
  # Wayland failure mode is checked for empirically rather than trusted.
  src/xtest_sink.cpp
)

# PUBLIC: targets linking hc_platform include its headers by plain name
# (e.g. "overlay.hpp").
target_include_directories(hc_platform PUBLIC
  ${CMAKE_CURRENT_SOURCE_DIR}/src
)

# hc_control (inheriting hc_base and ht::core), not ht::ort: the overlay draws
# HandObservations and the frame source produces Frames, and neither needs an
# inference runtime. The backend is the executable's concern, not the platform
# layer's.
#
# hc::opencv is PUBLIC because cv::VideoCapture and cv::Mat appear as members
# in OpenCvFrameSource's and Overlay's headers.
# hc_control for IOutputSink and Command, which the Windows sink implements.
# The direction is the permitted one: platform sits ABOVE control and may
# depend on it, never the reverse -- hc_control asserts that itself.
target_link_libraries(hc_platform PUBLIC hc_control hc::opencv)

# No hc_assert_no_forbidden_deps here: OpenCV is this layer's whole point.
# The direction check still applies -- the platform layer is the top of the
# library stack and must not reach into the executable or the CLI parser.
hc_assert_does_not_link(hc_platform FORBIDDEN hc_cli hand_controller)
