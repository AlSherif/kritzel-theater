// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/piper_config.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/text_pieces.dart';

void main() {
  final config = PiperConfig.parse('''
{
  "audio": {"sample_rate": 22050},
  "inference": {"noise_scale": 0.5, "length_scale": 1.0, "noise_w": 0.333},
  "phoneme_id_map": {"_": [0], "^": [1], "\$": [2], " ": [3], "a": [4],
    "ɪ": [5], "aɪ": [6], "c": [7], "\\u0327": [8], "ˈ": [9], ".": [10]},
  "vowel_clusters": [["a", "ɪ"]]
}''');

  test('reads the inference settings', () {
    expect(config.sampleRate, 22050);
    expect(config.noiseScale, 0.5);
    expect(config.noiseW, 0.333);
  });

  test('ids: BOS, a pad after each phoneme, vowel clusters, decomposed ç, EOS',
      () {
    expect(phonemeIds('ˈaɪ ç.', config),
        [1, 0, 9, 0, 6, 0, 3, 0, 7, 0, 8, 0, 10, 0, 2]);
  });

  test('unknown phonemes are left out', () {
    expect(phonemeIds('aχ', config), [1, 0, 4, 0, 2]);
  });

  test('one sentence at a time', () {
    expect(phonemeSentences('a! b? c'), ['a!', 'b?', 'c']);
  });

  test('pieces: words, pauses, hyphens split, apostrophes kept', () {
    expect(textPieces('„Hallo“, Zickzack-Zebra… I’m here!'), const [
      WordPiece('Hallo'),
      PausePiece(','),
      WordPiece('Zickzack'),
      WordPiece('Zebra'),
      PausePiece('.'),
      WordPiece("I'm"),
      WordPiece('here'),
      PausePiece('!'),
    ]);
    expect(
        joinPhonemes(const [
          (WordPiece('a'), 'x'),
          (PausePiece(','), ''),
          (WordPiece('b'), ''),
          (WordPiece('c'), 'y'),
        ]),
        'x, y');
  });
}
