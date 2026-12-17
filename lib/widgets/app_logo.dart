import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.showTagline = false, this.dark = false});

  final bool showTagline;

  /// True when the logo sits on a dark surface (white mark + white wordmark).
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final foreground = dark ? Colors.white : palette.ink;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: 'Lamsa',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/brand/lamsa-symbol-colour-138.png',
            height: 36,
            fit: BoxFit.contain,
          ),
          const SizedBox(width: 9),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Lamsa',
                style: GoogleFonts.playfairDisplay(
                  color: foreground,
                  fontSize: 25,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.6,
                  height: 1,
                ),
              ),
              if (showTagline)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    'SALON & BEAUTÉ',
                    style: TextStyle(
                      color: dark ? Colors.white60 : palette.muted,
                      fontSize: 7.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2.2,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
