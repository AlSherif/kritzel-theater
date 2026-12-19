// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/stage_wiring.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/show_stage.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';

void main() {
  test('without the wiring the stories\' screens have no stage', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(storyStageProvider), isA<UnwiredStoryStage>());
    expect(container.read(showStageProvider), isA<UnwiredShowStage>());
  });

  test('the wiring gives the story and the stage set screens the theater', () {
    final container = ProviderContainer(overrides: stageOverrides());
    addTearDown(container.dispose);
    final stage = container.read(storyStageProvider);
    expect(stage, isA<TheaterStoryStage>());
    expect(container.read(showStageProvider), same(stage));
  });
}
