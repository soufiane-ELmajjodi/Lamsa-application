import 'package:flutter/material.dart' hide Text;

import '../l10n/app_text.dart';

/// A back arrow that only appears when the page was pushed onto the stack.
///
/// Main tabs (Accueil, Recherche, Favoris, Réservations, Profil) share the
/// same widgets as their secondary-page versions: inside [MainShell] there is
/// nothing to pop, so the button stays hidden; opened from the profile or a
/// notification, it returns to the previous screen.
class PageBackButton extends StatelessWidget {
  const PageBackButton({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (!Navigator.of(context).canPop()) return const SizedBox.shrink();
    return IconButton(
      tooltip: context.tr('Retour'),
      onPressed: () => Navigator.of(context).maybePop(),
      icon: Icon(Icons.arrow_back_rounded, color: color),
    );
  }
}
