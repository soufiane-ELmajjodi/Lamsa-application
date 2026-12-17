import 'package:flutter/material.dart';

import '../l10n/app_locale.dart';
import 'initials.dart';

abstract final class Formatters {
  static const _daysFr = [
    'Lun.',
    'Mar.',
    'Mer.',
    'Jeu.',
    'Ven.',
    'Sam.',
    'Dim.',
  ];
  static const _daysEn = [
    'Mon.',
    'Tue.',
    'Wed.',
    'Thu.',
    'Fri.',
    'Sat.',
    'Sun.',
  ];
  static const _daysAr = [
    'اثنين',
    'ثلاثاء',
    'أربعاء',
    'خميس',
    'جمعة',
    'سبت',
    'أحد',
  ];

  static const _monthsFr = [
    'janv.',
    'févr.',
    'mars',
    'avr.',
    'mai',
    'juin',
    'juil.',
    'août',
    'sept.',
    'oct.',
    'nov.',
    'déc.',
  ];
  static const _monthsEn = [
    'Jan.',
    'Feb.',
    'Mar.',
    'Apr.',
    'May',
    'Jun.',
    'Jul.',
    'Aug.',
    'Sep.',
    'Oct.',
    'Nov.',
    'Dec.',
  ];
  static const _monthsAr = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'ماي',
    'يونيو',
    'يوليوز',
    'غشت',
    'شتنبر',
    'أكتوبر',
    'نونبر',
    'دجنبر',
  ];

  static List<String> get _days => switch (localeController.languageCode) {
    'en' => _daysEn,
    'ar' => _daysAr,
    _ => _daysFr,
  };

  static List<String> get _months => switch (localeController.languageCode) {
    'en' => _monthsEn,
    'ar' => _monthsAr,
    _ => _monthsFr,
  };

  static String price(double value) {
    final whole = value.roundToDouble();
    final text = whole == value
        ? whole.toStringAsFixed(0)
        : value.toStringAsFixed(0);
    return localeController.isArabic ? '$text درهم' : '$text DH';
  }

  static String duration(int minutes) {
    final unit = localeController.isArabic ? 'دقيقة' : 'min';
    if (minutes < 60) return '$minutes $unit';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '${h}h' : '${h}h${m.toString().padLeft(2, '0')}';
  }

  static String shortDate(DateTime d) =>
      '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

  static String monthShort(DateTime d) => _months[d.month - 1];

  static String weekdayShort(DateTime d) => _days[d.weekday - 1];

  static String monthYear(DateTime d) => '${_months[d.month - 1]} ${d.year}';

  static String fullDate(DateTime d) =>
      '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';

  static String time(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// Two-letter monogram, ignoring parenthesised suffixes.
  static String initials(String value) => initialsOf(value);
}
