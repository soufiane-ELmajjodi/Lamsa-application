import '../utils/initials.dart';

/// Which side of Lamsa this account sits on.
enum UserRole {
  /// Books services.
  client,

  /// Runs a salon and receives bookings.
  provider,

  /// Runs the Lamsa platform.
  admin,

  /// Employee login created by a BUSINESS salon owner.
  employee;

  String get label => switch (this) {
    UserRole.client => 'Client',
    UserRole.provider => 'Professionnel',
    UserRole.admin => 'Administration',
    UserRole.employee => 'Employé',
  };

  String get tagline => switch (this) {
    UserRole.client => 'Réserver une prestation',
    UserRole.provider => 'Gérer mon salon',
    UserRole.admin => 'Piloter la plateforme',
    UserRole.employee => 'Voir mes rendez-vous',
  };
}

class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
    this.avatarUrl,
    this.emailVerified = true,
    this.role = UserRole.client,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    final role = (json['role'] as String? ?? 'CLIENT').toUpperCase();
    return User(
      id: json['id'] as String? ?? '',
      name: (json['fullName'] as String?) ?? (json['name'] as String?) ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      emailVerified: json['emailVerified'] as bool? ?? true,
      role: switch (role) {
        'CLIENT' => UserRole.client,
        'ADMIN' => UserRole.admin,
        'PROFESSIONAL' => UserRole.employee,
        _ => UserRole.provider,
      },
    );
  }

  final String id;
  final String name;
  final String email;
  final String? phone;
  final String? avatarUrl;
  final bool emailVerified;
  final UserRole role;

  bool get isProvider => role == UserRole.provider;

  bool get isAdmin => role == UserRole.admin;

  bool get isEmployee => role == UserRole.employee;

  String get initials => initialsOf(name);

  User copyWith({
    String? name,
    String? email,
    String? phone,
    String? avatarUrl,
    bool? emailVerified,
    UserRole? role,
  }) {
    return User(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      emailVerified: emailVerified ?? this.emailVerified,
      role: role ?? this.role,
    );
  }
}
