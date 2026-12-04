/// `dart:ffi` mirror of `hand-tracker/c_api/include/ht/hand_tracker.h` (ABI v4).
library;

import 'dart:ffi';

const int kHtAbiVersion = 4;
const int kHtLandmarkCount = 21;

const int kHtPixelRgb8 = 0;
const int kHtPixelBgr8 = 1;

const int kHtHandednessUnknown = 0;
const int kHtHandednessLeft = 1;
const int kHtHandednessRight = 2;

final class HtPoint extends Struct {
  @Float()
  external double x;

  @Float()
  external double y;
}

final class HtPoint3 extends Struct {
  @Float()
  external double x;

  @Float()
  external double y;

  @Float()
  external double z;
}

final class HtHand extends Struct {
  @Uint32()
  external int trackId;

  @Int32()
  external int handedness;

  @Float()
  external double handednessScore;

  @Float()
  external double presence;

  @Int64()
  external int timestampUs;

  @Array(kHtLandmarkCount)
  external Array<HtPoint> landmarks;

  @Array(kHtLandmarkCount)
  external Array<Float> landmarkZ;

  @Array(kHtLandmarkCount)
  external Array<HtPoint3> worldLandmarks;
}

final class HtImage extends Struct {
  external Pointer<Uint8> data;

  @Int32()
  external int width;

  @Int32()
  external int height;

  @Int32()
  external int stride;

  @Int32()
  external int format;
}

final class HtTracker extends Opaque {}

final class HtConfig extends Struct {
  external Pointer<Uint8> palmModelPath;
  external Pointer<Uint8> landmarkModelPath;

  @Int32()
  external int maxHands;

  @Float()
  external double minPresence;

  @Int32()
  external int intraOpThreads;

  @Int32()
  external int redetectInterval;

  @Int32()
  external int inputMirrored;
}

typedef _AbiVersionNative = Int32 Function();
typedef AbiVersionDart = int Function();

typedef _ConfigDefaultsNative = Void Function(Pointer<HtConfig> out);
typedef ConfigDefaultsDart = void Function(Pointer<HtConfig> out);

typedef _TrackerCreateNative = Pointer<HtTracker> Function(
  Pointer<HtConfig> config,
  Pointer<Uint8> error,
  Int32 errorCapacity,
);
typedef TrackerCreateDart = Pointer<HtTracker> Function(
  Pointer<HtConfig> config,
  Pointer<Uint8> error,
  int errorCapacity,
);

typedef _TrackerDestroyNative = Void Function(Pointer<HtTracker> tracker);
typedef TrackerDestroyDart = void Function(Pointer<HtTracker> tracker);

typedef _TrackerProcessNative = Int32 Function(
  Pointer<HtTracker> tracker,
  Pointer<HtImage> image,
  Int64 timestampUs,
  Pointer<HtHand> outHands,
  Int32 handCapacity,
  Pointer<Int32> outCount,
  Pointer<Uint8> error,
  Int32 errorCapacity,
);
typedef TrackerProcessDart = int Function(
  Pointer<HtTracker> tracker,
  Pointer<HtImage> image,
  int timestampUs,
  Pointer<HtHand> outHands,
  int handCapacity,
  Pointer<Int32> outCount,
  Pointer<Uint8> error,
  int errorCapacity,
);

typedef _TrackerResetNative = Void Function(Pointer<HtTracker> tracker);
typedef TrackerResetDart = void Function(Pointer<HtTracker> tracker);

class HtLibrary {
  HtLibrary(DynamicLibrary dylib)
      : abiVersion =
            dylib.lookupFunction<_AbiVersionNative, AbiVersionDart>(
                'ht_abi_version'),
        configDefaults =
            dylib.lookupFunction<_ConfigDefaultsNative, ConfigDefaultsDart>(
                'ht_config_defaults'),
        trackerCreate =
            dylib.lookupFunction<_TrackerCreateNative, TrackerCreateDart>(
                'ht_tracker_create'),
        trackerDestroy =
            dylib.lookupFunction<_TrackerDestroyNative, TrackerDestroyDart>(
                'ht_tracker_destroy'),
        trackerProcess =
            dylib.lookupFunction<_TrackerProcessNative, TrackerProcessDart>(
                'ht_tracker_process'),
        trackerReset =
            dylib.lookupFunction<_TrackerResetNative, TrackerResetDart>(
                'ht_tracker_reset');

  final AbiVersionDart abiVersion;
  final ConfigDefaultsDart configDefaults;
  final TrackerCreateDart trackerCreate;
  final TrackerDestroyDart trackerDestroy;
  final TrackerProcessDart trackerProcess;
  final TrackerResetDart trackerReset;
}
