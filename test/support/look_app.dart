// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/themes/definitions/data/sound_codec.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import 'look.dart';
import 'media.dart';

// What the motion and sound tests share (plan motion-and-sound): an app built the way
// `KritzelTheaterApp` builds it (the scope above `MaterialApp`, the theme's screen changes,
// the visits' observer), the bundled sounds map and a port that writes down what it plays.

/// The bundled sounds map, read from `assets/themes/sounds.json`.
final SoundMap testSounds =
    decodeSounds(File('assets/themes/sounds.json').readAsStringSync());

/// An [InterfaceSounds] that keeps what it was asked to play.
final class HeardSounds implements InterfaceSounds {
  final List<SoundId> played = [];

  @override
  void play(SoundId id) => played.add(id);
}

/// A store in memory for the family's choice and what the app remembers about choosing it;
/// it keeps what was written.
final class MemoryLookStore implements LookChoiceStore, LookMemoryStore {
  MemoryLookStore(
      {this.choice = LookChoice.defaults, this.memory = LookMemory.fresh});

  LookChoice choice;
  LookMemory memory;
  final List<LookChoice> choices = [];
  final List<LookMemory> memories = [];

  /// The next writes of the choice fail (a full or broken store).
  var failChoiceWrites = false;

  @override
  Future<LookChoice> read() async => choice;

  @override
  Future<void> write(LookChoice choice) async {
    if (failChoiceWrites) throw StateError('the store is broken');
    this.choice = choice;
    choices.add(choice);
  }

  @override
  Future<LookMemory> readMemory() async => memory;

  @override
  Future<void> writeMemory(LookMemory memory) async {
    this.memory = memory;
    memories.add(memory);
  }
}

/// The app with the look's scope as the shell builds it, showing [home]. [preset] is the
/// family's choice; [sounds] hears the look's sounds; [visits] counts the visits (a seeded
/// log); [media] gives the painter its resources, so things really draw in. [memory] is what
/// the app remembers about choosing the look (none: nothing is asked or offered); [store]
/// keeps what is saved; [overrides] are the screen's own (its libraries).
Widget scopedLookApp({
  required Widget home,
  String preset = 'kids',
  LookChoice? choice,
  InterfaceSounds? sounds,
  VisitLog? visits,
  MediaResources? media,
  bool disableAnimations = false,
  LookMemory? memory,
  MemoryLookStore? store,
  Locale? locale,
  double textScale = 1,
  List<Override> overrides = const [],
  Key? key,
}) =>
    ProviderScope(
      key: key,
      overrides: [
        initialLookChoiceProvider.overrideWithValue(choice ??
            LookChoice(preset: PresetId(preset), sounds: sounds != null)),
        initialLookMemoryProvider.overrideWithValue(memory),
        lookChoiceStoreProvider.overrideWithValue(store ??= MemoryLookStore()),
        lookMemoryStoreProvider.overrideWithValue(store),
        lookCatalogProvider.overrideWith((ref) => testCatalog),
        iconLibraryProvider.overrideWith((ref) => testIcons),
        soundMapProvider.overrideWith((ref) => testSounds),
        if (sounds != null) interfaceSoundsProvider.overrideWithValue(sounds),
        ...overrides,
      ],
      child: KritzelThemeScope(
        visits: visits,
        media: media,
        child: Builder(
          builder: (context) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: KritzelThemeScope.of(context).material,
              themeAnimationDuration: Duration.zero,
              locale: locale,
              navigatorObservers: [kritzelRouteObserver(context)],
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, app) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                    disableAnimations: disableAnimations,
                    textScaler: TextScaler.linear(textScale)),
                child: app!,
              ),
              home: home,
            );
          },
        ),
      ),
    );

/// What a test's own `ProviderScope` or container needs so that [withLook] finds the look:
/// the bundled catalog, icons and sounds read from the repository, the preset [preset] and a
/// port that only writes down what it plays.
List<Override> lookOverrides({String preset = 'kids'}) {
  final store = MemoryLookStore();
  return [
    initialLookChoiceProvider
        .overrideWithValue(LookChoice(preset: PresetId(preset))),
    initialLookMemoryProvider.overrideWithValue(null),
    lookChoiceStoreProvider.overrideWithValue(store),
    lookMemoryStoreProvider.overrideWithValue(store),
    lookCatalogProvider.overrideWith((ref) => testCatalog),
    iconLibraryProvider.overrideWith((ref) => testIcons),
    soundMapProvider.overrideWith((ref) => testSounds),
    interfaceSoundsProvider.overrideWithValue(HeardSounds()),
  ];
}

/// [app] (a test's own `MaterialApp`) below the look's scope, for a screen that uses the
/// look's components; its `ProviderScope` carries [lookOverrides].
Widget withLook(Widget app) => KritzelThemeScope(child: app);

/// [app] (a test's own `MaterialApp`) with the look's scope and what the scope reads, for a
/// test that has no `ProviderScope` of its own; [overrides] are the test's own.
Widget lookScoped(Widget app, {List<Override> overrides = const []}) =>
    ProviderScope(
        overrides: [...lookOverrides(), ...overrides], child: withLook(app));
