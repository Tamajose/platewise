import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'platewise.theme_mode';

/// Whether the app is light, dark, or follows the device. It follows the
/// device until the person chooses, and the choice is remembered.
class ThemeModeController extends Notifier<ThemeMode> {
  bool _hasUserChoice = false;

  @override
  ThemeMode build() {
    _load();
    return ThemeMode.system;
  }

  Future<void> _load() async {
    try {
      final saved = await SharedPreferencesAsync().getString(_key);
      if (saved != null && ref.mounted && !_hasUserChoice) {
        state = ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system;
      }
    } on Object {
      /* The device setting stays. */
    }
  }

  Future<void> set(ThemeMode mode) async {
    _hasUserChoice = true;
    state = mode;
    try {
      await SharedPreferencesAsync().setString(_key, mode.name);
    } on Object {
      /* The choice still holds until the app closes. */
    }
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);
