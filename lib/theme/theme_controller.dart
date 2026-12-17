import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart';

/// Persists the light/dark preference and owns the app-wide gender mood.
///
/// The gender mood is intentionally session-scoped: it mirrors the audience
/// filter selected in the home/explorer tabs, so the whole app stays blue for
/// men, pink for women, and gold for "Tous" while navigating.
class ThemeController extends ChangeNotifier {
  static const _key = 'lhla9.theme_mode';

  ThemeMode _mode = ThemeMode.system;
  AppGenderTheme _gender = AppGenderTheme.neutral;

  ThemeMode get mode => _mode;

  AppGenderTheme get gender => _gender;

  void setGender(AppGenderTheme gender) {
    if (_gender == gender) return;
    _gender = gender;
    notifyListeners();
  }

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _mode = switch (prefs.getString(_key)) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      notifyListeners();
    } catch (_) {
      // Storage is unavailable (e.g. tests): keep the system default.
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      });
    } catch (_) {}
  }

  Future<void> toggle(bool dark) =>
      setMode(dark ? ThemeMode.dark : ThemeMode.light);
}

final themeController = ThemeController();

/// Small typed wrapper around local preferences.
abstract final class AppPrefs {
  static const _onboarding = 'lhla9.onboarding_seen';

  static Future<bool> hasSeenOnboarding() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_onboarding) ?? false;
    } catch (_) {
      return true; // never trap the user in onboarding if storage fails
    }
  }

  static Future<void> setOnboardingSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_onboarding, true);
    } catch (_) {}
  }
}
