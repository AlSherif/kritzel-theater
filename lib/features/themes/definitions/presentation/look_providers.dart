// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/bundled_look_source.dart';
import '../data/preferences_look_choice_store.dart';
import '../domain/look_catalog.dart';
import '../domain/look_choice.dart';
import '../domain/look_definitions.dart';
import '../domain/look_source.dart';

/// Where the look's definitions come from (the bundled files; a test overrides it).
final lookSourceProvider = Provider<LookSource>((ref) => BundledLookSource());

LookCatalog? _bundled;

/// The look's definitions, read once per app run and kept. Keeps the catalog, not the Future:
/// a Future kept across zones (one widget test's) would never complete in another.
final lookCatalogProvider = FutureProvider<LookCatalog>((ref) async {
  final source = ref.watch(lookSourceProvider);
  if (source is! BundledLookSource) return source.load();
  return _bundled ??= await source.load();
});

/// Where the family's choice is kept (tests override it).
final lookChoiceStoreProvider =
    Provider<LookChoiceStore>((ref) => PreferencesLookChoiceStore());

/// The choice read before the app starts (the shell overrides it once it reads the store before
/// the first frame, as it does for the app's language), so the first frame already has the
/// family's look.
final initialLookChoiceProvider =
    Provider<LookChoice>((ref) => LookChoice.defaults);

/// The family's look choice now; [LookChoiceNotifier.choose] changes and saves it.
class LookChoiceNotifier extends Notifier<LookChoice> {
  @override
  LookChoice build() => ref.watch(initialLookChoiceProvider);

  /// Switches to [choice] at once and saves it.
  Future<void> choose(LookChoice choice) async {
    state = choice;
    await ref.read(lookChoiceStoreProvider).write(choice);
  }
}

final lookChoiceProvider =
    NotifierProvider<LookChoiceNotifier, LookChoice>(LookChoiceNotifier.new);

/// The preset to show: the chosen one, or the default (`kids`) for an unknown id or while the
/// definitions load ([builtInKidsPreset]).
final currentPresetProvider = Provider<LookPreset>((ref) {
  final id = ref.watch(lookChoiceProvider.select((c) => c.preset));
  final catalog = ref.watch(lookCatalogProvider).value;
  return catalog?.presetOrDefault(id) ?? builtInKidsPreset;
});
