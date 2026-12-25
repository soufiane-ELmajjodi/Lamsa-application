import 'package:flutter/material.dart';

import 'salon.dart';

class Booking {
  const Booking({
    required this.id,
    required this.salon,
    required this.service,
    required this.professional,
    required this.dateTime,
    required this.status,
    this.originalPrice,
    this.discountAmount = 0,
  });

  final String id;
  final Salon salon;
  final Service service;
  final Professional? professional;
  final DateTime dateTime;
  final BookingStatus status;

  /// Price before the promotion, when a promotion was applied.
  final double? originalPrice;

  /// Amount saved thanks to the promotion applied to this booking.
  final double discountAmount;

  /// Final price paid by the client (service.price already carries the total).
  double get price => service.price;

  bool get hasDiscount => discountAmount > 0;
}

enum BookingStatus {
  pending('En attente', 'Le salon doit confirmer votre créneau.'),
  confirmed('Confirmée', 'Votre réservation est confirmée.'),
  completed('Terminée', 'Prestation réalisée.'),
  cancelled('Annulée', 'Réservation annulée.');

  const BookingStatus(this.label, this.description);

  final String label;
  final String description;
}

class BookingDraft {
  BookingDraft({required this.salon});

  final Salon salon;
  Service? service;
  Professional? professional;
  DateTime? date;
  TimeOfDay? time;

  /// Exact instant picked from the API availability list (ISO-8601 UTC).
  String? startAtIso;
}

/// One bookable slot returned by `GET /availability`.
class AvailabilitySlot {
  const AvailabilitySlot({required this.startAtIso, required this.label});

  /// ISO-8601 UTC instant sent back when creating the booking.
  final String startAtIso;

  /// Salon-local label, e.g. "09:30".
  final String label;

  TimeOfDay get time {
    final parts = label.split(':');
    if (parts.length != 2) return const TimeOfDay(hour: 9, minute: 0);
    return TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 9,
      minute: int.tryParse(parts[1]) ?? 0,
    );
  }
}
