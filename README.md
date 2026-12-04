# Hand Controller

Pure-Flutter desktop application that tracks hands via the standalone [`hand-tracker`](../hand-tracker) C ABI (`libhand_tracker.so`) and runs gesture recognition, action mapping, and desktop cursor/keyboard injection in Dart.

## Architecture

| Layer | Path | Responsibility |
|---|---|---|
| Domain | `lib/domain/` | `HandObservation` (2D + 3D `z` / world landmarks), `GestureEvent`, `HcCommand`, `BindingSet` |
| Tracker | `lib/tracker/` | Worker `Isolate` + `dart:ffi` bindings over `libhand_tracker.so` (ABI v4) |
| Control | `lib/control/` | Pure Dart `HandFeatures`, `GestureRecognizer` (8 poses), `ActionMapper`, `BindingsStore` |
| Platform | `lib/platform/` | Linux V4L2 camera capture (`libc` FFI) and `XtestInjector` / `UinputInjector` |
| Engine | `lib/engine/` | `DartEngine` (`HandControllerEngine`) + `MockEngine` fallback |
| UI | `lib/screens/`, `lib/widgets/` | Live preview, bindings editor, diagnostics, and settings |

*(Legacy C++ controller and Python prototype sources are preserved on the `old_codes` git branch.)*

## Running & Building

Prerequisite: build `../hand-tracker` (or set `HT_LIBRARY`, `HT_PALM_MODEL`, and `HT_LANDMARK_MODEL`).

```bash
flutter pub get
flutter analyze
flutter test
flutter build linux
./build/linux/x64/release/bundle/hand_controller_gui
```
