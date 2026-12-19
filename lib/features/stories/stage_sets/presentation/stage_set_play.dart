// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/audio/audio.dart' show VoiceSource;
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:kritzel_theater/features/story_script/story_script.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_localizations.dart';
import '../domain/stage_preview.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_flats.dart';
import '../domain/stage_set_show.dart';
import 'stage_theater_images.dart';
import 'stage_sets_providers.dart';

/// The lines of the automatic shows, in the app language.
ShowTexts showTexts(AppLocalizations l10n) => (
      opening: l10n.showOpening,
      hello: l10n.showHello,
      helloUnnamed: l10n.showHelloUnnamed,
      ending: l10n.showEnding,
      unnamed: l10n.figureUnnamed,
    );

/// The images a play-through of a stage set stands on: [flats] by screen id, the ways'
/// [tiles] by the id of the screen they lead into, the in-memory [previews] among them, and
/// whether painting one [failed] (it plays on paper then).
typedef StageSetShowImages = ({
  Map<ScreenId, DrawingRef> flats,
  Map<ScreenId, DrawingRef> tiles,
  Map<String, Uint8List> previews,
  bool failed,
});

/// Paints or looks up the images of a play-through of [set] with [casting]. A [stored] stage
/// set uses its stored flat images where nothing is painted still beyond them; otherwise (an
/// unsaved draft in the editor, or a screen with roles over the cast limit) an image is painted
/// for this show only.
Future<StageSetShowImages> stageSetShowImages(
    StageSetFlats flats, StageSet set, StageSetCasting casting,
    {required bool stored}) async {
  final screenFlats = <ScreenId, DrawingRef>{};
  final tiles = <ScreenId, DrawingRef>{};
  final previews = <String, Uint8List>{};
  var failed = false;
  DrawingRef preview(Uint8List bytes) {
    final key = 'preview-${newStageSetId()}';
    previews[key] = bytes;
    return DrawingRef(key);
  }

  for (final screen in set.screens) {
    try {
      final still = casting.stillOn(screen);
      if (stored && still.isEmpty) {
        if (await flats.flatOf(set.id, screen) case final flat?) {
          screenFlats[screen.id] = DrawingRef(flat.value);
        }
      } else {
        screenFlats[screen.id] =
            preview(await flats.previewFlat(screen, still));
      }
    } catch (_) {
      // An unreadable file: this screen plays on paper.
      failed = true;
    }
    if (tileRecipe(screen) == null) continue;
    try {
      if (stored) {
        if (await flats.tileFlatOf(set.id, screen) case final flat?) {
          tiles[screen.id] = DrawingRef(flat.value);
        }
      } else if (await flats.previewTile(screen) case final bytes?) {
        tiles[screen.id] = preview(bytes);
      }
    } catch (_) {
      failed = true;
    }
  }
  return (
    flats: screenFlats,
    tiles: tiles,
    previews: previews,
    failed: failed,
  );
}

/// Plays [set] through in the theater: its screens in path order (see [buildStageSetShow]),
/// its live figures whose library figure is [available] in place, then the [extras] from the
/// library entering on the first screen. [stored]: see [stageSetShowImages]. Tells with a
/// snack bar if an image could not be painted.
Future<void> playStageSet(
  BuildContext context,
  WidgetRef ref,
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
  final images = await stageSetShowImages(
      ref.read(stageSetFlatsProvider), set, casting,
      stored: stored);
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
  openShow(context, ref, script, previews: images.previews, voice: voice);
}

/// Opens the theater with [script] (validated; the builders only make valid scripts) on the
/// family's images and the in-memory [previews].
void openShow(BuildContext context, WidgetRef ref, StoryScript script,
    {Map<String, Uint8List> previews = const {}, VoiceSource? voice}) {
  switch (validateScript(script)) {
    case ValidScript valid:
      final languageCode = Localizations.localeOf(context).languageCode;
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => TheaterScreen(
          script: valid,
          language: languageCode == 'de' ? 'de-DE' : 'en-US',
          images: StageTheaterImages(ref.read(figureCatalogProvider),
              ref.read(stageSetLibraryProvider),
              previews: previews),
          voice: voice,
        ),
      ));
    case InvalidScript(:final issues):
      // The builders only make valid scripts (covered by tests); guard against a broken edit.
      throw StateError('The show script is invalid: $issues');
  }
}
