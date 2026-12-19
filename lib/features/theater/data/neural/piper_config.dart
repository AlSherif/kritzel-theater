// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

/// The parts of a Piper voice config (`<voice>.onnx.json`) the app uses.
final class PiperConfig {
  const PiperConfig({
    required this.sampleRate,
    required this.phonemeIds,
    required this.vowelClusters,
    this.noiseScale = 0.667,
    this.lengthScale = 1.0,
    this.noiseW = 0.8,
  });

  factory PiperConfig.parse(String json) {
    final map = jsonDecode(json) as Map<String, Object?>;
    final audio = map['audio'] as Map<String, Object?>? ?? const {};
    final inference = map['inference'] as Map<String, Object?>? ?? const {};
    final ids = map['phoneme_id_map'] as Map<String, Object?>;
    final clusters = map['vowel_clusters'] as List<Object?>? ?? const [];
    return PiperConfig(
      sampleRate: (audio['sample_rate'] as num?)?.toInt() ?? 22050,
      phonemeIds: {
        for (final MapEntry(:key, :value) in ids.entries)
          key: [for (final id in value as List<Object?>) (id as num).toInt()],
      },
      vowelClusters: [
        for (final cluster in clusters) (cluster as List<Object?>).join(),
      ],
      noiseScale: (inference['noise_scale'] as num?)?.toDouble() ?? 0.667,
      lengthScale: (inference['length_scale'] as num?)?.toDouble() ?? 1.0,
      noiseW: (inference['noise_w'] as num?)?.toDouble() ?? 0.8,
    );
  }

  final int sampleRate;

  /// Phoneme (one or more code points) → model ids.
  final Map<String, List<int>> phonemeIds;

  /// Phoneme pairs the voice was trained on as one token (e.g. "aɪ"), joined.
  final List<String> vowelClusters;

  final double noiseScale;
  final double lengthScale;
  final double noiseW;
}

/// The model ids of a phoneme string, the way Piper 1.5 makes them: the string in canonical
/// decomposition (ç = c + U+0327, as espeak's output was before training), each code point one
/// phoneme except the voice's vowel clusters (two code points, one token); then BOS, a pad after
/// every phoneme, EOS. Phonemes the voice doesn't know are left out (the phonemizers map their
/// output onto the voice's symbols first, so this is a last guard).
List<int> phonemeIds(String phonemes, PiperConfig config) {
  final points = decompose(phonemes).runes.map(String.fromCharCode).toList();
  final pad = config.phonemeIds['_'] ?? const [0];
  final ids = <int>[...?config.phonemeIds['^'], ...pad];
  for (var i = 0; i < points.length; i++) {
    var phoneme = points[i];
    if (i + 1 < points.length &&
        config.vowelClusters.contains(phoneme + points[i + 1])) {
      phoneme += points[++i];
    }
    final id = config.phonemeIds[phoneme];
    if (id == null) continue;
    ids
      ..addAll(id)
      ..addAll(pad);
  }
  ids.addAll(config.phonemeIds[r'$'] ?? const [2]);
  return ids;
}

/// The canonical decomposition of the precomposed letters the phonemizers can write (Dart has no
/// Unicode normalization; the phoneme inventory needs only these).
String decompose(String text) {
  final out = StringBuffer();
  for (final rune in text.runes) {
    final parts = _decompositions[rune];
    if (parts == null) {
      out.writeCharCode(rune);
    } else {
      out.write(parts);
    }
  }
  return out.toString();
}

const _decompositions = {
  0x00E7: 'ç', // ç
  0x00E3: 'ã', // ã
  0x00F5: 'õ', // õ
  0x1EBD: 'ẽ', // ẽ
};

/// Splits a phoneme string after each sentence end (".", "!", "?"), keeping the mark; Piper speaks
/// one sentence at a time.
List<String> phonemeSentences(String phonemes) {
  final sentences = <String>[];
  var start = 0;
  for (var i = 0; i < phonemes.length; i++) {
    if ('.!?'.contains(phonemes[i])) {
      final sentence = phonemes.substring(start, i + 1).trim();
      if (sentence.isNotEmpty) sentences.add(sentence);
      start = i + 1;
    }
  }
  final rest = phonemes.substring(start).trim();
  if (rest.isNotEmpty) sentences.add(rest);
  return sentences;
}
