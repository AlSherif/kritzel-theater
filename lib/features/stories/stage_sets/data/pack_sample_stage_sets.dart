// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/resources/resources.dart'
    show SampleFiles;

import '../domain/sample_stage_sets.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_flats.dart';
import '../domain/stage_set_library.dart';
import 'sample_stage_set_codec.dart';

/// [SampleStageSets] on the stage set store: each sample stage set read from the pack
/// ([decodeSampleStageSet]) and saved under its id unless one is stored. Its flat images are
/// painted with [StageSetFlats] after the install ([paintFlats]); without [flats] (tests) and
/// for one that fails they are painted on first use, like those of a stage set whose painting
/// failed at save.
final class PackSampleStageSets implements SampleStageSets {
  PackSampleStageSets(this._library, {StageSetFlats? flats}) : _flats = flats;

  final StageSetLibrary _library;
  final StageSetFlats? _flats;

  @override
  Future<void> paintFlats(Iterable<String> ids) async {
    final flats = _flats;
    if (flats == null) return;
    for (final id in ids) {
      try {
        final set = await _library.stageSet(StageSetId(id));
        if (set == null) continue;
        // One screen after the other, as `StageSetFromPictures.save` paints them.
        for (final screen in set.screens) {
          for (final paint in [flats.flatOf, flats.tileFlatOf]) {
            try {
              await paint(set.id, screen);
            } on Object {
              // Painted on first use (no details logged).
            }
          }
        }
      } on Object {
        // The stage set can't be read now: its flats are painted on first use.
      }
    }
  }

  @override
  Future<Set<String>> install(SampleFiles files, Iterable<String> ids) async {
    final there = <String>{};
    for (final id in ids) {
      try {
        if (await _library.stageSet(StageSetId(id)) == null) {
          final json =
              jsonDecode(utf8.decode(await files(sampleStageSetFile(id))));
          await _library.save(decodeSampleStageSet(json, id));
        }
        there.add(id);
      } on Object {
        // Left out: tried again at the next start (no details logged).
      }
    }
    return there;
  }
}
