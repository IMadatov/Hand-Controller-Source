import 'dart:async';

import 'package:flutter/material.dart';

import '../app.dart';
import '../domain/bindings.dart';
import '../domain/command.dart';
import '../domain/gesture.dart';
import '../domain/observation.dart';
import '../engine/engine.dart';
import '../l10n/app_strings.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/dpad_overlay.dart';
import '../widgets/title_bar.dart';

/// The compact heads-up display.
///
/// Shown either as a preview dialog inside Settings ([floatingMode] false)
/// or as the real always-on-top compact window ([floatingMode] true) while the
/// user works in other applications.
class TrayOverlay extends StatefulWidget {
  const TrayOverlay({
    super.key,
    this.floatingMode = false,
    this.showDpad = false,
    this.onDpadChanged,
    this.showHelp = false,
    this.onHelpChanged,
    this.onExpand,
  });

  /// The preview size inside Settings.
  static const size = Size(256, 188);

  /// The floating native overlay window sizes.
  static const floatingSize = Size(256, 188);
  static const floatingHelpSize = Size(256, 336);

  static Size floatingSizeFor({
    required bool showDpad,
    required bool showHelp,
  }) =>
      Size(
        256,
        188 + (showDpad ? 202 : 0) + (showHelp ? 148 : 0),
      );

  final bool floatingMode;
  final bool showDpad;
  final ValueChanged<bool>? onDpadChanged;
  final bool showHelp;
  final ValueChanged<bool>? onHelpChanged;
  final VoidCallback? onExpand;

  @override
  State<TrayOverlay> createState() => _TrayOverlayState();
}

class _TrayOverlayState extends State<TrayOverlay> {
  StreamSubscription<EngineFrame>? _sub;

  EngineFrame? _frame;
  final _gestures = <int, GestureKind>{};
  CommandRecord? _lastCommand;
  HcCommand? _lastRightCmd;
  int _lastRightCmdUs = 0;
  bool _rightDragging = false;
  HcKey? _heldLeftKey;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sub != null) return;
    _sub = EngineScope.of(context).frames.listen(_onFrame);
  }

  void _onFrame(EngineFrame frame) {
    if (!mounted) return;
    setState(() {
      _frame = frame;
      for (final event in frame.events) {
        if (event.phase == GesturePhase.ended) {
          _gestures.remove(event.trackId);
        } else {
          _gestures[event.trackId] = event.kind;
        }
      }
      final live = {for (final h in frame.hands) h.trackId};
      _gestures.removeWhere((trackId, _) => !live.contains(trackId));

      final hasRight = frame.hands.any((h) => h.handedness == Handedness.right);
      final hasLeft = frame.hands.any((h) => h.handedness == Handedness.left);
      if (!hasRight) {
        _rightDragging = false;
        _lastRightCmd = null;
      }
      if (!hasLeft) {
        _heldLeftKey = null;
      }

      for (final record in frame.commands) {
        if (record.handedness == Handedness.right) {
          if (record.command.kind == CommandKind.mousePress &&
              record.command.button == MouseButton.left) {
            _rightDragging = true;
          } else if (record.command.kind == CommandKind.mouseRelease &&
              record.command.button == MouseButton.left) {
            _rightDragging = false;
          } else if (record.command.kind != CommandKind.none) {
            _lastRightCmd = record.command;
            _lastRightCmdUs = frame.timestampUs;
          }
        } else if (record.handedness == Handedness.left) {
          if (record.command.kind == CommandKind.keyPress &&
              record.command.key != null) {
            _heldLeftKey = record.command.key;
          } else if (record.command.kind == CommandKind.keyRelease &&
              record.command.key == _heldLeftKey) {
            _heldLeftKey = null;
          }
        }
      }

      if (frame.commands.isNotEmpty) _lastCommand = frame.commands.last;
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  HandObservation? _hand(Handedness side) {
    for (final h in _frame?.hands ?? const <HandObservation>[]) {
      if (h.handedness == side) return h;
    }
    return null;
  }

  (String label, bool active) _rightStatus(
      AppStrings t, HandObservation? h) {
    if (h == null) return (t.notInFrame, false);
    final gesture = _gestures[h.trackId];
    if (gesture == GestureKind.fist) return (t.overlayRightPaused, true);
    if (_rightDragging) {
      return (
        t.commandLabel(
            const HcCommand(kind: CommandKind.mousePress, button: MouseButton.left)),
        true,
      );
    }
    final frameUs = _frame?.timestampUs ?? 0;
    if (_lastRightCmd != null && (frameUs - _lastRightCmdUs).abs() < 350000) {
      return (t.commandLabel(_lastRightCmd!), true);
    }
    if (gesture != null) return (t.gestureShortLabel(gesture), false);
    return (t.noGesture, false);
  }

  (String label, bool active) _leftStatus(
      AppStrings t, HandObservation? h, bool dpadEnabled) {
    if (h == null) return (t.notInFrame, false);
    if (_heldLeftKey != null) {
      return (t.overlayHoldKey(_heldLeftKey!), true);
    }
    final gesture = _gestures[h.trackId];
    if (gesture == GestureKind.openPalm && dpadEnabled) {
      return (t.overlayLeftDpadReady, false);
    }
    if (gesture != null) return (t.gestureShortLabel(gesture), false);
    return (t.noGesture, false);
  }

  @override
  Widget build(BuildContext context) {
    final engine = EngineScope.of(context);
    final bindingsDraft = BindingsScope.of(context).draft;
    final dpad = bindingsDraft?.dpad ?? const DpadConfig();
    final holdMs = bindingsDraft?.dpadHoldMs ?? kDefaultDpadHoldMs;
    final t = AppStrings.of(context);

    final rightHand = _hand(Handedness.right);
    final leftHand = _hand(Handedness.left);
    final (rightLabel, rightActive) = _rightStatus(t, rightHand);
    final (leftLabel, leftActive) = _leftStatus(t, leftHand, dpad.enabled);
    final radius = widget.floatingMode ? HcRadius.md : HcRadius.lg;

    return ValueListenableBuilder(
      valueListenable: engine.state,
      builder: (context, state, _) => Container(
        width: widget.floatingMode ? null : TrayOverlay.size.width,
        height: widget.floatingMode ? null : TrayOverlay.size.height,
        decoration: BoxDecoration(
          color: HcColors.background,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: HcColors.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius - 1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                state: state,
                floatingMode: widget.floatingMode,
                showDpad: widget.showDpad,
                onDpadChanged: widget.onDpadChanged,
                showHelp: widget.showHelp,
                onHelpChanged: widget.onHelpChanged,
                onExpand: widget.onExpand,
              ),
              const Divider(height: 1, color: HcColors.border),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HandLine(
                        hand: rightHand,
                        statusLabel: rightLabel,
                        active: rightActive,
                        side: Handedness.right,
                      ),
                      const SizedBox(height: 4),
                      _HandLine(
                        hand: leftHand,
                        statusLabel: leftLabel,
                        active: leftActive,
                        side: Handedness.left,
                      ),
                      const SizedBox(height: 4),
                      _LastCommand(
                        record: _lastCommand,
                        fps: _frame?.metrics.fps ?? 0,
                        live: state.lifecycle.isLive,
                      ),
                      if (widget.floatingMode && widget.showDpad) ...[
                        const SizedBox(height: 6),
                        _OverlayDpadPanel(
                          state: _frame?.dpadState,
                          config: dpad,
                          holdMs: holdMs,
                        ),
                      ],
                      if (widget.floatingMode && widget.showHelp) ...[
                        const SizedBox(height: 4),
                        _QuickGuide(dpad: dpad),
                      ],
                      const Spacer(),
                      _Actions(state: state),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.state,
    required this.floatingMode,
    required this.showDpad,
    this.onDpadChanged,
    required this.showHelp,
    this.onHelpChanged,
    this.onExpand,
  });

  final EngineState state;
  final bool floatingMode;
  final bool showDpad;
  final ValueChanged<bool>? onDpadChanged;
  final bool showHelp;
  final ValueChanged<bool>? onHelpChanged;
  final VoidCallback? onExpand;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final (statusColor, statusBg, statusBorder) = state.sink == SinkStatus.unavailable
        ? (HcColors.danger, HcColors.dangerBackground, HcColors.dangerBorder)
        : switch (state.lifecycle) {
            EngineLifecycle.running => (
                HcColors.text,
                HcColors.background,
                HcColors.borderStrong,
              ),
            EngineLifecycle.paused => (
                HcColors.warn,
                HcColors.warnBackground,
                HcColors.warn.withValues(alpha: 0.45),
              ),
            _ => (
                HcColors.textMuted,
                HcColors.background,
                HcColors.border,
              ),
          };
    final statusText = state.sink == SinkStatus.unavailable
        ? t.noInputPill
        : t.lifecycleLabel(state.lifecycle);

    final bar = Container(
      color: HcColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [HcColors.accent, HcColors.accentBright],
              ),
              borderRadius: BorderRadius.circular(5),
            ),
            child: const Icon(Icons.back_hand_outlined,
                size: 11, color: HcColors.textOnAccent),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              t.appTitle,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: HcFont.display,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: HcColors.text,
              ),
            ),
          ),
          const SizedBox(width: 6),
          DecoratedBox(
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: BorderRadius.circular(HcRadius.sm),
              border: Border.all(color: statusBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                statusText,
                style: TextStyle(
                  fontFamily: HcFont.sans,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: statusColor,
                ),
              ),
            ),
          ),
          if (onDpadChanged != null) ...[
            const SizedBox(width: 4),
            _HeaderIcon(
              icon: Icons.gamepad_outlined,
              tooltip: t.overlayDpadTooltip,
              active: showDpad,
              onPressed: () => onDpadChanged!(!showDpad),
            ),
          ],
          if (onHelpChanged != null) ...[
            const SizedBox(width: 4),
            _HeaderIcon(
              icon: Icons.help_outline,
              tooltip: t.overlayHelpTooltip,
              active: showHelp,
              onPressed: () => onHelpChanged!(!showHelp),
            ),
          ],
          if (floatingMode && onExpand != null) ...[
            const SizedBox(width: 2),
            _HeaderIcon(
              icon: Icons.close,
              tooltip: t.expandWindowTooltip,
              onPressed: onExpand!,
            ),
          ],
        ],
      ),
    );

    if (!floatingMode) return bar;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => WindowControls.startDrag(),
      onDoubleTap: onExpand,
      child: bar,
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(HcRadius.sm),
          child: Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? HcColors.surfaceActive : Colors.transparent,
              borderRadius: BorderRadius.circular(HcRadius.sm),
            ),
            child: Icon(
              icon,
              size: 13,
              color: active ? HcColors.accent : HcColors.textMuted,
            ),
          ),
        ),
      );
}

/// One hand: badge, live action/pose, and confidence bar.
class _HandLine extends StatelessWidget {
  const _HandLine({
    required this.hand,
    required this.statusLabel,
    required this.active,
    required this.side,
  });

  final HandObservation? hand;
  final String statusLabel;
  final bool active;
  final Handedness side;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final h = hand;
    final badgeSide = h?.handedness ?? side;
    final sideHue = handColor(badgeSide);
    final textColor = active
        ? HcColors.text
        : (h == null ? HcColors.textFaint : HcColors.text);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: HcColors.surface,
        borderRadius: BorderRadius.circular(HcRadius.md),
        border: Border.all(
          color: active ? sideHue.withValues(alpha: 0.45) : HcColors.border,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: sideHue.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(HcRadius.sm),
                border: Border.all(color: sideHue.withValues(alpha: 0.40)),
              ),
              child: Text(
                switch (badgeSide) {
                  Handedness.left => 'L',
                  Handedness.right => 'R',
                  Handedness.unknown => '?',
                },
                style: TextStyle(
                  fontFamily: HcFont.sans,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: sideHue,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                statusLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: HcFont.sans,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
            ),
            if (h != null) ...[
              const SizedBox(width: 8),
              Tooltip(
                message: t.confidenceForHandTooltip(side),
                child: SizedBox(
                  width: 46,
                  height: 5,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const ColoredBox(color: HcColors.canvas),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: h.handednessScore.clamp(0.0, 1.0),
                          child: ColoredBox(
                            color: h.handednessScore < 0.65
                                ? HcColors.warn
                                : sideHue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OverlayDpadPanel extends StatelessWidget {
  const _OverlayDpadPanel({
    required this.state,
    required this.config,
    required this.holdMs,
  });

  final DpadVisualState? state;
  final DpadConfig config;
  final int holdMs;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 196,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: HcColors.canvas,
            borderRadius: BorderRadius.circular(HcRadius.md),
            border: Border.all(color: HcColors.border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(HcRadius.md - 1),
            child: CustomPaint(
              painter: DpadOverlayPainter(
                state: state,
                config: config,
                strings: AppStrings.of(context),
                anchoredToHand: false,
                showWhenIdle: true,
                idleHoldMs: holdMs,
              ),
            ),
          ),
        ),
      );
}

class _QuickGuide extends StatelessWidget {
  const _QuickGuide({required this.dpad});

  final DpadConfig dpad;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final keys =
        '${dpad.up.glyph}${dpad.down.glyph}${dpad.left.glyph}${dpad.right.glyph}';

    return DecoratedBox(
      decoration: BoxDecoration(
        color: HcColors.surface,
        borderRadius: BorderRadius.circular(HcRadius.md),
        border: Border.all(color: HcColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: HcSpace.md, vertical: HcSpace.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HcLabel(t.overlayQuickGuideTitle),
            const SizedBox(height: 4),
            _GuideLine(color: HcColors.handRight, text: t.overlayGuideMove),
            _GuideLine(color: HcColors.handRight, text: t.overlayGuideFist),
            _GuideLine(
                color: HcColors.handRight, text: t.overlayGuideLeftClick),
            _GuideLine(
                color: HcColors.handRight, text: t.overlayGuideRightClick),
            _GuideLine(color: HcColors.handRight, text: t.overlayGuideScroll),
            if (dpad.enabled)
              _GuideLine(
                  color: HcColors.handLeft, text: t.overlayGuideDpad(keys)),
          ],
        ),
      ),
    );
  }
}

class _GuideLine extends StatelessWidget {
  const _GuideLine({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Row(
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: HcSpace.sm),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: HcFont.sans,
                  fontSize: 10.5,
                  color: HcColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      );
}

class _LastCommand extends StatelessWidget {
  const _LastCommand({
    required this.record,
    required this.fps,
    required this.live,
  });

  final CommandRecord? record;
  final double fps;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HcColors.canvas,
        borderRadius: BorderRadius.circular(HcRadius.md),
        border: Border.all(color: HcColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.lastCommandLabel,
                    style: const TextStyle(
                      fontFamily: HcFont.sans,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.7,
                      color: HcColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    record == null
                        ? t.nothingYet
                        : t.commandLabel(record!.command),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: HcFont.sans,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: (record?.delivered ?? false)
                          ? HcColors.text
                          : HcColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (live) ...[
              const SizedBox(width: 6),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: HcColors.surface,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: HcColors.border),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  child: Text(
                    '${fps.toStringAsFixed(0)} fps',
                    style: const TextStyle(
                      fontFamily: HcFont.mono,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                      color: HcColors.text,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.state});

  final EngineState state;

  @override
  Widget build(BuildContext context) {
    final engine = EngineScope.of(context);
    final t = AppStrings.of(context);
    final paused = state.lifecycle == EngineLifecycle.paused;
    final live = state.lifecycle.isLive;

    return SizedBox(
      height: 28,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Material(
              color: HcColors.surface,
              borderRadius: BorderRadius.circular(HcRadius.md),
              child: InkWell(
                onTap: live
                    ? () => engine.setPaused(!paused)
                    : () => engine.start(),
                borderRadius: BorderRadius.circular(HcRadius.md),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(HcRadius.md),
                    border: Border.all(color: HcColors.border),
                  ),
                  child: Text(
                    paused ? t.resume : t.pause,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: HcFont.sans,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: HcColors.text,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Tooltip(
            message: t.stopEverything,
            child: Material(
              color: HcColors.dangerBackground,
              borderRadius: BorderRadius.circular(HcRadius.md),
              child: InkWell(
                onTap: live ? engine.stop : null,
                borderRadius: BorderRadius.circular(HcRadius.md),
                child: Container(
                  width: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(HcRadius.md),
                    border: Border.all(
                      color: live
                          ? HcColors.danger.withValues(alpha: 0.45)
                          : HcColors.dangerBorder,
                    ),
                  ),
                  child: Icon(
                    Icons.stop_circle_outlined,
                    size: 16,
                    color: live
                        ? HcColors.danger
                        : HcColors.danger.withValues(alpha: 0.4),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
