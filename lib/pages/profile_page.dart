import 'package:flutter/material.dart' hide Text;
import 'package:image_picker/image_picker.dart';

import '../l10n/app_text.dart';

import '../models/user.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../state/app_state.dart';
import '../state/notifications_inbox.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import '../widgets/app_logo.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/premium_widgets.dart';
import '../widgets/section_header.dart';
import 'admin_subscriptions_page.dart';
import 'auth/login_page.dart';
import 'auth/register_page.dart';
import 'bookings_page.dart';
import 'coiffeur_page.dart';
import 'conversations_page.dart';
import 'edit_profile_page.dart';
import 'favorites_page.dart';
import 'notifications_page.dart';
import 'settings_page.dart';
import 'subscription_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([appState, themeController]),
          builder: (context, _) {
            final user = appState.user;
            return ListView(
              padding: EdgeInsets.fromLTRB(
                22,
                20,
                22,
                28 + MediaQuery.paddingOf(context).bottom,
              ),
              children: user == null
                  ? _buildGuest(context)
                  : _buildLoggedIn(context, user),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _buildGuest(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return [
      const SizedBox(height: 12),
      const Center(child: AppLogo(showTagline: true)),
      const SizedBox(height: 30),
      LiquidGlass(
        radius: 26,
        blur: 20,
        glow: 0.5,
        frost: 0.14,
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Votre beauté,\nà votre rythme.',
              style: text.displayMedium?.copyWith(fontSize: 34),
            ),
            const SizedBox(height: 10),
            Text(
              'Connectez-vous pour réserver vos soins, suivre vos rendez-vous et retrouver vos adresses favorites.',
              style: text.bodyMedium?.copyWith(
                color: palette.muted,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const LoginPage())),
              child: const Text('Se connecter'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const RegisterPage())),
              child: const Text('Créer un compte'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      const SectionHeader(
        eyebrow: 'POURQUOI LAMSA',
        title: 'Une expérience pensée pour vous',
      ),
      const SizedBox(height: 12),
      _Benefit(
        icon: Icons.bolt_rounded,
        title: 'Réservez en quelques secondes',
        message: 'Des créneaux en temps réel, sans appel ni attente.',
      ),
      _Benefit(
        icon: Icons.workspace_premium_rounded,
        title: 'Des adresses sélectionnées',
        message:
            'Des salons et professionnels vérifiés, notés par la communauté.',
      ),
      _Benefit(
        icon: Icons.favorite_rounded,
        title: 'Vos favoris, toujours là',
        message:
            'Retrouvez vos coups de cœur et vos rendez-vous au même endroit.',
      ),
      const SizedBox(height: 18),
      _MenuTile(
        icon: themeController.mode == ThemeMode.dark
            ? Icons.dark_mode_rounded
            : Icons.light_mode_rounded,
        title: 'Apparence',
        subtitle: _themeLabel(themeController.mode),
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SettingsPage())),
      ),
    ];
  }

  List<Widget> _buildLoggedIn(BuildContext context, User user) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    final bookings = appState.bookings.length;
    final favorites = appState.favorites.length;
    return [
      LiquidGlass(
        radius: 22,
        blur: 18,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        child: Row(
          children: [
            Text('Profil', style: text.headlineMedium?.copyWith(fontSize: 30)),
            const Spacer(),
            IconButton(
              tooltip: context.tr('Modifier mon profil'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EditProfilePage()),
              ),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: context.tr('Paramètres'),
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const SettingsPage())),
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      LiquidGlass(
        tinted: true,
        radius: 26,
        blur: 22,
        glow: 0.55,
        frost: 0.08,
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              children: [
                _EditableAvatar(user: user),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: text.titleLarge?.copyWith(
                          color: palette.isDark ? palette.ink : Colors.white,
                          fontSize: 19,
                        ),
                      ),
                      const SizedBox(height: 3),
                      if (user.email.isNotEmpty)
                        Text(
                          user.email,
                          style: text.bodySmall?.copyWith(
                            color: palette.isDark
                                ? palette.ink.withValues(alpha: 0.65)
                                : Colors.white60,
                            fontSize: 12,
                          ),
                        ),
                      if (user.phone != null && user.phone!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          user.phone!,
                          style: text.bodySmall?.copyWith(
                            color: palette.isDark
                                ? palette.ink.withValues(alpha: 0.55)
                                : Colors.white54,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: palette.gold.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    user.role.label,
                    style: TextStyle(
                      color: palette.gold,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _Stat(
                    value: '$bookings',
                    label: 'Réservations',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const BookingsPage()),
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 34,
                  color: palette.isDark
                      ? palette.border
                      : Colors.white.withValues(alpha: 0.12),
                ),
                Expanded(
                  child: _Stat(
                    value: '$favorites',
                    label: 'Favoris',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const FavoritesPage()),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      const SectionHeader(eyebrow: 'MON ACTIVITÉ', title: 'Tout sous la main'),
      const SizedBox(height: 12),
      _MenuTile(
        icon: Icons.calendar_month_rounded,
        title: 'Mes réservations',
        subtitle: '$bookings rendez-vous',
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const BookingsPage())),
      ),
      _MenuTile(
        icon: Icons.favorite_rounded,
        title: 'Mes favoris',
        subtitle: '$favorites adresse${favorites > 1 ? 's' : ''}',
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const FavoritesPage())),
      ),
      _MenuTile(
        icon: Icons.notifications_none_rounded,
        title: 'Notifications',
        subtitle: 'Réservations, messages et avis',
        trailing: ListenableBuilder(
          listenable: notificationsInbox,
          builder: (context, _) {
            final count = notificationsInbox.unreadCount;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (count > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppPalette.of(context).gold,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: TextStyle(
                        color: AppPalette.of(context).onGold,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: AppPalette.of(context).muted,
                  size: 14,
                ),
              ],
            );
          },
        ),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const NotificationsPage())),
      ),
      _MenuTile(
        icon: Icons.forum_outlined,
        title: 'Mes messages',
        subtitle: 'Vos conversations avec les salons',
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const ConversationsPage())),
      ),
      const SizedBox(height: 22),
      const SectionHeader(eyebrow: 'MON COMPTE', title: 'Préférences'),
      const SizedBox(height: 12),
      _MenuTile(
        icon: Icons.edit_outlined,
        title: 'Modifier mon profil',
        subtitle: 'Nom et téléphone',
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const EditProfilePage())),
      ),
      if (user.isProvider) ...[
        _MenuTile(
          icon: Icons.storefront_rounded,
          title: 'Espace professionnel',
          subtitle: 'Gérez votre salon et votre équipe',
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const CoiffeurPage())),
        ),
        _MenuTile(
          icon: Icons.workspace_premium_outlined,
          title: 'Mon abonnement',
          subtitle: 'Choisir un plan et voir toutes les fonctionnalités',
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const SubscriptionPage())),
        ),
      ],
      if (user.isAdmin)
        _MenuTile(
          icon: Icons.admin_panel_settings_outlined,
          title: 'Administration Lamsa',
          subtitle: 'Comptes, plans, méthodes et paiements',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AdminSubscriptionsPage()),
          ),
        ),
      _MenuTile(
        icon: Icons.settings_outlined,
        title: 'Paramètres',
        subtitle: 'Apparence, ville, compte',
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SettingsPage())),
      ),
      _MenuTile(
        icon: Icons.help_outline_rounded,
        title: 'Aide & support',
        subtitle: 'Questions fréquentes',
        onTap: () => _comingSoon(context),
      ),
      _MenuTile(
        icon: Icons.logout_rounded,
        title: 'Se déconnecter',
        subtitle: 'À bientôt sur Lamsa',
        trailing: const SizedBox.shrink(),
        onTap: () async {
          await appState.signOut();
          if (!context.mounted) return;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(content: Text('Vous êtes déconnecté.')),
            );
        },
      ),
    ];
  }

  void _comingSoon(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Le centre d’aide arrive bientôt.')),
      );
  }

  static String _themeLabel(ThemeMode mode) => switch (mode) {
    ThemeMode.light => 'Clair',
    ThemeMode.dark => 'Sombre',
    ThemeMode.system => 'Automatique',
  };
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.onTap});

  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final onDark = palette.isDark ? palette.ink : Colors.white;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                color: onDark,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: onDark.withValues(alpha: 0.6),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LiquidGlass(
        radius: 18,
        blur: 14,
        glow: 0.3,
        frost: 0.12,
        padding: EdgeInsets.zero,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: palette.beigeSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: palette.goldDeep, size: 19),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: text.labelLarge?.copyWith(fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: text.bodySmall?.copyWith(
                          color: palette.muted,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                trailing ??
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: palette.muted,
                      size: 14,
                    ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  }
}

class _EditableAvatar extends StatefulWidget {
  const _EditableAvatar({required this.user});

  final User user;

  @override
  State<_EditableAvatar> createState() => _EditableAvatarState();
}

class _EditableAvatarState extends State<_EditableAvatar> {
  bool _busy = false;

  Future<void> _pick() async {
    if (_busy) return;
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1200,
      maxHeight: 1200,
    );
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final bytes = await picked.readAsBytes();
      await appState.uploadAvatar(
        bytes: bytes,
        filename: picked.name,
        contentType: picked.mimeType,
      );
      if (!mounted) return;
      _snack(context.tr('Photo de profil mise à jour.'));
    } on AuthException catch (error) {
      if (!mounted) return;
      _snack(error.message);
    } on ApiException catch (error) {
      if (!mounted) return;
      _snack(error.message);
    } catch (_) {
      if (!mounted) return;
      _snack(context.tr('Impossible de choisir cette image.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await appState.removeAvatar();
      if (!mounted) return;
      _snack(context.tr('Photo de profil retirée.'));
    } on ApiException catch (error) {
      if (!mounted) return;
      _snack(error.message);
    } catch (_) {
      if (!mounted) return;
      _snack(context.tr('Impossible de retirer la photo.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openSheet() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          _AvatarSheet(hasPhoto: widget.user.avatarUrl != null),
    );
    if (!mounted || action == null) return;
    if (action == 'change') await _pick();
    if (action == 'remove') await _remove();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return GestureDetector(
      onTap: _busy ? null : _openSheet,
      child: Stack(
        children: [
          AppAvatar(
            label: widget.user.initials,
            imageUrl: widget.user.avatarUrl,
            size: 62,
            ring: true,
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: palette.accent,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: _busy
                  ? SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.onAccent,
                      ),
                    )
                  : Icon(
                      Icons.photo_camera_outlined,
                      color: palette.onAccent,
                      size: 13,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarSheet extends StatelessWidget {
  const _AvatarSheet({required this.hasPhoto});

  final bool hasPhoto;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('Photo de profil', style: text.headlineSmall),
            const SizedBox(height: 4),
            Text(
              'Ajoutez ou remplacez votre photo.',
              style: text.bodySmall?.copyWith(color: palette.muted),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop('change'),
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: const Text('Changer la photo'),
            ),
            if (hasPhoto) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => Navigator.of(context).pop('remove'),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: palette.danger,
                  size: 18,
                ),
                label: Text(
                  'Retirer la photo',
                  style: TextStyle(color: palette.danger),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: palette.beigeSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: palette.goldDeep, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.labelLarge?.copyWith(fontSize: 13)),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: text.bodySmall?.copyWith(
                    color: palette.muted,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
