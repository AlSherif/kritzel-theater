// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/german_g2p.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/german_text.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/text_pieces.dart';

const _units = ['f', 'ʊˈ', 'ŋ', 'k', 'ə', 'l', 's', 't', 'ɜ', 'n'];
const _config = ApptorConfig(
  chars: {'<pad>': 0, '<unk>': 1, 'F': 2, 'u': 3, 'n': 4, 'k': 5},
  units: _units,
  maxLength: 40,
);

/// A model that reads every word as [read] (unit indexes), with blanks and repeats between, the
/// way CTC frames look.
CtcModel model(List<int> read, {List<List<int>>? calls}) => (ids) async {
      calls?.add(ids);
      final blank = _units.length;
      final frames = <List<double>>[];
      List<double> frame(int best) =>
          [for (var i = 0; i <= blank; i++) i == best ? 0.0 : -9.0];
      for (final unit in read) {
        frames
          ..add(frame(unit))
          ..add(frame(unit))
          ..add(frame(blank));
      }
      return frames;
    };

void main() {
  test('CTC: best unit per frame, repeats merged, blanks left out', () {
    List<double> f(int best) =>
        [for (var i = 0; i < 4; i++) i == best ? 1.0 : 0.0];
    expect(
        ctcDecode([f(0), f(0), f(3), f(1), f(3), f(1), f(2)], ['a', 'b', 'c']),
        ['a', 'b', 'b', 'c']);
  });

  test('a model word: stress mark moves before the vowel', () async {
    final calls = <List<int>>[];
    final g2p = GermanG2p(model([0, 1, 2, 3], calls: calls), _config);
    expect(await g2p.word('Funk'), 'fˈʊŋk');
    expect(calls.single, [2, 3, 4, 5]);
    // Cached: the model reads a word once.
    await g2p.word('Funk');
    expect(calls, hasLength(1));
  });

  test('a word the model reads as nothing is spelled, never dropped', () async {
    final g2p = GermanG2p(model(const []), _config);
    expect(await g2p.word('Xy'), 'ɪksʏpsiːlɔn');
  });

  test('the hand-written exceptions and English words come first', () async {
    final calls = <List<int>>[];
    final g2p = GermanG2p(model(const [0], calls: calls), _config);
    expect(await g2p.word('Sauce'), 'zˈoːsə');
    expect(await g2p.word('SAUCE'), 'zˈoːsə');
    expect(calls, isEmpty);
  });

  test('a line keeps every word and its pauses', () async {
    final g2p = GermanG2p(model([0, 1, 2, 3]), _config);
    final phonemes =
        await germanPhonemes(g2p, textPieces('Funk, Funk! Funk-Funk.'));
    expect(phonemes, 'fˈʊŋk, fˈʊŋk! fˈʊŋk fˈʊŋk.');
  });

  group('German normalization', () {
    test('numbers, years and long numbers', () {
      expect(normalizeGerman('3 Bären'), 'drei Bären');
      expect(normalizeGerman('21 Zwerge'), 'einundzwanzig Zwerge');
      expect(normalizeGerman('1999'), 'neunzehnhundertneunundneunzig');
      expect(normalizeGerman('12345'), 'eins zwei drei vier fünf');
    });

    test('ordinals after an article or before a month', () {
      expect(normalizeGerman('am 3. Mai'), 'am dritten Mai');
      expect(normalizeGerman('der 2. Platz'), 'der zweite Platz');
    });

    test('clock times', () {
      expect(normalizeGerman('um 7:30 Uhr'), 'um sieben Uhr dreißig');
      expect(normalizeGerman('um 1:00'), 'um ein Uhr');
    });

    test('abbreviations only at the start of a word', () {
      expect(normalizeGerman('Das ist Jessica.'), 'Das ist Jessica.');
      expect(normalizeGerman('Es ist drei Uhr.'), 'Es ist drei Uhr.');
      expect(normalizeGerman('Dr. Igel kommt ca. um drei, z.B. heute.'),
          'Doktor Igel kommt circa um drei, zum Beispiel heute.');
    });
  });
}
