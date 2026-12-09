import 'package:flutter/material.dart';

import '../app.dart';
import '../domain/bindings.dart';
import '../domain/observation.dart';
import '../l10n/app_strings.dart';
import '../state/app_settings.dart';
import 'onboarding.dart';
import 'tray_overlay.dart';
import '../state/bindings_controller.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';

enum _Category {
  camera('Camera', Icons.videocam_outlined),
  input('Input & Cursor', Icons.mouse_outlined),
  detection('Detection', Icons.center_focus_strong_outlined),
  system('System', Icons.settings_outlined),
  language('Language', Icons.translate_outlined);

  const _Category(this.label, this.icon);

  final String label;
  final IconData icon;
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  var _category = _Category.camera;
  /// Null while enumeration is in flight; empty means none exist.
  List<CameraDevice>? _cameras;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_cameras != null) return;
    EngineScope.of(context).enumerateCameras().then((c) {
      if (mounted) setState(() => _cameras = c);
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final bindings = BindingsScope.of(context);
    final t = AppStrings.of(context);

    return AnimatedBuilder(
      animation: Listenable.merge([settings, bindings]),
      builder: (context, _) => Padding(
        padding: const EdgeInsets.all(HcSpace.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ScreenHeader(
              title: t.settingsTitle,
              subtitle: t.settingsSubtitle,
              trailing: _SaveRow(bindings: bindings),
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 180,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final category in _Category.values)
                          _CategoryTab(
                            category: category,
                            label: switch (category) {
                              _Category.camera => t.catCamera,
                              _Category.input => t.catInput,
                              _Category.detection => t.catDetection,
                              _Category.system => t.catSystem,
                              _Category.language => t.catLanguage,
                            },
                            selected: category == _category,
                            onTap: () =>
                                setState(() => _category = category),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: HcSpace.xl),
                  Expanded(
                    child: ListView(
                      children: switch (_category) {
                        _Category.camera => _cameraSection(settings, t),
                        _Category.input =>
                          _inputSection(settings, bindings, t),
                        _Category.detection => _detectionSection(settings, t),
                        _Category.system => _systemSection(settings, t),
                        _Category.language => _languageSection(settings, t),
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _cameraSection(AppSettings settings, AppStrings t) => [
        _Section(
          title: t.cameraSectionTitle,
          // These are frame-source arguments the engine is constructed
          // with, not configuration it stores. They take effect on the next
          // start and are not written anywhere.
          note: t.appliedOnStartNote,
          children: [
            _Field(
              label: t.deviceLabel,
              help: (_cameras?.isEmpty ?? false) ? t.noVideoDeviceHelp : null,
              child: switch (_cameras) {
                null => Text(
                    t.lookingForCameras,
                    style: const TextStyle(
                      fontFamily: HcFont.sans,
                      fontSize: 12,
                      color: HcColors.textFaint,
                    ),
                  ),
                [] => Text(
                    t.noCameraFound,
                    style: const TextStyle(
                      fontFamily: HcFont.sans,
                      fontSize: 12,
                      color: HcColors.textFaint,
                    ),
                  ),
                final found => _Choices(
                    options: [for (final c in found) c.name],
                    selected: found.first.name,
                    onSelect: (_) {},
                  ),
              },
            ),
            _Field(
              label: t.resolutionLabel,
              help: t.resolutionHelp,
              child: _Choices(
                options: [
                  for (final r in CaptureResolution.values) r.label,
                ],
                selected: settings.resolution.label,
                onSelect: (label) => settings.update(() => settings.resolution =
                    CaptureResolution.values
                        .firstWhere((r) => r.label == label)),
              ),
            ),
          ],
        ),
      ];

  List<Widget> _inputSection(
      AppSettings settings, BindingsController bindings, AppStrings t) {
    final draft = bindings.draft;

    return [
      _Section(
        title: t.cursorSectionTitle,
        // Said plainly because these two controls behave differently from
        // every other control on this screen: they are written to the
        // bindings file, so they need a save.
        note: t.partOfBindingsNote,
        children: [
          _Field(
            label: t.cursorSensitivityLabel,
            help: t.cursorSensitivityHelp,
            child: _Slider(
              value: draft?.sensitivity ?? kDefaultSensitivity,
              min: 0.2,
              max: 6,
              suffix: 'x',
              onChanged: bindings.setSensitivity,
            ),
          ),
          _Field(
            label: t.smoothingLabel,
            help: t.smoothingHelp,
            child: _Slider(
              value: draft?.smoothing ?? kDefaultSmoothing,
              min: 0,
              max: 1,
              onChanged: bindings.setSmoothing,
            ),
          ),
        ],
      ),
      _Section(
        title: t.leftDpadSectionTitle,
        note: t.partOfBindingsNote,
        children: [
          _Field(
            label: t.triggerDistanceXLabel,
            help: t.triggerDistanceXHelp,
            child: _Slider(
              value: (draft?.dpadDistanceX ?? kDefaultDpadDistanceX) * 100.0,
              min: 3,
              max: 25,
              suffix: '%',
              onChanged: (v) => bindings.setDpadDistanceX(v / 100.0),
            ),
          ),
          _Field(
            label: t.triggerDistanceYLabel,
            help: t.triggerDistanceYHelp,
            child: _Slider(
              value: (draft?.dpadDistanceY ?? kDefaultDpadDistanceY) * 100.0,
              min: 3,
              max: 25,
              suffix: '%',
              onChanged: (v) => bindings.setDpadDistanceY(v / 100.0),
            ),
          ),
          _Field(
            label: t.dpadHoldDelayLabel,
            help: t.dpadHoldDelayHelp,
            child: _Slider(
              value: (draft?.dpadHoldMs ?? kDefaultDpadHoldMs).toDouble(),
              min: 0,
              max: 500,
              divisions: 50,
              decimals: 0,
              suffix: ' ms',
              onChanged: (v) => bindings.setDpadHoldMs(v.round()),
            ),
          ),
        ],
      ),
      _Section(
        title: t.scrollSectionTitle,
        children: [
          _Field(
            label: t.scrollSpeedLabel,
            help: t.scrollSpeedHelp,
            child: const SizedBox.shrink(),
          ),
        ],
      ),
    ];
  }

  List<Widget> _detectionSection(AppSettings settings, AppStrings t) => [
        _Section(
          title: t.detectionSectionTitle,
          note: t.appliedOnStartNote,
          children: [
            _Field(
              label: t.thresholdLabel,
              help: t.thresholdNote(settings.threshold),
              child: _Choices(
                options: [
                  for (final th in DetectionThreshold.values)
                    t.thresholdLabelValue(th),
                ],
                selected: t.thresholdLabelValue(settings.threshold),
                onSelect: (label) => settings.update(() => settings.threshold =
                    DetectionThreshold.values
                        .firstWhere((th) => t.thresholdLabelValue(th) == label)),
              ),
            ),
            _Toggle(
              label: t.showNumericValuesLabel,
              help: t.showNumericValuesHelp,
              value: settings.showNumericValues,
              onChanged: (v) =>
                  settings.update(() => settings.showNumericValues = v),
            ),
          ],
        ),
      ];

  List<Widget> _systemSection(AppSettings settings, AppStrings t) => [
        _Section(
          title: t.setupSectionTitle,
          note: t.setupSectionNote,
          children: [
            _Field(
              label: t.guidedSetupLabel,
              help: t.guidedSetupHelp,
              child: HcButton(
                label: t.runSetup,
                icon: Icons.play_circle_outline,
                onPressed: () =>
                    Navigator.of(context).push(OnboardingScreen.route()),
              ),
            ),
            _Field(
              label: t.compactOverlayLabel,
              help: t.compactOverlayHelp,
              child: HcButton(
                label: t.showOverlay,
                icon: Icons.picture_in_picture_alt_outlined,
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const Dialog(
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    child: TrayOverlay(),
                  ),
                ),
              ),
            ),
          ],
        ),
        _Section(
          title: t.systemSectionTitle,
          children: [
            _Toggle(
              label: t.launchAtStartupLabel,
              help: t.launchAtStartupHelp,
              value: settings.launchAtStartup,
              onChanged: (v) =>
                  settings.update(() => settings.launchAtStartup = v),
            ),
            _Field(
              label: t.panicHotkeyLabel,
              help: t.panicHotkeyHelp,
              child: Row(
                children: [
                  for (final part in settings.panicHotkey.split(' + '))
                    Padding(
                      padding: const EdgeInsets.only(right: HcSpace.sm),
                      child: _Key(part),
                    ),
                  const SizedBox(width: HcSpace.sm),
                  HcButton(label: t.change, onPressed: () {}),
                ],
              ),
            ),
          ],
        ),
      ];

  List<Widget> _languageSection(AppSettings settings, AppStrings t) => [
        _Section(
          title: t.languageSectionTitle,
          children: [
            _Field(
              label: t.interfaceLanguageLabel,
              child: _Choices(
                options: [for (final l in UiLanguage.values) l.label],
                selected: settings.language.label,
                onSelect: (label) => settings.update(() => settings.language =
                    UiLanguage.values.firstWhere((l) => l.label == label)),
              ),
            ),
          ],
        ),
      ];
}

class _SaveRow extends StatelessWidget {
  const _SaveRow({required this.bindings});

  final BindingsController bindings;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (bindings.isDirty)
          Padding(
            padding: const EdgeInsets.only(right: HcSpace.md),
            child: HcPill(label: t.unsaved, color: HcColors.warn),
          ),
        HcButton(
          label: t.revert,
          icon: Icons.undo,
          onPressed: bindings.isDirty ? bindings.revert : null,
        ),
        const SizedBox(width: HcSpace.sm),
        HcButton(
          label: t.save,
          icon: Icons.check,
          primary: true,
          onPressed: bindings.isDirty ? bindings.save : null,
        ),
      ],
    );
  }
}

class _CategoryTab extends StatelessWidget {
  const _CategoryTab({
    required this.category,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final _Category category;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Material(
          color: selected ? HcColors.surfaceActive : Colors.transparent,
          borderRadius: BorderRadius.circular(HcRadius.md),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(HcRadius.md),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: HcSpace.md, vertical: HcSpace.md),
              child: Row(
                children: [
                  Icon(category.icon,
                      size: 15,
                      color:
                          selected ? HcColors.accent : HcColors.textFaint),
                  const SizedBox(width: HcSpace.md),
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: HcFont.sans,
                      fontSize: 12,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? HcColors.text : HcColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, this.note});

  final String title;
  final String? note;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: HcSpace.xl),
        child: HcPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              if (note != null) ...[
                const SizedBox(height: 3),
                Text(note!, style: Theme.of(context).textTheme.bodySmall),
              ],
              const SizedBox(height: HcSpace.lg),
              ...children,
            ],
          ),
        ),
      );
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child, this.help});

  final String label;
  final String? help;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: HcSpace.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleSmall),
            if (help != null) ...[
              const SizedBox(height: 3),
              Text(help!, style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: HcSpace.md),
            child,
          ],
        ),
      );
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.label,
    required this.value,
    required this.onChanged,
    this.help,
  });

  final String label;
  final String? help;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: HcSpace.lg),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: Theme.of(context).textTheme.titleSmall),
                  if (help != null) ...[
                    const SizedBox(height: 3),
                    Text(help!,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ],
              ),
            ),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      );
}

class _Choices extends StatelessWidget {
  const _Choices({
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: HcSpace.sm,
        runSpacing: HcSpace.sm,
        children: [
          for (final option in options)
            Material(
              color: option == selected
                  ? HcColors.accent
                  : HcColors.surfaceActive,
              borderRadius: BorderRadius.circular(HcRadius.md),
              child: InkWell(
                onTap: () => onSelect(option),
                borderRadius: BorderRadius.circular(HcRadius.md),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 7),
                  child: Text(
                    option,
                    style: TextStyle(
                      fontFamily: HcFont.sans,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: option == selected
                          ? HcColors.textOnAccent
                          : HcColors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
}

class _Slider extends StatelessWidget {
  const _Slider({
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.suffix = '',
    this.decimals = 2,
    this.divisions,
  });

  final double value;
  final double min;
  final double max;
  final String suffix;
  final int decimals;
  final int? divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ),
          const SizedBox(width: HcSpace.md),
          SizedBox(
            width: 56,
            child: Text(
              '${value.toStringAsFixed(decimals)}$suffix',
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontFamily: HcFont.mono,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: HcColors.text,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      );
}

class _Key extends StatelessWidget {
  const _Key(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: HcColors.surfaceActive,
          borderRadius: BorderRadius.circular(HcRadius.sm + 1),
          border: Border.all(color: HcColors.borderStrong),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: HcFont.sans,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: HcColors.text,
          ),
        ),
      );
}
