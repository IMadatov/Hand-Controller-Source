/// Pure action mapper: turns gesture events into abstract [HcCommand]s with
/// per-track exponential cursor smoothing and sensitivity scaling.
library;

import 'dart:math' as math;

import '../domain/bindings.dart';
import '../domain/command.dart';
import '../domain/gesture.dart';
import '../domain/observation.dart';
import '../engine/engine.dart';
import 'hand_features.dart';

class _PalmTrackState {
  _PalmTrackState(this.lastPalm, {required this.clutching});

  NormPoint lastPalm;
  bool clutching;
  bool flatScrolling = false;
  bool pinchActive = false;
  bool pinchDragging = false;
  bool middlePinchActive = false;
  int pinchBeganUs = 0;
  NormPoint pinchAnchor = (x: 0.0, y: 0.0);
}

class _LeftDpadState {
  NormPoint? anchor;
  DpadDirection? activeDir;
  HcKey? activeKey;
  DpadDirection? pendingDir;
  int pendingSinceUs = 0;
  double nx = 0.0;
  double ny = 0.0;
  double holdProgress = 0.0;

  void clearHold() {
    activeDir = null;
    activeKey = null;
    pendingDir = null;
    pendingSinceUs = 0;
    holdProgress = 0.0;
  }
}

class ActionMapper {
  ActionMapper(BindingSet bindings) : _bindings = bindings;

  static const double _kPalmDeadzone = 0.0015;
  static const double _kScrollDeadzone = 0.002;
  static const int _kPinchTapHoldUs = 120000;
  static const double _kPinchDragDist = 0.012;

  BindingSet _bindings;
  final Map<int, NormPoint> _smoothed = {};
  final Map<int, _PalmTrackState> _palmTracks = {};
  final Map<int, _LeftDpadState> _leftDpadTracks = {};
  DpadVisualState? _latestDpadState;

  BindingSet get bindings => _bindings;
  DpadVisualState? get latestDpadState => _latestDpadState;

  void setBindings(BindingSet bindings) {
    _bindings = bindings;
    reset();
  }

  void reset() {
    _smoothed.clear();
    _palmTracks.clear();
    _leftDpadTracks.clear();
    _latestDpadState = null;
  }

  NormPoint _filter(int trackId, NormPoint raw) {
    final a = _bindings.smoothing;
    final s = _bindings.sensitivity;
    final prev = _smoothed[trackId] ?? (x: 0.0, y: 0.0);
    final next = (
      x: a * prev.x + (1.0 - a) * raw.x,
      y: a * prev.y + (1.0 - a) * raw.y,
    );
    _smoothed[trackId] = next;
    return (x: next.x * s, y: next.y * s);
  }

  List<CommandRecord> map(
    List<GestureEvent> events, {
    required DateTime at,
    required bool delivered,
  }) {
    final records = <CommandRecord>[];

    for (final event in events) {
      if (event.phase == GesturePhase.began) {
        _smoothed[event.trackId] = (x: 0.0, y: 0.0);
      }

      for (final binding in _bindings.bindings) {
        if (!binding.enabled) continue;
        if (binding.gesture != event.kind) continue;
        if (binding.phase != event.phase) continue;
        if (!binding.hand.matches(event.handedness)) continue;

        final cmd = binding.command;
        if (cmd.kind == CommandKind.none) continue;

        final mapped = switch (cmd.kind) {
          CommandKind.moveCursor || CommandKind.scroll => HcCommand(
              kind: cmd.kind,
              delta: _filter(event.trackId, event.delta),
            ),
          CommandKind.click ||
          CommandKind.doubleClick ||
          CommandKind.mousePress ||
          CommandKind.mouseRelease =>
            HcCommand(
              kind: cmd.kind,
              button: cmd.button,
            ),
          CommandKind.keyPress || CommandKind.keyRelease => HcCommand(
              kind: cmd.kind,
              key: cmd.key,
            ),
          CommandKind.none => cmd,
        };

        records.add(CommandRecord(
          command: mapped,
          handedness: event.handedness,
          gesture: event.kind,
          phase: event.phase,
          at: at,
          delivered: delivered,
        ));
      }
    }

    return records;
  }

  /// Tracks right-hand palm motion as relative cursor movement, switching to
  /// vertical scroll when the open hand tilts flat toward the camera, skipping
  /// when holding a fist (clutch), and suppressing tiny motion during quick
  /// pinch taps before drag engages.
  List<CommandRecord> mapPalmCursor(
    List<HandObservation> hands,
    List<GestureEvent> events, {
    required List<CommandRecord> existing,
    required DateTime at,
    required bool delivered,
  }) {
    final liveIds = {for (final h in hands) h.trackId};
    _palmTracks.removeWhere((id, _) => !liveIds.contains(id));

    final hasExplicitMove = existing.any((r) =>
        r.handedness == Handedness.right &&
        r.command.kind == CommandKind.moveCursor);
    final hasExplicitScroll = existing.any((r) =>
        r.handedness == Handedness.right &&
        r.command.kind == CommandKind.scroll);
    final records = <CommandRecord>[];

    for (final hand in hands) {
      if (hand.handedness != Handedness.right) continue;

      final f = computeFeatures(hand);
      final isFist = f.allFourFingersDown;

      final existingState = _palmTracks[hand.trackId];
      if (existingState == null) {
        final initial = _PalmTrackState(f.palmCenter, clutching: true);
        _updatePinchState(initial, hand, f.palmCenter, events);
        initial.flatScrolling = !isFist &&
            !initial.pinchActive &&
            !initial.middlePinchActive &&
            f.isFlatOpen(currentlyFlat: false);
        initial.clutching = isFist ||
            initial.middlePinchActive ||
            (!initial.pinchActive &&
                !initial.flatScrolling &&
                !(f.allFourFingersUp && f.isVertical));
        _palmTracks[hand.trackId] = initial;
        continue;
      }

      _updatePinchState(existingState, hand, f.palmCenter, events);

      final rawDx = f.palmCenter.x - existingState.lastPalm.x;
      final rawDy = f.palmCenter.y - existingState.lastPalm.y;
      existingState.lastPalm = f.palmCenter;

      if (isFist || existingState.middlePinchActive) {
        existingState.clutching = true;
        existingState.flatScrolling = false;
        _smoothed[hand.trackId] = (x: 0.0, y: 0.0);
        continue;
      }

      final isFlat = !existingState.pinchActive &&
          !existingState.middlePinchActive &&
          f.isFlatOpen(currentlyFlat: existingState.flatScrolling);

      if (isFlat) {
        existingState.clutching = false;
        if (!existingState.flatScrolling) {
          existingState.flatScrolling = true;
          _smoothed[hand.trackId] = (x: 0.0, y: 0.0);
          continue;
        }
        if (hasExplicitScroll || rawDy.abs() < _kScrollDeadzone) {
          _smoothed[hand.trackId] = (x: 0.0, y: 0.0);
          continue;
        }
        records.add(CommandRecord(
          command: HcCommand(
            kind: CommandKind.scroll,
            delta: _filter(hand.trackId, (x: 0.0, y: -rawDy)),
          ),
          handedness: hand.handedness,
          gesture: GestureKind.openPalm,
          phase: GesturePhase.held,
          at: at,
          delivered: delivered,
        ));
        continue;
      }

      if (existingState.flatScrolling) {
        // Drop the transition frame when tilting upright so switching back out
        // of scroll mode never jerks the cursor.
        existingState.flatScrolling = false;
        _smoothed[hand.trackId] = (x: 0.0, y: 0.0);
        continue;
      }

      if (hasExplicitMove) continue;

      if (existingState.pinchActive) {
        existingState.clutching = false;
        if (!existingState.pinchDragging) {
          final heldUs = hand.timestampUs - existingState.pinchBeganUs;
          final adx = f.palmCenter.x - existingState.pinchAnchor.x;
          final ady = f.palmCenter.y - existingState.pinchAnchor.y;
          final anchorDist = math.sqrt(adx * adx + ady * ady);
          if (heldUs >= _kPinchTapHoldUs || anchorDist >= _kPinchDragDist) {
            existingState.pinchDragging = true;
          } else {
            _smoothed[hand.trackId] = (x: 0.0, y: 0.0);
            continue;
          }
        }
      } else {
        if (!(f.allFourFingersUp && f.isVertical)) {
          existingState.clutching = true;
          _smoothed[hand.trackId] = (x: 0.0, y: 0.0);
          continue;
        }
        if (existingState.clutching) {
          // Drop the first reopening transition frame so returning to the
          // vertical open hand never nudges the cursor.
          existingState.clutching = false;
          _smoothed[hand.trackId] = (x: 0.0, y: 0.0);
          continue;
        }
      }

      final moveDist = math.sqrt(rawDx * rawDx + rawDy * rawDy);
      if (moveDist < _kPalmDeadzone) {
        _smoothed[hand.trackId] = (x: 0.0, y: 0.0);
        continue;
      }

      records.add(CommandRecord(
        command: HcCommand(
          kind: CommandKind.moveCursor,
          delta: _filter(hand.trackId, (x: rawDx, y: rawDy)),
        ),
        handedness: hand.handedness,
        gesture: existingState.pinchActive
            ? GestureKind.pinch
            : GestureKind.openPalm,
        phase: GesturePhase.held,
        at: at,
        delivered: delivered,
      ));
    }

    return records;
  }

  /// Tracks Left-hand vertical open-hand displacement from a center anchor as
  /// 4-way arrow-key holds (`arrowUp`, `arrowDown`, `arrowLeft`, `arrowRight`).
  List<CommandRecord> mapLeftDpad(
    List<HandObservation> hands, {
    required DateTime at,
    required bool delivered,
  }) {
    final records = <CommandRecord>[];
    _latestDpadState = null;

    void emitKey(CommandKind kind, GesturePhase phase, HcKey key) {
      records.add(CommandRecord(
        command: HcCommand(kind: kind, key: key),
        handedness: Handedness.left,
        gesture: GestureKind.openPalm,
        phase: phase,
        at: at,
        delivered: delivered,
      ));
    }

    if (!_bindings.dpad.enabled) {
      for (final state in _leftDpadTracks.values) {
        if (state.activeKey != null) {
          emitKey(CommandKind.keyRelease, GesturePhase.ended, state.activeKey!);
        }
      }
      _leftDpadTracks.clear();
      return records;
    }

    final activeLeftIds = {
      for (final h in hands)
        if (h.handedness == Handedness.left) h.trackId,
    };

    final vanished = _leftDpadTracks.keys
        .where((id) => !activeLeftIds.contains(id))
        .toList();
    for (final id in vanished) {
      final state = _leftDpadTracks.remove(id)!;
      if (state.activeKey != null) {
        emitKey(CommandKind.keyRelease, GesturePhase.ended, state.activeKey!);
      }
    }

    final holdUs = _bindings.dpadHoldMs * 1000;

    for (final hand in hands) {
      if (hand.handedness != Handedness.left) continue;

      final f = computeFeatures(hand);
      final isActive = f.allFourFingersUp && f.isVertical;
      final state = _leftDpadTracks.putIfAbsent(hand.trackId, _LeftDpadState.new);

      if (!isActive) {
        if (state.activeKey != null) {
          emitKey(CommandKind.keyRelease, GesturePhase.ended, state.activeKey!);
        }
        state.clearHold();
        state.nx = 0.0;
        state.ny = 0.0;
        state.anchor = null;
        continue;
      }

      final anchor = state.anchor;
      if (anchor == null) {
        state.anchor = f.palmCenter;
        state.clearHold();
        state.nx = 0.0;
        state.ny = 0.0;
        _latestDpadState ??= DpadVisualState(
          anchor: f.palmCenter,
          palmCenter: f.palmCenter,
          nx: 0.0,
          ny: 0.0,
          distanceX: _bindings.dpadDistanceX,
          distanceY: _bindings.dpadDistanceY,
          holdMs: _bindings.dpadHoldMs,
        );
        continue;
      }

      final dx = f.palmCenter.x - anchor.x;
      final dy = f.palmCenter.y - anchor.y;
      final nx = dx / _bindings.dpadDistanceX;
      final ny = dy / _bindings.dpadDistanceY;
      state.nx = nx;
      state.ny = ny;

      final desiredDir =
          _pickDpadDir(nx, ny, state.activeDir ?? state.pendingDir);

      if (desiredDir == null) {
        if (state.activeKey != null) {
          emitKey(CommandKind.keyRelease, GesturePhase.ended, state.activeKey!);
        }
        state.clearHold();
      } else if (desiredDir == state.activeDir) {
        final desiredKey = _bindings.dpad.keyFor(desiredDir);
        if (desiredKey != state.activeKey) {
          if (state.activeKey != null) {
            emitKey(
                CommandKind.keyRelease, GesturePhase.ended, state.activeKey!);
          }
          emitKey(CommandKind.keyPress, GesturePhase.began, desiredKey);
          state.activeKey = desiredKey;
        }
        state.pendingDir = null;
        state.holdProgress = 1.0;
      } else {
        if (state.activeKey != null) {
          emitKey(CommandKind.keyRelease, GesturePhase.ended, state.activeKey!);
          state.activeKey = null;
          state.activeDir = null;
        }

        if (holdUs <= 0) {
          final desiredKey = _bindings.dpad.keyFor(desiredDir);
          emitKey(CommandKind.keyPress, GesturePhase.began, desiredKey);
          state.activeDir = desiredDir;
          state.activeKey = desiredKey;
          state.pendingDir = null;
          state.holdProgress = 1.0;
        } else if (state.pendingDir != desiredDir) {
          state.pendingDir = desiredDir;
          state.pendingSinceUs = hand.timestampUs;
          state.holdProgress = 0.0;
        } else {
          final elapsedUs = math.max(0, hand.timestampUs - state.pendingSinceUs);
          if (elapsedUs >= holdUs) {
            final desiredKey = _bindings.dpad.keyFor(desiredDir);
            emitKey(CommandKind.keyPress, GesturePhase.began, desiredKey);
            state.activeDir = desiredDir;
            state.activeKey = desiredKey;
            state.pendingDir = null;
            state.holdProgress = 1.0;
          } else {
            state.holdProgress = (elapsedUs / holdUs).clamp(0.0, 1.0);
          }
        }
      }

      _latestDpadState ??= DpadVisualState(
        anchor: anchor,
        palmCenter: f.palmCenter,
        nx: state.nx,
        ny: state.ny,
        distanceX: _bindings.dpadDistanceX,
        distanceY: _bindings.dpadDistanceY,
        hoveredDir: state.activeDir ?? state.pendingDir,
        holdProgress: state.holdProgress,
        triggeredDir: state.activeDir,
        triggeredKey: state.activeKey,
        holdMs: _bindings.dpadHoldMs,
      );
    }

    return records;
  }

  static DpadDirection? _pickDpadDir(
      double nx, double ny, DpadDirection? current) {
    const enter = 1.0;
    const exit = 0.67;
    const switchMargin = 0.25;

    final ax = nx.abs();
    final ay = ny.abs();
    final domDir = ax >= ay
        ? (nx < 0 ? DpadDirection.left : DpadDirection.right)
        : (ny < 0 ? DpadDirection.up : DpadDirection.down);
    final domMag = ax >= ay ? ax : ay;

    if (current == null) {
      return domMag >= enter ? domDir : null;
    }

    final curMag = switch (current) {
      DpadDirection.left => -nx,
      DpadDirection.right => nx,
      DpadDirection.up => -ny,
      DpadDirection.down => ny,
    };

    if (domDir == current) {
      return curMag >= exit ? current : null;
    }
    if (domMag >= enter && domMag >= curMag + switchMargin) {
      return domDir;
    }
    return curMag >= exit ? current : null;
  }

  static void _updatePinchState(
    _PalmTrackState state,
    HandObservation hand,
    NormPoint palmCenter,
    List<GestureEvent> events,
  ) {
    for (final e in events) {
      if (e.trackId != hand.trackId) continue;
      if (e.kind == GestureKind.pinch) {
        if (e.phase == GesturePhase.began) {
          state.pinchActive = true;
          state.pinchDragging = false;
          state.pinchBeganUs = hand.timestampUs;
          state.pinchAnchor = palmCenter;
        } else if (e.phase == GesturePhase.ended) {
          state.pinchActive = false;
          state.pinchDragging = false;
        }
      } else if (e.kind == GestureKind.middlePinch) {
        if (e.phase == GesturePhase.began) {
          state.middlePinchActive = true;
        } else if (e.phase == GesturePhase.ended) {
          state.middlePinchActive = false;
        }
      }
    }
  }
}
