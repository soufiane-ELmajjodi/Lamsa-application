import 'package:flutter/material.dart';

/// Breakpoints and width constraints shared by every screen.
///
/// The app is phone-first, but it also ships on tablets and web: above [wide]
/// the layouts switch to wide variants, above [rail] the bottom bar becomes a
/// navigation rail, and page content never grows past [contentMax].
abstract final class AppLayout {
  /// Wide layout (side-by-side cards, roomier paddings).
  static const double wide = 820;

  /// Navigation rail instead of the bottom navigation bar.
  static const double rail = 1000;

  /// Maximum width for page content on large screens.
  static const double contentMax = 1120;

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= wide;

  static bool useRail(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= rail;
}

/// Centres page content and caps its width on large screens, so lines never
/// stretch across a desktop window.
class ContentWidth extends StatelessWidget {
  const ContentWidth({
    super.key,
    required this.child,
    this.max = AppLayout.contentMax,
  });

  final Widget child;
  final double max;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: max),
        child: child,
      ),
    );
  }
}
