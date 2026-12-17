/// One entry of the unified notification center.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.isRead,
    this.referenceId,
    this.readAt,
    this.data = const {},
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final String? referenceId;
  final Map<String, dynamic> data;
  final bool isRead;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isBooking => type.startsWith('booking_');

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    final data = rawData is Map
        ? rawData.map((key, value) => MapEntry('$key', value))
        : const <String, dynamic>{};
    return AppNotification(
      id: json['id'] as String? ?? '',
      type: json['type'] as String? ?? '',
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      referenceId: json['referenceId'] as String?,
      data: data,
      isRead: json['isRead'] == true,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      readAt: DateTime.tryParse(json['readAt'] as String? ?? '')?.toLocal(),
    );
  }

  AppNotification copyWith({bool? isRead, DateTime? readAt}) {
    return AppNotification(
      id: id,
      type: type,
      title: title,
      body: body,
      referenceId: referenceId,
      data: data,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
      readAt: readAt ?? this.readAt,
    );
  }
}

abstract final class NotificationTypes {
  static const message = 'message';
  static const bookingCreated = 'booking_created';
  static const bookingConfirmed = 'booking_confirmed';
  static const bookingRefused = 'booking_refused';
  static const bookingModified = 'booking_modified';
  static const review = 'review';
  static const subscription = 'subscription';
  static const subscriptionActive = 'subscription_active';
}
