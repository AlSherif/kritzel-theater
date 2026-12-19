// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'apptor_words.dart';
import 'text_pieces.dart';

/// The apptor-g2p-de model as the German phonemizer needs it: the log-probabilities of each
/// output frame (CTC) for a word's character ids. Implemented over ONNX Runtime by the neural
/// voice; tests pass a fake.
typedef CtcModel = Future<List<List<double>>> Function(List<int> charIds);

/// The apptor-g2p-de model's metadata (`apptor-g2p-de.json`).
final class ApptorConfig {
  const ApptorConfig(
      {required this.chars, required this.units, required this.maxLength});

  factory ApptorConfig.parse(String json) {
    final map = jsonDecode(json) as Map<String, Object?>;
    final chars = (map['chars'] as List<Object?>).cast<String>();
    return ApptorConfig(
      chars: {for (final (i, c) in chars.indexed) c: i},
      units: (map['units'] as List<Object?>).cast<String>(),
      maxLength: (map['max_len'] as num).toInt(),
    );
  }

  /// Input character → id (unknown characters get id 1, `<unk>`).
  final Map<String, int> chars;

  /// Output units (a phone with its stress mark after the vowel, e.g. "aˈ"); the CTC blank is the
  /// id after the last unit.
  final List<String> units;

  /// Longest word the model reads at once; longer words are read in halves.
  final int maxLength;
}

/// German words → phonemes in espeak-ng's conventions, which the Piper voice was trained on
/// (apptor-g2p-de, plan own-neural-voice decision 6). A port of the publisher's `g2p_de.py`:
/// the hand-written exceptions and English words first, compounds ending in "-sauce"/"-datum"/
/// "-these" by part, then the model (greedy CTC); "Kaffee" and "Prim-" fixed as the publisher
/// does. Output: one phoneme string per word, the stress mark before its vowel ("kɾˌoːkoːfˈant").
///
/// No word is ever dropped: a word the model reads as nothing is spelled letter by letter.
class GermanG2p {
  GermanG2p(this._model, this._config);

  final CtcModel _model;
  final ApptorConfig _config;
  final _cache = <String, List<_Unit>>{};

  /// The phonemes of one word (letters, digits already spelled out by [normalizeGerman]).
  Future<String> word(String word) async {
    var units = await _word(word);
    if (units.every((u) => u.phone.isEmpty)) units = _spell(word);
    return _join(units);
  }

  Future<List<_Unit>> _word(String w) async {
    final exception =
        _exceptionsAnyCase[w] ?? apptorEnglishLower[w.toLowerCase()];
    if (exception != null) return _units(exception);
    final lower = w.toLowerCase();
    for (final (suffix, phones) in _suffixes) {
      if (lower.endsWith(suffix) && w.length > suffix.length + 1) {
        var first = await _word(w.substring(0, w.length - suffix.length));
        if (phones.contains('ˈ')) {
          first = [for (final u in first) _Unit(u.phone, 0)];
        }
        return [...first, ..._units(phones)];
      }
    }
    return _prim(w, _kaffee(w, await _modelWord(w)));
  }

  Future<List<_Unit>> _modelWord(String w) async {
    final cached = _cache[w];
    if (cached != null) return cached;
    final List<_Unit> result;
    if (w.length > _config.maxLength) {
      final half = w.length ~/ 2;
      result = [
        ...await _word(w.substring(0, half)),
        ...await _word(w.substring(half)),
      ];
    } else {
      final ids = [for (final c in w.split('')) _config.chars[c] ?? 1];
      final frames = await _model(ids);
      result = _units(ctcDecode(frames, _config.units).join(' '));
    }
    if (_cache.length < 10000) _cache[w] = result;
    return result;
  }

  /// Letter by letter, with the German letter names (a word the model can't read).
  List<_Unit> _spell(String word) => [
        for (final letter in word.toLowerCase().split(''))
          if (_letterNames[letter] case final name?) ..._units(name),
      ];
}

/// Greedy CTC decoding: the best unit per frame, repeats merged, blanks (the id after the last
/// unit) left out.
List<String> ctcDecode(List<List<double>> frames, List<String> units) {
  final blank = units.length;
  final out = <String>[];
  int? previous;
  for (final frame in frames) {
    var best = 0;
    for (var i = 1; i < frame.length; i++) {
      if (frame[i] > frame[best]) best = i;
    }
    if (best != previous && best != blank && best < units.length) {
      out.add(units[best]);
    }
    previous = best;
  }
  return out;
}

final class _Unit {
  const _Unit(this.phone, this.stress);

  final String phone;

  /// 0 none, 1 primary, 2 secondary.
  final int stress;
}

/// "p h o n e ˈ" units (stress mark after the vowel) → phones with stress.
List<_Unit> _units(String text) => [
      for (final unit in text.split(' '))
        if (unit.isNotEmpty) _unit(unit),
    ];

_Unit _unit(String unit) {
  final stress = unit.contains('ˈ')
      ? 1
      : unit.contains('ˌ')
          ? 2
          : 0;
  final phone = unit.replaceAll('ˈ', '').replaceAll('ˌ', '');
  // espeak-ng writes the r-colored "ʊɐ" as "??"; the voice knows it as ʊɾ.
  return _Unit(phone == '??' ? 'ʊɾ' : phone, stress);
}

/// Piper's form: the stress mark before the stressed vowel's phone.
String _join(List<_Unit> units) => units
    .map((u) => switch (u.stress) {
          1 => 'ˈ${u.phone}',
          2 => 'ˌ${u.phone}',
          _ => u.phone,
        })
    .join();

/// "Kaffee" always with a long, stressed "ee", also in compounds (publisher's `_kaffee`).
List<_Unit> _kaffee(String w, List<_Unit> units) {
  if (!w.toLowerCase().contains('kaffee')) return units;
  for (var i = 0; i + 3 < units.length; i++) {
    if (units[i].phone == 'k' &&
        units[i + 1].phone == 'a' &&
        units[i + 2].phone == 'f' &&
        units[i + 3].phone == 'eː') {
      final lead = w.toLowerCase().startsWith('kaffee');
      final out = [
        for (final u in units)
          _Unit(u.phone, lead && u.stress == 1 ? 2 : u.stress),
      ];
      out[i + 1] = const _Unit('a', 0);
      out[i + 3] = _Unit('eː',
          lead ? 1 : (units[i + 3].stress == 0 ? 2 : units[i + 3].stress));
      return out;
    }
  }
  return units;
}

/// "Primzahl", "Primfaktor" with a long i (publisher's `_prim`).
List<_Unit> _prim(String w, List<_Unit> units) {
  final lower = w.toLowerCase();
  if ((lower.startsWith('primzahl') || lower.startsWith('primfaktor')) &&
      units.length >= 3 &&
      units[0].phone == 'p' &&
      units[1].phone == 'ɾ' &&
      units[2].phone == 'ɪ') {
    return [...units.take(2), _Unit('iː', units[2].stress), ...units.skip(3)];
  }
  return units;
}

/// Compound endings read by part (publisher's SUFFIXES); a ˈ moves the main stress there.
const _suffixes = [
  ('saucen', 'z oːˌ s ə n'),
  ('sauce', 'z oːˌ s ə'),
  ('datums', 'd ɑːˌ t ʊ m s'),
  ('datum', 'd ɑːˌ t ʊ m'),
  ('thesen', 't eːˈ z ə n'),
  ('these', 't eːˈ z ə'),
];

final Map<String, String> _exceptionsAnyCase = () {
  final map = <String, String>{};
  for (final MapEntry(:key, :value)
      in apptorExceptions.entries.toList().reversed) {
    for (final variant in [
      key.toLowerCase(),
      key.toUpperCase(),
      key.isEmpty ? key : key[0].toUpperCase() + key.substring(1),
    ]) {
      map[variant] = value;
    }
  }
  return map..addAll(apptorExceptions);
}();

/// [apptorEnglish] by lower-case spelling.
final Map<String, String> apptorEnglishLower = {
  for (final MapEntry(:key, :value) in apptorEnglish.entries)
    key.toLowerCase(): value,
};

/// German letter names, for spelling a word the model reads as nothing.
const _letterNames = {
  'a': 'aː', 'b': 'b eː', 'c': 'ts eː', 'd': 'd eː', 'e': 'eː', 'f': 'ɛ f', //
  'g': 'ɡ eː', 'h': 'h aː', 'i': 'iː', 'j': 'j ɔ t', 'k': 'k aː', 'l': 'ɛ l',
  'm': 'ɛ m', 'n': 'ɛ n', 'o': 'oː', 'p': 'p eː', 'q': 'k uː', 'r': 'ɛ ɾ',
  's': 'ɛ s', 't': 't eː', 'u': 'uː', 'v': 'f aʊ', 'w': 'v eː', 'x': 'ɪ k s',
  'y': 'ʏ p s iː l ɔ n', 'z': 'ts ɛ t', 'ä': 'ɛː', 'ö': 'øː', 'ü': 'yː',
  'ß': 'ɛ s ts ɛ t', '0': 'n ʊ l', '1': 'aɪ n s', '2': 'ts v aɪ', '3': 'd ɾ aɪ',
  '4': 'f iː ɾ', '5': 'f ʏ n f', '6': 'z ɛ k s', '7': 'z iː b ə n',
  '8': 'a x t',
  '9': 'n ɔø n',
};

/// A whole German line → Piper phonemes, word by word ([GermanG2p.word]).
Future<String> germanPhonemes(GermanG2p g2p, List<TextPiece> pieces) async =>
    joinPhonemes([
      for (final piece in pieces)
        (piece, piece is WordPiece ? await g2p.word(piece.word) : ''),
    ]);
