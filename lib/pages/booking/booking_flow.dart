import 'package:flutter/material.dart';

import '../../l10n/app_text.dart' show TranslateContext;
import '../../models/booking.dart';
import '../../models/salon.dart';
import '../../models/user.dart';
import '../../state/app_state.dart';
import '../auth/login_page.dart';
import 'booking_service_page.dart';

Future<void> startBookingFlow(
  BuildContext context,
  Salon salon, {
  Service? service,
}) async {
  if (appState.user == null) {
    final loggedIn = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const LoginPage()));
    if (loggedIn != true) return;
  }
  if (!context.mounted) return;

  // Providers receive bookings, they never place them. This also catches a
  // visitor who opened the login sheet and signed in with a pro account.
  final user = appState.user;
  if (user != null && user.role != UserRole.client) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(context.tr('Seuls les clients peuvent réserver.')),
        ),
      );
    return;
  }

  // The list endpoint only carries a preview; the flow needs every service and
  // the salon's staff before it can build a booking.
  final fullSalon = await _withLoader(
    context,
    appState.ensureSalonDetail(salon.id),
  );
  if (!context.mounted) return;

  final draft = BookingDraft(salon: fullSalon ?? salon)..service = service;
  await Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => BookingServicePage(draft: draft)));
}

Future<T?> _withLoader<T>(BuildContext context, Future<T?> future) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  try {
    return await future;
  } finally {
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  }
}
