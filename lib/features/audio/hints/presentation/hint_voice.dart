// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../voices/voices.dart';

/// The voice the hints speak with (plan screen-hints, Decision 5): the voice of a show on this
/// device ([deviceVoiceProvider]: the app's own voice or the device's text-to-speech, as the
/// family chose for the narrator, with the family's tempo); a fresh one per hint. Tests override
/// it with a fake that records the lines.
final hintVoiceProvider =
    Provider<VoiceSource Function()>((ref) => ref.watch(deviceVoiceProvider));

/// The BCP 47 tag a hint is spoken in for the app language [languageCode] (the voices' tags).
String hintLanguageFor(String languageCode) =>
    languageCode == 'de' ? 'de-DE' : 'en-US';
