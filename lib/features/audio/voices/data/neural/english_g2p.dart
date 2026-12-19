// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'text_pieces.dart';

/// The northlight G2P model (encoder + decoder) as the English phonemizer needs it. Implemented
/// over ONNX Runtime by the neural voice; tests pass a fake.
abstract interface class Seq2SeqModel {
  /// Encodes the source ids of one word; the following [next] calls decode it.
  Future<void> encode(List<int> sourceIds);

  /// The logits of the token after [prefix] (starting with BOS) for the last encoded word.
  Future<List<double>> next(List<int> prefix);
}

/// The CMU Pronouncing Dictionary: lower-case word → its first pronunciation (ARPAbet phones with
/// stress digits). Variants ("word(2)") and comments are left out.
Map<String, List<String>> parseCmuDict(String text) {
  final dict = <String, List<String>>{};
  for (final line in const LineSplitter().convert(text)) {
    final hash = line.indexOf('#');
    final entry = (hash < 0 ? line : line.substring(0, hash)).trim();
    if (entry.isEmpty) continue;
    final parts = entry.split(' ');
    final word = parts.first;
    if (word.contains('(')) continue;
    dict.putIfAbsent(
        word, () => parts.skip(1).where((p) => p.isNotEmpty).toList());
  }
  return dict;
}

/// English words → phonemes in espeak-ng's en-us conventions, which the Piper voice was trained
/// on (plan own-neural-voice decision 6): the CMU dictionary first, the northlight G2P for every
/// word it lacks, both mapped onto the voice's symbols (the US convention map measured in the
/// clean-voice evaluation: vowel length marks, unstressed function words, flapped t, r-colored
/// schwa). Output: one phoneme string per word, the stress mark before its vowel.
///
/// No word is ever dropped: a word both read as nothing is spelled letter by letter.
class EnglishG2p {
  EnglishG2p(this._dict, this._model, this._sourceVocab, this._targetVocab);

  factory EnglishG2p.fromTokenizer(Map<String, List<String>> dict,
      Seq2SeqModel model, String tokenizerJson) {
    final map = jsonDecode(tokenizerJson) as Map<String, Object?>;
    final source = (map['src_vocab'] as Map<String, Object?>)
        .map((key, value) => MapEntry(key, (value as num).toInt()));
    final target = (map['tgt_vocab'] as Map<String, Object?>)
        .map((key, value) => MapEntry((value as num).toInt(), key));
    return EnglishG2p(dict, model, source, target);
  }

  final Map<String, List<String>> _dict;
  final Seq2SeqModel _model;
  final Map<String, int> _sourceVocab;
  final Map<int, String> _targetVocab;
  final _cache = <String, String>{};

  /// The phonemes of one word.
  Future<String> word(String word) async {
    final lower = word.toLowerCase().replaceAll('’', "'");
    final function = functionWords.contains(lower);
    final arpabet = _dict[lower];
    var phonemes = arpabet != null
        ? arpabetToIpa(arpabet, unstressed: function)
        : await _modelWord(lower, unstressed: function);
    if (phonemes.isEmpty) phonemes = _spell(lower);
    return phonemes;
  }

  Future<String> _modelWord(String word, {required bool unstressed}) async {
    final cached = _cache[word];
    if (cached != null) return cached;
    final ipa = northlightToEspeak(await _decode(word), unstressed: unstressed);
    if (_cache.length < 10000) _cache[word] = ipa;
    return ipa;
  }

  /// The northlight model's raw IPA for [word] (greedy decoding, as its quickstart).
  Future<String> _decode(String word) async {
    const bos = 1, eos = 2, maxSteps = 48;
    final ids = <int>[_sourceVocab['<en>'] ?? 3];
    for (final char in word.split('')) {
      final id = _sourceVocab[char];
      if (id != null) {
        ids.add(id);
      } else {
        for (final byte in utf8.encode(char)) {
          final key = '<byte_${byte.toRadixString(16).padLeft(2, '0')}>';
          if (_sourceVocab[key] case final id?) ids.add(id);
        }
      }
    }
    ids.add(eos);
    await _model.encode(ids);
    final prefix = [bos];
    for (var step = 0; step < maxSteps; step++) {
      final logits = await _model.next(prefix);
      var best = 0;
      for (var i = 1; i < logits.length; i++) {
        if (logits[i] > logits[best]) best = i;
      }
      if (best == eos) break;
      prefix.add(best);
    }
    return prefix.skip(1).map((id) => _targetVocab[id] ?? '').join();
  }

  String _spell(String word) => [
        for (final letter in word.split(''))
          if (_letterNames[letter] case final name?) name,
      ].join(' ');
}

/// ARPAbet phones (with stress digits) → espeak-ng en-us style IPA: stressed vowels get "ˈ"/"ˌ"
/// before them, unstressed AH is ə, unstressed IY is i, a t between a vowel and an unstressed
/// vowel is flapped (ɾ). An [unstressed] function word loses its stress marks.
String arpabetToIpa(List<String> phones, {bool unstressed = false}) {
  final out = StringBuffer();
  for (var i = 0; i < phones.length; i++) {
    final phone = phones[i];
    final base = phone.replaceAll(RegExp(r'\d'), '');
    final digit = RegExp(r'\d').firstMatch(phone)?[0];
    final vowel = digit != null;
    final stress = unstressed || !vowel ? 0 : int.parse(digit);
    if (base == 'T' && i > 0 && i + 1 < phones.length) {
      final before = phones[i - 1];
      final after = phones[i + 1];
      final beforeVowel = RegExp(r'\d').hasMatch(before) || before == 'R';
      if (beforeVowel && after.endsWith('0')) {
        out.write('ɾ');
        continue;
      }
    }
    if (stress == 1) out.write('ˈ');
    if (stress == 2) out.write('ˌ');
    out.write(switch (base) {
      'AH' => stress == 0 ? 'ə' : 'ʌ',
      'IY' => stress == 0 ? 'i' : 'iː',
      _ => _arpabet[base] ?? '',
    });
  }
  return out.toString();
}

const _arpabet = {
  'AA': 'ɑː', 'AE': 'æ', 'AO': 'ɔː', 'AW': 'aʊ', 'AY': 'aɪ', 'EH': 'ɛ', //
  'ER': 'ɚ', 'EY': 'eɪ', 'IH': 'ɪ', 'OW': 'oʊ', 'OY': 'ɔɪ', 'UH': 'ʊ',
  'UW': 'uː', 'B': 'b', 'CH': 'tʃ', 'D': 'd', 'DH': 'ð', 'F': 'f', 'G': 'ɡ',
  'HH': 'h', 'JH': 'dʒ', 'K': 'k', 'L': 'l', 'M': 'm', 'N': 'n', 'NG': 'ŋ',
  'P': 'p', 'R': 'ɹ', 'S': 's', 'SH': 'ʃ', 'T': 't', 'TH': 'θ', 'V': 'v',
  'W': 'w', 'Y': 'j', 'Z': 'z', 'ZH': 'ʒ',
};

/// The northlight model's IPA → the voice's en-us conventions: its affricate and r letters, long
/// ɑː/ɔː/uː, iː when stressed, r-colored schwa (ɚ), the flapped t, and no stress in an
/// [unstressed] function word.
String northlightToEspeak(String ipa, {bool unstressed = false}) {
  var out = ipa
      .replaceAll('ʧ', 'tʃ')
      .replaceAll('ʤ', 'dʒ')
      .replaceAll('ʦ', 'ts')
      .replaceAll('r', 'ɹ')
      .replaceAll('ɝ', 'ɚ')
      .replaceAll('ɜɹ', 'ɚ')
      .replaceAll('əɹ', 'ɚ')
      .replaceAll('ː', '');
  // Long vowels as espeak writes them (the length mark is added back once).
  out = out
      .replaceAll('ɑ', 'ɑː')
      .replaceAll('ɔɪ', '\u0000')
      .replaceAll('ɔ', 'ɔː')
      .replaceAll('\u0000', 'ɔɪ')
      .replaceAll(RegExp(r'u(?!ː)'), 'uː');
  // Stressed i is long; unstressed (word-final) i stays short.
  out = out.replaceAllMapped(RegExp(r'([ˈˌ])i'), (m) => '${m[1]}iː');
  // A t between a vowel and an unstressed vowel is flapped.
  out = out.replaceAllMapped(
      RegExp(r'(?<=[aeiouæɑɔəɛɪʊʌɚː])t(?=[aeiouæɑɔəɛɪʊʌɚ])'), (_) => 'ɾ');
  if (unstressed) out = out.replaceAll('ˈ', '').replaceAll('ˌ', '');
  return out;
}

/// Words a speaker says without stress (articles, pronouns, auxiliaries, short prepositions);
/// espeak-ng reads them unstressed too.
const functionWords = {
  'a', 'an', 'the', 'and', 'or', 'but', 'to', 'of', 'in', 'on', 'at', 'for', //
  'with', 'from', 'by', 'as', 'into', 'onto', 'than', 'so', 'if',
  'i', "i'm", "i'll", "i've", "i'd", 'me', 'my', 'you', "you're", 'your',
  'he', "he's", 'him', 'his', 'she', "she's", 'her', 'it', "it's", 'its', 'we',
  "we're", 'us', 'our', 'they', "they're", 'them', 'their',
  'is', 'are', 'was', 'were', 'be', 'been', 'am', 'do', 'does', "don't",
  'can', 'could', 'shall', 'will', 'would', 'should', 'has', 'have', 'had',
  'that', 'this', 'there',
};

const _letterNames = {
  'a': 'ˈeɪ', 'b': 'bˈiː', 'c': 'sˈiː', 'd': 'dˈiː', 'e': 'ˈiː', 'f': 'ˈɛf', //
  'g': 'dʒˈiː', 'h': 'ˈeɪtʃ', 'i': 'ˈaɪ', 'j': 'dʒˈeɪ', 'k': 'kˈeɪ', 'l': 'ˈɛl',
  'm': 'ˈɛm', 'n': 'ˈɛn', 'o': 'ˈoʊ', 'p': 'pˈiː', 'q': 'kjˈuː', 'r': 'ˈɑːɹ',
  's': 'ˈɛs', 't': 'tˈiː', 'u': 'jˈuː', 'v': 'vˈiː', 'w': 'dˈʌbəljuː',
  'x': 'ˈɛks', 'y': 'wˈaɪ', 'z': 'zˈiː', '0': 'zˈiəɹoʊ', '1': 'wˈʌn',
  '2': 'tˈuː', '3': 'θɹˈiː', '4': 'fˈɔːɹ', '5': 'fˈaɪv', '6': 'sˈɪks',
  '7': 'sˈɛvən', '8': 'ˈeɪt', '9': 'nˈaɪn',
};

/// A whole English line → Piper phonemes, word by word ([EnglishG2p.word]).
Future<String> englishPhonemes(EnglishG2p g2p, List<TextPiece> pieces) async =>
    joinPhonemes([
      for (final piece in pieces)
        (piece, piece is WordPiece ? await g2p.word(piece.word) : ''),
    ]);
