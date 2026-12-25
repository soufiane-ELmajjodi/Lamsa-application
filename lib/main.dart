import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'l10n/app_locale.dart';
import 'pages/auth/auth_gate.dart';
import 'state/app_state.dart';
import 'state/navigation.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';
import 'widgets/app_background.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Paint the first frame immediately. Awaiting plugins before runApp would
  // leave the native (white) launch screen up if any platform channel stalls.
  runApp(const LamsaApp());
  await themeController.load();
  await localeController.load();
  appState.bootstrap();
  appState.ensureSessionRestored();
}

class LamsaApp extends StatelessWidget {
  const LamsaApp({super.key, this.home});

  /// Overridable for tests; production passes the splash screen.
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([themeController, localeController]),
      builder: (context, _) {
        return MaterialApp(
          title: 'Lamsa',
          navigatorKey: appNavigatorKey,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightFor(themeController.gender),
          darkTheme: AppTheme.darkFor(themeController.gender),
          themeMode: themeController.mode,
          locale: localeController.locale,
          supportedLocales: LocaleController.supportedLocales,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: home ?? const AuthGate(),
          builder: (context, child) {
            return MediaQuery.withClampedTextScaling(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.35,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const AppBackground(),
                  child ?? const SizedBox.shrink(),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
