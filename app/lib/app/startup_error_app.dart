import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/l10n.dart';
import '../core/l10n/language_providers.dart';
import '../core/theme/plate_theme.dart';
import '../core/widgets/widgets.dart';

/// Shown instead of the app when it cannot start.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => ProviderScope(
    child: Consumer(
      builder: (context, ref, _) {
        final language = ref.watch(appLanguageProvider);
        return MaterialApp(
          title: 'PlateWise',
          theme: plateTheme(bangla: language == AppLanguage.bn),
          locale: language.locale,
          supportedLocales: [for (final l in AppLanguage.values) l.locale],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Standalone(
            title: 'PlateWise',
            body: PageScroll(children: [ErrorState(message)]),
          ),
        );
      },
    ),
  );
}
