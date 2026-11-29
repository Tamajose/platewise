import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../theme/theme_providers.dart';

/// Chooses between following the device, light and dark.
class ThemeToggle extends ConsumerWidget {
  const ThemeToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(themeModeProvider);
    return SegmentedButton<ThemeMode>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: ThemeMode.system,
          label: Text(context.tr('Device')),
        ),
        ButtonSegment(value: ThemeMode.light, label: Text(context.tr('Light'))),
        ButtonSegment(value: ThemeMode.dark, label: Text(context.tr('Dark'))),
      ],
      selected: {current},
      onSelectionChanged: (choice) =>
          ref.read(themeModeProvider.notifier).set(choice.first),
    );
  }
}
