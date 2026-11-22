import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest_all.dart' as timezone;

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/networking/repository.dart';
import 'core/theme/plate_theme.dart';
import 'core/widgets/plate_widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  timezone.initializeTimeZones();
  const config = AppConfig();
  if (!config.demo && !config.canConnect) {
    runApp(
      MaterialApp(
        theme: plateTheme(),
        home: const Standalone(
          title: 'PlateWise',
          body: PageScroll(
            children: [
              ErrorState(
                'This live build needs a Supabase URL and publishable key. Check the build configuration.',
              ),
            ],
          ),
        ),
      ),
    );
    return;
  }
  PlateRepository repository;
  if (config.demo) {
    repository = DemoRepository(SharedPreferencesAsync());
  } else {
    try {
      await Supabase.initialize(
        url: config.url,
        publishableKey: config.publishableKey,
      );
      repository = LiveRepository(Supabase.instance.client, config);
    } on Object {
      runApp(
        MaterialApp(
          theme: plateTheme(),
          home: const Standalone(
            title: 'PlateWise',
            body: PageScroll(
              children: [
                ErrorState(
                  'A secure session could not be initialized. Check the connection and reopen PlateWise.',
                ),
              ],
            ),
          ),
        ),
      );
      return;
    }
  }
  runApp(
    ProviderScope(
      overrides: [
        configProvider.overrideWithValue(config),
        repositoryProvider.overrideWithValue(repository),
      ],
      child: const PlateWiseApp(),
    ),
  );
}
