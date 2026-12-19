// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/library/data/story_storage_codec.dart';
import 'package:kritzel_theater/features/stories/library/domain/story_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';

import 'story_fixtures.dart';

/// A valid story in [language] with the cast figure [figure] on the drawing [drawing], and a
/// scene on the screen [screen] when given.
Story story(String id,
        {String title = 'A story',
        String language = 'en',
        String figure = 'f-fox',
        String drawing = 'd-1',
        String? screen,
        List<String> sources = const []}) =>
    Story(
      id: StoryId(id),
      title: title,
      language: language,
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 1),
      sources: [for (final s in sources) DrawingRef(s)],
      content: ScriptedStory(StoryScript(
        cast: [
          CastMember(
              id: const RoleId('fox'), name: 'Fox', figure: FigureRef(figure)),
        ],
        scenes: [
          Scene(
            id: 'one',
            backdrop: ImageBackdrop(DrawingRef(drawing)),
            onStage: const [
              Placement(role: RoleId('fox'), at: StagePoint(0.5, 0.9))
            ],
            timeline: const [SayStep(RoleSpeaker(RoleId('fox')), 'Hello.')],
          ),
          if (screen != null)
            Scene(
              id: 'two',
              backdrop: ScreenBackdrop(ScreenRef(screen)),
              timeline: const [SayStep(Narrator(), 'The end.')],
            ),
        ],
      )),
    );

void main() {
  late StoriesDatabase db;
  late DriftStoryLibrary library;
  var tick = 0;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() {
    db = StoriesDatabase(NativeDatabase.memory());
    library = DriftStoryLibrary(db,
        clock: () => DateTime.utc(2026, 12, 19).add(Duration(seconds: tick++)));
  });

  tearDown(() => library.close());

  Future<void> insertRaw(String id, Object? document,
      {int? version, String title = 'Raw'}) async {
    await db.into(db.stories).insert(StoriesCompanion.insert(
          id: id,
          title: title,
          language: 'de',
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
          documentJson: jsonEncode(document),
          formatVersion: version ?? (document as Map)['version'] as int,
        ));
  }

  test('save and load: a round trip through the storage format', () async {
    final saved = await library.save(story('s1',
        title: 'Fox trip', language: 'de', sources: ['d-1', 'd-2']));
    expect(saved.createdAt, DateTime.utc(2026, 12, 1));
    expect(saved.updatedAt.isAfter(DateTime.utc(2026, 12, 18)), isTrue);
    final loaded = (await library.story(const StoryId('s1')))!;
    expect(jsonEncode(encodeStory(loaded)), jsonEncode(encodeStory(saved)));
    expect(loaded.language, 'de');
    expect(loaded.sources, const [DrawingRef('d-1'), DrawingRef('d-2')]);
    expect(await library.story(const StoryId('nope')), isNull);
  });

  test('save and load keep the brief, the marks and the story it is based on',
      () async {
    final base = story('s1');
    final saved = await library.save(Story(
      id: base.id,
      title: base.title,
      language: base.language,
      createdAt: base.createdAt,
      updatedAt: base.updatedAt,
      marks: const [SystemMark.draft],
      basedOn: const StoryId('s0'),
      brief: StoryBrief(
        prompt: 'A fox goes on a trip.',
        ownLines: const ['Fox: Hello.'],
        tone: 'calm',
        seed: 'aJourney',
        stageSets: const [StageSetId('set-1')],
        figures: const [FigureRef('f-fox')],
      ),
      content: base.content,
    ));
    final loaded = (await library.story(const StoryId('s1')))!;
    expect(jsonEncode(encodeStory(loaded)), jsonEncode(encodeStory(saved)));
    expect(loaded.marks, [SystemMark.draft]);
    expect(loaded.basedOn, const StoryId('s0'));
    expect(loaded.brief!.ownLines, ['Fox: Hello.']);
    expect(loaded.brief!.genre, isNull);
    expect(loaded.brief!.stageSets, const [StageSetId('set-1')]);
  });

  test('a story stored in format v2 loads migrated and is saved as v3',
      () async {
    await insertRaw('s-full', good('full.json', version: 2));
    final loaded = (await library.story(const StoryId('s-full')))!;
    expect(loaded.brief, isNull);
    await library.save(loaded);
    final row = await (db.select(db.stories)
          ..where((t) => t.id.equals('s-full')))
        .getSingle();
    expect(row.formatVersion, 3);
    final document = jsonDecode(row.documentJson) as Map<String, Object?>;
    expect(document['version'], 3);
    // Only the times (the row's creation, the save) differ from the migrated fixture.
    Map<String, Object?> timeless(Object? story) => {
          ...story as Map<String, Object?>,
          'createdAt': null,
          'updatedAt': null,
        };
    expect(timeless(document['story']),
        timeless((good('full.json') as Map<String, Object?>)['story']));
  });

  test('a second save keeps the creation time and updates the rest', () async {
    final first = await library.save(story('s1', title: 'One'));
    final second = await library.save(story('s1', title: 'Two'));
    expect(second.createdAt, first.createdAt);
    expect(second.updatedAt.isAfter(first.updatedAt), isTrue);
    final [summary] = await library.stories();
    expect(summary.title, 'Two');
  });

  test('save refuses an invalid script and writes nothing', () async {
    final invalid = decodeStory(good('invalid_script.json'));
    expect(validateScript((invalid.content as ScriptedStory).script),
        isA<InvalidScript>());
    await expectLater(
        library.save(invalid),
        throwsA(isA<StoryNotSaved>()
            .having((e) => e.issues, 'issues', isNotEmpty)));
    expect(await library.stories(), isEmpty);
    expect(await db.select(db.storyUses).get(), isEmpty);
  });

  test('stories are listed newest first with their sources', () async {
    var changes = 0;
    final subscription = library.changes.listen((_) => changes++);
    addTearDown(subscription.cancel);
    await library.save(Story(
        id: const StoryId('old'),
        title: 'Old',
        language: 'en',
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
        content: story('x').content));
    await library.save(story('new', sources: ['d-9']));
    final summaries = await library.stories();
    expect([for (final s in summaries) s.id.value], ['new', 'old']);
    expect(summaries.first.sources, const [DrawingRef('d-9')]);
    expect(summaries.first.problem, isNull);
    await pumpEventQueue();
    expect(changes, 2);
  });

  test('a story stored in format v1 loads migrated', () async {
    await insertRaw('s-minimal', good('minimal.json', version: 1));
    final loaded = (await library.story(const StoryId('s-minimal')))!;
    expect(loaded.title, 'Minimal');
    expect(loaded.sources, isEmpty);
    final [summary] = await library.stories();
    expect(summary.problem, isNull);
  });

  test('a story of a newer format shows, never loads and is never overwritten',
      () async {
    final newer = {
      'format': storyFormatId,
      'version': storyFormatVersion + 1,
      'story': {'id': 's1'},
    };
    await insertRaw('s1', newer, title: 'From the future');
    final [summary] = await library.stories();
    expect(summary.title, 'From the future');
    expect(summary.problem, StoryRowProblem.newerVersion);
    await expectLater(
        library.story(const StoryId('s1')), throwsA(isA<StoryUnreadable>()));
    await expectLater(
        library.save(story('s1')), throwsA(isA<StoryUnreadable>()));
    final row = await db.select(db.stories).getSingle();
    expect(jsonDecode(row.documentJson), newer);
    // It can still be deleted.
    await library.delete(const StoryId('s1'));
    expect(await library.stories(), isEmpty);
  });

  test('a damaged story shows as damaged', () async {
    await db.into(db.stories).insert(StoriesCompanion.insert(
          id: 'bad',
          title: 'Broken',
          language: 'en',
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
          documentJson: '{not json',
          formatVersion: storyFormatVersion,
        ));
    final [summary] = await library.stories();
    expect(summary.problem, StoryRowProblem.damaged);
    await expectLater(
        library.story(const StoryId('bad')), throwsA(isA<StoryUnreadable>()));
  });

  test('save writes what the story uses; a new save replaces it', () async {
    await library.save(story('s1',
        figure: 'f-fox',
        drawing: 'd-1',
        screen: 'set-1/sc-1',
        sources: ['d-2']));
    Future<Set<(String, String)>> uses() async => {
          for (final row in await db.select(db.storyUses).get())
            (row.kind, row.ref)
        };
    expect(await uses(), {
      ('figure', 'f-fox'),
      ('drawing', 'd-1'),
      ('drawing', 'd-2'),
      ('screen', 'set-1/sc-1'),
      ('stageSet', 'set-1'),
    });
    await library.save(story('s1', figure: 'f-owl'));
    expect(await uses(), {('figure', 'f-owl'), ('drawing', 'd-1')});
  });

  test('usersOf and allUses answer from the uses', () async {
    await library.save(story('a', title: 'Dragon trip', figure: 'f-fox'));
    await library.save(story('b', title: 'Bedtime', figure: 'f-fox'));
    await library.save(story('c', title: 'Owl', figure: 'f-owl'));
    expect(
        await library.usersOf(const ResourceRef(ResourceKind.figure, 'f-fox')),
        [
          (id: const StoryId('b'), title: 'Bedtime'),
          (id: const StoryId('a'), title: 'Dragon trip'),
        ]);
    expect(await library.usersOf(const ResourceRef(ResourceKind.figure, 'f-x')),
        isEmpty);
    final all = await library.allUses(ResourceKind.figure);
    expect(all.keys, {
      const ResourceRef(ResourceKind.figure, 'f-fox'),
      const ResourceRef(ResourceKind.figure, 'f-owl'),
    });
    expect(all[const ResourceRef(ResourceKind.figure, 'f-owl')],
        [(id: const StoryId('c'), title: 'Owl')]);
  });

  test('delete removes the story and its uses; unknown ids are ignored',
      () async {
    await library.save(story('a'));
    await library.save(story('b'));
    await library.delete(const StoryId('a'));
    await library.delete(const StoryId('unknown'));
    expect([for (final s in await library.stories()) s.id.value], ['b']);
    expect({for (final r in await db.select(db.storyUses).get()) r.storyId},
        {'b'});
  });

  test('deleteAll removes every story and use', () async {
    await library.save(story('a'));
    await library.save(story('b'));
    await library.deleteAll();
    expect(await library.stories(), isEmpty);
    expect(await db.select(db.storyUses).get(), isEmpty);
  });

  test('the stored row keeps title, language and format version', () async {
    await library.save(story('a', title: 'Fuchs', language: 'de'));
    final row = await db.select(db.stories).getSingle();
    expect((row.title, row.language, row.formatVersion),
        ('Fuchs', 'de', storyFormatVersion));
  });
}
