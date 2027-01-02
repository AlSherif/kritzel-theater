// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/audio/playback/data/audio_player_playback.dart';
import 'package:kritzel_theater/features/audio/playback/domain/audio_playback.dart';

/// The clip player over a fake platform side of `audioplayers`. The fake does what the plugin's
/// iOS side does (audioplayers_darwin 6.5.0, `WrappedMediaPlayer.onSoundComplete`): a while after
/// it reported a clip's end it releases that player, and a source being loaded on it then is
/// never answered: the likely cause of the shows that stood still in the nightly runs 53273681593
/// and 52078373019.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  late _FakePlatform platform;
  late Directory dir;
  late Clip clip;

  setUp(() {
    platform = _FakePlatform(messenger);
    dir = Directory.systemTemp.createTempSync('clip_player');
    final file = File('${dir.path}/line.wav')..writeAsBytesSync([0]);
    clip = Clip(
        path: file.path,
        format: ClipFormat.wav,
        duration: const Duration(milliseconds: 50));
  });
  tearDown(() {
    platform.remove();
    dir.deleteSync(recursive: true);
  });

  const soon = Duration(seconds: 5);

  test('clip after clip plays, each one asked for the moment the last ended',
      () async {
    final playback = AudioPlayerPlayback();
    for (var i = 0; i < 4; i++) {
      await playback.play(clip).timeout(soon,
          onTimeout: () =>
              fail('clip ${i + 1} never ended: ${platform.calls}'));
    }
    expect(platform.calls.where((c) => c == 'resume'), hasLength(4));
    await playback.dispose();
    expect(platform.players, isEmpty, reason: 'every native player is freed');
  });

  test('a player that never answers fails the clip after the start limit',
      () async {
    platform.answersSources = false;
    final playback =
        AudioPlayerPlayback(startLimit: const Duration(milliseconds: 200));
    await expectLater(
        playback.play(clip).timeout(soon), throwsA(isA<PlaybackUnavailable>()));
    // The next clip plays: nothing of the stuck one is left.
    platform.answersSources = true;
    await playback.play(clip).timeout(soon);
    await playback.dispose();
  });

  test('the start limit does not run while paused', () async {
    platform.answersSources = false;
    final playback =
        AudioPlayerPlayback(startLimit: const Duration(milliseconds: 200));
    var failed = false;
    final playing =
        playback.play(clip).then<void>((_) {}, onError: (_) => failed = true);
    await playback.pause();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(failed, isFalse);
    await playback.resume();
    await playing.timeout(soon);
    expect(failed, isTrue);
    await playback.dispose();
  });

  test('stop ends a clip that is still starting, and it is never heard',
      () async {
    platform.answersSources = false;
    final playback = AudioPlayerPlayback();
    final playing = playback.play(clip);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await playback.stop().timeout(soon);
    await playing.timeout(soon);
    expect(platform.calls, isNot(contains('resume')));
    await playback.dispose();
  });

  test('a paused clip holds and goes on; a missed end is covered by the grace',
      () async {
    platform.reportsEnds = false;
    final playback =
        AudioPlayerPlayback(grace: const Duration(milliseconds: 100));
    var ended = false;
    final playing = playback.play(clip).then((_) => ended = true);
    await platform.resumed.future.timeout(soon);
    await playback.pause();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(ended, isFalse);
    await playback.resume();
    await playing.timeout(soon);
    expect(platform.calls, contains('pause'));
    await playback.dispose();
  });
}

/// The platform side of `audioplayers` with the iOS side's late release.
class _FakePlatform {
  _FakePlatform(this._messenger) {
    _messenger
      ..setMockMethodCallHandler(_global, (_) async => 1)
      ..setMockMethodCallHandler(_methods, _handle);
  }

  static const _methods = MethodChannel('xyz.luan/audioplayers');
  static const _global = MethodChannel('xyz.luan/audioplayers.global');
  static const _clipLength = Duration(milliseconds: 50);

  /// How long after a clip's end the iOS side releases its player (its seek to the start).
  static const _lateRelease = Duration(milliseconds: 30);

  final TestDefaultBinaryMessenger _messenger;
  final calls = <String>[];
  final players = <String>{};
  final resumed = Completer<void>();
  var answersSources = true;
  var reportsEnds = true;

  /// How often each player was released: a source that loads across a release is lost.
  final _releases = <String, int>{};

  Future<Object?> _handle(MethodCall call) async {
    final id = (call.arguments as Map)['playerId'] as String;
    calls.add(call.method);
    switch (call.method) {
      case 'create':
        players.add(id);
        _messenger.setMockMethodCallHandler(
            MethodChannel('xyz.luan/audioplayers/events/$id'), (_) async => 1);
      case 'dispose':
        players.remove(id);
        _release(id);
      case 'stop' || 'release':
        _release(id);
      case 'setSourceUrl':
        final releases = _releases[id];
        // Loading takes longer than the late release of a clip that has just ended.
        await Future<void>.delayed(_lateRelease * 2);
        if (!answersSources || releases != _releases[id]) {
          return Completer<Object?>().future;
        }
        _send(id, {'event': 'audio.onPrepared', 'value': true});
      case 'resume':
        if (!resumed.isCompleted) resumed.complete();
        if (reportsEnds) {
          Timer(_clipLength, () {
            _send(id, {'event': 'audio.onComplete'});
            Timer(_lateRelease, () => _release(id));
          });
        }
    }
    return 1;
  }

  void _release(String id) => _releases[id] = (_releases[id] ?? 0) + 1;

  void _send(String id, Map<String, Object> event) {
    if (!players.contains(id)) return;
    _messenger.handlePlatformMessage('xyz.luan/audioplayers/events/$id',
        const StandardMethodCodec().encodeSuccessEnvelope(event), (_) {});
  }

  void remove() {
    _messenger
      ..setMockMethodCallHandler(_global, null)
      ..setMockMethodCallHandler(_methods, null);
  }
}
