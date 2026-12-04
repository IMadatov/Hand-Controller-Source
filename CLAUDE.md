# Hand Controller — architecture guide

Pure-Flutter desktop application consuming the standalone [`hand-tracker`](../hand-tracker) C ABI (`libhand_tracker.so`) for hand landmark detection, with all gesture logic, bindings, camera capture, and cursor/keyboard injection implemented in Dart.

*(Legacy C++ engine and Python prototype are archived on the `old_codes` git branch.)*

## Layers

| Layer | Path | Rules |
|---|---|---|
| Domain | `lib/domain/` | Plain immutable models (`HandObservation`, `GestureEvent`, `HcCommand`, `BindingSet`) |
| Control | `lib/control/` | Pure Dart (`HandFeatures`, `GestureRecognizer`, `ActionMapper`, `BindingsStore`). No `dart:ffi`, no Flutter |
| Tracker | `lib/tracker/` | Worker `Isolate` + `dart:ffi` over `libhand_tracker.so` (ABI v4) |
| Platform | `lib/platform/` | OS-specific FFI (`V4l2FrameSource`, `XtestInjector`, `UinputInjector`) behind `FrameSource` / `InputInjector` |
| Engine & UI | `lib/engine/`, `lib/screens/`, `lib/widgets/` | `DartEngine` implements `HandControllerEngine`; `MockEngine` is fallback only |

## Commands

```bash
export PATH="/home/user01/flutter/bin:$PATH"
flutter pub get && flutter analyze && flutter test
flutter build linux
```
