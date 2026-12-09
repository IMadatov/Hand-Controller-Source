/// Pure Dart implementation of [HandControllerEngine] over `libhand_tracker.so`.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../control/action_mapper.dart';
import '../control/bindings_store.dart';
import '../control/gesture_recognizer.dart';
import '../domain/bindings.dart';
import '../domain/observation.dart';
import '../platform/frame_source.dart';
import '../platform/input_injector.dart';
import '../tracker/ht_loader.dart';
import '../tracker/tracker_isolate.dart';
import 'engine.dart';

class DartEngine implements HandControllerEngine {
  DartEngine._(this._paths, this._store, BindingSet initialBindings)
      : _recognizer = GestureRecognizer(),
        _mapper = ActionMapper(initialBindings);

  /// Resolves `libhand_tracker.so` and its ONNX models, throwing
  /// [HtLibraryUnavailable] if missing or ABI-mismatched.
  factory DartEngine.open({String? libraryPath, BindingsStore? bindingsStore}) {
    final paths = resolveHtPaths(overrideLibraryPath: libraryPath);
    final store = bindingsStore ?? BindingsStore();
    return DartEngine._(paths, store, store.load());
  }

  final HtPaths _paths;
  final BindingsStore _store;
  final GestureRecognizer _recognizer;
  final ActionMapper _mapper;

  final _state = ValueNotifier<EngineState>(EngineState.initial);
  final _frames = StreamController<EngineFrame>.broadcast();

  TrackerIsolate? _worker;
  InputInjector _injector = NullInjector();
  bool _injectRequested = false;
  bool _disposed = false;

  @override
  ValueListenable<EngineState> get state => _state;

  @override
  Stream<EngineFrame> get frames => _frames.stream;

  @override
  Future<List<CameraDevice>> enumerateCameras() => enumerateLinuxCameras();

  @override
  Future<void> start({CameraDevice? camera, bool injectInput = false}) async {
    if (_disposed) return;
    if (_state.value.lifecycle.isLive ||
        _state.value.lifecycle == EngineLifecycle.starting) {
      return;
    }

    _state.value = _state.value.copyWith(
      lifecycle: EngineLifecycle.starting,
      fault: null,
    );

    try {
      var target = camera;
      if (target == null) {
        final cameras = await enumerateCameras();
        if (cameras.isEmpty) {
          throw StateError('No camera device found (/dev/video*).');
        }
        target = cameras.first;
      }

      _injectRequested = injectInput;
      _configureInjector(injectInput);

      _recognizer.reset();
      _mapper.reset();

      _worker = await TrackerIsolate.start(
        paths: _paths,
        devicePath: target.path,
        onFrame: _handleFrame,
        onError: _handleWorkerError,
        onExit: _handleWorkerExit,
      );

      if (_disposed) {
        await stop();
        return;
      }

      _state.value = _state.value.copyWith(
        lifecycle: EngineLifecycle.running,
        camera: target,
        fault: null,
      );
    } catch (e) {
      _injector.releaseAll();
      _injector.dispose();
      _injector = NullInjector();
      _state.value = _state.value.copyWith(
        lifecycle: EngineLifecycle.failed,
        sink: _injectRequested ? SinkStatus.unavailable : SinkStatus.observeOnly,
        fault: e.toString(),
      );
    }
  }

  void _configureInjector(bool inject) {
    _injector.releaseAll();
    _injector.dispose();

    if (!inject) {
      _injector = NullInjector();
      _state.value = _state.value.copyWith(
        sink: SinkStatus.observeOnly,
        sinkReason: null,
      );
      return;
    }

    final result = createPlatformInjector();
    if (result.injector != null) {
      _injector = result.injector!;
      _state.value = _state.value.copyWith(
        sink: SinkStatus.active,
        sinkReason: 'Active (${_injector.name})',
      );
    } else {
      _injector = NullInjector();
      _state.value = _state.value.copyWith(
        sink: SinkStatus.unavailable,
        sinkReason: result.reason ?? 'No working input injector available.',
      );
    }
  }

  void _handleFrame(TrackedFrame tf) {
    if (_disposed || !_state.value.lifecycle.isLive) return;

    final events = _recognizer.process(tf.hands, tf.timestampUs);
    final deliver = _state.value.lifecycle == EngineLifecycle.running &&
        _injectRequested &&
        _injector.isAvailable;

    final now = DateTime.now();
    final commands = _mapper.map(
      events,
      at: now,
      delivered: deliver,
    );
    commands.addAll(_mapper.mapPalmCursor(
      tf.hands,
      events,
      existing: commands,
      at: now,
      delivered: deliver,
    ));
    commands.addAll(_mapper.mapLeftDpad(
      tf.hands,
      at: now,
      delivered: deliver,
    ));

    if (deliver) {
      for (final record in commands) {
        _injector.send(record.command);
      }
    }

    _frames.add(EngineFrame(
      hands: tf.hands,
      events: events,
      commands: commands,
      metrics: EngineMetrics(
        fps: tf.fps,
        latencyMs: tf.latencyMs,
        droppedFrames: tf.droppedFrames,
      ),
      timestampUs: tf.timestampUs,
      dpadState: _mapper.latestDpadState,
    ));
  }

  void _handleWorkerError(String error) {
    _injector.releaseAll();
    _state.value = _state.value.copyWith(
      lifecycle: EngineLifecycle.failed,
      fault: error,
    );
  }

  void _handleWorkerExit() {
    _injector.releaseAll();
    if (!_disposed && _state.value.lifecycle.isLive) {
      _state.value = _state.value.copyWith(lifecycle: EngineLifecycle.stopped);
    }
  }

  @override
  Future<void> stop() async {
    _injector.releaseAll();
    final worker = _worker;
    _worker = null;
    if (worker != null) {
      await worker.stop();
    }
    _injector.dispose();
    _injector = NullInjector();
    _recognizer.reset();
    _mapper.reset();
    if (!_disposed && _state.value.lifecycle != EngineLifecycle.failed) {
      _state.value = _state.value.copyWith(lifecycle: EngineLifecycle.stopped);
    }
  }

  @override
  Future<void> setPaused(bool paused) async {
    if (!_state.value.lifecycle.isLive) return;
    if (paused) {
      _injector.releaseAll();
      _state.value = _state.value.copyWith(lifecycle: EngineLifecycle.paused);
    } else {
      _state.value = _state.value.copyWith(lifecycle: EngineLifecycle.running);
    }
  }

  @override
  Future<void> setInjectInput(bool inject) async {
    _injectRequested = inject;
    if (_state.value.lifecycle.isLive) {
      _configureInjector(inject);
    } else {
      _state.value = _state.value.copyWith(
        sink: inject ? SinkStatus.unavailable : SinkStatus.observeOnly,
        sinkReason: null,
      );
    }
  }

  @override
  Future<BindingSet> loadBindings() async {
    final loaded = _store.load();
    _mapper.setBindings(loaded);
    return loaded;
  }

  @override
  Future<void> saveBindings(BindingSet set) async {
    _store.save(set);
    _mapper.setBindings(set);
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await stop();
    await _frames.close();
    _state.dispose();
  }
}
