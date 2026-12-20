// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/domain/story_library.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';

/// The family's stories in memory; [save] checks the script like the real store.
class FakeStoryLibrary implements StoryLibrary {
  final storiesById = <StoryId, Story>{};
  final _changes = StreamController<void>.broadcast();
  var saves = 0;
  Object? failSave;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<Story?> story(StoryId id) async => storiesById[id];

  @override
  Future<Story> save(Story story) async {
    if (failSave case final error?) throw error;
    if (validateScript(switch (story.content) {
      ScriptedStory(:final script) => script,
    })
        case InvalidScript(:final issues)) {
      throw StoryNotSaved(issues);
    }
    saves++;
    storiesById[story.id] = story;
    _changes.add(null);
    return story;
  }

  @override
  Future<List<StorySummary>> stories() async => const [];

  @override
  Future<void> delete(StoryId id) async => storiesById.remove(id);

  @override
  Future<void> deleteAll() async => storiesById.clear();

  @override
  Future<List<StoryTitle>> usersOf(ResourceRef resource) async => const [];

  @override
  Future<Map<ResourceRef, List<StoryTitle>>> allUses(ResourceKind kind) async =>
      const {};
}

/// Records the stories it was asked to play.
final class FakeStage implements StoryStage {
  final played = <Story>[];

  @override
  Future<void> playStory(BuildContext context, StoryId story) async {}

  @override
  Future<void> playDraft(BuildContext context, Story story) async =>
      played.add(story);

  @override
  Future<void> playStageSet(BuildContext context, StageSet set,
      {required bool Function(FigureRef figure) available,
      List<ShowFigure> extras = const [],
      bool stored = true}) async {}

  @override
  Future<void> tryOnStage(BuildContext context, {StageSetId? stageSet}) async {}
}

/// Two scenes: the narrator and the fox speak in the first; in the second the fox speaks, then
/// the narrator while the fox bounces (a line inside a together step).
Story editableStory() => Story(
      id: const StoryId('s1'),
      title: 'Fox story',
      language: 'en',
      createdAt: DateTime.utc(2026, 12, 20),
      updatedAt: DateTime.utc(2026, 12, 20),
      content: ScriptedStory(StoryScript(
        cast: const [
          CastMember(id: RoleId('fox'), name: 'Fox', figure: FigureRef('f'))
        ],
        scenes: [
          Scene(
            id: 'one',
            onStage: const [
              Placement(role: RoleId('fox'), at: StagePoint(0.5, 0.9))
            ],
            timeline: [
              SayStep(const Narrator(),
                  'Once upon a time a fox lived in the woods near a river.'),
              SayStep(const RoleSpeaker(RoleId('fox')),
                  'Hello, I am the fox and this is my home.'),
            ],
          ),
          Scene(
            id: 'two',
            transition: const Pan(),
            onStage: const [
              Placement(role: RoleId('fox'), at: StagePoint(0.5, 0.9))
            ],
            timeline: [
              SayStep(const RoleSpeaker(RoleId('fox')),
                  'Where is my friend the owl today, I wonder.'),
              TogetherStep([
                const BounceStep(RoleId('fox')),
                SayStep(
                    const Narrator(), 'There she is, up in the old oak tree!'),
              ]),
            ],
          ),
        ],
      )),
    );
