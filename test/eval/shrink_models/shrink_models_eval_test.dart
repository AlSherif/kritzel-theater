// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/english_g2p.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/english_text.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/german_g2p.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/german_text.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/piper_config.dart';
import 'package:kritzel_theater/features/audio/voices/data/neural/text_pieces.dart';

/// The half-precision models' measurement for the voices (plan app-size, T1;
/// `scripts/shrink_models.py`). Local only, skipped in CI; no network:
///
/// ```sh
/// KRITZEL_EVAL_SHRINK=<originals> KRITZEL_EVAL_SMALL=<small files> \
///   KRITZEL_EVAL_PYTHON=<venv>/bin/python \
///   flutter test test/eval/shrink_models/shrink_models_eval_test.dart
/// ```
///
/// Both folders hold `voices/<pack>/…` (the small one only the changed files). The app's own
/// text pipeline runs on the sample stories' lines with the models on the host's ONNX Runtime.
/// It compares the German pronunciation of every word with both files (at least 99.5 % equal)
/// and writes each line's phoneme ids to `build/eval/shrink/lines-<language>.json`, the input of
/// the script's `compare-voice` and `render-pair`.
void main() {
  final env = Platform.environment;
  final originals = env['KRITZEL_EVAL_SHRINK'];
  final small = env['KRITZEL_EVAL_SMALL'];
  const de = 'voices/de-thorsten-medium';
  const en = 'voices/en-hifi-tts-92-medium';
  final skip = originals == null || small == null
      ? 'Needs KRITZEL_EVAL_SHRINK and KRITZEL_EVAL_SMALL (local model files)'
      : false;

  test('German pronunciation: the same sounds with both files', () async {
    final models = await _HostModels.start(
        ['$originals/$de/apptor-g2p-de.onnx', '$small/$de/apptor-g2p-de.onnx']);
    addTearDown(models.close);
    final config = ApptorConfig.parse(
        File('$originals/$de/apptor-g2p-de.json').readAsStringSync());
    final before = GermanG2p((ids) => models.ctc(0, ids), config);
    final after = GermanG2p((ids) => models.ctc(1, ids), config);

    final lines = sampleLines('de');
    final words = {
      // The words of german_g2p_test.dart.
      ...['Funk', 'Xy', 'Sauce', 'Tomatensauce', 'Kaffee', 'neunzehnhundert'],
      for (final line in lines)
        for (final piece in textPieces(normalizeGerman(line)))
          if (piece is WordPiece) piece.word,
    };
    final different = <String>[];
    for (final word in words) {
      final a = await before.word(word), b = await after.word(word);
      if (a != b) different.add('$word: $a → $b');
    }
    stdout.writeln('${words.length} words, ${different.length} different');
    different.forEach(stdout.writeln);

    await _write('de', lines, '$originals/$de/de_DE-thorsten-medium.onnx.json',
        (line) => germanPhonemes(before, textPieces(normalizeGerman(line))));
    expect(words, isNotEmpty);
    expect(different.length, lessThanOrEqualTo(words.length * 0.005));
  }, skip: skip, timeout: const Timeout(Duration(minutes: 5)));

  test('English lines: the phoneme ids for the voice comparison', () async {
    // Its phonemizer is an 8-bit model already and isn't changed.
    final models = await _HostModels.start([
      '$originals/$en/g2p_encoder_int8.onnx',
      '$originals/$en/g2p_decoder_int8.onnx',
    ]);
    addTearDown(models.close);
    final g2p = EnglishG2p.fromTokenizer(
      parseCmuDict(File('$originals/$en/cmudict.dict').readAsStringSync()),
      _HostSeq2Seq(models),
      File('$originals/$en/g2p_tokenizer.json').readAsStringSync(),
    );
    await _write(
        'en',
        sampleLines('en'),
        '$originals/$en/en_US-hifi_tts_92-medium.onnx.json',
        (line) => englishPhonemes(g2p, textPieces(normalizeEnglish(line))));
  }, skip: skip, timeout: const Timeout(Duration(minutes: 5)));
}

/// The spoken lines of the sample stories in [language], in file order, each once.
List<String> sampleLines(String language) {
  final lines = <String>{};
  void read(Object? node) {
    if (node is List) node.forEach(read);
    if (node is! Map<String, Object?>) return;
    if (node['timeline'] case final List<Object?> timeline) {
      for (final entry in timeline) {
        if (entry case {'text': final String text}) lines.add(text);
      }
    }
    node.values.forEach(read);
  }

  final files = Directory('assets/samples/stories')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('-$language.story.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    read(jsonDecode(file.readAsStringSync()));
  }
  return [...lines];
}

Future<void> _write(String language, List<String> lines, String configPath,
    Future<String> Function(String line) phonemize) async {
  final config = PiperConfig.parse(File(configPath).readAsStringSync());
  final out = [
    for (final line in lines)
      {
        'text': line,
        'sentences': [
          for (final sentence in phonemeSentences(await phonemize(line)))
            phonemeIds(sentence, config),
        ],
      },
  ];
  expect(out, isNotEmpty);
  File('build/eval/shrink/lines-$language.json')
    ..createSync(recursive: true)
    ..writeAsStringSync(jsonEncode(out));
  stdout.writeln('$language: ${out.length} lines');
}

/// Models on the host's ONNX Runtime (`scripts/shrink_models.py serve`).
final class _HostModels {
  _HostModels(this._process)
      : _answers = StreamIterator(_process.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter()));

  static Future<_HostModels> start(List<String> paths) async {
    final python = Platform.environment['KRITZEL_EVAL_PYTHON'] ?? 'python3';
    final process = await Process.start(
        python, ['-I', 'scripts/shrink_models.py', 'serve', ...paths]);
    process.stderr.listen(stderr.add);
    return _HostModels(process);
  }

  final Process _process;
  final StreamIterator<String> _answers;

  Future<({List<int> shape, List<double> data})> run(
      int model, Map<String, (String, List<int>, List<num>)> inputs) async {
    _process.stdin.writeln(jsonEncode({
      'model': model,
      'inputs': {
        for (final MapEntry(:key, value: (type, shape, data)) in inputs.entries)
          key: {'type': type, 'shape': shape, 'data': data},
      },
    }));
    if (!await _answers.moveNext()) throw StateError('the host runner ended');
    final answer = jsonDecode(_answers.current) as Map<String, Object?>;
    return (
      shape: (answer['shape'] as List<Object?>).cast<int>(),
      data: [
        for (final v in answer['data'] as List<Object?>) (v as num).toDouble()
      ],
    );
  }

  /// A word's log-probabilities per frame, as the app's `_CtcSession` reads them.
  Future<List<List<double>>> ctc(int model, List<int> ids) async {
    final out = await run(model, {
      'chars': ('int64', [1, ids.length], ids),
    });
    final width = out.shape.last;
    return [
      for (var i = 0; i + width <= out.data.length; i += width)
        out.data.sublist(i, i + width),
    ];
  }

  void close() => _process.kill();
}

final class _HostSeq2Seq implements Seq2SeqModel {
  _HostSeq2Seq(this._models);

  final _HostModels _models;
  ({List<int> shape, List<double> data})? _memory;
  List<double> _mask = const [];

  @override
  Future<void> encode(List<int> sourceIds) async {
    _mask = List.filled(sourceIds.length, 1);
    _memory = await _models.run(0, {
      'src_ids': ('int64', [1, sourceIds.length], sourceIds),
      'src_mask': ('float32', [1, sourceIds.length], _mask),
    });
  }

  @override
  Future<List<double>> next(List<int> prefix) async {
    final memory = _memory!;
    final out = await _models.run(1, {
      'tgt_ids': ('int64', [1, prefix.length], prefix),
      'memory': ('float32', memory.shape, memory.data),
      'src_mask': ('float32', [1, _mask.length], _mask),
    });
    return out.data.sublist(out.data.length - out.shape.last);
  }
}
