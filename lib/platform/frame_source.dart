/// Platform-neutral camera capture interface.
library;

import 'dart:ffi';
import 'dart:io';

import '../domain/observation.dart';

abstract interface class FrameSource {
  int get width;
  int get height;

  /// Captures one frame as tightly packed RGB8 (`width * height * 3` bytes)
  /// into [dst]. Returns false if interrupted/ended, throws on fatal device
  /// errors.
  bool grabRgb(
    Pointer<Uint8> dst, {
    bool mirror = true,
    Pointer<Int32>? stopFlag,
  });

  void close();
}

/// Discovers connected V4L2 video capture devices on Linux (`/dev/video*`).
Future<List<CameraDevice>> enumerateLinuxCameras() async {
  if (!Platform.isLinux) return const [];

  final devDir = Directory('/dev');
  if (!devDir.existsSync()) return const [];

  final indices = <int>[];
  for (final entity in devDir.listSync(followLinks: false)) {
    final name = entity.uri.pathSegments.last;
    if (!name.startsWith('video')) continue;
    final index = int.tryParse(name.substring(5));
    if (index != null) indices.add(index);
  }
  indices.sort();

  final cameras = <CameraDevice>[];
  for (final index in indices) {
    final path = '/dev/video$index';
    var label = path;
    final nameFile = File('/sys/class/video4linux/video$index/name');
    if (nameFile.existsSync()) {
      final raw = nameFile.readAsStringSync().trim();
      if (raw.isNotEmpty) label = raw;
    }
    cameras.add(CameraDevice(id: '$index', name: label, path: path));
  }
  return cameras;
}
