// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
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

  test('a story for the little ones keeps its audience, as does an unknown one',
      () async {
    await library.save(story('s1').copyWith(audience: StoryAudience.little));
    await library.save(
        story('s2').copyWith(audience: const StoryAudience('someone-new')));
    expect((await library.story(const StoryId('s1')))!.audience,
        StoryAudience.little);
    expect(
        (await library.story(const StoryId('s2')))!.audience.id, 'someone-new');
  });

  test('save and load: a v5 story with its looks, changes and audience',
      () async {
    final base = story('s1');
    final script = (base.content as ScriptedStory).script;
    final scene = script.scenes.single;
    final saved = await library.save(base.copyWith(
      audience: StoryAudience.teen,
      content: ScriptedStory(script.copyWith(
        look: const StoryLook(mood: LookIds.calm, season: LookId('winter')),
        opening: const Change(kind: ChangeKind.iris, pace: ChangePace.slow),
        closing: const Change(colour: ChangeColour.black),
        scenes: [
          scene.copyWith(
            look: SceneLook(
                weather: LookIds.snowy,
                time: LookIds.night,
                lightOn: const RoleId('fox')),
            timeline: [
              ...scene.timeline,
              const GlowStep(RoleTarget(RoleId('fox'))),
              const LightingEnd(),
            ],
          ),
          Scene(
            id: 'two',
            transition: const Change(kind: ChangeKind.crossFade),
            timeline: const [SayStep(Narrator(), 'The end.')],
          ),
        ],
      )),
    ));
    final loaded = (await library.story(const StoryId('s1')))!;
    expect(jsonEncode(encodeStory(loaded)), jsonEncode(encodeStory(saved)));
    expect(loaded.audience, StoryAudience.teen);
    final played = (loaded.content as ScriptedStory).script;
    expect(played.opening.kind, ChangeKind.iris);
    expect(played.scenes.first.look.weather, LookIds.snowy);
    expect(played.scenes.last.transition,
        const Change(kind: ChangeKind.crossFade));
    expect(played.scenes.first.timeline.whereType<GlowStep>(), hasLength(1));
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
        ownLines: ownLinesOf(const ['Fox: Hello.']),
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
    expect(loaded.brief!.ownLines, ownLinesOf(['Fox: Hello.']));
    expect(loaded.brief!.genre, isNull);
    expect(loaded.brief!.stageSets, const [StageSetId('set-1')]);
  });

  test(
      'a story stored in an older format shows as outdated and never loads; a '
      'save with its id replaces it (owner, 2026-12-30: no migrations)',
      () async {
    final older = {
      ...good('full.json') as Map<String, Object?>,
      'version': storyFormatVersion - 1,
    };
    await insertRaw('s-full', older, title: 'From before');
    final [summary] = await library.stories();
    expect(summary.title, 'From before');
    expect(summary.problem, StoryRowProblem.outdated);
    await expectLater(
        library.story(const StoryId('s-full')),
        throwsA(isA<StoryUnreadable>()
            .having((e) => e.problem, 'problem', StoryRowProblem.outdated)));
    // Untouched until the family deletes it or a new story takes its place.
    final row = await db.select(db.stories).getSingle();
    expect(jsonDecode(row.documentJson), older);
    await library.save(decodeStory(good('full.json')));
    final replaced = await db.select(db.stories).getSingle();
    expect(replaced.formatVersion, storyFormatVersion);
    expect((await library.stories()).single.problem, isNull);
  });

  test('an outdated story can be deleted', () async {
    await insertRaw('s-old', {
      ...good('minimal.json') as Map<String, Object?>,
      'version': 1,
    });
    await library.delete(const StoryId('s-old'));
    expect(await library.stories(), isEmpty);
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

  test(
      'a story of a newer format whose known parts don\'t read shows, never loads '
      'and is never overwritten', () async {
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

  test(
      'a newer story that reads plays as far as understood; an edit becomes a '
      'new story based on it and the original stays byte for byte (ADR-0026)',
      () async {
    final ids = ['copy-1'];
    library = DriftStoryLibrary(db,
        clock: () => DateTime.utc(2026, 12, 20).add(Duration(seconds: tick++)),
        newId: () => ids.removeAt(0));
    final newer = good(newerFixture) as Map<String, Object?>;
    // The newer app wrote the row (its own version in the column).
    await insertRaw('s-newer', newer, title: 'From the future');
    final [summary] = await library.stories();
    expect(summary.problem, isNull);
    expect(summary.madeByNewerVersion, isTrue);
    final loaded = (await library.story(const StoryId('s-newer')))!;
    expect(loaded.newerFormatVersion, storyFormatVersion + 1);

    final copy = await library.save(loaded.copyWith(title: 'Mine'));
    expect(copy.id, const StoryId('copy-1'));
    expect(copy.basedOn, const StoryId('s-newer'));
    final rows = {
      for (final row in await db.select(db.stories).get()) row.id: row
    };
    expect(jsonDecode(rows['s-newer']!.documentJson), newer);
    expect(rows['s-newer']!.formatVersion, storyFormatVersion + 1);
    // The copy keeps what this version doesn't know and the newer version; this app wrote it.
    final written = jsonDecode(rows['copy-1']!.documentJson) as Map;
    expect(written['version'], storyFormatVersion + 1);
    expect(written['signature'], 'abc');
    expect(rows['copy-1']!.formatVersion, storyFormatVersion);
    expect((await library.story(const StoryId('copy-1')))!.madeByNewerVersion,
        isTrue);

    // The copy is this app's own: a second edit overwrites it in place.
    final again = await library.save(copy.copyWith(title: 'Mine again'));
    expect(again.id, const StoryId('copy-1'));
    expect(await db.select(db.stories).get(), hasLength(2));

    // Deleting the original rebases the copy; deleting a story never rewrites a newer row.
    await insertRaw('s-child', {
      ...newer,
      'story': {
        ...(newer['story'] as Map<String, Object?>),
        'id': 's-child',
        'basedOn': 'copy-1',
      }
    });
    await library.delete(const StoryId('copy-1'));
    final child = await (db.select(db.stories)
          ..where((t) => t.id.equals('s-child')))
        .getSingle();
    expect(child.basedOn, isNull, reason: 'the column was never written');
    expect(
        (jsonDecode(child.documentJson) as Map)['story']['basedOn'], 'copy-1');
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

  /// [base] with [marks], [basedOn] and [brief].
  Story versioned(Story base,
          {List<SystemMark> marks = const [],
          String? basedOn,
          StoryBrief? brief}) =>
      Story(
        id: base.id,
        title: base.title,
        language: base.language,
        createdAt: base.createdAt,
        updatedAt: base.updatedAt,
        marks: marks,
        basedOn: basedOn == null ? null : StoryId(basedOn),
        brief: brief,
        content: base.content,
      );

  test('the row copies the marks and the story it is based on (schema 4)',
      () async {
    await library.save(versioned(story('s1'),
        marks: const [SystemMark.sample, SystemMark.draft], basedOn: 's0'));
    await library.save(story('s2'));
    final rows = {
      for (final row in await db.select(db.stories).get()) row.id: row
    };
    expect((rows['s1']!.marks, rows['s1']!.basedOn), ('draft,sample', 's0'));
    expect((rows['s2']!.marks, rows['s2']!.basedOn), ('', null));
    final summaries = {for (final s in await library.stories()) s.id.value: s};
    expect(summaries['s1']!.marks, [SystemMark.draft, SystemMark.sample]);
    expect(summaries['s1']!.isDraft, isTrue);
    expect(summaries['s1']!.basedOn, const StoryId('s0'));
    expect(summaries['s2']!.isDraft, isFalse);
    expect(summaries['s2']!.basedOn, isNull);
  });

  test(
      'an unreadable story lists its marks (every well-formed one) and link '
      'from the columns', () async {
    await insertRaw('s-bad', {'format': 'nope'}, version: 3);
    await (db.update(db.stories)..where((t) => t.id.equals('s-bad'))).write(
        const StoriesCompanion(
            marks: Value('draft,one-picture,Not A Mark'),
            basedOn: Value('s0')));
    final summary = (await library.stories()).single;
    expect(summary.problem, StoryRowProblem.damaged);
    expect(summary.marks, [SystemMark.draft, const SystemMark('one-picture')]);
    expect(summary.basedOn, const StoryId('s0'));
  });

  test('deleting the middle of a chain A ← B ← C leaves C based on A',
      () async {
    await library.save(story('a'));
    await library.save(versioned(story('b'), basedOn: 'a'));
    await library.save(versioned(story('c'), basedOn: 'b'));
    await library.save(versioned(story('d'), basedOn: 'b'));
    await library.save(versioned(story('e'), basedOn: 'a'));
    await library.delete(const StoryId('b'));
    expect(await library.story(const StoryId('b')), isNull);
    expect(
        (await library.story(const StoryId('c')))!.basedOn, const StoryId('a'));
    expect(
        (await library.story(const StoryId('d')))!.basedOn, const StoryId('a'));
    expect(
        (await library.story(const StoryId('e')))!.basedOn, const StoryId('a'));
    final row = await (db.select(db.stories)..where((t) => t.id.equals('c')))
        .getSingle();
    expect(row.basedOn, 'a');
  });

  test('deleting the root leaves its stories first versions', () async {
    await library.save(story('a'));
    await library.save(versioned(story('b'), basedOn: 'a'));
    await library.delete(const StoryId('a'));
    expect((await library.story(const StoryId('b')))!.basedOn, isNull);
    final row = await db.select(db.stories).getSingle();
    expect(row.basedOn, isNull);
  });

  test('a story based on the deleted one that can\'t be read keeps its link',
      () async {
    await library.save(story('a'));
    await library.save(versioned(story('b'), basedOn: 'a'));
    await insertRaw('c', {'format': 'nope'}, version: 3);
    await (db.update(db.stories)..where((t) => t.id.equals('c')))
        .write(const StoriesCompanion(basedOn: Value('b')));
    await library.delete(const StoryId('b'));
    final row = await (db.select(db.stories)..where((t) => t.id.equals('c')))
        .getSingle();
    expect(row.basedOn, 'b');
    expect(row.documentJson, jsonEncode({'format': 'nope'}));
  });

  test('a brief over its limits is refused; nothing is written', () async {
    await expectLater(
        library.save(versioned(story('s1'),
            brief: StoryBrief(
                prompt: 'x' * (StoryBriefLimits.maxPromptLength + 1)))),
        throwsArgumentError);
    expect(await library.stories(), isEmpty);
  });
}
