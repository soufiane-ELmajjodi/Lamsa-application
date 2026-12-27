import '../models/professional_registration.dart';
import '../models/user.dart';

/// How the sign-up code reaches the user.
enum VerificationChannel {
  email,
  phone;

  String get apiValue => this == email ? 'EMAIL' : 'PHONE';

  static VerificationChannel fromApi(Object? value) =>
      value == 'PHONE' ? phone : email;
}

/// Result of a successful sign-up: the account exists but no session is
/// issued until the 6-digit code sent by e-mail is verified.
class PendingVerification {
  const PendingVerification({
    this.email = '',
    this.channel = VerificationChannel.email,
    this.identifier = '',
    this.resendAfterSeconds = 60,
    this.expiresInMinutes = 10,
    this.verifiedUser,
  });

  final String email;
  final VerificationChannel channel;

  /// Full e-mail or E.164 phone the code went to.
  final String identifier;
  final int resendAfterSeconds;
  final int expiresInMinutes;

  String get destination => identifier.isNotEmpty ? identifier : email;

  /// Set only when e-mail verification is disabled server-side.
  final User? verifiedUser;
}

abstract class AuthService {
  Future<User> signIn({required String email, required String password});

  /// Signs in, or opens a client account, from a Google ID token that the
  /// API verifies with Google.
  Future<User> signInWithGoogle({required String idToken});

  /// Signs in, or opens a client account, from an Apple identity token.
  /// [nonce] is the raw nonce whose SHA-256 is embedded in the token.
  Future<User> signInWithApple({
    required String identityToken,
    String? nonce,
    String? fullName,
  });

  /// Restores the session saved on this device, or null when signed out.
  Future<User?> restoreSession();

  Future<PendingVerification> signUp({
    required String name,
    required String email,
    required String password,
    UserRole role = UserRole.client,
    VerificationChannel channel = VerificationChannel.email,
    String? phone,
    ProfessionalRegistration? professionalRegistration,
    String? planCode,
  });

  Future<User> verifyEmail({required String email, required String code});

  Future<User> verifyPhone({required String phone, required String code});

  /// Returns the number of seconds before another code can be requested.
  Future<int> resendVerification(String email);

  Future<int> resendPhoneVerification(String phone);

  /// Returns the number of seconds before another code can be requested.
  Future<int> requestPasswordReset(String email);

  Future<User> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  });

  /// Updates the signed-in account's name and phone, and persists them.
  Future<User> updateProfile({required String name, String? phone});

  /// Uploads/replaces the profile photo and returns the updated account.
  Future<User> uploadAvatar({
    required List<int> bytes,
    required String filename,
    String? contentType,
  });

  Future<User> removeAvatar();

  Future<void> signOut();
}

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class EmailNotVerifiedException extends AuthException {
  const EmailNotVerifiedException(
    super.message, {
    this.email = '',
    this.channel = VerificationChannel.email,
    this.identifier = '',
    this.resendAfterSeconds,
  });

  final String email;
  final VerificationChannel channel;
  final String identifier;
  final int? resendAfterSeconds;

  String get destination => identifier.isNotEmpty ? identifier : email;
}
