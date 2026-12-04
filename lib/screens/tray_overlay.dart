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
    this.showHelp = false,
    this.onHelpChanged,
    this.onExpand,
  });

  /// The preview size inside Settings.
  static const size = Size(320, 220);

  /// The floating native overlay window sizes.
  static const floatingSize = Size(320, 236);
  static const floatingHelpSize = Size(320, 384);

  final bool floatingMode;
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
      return (
        t.commandLabel(
            HcCommand(kind: CommandKind.keyPress, key: _heldLeftKey)),
        true,
      );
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
    final dpad = BindingsScope.of(context).draft?.dpad ?? const DpadConfig();
    final t = AppStrings.of(context);

    final rightHand = _hand(Handedness.right);
    final leftHand = _hand(Handedness.left);
    final (rightLabel, rightActive) = _rightStatus(t, rightHand);
    final (leftLabel, leftActive) = _leftStatus(t, leftHand, dpad.enabled);

    return ValueListenableBuilder(
      valueListenable: engine.state,
      builder: (context, state, _) => Container(
        width: widget.floatingMode ? null : TrayOverlay.size.width,
        height: widget.floatingMode ? null : TrayOverlay.size.height,
        decoration: BoxDecoration(
          color: HcColors.background,
          borderRadius: BorderRadius.circular(
              widget.floatingMode ? HcRadius.md : HcRadius.lg),
          border: Border.all(color: HcColors.border),
        ),
        padding: const EdgeInsets.all(HcSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              state: state,
              floatingMode: widget.floatingMode,
              showHelp: widget.showHelp,
              onHelpChanged: widget.onHelpChanged,
              onExpand: widget.onExpand,
            ),
            const SizedBox(height: HcSpace.md),
            _HandLine(
              hand: rightHand,
              statusLabel: rightLabel,
              active: rightActive,
              side: Handedness.right,
            ),
            const SizedBox(height: 5),
            _HandLine(
              hand: leftHand,
              statusLabel: leftLabel,
              active: leftActive,
              side: Handedness.left,
            ),
            const SizedBox(height: HcSpace.sm),
            _LastCommand(
              record: _lastCommand,
              fps: _frame?.metrics.fps ?? 0,
              live: state.lifecycle.isLive,
            ),
            if (widget.floatingMode && widget.showHelp) ...[
              const SizedBox(height: HcSpace.sm),
              _QuickGuide(dpad: dpad),
            ],
            const Spacer(),
            _Actions(state: state),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.state,
    required this.floatingMode,
    required this.showHelp,
    this.onHelpChanged,
    this.onExpand,
  });

  final EngineState state;
  final bool floatingMode;
  final bool showHelp;
  final ValueChanged<bool>? onHelpChanged;
  final VoidCallback? onExpand;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final (color, background) = switch (state.lifecycle) {
      EngineLifecycle.running => (HcColors.ok, HcColors.okBackground),
      EngineLifecycle.paused => (HcColors.warn, HcColors.warnBackground),
      _ => (HcColors.textMuted, HcColors.surfaceActive),
    };

    final row = Row(
      children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [HcColors.accent, HcColors.accentBright],
            ),
            borderRadius: BorderRadius.circular(HcRadius.sm + 1),
          ),
          child: const Icon(Icons.back_hand_outlined,
              size: 11, color: HcColors.textOnAccent),
        ),
        const SizedBox(width: HcSpace.sm),
        Text(
          t.appTitle,
          style: const TextStyle(
            fontFamily: HcFont.display,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: HcColors.text,
          ),
        ),
        const Spacer(),

        // The sink state is carried here too. The overlay is the only thing
        // on screen when the user is working, so if it did not say that
        // input is going nowhere, nothing would.
        if (state.sink == SinkStatus.unavailable)
          HcPill(
            label: t.noInputPill,
            color: HcColors.danger,
            background: HcColors.dangerBackground,
          )
        else
          HcPill(
            label: t.lifecycleLabel(state.lifecycle),
            color: color,
            background: background,
          ),
        if (onHelpChanged != null) ...[
          const SizedBox(width: HcSpace.xs),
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
            icon: Icons.open_in_full,
            tooltip: t.expandWindowTooltip,
            onPressed: onExpand!,
          ),
        ],
      ],
    );

    if (!floatingMode) return row;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => WindowControls.startDrag(),
      child: row,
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

/// One hand: badge, live action/pose, and handedness confidence.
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
    final color = active
        ? handColor(side)
        : (h == null ? HcColors.textFaint : HcColors.text);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: HcColors.surfaceRaised,
        borderRadius: BorderRadius.circular(HcRadius.md),
        border: Border.all(
          color: active ? handColor(side).withValues(alpha: 0.45) : HcColors.border,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: HcSpace.sm, vertical: 6),
        child: Row(
          children: [
            HandBadge(h?.handedness ?? side, size: 18),
            const SizedBox(width: HcSpace.sm),
            Expanded(
              child: Text(
                statusLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: HcFont.sans,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
            if (h != null)
              Tooltip(
                message: t.confidenceForHandTooltip(side),
                child: HcConfidence(
                  value: h.handednessScore,
                  color: h.handednessScore < 0.65
                      ? HcColors.warn
                      : handColor(h.handedness),
                  width: 34,
                ),
              ),
          ],
        ),
      ),
    );
  }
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
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: HcColors.canvas,
          borderRadius: BorderRadius.circular(HcRadius.md),
          border: Border.all(color: HcColors.surfaceRaised),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: HcSpace.md, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HcLabel(AppStrings.of(context).lastCommandLabel),
                    Text(
                      record == null
                          ? AppStrings.of(context).nothingYet
                          : AppStrings.of(context).commandLabel(record!.command),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: HcFont.sans,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,

                        // Dimmed when it was produced but not delivered, so
                        // the overlay never implies something happened on
                        // the desktop that did not.
                        color: (record?.delivered ?? false)
                            ? HcColors.text
                            : HcColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (live)
                HcPill(
                  label: '${fps.toStringAsFixed(0)} fps',
                  color: HcColors.ok,
                  background: HcColors.okBackground,
                ),
            ],
          ),
        ),
      );
}

class _Actions extends StatelessWidget {
  const _Actions({required this.state});

  final EngineState state;

  @override
  Widget build(BuildContext context) {
    final engine = EngineScope.of(context);
    final t = AppStrings.of(context);
    final paused = state.lifecycle == EngineLifecycle.paused;

    return Row(
      children: [
        Expanded(
          child: HcButton(
            label: paused ? t.resume : t.pause,
            icon: paused ? Icons.play_arrow : Icons.pause,
            onPressed: state.lifecycle.isLive
                ? () => engine.setPaused(!paused)
                : () => engine.start(),
          ),
        ),
        const SizedBox(width: HcSpace.sm),

        // Reachable without aiming: the cursor may be being driven away from
        // it, which is the whole reason a panic control exists.
        HcButton(
          label: '',
          icon: Icons.stop,
          danger: true,
          tooltip: t.stopEverything,
          onPressed: state.lifecycle.isLive ? engine.stop : null,
        ),
      ],
    );
  }
}
