// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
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

final class _MemoryStore implements LookChoiceStore {
  @override
  Future<LookChoice> read() async => LookChoice.defaults;

  @override
  Future<void> write(LookChoice choice) async {}
}

/// The app with the look's scope as the shell builds it, showing [home]. [preset] is the
/// family's choice; [sounds] hears the look's sounds; [visits] counts the visits (a seeded
/// log); [media] gives the painter its resources, so things really draw in.
Widget scopedLookApp({
  required Widget home,
  String preset = 'kids',
  LookChoice? choice,
  InterfaceSounds? sounds,
  VisitLog? visits,
  MediaResources? media,
  bool disableAnimations = false,
  Key? key,
}) =>
    ProviderScope(
      key: key,
      overrides: [
        initialLookChoiceProvider
            .overrideWithValue(choice ?? LookChoice(preset: PresetId(preset))),
        lookChoiceStoreProvider.overrideWithValue(_MemoryStore()),
        lookCatalogProvider.overrideWith((ref) => testCatalog),
        iconLibraryProvider.overrideWith((ref) => testIcons),
        soundMapProvider.overrideWith((ref) => testSounds),
        if (sounds != null) interfaceSoundsProvider.overrideWithValue(sounds),
      ],
      child: KritzelThemeScope(
        visits: visits,
        media: media,
        child: Builder(
          builder: (context) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: KritzelThemeScope.of(context).material,
              navigatorObservers: [kritzelRouteObserver(context)],
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, app) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(disableAnimations: disableAnimations),
                child: app!,
              ),
              home: home,
            );
          },
        ),
      ),
    );
