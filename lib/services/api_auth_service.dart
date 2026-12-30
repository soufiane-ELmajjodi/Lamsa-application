import 'dart:async';

import '../models/professional_registration.dart';
import '../models/user.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'session_store.dart';

/// Authentication against the Lamsa API.
///
/// The API has finer-grained roles; the app only distinguishes clients from
/// anyone who works on the salon side (owner, professional, admin).
class ApiAuthService implements AuthService {
  ApiAuthService({ApiClient? client}) : _client = client ?? apiClient;

  final ApiClient _client;

  @override
  Future<User> signIn({required String email, required String password}) async {
    try {
      final response = await _client.post(
        '/auth/login',
        body: {'identifier': email.trim(), 'password': password},
      );
      return await _applySession(response['data']);
    } on ApiException catch (error) {
      if (error.code == 'EMAIL_NOT_VERIFIED') {
        final details = error.detailsMap ?? const <String, dynamic>{};
        throw EmailNotVerifiedException(
          error.message,
          email: details['email'] as String? ?? email.trim(),
          channel: VerificationChannel.fromApi(details['channel']),
          identifier: details['identifier'] as String? ?? email.trim(),
          resendAfterSeconds: (details['resendAfterSeconds'] as num?)?.toInt(),
          expiresInMinutes: (details['expiresInMinutes'] as num?)?.toInt() ?? 5,
        );
      }
      throw AuthException(error.message);
    }
  }

  @override
  Future<SocialAuthResult> signInWithGoogle({required String idToken}) async {
    try {
      final response = await _client.post(
        '/auth/social/google',
        body: {'idToken': idToken},
      );
      return await _socialResult(response);
    } on ApiException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<SocialAuthResult> signInWithApple({
    required String identityToken,
    String? nonce,
    String? fullName,
  }) async {
    try {
      final response = await _client.post(
        '/auth/social/apple',
        body: {
          'identityToken': identityToken,
          if (nonce != null && nonce.isNotEmpty) 'nonce': nonce,
          if (fullName != null && fullName.trim().isNotEmpty)
            'fullName': fullName.trim(),
        },
      );
      return await _socialResult(response);
    } on ApiException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<User> completeSocialRegistration({
    required String registrationToken,
    required UserRole role,
    String? phone,
    ProfessionalRegistration? professionalRegistration,
  }) async {
    try {
      final response = await _client.post(
        '/auth/social/complete',
        body: {
          'registrationToken': registrationToken,
          'role': role == UserRole.provider ? 'SALON_OWNER' : 'CLIENT',
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
          if (role == UserRole.provider && professionalRegistration != null)
            'businessProfile': professionalRegistration.toJson(),
        },
      );
      return await _applySession(response['data']);
    } on ApiException catch (error) {
      throw AuthException(error.message);
    }
  }

  Future<SocialAuthResult> _socialResult(Map<String, dynamic> response) async {
    final data = response['data'];
    if (data is! Map) {
      throw const AuthException('Réponse inattendue du serveur.');
    }
    if (data['registrationRequired'] == true) {
      final profile = data['profile'];
      final token = data['registrationToken'];
      if (profile is! Map || token is! String || token.isEmpty) {
        throw const AuthException('Réponse inattendue du serveur.');
      }
      return SocialRegistrationRequired(
        registrationToken: token,
        provider: profile['provider'] as String? ?? 'google',
        email: profile['email'] as String? ?? '',
        fullName: profile['fullName'] as String? ?? '',
        avatarUrl: profile['avatarUrl'] as String?,
      );
    }
    final user = await _applySession(data);
    return SocialSignedIn(user);
  }

  @override
  Future<User?> restoreSession() async {
    final hasTokens = await _client.restoreTokens();
    if (!hasTokens) return null;
    try {
      final response = await _client.get('/auth/me', auth: true);
      final data = response['data'];
      if (data is! Map) {
        _client.clearTokens();
        await SessionStore.clear();
        return null;
      }
      final user = _toUser(data);
      await SessionStore.saveUser(_userJson(user));
      return user;
    } on ApiException catch (error) {
      // Only an explicit auth rejection invalidates the saved session. Network
      // failures and 5xx answers (statusCode null / >= 500) must keep the
      // tokens so the user is not signed out because the server was down.
      final status = error.statusCode;
      if (status == 401 || status == 403) {
        _client.clearTokens();
        await SessionStore.clear();
      }
      return null;
    } catch (_) {
      // Network problems must not sign the user out permanently.
      return null;
    }
  }

  @override
  Future<PendingVerification> signUp({
    required String name,
    required String email,
    required String password,
    UserRole role = UserRole.client,
    VerificationChannel channel = VerificationChannel.email,
    String? phone,
    ProfessionalRegistration? professionalRegistration,
    String? planCode,
  }) async {
    try {
      final response = await _client.post(
        '/auth/register',
        body: {
          'fullName': name.trim(),
          if (email.trim().isNotEmpty) 'email': email.trim(),
          'password': password,
          'role': role == UserRole.provider ? 'SALON_OWNER' : 'CLIENT',
          'verificationChannel': channel.apiValue,
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
          if (role == UserRole.provider && professionalRegistration != null)
            'businessProfile': professionalRegistration.toJson(),
          if (role == UserRole.provider && planCode != null)
            'planCode': planCode,
        },
      );
      final data = response['data'];
      if (data is! Map) {
        throw const AuthException('Réponse inattendue du serveur.');
      }
      if (data['accessToken'] is String) {
        final user = await _applySession(data);
        return PendingVerification(
          email: user.email,
          channel: channel,
          identifier: channel == VerificationChannel.phone
              ? (phone ?? '')
              : user.email,
          verifiedUser: user,
        );
      }
      return PendingVerification(
        email: data['email'] as String? ?? email.trim(),
        channel: VerificationChannel.fromApi(
          data['channel'] ?? channel.apiValue,
        ),
        identifier:
            data['identifier'] as String? ??
            (channel == VerificationChannel.phone ? phone ?? '' : email.trim()),
        resendAfterSeconds: (data['resendAfterSeconds'] as num?)?.toInt() ?? 60,
        expiresInMinutes: (data['expiresInMinutes'] as num?)?.toInt() ?? 5,
      );
    } on ApiException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<User> verifyEmail({
    required String email,
    required String code,
  }) async {
    try {
      final response = await _client.post(
        '/auth/verify-email',
        body: {'email': email.trim(), 'code': code.trim()},
      );
      return await _applySession(response['data']);
    } on ApiException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<User> verifyPhone({
    required String phone,
    required String code,
  }) async {
    try {
      final response = await _client.post(
        '/auth/verify-otp',
        body: {
          'identifier': phone.trim(),
          'channel': 'PHONE',
          'code': code.trim(),
        },
      );
      return await _applySession(response['data']);
    } on ApiException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<int> resendPhoneVerification(String phone) async {
    try {
      final response = await _client.post(
        '/auth/resend-otp',
        body: {'identifier': phone.trim(), 'channel': 'PHONE'},
      );
      final data = response['data'];
      return data is Map
          ? (data['resendAfterSeconds'] as num?)?.toInt() ?? 60
          : 60;
    } on ApiException catch (error) {
      if (error.code == 'OTP_COOLDOWN') {
        return (error.detailsMap?['retryAfterSeconds'] as num?)?.toInt() ?? 60;
      }
      throw AuthException(error.message);
    }
  }

  @override
  Future<int> resendVerification(String email) async {
    try {
      final response = await _client.post(
        '/auth/resend-verification',
        body: {'email': email.trim()},
      );
      final data = response['data'];
      return data is Map
          ? (data['resendAfterSeconds'] as num?)?.toInt() ?? 60
          : 60;
    } on ApiException catch (error) {
      if (error.code == 'OTP_COOLDOWN') {
        return (error.detailsMap?['retryAfterSeconds'] as num?)?.toInt() ?? 60;
      }
      throw AuthException(error.message);
    }
  }

  @override
  Future<int> requestPasswordReset(String email) async {
    try {
      final response = await _client.post(
        '/auth/forgot-password',
        body: {'email': email.trim()},
      );
      final data = response['data'];
      return data is Map
          ? (data['resendAfterSeconds'] as num?)?.toInt() ?? 60
          : 60;
    } on ApiException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<User> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      final response = await _client.post(
        '/auth/reset-password',
        body: {
          'email': email.trim(),
          'code': code.trim(),
          'newPassword': newPassword,
        },
      );
      return await _applySession(response['data']);
    } on ApiException catch (error) {
      throw AuthException(error.message);
    }
  }

  @override
  Future<void> signOut() async {
    final token = _client.refreshToken;
    if (token != null) {
      // Best-effort server revocation started before clearing, but never
      // awaited: an unreachable server must not delay sign-out. The refresh
      // token alone identifies the session (no bearer header needed).
      unawaited(
        _client
            .post('/auth/logout', body: {'refreshToken': token})
            .then<void>((_) {}, onError: (Object _) {}),
      );
    }
    _client.clearTokens();
    await SessionStore.clear();
  }

  Future<User> _applySession(Object? payload) async {
    if (payload is! Map<String, dynamic>) {
      throw const AuthException('Réponse inattendue du serveur.');
    }
    final accessToken = payload['accessToken'];
    final refreshToken = payload['refreshToken'];
    final user = payload['user'];
    if (accessToken is! String || refreshToken is! String || user is! Map) {
      throw const AuthException('Réponse inattendue du serveur.');
    }
    final mapped = _toUser(user);
    _client.setTokens(accessToken: accessToken, refreshToken: refreshToken);
    await SessionStore.saveUser(_userJson(mapped));
    return mapped;
  }

  static Map<String, dynamic> _userJson(User user) => {
    'id': user.id,
    'fullName': user.name,
    'email': user.email,
    'phone': user.phone,
    'avatarUrl': user.avatarUrl,
    'emailVerified': user.emailVerified,
    'role': switch (user.role) {
      UserRole.client => 'CLIENT',
      UserRole.provider => 'SALON_OWNER',
      UserRole.admin => 'ADMIN',
      UserRole.employee => 'PROFESSIONAL',
    },
  };

  static User _toUser(Map<dynamic, dynamic> user) =>
      User.fromJson(Map<String, dynamic>.from(user));

  @override
  Future<User> uploadAvatar({
    required List<int> bytes,
    required String filename,
    String? contentType,
  }) async {
    final response = await _client.upload(
      '/users/me/avatar',
      field: 'file',
      bytes: bytes,
      filename: filename,
      contentType: contentType,
    );
    return _persistAvatarResponse(response);
  }

  @override
  Future<User> removeAvatar() async {
    final response = await _client.delete('/users/me/avatar', auth: true);
    return _persistAvatarResponse(response);
  }

  Future<User> _persistAvatarResponse(Map<String, dynamic> response) async {
    final data = response['data'];
    if (data is! Map) {
      throw const AuthException('Réponse inattendue du serveur.');
    }
    final mapped = _toUser(data);
    await SessionStore.saveUser(_userJson(mapped));
    return mapped;
  }

  @override
  Future<User> updateProfile({required String name, String? phone}) async {
    final response = await _client.patch(
      '/users/me',
      body: {
        'fullName': name.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      },
      auth: true,
    );
    final data = response['data'];
    if (data is! Map) {
      throw const AuthException('Réponse inattendue du serveur.');
    }
    final mapped = _toUser(data);
    await SessionStore.saveUser(_userJson(mapped));
    return mapped;
  }
}
