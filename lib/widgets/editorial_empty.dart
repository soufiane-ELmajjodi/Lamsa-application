import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../theme/app_theme.dart';

/// Tiny accent-line label used above editorial page titles.
class SectionEyebrow extends StatelessWidget {
  const SectionEyebrow(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 2,
          decoration: BoxDecoration(
            color: palette.accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            color: palette.accent,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.3,
          ),
        ),
      ],
    );
  }
}

/// Small surface button used for refresh actions in page headers.
class SoftIconButton extends StatelessWidget {
  const SoftIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              border: Border.all(color: palette.border),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: palette.goldDeep, size: 18),
          ),
        ),
      ),
    );
  }
}

/// Premium empty state: a soft medallion, editorial title and actions.
class EditorialEmpty extends StatelessWidget {
  const EditorialEmpty({
    super.key,
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.message,
    this.primary,
    this.secondary,
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final String message;
  final Widget? primary;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Medallion(icon: icon, palette: palette),
            const SizedBox(height: 24),
            SectionEyebrow(context.tr(eyebrow)),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: text.headlineSmall?.copyWith(
                fontSize: 24,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 310),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(
                  color: palette.muted,
                  height: 1.5,
                ),
              ),
            ),
            if (primary != null || secondary != null) ...[
              const SizedBox(height: 24),
              if (primary != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: SizedBox(width: double.infinity, child: primary),
                ),
              if (secondary != null) ...[
                const SizedBox(height: 8),
                secondary!,
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _Medallion extends StatelessWidget {
  const _Medallion({required this.icon, required this.palette});

  final IconData icon;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 126,
      height: 126,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 126,
            height: 126,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.beigeSoft, palette.surface],
              ),
              border: Border.all(color: palette.border),
            ),
          ),
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.surface,
              boxShadow: [
                BoxShadow(
                  color: palette.shadow,
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: palette.accent, size: 34),
          ),
          Positioned(
            top: 10,
            right: 20,
            child: Icon(
              Icons.auto_awesome_rounded,
              color: palette.accent,
              size: 16,
            ),
          ),
          Positioned(
            bottom: 18,
            left: 16,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: palette.accent,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
