import 'dart:async';

import 'package:flutter/material.dart' hide Text;

import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../state/navigation.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_logo.dart';
import '../employee_space_page.dart';
import '../main_shell.dart';
import 'auth_landing_page.dart';

/// Root gate: nothing in the app is reachable until a verified account is
/// signed in. While the local session is checked, a branded splash is shown.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<void>? _sessionSubscription;

  @override
  void initState() {
    super.initState();
    appState.ensureSessionRestored();
    _sessionSubscription = apiClient.sessionExpired.listen((_) {
      if (!mounted) return;
      // Unwind any pushed page (salon detail, chat, settings…) so the user
      // actually sees the sign-in screen instead of the stale page.
      appNavigatorKey.currentState?.popUntil((route) => route.isFirst);
      unawaited(appState.signOut());
    });
  }

  @override
  void dispose() {
    _sessionSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        if (!appState.sessionReady) return const _AuthLoading();
        if (appState.user != null) {
          return appState.user!.isEmployee
              ? const EmployeeSpacePage()
              : const MainShell();
        }
        // The video reel is the first page for every logged-out visitor.
        return const AuthLandingPage();
      },
    );
  }
}

class _AuthLoading extends StatelessWidget {
  const _AuthLoading();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      // Always dark: the mark is white while the session is being checked.
      backgroundColor: const Color(0xFF151515),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(showTagline: true, dark: true),
            const SizedBox(height: 28),
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 1.5,
                color: palette.gold.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
