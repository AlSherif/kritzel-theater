// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import '../../domain/voice_packs.dart';
import 'english_g2p.dart';
import 'english_text.dart';
import 'german_g2p.dart';
import 'german_text.dart';
import 'neural_engine.dart';
import 'piper_config.dart';
import 'text_pieces.dart';

/// One of the app's own voices on ONNX Runtime (`flutter_onnxruntime`, plan own-neural-voice
/// decision 2; owner, 2026-12-19): the phonemizer of its language and its Piper model. The
/// binding runs every model on its own native background queue, so the Dart side only
/// orchestrates. Nothing here logs text or phonemes.
class OnnxVoice implements NeuralEngine {
  OnnxVoice._(this.config, this._model, this._phonemize, this._sessions);

  /// Loads [files] of a pack in [language] ("de" or "en"): the model, its config and the
  /// phonemizer.
  static Future<OnnxVoice> load(String language, VoicePackFiles files) async {
    final runtime = OnnxRuntime();
    final sessions = <OrtSession>[];
    Future<OrtSession> session(String path, {int threads = 1}) async {
      final created = await runtime.createSession(path,
          options: OrtSessionOptions(
              intraOpNumThreads: threads, interOpNumThreads: 1));
      sessions.add(created);
      return created;
    }

    String part(String role) {
      final path = files.phonemizer[role];
      if (path == null) throw StateError('voice pack file missing: $role');
      return path;
    }

    try {
      final config = PiperConfig.parse(await File(files.config).readAsString());
      final model = await session(files.model, threads: 2);
      final Future<String> Function(String) phonemize;
      switch (language) {
        case 'de':
          final g2p = GermanG2p(
            _CtcSession(await session(part('g2p'))).call,
            ApptorConfig.parse(await File(part('g2pConfig')).readAsString()),
          );
          phonemize =
              (line) => germanPhonemes(g2p, textPieces(normalizeGerman(line)));
        case 'en':
          final lexicon = part('lexicon');
          final dict = await Isolate.run(
              () => parseCmuDict(File(lexicon).readAsStringSync()));
          final g2p = EnglishG2p.fromTokenizer(
            dict,
            _Seq2SeqSessions(await session(part('g2pEncoder')),
                await session(part('g2pDecoder'))),
            await File(part('g2pTokenizer')).readAsString(),
          );
          phonemize = (line) =>
              englishPhonemes(g2p, textPieces(normalizeEnglish(line)));
        default:
          throw ArgumentError.value(language, 'language', 'no phonemizer');
      }
      return OnnxVoice._(config, model, phonemize, sessions);
    } on Object {
      for (final session in sessions) {
        await session.close();
      }
      rethrow;
    }
  }

  final PiperConfig config;
  final OrtSession _model;
  final Future<String> Function(String line) _phonemize;
  final List<OrtSession> _sessions;

  @override
  int get sampleRate => config.sampleRate;

  @override
  double get lengthScale => config.lengthScale;

  @override
  Future<String> phonemize(String line) => _phonemize(line);

  @override
  Future<Float32List> synthesize(String phonemes,
      {required double lengthScale}) async {
    final parts = <Float32List>[];
    for (final sentence in phonemeSentences(phonemes)) {
      final ids = phonemeIds(sentence, config);
      final inputs = {
        'input':
            await OrtValue.fromList(Int64List.fromList(ids), [1, ids.length]),
        'input_lengths':
            await OrtValue.fromList(Int64List.fromList([ids.length]), [1]),
        'scales': await OrtValue.fromList(
            Float32List.fromList(
                [config.noiseScale, lengthScale, config.noiseW]),
            [3]),
      };
      try {
        final outputs = await _model.run(inputs);
        try {
          final audio = await _first(_model, outputs).asFlattenedList();
          parts.add(Float32List.fromList(
              [for (final sample in audio) (sample as num).toDouble()]));
        } finally {
          await _dispose(outputs.values);
        }
      } finally {
        await _dispose(inputs.values);
      }
    }
    final total = parts.fold(0, (sum, part) => sum + part.length);
    final out = Float32List(total);
    var offset = 0;
    for (final part in parts) {
      out.setAll(offset, part);
      offset += part.length;
    }
    return out;
  }

  @override
  Future<void> close() async {
    for (final session in _sessions) {
      await session.close();
    }
  }
}

/// The session's first declared output (the binding's result map has no fixed order).
OrtValue _first(OrtSession session, Map<String, OrtValue> outputs) =>
    outputs[session.outputNames.first] ?? outputs.values.first;

Future<void> _dispose(Iterable<OrtValue> values) async {
  for (final value in values) {
    await value.dispose();
  }
}

/// apptor-g2p-de on ONNX Runtime: char ids → log-probabilities per frame.
class _CtcSession {
  _CtcSession(this._session);

  final OrtSession _session;

  Future<List<List<double>>> call(List<int> ids) async {
    final chars =
        await OrtValue.fromList(Int64List.fromList(ids), [1, ids.length]);
    try {
      final outputs = await _session.run({'chars': chars});
      try {
        final output = _first(_session, outputs);
        final flat = await output.asFlattenedList();
        final width = output.shape.last;
        return [
          for (var start = 0; start + width <= flat.length; start += width)
            [
              for (final p in flat.sublist(start, start + width))
                (p as num).toDouble()
            ],
        ];
      } finally {
        await _dispose(outputs.values);
      }
    } finally {
      await chars.dispose();
    }
  }
}

/// The northlight G2P encoder and decoder on ONNX Runtime; the encoder's memory stays native
/// between the decoder steps of a word.
class _Seq2SeqSessions implements Seq2SeqModel {
  _Seq2SeqSessions(this._encoder, this._decoder);

  final OrtSession _encoder;
  final OrtSession _decoder;
  OrtValue? _memory;
  OrtValue? _mask;

  @override
  Future<void> encode(List<int> sourceIds) async {
    await _memory?.dispose();
    await _mask?.dispose();
    _memory = null;
    _mask = null;
    final ids = await OrtValue.fromList(
        Int64List.fromList(sourceIds), [1, sourceIds.length]);
    final mask = await OrtValue.fromList(
        Float32List.fromList(List.filled(sourceIds.length, 1.0)),
        [1, sourceIds.length]);
    try {
      final outputs = await _encoder.run({'src_ids': ids, 'src_mask': mask});
      final memory = _first(_encoder, outputs);
      await _dispose(outputs.values.where((v) => !identical(v, memory)));
      _memory = memory;
      _mask = mask;
    } on Object {
      await mask.dispose();
      rethrow;
    } finally {
      await ids.dispose();
    }
  }

  @override
  Future<List<double>> next(List<int> prefix) async {
    final memory = _memory;
    final mask = _mask;
    if (memory == null || mask == null) throw StateError('encode first');
    final ids =
        await OrtValue.fromList(Int64List.fromList(prefix), [1, prefix.length]);
    try {
      final outputs = await _decoder
          .run({'tgt_ids': ids, 'memory': memory, 'src_mask': mask});
      try {
        final logits = _first(_decoder, outputs);
        final flat = await logits.asFlattenedList();
        final vocabulary = logits.shape.last;
        return [
          for (final v in flat.sublist(flat.length - vocabulary))
            (v as num).toDouble()
        ];
      } finally {
        await _dispose(outputs.values);
      }
    } finally {
      await ids.dispose();
    }
  }
}
