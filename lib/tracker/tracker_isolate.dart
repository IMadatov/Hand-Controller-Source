/// Dedicated worker Isolate that captures frames from V4L2 and calls
/// `libhand_tracker.so` (`ht_tracker_process`) without blocking the UI thread.
library;

import 'dart:async';
import 'dart:ffi';
import 'dart:isolate';

import '../domain/gesture.dart';
import '../domain/observation.dart';
import '../platform/v4l2_frame_source.dart';
import 'ht_bindings.dart';
import 'ht_loader.dart';

/// One processed frame emitted by [TrackerIsolate] to the UI isolate.
class TrackedFrame {
  const TrackedFrame({
    required this.hands,
    required this.timestampUs,
    required this.fps,
    required this.latencyMs,
    required this.droppedFrames,
  });

  final List<HandObservation> hands;
  final int timestampUs;
  final double fps;
  final double latencyMs;
  final int droppedFrames;
}

class TrackerIsolate {
  TrackerIsolate._(
    this._isolate,
    this._receivePort,
    this._exitPort,
    this._errorPort,
    this._exited,
    this._flagArena,
    this._stopFlag,
  );

  final Isolate _isolate;
  final ReceivePort _receivePort;
  final ReceivePort _exitPort;
  final ReceivePort _errorPort;
  final Completer<void> _exited;
  final NativeArena _flagArena;
  final Pointer<Int32> _stopFlag;
  bool _stopped = false;

  static Future<TrackerIsolate> start({
    required HtPaths paths,
    required String devicePath,
    required void Function(TrackedFrame frame) onFrame,
    required void Function(String error) onError,
    required void Function() onExit,
    int maxHands = 2,
    int intraOpThreads = 4,
    int redetectInterval = 10,
    bool mirror = true,
  }) async {
    final flagArena = NativeArena();
    final stopFlag = flagArena.allocate<Int32>(byteSize: 4);
    stopFlag.value = 0;

    final receivePort = ReceivePort();
    final exitPort = ReceivePort();
    final errorPort = ReceivePort();
    final readyCompleter = Completer<void>();
    final exited = Completer<void>();

    receivePort.listen((message) {
      if (message == _kReadySignal) {
        if (!readyCompleter.isCompleted) readyCompleter.complete();
        return;
      }
      if (message is _WorkerFailure) {
        if (!readyCompleter.isCompleted) {
          readyCompleter.completeError(StateError(message.message));
        } else {
          onError(message.message);
        }
        return;
      }
      if (message is TrackedFrame) {
        onFrame(message);
      }
    });

    errorPort.listen((dynamic pair) {
      final msg = pair is List && pair.isNotEmpty
          ? pair.first.toString()
          : pair.toString();
      if (!readyCompleter.isCompleted) {
        readyCompleter.completeError(StateError(msg));
      } else {
        onError(msg);
      }
    });

    exitPort.listen((_) {
      if (!exited.isCompleted) exited.complete();
      onExit();
    });

    final isolate = await Isolate.spawn(
      _workerEntry,
      _WorkerArgs(
        sendPort: receivePort.sendPort,
        stopFlagAddress: stopFlag.address,
        libraryPath: paths.libraryPath,
        palmModelPath: paths.palmModelPath,
        landmarkModelPath: paths.landmarkModelPath,
        devicePath: devicePath,
        maxHands: maxHands,
        intraOpThreads: intraOpThreads,
        redetectInterval: redetectInterval,
        mirror: mirror,
      ),
      onExit: exitPort.sendPort,
      onError: errorPort.sendPort,
      debugName: 'hand_tracker_worker',
    );

    final instance = TrackerIsolate._(
      isolate,
      receivePort,
      exitPort,
      errorPort,
      exited,
      flagArena,
      stopFlag,
    );

    try {
      await readyCompleter.future;
      return instance;
    } catch (_) {
      await instance.stop();
      rethrow;
    }
  }

  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    _stopFlag.value = 1;
    // Give the worker up to 1s to exit its poll loop and free native resources
    // cleanly before force-killing.
    try {
      await _exited.future.timeout(const Duration(seconds: 1));
    } on TimeoutException {
      _isolate.kill(priority: Isolate.immediate);
    } finally {
      _receivePort.close();
      _exitPort.close();
      _errorPort.close();
      _flagArena.releaseAll();
    }
  }
}

const String _kReadySignal = '__ht_ready__';

final class _WorkerFailure {
  const _WorkerFailure(this.message);
  final String message;
}

final class _WorkerArgs {
  const _WorkerArgs({
    required this.sendPort,
    required this.stopFlagAddress,
    required this.libraryPath,
    required this.palmModelPath,
    required this.landmarkModelPath,
    required this.devicePath,
    required this.maxHands,
    required this.intraOpThreads,
    required this.redetectInterval,
    required this.mirror,
  });

  final SendPort sendPort;
  final int stopFlagAddress;
  final String libraryPath;
  final String palmModelPath;
  final String landmarkModelPath;
  final String devicePath;
  final int maxHands;
  final int intraOpThreads;
  final int redetectInterval;
  final bool mirror;
}

void _workerEntry(_WorkerArgs args) {
  final stopFlag = Pointer<Int32>.fromAddress(args.stopFlagAddress);
  final arena = NativeArena();
  Pointer<HtTracker> tracker = nullptr;
  HtLibrary? lib;
  V4l2FrameSource? camera;

  try {
    lib = openHtLibrary(args.libraryPath);

    final cfg = arena.allocate<HtConfig>(byteSize: sizeOf<HtConfig>());
    lib.configDefaults(cfg);
    cfg.ref
      ..palmModelPath = arena.toUtf8(args.palmModelPath)
      ..landmarkModelPath = arena.toUtf8(args.landmarkModelPath)
      ..maxHands = args.maxHands
      ..intraOpThreads = args.intraOpThreads
      ..redetectInterval = args.redetectInterval
      ..inputMirrored = args.mirror ? 1 : 0;

    const errCap = 512;
    final errBuf = arena.allocateBytes(errCap);
    tracker = lib.trackerCreate(cfg, errBuf, errCap);
    if (tracker == nullptr) {
      throw StateError(
          'ht_tracker_create failed: ${fromNativeUtf8(errBuf, errCap)}');
    }

    camera = V4l2FrameSource.open(args.devicePath);
    final width = camera.width;
    final height = camera.height;
    final rgbPtr = arena.allocateBytes(width * height * 3);

    final img = arena.allocate<HtImage>(byteSize: sizeOf<HtImage>());
    img.ref
      ..data = rgbPtr
      ..width = width
      ..height = height
      ..stride = width * 3
      ..format = kHtPixelRgb8;

    final outHands = arena.allocate<HtHand>(
      count: args.maxHands,
      byteSize: sizeOf<HtHand>(),
    );
    final outCount = arena.allocate<Int32>(byteSize: 4);

    args.sendPort.send(_kReadySignal);

    final clock = Stopwatch()..start();
    var emaFps = 0.0;
    var prevFrameUs = 0;
    var firstFrame = true;
    var totalDropped = 0;

    while (stopFlag.value == 0) {
      if (!camera.grabRgb(rgbPtr, mirror: args.mirror, stopFlag: stopFlag)) {
        break;
      }

      final startUs = clock.elapsedMicroseconds;
      final ok = lib.trackerProcess(
        tracker,
        img,
        startUs,
        outHands,
        args.maxHands,
        outCount,
        errBuf,
        errCap,
      );
      if (ok == 0) {
        throw StateError(
            'ht_tracker_process failed: ${fromNativeUtf8(errBuf, errCap)}');
      }
      final endUs = clock.elapsedMicroseconds;
      final latencyMs = (endUs - startUs) / 1000.0;

      if (firstFrame) {
        emaFps = latencyMs > 0 ? 1000.0 / latencyMs : 0.0;
        firstFrame = false;
      } else {
        final dtMs = ((startUs - prevFrameUs) / 1000.0).clamp(1.0, 1000.0);
        final instFps = 1000.0 / dtMs;
        emaFps = 0.90 * emaFps + 0.10 * instFps;
      }
      prevFrameUs = startUs;
      totalDropped += camera.lastDroppedCount;

      final count = outCount.value;
      final hands = <HandObservation>[
        for (var i = 0; i < count; i++) _decodeHand(outHands[i]),
      ];

      args.sendPort.send(TrackedFrame(
        hands: hands,
        timestampUs: startUs,
        fps: emaFps,
        latencyMs: latencyMs,
        droppedFrames: totalDropped,
      ));
    }
  } catch (e) {
    args.sendPort.send(_WorkerFailure(e.toString()));
  } finally {
    camera?.close();
    if (lib != null && tracker != nullptr) {
      lib.trackerDestroy(tracker);
    }
    arena.releaseAll();
  }
}

HandObservation _decodeHand(HtHand raw) {
  final landmarks = <NormPoint>[
    for (var i = 0; i < kHtLandmarkCount; i++)
      (x: raw.landmarks[i].x, y: raw.landmarks[i].y),
  ];
  final landmarkZ = <double>[
    for (var i = 0; i < kHtLandmarkCount; i++) raw.landmarkZ[i],
  ];
  final worldLandmarks = <NormPoint3>[
    for (var i = 0; i < kHtLandmarkCount; i++)
      (
        x: raw.worldLandmarks[i].x,
        y: raw.worldLandmarks[i].y,
        z: raw.worldLandmarks[i].z,
      ),
  ];

  final handedness = switch (raw.handedness) {
    kHtHandednessLeft => Handedness.left,
    kHtHandednessRight => Handedness.right,
    _ => Handedness.unknown,
  };

  return HandObservation(
    trackId: raw.trackId,
    handedness: handedness,
    handednessScore: raw.handednessScore,
    presence: raw.presence,
    landmarks: landmarks,
    landmarkZ: landmarkZ,
    worldLandmarks: worldLandmarks,
    timestampUs: raw.timestampUs,
  );
}
