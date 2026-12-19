// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kritzel_theater/features/stories/script/script.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/stage_set.dart';
import '../domain/stage_set_show.dart';

/// Where the stage sets' screens open a show (ADR-0023): the theater's Play through and Try on
/// stage. `stories` doesn't use `theater`; the app shell wires the theater's implementation
/// (through the library's `storyStageOverrides`, which gives the same instance to the story
/// screens' `StoryStage`). The stage sets' tab and editor read it from [showStageProvider].
abstract interface class ShowStage {
  /// Plays [set] through in the theater: its screens in path order, its live figures whose
  /// library figure is [available] in place, then the [extras] entering on the first screen.
  /// A [stored] stage set uses its stored flat images; an unsaved draft is painted for this
  /// show only. Completes once the show has opened.
  Future<void> playStageSet(
    BuildContext context,
    StageSet set, {
    required bool Function(FigureRef figure) available,
    List<ShowFigure> extras = const [],
    bool stored = true,
  });

  /// Opens "Try on stage", with [stageSet] chosen if given. Completes when it is closed.
  Future<void> tryOnStage(BuildContext context, {StageSetId? stageSet});
}

/// The stage before the app shell wired one: every call throws (a wiring mistake, never a
/// family's situation).
class UnwiredShowStage implements ShowStage {
  const UnwiredShowStage();

  static Never _unwired() => throw StateError('StoryStage not wired');

  @override
  Future<void> playStageSet(BuildContext context, StageSet set,
          {required bool Function(FigureRef figure) available,
          List<ShowFigure> extras = const [],
          bool stored = true}) =>
      _unwired();

  @override
  Future<void> tryOnStage(BuildContext context, {StageSetId? stageSet}) =>
      _unwired();
}

/// The stage the stage sets' screens open shows on; unwired until the app shell overrides it.
final showStageProvider =
    Provider<ShowStage>((ref) => const UnwiredShowStage());
