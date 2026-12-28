import 'package:flutter/material.dart';

import 'package:flutter_application_1/models/salon.dart';
import 'package:flutter_application_1/models/professional_registration.dart';
import 'package:flutter_application_1/models/user.dart';
import 'package:flutter_application_1/services/auth_service.dart';
import 'package:flutter_application_1/services/salon_repository.dart';
import 'package:flutter_application_1/services/social_auth_service.dart';

/// Test-only auth implementation. Never imported by the application.
///
/// It mirrors the production flow: sign-up creates an unverified account and
/// returns a pending verification; the fixed test code is [verificationCode].
class LocalAuthService implements AuthService {
  static const verificationCode = '123456';
  static const resetCode = '654321';

  final Map<String, _Account> _accounts = {};
  User? _currentUser;

  User _user(_Account account) => User(
    id: account.id,
    name: account.name,
    email: account.email,
    phone: account.phone,
    avatarUrl: account.avatarUrl,
    emailVerified: account.verified,
    role: account.role,
  );

  Future<void> _delay() =>
      Future<void>.delayed(const Duration(milliseconds: 600));

  String _key(_Account account) =>
      account.email.isNotEmpty ? account.email : account.phone!;

  void _save(_Account account) {
    _accounts.removeWhere((_, existing) => existing.id == account.id);
    _accounts[_key(account)] = account;
  }

  _Account _accountFor(String identifier) {
    final key = identifier.trim().toLowerCase();
    final digits = identifier.replaceAll(RegExp(r'\D'), '');
    final tail = digits.length > 9
        ? digits.substring(digits.length - 9)
        : digits;
    for (final account in _accounts.values) {
      if (account.email.isNotEmpty && account.email == key) return account;
      final phoneDigits = (account.phone ?? '').replaceAll(RegExp(r'\D'), '');
      final phoneTail = phoneDigits.length > 9
          ? phoneDigits.substring(phoneDigits.length - 9)
          : phoneDigits;
      if (phoneTail.isNotEmpty && phoneTail == tail) return account;
    }
    throw const AuthException('Aucun compte associé à cet identifiant.');
  }

  _Account _accountForUser(User user) {
    for (final account in _accounts.values) {
      if (account.id == user.id) return account;
    }
    throw const AuthException('Aucun compte connecté.');
  }

  @override
  Future<User?> restoreSession() async => _currentUser;

  final Map<String, ({String provider, String email, String fullName})>
  _pendingSocial = {};
  int _pendingCounter = 0;

  @override
  Future<SocialAuthResult> signInWithGoogle({required String idToken}) =>
      _socialStart(
        provider: 'google',
        email: 'social.google@lamsa.test',
        fullName: 'Compte Google',
      );

  @override
  Future<SocialAuthResult> signInWithApple({
    required String identityToken,
    String? nonce,
    String? fullName,
  }) => _socialStart(
    provider: 'apple',
    email: 'social.apple@lamsa.test',
    fullName: fullName == null || fullName.trim().isEmpty
        ? 'Compte Apple'
        : fullName.trim(),
  );

  Future<SocialAuthResult> _socialStart({
    required String provider,
    required String email,
    required String fullName,
  }) async {
    await _delay();
    final existing = _accounts[email];
    if (existing != null) {
      if (!existing.verified) {
        throw const AuthException(
          'Un compte non vérifié existe déjà avec cet e-mail. '
          'Connectez-vous ou terminez sa vérification.',
        );
      }
      _currentUser = _user(existing);
      return SocialSignedIn(_currentUser!);
    }
    final token = 'social-$provider-${++_pendingCounter}';
    _pendingSocial[token] = (
      provider: provider,
      email: email,
      fullName: fullName,
    );
    return SocialRegistrationRequired(
      registrationToken: token,
      provider: provider,
      email: email,
      fullName: fullName,
    );
  }

  @override
  Future<User> completeSocialRegistration({
    required String registrationToken,
    required UserRole role,
    String? phone,
    ProfessionalRegistration? professionalRegistration,
  }) async {
    await _delay();
    final pending = _pendingSocial[registrationToken];
    if (pending == null) {
      throw const AuthException(
        'Session d’inscription expirée. Recommencez avec Google ou Apple.',
      );
    }
    final existing = _accounts[pending.email];
    if (existing != null) {
      if (!existing.verified) {
        throw const AuthException(
          'Un compte non vérifié existe déjà avec cet e-mail. '
          'Connectez-vous ou terminez sa vérification.',
        );
      }
      _currentUser = _user(existing);
      return _currentUser!;
    }
    final normalizedPhone = phone?.trim();
    if (normalizedPhone != null && normalizedPhone.isNotEmpty) {
      for (final account in _accounts.values) {
        if (account.phone == normalizedPhone) {
          throw const AuthException(
            'Un compte existe déjà avec ce numéro de téléphone.',
          );
        }
      }
    }
    final account = _Account(
      id: 'u${_accounts.length + 1}',
      name: pending.fullName,
      email: pending.email,
      password: '',
      phone: (normalizedPhone == null || normalizedPhone.isEmpty)
          ? null
          : normalizedPhone,
      role: role,
      verified: true,
      channel: VerificationChannel.email,
    );
    _save(account);
    _pendingSocial.remove(registrationToken);
    _currentUser = _user(account);
    return _currentUser!;
  }

  @override
  Future<User> signIn({required String email, required String password}) async {
    await _delay();
    final account = _accountFor(email);
    if (account.password != password) {
      throw const AuthException('Mot de passe incorrect.');
    }
    if (!account.verified) {
      throw EmailNotVerifiedException(
        'Vérifiez votre compte avant de vous connecter.',
        email: account.email,
        channel: account.channel,
        identifier: account.channel == VerificationChannel.phone
            ? account.phone!
            : account.email,
        resendAfterSeconds: 0,
      );
    }
    _currentUser = _user(account);
    return _currentUser!;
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
    await _delay();
    final normalizedEmail = email.trim().toLowerCase();
    final normalizedPhone = phone?.trim();
    final key = channel == VerificationChannel.phone
        ? (normalizedPhone ?? '')
        : normalizedEmail;
    if (_accounts.containsKey(key)) {
      throw AuthException(
        channel == VerificationChannel.phone
            ? 'Un compte existe déjà avec ce numéro.'
            : 'Un compte existe déjà avec cet e-mail.',
      );
    }
    final account = _Account(
      id: 'u${_accounts.length + 1}',
      name: name.trim(),
      email: normalizedEmail,
      password: password,
      phone: normalizedPhone,
      role: role,
      channel: channel,
      verificationCode: verificationCode,
    );
    _save(account);
    return PendingVerification(
      email: normalizedEmail,
      channel: channel,
      identifier: channel == VerificationChannel.phone
          ? (normalizedPhone ?? '')
          : normalizedEmail,
      resendAfterSeconds: 0,
    );
  }

  Future<User> _verify(
    _Account account,
    String code,
    VerificationChannel channel,
  ) async {
    await _delay();
    if (!account.verified && account.verificationCode != code.trim()) {
      throw const AuthException('Code incorrect.');
    }
    final verified = _Account(
      id: account.id,
      name: account.name,
      email: account.email,
      password: account.password,
      phone: account.phone,
      avatarUrl: account.avatarUrl,
      role: account.role,
      channel: channel,
      verified: true,
    );
    _save(verified);
    _currentUser = _user(verified);
    return _currentUser!;
  }

  @override
  Future<User> verifyEmail({
    required String email,
    required String code,
  }) async {
    final account = _accountFor(email);
    return _verify(account, code, VerificationChannel.email);
  }

  @override
  Future<User> verifyPhone({
    required String phone,
    required String code,
  }) async {
    final account = _accountFor(phone);
    return _verify(account, code, VerificationChannel.phone);
  }

  @override
  Future<int> resendVerification(String email) async {
    await _delay();
    final account = _accounts[email.trim().toLowerCase()];
    if (account != null && !account.verified) {
      _save(
        _Account(
          id: account.id,
          name: account.name,
          email: account.email,
          password: account.password,
          phone: account.phone,
          avatarUrl: account.avatarUrl,
          role: account.role,
          channel: account.channel,
          verificationCode: verificationCode,
        ),
      );
    }
    return 0;
  }

  @override
  Future<int> resendPhoneVerification(String phone) async {
    await _delay();
    final account = _accountFor(phone);
    if (!account.verified) {
      _save(
        _Account(
          id: account.id,
          name: account.name,
          email: account.email,
          password: account.password,
          phone: account.phone,
          avatarUrl: account.avatarUrl,
          role: account.role,
          channel: account.channel,
          verificationCode: verificationCode,
        ),
      );
    }
    return 0;
  }

  @override
  Future<int> requestPasswordReset(String email) async {
    await _delay();
    final account = _accounts[email.trim().toLowerCase()];
    if (account != null) {
      _save(
        _Account(
          id: account.id,
          name: account.name,
          email: account.email,
          password: account.password,
          phone: account.phone,
          avatarUrl: account.avatarUrl,
          role: account.role,
          channel: account.channel,
          verified: account.verified,
          resetCode: resetCode,
        ),
      );
    }
    return 0;
  }

  @override
  Future<User> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _delay();
    final account = _accountFor(email);
    if (account.resetCode == null || account.resetCode != code.trim()) {
      throw const AuthException('Code incorrect.');
    }
    final updated = _Account(
      id: account.id,
      name: account.name,
      email: account.email,
      password: newPassword,
      phone: account.phone,
      avatarUrl: account.avatarUrl,
      role: account.role,
      channel: account.channel,
      verified: true,
    );
    _save(updated);
    _currentUser = _user(updated);
    return _currentUser!;
  }

  @override
  Future<User> updateProfile({required String name, String? phone}) async {
    final current = _currentUser;
    if (current == null) throw const AuthException('Aucun compte connecté.');
    final account = _accountForUser(current);
    final updated = _Account(
      id: account.id,
      name: name.trim(),
      email: account.email,
      password: account.password,
      phone: phone,
      avatarUrl: account.avatarUrl,
      role: account.role,
      channel: account.channel,
      verified: account.verified,
    );
    _save(updated);
    _currentUser = _user(updated);
    return _currentUser!;
  }

  @override
  Future<User> uploadAvatar({
    required List<int> bytes,
    required String filename,
    String? contentType,
  }) async {
    final current = _currentUser;
    if (current == null) throw const AuthException('Aucun compte connecté.');
    final account = _accountForUser(current);
    final avatarUrl = '/uploads/avatars/test-${current.id}.png';
    _save(
      _Account(
        id: account.id,
        name: account.name,
        email: account.email,
        password: account.password,
        phone: account.phone,
        avatarUrl: avatarUrl,
        role: account.role,
        channel: account.channel,
        verified: account.verified,
      ),
    );
    _currentUser = current.copyWith(avatarUrl: avatarUrl);
    return _currentUser!;
  }

  @override
  Future<User> removeAvatar() async {
    final current = _currentUser;
    if (current == null) throw const AuthException('Aucun compte connecté.');
    final account = _accountForUser(current);
    _save(
      _Account(
        id: account.id,
        name: account.name,
        email: account.email,
        password: account.password,
        phone: account.phone,
        role: account.role,
        channel: account.channel,
        verified: account.verified,
      ),
    );
    _currentUser = User(
      id: current.id,
      name: current.name,
      email: current.email,
      phone: current.phone,
      emailVerified: current.emailVerified,
      role: current.role,
    );
    return _currentUser!;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
  }
}

class _Account {
  const _Account({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
    required this.role,
    this.phone,
    this.avatarUrl,
    this.verified = false,
    this.channel = VerificationChannel.email,
    this.verificationCode,
    this.resetCode,
  });

  final String id;
  final String name;
  final String email;
  final String password;
  final String? phone;
  final String? avatarUrl;
  final UserRole role;
  final bool verified;
  final VerificationChannel channel;
  final String? verificationCode;
  final String? resetCode;
}

/// Test double for the native Google / Apple sheets.
class FakeSocialAuthService implements SocialAuthService {
  FakeSocialAuthService({this.error});

  SocialAuthException? error;
  final List<SocialProvider> calls = [];

  @override
  Future<SocialCredential> authenticate(SocialProvider provider) async {
    calls.add(provider);
    final failure = error;
    if (failure != null) throw failure;
    return SocialCredential(
      provider: provider,
      idToken: 'test-${provider.name}-id-token',
      nonce: provider == SocialProvider.apple ? 'test-raw-nonce' : null,
      fullName: 'Salma ${provider.label}',
    );
  }
}

/// Small test catalogue. This file lives under `test/` and is never part of
/// the shipped application.
class MockSalonRepository implements SalonRepository {
  static const _categories = <Category>[
    Category(
      id: 'coupe',
      name: 'Coupe',
      subtitle: 'Coupes & dégradés',
      icon: Icons.content_cut_rounded,
      accent: Color(0xFF8068C9),
      tint: Color(0xFFECE7FA),
    ),
    Category(
      id: 'barbe',
      name: 'Barbe',
      subtitle: 'Barbe & rasage',
      icon: Icons.face_retouching_natural_rounded,
      accent: Color(0xFFC97B9B),
      tint: Color(0xFFF8E4EE),
      audience: 'MEN',
    ),
    Category(
      id: 'coiffure-femme',
      name: 'Coiffure femme',
      subtitle: 'Brushing & coiffage',
      icon: Icons.face_3_rounded,
      accent: Color(0xFF4CAF7D),
      tint: Color(0xFFE3F0E8),
      audience: 'WOMEN',
    ),
    Category(
      id: 'massage',
      name: 'Massage',
      subtitle: 'Détente & bien-être',
      icon: Icons.self_improvement_rounded,
      accent: Color(0xFFC98A4B),
      tint: Color(0xFFF8EDDD),
    ),
  ];

  static const _salons = <Salon>[
    Salon(
      id: 'atelier-test',
      name: 'Atelier Test',
      city: 'Casablanca',
      district: 'Gauthier',
      coverUrl: '',
      latitude: 33.5899,
      longitude: -7.6323,
      rating: 4.8,
      reviewCount: 12,
      categoryIds: ['coupe', 'barbe'],
      audience: 'MEN',
      tags: ['Hommes', 'Dès 80 DH'],
      services: [
        Service(
          id: 'coupe-test',
          name: 'Coupe test',
          price: 80,
          durationMin: 30,
          categoryId: 'coupe',
        ),
        Service(
          id: 'barbe-test',
          name: 'Barbe test',
          price: 50,
          durationMin: 20,
          categoryId: 'barbe',
        ),
        Service(
          id: 'massage-test',
          name: 'Massage relaxant',
          price: 180,
          durationMin: 60,
          categoryId: 'massage',
        ),
      ],
      professionals: [
        Professional(
          id: 'pro-test',
          name: 'Amine Test',
          role: 'Barbier',
          rating: 4.8,
        ),
      ],
    ),
    Salon(
      id: 'studio-test',
      name: 'Studio Test',
      city: 'Marrakech',
      district: 'Guéliz',
      coverUrl: '',
      latitude: 31.6345,
      longitude: -8.0093,
      rating: 4.6,
      reviewCount: 8,
      categoryIds: ['coiffure-femme'],
      audience: 'WOMEN',
      tags: ['Femmes', 'Dès 120 DH'],
      services: [
        Service(
          id: 'brushing-test',
          name: 'Brushing test',
          price: 120,
          durationMin: 30,
          categoryId: 'coiffure-femme',
        ),
      ],
      professionals: [],
    ),
  ];

  @override
  List<Category> get categories => _categories;

  @override
  List<Salon> get salons => _salons;

  @override
  List<ServiceOffer> get serviceOffers => [
    for (final salon in _salons)
      for (final service in salon.services)
        ServiceOffer(service: service, salon: salon),
  ];

  @override
  List<String> get cities => const ['Casablanca', 'Marrakech'];

  @override
  Future<void> load() async {}

  @override
  Future<Salon?> fetchDetail(String id) async => byId(id);

  @override
  Salon? byId(String id) {
    for (final salon in _salons) {
      if (salon.id == id) return salon;
    }
    return null;
  }

  @override
  List<Salon> search({String? city, String? categoryId, String? query}) {
    var result = _salons;
    if (city != null && city.isNotEmpty) {
      result = result.where((salon) => salon.city == city).toList();
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      result = result
          .where((salon) => salon.categoryIds.contains(categoryId))
          .toList();
    }
    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      result = result.where((salon) {
        final matchesName = salon.name.toLowerCase().contains(q);
        final matchesDistrict = salon.district.toLowerCase().contains(q);
        final matchesService = salon.services.any(
          (service) => service.name.toLowerCase().contains(q),
        );
        return matchesName || matchesDistrict || matchesService;
      }).toList();
    }
    return result;
  }
}

/// Repository used to assert the "no professionals yet" state.
class EmptySalonRepository implements SalonRepository {
  @override
  List<Category> get categories => const [];

  @override
  List<Salon> get salons => const [];

  @override
  List<ServiceOffer> get serviceOffers => const [];

  @override
  List<String> get cities => const [];

  @override
  Future<void> load() async {}

  @override
  Future<Salon?> fetchDetail(String id) async => null;

  @override
  Salon? byId(String id) => null;

  @override
  List<Salon> search({String? city, String? categoryId, String? query}) =>
      const [];
}
