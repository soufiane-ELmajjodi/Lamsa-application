import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A session persisted on the device so bookings and favourites survive an app
/// restart. Tokens stay in [ApiClient]; this class only mirrors them.
class StoredSession {
  const StoredSession({
    required this.accessToken,
    required this.refreshToken,
    this.user,
  });

  final String accessToken;
  final String refreshToken;
  final Map<String, dynamic>? user;
}

abstract final class SessionStore {
  static const _accessKey = 'lhla9.session.access';
  static const _refreshKey = 'lhla9.session.refresh';
  static const _userKey = 'lhla9.session.user';

  static Future<StoredSession?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final access = prefs.getString(_accessKey);
      final refresh = prefs.getString(_refreshKey);
      if (access == null || refresh == null) return null;
      Map<String, dynamic>? user;
      final rawUser = prefs.getString(_userKey);
      if (rawUser != null) {
        try {
          final decoded = jsonDecode(rawUser);
          if (decoded is Map<String, dynamic>) user = decoded;
        } catch (_) {
          // Corrupt cached profile must not invalidate valid tokens.
        }
      }
      return StoredSession(
        accessToken: access,
        refreshToken: refresh,
        user: user,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_accessKey, accessToken);
      await prefs.setString(_refreshKey, refreshToken);
    } catch (_) {}
  }

  static Future<void> saveUser(Map<String, dynamic> user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userKey, jsonEncode(user));
    } catch (_) {}
  }

  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_accessKey);
      await prefs.remove(_refreshKey);
      await prefs.remove(_userKey);
    } catch (_) {}
  }
}
