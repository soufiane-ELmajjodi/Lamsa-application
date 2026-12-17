/// Two-letter monogram, ignoring parenthesised suffixes.
String initialsOf(String value) {
  final words = value
      .replaceAll(RegExp(r'\([^)]*\)'), ' ')
      .trim()
      .split(RegExp(r'\s+'))
      .map((word) => word.replaceAll(RegExp(r'[^\p{L}]', unicode: true), ''))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) return '?';
  final first = words.first[0];
  final last = words.length > 1 ? words.last[0] : '';
  return (first + last).toUpperCase();
}
