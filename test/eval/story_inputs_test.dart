// SPDX-License-Identifier: AGPL-3.0-or-later

// The story evals' inputs stand as a family's stage set stands (fix of 2026-12-30): the
// taken-out figures are balanced by the app's own "make a stage set" functions, so an eval
// feeds the writer the sizes the app sends, and the request shows each as size 1.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart'
    show DefaultRole, SizeClass, StageFrame;
import 'package:kritzel_theater/features/stories/stage_sets/domain/balance_figures.dart'
    show BalanceTuning;
import 'package:kritzel_theater/features/stories/writing/writing.dart'
    show StoryRequestReady;

import 'story_eval.dart' show WriterPrompt, inputMaterial, requestOf;
import 'story_inputs.dart';

void main() {
  final photos = storyInputsSkip == null ? loadInputPhotos() : <InputPhoto>[];

  test('the taken-out figures are balanced, the painted ones stay as drawn',
      () {
    var changed = 0;
    for (final photo in photos) {
      for (final f in photo.figures) {
        if (!f.takenOut) {
          expect(f.scale, f.drawnScale, reason: f.id);
          continue;
        }
        if (f.scale != f.drawnScale) changed++;
        if (f.role != DefaultRole.actor) continue;
        final height = f.scale * StageFrame.figureHeightShare;
        final limit = f.data.sizeClass == SizeClass.huge
            ? BalanceTuning.maxHugeHeight
            : BalanceTuning.maxHeight;
        expect(height, lessThanOrEqualTo(limit + 1e-9), reason: f.id);
      }
    }
    // The drawings hold figures drawn taller than the stage lets an actor stand.
    expect(changed, greaterThan(0));
    expect([
      for (final photo in photos)
        for (final f in photo.figures)
          if (f.takenOut &&
              f.role == DefaultRole.actor &&
              f.data.sizeClass != SizeClass.huge &&
              f.drawnScale * StageFrame.figureHeightShare >
                  BalanceTuning.maxHeight)
            f.id,
    ], isNotEmpty,
        reason: 'no figure drawn over the limit: the check above proves '
            'nothing');
  }, skip: storyInputsSkip);

  test('a stage set input carries the balanced sizes; the request shows 1', () {
    for (final input in buildInputs(photos)) {
      if (input.kind != InputKind.stageSet) continue;
      final material = inputMaterial(input);
      final placed = {
        for (final p in material.stageSets.single.screens.single.figures)
          p.figure.id: p,
      };
      for (final f in input.places.single.placed) {
        expect(placed[f.id]!.scale, closeTo(f.scale, 1e-9), reason: f.id);
        expect(placed[f.id]!.x, closeTo(f.x, 1e-9), reason: f.id);
        expect(placed[f.id]!.y, closeTo(f.y, 1e-9), reason: f.id);
      }
      final request = switch (requestOf(
          input, WriterPrompt('sizes', input.id, 'de', 'Eine Geschichte.'))) {
        StoryRequestReady(:final request) => request,
        _ => throw StateError('too much: ${input.id}'),
      };
      final sizes = [
        for (final m
            in RegExp(r', size ([0-9.]+?)[;.]?(?=[; \n]|$)', multiLine: true)
                .allMatches(request.describe()))
          m[1]!,
      ];
      expect(sizes, isNotEmpty, reason: input.id);
      expect(sizes.toSet(), {'1.00'}, reason: input.id);
    }
  }, skip: storyInputsSkip);
}
