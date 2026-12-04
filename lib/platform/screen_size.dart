/// Reads connected display resolution from Linux `/sys/class/drm` without
/// touching any display protocol.
library;

import 'dart:io';

({int width, int height})? detectLinuxScreenSize() {
  final drm = Directory('/sys/class/drm');
  if (!drm.existsSync()) return null;

  for (final entity in drm.listSync(followLinks: false)) {
    final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull;
    if (name == null || !name.contains('-')) continue;

    final statusFile = File('/sys/class/drm/$name/status');
    final modesFile = File('/sys/class/drm/$name/modes');
    if (!statusFile.existsSync() || !modesFile.existsSync()) continue;

    final status = statusFile.readAsStringSync().trim();
    if (status != 'connected') continue;

    final firstLine = modesFile.readAsLinesSync().firstOrNull?.trim() ?? '';
    final parts = firstLine.split('x');
    if (parts.length != 2) continue;

    final w = int.tryParse(parts[0]);
    final h = int.tryParse(parts[1]);
    if (w != null && h != null && w > 0 && h > 0) {
      return (width: w, height: h);
    }
  }
  return null;
}
