/// Locates and loads `libhand_tracker.so` + its ONNX model files, and
/// provides minimal native memory helpers (no external `package:ffi` needed).
library;

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'ht_bindings.dart';

class HtLibraryUnavailable implements Exception {
  HtLibraryUnavailable(this.message);

  final String message;

  @override
  String toString() => message;
}

class HtPaths {
  const HtPaths({
    required this.libraryPath,
    required this.palmModelPath,
    required this.landmarkModelPath,
  });

  final String libraryPath;
  final String palmModelPath;
  final String landmarkModelPath;
}

const _soname = 'libhand_tracker.so';
const _palmModelFile = 'palm_detection_mediapipe_2023feb.onnx';
const _landmarkModelFile = 'handpose_estimation_mediapipe_2023feb.onnx';

/// Resolves `libhand_tracker.so` and both ONNX model files, and checks that
/// the shared library loads with [kHtAbiVersion].
HtPaths resolveHtPaths({String? overrideLibraryPath}) {
  final libPath = overrideLibraryPath ?? _locateLibrary();
  if (libPath == null) {
    throw HtLibraryUnavailable(
      'Could not find $_soname. Set HT_LIBRARY or build ../hand-tracker.',
    );
  }

  final palmPath = _locateModel(
    envVar: 'HT_PALM_MODEL',
    fileName: _palmModelFile,
    depsDir: 'ht_palm_model-src',
  );
  if (palmPath == null) {
    throw HtLibraryUnavailable(
      'Could not find $_palmModelFile. Set HT_PALM_MODEL or build ../hand-tracker.',
    );
  }

  final landmarkPath = _locateModel(
    envVar: 'HT_LANDMARK_MODEL',
    fileName: _landmarkModelFile,
    depsDir: 'ht_landmark_model-src',
  );
  if (landmarkPath == null) {
    throw HtLibraryUnavailable(
      'Could not find $_landmarkModelFile. Set HT_LANDMARK_MODEL or build ../hand-tracker.',
    );
  }

  // Verify the shared library opens and matches the expected C ABI version.
  openHtLibrary(libPath);

  return HtPaths(
    libraryPath: libPath,
    palmModelPath: palmPath,
    landmarkModelPath: landmarkPath,
  );
}

HtLibrary openHtLibrary(String path) {
  final DynamicLibrary dylib;
  try {
    dylib = DynamicLibrary.open(path);
  } on ArgumentError catch (e) {
    throw HtLibraryUnavailable('Could not open $path: $e');
  }

  final lib = HtLibrary(dylib);
  final actual = lib.abiVersion();
  if (actual != kHtAbiVersion) {
    throw HtLibraryUnavailable(
      'ABI mismatch: $path reports version $actual, expected $kHtAbiVersion.',
    );
  }
  return lib;
}

String? _locateLibrary() {
  final fromEnv = Platform.environment['HT_LIBRARY'];
  if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv;

  final exeDir = File(Platform.resolvedExecutable).parent;
  for (final candidate in [
    '${exeDir.path}/lib/$_soname',
    '${exeDir.path}/$_soname',
  ]) {
    if (File(candidate).existsSync()) return candidate;
  }

  for (final start in [exeDir, Directory.current]) {
    var dir = start;
    for (var i = 0; i < 10; i++) {
      for (final candidate in [
        '${dir.path}/hand-tracker/build/c_api/$_soname',
        '${dir.path}/build/c_api/$_soname',
      ]) {
        if (File(candidate).existsSync()) return candidate;
      }
      if (dir.parent.path == dir.path) break;
      dir = dir.parent;
    }
  }
  return null;
}

String? _locateModel({
  required String envVar,
  required String fileName,
  required String depsDir,
}) {
  final fromEnv = Platform.environment[envVar];
  if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv;

  final exeDir = File(Platform.resolvedExecutable).parent;
  for (final candidate in [
    '${exeDir.path}/models/$fileName',
    '${exeDir.path}/data/models/$fileName',
  ]) {
    if (File(candidate).existsSync()) return candidate;
  }

  for (final start in [exeDir, Directory.current]) {
    var dir = start;
    for (var i = 0; i < 10; i++) {
      for (final candidate in [
        '${dir.path}/hand-tracker/build/_deps/$depsDir/$fileName',
        '${dir.path}/build/_deps/$depsDir/$fileName',
      ]) {
        if (File(candidate).existsSync()) return candidate;
      }
      if (dir.parent.path == dir.path) break;
      dir = dir.parent;
    }
  }
  return null;
}

typedef _CallocNative = Pointer<Void> Function(Size count, Size size);
typedef _CallocDart = Pointer<Void> Function(int count, int size);
typedef _FreeNative = Void Function(Pointer<Void> ptr);
typedef _FreeDart = void Function(Pointer<Void> ptr);

final _libc = DynamicLibrary.process();
final _calloc =
    _libc.lookupFunction<_CallocNative, _CallocDart>('calloc');
final _free = _libc.lookupFunction<_FreeNative, _FreeDart>('free');

/// Simple native zero-initialized allocator backed by libc `calloc`/`free`.
final class NativeArena {
  final List<Pointer<Void>> _allocations = [];

  Pointer<T> allocate<T extends NativeType>({int count = 1, int? byteSize}) {
    final bytes = byteSize ?? 1;
    final ptr = _calloc(count, bytes);
    if (ptr == nullptr) {
      throw StateError('native calloc failed ($count x $bytes bytes)');
    }
    _allocations.add(ptr);
    return ptr.cast<T>();
  }

  Pointer<Uint8> allocateBytes(int byteCount) =>
      allocate<Uint8>(count: byteCount, byteSize: 1);

  Pointer<Uint8> toUtf8(String value) {
    final encoded = utf8.encode(value);
    final ptr = allocateBytes(encoded.length + 1);
    ptr.asTypedList(encoded.length + 1)
      ..setRange(0, encoded.length, encoded)
      ..[encoded.length] = 0;
    return ptr;
  }

  void releaseAll() {
    for (final ptr in _allocations) {
      _free(ptr);
    }
    _allocations.clear();
  }
}

String fromNativeUtf8(Pointer<Uint8> ptr, int maxLength) {
  if (ptr == nullptr || maxLength <= 0) return '';
  final view = ptr.asTypedList(maxLength);
  var end = view.indexOf(0);
  if (end < 0) end = maxLength;
  return utf8.decode(view.sublist(0, end), allowMalformed: true);
}
