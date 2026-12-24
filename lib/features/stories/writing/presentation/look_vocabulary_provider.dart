// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../../script/script.dart'
    show EffectVocabulary, LookAxis, LookEntry, LookVocabulary;

/// The vocabulary before the app shell wired one (plan scene-looks, Decision 8): every call
/// throws `StateError('LookVocabulary not wired')`, so a writer without the theater's looks
/// fails visibly instead of writing without them.
class UnwiredLookVocabulary implements LookVocabulary {
  const UnwiredLookVocabulary();

  @override
  Future<List<LookEntry>> entries(LookAxis axis) =>
      throw StateError('LookVocabulary not wired');

  @override
  Future<EffectVocabulary> effects() =>
      throw StateError('LookVocabulary not wired');
}

/// The looks the writer may name (ADR-0028): the theater's definitions, wired by the app shell
/// (`lib/app/stage_wiring.dart`), as `StoryStage` (ADR-0023); unwired until then.
final lookVocabularyProvider =
    Provider<LookVocabulary>((ref) => const UnwiredLookVocabulary());

/// The overrides that wire [vocabulary] into the module. The composition root applies them
/// (`stageOverrides()` in `appOverrides()`); tests that write stories apply them or a fake.
List<Override> lookVocabularyOverrides(LookVocabulary vocabulary) =>
    [lookVocabularyProvider.overrideWithValue(vocabulary)];

/// The overrides that wire the vocabulary [build] makes from the container (review "Lighting &
/// looks", F5: the theater's vocabulary on its look catalog provider, so a test's override of
/// that provider reaches the writer too). The composition root applies them.
List<Override> lookVocabularyOverridesFrom(
        LookVocabulary Function(Ref ref) build) =>
    [lookVocabularyProvider.overrideWith(build)];
