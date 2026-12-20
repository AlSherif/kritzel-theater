// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/presentation/show_stage.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

/// Records the calls, as the theater's stage would get them.
final class _Stage implements StoryStage {
  final calls = <String>[];

  @override
  Future<void> playStory(BuildContext context, StoryId story) async =>
      calls.add('story ${story.value}');

  @override
  Future<void> playDraft(BuildContext context, Story story) async =>
      calls.add('draft ${story.id.value}');

  @override
  Future<void> playStageSet(BuildContext context, StageSet set,
          {required bool Function(FigureRef figure) available,
          List<ShowFigure> extras = const [],
          bool stored = true}) async =>
      calls.add('stage set ${set.id.value} stored $stored');

  @override
  Future<void> tryOnStage(BuildContext context, {StageSetId? stageSet}) async =>
      calls.add('try ${stageSet?.value}');
}

void main() {
  testWidgets('an unwired stage throws on every call', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(Builder(builder: (c) {
      context = c;
      return const SizedBox();
    }));
    const stage = UnwiredStoryStage();
    final set = StageSet(
        id: const StageSetId('s'),
        screens: [StageScreen(base: const PaperScreenBase())],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026));
    final notWired = throwsA(isA<StateError>()
        .having((e) => e.message, 'message', 'StoryStage not wired'));
    expect(() => stage.playStory(context, const StoryId('x')), notWired);
    expect(
        () => stage.playDraft(
            context,
            Story(
                id: const StoryId('d'),
                title: 'Draft',
                language: 'en',
                createdAt: DateTime.utc(2026),
                updatedAt: DateTime.utc(2026),
                content: ScriptedStory(StoryScript(cast: const [], scenes: [
                  Scene(id: 'one', timeline: const [SayStep(Narrator(), 'Hi.')])
                ])))),
        notWired);
    expect(() => stage.playStageSet(context, set, available: (_) => true),
        notWired);
    expect(() => stage.tryOnStage(context), notWired);
    expect(() => const UnwiredShowStage().tryOnStage(context), notWired);
  });

  test('the overrides give both screens\' ports the one stage', () {
    final stage = _Stage();
    final container = ProviderContainer(overrides: storyStageOverrides(stage));
    addTearDown(container.dispose);
    expect(container.read(storyStageProvider), same(stage));
    expect(container.read(showStageProvider), same(stage));
  });
}
