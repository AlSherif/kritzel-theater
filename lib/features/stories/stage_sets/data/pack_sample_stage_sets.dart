// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:kritzel_theater/features/resources/resources.dart'
    show SampleFiles;

import '../domain/sample_stage_sets.dart';
import '../domain/stage_set.dart';
import '../domain/stage_set_library.dart';
import 'sample_stage_set_codec.dart';

/// [SampleStageSets] on the stage set store: each sample stage set read from the pack
/// ([decodeSampleStageSet]) and saved under its id unless one is stored. Its flat images are
/// painted on first use, like those of a stage set whose painting failed at save.
final class PackSampleStageSets implements SampleStageSets {
  PackSampleStageSets(this._library);

  final StageSetLibrary _library;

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
