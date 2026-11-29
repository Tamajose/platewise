import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../l10n/language_providers.dart';
import '../theme/theme_providers.dart';

/// Switches the whole app between English and Bangla. Each language is named
/// in its own script, so it can be found even when the app is in the other one.
class LanguageToggle extends ConsumerWidget {
  const LanguageToggle({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appLanguageProvider);
    return SegmentedButton<AppLanguage>(
      showSelectedIcon: false,
      segments: [
        for (final language in AppLanguage.values)
          ButtonSegment(value: language, label: _nativeLabel(language)),
      ],
      selected: {current},
      onSelectionChanged: (choice) =>
          ref.read(appLanguageProvider.notifier).set(choice.first),
    );
  }
}

/// An app bar shortcut labelled in the language it switches to.
class LanguageSwitchButton extends ConsumerWidget {
  const LanguageSwitchButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appLanguageProvider);
    final other = current == AppLanguage.en ? AppLanguage.bn : AppLanguage.en;
    return Tooltip(
      message: context.tr(
        other == AppLanguage.bn ? 'Switch to Bangla' : 'Switch to English',
      ),
      child: TextButton(
        onPressed: () => ref.read(appLanguageProvider.notifier).set(other),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        child: _nativeLabel(other),
      ),
    );
  }
}

/// An app bar shortcut that flips between light and dark.
class ThemeSwitchButton extends ConsumerWidget {
  const ThemeSwitchButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.brightnessOf(context) == Brightness.dark;
    return IconButton(
      tooltip: context.tr(
        dark ? 'Switch to light mode' : 'Switch to dark mode',
      ),
      icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
      onPressed: () => ref
          .read(themeModeProvider.notifier)
          .set(dark ? ThemeMode.light : ThemeMode.dark),
    );
  }
}

Text _nativeLabel(AppLanguage language) => Text(
  language.nativeName,
  style: language == AppLanguage.bn
      ? const TextStyle(fontFamily: 'NotoSansBengali')
      : null,
);
