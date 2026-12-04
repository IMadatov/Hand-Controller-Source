import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Preferences that belong to this app rather than to the engine.
///
/// Deliberately separate from `BindingSet`: cursor sensitivity, smoothing, and
/// left D-Pad trigger distance belong to `bindings.txt`, while UI preferences
/// (such as [language]) live in `settings.json`.
class AppSettings extends ChangeNotifier {
  AppSettings({this.persistPath, UiLanguage? language})
      : language = language ?? UiLanguage.english;

  final String? persistPath;

  /// Frame size requested from the camera.
  ///
  /// Not a cosmetic choice: resolution is the first thing to lower when the
  /// frame rate is too low, which is what the Diagnostics screen will say.
  CaptureResolution resolution = CaptureResolution.hd;

  /// How eager the detector is.
  DetectionThreshold threshold = DetectionThreshold.medium;

  /// Start tracking when the user logs in.
  bool launchAtStartup = false;

  /// Show raw numbers beside the controls that have them.
  bool showNumericValues = false;

  /// The key chord that stops everything.
  ///
  /// This exists because gesture input can go wrong in a way the user cannot
  /// click their way out of — a stuck key, or a cursor being driven away
  /// from the stop button. It must be reachable from the keyboard alone.
  String panicHotkey = 'Ctrl + Shift + S';

  UiLanguage language;

  static String get defaultPath {
    final configHome = Platform.environment['XDG_CONFIG_HOME'];
    final base = (configHome != null && configHome.isNotEmpty)
        ? configHome
        : '${Platform.environment['HOME'] ?? '.'}/.config';
    return '$base/hand-controller/settings.json';
  }

  factory AppSettings.load({String? overridePath}) {
    final path = overridePath ?? defaultPath;
    var loadedLanguage = UiLanguage.english;
    try {
      final file = File(path);
      if (file.existsSync()) {
        final decoded = jsonDecode(file.readAsStringSync());
        if (decoded is Map<String, dynamic>) {
          final code = decoded['language'];
          if (code is String) {
            for (final lang in UiLanguage.values) {
              if (lang.code == code) {
                loadedLanguage = lang;
                break;
              }
            }
          }
        }
      }
    } catch (_) {
      // Fall back to default English if settings.json is missing or corrupt.
    }
    return AppSettings(persistPath: path, language: loadedLanguage);
  }

  void update(void Function() change) {
    change();
    _save();
    notifyListeners();
  }

  void _save() {
    final path = persistPath;
    if (path == null) return;
    try {
      final file = File(path);
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(jsonEncode({'language': language.code}));
    } catch (e) {
      debugPrint('Failed to persist settings: $e');
    }
  }
}

enum CaptureResolution {
  low('640 x 480', 'Low CPU'),
  hd('1280 x 720', 'Recommended'),
  fullHd('1920 x 1080', 'High CPU');

  const CaptureResolution(this.label, this.note);

  final String label;
  final String note;
}

enum DetectionThreshold {
  low('Low', 'Triggers easily. More false positives.'),
  medium('Medium', 'The default.'),
  high('High', 'Needs a clear pose. Fewer accidental commands.');

  const DetectionThreshold(this.label, this.note);

  final String label;
  final String note;
}

enum UiLanguage {
  english('English', 'EN'),
  uzbek("O'zbekcha", 'UZ'),
  russian('Русский', 'RU');

  const UiLanguage(this.label, this.code);

  final String label;
  final String code;
}
