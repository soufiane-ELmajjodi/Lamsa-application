import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the UI language. French is the reference language; English and
/// Darija (Arabic script, RTL) are translated at render time.
class LocaleController extends ChangeNotifier {
  static const _key = 'lhla9.locale';

  static const supportedLocales = <Locale>[
    Locale('fr'),
    Locale('en'),
    Locale('ar'),
  ];

  /// Native names shown in the language picker (never translated).
  static const languages = <({String code, String label})>[
    (code: 'fr', label: 'Français'),
    (code: 'en', label: 'English'),
    (code: 'ar', label: 'الدارجة'),
  ];

  Locale _locale = const Locale('fr');

  Locale get locale => _locale;

  String get languageCode => _locale.languageCode;

  bool get isArabic => _locale.languageCode == 'ar';

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(_key);
      if (code != null && supportedLocales.any((l) => l.languageCode == code)) {
        _locale = Locale(code);
      }
      notifyListeners();
    } catch (_) {
      // Storage unavailable (tests): keep French.
    }
  }

  Future<void> setLanguage(String code) async {
    if (!supportedLocales.any((l) => l.languageCode == code)) return;
    if (_locale.languageCode == code) return;
    _locale = Locale(code);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, code);
    } catch (_) {}
  }
}

final localeController = LocaleController();
