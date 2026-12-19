// SPDX-License-Identifier: AGPL-3.0-or-later

/// German text normalization before the phonemizer: what a speaker reads aloud differently from
/// the letters (numbers, ordinals, clock times, symbols, common abbreviations). After the
/// publisher's `tinyvoca/normalize_de.py` (apptor-tiny-tts, Apache-2.0), reduced to what kids'
/// stories need; numbers are spelled here (0–9999, larger ones digit by digit) instead of by
/// num2words.
String normalizeGerman(String text) {
  var out = text;
  for (final MapEntry(:key, :value) in _abbreviations.entries) {
    out = out.replaceAll(_abbreviation(key), value);
  }
  out = out.replaceAllMapped(RegExp(r'\b(\d{1,2}):(\d{2})(\s*Uhr)?\b'), (m) {
    final hours = int.parse(m[1]!);
    final minutes = int.parse(m[2]!);
    final hour = hours == 1 ? 'ein' : germanNumber(hours);
    return minutes == 0 ? '$hour Uhr' : '$hour Uhr ${germanNumber(minutes)}';
  });
  out = out.replaceAllMapped(RegExp(r'(\d+),(\d+)'), (m) {
    final digits = m[2]!.split('').map((d) => germanNumber(int.parse(d)));
    return '${_cardinal(m[1]!)} Komma ${digits.join(' ')}';
  });
  // Ordinals: "am 3. Mai", "der 2. Platz".
  out = out.replaceAllMapped(
      RegExp(r'\b((?:[Aa]m|[Ii]m|[Zz]um|[Vv]om|[Bb]eim|[Dd]er|[Dd]ie|[Dd]as|'
          r'[Dd]en|[Dd]em|[Dd]es) )?(\d{1,4})\. (?=([A-Za-zÄÖÜäöüß]+))'), (m) {
    final prefix = m[1];
    final next = m[3]!;
    if (prefix == null && !_months.contains(next)) return m[0]!;
    var word = germanOrdinal(int.parse(m[2]!));
    final dative = prefix?.trim().toLowerCase();
    if (dative != null &&
        const {'am', 'im', 'zum', 'vom', 'beim', 'den', 'dem', 'des'}
            .contains(dative)) {
      word += 'n';
    }
    return '${prefix ?? ''}$word ';
  });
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
    // Long numbers, codes: digit by digit, so nothing is left out.
    return digits.split('').map((d) => germanNumber(int.parse(d))).join(' ');
  }
  if (value >= 1100 && value <= 1999) return germanYear(value);
  return germanNumber(value);
}

/// A number 0–9999 in words ("einundzwanzig", "hundertzwei", "zweitausend").
String germanNumber(int n) {
  if (n < 0 || n > 9999) throw RangeError.range(n, 0, 9999);
  if (n == 0) return 'null';
  if (n == 1) return 'eins';
  return _under10000(n);
}

/// A year 1100–1999 ("neunzehnhundertneunzig").
String germanYear(int n) {
  final rest = n % 100;
  return '${_under100(n ~/ 100)}hundert${rest == 0 ? '' : rest == 1 ? 'eins' : _under100(rest)}';
}

/// The ordinal 1–9999 ("erste", "dritte", "zwanzigste").
String germanOrdinal(int n) {
  final last = n % 100;
  final irregular = {1: 'erste', 3: 'dritte', 7: 'siebte', 8: 'achte'};
  if (n < 20 && irregular.containsKey(n)) return irregular[n]!;
  if (n >= 100 && last > 0 && last < 20 && irregular.containsKey(last)) {
    return '${_under10000(n - last)}${irregular[last]}';
  }
  final base = germanNumber(n);
  return last > 0 && last < 20 ? '${base}te' : '${base}ste';
}

String _under10000(int n) {
  final thousands = n ~/ 1000;
  final hundreds = (n % 1000) ~/ 100;
  final rest = n % 100;
  final out = StringBuffer();
  if (thousands > 0) {
    out.write(thousands == 1 ? 'tausend' : '${_under100(thousands)}tausend');
  }
  if (hundreds > 0) {
    out.write(hundreds == 1 ? 'hundert' : '${_under100(hundreds)}hundert');
  }
  if (rest > 0) out.write(rest == 1 ? 'eins' : _under100(rest));
  return out.toString();
}

String _under100(int n) {
  const ones = [
    '', 'ein', 'zwei', 'drei', 'vier', 'fünf', 'sechs', 'sieben', 'acht',
    'neun', //
    'zehn', 'elf', 'zwölf', 'dreizehn', 'vierzehn', 'fünfzehn', 'sechzehn',
    'siebzehn', 'achtzehn', 'neunzehn',
  ];
  const tens = [
    '',
    '',
    'zwanzig',
    'dreißig',
    'vierzig',
    'fünfzig',
    'sechzig',
    'siebzig',
    'achtzig',
    'neunzig',
  ];
  if (n < 20) return ones[n];
  final unit = n % 10;
  return unit == 0 ? tens[n ~/ 10] : '${ones[unit]}und${tens[n ~/ 10]}';
}

const _months = {
  'Januar', 'Februar', 'März', 'April', 'Mai', 'Juni', 'Juli', 'August', //
  'September', 'Oktober', 'November', 'Dezember',
};

/// Abbreviations and symbols, longest first where one contains another.
/// [key] as a pattern: an abbreviation that starts with a letter only at the start of a word
/// ("Jessica." keeps its "ca.", "Uhr." its "Hr."); symbols anywhere.
Pattern _abbreviation(String key) => RegExp(
    key.startsWith(RegExp(r'\p{L}', unicode: true))
        ? '(?<![\\p{L}\\p{N}])${RegExp.escape(key)}'
        : RegExp.escape(key),
    unicode: true);

const _abbreviations = {
  'z. B.': 'zum Beispiel',
  'z.B.': 'zum Beispiel',
  'd. h.': 'das heißt',
  'd.h.': 'das heißt',
  'u. a.': 'unter anderem',
  'u.a.': 'unter anderem',
  'usw.': 'und so weiter',
  'bzw.': 'beziehungsweise',
  'ca.': 'circa',
  'evtl.': 'eventuell',
  'Nr.': 'Nummer',
  'Dr.': 'Doktor',
  'Prof.': 'Professor',
  'Hr.': 'Herr',
  'Fr.': 'Frau',
  'St.': 'Sankt',
  'etc.': 'et cetera',
  'km/h': ' Kilometer pro Stunde',
  '€': ' Euro',
  '%': ' Prozent',
  '&': ' und ',
  '+': ' plus ',
  '=': ' gleich ',
};
