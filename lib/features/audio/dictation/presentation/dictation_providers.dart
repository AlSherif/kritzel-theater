// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/dictation_channel.dart';
import '../data/dictation_preferences.dart';
import '../domain/dictation.dart';

/// The dictation of this device ([deviceDictation]; tests override it with a fake).
final dictationProvider = Provider<Dictation>((ref) => deviceDictation());

/// The parent's dictation setting (`audio.dictation.allowDeviceService`).
final dictationPreferencesProvider =
    Provider<DictationPreferences>((ref) => DictationPreferences());

/// The BCP 47 tag dictation listens in for the app language [languageCode] (Decision 6: the
/// app's language; later the story's).
String dictationLanguageFor(String languageCode) =>
    languageCode == 'de' ? 'de-DE' : 'en-US';
