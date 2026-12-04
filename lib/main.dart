import 'package:flutter/material.dart';

import 'app.dart';
import 'engine/dart_engine.dart';
import 'engine/engine.dart';
import 'engine/mock_engine.dart';
import 'state/app_settings.dart';
import 'tracker/ht_loader.dart';

/// Which engine the app runs against.
///
/// The real `hand-tracker` shared library is preferred and [MockEngine] is the
/// fallback so the UI still runs when `libhand_tracker.so` is absent.
HandControllerEngine buildEngine() {
  try {
    return DartEngine.open();
  } on HtLibraryUnavailable catch (e) {
    debugPrint('Falling back to MockEngine: $e');
    return MockEngine();
  }
}

void main() {
  final engine = buildEngine();
  final settings = AppSettings.load();

  // Started immediately so the window is never a dead frame. Input injection
  // is OFF: a gesture app that seizes the cursor before the user has seen
  // what their hands do is not something you can recover from with a mouse.
  engine.start();

  runApp(HandControllerApp(engine: engine, settings: settings));
}
