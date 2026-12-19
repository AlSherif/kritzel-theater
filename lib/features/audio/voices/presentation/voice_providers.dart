// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../playback/playback.dart';
import '../data/bundled_voice_packs.dart';
import '../data/neural_voice.dart';
import '../data/routing_voice.dart';
import '../domain/voice_packs.dart';
import '../domain/voice_source.dart';

/// The app's own voices of this build: the one place that chooses where the voice packs come from
/// (bundled today; a store or F-Droid flavour changes only this line, review C3). The licences
/// page, the own voice and the Voices settings all read it.
final voicePacksProvider = Provider<VoicePacks>((ref) => BundledVoicePacks());

/// The app's own voice over [voicePacksProvider], kept while the app runs (a pack's models load
/// once).
final ownVoiceProvider = Provider<NeuralVoice>((ref) => NeuralVoice.device(
    packs: ref.watch(voicePacksProvider), playback: DevicePlayback()));

/// Makes the voice of a show on this device: each line goes to the app's own voice or to the
/// device's text-to-speech, as the family chose. One per show (a voice keeps per-show state).
final deviceVoiceProvider = Provider<VoiceSource Function()>((ref) {
  final own = ref.watch(ownVoiceProvider);
  return () => RoutingVoice.device(own);
});
