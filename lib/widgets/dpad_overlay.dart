import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/bindings.dart';
import '../engine/engine.dart';
import '../l10n/app_strings.dart';
import '../theme/tokens.dart';

/// Circular 4-way D-Pad HUD drawn either over the tracked hand in Live View
/// ([anchoredToHand] true) or centered inside the compact Mini Overlay
/// ([anchoredToHand] false).
class DpadOverlayPainter extends CustomPainter {
  const DpadOverlayPainter({
    required this.state,
    required this.config,
    this.strings = AppStrings.en,
    this.anchoredToHand = true,
    this.showWhenIdle = false,
    this.idleHoldMs = kDefaultDpadHoldMs,
  });

  final DpadVisualState? state;
  final DpadConfig config;
  final AppStrings strings;
  final bool anchoredToHand;
  final bool showWhenIdle;
  final int idleHoldMs;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final s = state;
    if (s == null && (!showWhenIdle || anchoredToHand)) return;

    final Offset center;
    final double rx;
    final double ry;
    final double cardW;
    final double cardH;
    final double cardDistX;
    final double cardDistY;
    final double outerR;
    final Offset? dotCenter;
    final bool idle = s == null;

    if (anchoredToHand) {
      if (s == null) return;
      center = Offset(s.anchor.x * size.width, s.anchor.y * size.height);
      rx = (s.distanceX * size.width).clamp(16.0, size.width * 0.45);
      ry = (s.distanceY * size.height).clamp(16.0, size.height * 0.45);
      final baseScale = (math.min(size.width, size.height) * 0.42).clamp(76.0, 140.0);
      cardW = (baseScale * 0.48).clamp(52.0, 68.0);
      cardH = (baseScale * 0.40).clamp(44.0, 56.0);
      cardDistX = math.max(rx, 36.0) + cardW / 2 + 8.0;
      cardDistY = math.max(ry, 30.0) + cardH / 2 + 8.0;
      outerR = math.max(cardDistX + cardW / 2, cardDistY + cardH / 2) + 12.0;
      dotCenter = Offset(s.palmCenter.x * size.width, s.palmCenter.y * size.height);
    } else {
      center = Offset(size.width / 2, size.height / 2);
      outerR = (math.min(size.width, size.height) * 0.46).clamp(60.0, 94.0);
      rx = outerR * 0.30;
      ry = outerR * 0.30;
      cardW = outerR * 0.50;
      cardH = outerR * 0.42;
      cardDistX = outerR * 0.65;
      cardDistY = outerR * 0.65;
      if (s == null) {
        dotCenter = center;
      } else {
        final mag = math.sqrt(s.nx * s.nx + s.ny * s.ny);
        if (mag < 1e-5) {
          dotCenter = center;
        } else {
          final dir = Offset(s.nx / mag, s.ny / mag);
          final dist = mag <= 1.0
              ? mag * rx
              : rx + (outerR * 0.16) * (1.0 - math.exp(-(mag - 1.0) * 1.8));
          dotCenter = center + dir * dist;
        }
      }
    }

    _paintDial(canvas, center, outerR, rx, ry, idle: idle);
    _paintDeadzone(canvas, center, rx, ry, idle: idle);
    for (final dir in DpadDirection.values) {
      _paintCard(
        canvas,
        center: center,
        dir: dir,
        cardW: cardW,
        cardH: cardH,
        distX: cardDistX,
        distY: cardDistY,
        s: s,
        idle: idle,
      );
    }
    _paintCursorDot(canvas, center, dotCenter, outerR, idle: idle);
  }

  void _paintDial(
    Canvas canvas,
    Offset center,
    double outerR,
    double rx,
    double ry, {
    required bool idle,
  }) {
    final dim = idle ? 0.55 : 1.0;
    canvas.drawCircle(
      center,
      outerR,
      Paint()..color = HcColors.canvas.withValues(alpha: 0.72 * dim),
    );
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..color = HcColors.borderStrong.withValues(alpha: 0.75 * dim)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(
      center,
      outerR * 0.79,
      Paint()
        ..color = HcColors.border.withValues(alpha: 0.42 * dim)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    final dividerPaint = Paint()
      ..color = HcColors.border.withValues(alpha: 0.38 * dim)
      ..strokeWidth = 1.0;
    for (var i = 0; i < 4; i++) {
      final angle = math.pi / 4 + i * math.pi / 2;
      final cosA = math.cos(angle);
      final sinA = math.sin(angle);
      final inner = center + Offset(rx * cosA, ry * sinA);
      final outer = center + Offset(outerR * cosA, outerR * sinA);
      if ((outer - center).distanceSquared > (inner - center).distanceSquared) {
        canvas.drawLine(inner, outer, dividerPaint);
      }
    }
  }

  void _paintDeadzone(
    Canvas canvas,
    Offset center,
    double rx,
    double ry, {
    required bool idle,
  }) {
    final dim = idle ? 0.55 : 1.0;
    const segments = 24;
    const step = (math.pi * 2) / segments;
    final rect = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
    final dashPaint = Paint()
      ..color = HcColors.textMuted.withValues(alpha: 0.55 * dim)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < segments; i++) {
      canvas.drawArc(rect, i * step, step * 0.52, false, dashPaint);
    }

    final fontSize = (math.min(rx, ry) * 0.28).clamp(7.5, 10.5);
    final label = TextPainter(
      text: TextSpan(
        text: strings.dpadDeadzoneLabel,
        style: TextStyle(
          fontFamily: HcFont.mono,
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.9,
          color: HcColors.textMuted.withValues(alpha: dim),
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(
      canvas,
      center - Offset(label.width / 2, label.height / 2),
    );
  }

  void _paintCard(
    Canvas canvas, {
    required Offset center,
    required DpadDirection dir,
    required double cardW,
    required double cardH,
    required double distX,
    required double distY,
    required DpadVisualState? s,
    required bool idle,
  }) {
    final offset = switch (dir) {
      DpadDirection.up => Offset(0, -distY),
      DpadDirection.down => Offset(0, distY),
      DpadDirection.left => Offset(-distX, 0),
      DpadDirection.right => Offset(distX, 0),
    };
    final cardCenter = center + offset;
    final rect = Rect.fromCenter(
      center: cardCenter,
      width: cardW,
      height: cardH,
    );
    final rrect = RRect.fromRectAndRadius(
      rect,
      const Radius.circular(HcRadius.md),
    );

    final glyph = config.keyFor(dir).glyph;
    final isTriggered = s?.triggeredDir == dir;
    final isCharging = !isTriggered && s?.hoveredDir == dir;
    final holdMs = s?.holdMs ?? idleHoldMs;
    final dim = idle ? 0.55 : 1.0;

    if (isTriggered) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = HcColors.handLeft.withValues(alpha: 0.42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      canvas.drawRRect(
        rrect,
        Paint()..color = HcColors.surfaceRaised.withValues(alpha: 0.94),
      );
      canvas.drawRRect(
        rrect,
        Paint()..color = HcColors.handLeft.withValues(alpha: 0.14),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = HcColors.handLeft
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    } else if (isCharging) {
      final progress = s?.holdProgress ?? 0.0;
      canvas.drawRRect(
        rrect,
        Paint()..color = HcColors.surfaceActive.withValues(alpha: 0.92),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color =
              HcColors.handLeft.withValues(alpha: 0.45 + 0.45 * progress)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3,
      );
    } else {
      canvas.drawRRect(
        rrect,
        Paint()..color = HcColors.surfaceRaised.withValues(alpha: 0.86 * dim),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = HcColors.borderStrong.withValues(alpha: 0.65 * dim)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    final glyphSize = (cardH * 0.34).clamp(11.0, 15.0);
    final glyphColor = isTriggered || isCharging
        ? HcColors.handLeft
        : HcColors.text.withValues(alpha: dim);
    final glyphPainter = TextPainter(
      text: TextSpan(
        text: glyph,
        style: TextStyle(
          fontFamily: HcFont.sans,
          fontSize: glyphSize,
          fontWeight: FontWeight.w700,
          color: glyphColor,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final topRowY = cardCenter.dy - cardH * 0.16;
    if (isTriggered || isCharging) {
      final ringR = (cardH * 0.15).clamp(4.8, 8.5);
      final ringGap = (cardW * 0.08).clamp(3.5, 6.0);
      final totalWidth = ringR * 2 + ringGap + glyphPainter.width;
      final leftEdge = cardCenter.dx - totalWidth / 2;
      final ringCenter = Offset(leftEdge + ringR, topRowY);

      if (isTriggered) {
        canvas.drawCircle(
          ringCenter,
          ringR,
          Paint()
            ..color = HcColors.handLeft
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8,
        );
      } else {
        final progress = (s?.holdProgress ?? 0.0).clamp(0.0, 1.0);
        canvas.drawCircle(
          ringCenter,
          ringR,
          Paint()
            ..color = HcColors.borderStrong.withValues(alpha: 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        canvas.drawArc(
          Rect.fromCircle(center: ringCenter, radius: ringR),
          -math.pi / 2,
          math.pi * 2 * progress,
          false,
          Paint()
            ..color = HcColors.handLeft
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round,
        );
      }

      glyphPainter.paint(
        canvas,
        Offset(
          ringCenter.dx + ringR + ringGap,
          topRowY - glyphPainter.height / 2,
        ),
      );
    } else {
      glyphPainter.paint(
        canvas,
        Offset(
          cardCenter.dx - glyphPainter.width / 2,
          topRowY - glyphPainter.height / 2,
        ),
      );
    }

    final captionText = isTriggered
        ? strings.dpadTriggeredCaption(glyph)
        : strings.dpadHoldCaption(holdMs);
    final captionColor = isTriggered
        ? HcColors.handLeft
        : (isCharging
            ? HcColors.text
            : HcColors.textMuted.withValues(alpha: dim));
    final captionPainter = TextPainter(
      text: TextSpan(
        text: captionText,
        style: TextStyle(
          fontFamily: HcFont.mono,
          fontSize: (cardH * 0.21).clamp(7.0, 10.0),
          fontWeight: isTriggered ? FontWeight.w600 : FontWeight.w500,
          color: captionColor,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: cardW - 6);
    captionPainter.paint(
      canvas,
      Offset(
        cardCenter.dx - captionPainter.width / 2,
        cardCenter.dy + cardH * 0.22 - captionPainter.height / 2,
      ),
    );
  }

  void _paintCursorDot(
    Canvas canvas,
    Offset center,
    Offset dotCenter,
    double outerR, {
    required bool idle,
  }) {
    if (idle) {
      canvas.drawCircle(
        dotCenter,
        (outerR * 0.075).clamp(4.0, 6.0),
        Paint()..color = HcColors.textFaint.withValues(alpha: 0.7),
      );
      return;
    }

    if ((dotCenter - center).distance > 4.0) {
      canvas.drawLine(
        center,
        dotCenter,
        Paint()
          ..color = HcColors.handLeft.withValues(alpha: 0.35)
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round,
      );
    }

    final dotR = (outerR * 0.068).clamp(6.0, 9.5);
    canvas.drawCircle(
      dotCenter,
      dotR,
      Paint()
        ..color = HcColors.handLeft.withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(
      dotCenter,
      dotR,
      Paint()..color = HcColors.handLeft,
    );
    canvas.drawCircle(
      dotCenter,
      dotR * 0.36,
      Paint()..color = HcColors.canvas,
    );
  }

  @override
  bool shouldRepaint(DpadOverlayPainter oldDelegate) =>
      oldDelegate.state != state ||
      oldDelegate.config != config ||
      oldDelegate.strings != strings ||
      oldDelegate.anchoredToHand != anchoredToHand ||
      oldDelegate.showWhenIdle != showWhenIdle ||
      oldDelegate.idleHoldMs != idleHoldMs;
}
