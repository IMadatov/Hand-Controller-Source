/// Pure per-track gesture state machine (8 poses, hysteresis, 2-frame takeover).
library;

import '../domain/gesture.dart';
import '../domain/observation.dart';
import 'hand_features.dart';

class GestureThresholds {
  const GestureThresholds(this.enter, this.exit);

  final double enter;
  final double exit;
}

class GestureConfig {
  const GestureConfig({
    required this.thresholds,
    required this.pinchSpan,
    required this.stealConfirmFrames,
  });

  final Map<GestureKind, GestureThresholds> thresholds;
  final double pinchSpan;
  final int stealConfirmFrames;

  static GestureConfig defaults() {
    const pattern = GestureThresholds(0.90, 0.70);
    return const GestureConfig(
      pinchSpan: 1.0,
      stealConfirmFrames: 2,
      thresholds: {
        GestureKind.none: GestureThresholds(2.0, 1.0),
        GestureKind.pinch: GestureThresholds(0.75, 0.60),
        GestureKind.middlePinch: GestureThresholds(0.75, 0.60),
        GestureKind.fist: pattern,
        GestureKind.openPalm: pattern,
        GestureKind.pointIndex: pattern,
        GestureKind.twoFingers: pattern,
        GestureKind.thumbUp: pattern,
        GestureKind.pinkyOnly: pattern,
        GestureKind.fourFingers: pattern,
      },
    );
  }
}

const Map<GestureKind, List<bool>> _kPatternRules = {
  GestureKind.fist: [false, false, false, false, false],
  GestureKind.openPalm: [true, true, true, true, true],
  GestureKind.pointIndex: [false, true, false, false, false],
  GestureKind.twoFingers: [false, true, true, false, false],
  GestureKind.thumbUp: [true, false, false, false, false],
  GestureKind.pinkyOnly: [false, false, false, false, true],
  GestureKind.fourFingers: [false, true, true, true, true],
};

double gestureScore(
  GestureKind kind,
  HandFeatures features,
  GestureConfig config,
) {
  if (kind == GestureKind.none) return 0.0;

  if (kind == GestureKind.pinch) {
    if (!(config.pinchSpan > 0.0)) return 0.0;
    if (!features.otherThreeFingersUp ||
        !features.isVertical ||
        features.pinchDistance > features.middlePinchDistance) {
      return 0.0;
    }
    return (1.0 - features.pinchDistance / config.pinchSpan).clamp(0.0, 1.0);
  }

  if (kind == GestureKind.middlePinch) {
    if (!(config.pinchSpan > 0.0)) return 0.0;
    if (!features.middlePinchOtherFingersUp ||
        !features.isVerticalMiddlePinch ||
        features.middlePinchDistance >= features.pinchDistance) {
      return 0.0;
    }
    return (1.0 - features.middlePinchDistance / config.pinchSpan)
        .clamp(0.0, 1.0);
  }

  final want = _kPatternRules[kind];
  if (want == null) return 0.0;

  var matches = 0;
  for (var i = 0; i < 5; i++) {
    if (features.extended[i] == want[i]) matches++;
  }
  return matches / 5.0;
}

class _TrackState {
  _TrackState(this.trackId);

  final int trackId;
  GestureKind active = GestureKind.none;
  Handedness latchedHandedness = Handedness.unknown;
  NormPoint lastPosition = (x: 0.0, y: 0.0);
  bool hasPosition = false;
  GestureKind challenger = GestureKind.none;
  int challengerFrames = 0;
  bool seenThisFrame = false;
}

class GestureRecognizer {
  GestureRecognizer([GestureConfig? config])
      : config = config ?? GestureConfig.defaults();

  final GestureConfig config;
  final Map<int, _TrackState> _tracks = {};

  List<GestureEvent> process(
    List<HandObservation> hands,
    int timestampUs,
  ) {
    final events = <GestureEvent>[];

    for (final t in _tracks.values) {
      t.seenThisFrame = false;
    }

    for (final hand in hands) {
      final state = _tracks.putIfAbsent(
        hand.trackId,
        () => _TrackState(hand.trackId),
      );
      state.seenThisFrame = true;

      final f = computeFeatures(hand);
      final motion = state.hasPosition
          ? (
              x: f.palmCenter.x - state.lastPosition.x,
              y: f.palmCenter.y - state.lastPosition.y,
            )
          : (x: 0.0, y: 0.0);
      state.lastPosition = f.palmCenter;
      state.hasPosition = true;

      if (state.active == GestureKind.none) {
        var best = GestureKind.none;
        final fistThresh = config.thresholds[GestureKind.fist]!;
        final pinchThresh = config.thresholds[GestureKind.pinch]!;
        final middlePinchThresh = config.thresholds[GestureKind.middlePinch]!;
        if (gestureScore(GestureKind.fist, f, config) >= fistThresh.enter) {
          best = GestureKind.fist;
        } else if (gestureScore(GestureKind.pinch, f, config) >=
            pinchThresh.enter) {
          best = GestureKind.pinch;
        } else if (gestureScore(GestureKind.middlePinch, f, config) >=
            middlePinchThresh.enter) {
          best = GestureKind.middlePinch;
        } else {
          var bestScore = 0.0;
          for (final kind in GestureKind.bindable) {
            final thresh = config.thresholds[kind]!;
            final score = gestureScore(kind, f, config);
            if (score >= thresh.enter && score > bestScore) {
              best = kind;
              bestScore = score;
            }
          }
        }
        if (best == GestureKind.none) continue;

        state.active = best;
        state.latchedHandedness = hand.handedness;
        state.challenger = GestureKind.none;
        state.challengerFrames = 0;

        events.add(GestureEvent(
          trackId: hand.trackId,
          handedness: state.latchedHandedness,
          kind: best,
          phase: GesturePhase.began,
          position: f.palmCenter,
          delta: (x: 0.0, y: 0.0),
          timestampUs: timestampUs,
        ));
        continue;
      }

      final activeKind = state.active;
      final activeThresh = config.thresholds[activeKind]!;
      final score = gestureScore(activeKind, f, config);

      if (score < activeThresh.exit) {
        state.active = GestureKind.none;
        state.challenger = GestureKind.none;
        state.challengerFrames = 0;

        events.add(GestureEvent(
          trackId: hand.trackId,
          handedness: state.latchedHandedness,
          kind: activeKind,
          phase: GesturePhase.ended,
          position: f.palmCenter,
          delta: motion,
          timestampUs: timestampUs,
        ));
        continue;
      }

      if (activeKind == GestureKind.pinch ||
          activeKind == GestureKind.middlePinch) {
        // Only Fist (all fingers curled) can steal an active pinch; open-finger
        // patterns must never drop a pinch click/hold.
        final fistThresh = config.thresholds[GestureKind.fist]!;
        final fistScore = gestureScore(GestureKind.fist, f, config);
        if (fistScore >= fistThresh.enter) {
          state.challengerFrames =
              state.challenger == GestureKind.fist ? state.challengerFrames + 1 : 1;
          state.challenger = GestureKind.fist;
          if (state.challengerFrames >= config.stealConfirmFrames) {
            state.active = GestureKind.none;
            state.challenger = GestureKind.none;
            state.challengerFrames = 0;

            events.add(GestureEvent(
              trackId: hand.trackId,
              handedness: state.latchedHandedness,
              kind: activeKind,
              phase: GesturePhase.ended,
              position: f.palmCenter,
              delta: motion,
              timestampUs: timestampUs,
            ));
            continue;
          }
        } else {
          state.challenger = GestureKind.none;
          state.challengerFrames = 0;
        }

        events.add(GestureEvent(
          trackId: hand.trackId,
          handedness: state.latchedHandedness,
          kind: activeKind,
          phase: GesturePhase.held,
          position: f.palmCenter,
          delta: motion,
          timestampUs: timestampUs,
        ));
        continue;
      }

      var challenger = GestureKind.none;
      var challengerScore = score;
      for (final kind in GestureKind.bindable) {
        if (kind == activeKind) continue;
        final thresh = config.thresholds[kind]!;
        final other = gestureScore(kind, f, config);
        if (other >= thresh.enter && other > challengerScore) {
          challenger = kind;
          challengerScore = other;
        }
      }

      if (challenger == GestureKind.none) {
        state.challengerFrames = 0;
      } else if (challenger == state.challenger) {
        state.challengerFrames++;
      } else {
        state.challengerFrames = 1;
      }
      state.challenger = challenger;

      if (challenger != GestureKind.none &&
          state.challengerFrames >= config.stealConfirmFrames) {
        state.active = GestureKind.none;
        state.challenger = GestureKind.none;
        state.challengerFrames = 0;

        events.add(GestureEvent(
          trackId: hand.trackId,
          handedness: state.latchedHandedness,
          kind: activeKind,
          phase: GesturePhase.ended,
          position: f.palmCenter,
          delta: motion,
          timestampUs: timestampUs,
        ));
        continue;
      }

      events.add(GestureEvent(
        trackId: hand.trackId,
        handedness: state.latchedHandedness,
        kind: activeKind,
        phase: GesturePhase.held,
        position: f.palmCenter,
        delta: motion,
        timestampUs: timestampUs,
      ));
    }

    final vanished = <int>[];
    for (final entry in _tracks.entries) {
      final t = entry.value;
      if (t.seenThisFrame) continue;
      if (t.active != GestureKind.none) {
        events.add(GestureEvent(
          trackId: t.trackId,
          handedness: t.latchedHandedness,
          kind: t.active,
          phase: GesturePhase.ended,
          position: t.lastPosition,
          delta: (x: 0.0, y: 0.0),
          timestampUs: timestampUs,
        ));
      }
      vanished.add(entry.key);
    }
    for (final id in vanished) {
      _tracks.remove(id);
    }

    return events;
  }

  void reset() => _tracks.clear();
}
