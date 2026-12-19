// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/english_g2p.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/english_text.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/text_pieces.dart';

/// A northlight stand-in: every word decodes to [output] (target ids), then EOS.
class FakeSeq2Seq implements Seq2SeqModel {
  FakeSeq2Seq(this.output);

  final List<int> output;
  final encoded = <List<int>>[];

  @override
  Future<void> encode(List<int> sourceIds) async => encoded.add(sourceIds);

  @override
  Future<List<double>> next(List<int> prefix) async {
    final step = prefix.length - 1;
    final id = step < output.length ? output[step] : 2; // EOS
    return [for (var i = 0; i < 12; i++) i == id ? 1.0 : 0.0];
  }
}

const _target = {4: 'n', 5: 'ˈ', 6: 'eɪ', 7: 'm'};

void main() {
  final reference = jsonDecode(
      File('test/fixtures/voices/reference_phonemes.json')
          .readAsStringSync()) as Map<String, Object?>;
  final english = reference['en'] as Map<String, Object?>;
  final dict = parseCmuDict(
      File('test/fixtures/voices/cmudict_excerpt.dict').readAsStringSync());

  EnglishG2p g2p(FakeSeq2Seq model) => EnglishG2p(
      dict,
      model,
      {
        '<en>': 3,
        for (final (i, c) in 'abcdefghijklmnopqrstuvwxyz'.split('').indexed)
          c: 10 + i
      },
      _target);

  test('dictionary words match the evaluation\'s reference phonemes', () async {
    final lines = (english['lines'] as List<Object?>).cast<String>();
    final want = (english['linePhonemes'] as List<Object?>).cast<String>();
    for (final (i, line) in lines.indexed) {
      final model = FakeSeq2Seq([4, 5, 6, 7]);
      final got =
          await englishPhonemes(g2p(model), textPieces(normalizeEnglish(line)));
      final gotTokens = got.split(' ');
      final wantTokens = want[i].split(' ');
      expect(gotTokens, hasLength(wantTokens.length), reason: line);
      final words = [
        for (final piece in textPieces(normalizeEnglish(line)))
          if (piece is WordPiece) piece.word
      ];
      for (final (j, word) in words.indexed) {
        if (dict.containsKey(word.toLowerCase())) {
          expect(gotTokens[j], wantTokens[j], reason: '$word in "$line"');
        } else {
          // The invented name went through the model: kept, never dropped.
          expect(gotTokens[j].replaceAll(RegExp(r'[,.!?]'), ''), 'nˈeɪm',
              reason: word);
        }
      }
      expect(model.encoded, hasLength(1), reason: 'one name per line');
    }
  });

  test('a word both read as nothing is spelled letter by letter', () async {
    final model = FakeSeq2Seq(const []); // EOS at once
    expect(await g2p(model).word('Zyx'), 'zˈiː wˈaɪ ˈɛks');
  });

  test('unknown characters are sent as byte tokens, never dropped', () async {
    final model = FakeSeq2Seq([4]);
    final source = {'<en>': 3, 'a': 10, '<byte_c3>': 40, '<byte_a9>': 41};
    await EnglishG2p(const {}, model, source, _target).word('aé');
    expect(model.encoded.single, [3, 10, 40, 41, 2]);
  });

  group('ARPAbet to the voice\'s IPA', () {
    test('stress before the vowel, unstressed AH and IY', () {
      expect(arpabetToIpa(['B', 'AH1', 'T', 'ER0']), 'bˈʌɾɚ');
      expect(arpabetToIpa(['HH', 'AE1', 'P', 'IY0']), 'hˈæpi');
      expect(arpabetToIpa(['AH0', 'B', 'AW1', 'T']), 'əbˈaʊt');
    });

    test('function words lose their stress', () {
      // Unstressed, AH is a schwa.
      expect(arpabetToIpa(['DH', 'AH1'], unstressed: true), 'ðə');
    });
  });

  group('northlight to the voice\'s conventions', () {
    test('affricates, r, long vowels, r-colored schwa, flap', () {
      expect(northlightToEspeak('ʧɑr'), 'tʃɑːɹ');
      expect(northlightToEspeak('bˈʌtər'), 'bˈʌɾɚ');
      expect(northlightToEspeak('ˈbɔɪ'), 'ˈbɔɪ');
      expect(northlightToEspeak('θrˈu'), 'θɹˈuː');
      expect(northlightToEspeak('sˈi'), 'sˈiː');
      expect(northlightToEspeak('hˈæpi'), 'hˈæpi');
    });

    test('an unstressed function word drops its marks', () {
      expect(northlightToEspeak('ˈðə', unstressed: true), 'ðə');
    });
  });

  test('numbers, ordinals and times become words', () {
    expect(normalizeEnglish('3 bears'), 'three bears');
    expect(normalizeEnglish('the 2nd day'), 'the second day');
    expect(normalizeEnglish('at 7:05'), 'at seven oh five');
    expect(normalizeEnglish('1234'), 'one thousand two hundred thirty four');
    expect(normalizeEnglish('123456'), 'one two three four five six');
  });

  test('abbreviations only at the start of a word', () {
    expect(normalizeEnglish('Hi, Thomas.'), 'Hi, Thomas.');
    expect(normalizeEnglish('Mr. Fox met Dr. Owl, e.g. at 5 & 6.'),
        'mister Fox met doctor Owl, for example at five and six.');
  });
}
