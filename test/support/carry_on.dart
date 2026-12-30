// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:kritzel_theater/app/home_figures.dart' show homeFiguresProvider;
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show Drawing, Figure, FigureCatalog;
import 'package:kritzel_theater/features/stories/library/domain/story_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/stage_sets.dart'
    show StageSetLibrary;
import 'package:kritzel_theater/features/stories/stories.dart'
    show MadeTogether, madeTogetherProvider;

/// Home's "Carry on" over empty libraries (nothing to carry on with), for tests that pump the
/// start screen without the family's libraries: the real ones would open their databases in
/// the app's documents folder. [homeFigures]: what home's decoration reads (default: none).
List<Override> nothingToCarryOn({FigureCatalog? homeFigures}) => [
      madeTogetherProvider.overrideWithValue(MadeTogether(
          figures: _NoFigures(),
          stageSets: _NoStageSets(),
          stories: _NoStories())),
      // home's decoration reads the figures the same way
      homeFiguresProvider.overrideWithValue(homeFigures ?? _NoFigures()),
    ];

final class _NoFigures implements FigureCatalog {
  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<Drawing>> drawings() async => const [];

  @override
  Future<List<Figure>> figures(
          {Object? drawing, bool withPlates = false}) async =>
      const [];

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _NoStageSets implements StageSetLibrary {
  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _NoStories implements StoryLibrary {
  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<StorySummary>> stories() async => const [];

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
