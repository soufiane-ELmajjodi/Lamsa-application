import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// Social identity providers offered on the account-creation screen.
enum SocialProvider {
  google('Google'),
  apple('Apple');

  const SocialProvider(this.label);

  final String label;
}

/// Token returned by the provider's native sheet, ready to be verified by the
/// Lamsa API.
class SocialCredential {
  const SocialCredential({
    required this.provider,
    required this.idToken,
    this.nonce,
    this.fullName,
  });

  final SocialProvider provider;
  final String idToken;

  /// Raw nonce for Apple (the identity token embeds its SHA-256); null for
  /// Google.
  final String? nonce;

  /// Name returned by the provider the first time the account authorises the
  /// app.
  final String? fullName;
}

/// User-facing failure while collecting a Google / Apple credential.
class SocialAuthException implements Exception {
  const SocialAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Collects a provider credential; overridden in tests.
abstract class SocialAuthService {
  Future<SocialCredential> authenticate(SocialProvider provider);
}

/// Native Google Sign-In / Sign in with Apple sheets.
///
/// Configuration is injected at build time so the app never calls a provider
/// that has not been set up yet:
///
/// * `GOOGLE_IOS_CLIENT_ID` — iOS OAuth client ID (also set it, with its
///   reversed ID, in `ios/Flutter/OAuth.xcconfig` for `Info.plist`).
/// * `GOOGLE_SERVER_CLIENT_ID` — Web OAuth client ID used as the server
///   client ID on Android.
/// * `APPLE_SIGN_IN_ENABLED=true` — once the Sign in with Apple capability is
///   enabled on the App ID and the Runner entitlement.
/// * `APPLE_WEB_CLIENT_ID` / `APPLE_WEB_REDIRECT_URI` — Apple Service ID and
///   server return URL, required for Sign in with Apple on Android/Web.
///
/// See `design/social-sign-in-setup.md`.
class NativeSocialAuthService implements SocialAuthService {
  NativeSocialAuthService();

  static const String googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
  );
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );
  static const bool appleSignInEnabled = bool.fromEnvironment(
    'APPLE_SIGN_IN_ENABLED',
  );
  static const String appleWebClientId = String.fromEnvironment(
    'APPLE_WEB_CLIENT_ID',
  );
  static const String appleWebRedirectUri = String.fromEnvironment(
    'APPLE_WEB_REDIRECT_URI',
  );

  bool _googleInitialized = false;

  bool get _googleConfigured {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return googleIosClientId.isNotEmpty;
    }
    return googleServerClientId.isNotEmpty;
  }

  static bool get _appleNeedsWebFlow =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;

  bool get _appleConfigured {
    if (!appleSignInEnabled) return false;
    if (_appleNeedsWebFlow) {
      return appleWebClientId.isNotEmpty && appleWebRedirectUri.isNotEmpty;
    }
    return true;
  }

  @override
  Future<SocialCredential> authenticate(SocialProvider provider) {
    return switch (provider) {
      SocialProvider.google => _authenticateGoogle(),
      SocialProvider.apple => _authenticateApple(),
    };
  }

  Future<SocialCredential> _authenticateGoogle() async {
    if (!_googleConfigured) {
      throw const SocialAuthException(
        'La connexion Google n’est pas encore configurée.',
      );
    }
    try {
      final google = GoogleSignIn.instance;
      if (!_googleInitialized) {
        await google.initialize(
          clientId: googleIosClientId.isEmpty ? null : googleIosClientId,
          serverClientId: googleServerClientId.isEmpty
              ? null
              : googleServerClientId,
        );
        _googleInitialized = true;
      }
      if (!google.supportsAuthenticate()) {
        throw const SocialAuthException(
          'Connexion Google indisponible sur cet appareil.',
        );
      }
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const SocialAuthException(
          'Connexion Google impossible pour le moment.',
        );
      }
      return SocialCredential(
        provider: SocialProvider.google,
        idToken: idToken,
        fullName: account.displayName,
      );
    } on SocialAuthException {
      rethrow;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const SocialAuthException('Connexion Google annulée.');
      }
      if (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
          error.code == GoogleSignInExceptionCode.providerConfigurationError) {
        throw const SocialAuthException(
          'La connexion Google n’est pas encore configurée.',
        );
      }
      throw const SocialAuthException(
        'Connexion Google impossible pour le moment.',
      );
    } catch (_) {
      throw const SocialAuthException(
        'Connexion Google impossible pour le moment.',
      );
    }
  }

  Future<SocialCredential> _authenticateApple() async {
    if (!_appleConfigured) {
      throw const SocialAuthException(
        'La connexion Apple n’est pas encore configurée.',
      );
    }
    try {
      if (!await SignInWithApple.isAvailable()) {
        throw const SocialAuthException(
          'Connexion Apple indisponible sur cet appareil.',
        );
      }
      final rawNonce = _generateNonce();
      final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: const [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
        webAuthenticationOptions: _appleNeedsWebFlow
            ? WebAuthenticationOptions(
                clientId: appleWebClientId,
                redirectUri: Uri.parse(appleWebRedirectUri),
              )
            : null,
      );
      final identityToken = credential.identityToken;
      if (identityToken == null || identityToken.isEmpty) {
        throw const SocialAuthException(
          'Connexion Apple impossible pour le moment.',
        );
      }
      final name = [credential.givenName, credential.familyName]
          .whereType<String>()
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .join(' ');
      return SocialCredential(
        provider: SocialProvider.apple,
        idToken: identityToken,
        nonce: rawNonce,
        fullName: name.isEmpty ? null : name,
      );
    } on SocialAuthException {
      rethrow;
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) {
        throw const SocialAuthException('Connexion Apple annulée.');
      }
      throw const SocialAuthException(
        'Connexion Apple impossible pour le moment.',
      );
    } on SignInWithAppleNotSupportedException {
      throw const SocialAuthException(
        'Connexion Apple indisponible sur cet appareil.',
      );
    } catch (_) {
      throw const SocialAuthException(
        'Connexion Apple impossible pour le moment.',
      );
    }
  }

  static String _generateNonce([int length = 32]) {
    const charset =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => charset[random.nextInt(charset.length)],
    ).join();
  }
}
