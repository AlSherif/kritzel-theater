// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/bundled_look_source.dart';
import '../data/preferences_look_choice_store.dart';
import '../data/sound_codec.dart';
import '../domain/interface_sounds.dart';
import '../domain/look_catalog.dart';
import '../domain/look_choice.dart';
import '../domain/look_definitions.dart';
import '../domain/look_memory.dart';
import '../domain/look_source.dart';

/// The app's own source of the definitions: the bundled files of the app's asset bundle.
final _appSource = BundledLookSource();

/// Where the look's definitions come from (the bundled files; a test overrides it).
final lookSourceProvider = Provider<LookSource>((ref) => _appSource);

LookCatalog? _bundled;

/// The look's definitions. The app's bundled catalog is read once per app run and kept when it
/// read without a problem (a failed read is tried again next time); any other source is read
/// each time. Keeps the catalog, not the Future: a Future kept across zones (one widget test's)
/// would never complete in another.
final lookCatalogProvider = FutureProvider<LookCatalog>((ref) async {
  final source = ref.watch(lookSourceProvider);
  if (!identical(source, _appSource)) return source.load();
  if (_bundled case final cached?) return cached;
  final catalog = await source.load();
  if (catalog.problems.isEmpty) _bundled = catalog;
  return catalog;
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

  /// The last save, so saves run one after another and never mix two choices.
  Future<void> _saving = Future.value();

  /// Switches to [choice] at once and saves it, after any save still running. When the save
  /// fails, the look goes back to what it was (unless another choice came since) and the error
  /// is passed on.
  Future<void> choose(LookChoice choice) async {
    final before = state;
    state = choice;
    final store = ref.read(lookChoiceStoreProvider);
    final previous = _saving;
    final done = Completer<void>();
    _saving = done.future;
    try {
      await previous;
      await store.write(choice);
    } on Object {
      if (state == choice) state = before;
      rethrow;
    } finally {
      done.complete();
    }
  }
}

final lookChoiceProvider =
    NotifierProvider<LookChoiceNotifier, LookChoice>(LookChoiceNotifier.new);

/// Where the app keeps what it remembers about choosing the look (tests override it).
final lookMemoryStoreProvider =
    Provider<LookMemoryStore>((ref) => PreferencesLookChoiceStore());

/// What was remembered when the app started, read by the shell before the first frame like
/// the choice. Null where nobody read it (a test, a lab): then nothing is asked and nothing is
/// offered, because nobody knows what was asked before.
final initialLookMemoryProvider = Provider<LookMemory?>((ref) => null);

/// What the app remembers about choosing the look (plan look-setting); null: not read, so no
/// question and no offer. Changes show at once and are saved one after another; a failed save
/// keeps the change for this app run and passes the error on.
class LookMemoryNotifier extends Notifier<LookMemory?> {
  @override
  LookMemory? build() => ref.watch(initialLookMemoryProvider);

  Future<void> _saving = Future.value();

  Future<void> _change(LookMemory Function(LookMemory) change) async {
    final before = state;
    if (before == null) return;
    final next = change(before);
    if (next == before) return;
    state = next;
    final store = ref.read(lookMemoryStoreProvider);
    final previous = _saving;
    final done = Completer<void>();
    _saving = done.future;
    try {
      await previous;
      await store.writeMemory(next);
    } finally {
      done.complete();
    }
  }

  /// The question is put in front of this install: it stays due until it is answered.
  Future<void> askFirstStart() =>
      _change((m) => m.copyWith(firstStartAsked: true));

  /// The question is behind this install (answered, "Later", or an install that needs none).
  /// [picked] is the look that was picked there: it stays noted until the shell has done
  /// what follows the pick ([settleFirstStartLook]).
  Future<void> finishFirstStart({PresetId? picked}) => _change(
      (m) => m.copyWith(firstStartDone: true).withFirstStartLook(picked?.id));

  /// What follows the first start's pick is done: nothing is left open.
  Future<void> settleFirstStartLook() =>
      _change((m) => m.withFirstStartLook(null));

  /// The matching look was offered for the story audience [audienceId].
  Future<void> rememberLookOffer(String audienceId) => _change(
      (m) => m.copyWith(offeredLookFor: {...m.offeredLookFor, audienceId}));

  /// The matching story audience was offered for the look [presetId].
  Future<void> rememberAudienceOffer(String presetId) => _change((m) =>
      m.copyWith(offeredAudienceFor: {...m.offeredAudienceFor, presetId}));
}

final lookMemoryProvider =
    NotifierProvider<LookMemoryNotifier, LookMemory?>(LookMemoryNotifier.new);

/// The preset to show: the chosen one, or the default (`kids`) for an unknown id or while the
/// definitions load ([builtInKidsPreset]).
final currentPresetProvider = Provider<LookPreset>((ref) {
  final id = ref.watch(lookChoiceProvider.select((c) => c.preset));
  final catalog = ref.watch(lookCatalogProvider).value;
  return catalog?.presetOrDefault(id) ?? builtInKidsPreset;
});

/// The port the look's sounds are played through (plan motion-and-sound; ADR-0031). Silent
/// until the app shell wires it to `audio` (`lib/app/look_sound_wiring.dart`): tests and the
/// developer gallery hear nothing.
final interfaceSoundsProvider =
    Provider<InterfaceSounds>((ref) => const SilentSounds());

SoundMap? _bundledSounds;

/// Which sound each kind of event makes (`assets/themes/sounds.json`), read once per app run
/// and kept when it read without a problem (see [lookCatalogProvider]).
final soundMapProvider = FutureProvider<SoundMap>((ref) async {
  if (_bundledSounds case final cached?) return cached;
  final map = await loadBundledSounds();
  if (map.problems.isEmpty) _bundledSounds = map;
  return map;
});
