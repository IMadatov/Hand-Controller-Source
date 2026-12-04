/// Pure pose feature extraction from 21 hand landmarks.
library;

import 'dart:math' as math;

import '../domain/observation.dart';

const int _kWrist = 0;
const int _kThumbTip = 4;
const int _kIndexMcp = 5;
const int _kIndexTip = 8;
const int _kMiddleMcp = 9;
const int _kMiddleTip = 12;
const int _kRingMcp = 13;
const int _kPinkyMcp = 17;

const List<int> _kFingerPip = [6, 10, 14, 18];
const List<int> _kFingerTip = [8, 12, 16, 20];
const List<int> _kKnuckles = [_kIndexMcp, _kMiddleMcp, _kRingMcp, _kPinkyMcp];

const double _kMinPalmSize = 1e-4;
const double _kThumbSplayThreshold = 0.9;
const double _kVerticalMinUpY = 0.06;
const double _kVerticalMinUpY2d = 0.05;
const double _kVerticalMinRatio = 1.1;
const double _kFlatEnterForwardZ = 0.045;
const double _kFlatExitForwardZ = 0.030;
const double _kFlatEnterRatio = 0.80;
const double _kFlatExitRatio = 0.55;

double _dist(NormPoint a, NormPoint b) {
  final dx = a.x - b.x;
  final dy = a.y - b.y;
  return math.sqrt(dx * dx + dy * dy);
}

class HandFeatures {
  const HandFeatures({
    required this.extended,
    required this.pinchDistance,
    required this.palmCenter,
    required this.palmSize,
    this.middlePinchDistance = double.infinity,
    this.upY = 0.0,
    this.sideX = 0.0,
    this.forwardZ = 0.0,
    this.hasWorld = false,
    this.isVerticalMiddlePinch = false,
  });

  /// Thumb first (`index 0`), then index, middle, ring, pinky.
  final List<bool> extended;
  final double pinchDistance;
  final double middlePinchDistance;
  final NormPoint palmCenter;
  final double palmSize;
  final double upY;
  final double sideX;
  final double forwardZ;
  final bool hasWorld;
  final bool isVerticalMiddlePinch;

  /// All four fingers (`index`, `middle`, `ring`, `pinky`) extended.
  bool get allFourFingersUp =>
      extended[1] && extended[2] && extended[3] && extended[4];

  /// Non-pinch fingers (`middle`, `ring`, `pinky`) extended for an OK pinch.
  bool get otherThreeFingersUp => extended[2] && extended[3] && extended[4];

  /// Non-pinch fingers (`index`, `ring`, `pinky`) extended for a middle pinch.
  bool get middlePinchOtherFingersUp =>
      extended[1] && extended[3] && extended[4];

  /// All four fingers curled down.
  bool get allFourFingersDown =>
      !extended[1] && !extended[2] && !extended[3] && !extended[4];

  /// True when fingertips are upright above the wrist rather than sideways/down.
  bool get isVertical {
    final minUpY = hasWorld ? _kVerticalMinUpY : _kVerticalMinUpY2d;
    return upY >= minUpY && upY >= sideX * _kVerticalMinRatio;
  }

  /// True when all 4 fingers point flat toward the camera (3D Z-depth gate).
  bool isFlatOpen({required bool currentlyFlat}) {
    if (!hasWorld || !allFourFingersUp) return false;
    final minZ = currentlyFlat ? _kFlatExitForwardZ : _kFlatEnterForwardZ;
    final minRatio = currentlyFlat ? _kFlatExitRatio : _kFlatEnterRatio;
    return forwardZ >= minZ && forwardZ >= upY * minRatio;
  }
}

HandFeatures computeFeatures(HandObservation obs) {
  final lm = obs.landmarks;
  final palmSize = math.max(_dist(lm[_kWrist], lm[_kMiddleMcp]), _kMinPalmSize);

  var cx = lm[_kWrist].x;
  var cy = lm[_kWrist].y;
  for (final k in _kKnuckles) {
    cx += lm[k].x;
    cy += lm[k].y;
  }
  final palmCenter = (x: cx / 5.0, y: cy / 5.0);

  final extended = List<bool>.filled(5, false);
  final thumbSplay = _dist(lm[_kThumbTip], lm[_kIndexMcp]) / palmSize;
  extended[0] = thumbSplay > _kThumbSplayThreshold;

  for (var i = 0; i < 4; i++) {
    extended[i + 1] =
        _dist(lm[_kFingerTip[i]], lm[_kWrist]) >
        _dist(lm[_kFingerPip[i]], lm[_kWrist]);
  }

  final pinchDistance = _dist(lm[_kThumbTip], lm[_kIndexTip]) / palmSize;
  final middlePinchDistance = _dist(lm[_kThumbTip], lm[_kMiddleTip]) / palmSize;

  final hasWorld = obs.worldLandmarks.length >= kLandmarkCount;
  final double upY;
  final double sideX;
  final double forwardZ;
  final bool isVerticalMiddlePinch;
  final minUpY = hasWorld ? _kVerticalMinUpY : _kVerticalMinUpY2d;

  if (hasWorld) {
    final w = obs.worldLandmarks;
    final wrist = w[_kWrist];
    final avgTipX = (w[12].x + w[16].x + w[20].x) / 3.0;
    final avgTipY = (w[12].y + w[16].y + w[20].y) / 3.0;
    final avgTipZ = (w[12].z + w[16].z + w[20].z) / 3.0;
    upY = wrist.y - avgTipY;
    sideX = (avgTipX - wrist.x).abs();
    forwardZ = wrist.z - avgTipZ;

    final midTipX = (w[8].x + w[16].x + w[20].x) / 3.0;
    final midTipY = (w[8].y + w[16].y + w[20].y) / 3.0;
    final midUpY = wrist.y - midTipY;
    final midSideX = (midTipX - wrist.x).abs();
    isVerticalMiddlePinch =
        midUpY >= minUpY && midUpY >= midSideX * _kVerticalMinRatio;
  } else {
    final wrist = lm[_kWrist];
    final avgTipX = (lm[12].x + lm[16].x + lm[20].x) / 3.0;
    final avgTipY = (lm[12].y + lm[16].y + lm[20].y) / 3.0;
    upY = wrist.y - avgTipY;
    sideX = (avgTipX - wrist.x).abs();
    forwardZ = 0.0;

    final midTipX = (lm[8].x + lm[16].x + lm[20].x) / 3.0;
    final midTipY = (lm[8].y + lm[16].y + lm[20].y) / 3.0;
    final midUpY = wrist.y - midTipY;
    final midSideX = (midTipX - wrist.x).abs();
    isVerticalMiddlePinch =
        midUpY >= minUpY && midUpY >= midSideX * _kVerticalMinRatio;
  }

  return HandFeatures(
    extended: extended,
    pinchDistance: pinchDistance,
    middlePinchDistance: middlePinchDistance,
    palmCenter: palmCenter,
    palmSize: palmSize,
    upY: upY,
    sideX: sideX,
    forwardZ: forwardZ,
    hasWorld: hasWorld,
    isVerticalMiddlePinch: isVerticalMiddlePinch,
  );
}
