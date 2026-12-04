/// Built-in 60 fps animated hand-gesture demos for the Setup wizard.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/observation.dart';
import '../theme/tokens.dart';

enum DemoKind {
  moveCursor,
  fistClutch,
  leftClick,
  rightClick,
  scroll,
  dpadUp,
  dpadDown,
  dpadLeft,
  dpadRight,
}

class GestureDemoView extends StatefulWidget {
  const GestureDemoView({
    super.key,
    required this.demo,
    this.keyBadge,
    this.caption,
  });

  final DemoKind demo;
  final String? keyBadge;
  final String? caption;

  @override
  State<GestureDemoView> createState() => _GestureDemoViewState();
}

class _GestureDemoViewState extends State<GestureDemoView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(HcRadius.md),
        child: Container(
          height: 154,
          decoration: BoxDecoration(
            color: HcColors.canvas,
            borderRadius: BorderRadius.circular(HcRadius.md),
            border: Border.all(color: HcColors.border),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => CustomPaint(
                  painter: _GestureDemoPainter(
                    demo: widget.demo,
                    t: _controller.value,
                    keyBadge: widget.keyBadge,
                  ),
                ),
              ),
              if (widget.caption != null)
                Positioned(
                  bottom: HcSpace.sm,
                  right: HcSpace.sm,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: HcColors.canvas.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(HcRadius.sm),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      child: Text(
                        widget.caption!,
                        style: const TextStyle(
                          fontFamily: HcFont.mono,
                          fontSize: 9,
                          letterSpacing: 0.8,
                          color: HcColors.textFaint,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

class _GestureDemoPainter extends CustomPainter {
  const _GestureDemoPainter({
    required this.demo,
    required this.t,
    this.keyBadge,
  });

  final DemoKind demo;
  final double t;
  final String? keyBadge;

  @override
  void paint(Canvas canvas, Size size) {
    _paintGrid(canvas, size);

    switch (demo) {
      case DemoKind.moveCursor:
        _paintMoveCursor(canvas, size);
      case DemoKind.fistClutch:
        _paintFistClutch(canvas, size);
      case DemoKind.leftClick:
        _paintLeftClick(canvas, size);
      case DemoKind.rightClick:
        _paintRightClick(canvas, size);
      case DemoKind.scroll:
        _paintScroll(canvas, size);
      case DemoKind.dpadUp:
        _paintDpad(canvas, size, 0, -1, keyBadge ?? '↑');
      case DemoKind.dpadDown:
        _paintDpad(canvas, size, 0, 1, keyBadge ?? '↓');
      case DemoKind.dpadLeft:
        _paintDpad(canvas, size, -1, 0, keyBadge ?? '←');
      case DemoKind.dpadRight:
        _paintDpad(canvas, size, 1, 0, keyBadge ?? '→');
    }
  }

  void _paintGrid(Canvas canvas, Size size) {
    final line = Paint()
      ..color = HcColors.border.withValues(alpha: 0.28)
      ..strokeWidth = 1;
    for (var i = 1; i < 3; i++) {
      final x = size.width * i / 3;
      final y = size.height * i / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  void _paintMoveCursor(Canvas canvas, Size size) {
    final rx = size.width * 0.085;
    final ry = size.height * 0.14;
    final baseHand = Offset(size.width * 0.28, size.height * 0.56);
    final baseCur = Offset(size.width * 0.72, size.height * 0.52);

    Offset offsetAt(double phase) {
      final a = phase * math.pi * 2;
      return Offset(math.sin(a) * rx, math.sin(a * 2) * ry * 0.65);
    }

    final delta = offsetAt(t);
    // Fading trail under cursor.
    for (var i = 1; i <= 8; i++) {
      final prev = offsetAt((t - i * 0.025) % 1.0);
      canvas.drawCircle(
        baseCur + prev,
        2.0,
        Paint()
          ..color = HcColors.handRight.withValues(alpha: (1 - i / 9) * 0.45),
      );
    }
    _drawCursorArrow(canvas, baseCur + delta, HcColors.handRight);

    _drawHand(
      canvas,
      center: baseHand + delta,
      size: size.height * 0.26,
      color: HcColors.handRight,
      mirror: false,
      thumb: 1,
      index: 1,
      middle: 1,
      ring: 1,
      pinky: 1,
    );
  }

  void _paintFistClutch(Canvas canvas, Size size) {
    final travel = size.width * 0.14;
    final double handShift;
    final double curShift;
    final double openness;
    final bool paused;

    if (t < 0.34) {
      final u = _smooth(t / 0.34);
      handShift = -0.5 + u;
      curShift = -0.5 + u;
      openness = 1.0;
      paused = false;
    } else if (t < 0.46) {
      final u = _smooth((t - 0.34) / 0.12);
      handShift = 0.5;
      curShift = 0.5;
      openness = 1.0 - u;
      paused = u > 0.4;
    } else if (t < 0.84) {
      final u = _smooth((t - 0.46) / 0.38);
      handShift = 0.5 - u;
      curShift = 0.5;
      openness = 0.0;
      paused = true;
    } else {
      final u = _smooth((t - 0.84) / 0.16);
      handShift = -0.5;
      curShift = 0.5 - u;
      openness = u;
      paused = u < 0.6;
    }

    final handCenter =
        Offset(size.width * 0.28 + handShift * travel, size.height * 0.56);
    final curCenter =
        Offset(size.width * 0.72 + curShift * travel * 0.9, size.height * 0.52);

    _drawCursorArrow(
      canvas,
      curCenter,
      paused ? HcColors.textFaint : HcColors.handRight,
    );
    if (paused) {
      final p = Paint()
        ..color = HcColors.warn
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      final badgeCenter = curCenter + const Offset(16, -8);
      canvas.drawCircle(
        badgeCenter,
        8,
        Paint()..color = HcColors.warnBackground,
      );
      canvas.drawLine(
        badgeCenter + const Offset(-2.5, -3.5),
        badgeCenter + const Offset(-2.5, 3.5),
        p,
      );
      canvas.drawLine(
        badgeCenter + const Offset(2.5, -3.5),
        badgeCenter + const Offset(2.5, 3.5),
        p,
      );
    }

    _drawHand(
      canvas,
      center: handCenter,
      size: size.height * 0.26,
      color: paused ? HcColors.textMuted : HcColors.handRight,
      mirror: false,
      thumb: openness,
      index: openness,
      middle: openness,
      ring: openness,
      pinky: openness,
    );
  }

  void _paintLeftClick(Canvas canvas, Size size) {
    final double pinch;
    final double drag;
    if (t < 0.18) {
      pinch = 0.0;
      drag = 0.0;
    } else if (t < 0.34) {
      pinch = _smooth((t - 0.18) / 0.16);
      drag = 0.0;
    } else if (t < 0.76) {
      pinch = 1.0;
      drag = _smooth((t - 0.34) / 0.42);
    } else {
      final r = _smooth((t - 0.76) / 0.24);
      pinch = 1.0 - r;
      drag = 1.0 - r;
    }

    final dragDx = drag * size.width * 0.07;
    final handCenter = Offset(size.width * 0.27 + dragDx, size.height * 0.58);
    final boxOrigin = Offset(size.width * 0.64, size.height * 0.34);
    final boxSize = Size(
      14 + drag * size.width * 0.13,
      14 + drag * size.height * 0.30,
    );

    if (drag > 0.05) {
      final rect = boxOrigin & boxSize;
      canvas.drawRect(
        rect,
        Paint()..color = HcColors.handRight.withValues(alpha: 0.18),
      );
      canvas.drawRect(
        rect,
        Paint()
          ..color = HcColors.handRight.withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    if (t >= 0.28 && t < 0.52) {
      final rp = (t - 0.28) / 0.24;
      canvas.drawCircle(
        boxOrigin,
        4 + rp * 12,
        Paint()
          ..color = HcColors.handRight.withValues(alpha: (1 - rp) * 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    _drawCursorArrow(
      canvas,
      boxOrigin + Offset(boxSize.width - 14, boxSize.height - 14),
      pinch > 0.5 ? HcColors.ok : HcColors.handRight,
    );

    _drawHand(
      canvas,
      center: handCenter,
      size: size.height * 0.26,
      color: HcColors.handRight,
      mirror: false,
      thumb: 1.0 - 0.28 * pinch,
      index: 1.0 - 0.28 * pinch,
      middle: 1.0,
      ring: 1.0,
      pinky: 1.0,
      pinchLm: Lm.index,
      pinchAmount: pinch,
    );
  }

  void _paintRightClick(Canvas canvas, Size size) {
    final double pinch;
    if (t < 0.20) {
      pinch = 0.0;
    } else if (t < 0.38) {
      pinch = _smooth((t - 0.20) / 0.18);
    } else if (t < 0.72) {
      pinch = 1.0;
    } else {
      pinch = 1.0 - _smooth((t - 0.72) / 0.28);
    }

    final handCenter = Offset(size.width * 0.28, size.height * 0.58);
    final anchor = Offset(size.width * 0.64, size.height * 0.36);

    if (t >= 0.32 && t < 0.58) {
      final rp = (t - 0.32) / 0.26;
      canvas.drawCircle(
        anchor,
        4 + rp * 12,
        Paint()
          ..color = HcColors.handRight.withValues(alpha: (1 - rp) * 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    if (pinch > 0.35) {
      final alpha = ((pinch - 0.35) / 0.65).clamp(0.0, 1.0);
      final menuRect =
          RRect.fromRectAndRadius(anchor & const Size(48, 44), const Radius.circular(5));
      canvas.drawRRect(
        menuRect,
        Paint()..color = HcColors.surfaceRaised.withValues(alpha: alpha),
      );
      canvas.drawRRect(
        menuRect,
        Paint()
          ..color = HcColors.handRight.withValues(alpha: alpha * 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      final bar = Paint()
        ..color = HcColors.textMuted.withValues(alpha: alpha)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 3; i++) {
        final y = anchor.dy + 11 + i * 11;
        canvas.drawLine(
          Offset(anchor.dx + 8, y),
          Offset(anchor.dx + (i == 1 ? 30 : 38), y),
          bar,
        );
      }
    }
    _drawCursorArrow(
      canvas,
      anchor - const Offset(2, 2),
      pinch > 0.5 ? HcColors.ok : HcColors.handRight,
    );

    _drawHand(
      canvas,
      center: handCenter,
      size: size.height * 0.26,
      color: HcColors.handRight,
      mirror: false,
      thumb: 1.0 - 0.4 * pinch,
      index: 1.0,
      middle: 1.0 - 0.55 * pinch,
      ring: 1.0,
      pinky: 1.0,
      pinchLm: Lm.middle,
      pinchAmount: pinch,
    );
  }

  void _paintScroll(Canvas canvas, Size size) {
    final dy = math.sin(t * math.pi * 2) * size.height * 0.16;
    final handCenter = Offset(size.width * 0.29, size.height * 0.55 + dy);

    // Mini scroll pane + moving scrollbar thumb on the right.
    final track = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width * 0.72, size.height * 0.50),
        width: 58,
        height: 76,
      ),
      const Radius.circular(6),
    );
    canvas.drawRRect(track, Paint()..color = HcColors.surfaceRaised);
    canvas.drawRRect(
      track,
      Paint()
        ..color = HcColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final scrollFrac = (math.sin(t * math.pi * 2) + 1) * 0.5;
    final linePaint = Paint()
      ..color = HcColors.textFaint
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final y = track.top + 16 + i * 14 + (0.5 - scrollFrac) * 8;
      if (y > track.top + 8 && y < track.bottom - 8) {
        canvas.drawLine(
          Offset(track.left + 10, y),
          Offset(track.right - 18, y),
          linePaint,
        );
      }
    }
    final thumbY = track.top + 10 + scrollFrac * (track.height - 34);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(track.right - 9, thumbY, 4, 16),
        const Radius.circular(2),
      ),
      Paint()..color = HcColors.handRight,
    );

    _drawHand(
      canvas,
      center: handCenter,
      size: size.height * 0.27,
      color: HcColors.handRight,
      mirror: false,
      ySquash: 0.42,
      thumb: 1,
      index: 1,
      middle: 1,
      ring: 1,
      pinky: 1,
    );
  }

  void _paintDpad(
    Canvas canvas,
    Size size,
    double dirX,
    double dirY,
    String glyph,
  ) {
    final double push;
    if (t < 0.16) {
      push = 0.0;
    } else if (t < 0.34) {
      push = _smooth((t - 0.16) / 0.18);
    } else if (t < 0.74) {
      push = 1.0;
    } else {
      push = 1.0 - _smooth((t - 0.74) / 0.26);
    }

    final anchor = Offset(size.width * 0.32, size.height * 0.54);
    final ringRadius = size.height * 0.14;
    final shift = Offset(dirX, dirY) * (ringRadius * 1.45 * push);
    final active = push > 0.65;

    // Center anchor + threshold ring.
    canvas.drawCircle(
      anchor,
      ringRadius,
      Paint()
        ..color = HcColors.border.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(anchor, 2.5, Paint()..color = HcColors.textFaint);

    if (push > 0.05) {
      canvas.drawLine(
        anchor,
        anchor + shift,
        Paint()
          ..color = active ? HcColors.ok : HcColors.handLeft
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // Active keycap on the right.
    final keyCenter = Offset(size.width * 0.74, size.height * 0.50);
    final keyRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: keyCenter, width: 46, height: 42),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      keyRect,
      Paint()
        ..color = active
            ? HcColors.handLeft.withValues(alpha: 0.22)
            : HcColors.surfaceRaised,
    );
    canvas.drawRRect(
      keyRect,
      Paint()
        ..color = active ? HcColors.handLeft : HcColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = active ? 1.8 : 1.2,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: glyph,
        style: TextStyle(
          fontFamily: HcFont.sans,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: active ? HcColors.handLeft : HcColors.textMuted,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, keyCenter - Offset(tp.width / 2, tp.height / 2));

    _drawHand(
      canvas,
      center: anchor + shift,
      size: size.height * 0.25,
      color: active ? HcColors.ok : HcColors.handLeft,
      mirror: true,
      thumb: 1,
      index: 1,
      middle: 1,
      ring: 1,
      pinky: 1,
    );
  }

  void _drawCursorArrow(Canvas canvas, Offset pos, Color color) {
    final path = Path()
      ..moveTo(pos.dx, pos.dy)
      ..lineTo(pos.dx, pos.dy + 13)
      ..lineTo(pos.dx + 4, pos.dy + 10)
      ..lineTo(pos.dx + 9, pos.dy + 10)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = HcColors.canvas
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  void _drawHand(
    Canvas canvas, {
    required Offset center,
    required double size,
    required Color color,
    required bool mirror,
    required double thumb,
    required double index,
    required double middle,
    required double ring,
    required double pinky,
    double ySquash = 1.0,
    int? pinchLm,
    double pinchAmount = 0.0,
  }) {
    const fingers = [
      (base: -0.52, splay: -0.42, length: 0.70, lm: Lm.thumb),
      (base: -0.26, splay: -0.14, length: 1.02, lm: Lm.index),
      (base: -0.02, splay: 0.0, length: 1.10, lm: Lm.middle),
      (base: 0.20, splay: 0.12, length: 1.00, lm: Lm.ring),
      (base: 0.40, splay: 0.26, length: 0.82, lm: Lm.pinky),
    ];

    Offset place(double dx, double dy) {
      final mx = mirror ? -dx : dx;
      return Offset(center.x + mx * size, center.y + dy * size * ySquash);
    }

    final points = List<Offset>.filled(kLandmarkCount, Offset.zero);
    points[Lm.wrist] = place(0, 0.62);

    for (final f in fingers) {
      final isThumb = f.lm == Lm.thumb;
      final e = switch (f.lm) {
        Lm.thumb => thumb,
        Lm.index => index,
        Lm.middle => middle,
        Lm.ring => ring,
        _ => pinky,
      };
      var x = f.base;
      var y = isThumb ? 0.26 : -0.18;
      points[f.lm] = place(x, y);

      final straight = f.splay + (isThumb ? -0.28 : 0.0);
      const share = [0.42, 0.33, 0.25];
      for (var j = 1; j <= 3; j++) {
        final bend = (1 - e) * j * 0.8;
        final angle = straight + bend * (isThumb ? -1.0 : 1.0) + bend * 0.15;
        final seg = f.length * share[j - 1];
        x += math.sin(angle) * seg;
        y -= math.cos(angle) * seg;
        points[f.lm + j] = place(x, y);
      }
    }

    if (pinchLm != null && pinchAmount > 0.01) {
      final tTip = points[Lm.thumb + 3];
      final fTip = points[pinchLm + 3];
      final meet = Offset.lerp(tTip, fTip, 0.55)!;
      points[Lm.thumb + 3] = Offset.lerp(tTip, meet, pinchAmount)!;
      points[pinchLm + 3] = Offset.lerp(fTip, meet, pinchAmount)!;
      points[Lm.thumb + 2] =
          Offset.lerp(points[Lm.thumb + 2], meet, pinchAmount * 0.45)!;
      points[pinchLm + 2] =
          Offset.lerp(points[pinchLm + 2], meet, pinchAmount * 0.45)!;
    }

    final bone = Paint()
      ..color = color.withValues(alpha: 0.78)
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in Lm.connections) {
      canvas.drawLine(points[a], points[b], bone);
    }

    const tips = {4, 8, 12, 16, 20};
    for (var i = 0; i < points.length; i++) {
      final isTip = tips.contains(i);
      canvas.drawCircle(
        points[i],
        isTip ? 2.8 : 1.7,
        Paint()..color = isTip ? color : color.withValues(alpha: 0.85),
      );
    }
  }

  static double _smooth(double x) {
    final c = x.clamp(0.0, 1.0);
    return c * c * (3 - 2 * c);
  }

  @override
  bool shouldRepaint(_GestureDemoPainter old) =>
      old.demo != demo || old.t != t || old.keyBadge != keyBadge;
}

extension on Offset {
  double get x => dx;
  double get y => dy;
}
