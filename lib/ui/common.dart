import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models.dart';

/// Keeps content readable on wide (web/tablet) screens.
class CenteredBody extends StatelessWidget {
  const CenteredBody({super.key, required this.child, this.shrinkWrap = false});

  final Widget child;

  /// Take only the child's height (for bottom bars) instead of filling.
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    heightFactor: shrinkWrap ? 1 : null,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 600),
      child: child,
    ),
  );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                letterSpacing: 1.1,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Preset chips plus a custom value for points per round.
class PointsSelector extends StatelessWidget {
  const PointsSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  static const List<int> presets = [16, 21, 24, 32];

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final isCustom = !presets.contains(value);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final p in presets)
          ChoiceChip(
            key: Key('points-$p'),
            label: Text('$p'),
            selected: value == p,
            showCheckmark: false,
            onSelected: (_) => onChanged(p),
          ),
        ChoiceChip(
          key: const Key('points-custom'),
          label: Text(isCustom ? 'Custom: $value' : 'Custom'),
          selected: isCustom,
          showCheckmark: false,
          onSelected: (_) async {
            final picked = await showCustomPointsDialog(context, value);
            if (picked != null) onChanged(picked);
          },
        ),
      ],
    );
  }
}

Future<int?> showCustomPointsDialog(BuildContext context, int initial) {
  final controller = TextEditingController(text: '$initial');
  String? error;
  return showDialog<int>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        void submit() {
          final v = int.tryParse(controller.text);
          if (v == null ||
              v < Tournament.minPoints ||
              v > Tournament.maxPoints) {
            setState(
              () => error =
                  'Enter ${Tournament.minPoints}–${Tournament.maxPoints}',
            );
            return;
          }
          Navigator.pop(context, v);
        }

        return AlertDialog(
          title: const Text('Points per round'),
          content: TextField(
            key: const Key('custom-points-field'),
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(errorText: error),
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(onPressed: submit, child: const Text('OK')),
          ],
        );
      },
    ),
  );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool destructive = false,
}) async {
  final scheme = Theme.of(context).colorScheme;
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: destructive
              ? TextButton.styleFrom(foregroundColor: scheme.error)
              : null,
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}
