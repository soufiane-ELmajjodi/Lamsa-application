import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../services/social_auth_service.dart';
import '../theme/app_theme.dart';

/// "Continuer avec Google / Apple" buttons + « ou » divider, shared by the
/// Login and Register pages. Pass a null [onPressed] to disable both buttons
/// while another request is running.
class SocialAuthSection extends StatelessWidget {
  const SocialAuthSection({
    super.key,
    required this.title,
    required this.busy,
    this.onPressed,
  });

  final String title;
  final SocialProvider? busy;
  final ValueChanged<SocialProvider>? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final disabled = onPressed == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: TextStyle(
            color: palette.ink,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        _SocialButton(
          key: const ValueKey('social-google'),
          label: 'Continuer avec Google',
          background: Colors.white,
          foreground: const Color(0xFF1F1F1F),
          border: const Color(0xFFDADCE0),
          icon: Image.asset(
            'assets/images/google_g_logo.png',
            width: 20,
            height: 20,
            filterQuality: FilterQuality.medium,
          ),
          loading: busy == SocialProvider.google,
          onTap: disabled ? null : () => onPressed!(SocialProvider.google),
        ),
        const SizedBox(height: 10),
        _SocialButton(
          key: const ValueKey('social-apple'),
          label: 'Continuer avec Apple',
          background: const Color(0xFF000000),
          foreground: Colors.white,
          border: const Color(0xFF000000),
          icon: const Icon(Icons.apple, size: 21, color: Colors.white),
          loading: busy == SocialProvider.apple,
          onTap: disabled ? null : () => onPressed!(SocialProvider.apple),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: Divider(color: palette.border, height: 1)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'ou',
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(child: Divider(color: palette.border, height: 1)),
          ],
        ),
      ],
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    super.key,
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.border,
    required this.onTap,
    this.loading = false,
  });

  final String label;
  final Widget icon;
  final Color background;
  final Color foreground;
  final Color border;
  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 22,
                  height: 22,
                  child: Center(
                    child: loading
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: foreground,
                            ),
                          )
                        : icon,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
