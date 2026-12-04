import 'package:flutter/material.dart';

import '../app.dart';
import '../domain/bindings.dart';
import '../domain/command.dart';
import '../domain/gesture.dart';
import '../l10n/app_strings.dart';
import '../state/bindings_controller.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';

class BindingsScreen extends StatelessWidget {
  const BindingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = BindingsScope.of(context);
    final t = AppStrings.of(context);

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final draft = controller.draft;

        return Padding(
          padding: const EdgeInsets.all(HcSpace.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScreenHeader(
                title: t.commandsTitle,
                subtitle: t.commandsSubtitle,
                trailing: _SaveControls(controller: controller),
              ),
              if (draft == null)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                Expanded(
                  child: ListView(
                    children: [
                      if (controller.problems.isNotEmpty)
                        _ProblemBanner(problems: controller.problems),
                      if (controller.error != null)
                        _ErrorBanner(message: controller.error!),
                      _Group(
                        title: t.rightHandTitle,
                        caption: t.rightHandCaption,
                        color: HcColors.handRight,
                        hand: HandSelector.right,
                        set: draft,
                      ),
                      const SizedBox(height: HcSpace.xl),
                      _Group(
                        title: t.leftHandTitle,
                        caption: t.leftHandCaption,
                        color: HcColors.handLeft,
                        hand: HandSelector.left,
                        set: draft,
                      ),
                      const SizedBox(height: HcSpace.xl),
                      _Group(
                        title: t.eitherHandTitle,
                        caption: t.eitherHandCaption,
                        color: HcColors.textMuted,
                        hand: HandSelector.any,
                        set: draft,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SaveControls extends StatelessWidget {
  const _SaveControls({required this.controller});

  final BindingsController controller;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    final dirty = controller.isDirty;
    final valid = controller.draft?.isValid ?? false;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dirty)
          Padding(
            padding: const EdgeInsets.only(right: HcSpace.md),
            child: HcPill(label: t.unsaved, color: HcColors.warn),
          ),
        HcButton(
          label: t.revert,
          icon: Icons.undo,
          onPressed: dirty ? controller.revert : null,
        ),
        const SizedBox(width: HcSpace.sm),
        HcButton(
          label: t.save,
          icon: Icons.check,
          primary: true,
          tooltip: valid ? null : t.fixProblemsFirst,
          onPressed: dirty && valid ? () => _save(context) : null,
        ),
      ],
    );
  }

  Future<void> _save(BuildContext context) async {
    final t = AppStrings.of(context);
    // Saving drops disabled rows, because the format has no way to keep
    // them. Said before it happens rather than discovered afterwards.
    final dropped = controller.disabledRows;
    if (dropped.isNotEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (context) => _ConfirmDrop(count: dropped.length),
      );
      if (go != true) return;
    }

    final ok = await controller.save();
    if (!ok || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(t.bindingsSaved)),
    );
  }
}

class _ConfirmDrop extends StatelessWidget {
  const _ConfirmDrop({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    return AlertDialog(
      backgroundColor: HcColors.surfaceRaised,
      title: Text(t.confirmDropTitle),
      content: Text(
        t.confirmDropBody(count),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      actions: [
        HcButton(
          label: t.cancel,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        HcButton(
          label: t.saveAndRemove,
          primary: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}

class _ProblemBanner extends StatelessWidget {
  const _ProblemBanner({required this.problems});

  final List<BindingProblem> problems;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: HcSpace.lg),
      child: HcPanel(
        color: HcColors.dangerBackground,
        borderColor: HcColors.dangerBorder,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.error_outline,
                    size: 15, color: HcColors.danger),
                const SizedBox(width: HcSpace.md),
                Text(
                  t.problemsCountTitle(problems.length),
                  style: const TextStyle(
                    fontFamily: HcFont.sans,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: HcColors.danger,
                  ),
                ),
              ],
            ),
            const SizedBox(height: HcSpace.md),
            for (final problem in problems)
              Padding(
                padding: const EdgeInsets.only(left: 25, bottom: 3),
                child: Text(problem.message,
                    style: Theme.of(context).textTheme.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: HcSpace.lg),
      child: HcPanel(
        color: HcColors.dangerBackground,
        borderColor: HcColors.dangerBorder,
        child: Row(
          children: [
            const Icon(Icons.report_outlined,
                size: 15, color: HcColors.danger),
            const SizedBox(width: HcSpace.md),
            Expanded(
              child: Text(t.engineRefused(message),
                  style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
        ),
      ),
    );
  }
}

/// One hand's bindings.
class _Group extends StatelessWidget {
  const _Group({
    required this.title,
    required this.caption,
    required this.color,
    required this.hand,
    required this.set,
  });

  final String title;
  final String caption;
  final Color color;
  final HandSelector hand;
  final BindingSet set;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    // Generated releases are not rows. They are shown as part of the hold
    // that created them, so a user cannot half-delete a pair.
    final rows = set.bindings
        .where((b) => b.hand == hand && !b.command.kind.isGeneratedRelease)
        .toList()
      ..sort((a, b) => a.gesture.index.compareTo(b.gesture.index));
    final showDpad = hand == HandSelector.left;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 3, height: 15, color: color),
            const SizedBox(width: HcSpace.md),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(width: HcSpace.md),
            Text(caption, style: Theme.of(context).textTheme.bodySmall),
            const Spacer(),
            HcButton(
              label: t.add,
              icon: Icons.add,
              onPressed: () => _addRow(context),
            ),
          ],
        ),
        const SizedBox(height: HcSpace.md),
        if (showDpad) ...[
          _LeftDpadCard(dpad: set.dpad, color: color),
          if (rows.isNotEmpty) const SizedBox(height: HcSpace.md),
        ],
        if (rows.isEmpty && !showDpad)
          HcPanel(
            child: Text(
              t.nothingBoundToHand,
              style: const TextStyle(
                fontFamily: HcFont.sans,
                fontSize: 12,
                color: HcColors.textFaint,
              ),
            ),
          )
        else if (rows.isNotEmpty)
          HcPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, row) in rows.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _BindingRow(binding: row, color: color),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _addRow(BuildContext context) async {
    final t = AppStrings.of(context);
    final controller = BindingsScope.of(context);
    final used = set.bindings
        .where((b) => b.hand == hand)
        .map((b) => b.gesture)
        .toSet();
    final free =
        GestureKind.bindable.where((g) => !used.contains(g)).toList();

    if (free.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.everyGestureBound)),
      );
      return;
    }

    final gesture = await showDialog<GestureKind>(
      context: context,
      builder: (context) => _PickGesture(options: free),
    );
    if (gesture == null || !context.mounted) return;

    final command = await showDialog<HcCommand>(
      context: context,
      builder: (context) => const _RebindDialog(),
    );
    if (command == null) return;

    controller.add(Binding(
      hand: hand,
      gesture: gesture,
      phase: phaseFor(command.kind),
      command: command,
    ));
  }
}

class _LeftDpadCard extends StatefulWidget {
  const _LeftDpadCard({required this.dpad, required this.color});

  final DpadConfig dpad;
  final Color color;

  @override
  State<_LeftDpadCard> createState() => _LeftDpadCardState();
}

class _LeftDpadCardState extends State<_LeftDpadCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final controller = BindingsScope.of(context);
    final t = AppStrings.of(context);
    final dpad = widget.dpad;
    final off = !dpad.enabled;

    final isArrows = dpad.up == HcKey.arrowUp &&
        dpad.down == HcKey.arrowDown &&
        dpad.left == HcKey.arrowLeft &&
        dpad.right == HcKey.arrowRight;
    final isWasd = dpad.up == HcKey.keyW &&
        dpad.down == HcKey.keyS &&
        dpad.left == HcKey.keyA &&
        dpad.right == HcKey.keyD;

    return HcPanel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: _expanded
                ? const BorderRadius.vertical(top: Radius.circular(HcRadius.lg))
                : BorderRadius.circular(HcRadius.lg),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: HcSpace.lg, vertical: HcSpace.md),
              child: Row(
                children: [
                  Icon(
                    _expanded ? Icons.expand_more : Icons.chevron_right,
                    size: 18,
                    color: HcColors.textMuted,
                  ),
                  const SizedBox(width: HcSpace.sm),
                  Expanded(
                    child: Opacity(
                      opacity: off ? 0.45 : 1,
                      child: Text(
                        t.dpadCardTitle,
                        style: const TextStyle(
                          fontFamily: HcFont.sans,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: HcColors.text,
                        ),
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: off ? 0.45 : 1,
                    child: Text(
                      '${dpad.up.glyph} ${dpad.down.glyph} '
                      '${dpad.left.glyph} ${dpad.right.glyph}',
                      style: TextStyle(
                        fontFamily: HcFont.sans,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: widget.color,
                      ),
                    ),
                  ),
                  const SizedBox(width: HcSpace.lg),
                  Switch(
                    value: dpad.enabled,
                    onChanged: (v) =>
                        controller.setDpad(dpad.copyWith(enabled: v)),
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Opacity(
              opacity: off ? 0.45 : 1,
              child: Column(
                children: [
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: HcSpace.lg, vertical: HcSpace.md),
                    child: Row(
                      children: [
                        HcLabel(t.dpadPresetsLabel),
                        const SizedBox(width: HcSpace.md),
                        _Choice(
                          label: t.dpadPresetArrows,
                          selected: isArrows,
                          onTap: () => controller.setDpad(dpad.copyWith(
                            up: HcKey.arrowUp,
                            down: HcKey.arrowDown,
                            left: HcKey.arrowLeft,
                            right: HcKey.arrowRight,
                          )),
                        ),
                        const SizedBox(width: HcSpace.sm),
                        _Choice(
                          label: t.dpadPresetWasd,
                          selected: isWasd,
                          onTap: () => controller.setDpad(dpad.copyWith(
                            up: HcKey.keyW,
                            down: HcKey.keyS,
                            left: HcKey.keyA,
                            right: HcKey.keyD,
                          )),
                        ),
                      ],
                    ),
                  ),
                  for (final dir in DpadDirection.values) ...[
                    const Divider(height: 1),
                    _DpadDirectionRow(
                      dir: dir,
                      boundKey: dpad.keyFor(dir),
                      color: widget.color,
                      onRebind: (next) =>
                          controller.setDpad(dpad.withDirection(dir, next)),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DpadDirectionRow extends StatelessWidget {
  const _DpadDirectionRow({
    required this.dir,
    required this.boundKey,
    required this.color,
    required this.onRebind,
  });

  final DpadDirection dir;
  final HcKey boundKey;
  final Color color;
  final ValueChanged<HcKey> onRebind;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: HcSpace.lg, vertical: HcSpace.md),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              t.dpadDirectionLabel(dir),
              style: const TextStyle(
                fontFamily: HcFont.sans,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: HcColors.text,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              t.phaseLabel(GesturePhase.held),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const Icon(Icons.arrow_forward, size: 13, color: HcColors.textFaint),
          const SizedBox(width: HcSpace.lg),
          Expanded(
            flex: 4,
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    t.keyLabel(boundKey),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: HcFont.sans,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: HcSpace.sm),
                  child: HcPill(
                    label: t.autoRelease,
                    color: HcColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          HcButton(
            label: t.rebind,
            onPressed: () => _pickKey(context),
          ),
        ],
      ),
    );
  }

  Future<void> _pickKey(BuildContext context) async {
    final picked = await showDialog<HcKey>(
      context: context,
      builder: (context) => _PickKeyDialog(initial: boundKey),
    );
    if (picked != null) onRebind(picked);
  }
}

class _PickKeyDialog extends StatefulWidget {
  const _PickKeyDialog({required this.initial});

  final HcKey initial;

  @override
  State<_PickKeyDialog> createState() => _PickKeyDialogState();
}

class _PickKeyDialogState extends State<_PickKeyDialog> {
  late HcKey _key = widget.initial;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    return AlertDialog(
      backgroundColor: HcColors.surfaceRaised,
      title: Text(t.chooseKeyTitle),
      content: SizedBox(
        width: 380,
        child: Wrap(
          spacing: HcSpace.sm,
          runSpacing: HcSpace.sm,
          children: [
            for (final key in HcKey.values)
              _Choice(
                label: t.keyLabel(key),
                selected: key == _key,
                onTap: () => setState(() => _key = key),
              ),
          ],
        ),
      ),
      actions: [
        HcButton(
          label: t.cancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
        HcButton(
          label: t.apply,
          primary: true,
          onPressed: () => Navigator.of(context).pop(_key),
        ),
      ],
    );
  }
}

class _BindingRow extends StatelessWidget {
  const _BindingRow({required this.binding, required this.color});

  final Binding binding;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final controller = BindingsScope.of(context);
    final t = AppStrings.of(context);
    final off = !binding.enabled;

    return Opacity(
      opacity: off ? 0.45 : 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: HcSpace.lg, vertical: HcSpace.md),
        child: Row(
          children: [
            // The pose.
            Expanded(
              flex: 4,
              child: Text(
                t.gestureLabel(binding.gesture),
                style: const TextStyle(
                  fontFamily: HcFont.sans,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: HcColors.text,
                ),
              ),
            ),

            // When it fires. Shown, not editable — the phase follows from
            // the command.
            Expanded(
              flex: 2,
              child: Text(
                t.phaseLabel(binding.phase),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),

            const Icon(Icons.arrow_forward, size: 13, color: HcColors.textFaint),
            const SizedBox(width: HcSpace.lg),

            // What it does.
            Expanded(
              flex: 4,
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      t.commandLabel(binding.command),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: HcFont.sans,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),

                  // A hold always carries its release. Saying so is what
                  // makes the pairing visible rather than magic.
                  if (binding.command.kind.isHoldPress)
                    Padding(
                      padding: const EdgeInsets.only(left: HcSpace.sm),
                      child: HcPill(
                        label: t.autoRelease,
                        color: HcColors.textMuted,
                      ),
                    ),
                ],
              ),
            ),

            HcButton(
              label: t.rebind,
              onPressed: () => _rebind(context),
            ),
            const SizedBox(width: HcSpace.sm),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 16),
              color: HcColors.textFaint,
              tooltip: t.removeBindingTooltip,
              onPressed: () => controller.remove(binding),
            ),
            Switch(
              value: binding.enabled,
              onChanged: (v) => controller.setEnabled(binding, v),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _rebind(BuildContext context) async {
    final controller = BindingsScope.of(context);
    final command = await showDialog<HcCommand>(
      context: context,
      builder: (context) => _RebindDialog(initial: binding.command),
    );
    if (command != null) controller.rebind(binding, command);
  }
}

class _PickGesture extends StatelessWidget {
  const _PickGesture({required this.options});

  final List<GestureKind> options;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    return SimpleDialog(
      backgroundColor: HcColors.surfaceRaised,
      title: Text(t.whichPose),
      children: [
        for (final gesture in options)
          SimpleDialogOption(
            onPressed: () => Navigator.of(context).pop(gesture),
            child: Text(t.gestureLabel(gesture),
                style: Theme.of(context).textTheme.bodyMedium),
          ),
      ],
    );
  }
}

/// Picks a command, and the one argument it needs.
///
/// There is no phase control here on purpose: see [phaseFor]. There is also
/// no `key_release` option — a release is generated with its hold, never
/// authored, which is what makes a stuck key unrepresentable rather than
/// merely discouraged.
class _RebindDialog extends StatefulWidget {
  const _RebindDialog({this.initial});

  final HcCommand? initial;

  @override
  State<_RebindDialog> createState() => _RebindDialogState();
}

class _RebindDialogState extends State<_RebindDialog> {
  late CommandKind _kind =
      widget.initial?.kind ?? CommandKind.moveCursor;
  late MouseButton _button = widget.initial?.button ?? MouseButton.left;
  late HcKey _key = widget.initial?.key ?? HcKey.arrowUp;

  @override
  Widget build(BuildContext context) {
    final t = AppStrings.of(context);
    return AlertDialog(
      backgroundColor: HcColors.surfaceRaised,
      title: Text(t.whatShouldPoseDo),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HcLabel(t.commandSectionLabel),
            const SizedBox(height: HcSpace.sm),
            Wrap(
              spacing: HcSpace.sm,
              runSpacing: HcSpace.sm,
              children: [
                for (final kind in CommandKind.authorable)
                  _Choice(
                    label: t.commandKindLabel(kind),
                    selected: kind == _kind,
                    onTap: () => setState(() => _kind = kind),
                  ),
              ],
            ),
            if (_kind.takesButton) ...[
              const SizedBox(height: HcSpace.lg),
              HcLabel(t.buttonSectionLabel),
              const SizedBox(height: HcSpace.sm),
              Wrap(
                spacing: HcSpace.sm,
                children: [
                  for (final button in MouseButton.values)
                    _Choice(
                      label: t.mouseButtonLabel(button),
                      selected: button == _button,
                      onTap: () => setState(() => _button = button),
                    ),
                ],
              ),
            ],
            if (_kind.needsKey) ...[
              const SizedBox(height: HcSpace.lg),
              HcLabel(t.keySectionLabel),
              const SizedBox(height: HcSpace.sm),
              Wrap(
                spacing: HcSpace.sm,
                runSpacing: HcSpace.sm,
                children: [
                  for (final key in HcKey.values)
                    _Choice(
                      label: t.keyLabel(key),
                      selected: key == _key,
                      onTap: () => setState(() => _key = key),
                    ),
                ],
              ),
              const SizedBox(height: HcSpace.md),
              Row(
                children: [
                  const Icon(Icons.info_outline,
                      size: 13, color: HcColors.textFaint),
                  const SizedBox(width: HcSpace.sm),
                  Expanded(
                    child: Text(
                      t.keyHoldNote,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: HcSpace.lg),
            Text(
              t.firesOnPhase(phaseFor(_kind)),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        HcButton(
          label: t.cancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
        HcButton(
          label: t.apply,
          primary: true,
          onPressed: () => Navigator.of(context).pop(
            HcCommand(
              kind: _kind,
              button: _button,
              key: _kind.needsKey ? _key : null,
            ),
          ),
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
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: HcFont.sans,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? HcColors.textOnAccent : HcColors.textMuted,
              ),
            ),
          ),
        ),
      );
}
