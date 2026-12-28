// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show VoiceSource;
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show figureCatalogProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../../stage/stage.dart';
import '../domain/stage_preview.dart';
import '../domain/stage_set_show.dart';
import 'stage_theater_images.dart';

/// The lines of the automatic shows, in the app language.
ShowTexts showTexts(AppLocalizations l10n) => (
      opening: l10n.showOpening,
      hello: l10n.showHello,
      helloUnnamed: l10n.showHelloUnnamed,
      ending: l10n.showEnding,
      unnamed: l10n.figureUnnamed,
    );

/// Plays [set] through in the theater: its screens in path order (see [buildStageSetShow]),
/// its live figures whose library figure is [available] in place, then the [extras] from the
/// library entering on the first screen. A [stored] stage set uses its stored flat images
/// ([StageSetCatalog.showImages]). Tells with a snack bar if an image could not be painted.
Future<void> playStageSet(
  BuildContext context,
  ProviderContainer providers,
  StageSet set, {
  required bool Function(FigureRef figure) available,
  List<ShowFigure> extras = const [],
  bool stored = true,
  VoiceSource? voice,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final casting =
      stageSetCasting(set, extras: extras.length, available: available);
  final images = await providers
      .read(stageSetCatalogProvider)
      .showImages(set, casting, stored: stored);
  if (images.failed) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
  }
  if (!context.mounted) return;
  final script = buildStageSetShow(set,
      casting: casting,
      flats: images.flats,
      tiles: images.tiles,
      extras: extras,
      texts: showTexts(l10n),
      onwards: l10n.showOnwards);
  final setting = set.setting;
  openShow(context, providers, script,
      previews: images.previews,
      lights: images.lights,
      clouds: images.clouds,
      pictures: images.pictures,
      setting: [if (setting != null && setting.trim().isNotEmpty) setting],
      voice: voice);
}

/// Opens the theater with [script] (validated; the builders only make valid scripts) on the
/// family's images and the in-memory [previews] with their [lights], [clouds] and [pictures].
void openShow(
    BuildContext context, ProviderContainer providers, StoryScript script,
    {Map<String, Uint8List> previews = const {},
    Map<DrawingRef, List<ScreenLight>> lights = const {},
    Map<DrawingRef, List<ScreenCloud>> clouds = const {},
    Map<DrawingRef, PictureArea> pictures = const {},
    List<String> setting = const [],
    VoiceSource? voice}) {
  switch (validateScript(script)) {
    case ValidScript valid:
      final languageCode = Localizations.localeOf(context).languageCode;
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TheaterScreen(
          script: valid,
          language: languageCode == 'de' ? 'de-DE' : 'en-US',
          images: StageTheaterImages(providers.read(figureCatalogProvider),
              providers.read(stageSetCatalogProvider),
              previews: previews,
              lights: lights,
              clouds: clouds,
              pictures: pictures,
              setting: setting),
          voice: voice,
        ),
      ));
    case InvalidScript(:final issues):
      // The builders only make valid scripts (covered by tests); guard against a broken edit.
      throw StateError('The show script is invalid: $issues');
  }
}
