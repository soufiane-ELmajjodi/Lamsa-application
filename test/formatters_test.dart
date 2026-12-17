import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/utils/formatters.dart';

void main() {
  group('Formatters.initials', () {
    test('keeps two letters and ignores the demo suffix', () {
      expect(Formatters.initials('Barber Agdal (démo)'), 'BA');
      expect(Formatters.initials('Studio Lamsa (démo)'), 'SL');
    });

    test('falls back to a single letter for one-word names', () {
      expect(Formatters.initials('Karim (démo)'), 'K');
      expect(Formatters.initials('Sara (démo)'), 'S');
    });

    test('handles accents and blank values', () {
      expect(Formatters.initials('Élodie Naciri'), 'ÉN');
      expect(Formatters.initials('   '), '?');
    });
  });
}
