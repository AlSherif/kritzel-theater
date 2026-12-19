// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import '../../playback/playback.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/spoken_line.dart';
import '../domain/voice_choice.dart';
import '../domain/voice_packs.dart';
import '../domain/voice_source.dart';
import 'clip_cache.dart';
import 'neural/neural_engine.dart';
import 'neural/onnx_voice.dart';
import 'neural/pcm.dart';
import 'voice_preferences.dart';

/// Renders a line's samples into WAV bytes: pitch by resampling, then 16-bit PCM.
typedef ClipEncoder = Future<Uint8List> Function(
    Float32List samples, double pitch, int sampleRate);

/// The app's own voices (ADR-0021): each line is phonemized, rendered by the voice pack's Piper
/// model into a WAV clip in the [ClipCache], and played through [AudioPlayback] unchanged.
///
/// Role voices (owner, 2026-12-18): the speed goes into the model's length scale, the pitch is
/// made by resampling; the line is rendered pitch× longer first, so it keeps its length
/// ([compensatedLengthScale], [neuralPitch]). Lines render one after another in the order
/// [prepare] got them (the first line of a language loads its pack); [speak] waits for its own
/// clip. A pack's models stay loaded while the voice lives (the app keeps one, [NeuralVoice.device]). Nothing here logs text,
/// phonemes or clips.
class NeuralVoice {
  NeuralVoice({
    required VoicePacks packs,
    required AudioPlayback playback,
    required Future<ClipCache> Function() cache,
    Future<NeuralEngine> Function(VoicePack pack, VoicePackFiles files)? load,
    Future<Tempo> Function()? tempo,
    ClipEncoder? encode,
    this.renderLimit = const Duration(seconds: 15),
  })  : _packs = packs,
        _playback = playback,
        _cache = cache,
        _load = load ?? _loadOnnx,
        _tempo = tempo ?? VoicePreferences().tempo,
        _encode = encode ?? _encodeInIsolate;

  /// The own voice of this device over [packs]: clips rendered into the app's cache
  /// ([deviceClipCache]) and played through [playback]. The app keeps one while it runs (models
  /// loaded once, `ownVoiceProvider`).
  factory NeuralVoice.device(
          {required VoicePacks packs, required AudioPlayback playback}) =>
      NeuralVoice(packs: packs, playback: playback, cache: deviceClipCache);

  /// The clip cache of this device: `<app cache>/theater/voice-clips/` (the path kept from when
  /// the voices were the theater's, so rendered clips stay usable).
  static Future<ClipCache> deviceClipCache() async => ClipCache(Directory(
      '${(await getApplicationCacheDirectory()).path}/theater/voice-clips'));

  /// How long [speak] waits for its clip (on a first run that includes unpacking and loading the
  /// pack) before it gives up with [VoiceUnavailable], so the show goes on with the system voice.
  final Duration renderLimit;

  final VoicePacks _packs;
  final AudioPlayback _playback;
  final Future<ClipCache> Function() _cache;
  final Future<NeuralEngine> Function(VoicePack, VoicePackFiles) _load;
  final Future<Tempo> Function() _tempo;
  final ClipEncoder _encode;

  final _engines = <String, Future<NeuralEngine>>{};
  final _clips = <(SpokenLine, Tempo), Future<Clip?>>{};
  Future<void> _tail = Future.value();
  var _generation = 0;
  var _stopSignal = Completer<void>();

  /// The app voices of the packs on this device, one per pack.
  Future<List<VoiceOption>> options() async => [
        for (final pack in await _packs.packs())
          VoiceOption.app(
              packId: pack.id, name: pack.label, locale: pack.language),
      ];

  /// Renders [lines] in the background, in order (all of them in languages the voice has).
  Future<void> prepare(Iterable<SpokenLine> lines) async {
    final generation = _generation;
    final tempo = await _tempo();
    if (generation != _generation) return;
    for (final line in lines) {
      _clipFor(line, tempo).ignore();
    }
  }

  /// Speaks [line]: waits for its clip (rendering it now if [prepare] didn't), then plays it.
  /// Completes at the clip's end or at once after [stop]; throws [VoiceUnavailable] when the
  /// line can't be rendered or played.
  Future<void> speak(SpokenLine line) async {
    final generation = _generation;
    final stopped = _stopSignal.future;
    final Clip? clip;
    try {
      final tempo = await _tempo();
      if (generation != _generation) return;
      clip = await Future.any([
        _clipFor(line, tempo),
        stopped.then((_) => null),
      ]).timeout(renderLimit,
          onTimeout: () =>
              throw const VoiceUnavailable('own voice took too long'));
    } on VoiceUnavailable {
      rethrow;
    } on _Dropped {
      return;
    } on Object catch (error) {
      throw VoiceUnavailable('own voice failed: ${error.runtimeType}');
    }
    if (clip == null || generation != _generation) return;
    try {
      await _playback.play(clip);
    } on PlaybackUnavailable catch (error) {
      throw VoiceUnavailable(error.reason);
    }
  }

  /// Ends the current clip and drops the lines not yet rendered.
  Future<void> stop() async {
    _generation++;
    _clips.clear();
    _stopSignal.complete();
    _stopSignal = Completer<void>();
    await _playback.stop();
  }

  Future<Clip?> _clipFor(SpokenLine line, Tempo tempo) {
    final known = _clips[(line, tempo)];
    if (known != null) return known;
    final generation = _generation;
    final result = Completer<Clip?>();
    _tail = _tail.then((_) async {
      if (generation != _generation) {
        result.completeError(const _Dropped());
        return;
      }
      try {
        result.complete(await _render(line, tempo));
      } on Object catch (error, stack) {
        result.completeError(error, stack);
      }
    });
    final clip = _clips[(line, tempo)] = result.future;
    clip.ignore();
    return clip;
  }

  Future<Clip?> _render(SpokenLine line, Tempo tempo) async {
    final language = languageOf(line.language);
    final pack = [
      for (final pack in await _packs.packs())
        if (languageOf(pack.language) == language) pack
    ].firstOrNull;
    if (pack == null) throw VoiceUnavailable('no own voice for $language');
    final engine = await _engine(pack);
    final speed = applyTempo(line.shape.speed, tempo);
    final pitch = neuralPitch(line.shape.pitch);
    final phonemes = await engine.phonemize(line.text);
    if (phonemes.trim().isEmpty) return null;
    final lengthScale = compensatedLengthScale(
        base: engine.lengthScale, speed: speed, pitch: pitch);
    final cache = await _cache();
    final key = ClipCache.key(
      pack: pack.id,
      version: pack.version,
      phonemes: phonemes,
      lengthScale: lengthScale,
      pitch: pitch,
    );
    final file = cache.hit(key) ??
        cache.put(
            key,
            await _encode(
                await engine.synthesize(phonemes, lengthScale: lengthScale),
                pitch,
                engine.sampleRate));
    return Clip(
      path: file.path,
      format: ClipFormat.wav,
      duration: pcmDuration((file.lengthSync() - 44) ~/ 2, engine.sampleRate),
    );
  }

  Future<NeuralEngine> _engine(VoicePack pack) {
    final loading = _engines[pack.id] ??= () async {
      final files = await _packs.files(pack);
      if (files == null) {
        throw VoiceUnavailable('voice pack ${pack.id} missing');
      }
      return _load(pack, files);
    }();
    // A failed load is tried again with a later show.
    loading.then<void>((_) {}, onError: (Object _) {
      _engines.remove(pack.id);
    }).ignore();
    return loading;
  }
}

/// A line dropped by [NeuralVoice.stop] before it was rendered.
final class _Dropped implements Exception {
  const _Dropped();
}

Future<NeuralEngine> _loadOnnx(VoicePack pack, VoicePackFiles files) =>
    OnnxVoice.load(languageOf(pack.language), files);

Future<Uint8List> _encodeInIsolate(
        Float32List samples, double pitch, int sampleRate) =>
    Isolate.run(() => wavBytes(resample(samples, pitch), sampleRate));
