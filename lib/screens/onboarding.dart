import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../domain/bindings.dart';
import '../domain/command.dart';
import '../domain/gesture.dart';
import '../domain/observation.dart';
import '../engine/engine.dart';
import '../l10n/app_strings.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/gesture_demo.dart';
import '../widgets/hand_overlay.dart';

enum _Step { camera, calibrate, rightHand, leftHand, start }

enum _RightLesson { moveCursor, fistClutch, leftClick, rightClick, scroll }

/// The first-run wizard.
///
/// Entered from Settings rather than automatically, because "is this the
/// first run" needs a stored flag and nothing is persisted yet. When there is
/// a store, the only change is who pushes this route.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  static Route<void> route() => MaterialPageRoute(
        builder: (_) => const OnboardingScreen(),
        fullscreenDialog: true,
      );

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  StreamSubscription<EngineFrame>? _sub;

  var _step = _Step.camera;
  EngineFrame? _frame;
  final _gestures = <int, GestureKind>{};

  /// Right-hand and Left-hand commands tried during the setup walkthrough.
  final _rightDone = <_RightLesson>{};
  final _leftDone = <DpadDirection>{};
  _RightLesson _selectedRight = _RightLesson.moveCursor;
  DpadDirection _selectedLeft = DpadDirection.up;

  /// Smallest and largest palm span seen during calibration.
  double? _minSpan;
  double? _maxSpan;

  List<CameraDevice>? _cameras;
  CameraDevice? _chosen;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final engine = EngineScope.of(context);
    _chosen ??= engine.state.value.camera;
    if (_sub != null) return;

    _sub = engine.frames.listen(_onFrame);
    engine.enumerateCameras().then((c) {
      if (mounted) setState(() => _cameras = c);
    });
  }

  Future<void> _selectCamera(CameraDevice camera) async {
    setState(() => _chosen = camera);
    final engine = EngineScope.of(context);
    final state = engine.state.value;
    if (state.lifecycle.isLive && state.camera?.path != camera.path) {
      final inject = state.sink == SinkStatus.active;
      await engine.stop();
      await engine.start(camera: camera, injectInput: inject);
    }
  }

  void _onFrame(EngineFrame frame) {
    if (!mounted) return;
    final dpad = BindingsScope.of(context).draft?.dpad ?? const DpadConfig();

    setState(() {
      _frame = frame;

      for (final event in frame.events) {
        if (event.phase == GesturePhase.ended) {
          _gestures.remove(event.trackId);
        } else {
          _gestures[event.trackId] = event.kind;
          if (_step == _Step.rightHand &&
              event.handedness == Handedness.right) {
            switch (event.kind) {
              case GestureKind.fist:
                _rightDone.add(_RightLesson.fistClutch);
              case GestureKind.pinch:
                _rightDone.add(_RightLesson.leftClick);
              case GestureKind.middlePinch:
                _rightDone.add(_RightLesson.rightClick);
              default:
                break;
            }
          }
        }
      }

      if (_step == _Step.rightHand) {
        for (final record in frame.commands) {
          if (record.handedness != Handedness.right) continue;
          switch (record.command.kind) {
            case CommandKind.moveCursor:
              _rightDone.add(_RightLesson.moveCursor);
            case CommandKind.scroll:
              _rightDone.add(_RightLesson.scroll);
            case CommandKind.click ||
                CommandKind.doubleClick ||
                CommandKind.mousePress:
              if (record.command.button == MouseButton.left) {
                _rightDone.add(_RightLesson.leftClick);
              } else if (record.command.button == MouseButton.right) {
                _rightDone.add(_RightLesson.rightClick);
              }
            default:
              break;
          }
        }
      } else if (_step == _Step.leftHand) {
        for (final record in frame.commands) {
          if (record.handedness != Handedness.left ||
              record.command.kind != CommandKind.keyPress ||
              record.command.key == null) {
            continue;
          }
          for (final dir in DpadDirection.values) {
            if (dpad.keyFor(dir) == record.command.key) {
              _leftDone.add(dir);
            }
          }
        }
      }

      final live = {for (final h in frame.hands) h.trackId};
      _gestures.removeWhere((trackId, _) => !live.contains(trackId));

      if (_step == _Step.rightHand && _rightDone.contains(_selectedRight)) {
        for (final next in _RightLesson.values) {
          if (!_rightDone.contains(next)) {
            _selectedRight = next;
            break;
          }
        }
      } else if (_step == _Step.leftHand && _leftDone.contains(_selectedLeft)) {
        for (final next in DpadDirection.values) {
          if (!_leftDone.contains(next)) {
            _selectedLeft = next;
            break;
          }
        }
      }

      if (_step == _Step.calibrate) _measure(frame);
    });
  }

  /// Records how wide and how narrow the hand gets.
  ///
  /// Measured from the landmarks rather than asked for, because a number a
  /// user types is a number they guessed. The span is wrist-to-middle-tip,
  /// normalized like everything else.
  void _measure(EngineFrame frame) {
    for (final hand in frame.hands) {
      final wrist = hand.landmarks[Lm.wrist];
      final tip = hand.landmarks[Lm.middle + 3];
      final dx = tip.x - wrist.x;
      final dy = tip.y - wrist.y;
      final span = (dx * dx + dy * dy);

      _minSpan = _minSpan == null ? span : (span < _minSpan! ? span : _minSpan);
      _maxSpan = _maxSpan == null ? span : (span > _maxSpan! ? span : _maxSpan);
    }
  }

  /// True when the current step has got what it needs.
  bool get _stepSatisfied => switch (_step) {
        _Step.camera => _cameras != null,
        _Step.calibrate => _calibrationProgress >= 1,
        _Step.rightHand => _rightDone.length == _RightLesson.values.length,
        _Step.leftHand => _leftDone.length == DpadDirection.values.length,
        _Step.start => true,
      };

  /// How far through the open-and-close measurement we are, `0..1`.
  double get _calibrationProgress {
    final lo = _minSpan, hi = _maxSpan;
    if (lo == null || hi == null || hi <= 0) return 0;

    // A hand that opened and closed shows a clear spread between its
    // smallest and largest span. Two thirds is a full range.
    final spread = 1 - (lo / hi);
    return (spread / 0.66).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _go(int delta) {
    final next = _step.index + delta;
    if (next < 0) return;
    if (next >= _Step.values.length) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _step = _Step.values[next]);
  }

  @override
  Widget build(BuildContext context) {
    final hands = _frame?.hands ?? const <HandObservation>[];

    // Every control here is reachable from the keyboard, and it is said out
    // loud at the bottom of the screen. Setting up a hand-tracking app is
    // exactly when the user may not be able to use their hands — a wizard
    // that can only be completed by gesturing is a door that locks from the
    // inside.
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.arrowRight): _NextIntent(),
        SingleActivator(LogicalKeyboardKey.enter): _NextIntent(),
        SingleActivator(LogicalKeyboardKey.arrowLeft): _BackIntent(),
        SingleActivator(LogicalKeyboardKey.escape): _CloseIntent(),
      },
      child: Actions(
        actions: {
          _NextIntent: CallbackAction<_NextIntent>(
            onInvoke: (_) {
              _go(1);
              return null;
            },
          ),
          _BackIntent: CallbackAction<_BackIntent>(
            onInvoke: (_) {
              _go(-1);
              return null;
            },
          ),
          _CloseIntent: CallbackAction<_CloseIntent>(
            onInvoke: (_) {
              Navigator.of(context).pop();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: HcColors.background,
            body: Padding(
              padding: const EdgeInsets.all(HcSpace.xxl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Steps(current: _step),
                  const SizedBox(height: HcSpace.xl),
                  Text(
                    switch (_step) {
                      _Step.camera =>
                        AppStrings.of(context).onboardStepCameraTitle,
                      _Step.calibrate =>
                        AppStrings.of(context).onboardStepCalibrateTitle,
                      _Step.rightHand =>
                        AppStrings.of(context).onboardStepRightHandTitle,
                      _Step.leftHand =>
                        AppStrings.of(context).onboardStepLeftHandTitle,
                      _Step.start =>
                        AppStrings.of(context).onboardStepStartTitle,
                    },
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    AppStrings.of(context)
                        .onboardStepOf(_step.index + 1, _Step.values.length),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: HcSpace.xl),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: PreviewSurface(
                            hands: hands,
                            gestures: _gestures,
                            caption: AppStrings.of(context).setupPreviewCaption,
                          ),
                        ),
                        const SizedBox(width: HcSpace.xl),
                        Expanded(flex: 2, child: _panel()),
                      ],
                    ),
                  ),
                  const SizedBox(height: HcSpace.lg),
                  _Footer(
                    step: _step,
                    canContinue: _stepSatisfied,
                    onBack: () => _go(-1),
                    onNext: () => _go(1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel() {
    final dpad = BindingsScope.of(context).draft?.dpad ?? const DpadConfig();
    return switch (_step) {
      _Step.camera => _CameraStep(
          cameras: _cameras,
          chosen: _chosen,
          onChoose: _selectCamera,
        ),
      _Step.calibrate => _CalibrateStep(
          handInFrame: (_frame?.hands ?? const []).isNotEmpty,
          progress: _calibrationProgress,
        ),
      _Step.rightHand => _RightHandStep(
          done: _rightDone,
          selected: _selectedRight,
          onSelect: (lesson) => setState(() => _selectedRight = lesson),
        ),
      _Step.leftHand => _LeftHandStep(
          done: _leftDone,
          dpad: dpad,
          selected: _selectedLeft,
          onSelect: (dir) => setState(() => _selectedLeft = dir),
        ),
      _Step.start => const _StartStep(),
    };
  }
}

class _NextIntent extends Intent {
  const _NextIntent();
}

class _BackIntent extends Intent {
  const _BackIntent();
}

class _CloseIntent extends Intent {
  const _CloseIntent();
}

class _Steps extends StatelessWidget {
  const _Steps({required this.current});

  final _Step current;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (final step in _Step.values) ...[
            _Dot(step: step, current: current),
            if (step != _Step.values.last)
              Expanded(
                child: Container(
                  height: 1,
                  margin: const EdgeInsets.symmetric(horizontal: HcSpace.md),
                  color: step.index < current.index
                      ? HcColors.accent
                      : HcColors.border,
                ),
              ),
          ],
        ],
      );
}

class _Dot extends StatelessWidget {
  const _Dot({required this.step, required this.current});

  final _Step step;
  final _Step current;

  @override
  Widget build(BuildContext context) {
    final done = step.index < current.index;
    final here = step == current;
    final color = done || here ? HcColors.accent : HcColors.textFaint;

    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: here ? HcColors.accent : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(color: color),
          ),
          child: done
              ? const Icon(Icons.check, size: 11, color: HcColors.accent)
              : Text(
                  '${step.index + 1}',
                  style: TextStyle(
                    fontFamily: HcFont.sans,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: here ? HcColors.textOnAccent : color,
                  ),
                ),
        ),
        const SizedBox(width: HcSpace.sm),
        Text(
          switch (step) {
            _Step.camera => AppStrings.of(context).onboardStepCamera,
            _Step.calibrate => AppStrings.of(context).onboardStepCalibrate,
            _Step.rightHand => AppStrings.of(context).onboardStepRightHand,
            _Step.leftHand => AppStrings.of(context).onboardStepLeftHand,
            _Step.start => AppStrings.of(context).onboardStepStart,
          },
          style: TextStyle(
            fontFamily: HcFont.sans,
            fontSize: 12,
            fontWeight: here ? FontWeight.w600 : FontWeight.w500,
            color: here ? HcColors.text : HcColors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _CameraStep extends StatelessWidget {
  const _CameraStep({
    required this.cameras,
    required this.chosen,
    required this.onChoose,
  });

  final List<CameraDevice>? cameras;
  final CameraDevice? chosen;
  final ValueChanged<CameraDevice> onChoose;

  @override
  Widget build(BuildContext context) {
    final found = cameras;

    return HcPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HcLabel(AppStrings.of(context).onboardCameraLabel),
          const SizedBox(height: HcSpace.md),
          if (found == null)
            Text(AppStrings.of(context).lookingForCameras,
                style: Theme.of(context).textTheme.bodySmall)
          else if (found.isEmpty)
            Text(
              AppStrings.of(context).onboardNoCamera,
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            for (final camera in found)
              Padding(
                padding: const EdgeInsets.only(bottom: HcSpace.sm),
                child: _Choice(
                  label: '${camera.name}\n${camera.path}',
                  selected: camera == (chosen ?? found.first),
                  onTap: () => onChoose(camera),
                ),
              ),
        ],
      ),
    );
  }
}

class _CalibrateStep extends StatelessWidget {
  const _CalibrateStep({required this.handInFrame, required this.progress});

  final bool handInFrame;
  final double progress;

  @override
  Widget build(BuildContext context) => HcPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  handInFrame ? Icons.check_circle_outline : Icons.search,
                  size: 15,
                  color: handInFrame ? HcColors.ok : HcColors.textFaint,
                ),
                const SizedBox(width: HcSpace.md),
                Text(
                  handInFrame
                      ? AppStrings.of(context).handDetected
                      : AppStrings.of(context).showYourHand,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: HcSpace.lg),
            Text(
              AppStrings.of(context).calibrateBody,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: HcSpace.lg),
            HcLabel(AppStrings.of(context).rangeLabel),
            const SizedBox(height: HcSpace.sm),
            HcConfidence(
              value: progress,
              color: progress >= 1 ? HcColors.ok : HcColors.accent,
              width: 160,
            ),
            if (progress >= 1) ...[
              const SizedBox(height: HcSpace.lg),
              HcPill(
                label: AppStrings.of(context).rangeMeasured,
                color: HcColors.ok,
                background: HcColors.okBackground,
              ),
            ],
          ],
        ),
      );
}

class _RightHandStep extends StatelessWidget {
  const _RightHandStep({
    required this.done,
    required this.selected,
    required this.onSelect,
  });

  final Set<_RightLesson> done;
  final _RightLesson selected;
  final ValueChanged<_RightLesson> onSelect;

  static DemoKind _demoFor(_RightLesson lesson) => switch (lesson) {
        _RightLesson.moveCursor => DemoKind.moveCursor,
        _RightLesson.fistClutch => DemoKind.fistClutch,
        _RightLesson.leftClick => DemoKind.leftClick,
        _RightLesson.rightClick => DemoKind.rightClick,
        _RightLesson.scroll => DemoKind.scroll,
      };

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final complete = done.length == _RightLesson.values.length;

    return HcPanel(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(width: 3, height: 14, color: HcColors.handRight),
                const SizedBox(width: HcSpace.sm),
                HcLabel(t.tryTheseLabel),
                const Spacer(),
                HcPill(
                  label: complete
                      ? t.onboardAllTried
                      : t.onboardTriedProgress(
                          done.length, _RightLesson.values.length),
                  color: complete ? HcColors.ok : HcColors.textMuted,
                  background: complete
                      ? HcColors.okBackground
                      : HcColors.surfaceActive,
                ),
              ],
            ),
            const SizedBox(height: HcSpace.md),
            GestureDemoView(
              demo: _demoFor(selected),
              caption: t.onboardDemoBadge,
            ),
            const SizedBox(height: HcSpace.xs),
            Text(
              t.onboardTapToPreview,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: HcColors.textFaint, fontSize: 11),
            ),
            const SizedBox(height: HcSpace.md),
            for (final lesson in _RightLesson.values)
              _LessonRow(
                done: done.contains(lesson),
                selected: lesson == selected,
                onTap: () => onSelect(lesson),
                title: switch (lesson) {
                  _RightLesson.moveCursor => t.onboardRightMoveTitle,
                  _RightLesson.fistClutch => t.onboardRightFistTitle,
                  _RightLesson.leftClick => t.onboardRightLeftClickTitle,
                  _RightLesson.rightClick => t.onboardRightRightClickTitle,
                  _RightLesson.scroll => t.onboardRightScrollTitle,
                },
                hint: switch (lesson) {
                  _RightLesson.moveCursor => t.onboardRightMoveHint,
                  _RightLesson.fistClutch => t.onboardRightFistHint,
                  _RightLesson.leftClick => t.onboardRightLeftClickHint,
                  _RightLesson.rightClick => t.onboardRightRightClickHint,
                  _RightLesson.scroll => t.onboardRightScrollHint,
                },
              ),
            const SizedBox(height: HcSpace.xs),
            Text(
              t.gesturesNote,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _LeftHandStep extends StatelessWidget {
  const _LeftHandStep({
    required this.done,
    required this.dpad,
    required this.selected,
    required this.onSelect,
  });

  final Set<DpadDirection> done;
  final DpadConfig dpad;
  final DpadDirection selected;
  final ValueChanged<DpadDirection> onSelect;

  static DemoKind _demoFor(DpadDirection dir) => switch (dir) {
        DpadDirection.up => DemoKind.dpadUp,
        DpadDirection.down => DemoKind.dpadDown,
        DpadDirection.left => DemoKind.dpadLeft,
        DpadDirection.right => DemoKind.dpadRight,
      };

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final complete = done.length == DpadDirection.values.length;

    return HcPanel(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(width: 3, height: 14, color: HcColors.handLeft),
                const SizedBox(width: HcSpace.sm),
                HcLabel(t.tryTheseLabel),
                const Spacer(),
                HcPill(
                  label: complete
                      ? t.onboardAllTried
                      : t.onboardTriedProgress(
                          done.length, DpadDirection.values.length),
                  color: complete ? HcColors.ok : HcColors.textMuted,
                  background: complete
                      ? HcColors.okBackground
                      : HcColors.surfaceActive,
                ),
              ],
            ),
            const SizedBox(height: HcSpace.md),
            GestureDemoView(
              demo: _demoFor(selected),
              keyBadge: dpad.keyFor(selected).glyph,
              caption: t.onboardDemoBadge,
            ),
            const SizedBox(height: HcSpace.md),
            Text(
              t.onboardLeftIntro,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (!dpad.enabled) ...[
              const SizedBox(height: HcSpace.md),
              HcPanel(
                color: HcColors.warnBackground,
                borderColor: HcColors.warn.withValues(alpha: 0.3),
                padding: const EdgeInsets.all(HcSpace.md),
                child: Text(
                  t.onboardLeftDisabledNote,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: HcColors.warn),
                ),
              ),
            ],
            const SizedBox(height: HcSpace.md),
            for (final dir in DpadDirection.values)
              Padding(
                padding: const EdgeInsets.only(bottom: HcSpace.xs),
                child: Material(
                  color: dir == selected
                      ? HcColors.surfaceActive
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(HcRadius.md),
                  child: InkWell(
                    onTap: () => onSelect(dir),
                    borderRadius: BorderRadius.circular(HcRadius.md),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: HcSpace.sm, vertical: HcSpace.sm),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(HcRadius.md),
                        border: Border.all(
                          color: dir == selected
                              ? HcColors.handLeft.withValues(alpha: 0.5)
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            done.contains(dir)
                                ? Icons.check_circle_outline
                                : Icons.circle_outlined,
                            size: 15,
                            color: done.contains(dir)
                                ? HcColors.ok
                                : HcColors.textFaint,
                          ),
                          const SizedBox(width: HcSpace.md),
                          Expanded(
                            child: Text(
                              t.dpadDirectionLabel(dir),
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                          HcPill(
                            label:
                                '${dpad.keyFor(dir).glyph}  ${t.keyLabel(dpad.keyFor(dir))}',
                            color: HcColors.handLeft,
                            background: HcColors.surfaceRaised,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: HcSpace.sm),
            Text(
              t.onboardLeftTip,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: HcSpace.sm),
            Text(
              t.gesturesNote,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({
    required this.done,
    required this.selected,
    required this.onTap,
    required this.title,
    required this.hint,
  });

  final bool done;
  final bool selected;
  final VoidCallback onTap;
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: HcSpace.xs),
        child: Material(
          color: selected ? HcColors.surfaceActive : Colors.transparent,
          borderRadius: BorderRadius.circular(HcRadius.md),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(HcRadius.md),
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: HcSpace.sm, vertical: HcSpace.sm),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(HcRadius.md),
                border: Border.all(
                  color: selected
                      ? HcColors.handRight.withValues(alpha: 0.5)
                      : Colors.transparent,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      done
                          ? Icons.check_circle_outline
                          : Icons.circle_outlined,
                      size: 15,
                      color: done ? HcColors.ok : HcColors.textFaint,
                    ),
                  ),
                  const SizedBox(width: HcSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                        const SizedBox(height: 2),
                        Text(hint,
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _StartStep extends StatelessWidget {
  const _StartStep();

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    return HcPanel(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HcLabel(t.readyLabel),
            const SizedBox(height: HcSpace.lg),
            _SummaryBlock(
              color: HcColors.handRight,
              text: t.readyRightSummary,
            ),
            const SizedBox(height: HcSpace.md),
            _SummaryBlock(
              color: HcColors.handLeft,
              text: t.readyLeftSummary,
            ),
            const SizedBox(height: HcSpace.lg),
            Text(
              t.readySub,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryBlock extends StatelessWidget {
  const _SummaryBlock({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 3,
            height: 36,
            margin: const EdgeInsets.only(top: 2),
            color: color,
          ),
          const SizedBox(width: HcSpace.md),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      );
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.step,
    required this.canContinue,
    required this.onBack,
    required this.onNext,
  });

  final _Step step;
  final bool canContinue;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    return Row(
      children: [
        const Icon(Icons.keyboard_outlined,
            size: 14, color: HcColors.textFaint),
        const SizedBox(width: HcSpace.sm),
        Expanded(
          child: Text(
            t.keyboardHint,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        HcButton(
          label: t.back,
          icon: Icons.arrow_back,
          onPressed: step.index == 0 ? null : onBack,
        ),
        const SizedBox(width: HcSpace.sm),
        HcButton(
          label: step == _Step.values.last ? t.finish : t.next,
          icon: Icons.arrow_forward,
          primary: true,

          // A step that has not got what it needs can still be skipped.
          // The alternative is a wizard that traps a user whose camera is
          // missing, which is exactly who most needs to reach Settings.
          onPressed: onNext,
          tooltip: canContinue ? null : t.skipTooltip,
        ),
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? HcColors.accent : HcColors.surfaceActive,
        borderRadius: BorderRadius.circular(HcRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(HcRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: HcSpace.md, vertical: HcSpace.md),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: HcFont.sans,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color:
                    selected ? HcColors.textOnAccent : HcColors.textMuted,
              ),
            ),
          ),
        ),
      );
}
