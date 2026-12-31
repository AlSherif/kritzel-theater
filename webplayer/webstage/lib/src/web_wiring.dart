// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kritzel_theater/features/audio/audio_model.dart'
    show AudioPlayback, Clip, SoundFocus;
import 'package:kritzel_theater/features/stories/stories_model.dart'
    show StoryAudience;
import 'package:kritzel_theater/features/theater/theater_stage.dart';

import 'browser_voice.dart';
import 'page_port.dart';
import 'voice_choice.dart';

/// The page the player runs in; `main.dart` wires the browser, the tests a fake.
final stagePageProvider = Provider<StagePage>((ref) => throw StateError(
    'stagePageProvider is not wired: override it in the web root (main.dart)'));

/// The voices the browser lists (all; the voice keeps only the local ones), read again each
/// time the browser's list changes.
final browserVoicesProvider =
    StreamProvider<List<BrowserVoiceInfo>>((ref) async* {
  final page = ref.watch(stagePageProvider);
  yield await page.voices();
  await for (final _ in page.voicesChanged) {
    yield await page.voices();
  }
});

/// The player page's sound settings: sound on or off and the picked voice per language.
final voiceSettingsProvider =
    NotifierProvider<VoiceSettingsNotifier, VoiceSettings>(
        VoiceSettingsNotifier.new);

final class VoiceSettingsNotifier extends Notifier<VoiceSettings> {
  @override
  VoiceSettings build() => const VoiceSettings();

  void sound(bool on) => state = state.copyWith(sound: on);

  void pick(String language, String voiceUri) =>
      state = state.copyWith(picked: {...state.picked, language: voiceUri});
}

/// The web stage's wiring of the theater's ports (ADR-0040; plan web-stage-spike, Decision 6):
/// the stage's sound ([stageSoundProvider]) with the browser's voice of the operating system
/// ([BrowserVoice]), the one sound focus and a silent player (a bundle carries no recorded
/// lines); a show without a story plays for the little ones ([showAudienceProvider]; every
/// bundled story names its own audience).
List<Override> webStageOverrides(StagePage page) {
  final focus = SoundFocus();
  return [
    stagePageProvider.overrideWithValue(page),
    stageSoundProvider.overrideWith((ref) => StageSound(
          voice: () => BrowserVoice.live(
              page.speech,
              () => ref.read(browserVoicesProvider).value ?? const [],
              ref.read(voiceSettingsProvider)),
          focus: focus,
          playback: () =>
              (player: const SilentPlayback(), release: () async {}),
        )),
    showAudienceProvider
        .overrideWith((ref) => () async => StoryAudience.little),
  ];
}

/// Plays no recorded line: a bundle carries none (plan web-stage-spike, Decision 6).
final class SilentPlayback implements AudioPlayback {
  const SilentPlayback();

  @override
  Future<void> play(Clip clip) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}
}
