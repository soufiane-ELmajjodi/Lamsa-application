import 'package:flutter/material.dart' hide Text;

import '../l10n/app_locale.dart';
import '../l10n/app_text.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import '../widgets/city_picker.dart';
import '../widgets/section_header.dart';
import 'auth/login_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([
            appState,
            themeController,
            localeController,
          ]),
          builder: (context, _) {
            final user = appState.user;
            return ListView(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
              children: [
                const SectionHeader(
                  eyebrow: 'APPARENCE',
                  title: 'Choisissez votre ambiance',
                  subtitle: 'Lamsa s’adapte à votre environnement.',
                ),
                const SizedBox(height: 12),
                _ThemeChoice(
                  icon: Icons.brightness_auto_rounded,
                  label: 'Automatique',
                  selected: themeController.mode == ThemeMode.system,
                  onTap: () => themeController.setMode(ThemeMode.system),
                ),
                _ThemeChoice(
                  icon: Icons.light_mode_rounded,
                  label: 'Clair',
                  selected: themeController.mode == ThemeMode.light,
                  onTap: () => themeController.setMode(ThemeMode.light),
                ),
                _ThemeChoice(
                  icon: Icons.dark_mode_rounded,
                  label: 'Sombre',
                  selected: themeController.mode == ThemeMode.dark,
                  onTap: () => themeController.setMode(ThemeMode.dark),
                ),
                const SizedBox(height: 24),
                const SectionHeader(
                  eyebrow: 'LANGUE',
                  title: 'Langue de l’application',
                  subtitle: 'Choisissez la langue de l’interface.',
                ),
                const SizedBox(height: 12),
                for (final language in LocaleController.languages)
                  _ThemeChoice(
                    icon: Icons.translate_rounded,
                    label: language.label,
                    selected: localeController.languageCode == language.code,
                    onTap: () => localeController.setLanguage(language.code),
                  ),
                const SizedBox(height: 24),
                const SectionHeader(
                  eyebrow: 'LOCALISATION',
                  title: 'Votre ville',
                  subtitle: 'Les salons affichés dépendent de votre ville.',
                ),
                const SizedBox(height: 12),
                _SettingTile(
                  icon: Icons.location_on_outlined,
                  title: 'Ville favorite',
                  value: appState.selectedCity ?? 'Toutes les villes',
                  onTap: () async {
                    final picked = await showCityPicker(
                      context,
                      state: appState,
                    );
                    if (picked != null) appState.selectCity(picked);
                  },
                ),
                const SizedBox(height: 24),
                const SectionHeader(eyebrow: 'COMPTE', title: 'Votre compte'),
                const SizedBox(height: 12),
                if (user == null)
                  _SettingTile(
                    icon: Icons.login_rounded,
                    title: 'Se connecter',
                    value: 'Retrouvez vos réservations et favoris',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const LoginPage()),
                    ),
                  )
                else ...[
                  _SettingTile(
                    icon: Icons.person_outline_rounded,
                    title: user.name,
                    value: user.email.isNotEmpty
                        ? user.email
                        : (user.phone ?? ''),
                    onTap: null,
                  ),
                  _SettingTile(
                    icon: Icons.logout_rounded,
                    title: 'Se déconnecter',
                    value: 'Fermer la session sur cet appareil',
                    onTap: () => _confirmLogout(context),
                  ),
                ],
                const SizedBox(height: 24),
                const SectionHeader(eyebrow: 'À PROPOS', title: 'Lamsa'),
                const SizedBox(height: 12),
                _SettingTile(
                  icon: Icons.info_outline_rounded,
                  title: 'Version',
                  value: '1.0.0 · L’excellence beauté au Maroc',
                  onTap: null,
                ),
                const SizedBox(height: 26),
                Center(
                  child: Text(
                    'Fait avec soin pour les salons et leurs clients.',
                    style: text.bodySmall?.copyWith(
                      color: palette.muted,
                      fontSize: 10.5,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text('Vous devrez vous reconnecter pour réserver.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await appState.signOut();
    if (!context.mounted) return;
    Navigator.of(context).maybePop();
  }
}

class _ThemeChoice extends StatelessWidget {
  const _ThemeChoice({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? palette.beigeSoft : palette.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              border: Border.all(
                color: selected ? palette.gold : palette.border,
                width: selected ? 1.4 : 1,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: selected ? palette.goldDeep : palette.muted,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: palette.ink,
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ),
                if (selected)
                  Icon(
                    Icons.check_circle_rounded,
                    color: palette.goldDeep,
                    size: 20,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              border: Border.all(color: palette.border),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(icon, color: palette.goldDeep, size: 20),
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
                        value,
                        style: text.bodySmall?.copyWith(
                          color: palette.muted,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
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
    );
  }
}
