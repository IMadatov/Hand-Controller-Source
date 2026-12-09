/// Parsing, serialization, validation, and user persistence for [BindingSet].
library;

import 'dart:io';

import '../domain/bindings.dart';
import '../domain/command.dart';
import '../domain/gesture.dart';
import '../engine/default_bindings.dart';
import '../engine/engine.dart';

class BindingsTextError implements Exception {
  BindingsTextError(this.message, this.line);

  final String message;
  final int line;

  @override
  String toString() => 'line $line: $message';
}

BindingSet parseBindingsText(String text) {
  final bindings = <Binding>[];
  var sensitivity = kDefaultSensitivity;
  var smoothing = kDefaultSmoothing;
  var dpadDistanceX = kDefaultDpadDistanceX;
  var dpadDistanceY = kDefaultDpadDistanceY;
  var dpadHoldMs = kDefaultDpadHoldMs;
  var dpad = const DpadConfig();

  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final lineNumber = i + 1;
    final hash = lines[i].indexOf('#');
    final line = (hash < 0 ? lines[i] : lines[i].substring(0, hash)).trim();
    if (line.isEmpty) continue;

    final words = line.split(RegExp(r'\s+'));

    if (words.first == 'set') {
      if (words.length != 3) {
        throw BindingsTextError('a `set` needs a name and a value', lineNumber);
      }
      double parseNumber() {
        final value = double.tryParse(words[2]);
        if (value == null) {
          throw BindingsTextError('${words[2]} is not a number', lineNumber);
        }
        return value;
      }

      int parseInt() {
        final value = int.tryParse(words[2]);
        if (value == null) {
          throw BindingsTextError('${words[2]} is not an integer', lineNumber);
        }
        return value;
      }

      bool parseBool() => switch (words[2]) {
            'true' || '1' => true,
            'false' || '0' => false,
            _ => throw BindingsTextError(
                '${words[2]} is not a boolean', lineNumber),
          };

      HcKey parseKey() {
        final key = HcKey.fromWire(words[2]);
        if (key == null) {
          throw BindingsTextError('unknown key ${words[2]}', lineNumber);
        }
        return key;
      }

      switch (words[1]) {
        case 'sensitivity':
          sensitivity = parseNumber();
        case 'smoothing':
          smoothing = parseNumber();
        case 'dpad_distance_x':
          dpadDistanceX = parseNumber();
        case 'dpad_distance_y':
          dpadDistanceY = parseNumber();
        case 'dpad_distance':
          final value = parseNumber();
          dpadDistanceX = value;
          dpadDistanceY = value;
        case 'dpad_hold_ms':
          dpadHoldMs = parseInt();
        case 'dpad_enabled':
          dpad = dpad.copyWith(enabled: parseBool());
        case 'dpad_up':
          dpad = dpad.copyWith(up: parseKey());
        case 'dpad_down':
          dpad = dpad.copyWith(down: parseKey());
        case 'dpad_left':
          dpad = dpad.copyWith(left: parseKey());
        case 'dpad_right':
          dpad = dpad.copyWith(right: parseKey());
        default:
          throw BindingsTextError('unknown setting ${words[1]}', lineNumber);
      }
      continue;
    }

    final arrow = words.indexOf('->');
    if (arrow < 0) {
      throw BindingsTextError('expected `->`', lineNumber);
    }
    if (arrow != 3) {
      throw BindingsTextError(
          'expected <hand> <gesture> <phase> before `->`', lineNumber);
    }

    final hand = HandSelector.fromWire(words[0]);
    final gesture = GestureKind.fromWire(words[1]);
    final phase = GesturePhase.fromWire(words[2]);
    if (hand == null) {
      throw BindingsTextError('unknown hand ${words[0]}', lineNumber);
    }
    if (gesture == null || gesture == GestureKind.none) {
      throw BindingsTextError('unknown gesture ${words[1]}', lineNumber);
    }
    if (phase == null) {
      throw BindingsTextError('unknown phase ${words[2]}', lineNumber);
    }

    final rest = words.sublist(arrow + 1);
    if (rest.isEmpty) {
      throw BindingsTextError('no command after `->`', lineNumber);
    }

    final kind = CommandKind.fromWire(rest.first);
    if (kind == null || kind == CommandKind.none) {
      throw BindingsTextError('unknown command ${rest.first}', lineNumber);
    }

    var button = MouseButton.left;
    HcKey? key;

    if (rest.length > 1) {
      final argument = rest[1];
      if (kind.needsKey) {
        key = HcKey.fromWire(argument);
        if (key == null) {
          throw BindingsTextError('unknown key $argument', lineNumber);
        }
      } else if (kind.takesButton) {
        final parsed = MouseButton.fromWire(argument);
        if (parsed == null) {
          throw BindingsTextError('unknown button $argument', lineNumber);
        }
        button = parsed;
      } else {
        throw BindingsTextError(
            '${kind.wire} takes no argument', lineNumber);
      }
    } else if (kind.needsKey) {
      throw BindingsTextError('${kind.wire} needs a key', lineNumber);
    }

    bindings.add(Binding(
      hand: hand,
      gesture: gesture,
      phase: phase,
      command: HcCommand(kind: kind, button: button, key: key),
    ));
  }

  return BindingSet(
    bindings: bindings,
    sensitivity: sensitivity,
    smoothing: smoothing,
    dpadDistanceX: dpadDistanceX,
    dpadDistanceY: dpadDistanceY,
    dpadHoldMs: dpadHoldMs,
    dpad: dpad,
  );
}

String serializeBindingsText(BindingSet set) {
  final out = StringBuffer()
    ..writeln('# Written by Hand Controller.')
    ..writeln()
    ..writeln('set sensitivity ${_number(set.sensitivity)}')
    ..writeln('set smoothing ${_number(set.smoothing)}')
    ..writeln('set dpad_distance_x ${_number(set.dpadDistanceX)}')
    ..writeln('set dpad_distance_y ${_number(set.dpadDistanceY)}')
    ..writeln('set dpad_hold_ms ${set.dpadHoldMs}')
    ..writeln('set dpad_enabled ${set.dpad.enabled}')
    ..writeln('set dpad_up ${set.dpad.up.wire}')
    ..writeln('set dpad_down ${set.dpad.down.wire}')
    ..writeln('set dpad_left ${set.dpad.left.wire}')
    ..writeln('set dpad_right ${set.dpad.right.wire}')
    ..writeln();

  for (final binding in set.bindings) {
    if (!binding.enabled) continue;
    final argument = binding.command.wireArgument;
    out.writeln(
      '${binding.hand.wire} ${binding.gesture.wire} ${binding.phase.wire} '
      '-> ${binding.command.kind.wire}${argument == null ? '' : ' $argument'}',
    );
  }

  return out.toString();
}

String _number(double value) {
  final text = value.toStringAsFixed(3);
  final trimmed = text.replaceFirst(RegExp(r'0+$'), '');
  return trimmed.endsWith('.') ? '${trimmed}0' : trimmed;
}

bool _handsOverlap(HandSelector a, HandSelector b) =>
    a == HandSelector.any || b == HandSelector.any || a == b;

/// Throws [BindingsRejected] if [set] violates any invariant.
void validateBindingSet(BindingSet set) {
  final issues = <String>[
    for (final p in set.problems) p.message,
  ];

  final active = set.bindings.where((b) => b.enabled).toList();
  for (var i = 0; i < active.length; i++) {
    for (var j = i + 1; j < active.length; j++) {
      final a = active[i];
      final b = active[j];
      if (a.gesture == b.gesture &&
          a.phase == b.phase &&
          _handsOverlap(a.hand, b.hand)) {
        issues.add(
          'Overlapping bindings for ${a.gesture.label} (${a.phase.label}): '
          '${a.hand.label} and ${b.hand.label}.',
        );
      }
    }
  }

  if (issues.isNotEmpty) {
    throw BindingsRejected(issues);
  }
}

class BindingsStore {
  BindingsStore({this.overridePath});

  final String? overridePath;

  String get _filePath {
    if (overridePath != null) return overridePath!;
    final configHome = Platform.environment['XDG_CONFIG_HOME'];
    final base = (configHome != null && configHome.isNotEmpty)
        ? configHome
        : '${Platform.environment['HOME'] ?? '.'}/.config';
    return '$base/hand-controller/bindings.txt';
  }

  BindingSet load() {
    final file = File(_filePath);
    if (!file.existsSync()) {
      return defaultBindings();
    }
    try {
      final parsed = parseBindingsText(file.readAsStringSync());
      validateBindingSet(parsed);
      return parsed;
    } catch (_) {
      return defaultBindings();
    }
  }

  void save(BindingSet set) {
    validateBindingSet(set);
    final file = File(_filePath);
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(serializeBindingsText(set));
  }
}
