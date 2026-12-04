/// Platform-neutral OS input injection interface and Linux backend selector.
library;

import 'dart:io';

import '../domain/command.dart';
import 'linux_uinput_injector.dart';
import 'linux_xtest_injector.dart';

abstract interface class InputInjector {
  String get name;
  bool get isAvailable;

  void send(HcCommand command);
  void releaseAll();
  void dispose();
}

class NullInjector implements InputInjector {
  @override
  String get name => 'null';

  @override
  bool get isAvailable => false;

  @override
  void send(HcCommand command) {}

  @override
  void releaseAll() {}

  @override
  void dispose() {}
}

class InjectorCreationResult {
  const InjectorCreationResult({required this.injector, this.reason});

  final InputInjector? injector;
  final String? reason;
}

/// Picks the best real input injector for the current desktop session.
///
/// On Linux:
/// 1. Tries `XtestInjector` (zero setup on X11, empirically verifies cursor
///    motion so Wayland/Xwayland silent failures are rejected).
/// 2. Falls back to `UinputInjector` (`/dev/uinput`, works on Wayland + X11).
InjectorCreationResult createPlatformInjector() {
  if (!Platform.isLinux) {
    return InjectorCreationResult(
      injector: null,
      reason: 'Input injection is currently implemented for Linux only.',
    );
  }

  final xtest = XtestInjector.create();
  if (xtest.injector != null) return xtest;

  final uinput = UinputInjector.create();
  if (uinput.injector != null) return uinput;

  return InjectorCreationResult(
    injector: null,
    reason: uinput.reason ?? xtest.reason,
  );
}
