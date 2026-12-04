import 'dart:async';

import 'package:flutter/material.dart';

import '../app.dart';
import '../domain/observation.dart';
import '../engine/engine.dart';
import '../l10n/app_strings.dart';
import '../state/app_settings.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';

/// How bad a finding is.
enum _Severity {
  critical('CRITICAL', HcColors.danger, HcColors.dangerBackground),
  warning('WARNING', HcColors.warn, HcColors.warnBackground),
  ok('OK', HcColors.ok, HcColors.okBackground);

  const _Severity(this.label, this.color, this.background);

  final String label;
  final Color color;
  final Color background;
}

/// One thing that is wrong, or notably right.
class _Finding {
  const _Finding({
    required this.severity,
    required this.title,
    required this.detail,
    this.fixes = const [],
  });

  final _Severity severity;
  final String title;
  final String detail;

  /// What the user can actually do about it. Empty for a healthy card.
  final List<String> fixes;
}

class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({super.key});

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  StreamSubscription<EngineFrame>? _sub;

  /// Null until the first frame and the first enumeration arrive.
  ///
  /// NOT zero and NOT an empty list. "We have not measured yet" and "we
  /// measured and the answer is bad" are different states, and collapsing
  /// them makes this screen accuse the system of a critical fault for the
  /// first few hundred milliseconds after it opens.
  EngineMetrics? _metrics;
  List<CameraDevice>? _cameras;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sub != null) return;

    final engine = EngineScope.of(context);
    _sub = engine.frames.listen((f) {
      if (mounted) setState(() => _metrics = f.metrics);
    });
    engine.enumerateCameras().then((c) {
      if (mounted) setState(() => _cameras = c);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final engine = EngineScope.of(context);
    final settings = SettingsScope.of(context);
    final t = AppStrings.of(context);

    return ValueListenableBuilder(
      valueListenable: engine.state,
      builder: (context, state, _) {
        final findings = _assess(state, settings, t);
        final problems =
            findings.where((f) => f.severity != _Severity.ok).length;

        return Padding(
          padding: const EdgeInsets.all(HcSpace.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScreenHeader(
                title: t.diagnosticsTitle,
                subtitle: problems == 0
                    ? t.nothingToReport
                    : t.issuesDetected(problems),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final finding in findings)
                      _FindingCard(finding: finding),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Everything worth telling the user, worst first.
  List<_Finding> _assess(
      EngineState state, AppSettings settings, AppStrings t) {
    final findings = <_Finding>[];

    // --- The silent one --------------------------------------------------
    //
    // XTest returns success and does nothing on a Wayland session. Anything
    // that inferred health from "commands were sent" would report this
    // system as working. It is first on the page because every other
    // symptom a user would report — "nothing happens when I point" — leads
    // here.
    if (state.sink == SinkStatus.unavailable) {
      // The engine's own message is the instruction, verbatim and in full —
      // it names the device, the errno and the exact udev commands. Adding
      // generic advice beside it would eventually contradict it, which is
      // what happened when this card still recommended switching to X11
      // after the uinput sink made that unnecessary.
      findings.add(_Finding(
        severity: _Severity.critical,
        title: t.diagInputUnavailableTitle,
        detail: state.sinkReason ?? t.diagInputUnavailableDetail,
        fixes: [t.diagInputUnavailableFix],
      ));
    } else if (state.sink == SinkStatus.observeOnly) {
      findings.add(_Finding(
        severity: _Severity.ok,
        title: t.diagObserveOnlyTitle,
        detail: t.diagObserveOnlyDetail,
      ));
    } else {
      findings.add(_Finding(
        severity: _Severity.ok,
        title: t.diagInputWorkingTitle,
        detail: t.diagInputWorkingDetail,
      ));
    }

    // --- Frame rate -------------------------------------------------------
    final metrics = _metrics;
    if (state.lifecycle.isLive && metrics != null && metrics.fps < 15) {
      findings.add(_Finding(
        severity: _Severity.warning,
        title: t.diagLowFpsTitle,
        detail: t.diagLowFpsDetail(metrics.fps),
        fixes: [
          t.diagLowFpsFix1(CaptureResolution.low.label),
          t.diagLowFpsFix2,
          t.diagLowFpsFix3,
        ],
      ));
    }

    // Dropped frames are a separate finding from a low rate. A steady 28 fps
    // with frames being discarded means the pipeline is overrunning its
    // budget in bursts, which a frame-rate average hides completely.
    if (metrics != null && metrics.droppedFrames > 0) {
      findings.add(_Finding(
        severity: _Severity.warning,
        title: t.diagFramesDroppedTitle,
        detail: t.diagFramesDroppedDetail(metrics.droppedFrames),
      ));
    }

    // --- Camera -----------------------------------------------------------
    final cameras = _cameras;
    if (cameras == null) {
      findings.add(_Finding(
        severity: _Severity.ok,
        title: t.lookingForCameras,
        detail: t.diagLookingCamerasDetail,
      ));
    } else if (cameras.isEmpty) {
      findings.add(_Finding(
        severity: _Severity.critical,
        title: t.diagNoCameraTitle,
        detail: t.diagNoCameraDetail,
        fixes: [t.diagNoCameraFix],
      ));
    } else {
      final camera = state.camera ?? cameras.first;
      findings.add(_Finding(
        severity: _Severity.ok,
        title: t.diagCameraOkTitle,
        detail: t.diagCameraOkDetail(
            camera.name, camera.path, settings.resolution.label),
      ));
    }

    // --- Engine -----------------------------------------------------------
    if (state.lifecycle == EngineLifecycle.failed) {
      findings.add(_Finding(
        severity: _Severity.critical,
        title: t.diagEngineFailedTitle,
        detail: state.fault ?? t.diagEngineFailedFallback,
      ));
    }

    findings.sort((a, b) => a.severity.index.compareTo(b.severity.index));
    return findings;
  }
}

class _FindingCard extends StatelessWidget {
  const _FindingCard({required this.finding});

  final _Finding finding;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final healthy = finding.severity == _Severity.ok;
    final severityLabel = switch (finding.severity) {
      _Severity.critical => t.sevCritical,
      _Severity.warning => t.sevWarning,
      _Severity.ok => t.sevOk,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: HcSpace.lg),
      child: HcPanel(
        color: healthy ? HcColors.surfaceRaised : finding.severity.background,
        borderColor:
            healthy ? HcColors.border : finding.severity.color.withValues(alpha: 0.3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  switch (finding.severity) {
                    _Severity.critical => Icons.error_outline,
                    _Severity.warning => Icons.warning_amber_outlined,
                    _Severity.ok => Icons.check_circle_outline,
                  },
                  size: 16,
                  color: finding.severity.color,
                ),
                const SizedBox(width: HcSpace.md),
                Expanded(
                  child: Text(finding.title,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                HcPill(
                  label: severityLabel,
                  color: finding.severity.color,
                ),
              ],
            ),
            const SizedBox(height: HcSpace.md),
            Padding(
              padding: const EdgeInsets.only(left: 28),
              child: Text(finding.detail,
                  style: Theme.of(context).textTheme.bodyMedium),
            ),
            if (finding.fixes.isNotEmpty) ...[
              const SizedBox(height: HcSpace.lg),
              Padding(
                padding: const EdgeInsets.only(left: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HcLabel(t.whatToDoLabel),
                    const SizedBox(height: HcSpace.sm),
                    for (final fix in finding.fixes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 6),
                              child: Icon(Icons.circle,
                                  size: 4, color: HcColors.textFaint),
                            ),
                            const SizedBox(width: HcSpace.md),
                            Expanded(
                              child: Text(fix,
                                  style:
                                      Theme.of(context).textTheme.bodySmall),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
