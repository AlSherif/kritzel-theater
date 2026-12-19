// SPDX-License-Identifier: AGPL-3.0-or-later

/// English text normalization before the phonemizer: numbers (0–9999; longer ones digit by digit),
/// simple ordinals ("3rd"), clock times, symbols and common abbreviations.
String normalizeEnglish(String text) {
  var out = text;
  for (final MapEntry(:key, :value) in _abbreviations.entries) {
    out = out.replaceAll(_abbreviation(key), value);
  }
  out = out.replaceAllMapped(RegExp(r'\b(\d{1,2}):(\d{2})\b'), (m) {
    final hours = englishNumber(int.parse(m[1]!));
    final minutes = int.parse(m[2]!);
    if (minutes == 0) return "$hours o'clock";
    return minutes < 10
        ? '$hours oh ${englishNumber(minutes)}'
        : '$hours ${englishNumber(minutes)}';
  });
  out = out.replaceAllMapped(RegExp(r'(\d+)\.(\d+)'), (m) {
    final digits = m[2]!.split('').map((d) => englishNumber(int.parse(d)));
    return '${_cardinal(m[1]!)} point ${digits.join(' ')}';
  });
  out = out.replaceAllMapped(RegExp(r'\b(\d{1,4})(st|nd|rd|th)\b'),
      (m) => englishOrdinal(int.parse(m[1]!)));
  out =
      out.replaceAllMapped(RegExp(r'(?<![\w-])-(\d+)'), (m) => 'minus ${m[1]}');
  out = out.replaceAllMapped(RegExp(r'\d+'), (m) => _cardinal(m[0]!));
  return out.replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _cardinal(String digits) {
  final value = int.tryParse(digits);
  if (value == null ||
      digits.length > 4 ||
      (digits.length > 1 && digits.startsWith('0'))) {
    return digits.split('').map((d) => englishNumber(int.parse(d))).join(' ');
  }
  return englishNumber(value);
}

/// A number 0–9999 in words ("twenty-one" as "twenty one", "one hundred two").
String englishNumber(int n) {
  if (n < 0 || n > 9999) throw RangeError.range(n, 0, 9999);
  if (n == 0) return 'zero';
  final parts = <String>[];
  if (n >= 1000) parts.add('${_under100(n ~/ 1000)} thousand');
  if (n % 1000 >= 100) parts.add('${_under100((n % 1000) ~/ 100)} hundred');
  if (n % 100 > 0) parts.add(_under100(n % 100));
  return parts.join(' ');
}

/// The ordinal 1–9999 ("first", "twenty third").
String englishOrdinal(int n) {
  final words = englishNumber(n).split(' ');
  final last = words.removeLast();
  final ordinal = _ordinals[last] ??
      (last.endsWith('y')
          ? '${last.substring(0, last.length - 1)}ieth'
          : '${last}th');
  return [...words, ordinal].join(' ');
}

const _ordinals = {
  'one': 'first', 'two': 'second', 'three': 'third', 'five': 'fifth', //
  'eight': 'eighth', 'nine': 'ninth', 'twelve': 'twelfth',
};

String _under100(int n) {
  const ones = [
    '', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight',
    'nine', //
    'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen',
    'seventeen', 'eighteen', 'nineteen',
  ];
  const tens = [
    '',
    '',
    'twenty',
    'thirty',
    'forty',
    'fifty',
    'sixty',
    'seventy',
    'eighty',
    'ninety',
  ];
  if (n < 20) return ones[n];
  final unit = n % 10;
  return unit == 0 ? tens[n ~/ 10] : '${tens[n ~/ 10]} ${ones[unit]}';
}

/// [key] as a pattern: an abbreviation that starts with a letter only at the start of a word
/// ("Jessica." keeps its "ca.", "Uhr." its "Hr."); symbols anywhere.
Pattern _abbreviation(String key) => RegExp(
    key.startsWith(RegExp(r'\p{L}', unicode: true))
        ? '(?<![\\p{L}\\p{N}])${RegExp.escape(key)}'
        : RegExp.escape(key),
    unicode: true);

const _abbreviations = {
  'Mr.': 'mister',
  'Mrs.': 'missus',
  'Ms.': 'miz',
  'Dr.': 'doctor',
  'St.': 'saint',
  'e.g.': 'for example',
  'i.e.': 'that is',
  'etc.': 'et cetera',
  '%': ' percent',
  '&': ' and ',
  r'$': ' dollars ',
  '€': ' euros ',
  '+': ' plus ',
  '=': ' equals ',
};
