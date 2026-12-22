// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:io';

import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/looks/data/bundled_look_source.dart';
import 'package:kritzel_theater/features/theater/looks/data/look_codec.dart';
import 'package:kritzel_theater/features/theater/looks/looks.dart';

export 'package:kritzel_theater/features/stories/stories.dart'
    show lookVocabularyOverrides;

/// The theater's shipped look definitions, read from the asset files (no asset bundle needed).
final shippedLookCatalog = lookCatalogOf({
  for (final f in lookFileNames) f: File('$lookAssetDir/$f').readAsStringSync(),
});

/// The writer's vocabulary as the app wires it: the shipped definitions.
final shippedVocabulary = TheaterLookVocabulary(() async => shippedLookCatalog);

/// [vocabulary]'s entries of every axis as the request carries them.
Future<LookChoices> choicesOf(LookVocabulary vocabulary) async => LookChoices({
      for (final axis in LookAxis.values) axis: await vocabulary.entries(axis),
    });

/// The shipped looks as a request's choices.
Future<LookChoices> shippedChoices() => choicesOf(shippedVocabulary);

/// The shipped looks as a request's choices, read at once.
final shippedLookChoices = LookChoices({
  for (final axis in LookAxis.values)
    axis: lookEntries(shippedLookCatalog, axis),
});
