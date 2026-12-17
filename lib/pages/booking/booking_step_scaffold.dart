import 'package:flutter/material.dart' hide Text;

import '../../l10n/app_text.dart';

import '../../theme/app_layout.dart';
import '../../theme/app_theme.dart';
import '../../widgets/liquid_glass.dart';

class BookingStepScaffold extends StatelessWidget {
  const BookingStepScaffold({
    super.key,
    required this.step,
    required this.title,
    required this.subtitle,
    required this.child,
    required this.buttonLabel,
    this.onContinue,
    this.continueEnabled = true,
  });

  static const totalSteps = 4;

  final int step;
  final String title;
  final String subtitle;
  final Widget child;
  final String buttonLabel;
  final VoidCallback? onContinue;
  final bool continueEnabled;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ContentWidth(
          max: 820,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: LiquidGlass(
                  radius: 24,
                  blur: 20,
                  glow: 0.4,
                  frost: 0.16,
                  padding: const EdgeInsets.fromLTRB(6, 6, 16, 10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: const Icon(Icons.arrow_back_rounded),
                            tooltip: context.tr('Retour'),
                          ),
                          const Spacer(),
                          Text(
                            'ÉTAPE $step SUR $totalSteps',
                            style: text.labelSmall?.copyWith(
                              color: palette.goldDeep,
                              letterSpacing: 1.6,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: 10,
                          end: 4,
                        ),
                        child: Row(
                          children: [
                            for (var index = 1; index <= totalSteps; index++)
                              Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: index == totalSteps ? 0 : 6,
                                  ),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 280),
                                    curve: Curves.easeOutCubic,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: index <= step
                                          ? (index == step
                                                ? palette.accent
                                                : palette.beige)
                                          : palette.border,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
                  children: [
                    Text(
                      title,
                      style: text.headlineMedium?.copyWith(fontSize: 30),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: text.bodyMedium?.copyWith(
                        color: palette.muted,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 24),
                    child,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: LiquidGlass(
                radius: 22,
                blur: 20,
                glow: 0.35,
                frost: 0.24,
                padding: const EdgeInsets.all(8),
                child: FilledButton(
                  onPressed: continueEnabled ? onContinue : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.action,
                    foregroundColor: palette.onAction,
                    disabledBackgroundColor: palette.border,
                    disabledForegroundColor: palette.muted,
                  ),
                  child: Text(buttonLabel),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
