import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';
import '../pages/subscription_page.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';

/// Explain a locked PRO/BUSINESS feature and offer the upgrade path.
Future<void> showUpgradeForError(
  BuildContext context,
  ApiException error, {
  VoidCallback? onUpgraded,
}) async {
  if (error.code != 'PLAN_UPGRADE_REQUIRED' &&
      error.code != 'SUBSCRIPTION_INACTIVE' &&
      error.code != 'SUBSCRIPTION_REQUIRED') {
    return;
  }
  final details = error.details ?? const <String, dynamic>{};
  final required = details['requiredPlan'];
  final planName = required is Map ? required['name'] as String? : null;
  final featureLabel = details['featureLabel'] as String?;
  if (!context.mounted) return;
  final open = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        planName == null ? 'Offre requise' : 'Offre $planName requise',
      ),
      content: Text(
        featureLabel != null
            ? '« $featureLabel » n’est pas incluse dans votre formule actuelle. '
                  'Passez à l’offre ${planName ?? 'supérieure'} pour la débloquer.'
            : error.message,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Plus tard'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Voir les offres'),
        ),
      ],
    ),
  );
  if (open == true && context.mounted) {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const SubscriptionPage()));
    onUpgraded?.call();
  }
}

/// A compact lock card used when a feature is above the current plan.
class LockedFeatureCard extends StatelessWidget {
  const LockedFeatureCard({
    super.key,
    required this.title,
    required this.requiredPlan,
    this.description,
    this.icon = Icons.lock_outline_rounded,
    this.onUpgrade,
  });

  final String title;
  final String? description;
  final String requiredPlan;
  final IconData icon;
  final VoidCallback? onUpgrade;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: palette.goldDeep.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: palette.goldDeep, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: TextStyle(
                          color: palette.ink,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: palette.goldDeep.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        requiredPlan.toUpperCase(),
                        style: TextStyle(
                          color: palette.goldDeep,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                if (description != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    description!,
                    style: TextStyle(color: palette.muted, fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
          TextButton(
            onPressed:
                onUpgrade ??
                () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SubscriptionPage(),
                  ),
                ),
            child: Text(context.tr('Débloquer')),
          ),
        ],
      ),
    );
  }
}
