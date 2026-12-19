// SPDX-License-Identifier: AGPL-3.0-or-later

// The stage set analysis's rules and storage (plan stage-set-drafts, T3): apply, undo, the
// family's edits, schema 2's table.

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/drift_stage_set_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stage_set_description_codec.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set.dart';
import 'package:kritzel_theater/features/stories/stage_sets/domain/stage_set_analysis.dart';
import 'package:kritzel_theater/features/resources/resources.dart' show TagSet;

StageSet _set({String? title, String? setting}) => StageSet(
      id: const StageSetId('s1'),
      title: title,
      setting: setting,
      screens: [StageScreen(base: const PaperScreenBase())],
      createdAt: DateTime.utc(2026, 12, 17),
      updatedAt: DateTime.utc(2026, 12, 17),
    );

StageSetAnalysis _analysis(
        {String? summary = 'A meadow with friends.',
        List<String> tags = const ['theme:friendship', 'mood:cheerful'],
        String? title = 'On the meadow',
        String? setting = 'a meadow under a rainbow',
        Map<String, Object?> extras = const {}}) =>
    StageSetAnalysis(
        summary: summary,
        tags: TagSet.fromPrefixed(tags),
        title: title,
        setting: setting,
        extras: extras,
        model: 'test/model',
        costUsd: 0.001,
        language: 'en');

void main() {
  group('apply', () {
    test('fills an empty title and setting, the description always', () {
      final r = applyStageSetAnalysis(_set(), null, _analysis());
      expect((r.set.title, r.set.setting),
          ('On the meadow', 'a meadow under a rainbow'));
      expect(r.description.summary, 'A meadow with friends.');
      // In the categories' order (a TagSet, architecture review A10).
      expect(
          r.description.tags.prefixed, ['mood:cheerful', 'theme:friendship']);
      expect(r.applied.changes.keys, StageSetField.values.toSet());
      expect(r.applied.changes[StageSetField.title]!.before, isNull);
    });

    test('the family\'s words win: a title and setting typed stay', () {
      final r = applyStageSetAnalysis(
          _set(title: 'Our castle', setting: 'a hill'), null, _analysis());
      expect((r.set.title, r.set.setting), ('Our castle', 'a hill'));
      expect(
          r.applied.changes.keys, {StageSetField.summary, StageSetField.tags});
    });

    test('a family mark keeps a field; a value the AI left out changes nothing',
        () {
      final marked = StageSetDescription(
          summary: 'Ours', familyEdited: {StageSetField.summary});
      final r = applyStageSetAnalysis(
          _set(), marked, _analysis(title: null, tags: const []));
      expect(r.description.summary, 'Ours');
      expect(r.set.title, isNull);
      expect(r.description.tags, isEmpty);
      expect(r.applied.changes.keys, {StageSetField.setting});
    });

    test('analysing again replaces the previous analysis\'s title', () {
      final first = applyStageSetAnalysis(_set(), null, _analysis());
      final again = applyStageSetAnalysis(
          first.set, first.description, _analysis(title: 'Rainbow land'),
          previousApplied: first.applied);
      expect(again.set.title, 'Rainbow land');
      // The undo goes back to the value from before the AI first changed it, not to the
      // previous analysis's.
      expect(again.applied.changes[StageSetField.title]!.before, isNull);
    });

    test(
        'the same answer again keeps the field the AI\'s (undo stays, a later '
        'analysis still replaces it)', () {
      final first = applyStageSetAnalysis(_set(), null, _analysis());
      final same = applyStageSetAnalysis(
          first.set, first.description, _analysis(),
          previousApplied: first.applied);
      for (final field in StageSetField.values) {
        expect(same.applied.changes[field]?.before,
            first.applied.changes[field]?.before,
            reason: '$field');
        expect(same.applied.changes.containsKey(field),
            first.applied.changes.containsKey(field),
            reason: '$field');
      }
      final stored = StoredStageSetDescription(
          description: same.description, applied: same.applied);
      expect(stored.canUndo(StageSetField.title, same.set.title), isTrue);
      expect(stored.canUndo(StageSetField.tags, same.description.tags), isTrue);
      final third = applyStageSetAnalysis(same.set, same.description,
          _analysis(title: 'Zoo day', tags: const ['theme:zoo']),
          previousApplied: same.applied);
      expect(third.set.title, 'Zoo day');
      expect(third.description.tags.prefixed, ['theme:zoo']);
      expect(third.applied.changes[StageSetField.tags]!.before, isEmpty);
    });

    test('a long AI title is kept whole', () {
      final long = 'x' * 900;
      expect(
          applyStageSetAnalysis(_set(), null, _analysis(title: long)).set.title,
          long);
    });
  });

  group('undo', () {
    test(
        'back to the value before, as the family\'s; only while it is the AI\'s',
        () {
      final r = applyStageSetAnalysis(_set(), null, _analysis());
      final stored = StoredStageSetDescription(
          description: r.description, applied: r.applied);
      expect(stored.canUndo(StageSetField.title, r.set.title), isTrue);
      expect(stored.canUndo(StageSetField.title, 'typed'), isFalse);
      final undone = undoStageSetField(r.set, stored, StageSetField.title)!;
      expect(undone.set.title, isNull);
      expect(undone.description.familyEdited, {StageSetField.title});
      final tags = undoStageSetField(r.set, stored, StageSetField.tags)!;
      expect(tags.description.tags, isEmpty);
      // A later analysis keeps the undone title (the family's now).
      final again = applyStageSetAnalysis(
          undone.set, undone.description, _analysis(),
          previousApplied: r.applied);
      expect(again.set.title, isNull);
    });

    test(
        'redo puts the AI\'s value back after an undo; undo and redo take '
        'turns (plan exploration-fixes, Decision 4)', () {
      final r = applyStageSetAnalysis(_set(), null, _analysis());
      final ai = StoredStageSetDescription(
          description: r.description, applied: r.applied);
      expect(ai.canRedo(StageSetField.title, r.set.title), isFalse,
          reason: 'still the AI\'s: undo, not redo');
      expect(redoStageSetField(r.set, ai, StageSetField.title), isNull);

      final undone = undoStageSetField(r.set, ai, StageSetField.title)!;
      final afterUndo = StoredStageSetDescription(
          description: undone.description, applied: r.applied);
      expect(afterUndo.canUndo(StageSetField.title, undone.set.title), isFalse);
      expect(afterUndo.canRedo(StageSetField.title, undone.set.title), isTrue);
      expect(afterUndo.canRedo(StageSetField.title, 'typed'), isFalse,
          reason: 'a hand edit to another value ends it');
      expect(afterUndo.redone(StageSetField.title), r.set.title);

      final redone =
          redoStageSetField(undone.set, afterUndo, StageSetField.title)!;
      expect(redone.set.title, r.set.title);
      expect(redone.description.familyEdited, contains(StageSetField.title),
          reason: 'the family\'s value: a later analysis keeps it');
      final afterRedo = StoredStageSetDescription(
          description: redone.description, applied: r.applied);
      expect(afterRedo.canUndo(StageSetField.title, redone.set.title), isFalse);
      expect(
          afterRedo.canUndo(StageSetField.title, redone.set.title,
              afterRedo: true),
          isTrue);
      expect(afterRedo.canRedo(StageSetField.title, redone.set.title), isFalse);
      expect(
          undoStageSetField(redone.set, afterRedo, StageSetField.title,
                  afterRedo: true)!
              .set
              .title,
          isNull);

      // The tags and the summary by the same rule.
      final tags = undoStageSetField(r.set, ai, StageSetField.tags)!;
      final tagsUndone = StoredStageSetDescription(
          description: tags.description, applied: r.applied);
      final tagsBack =
          redoStageSetField(tags.set, tagsUndone, StageSetField.tags)!;
      expect(tagsBack.description.tags, r.description.tags);
      expect(redoStageSetField(r.set, ai, StageSetField.summary), isNull,
          reason: 'nothing undone');
    });

    test('a field the AI didn\'t change offers neither', () {
      final r = applyStageSetAnalysis(
          _set(title: 'Ours'), null, _analysis(title: 'Ours'));
      final stored = StoredStageSetDescription(
          description: r.description, applied: r.applied);
      expect(stored.canUndo(StageSetField.title, 'Ours'), isFalse);
      expect(stored.canRedo(StageSetField.title, 'Ours'), isFalse);
    });

    test('the family\'s edits are marked', () {
      final edited = familyEditedDescription(
          StageSetDescription(
              summary: 'AI', tags: TagSet.fromPrefixed(const ['mood:calm'])),
          summary: () => 'Ours',
          tags: TagSet.fromPrefixed(const ['mood:calm']));
      expect(edited.summary, 'Ours');
      expect(edited.familyEdited, {StageSetField.summary});
    });
  });

  group('codec', () {
    test('description, analysis (extras too) and changes round-trip', () {
      final description = StageSetDescription(
          summary: 'S',
          tags: TagSet.fromPrefixed(const ['theme:x']),
          familyEdited: {StageSetField.tags, StageSetField.title});
      final analysis = _analysis(extras: {
        'mood': 'odd',
        'tags': {'colour': 'red'}
      });
      final decoded = decodeStageSetDescription(
          encodeStageSetDescription(description, analysis),
          descriptionFormatVersion,
          encodeFamilyEdited(description.familyEdited));
      expect(decoded.description.summary, 'S');
      expect(decoded.description.tags.prefixed, ['theme:x']);
      expect(decoded.description.familyEdited,
          {StageSetField.tags, StageSetField.title});
      expect(decoded.analysis!.extras, {
        'mood': 'odd',
        'tags': {'colour': 'red'}
      });
      expect(decoded.analysis!.title, 'On the meadow');
      final applied = decodeApplied(encodeApplied(AppliedStageSetAnalysis({
        StageSetField.title: const StageSetChange(null, 'T'),
        StageSetField.tags: StageSetChange(
            TagSet.empty, TagSet.fromPrefixed(const ['mood:calm'])),
      })));
      expect(applied.changes[StageSetField.title]!.after, 'T');
      expect(applied.changes[StageSetField.tags]!.after,
          TagSet.fromPrefixed(const ['mood:calm']));
      expect(
          () => decodeStageSetDescription('{}', 99, ''), throwsFormatException);
    });

    test('version 1 rows (tags as category:word strings) read as the same tags',
        () {
      const v1 = '{"summary":"S","tags":["theme:x","mood:calm","odd"],'
          '"analysis":{"summary":null,"tags":["style:bold","colour:red"],'
          '"title":null,"setting":null,"extras":{},"model":"m",'
          '"costUsd":null,"language":"en","formatVersion":1}}';
      final decoded = decodeStageSetDescription(v1, 1, 'tags');
      expect(decoded.description.tags,
          TagSet.fromPrefixed(const ['theme:x', 'mood:calm', 'odd']));
      expect(decoded.description.tags.extra, {
        '': ['odd']
      });
      expect(decoded.analysis!.tags.prefixed, ['style:bold', 'colour:red']);
      // Stored again, it is version 2 and reads back the same.
      final again = decodeStageSetDescription(
          encodeStageSetDescription(decoded.description, decoded.analysis),
          descriptionFormatVersion,
          'tags');
      expect(descriptionFormatVersion, 2);
      expect(again.description.tags, decoded.description.tags);
      expect(again.analysis!.tags, decoded.analysis!.tags);
      expect(
          (jsonDecode(encodeStageSetDescription(decoded.description, null))
              as Map)['tags'],
          {
            'words': {
              'mood': ['calm'],
              'theme': ['x'],
            },
            'extra': {
              '': ['odd'],
            },
          });
      // Changes stored before version 2 hold string lists.
      final applied = decodeApplied(
          '{"tags":{"before":[],"after":["mood:calm"]},"title":{"before":null,"after":"T"}}');
      expect(applied.changes[StageSetField.tags]!.before, TagSet.empty);
      expect(applied.changes[StageSetField.tags]!.after,
          TagSet.fromPrefixed(const ['mood:calm']));
    });
  });

  group('the library', () {
    late Directory root;
    late StoriesDatabase db;
    late DriftStageSetLibrary library;
    setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
    setUp(() {
      root = Directory.systemTemp.createTempSync('stage_set_analysis_test');
      db = StoriesDatabase(NativeDatabase.memory());
      library = DriftStageSetLibrary(db, () async => root);
    });
    tearDown(() async {
      await library.close();
      root.deleteSync(recursive: true);
    });

    test('applies, edits, undoes, marks; the stage set format is untouched',
        () async {
      await library.save(_set(setting: 'a hill'));
      expect(await library.description(const StageSetId('s1')), isNull);
      final at = DateTime.utc(2026, 12, 17, 9);
      final (:set, :stored) = await library
          .applyAnalysis(const StageSetId('s1'), _analysis(), analysedAt: at);
      expect((set.title, set.setting), ('On the meadow', 'a hill'));
      expect((await library.stageSet(const StageSetId('s1')))!.title,
          'On the meadow');
      expect(await library.analysedStageSets(), {const StageSetId('s1'): at});
      var read = (await library.description(const StageSetId('s1')))!;
      expect(read.description.summary, 'A meadow with friends.');
      expect(read.analysis!.model, 'test/model');
      expect(read.analysedAt, at);
      expect(read.canUndo(StageSetField.title, 'On the meadow'), isTrue);
      expect(stored.applied.changes.keys,
          {StageSetField.title, StageSetField.summary, StageSetField.tags});

      // The family removes a tag; undo the title.
      await library.editDescription(const StageSetId('s1'),
          tags: TagSet.fromPrefixed(const ['theme:friendship']));
      var undone = await library.undoAnalysis(
          const StageSetId('s1'), StageSetField.title);
      expect(undone.set.title, isNull);
      // Redo puts the AI's title back, as the family's; undo after it again.
      final redone = await library.redoAnalysis(
          const StageSetId('s1'), StageSetField.title);
      expect(redone.set.title, 'On the meadow');
      expect((await library.stageSet(const StageSetId('s1')))!.title,
          'On the meadow');
      expect(
          (await library.undoAnalysis(
                  const StageSetId('s1'), StageSetField.title))
              .set
              .title,
          'On the meadow',
          reason: 'the family\'s mark: no undo without afterRedo');
      undone = await library.undoAnalysis(
          const StageSetId('s1'), StageSetField.title,
          afterRedo: true);
      expect(undone.set.title, isNull);
      read = (await library.description(const StageSetId('s1')))!;
      expect(read.description.familyEdited,
          {StageSetField.title, StageSetField.tags});
      expect(read.canUndo(StageSetField.tags, read.description.tags), isFalse);
      // Analysing again keeps both.
      await library.applyAnalysis(const StageSetId('s1'), _analysis());
      expect((await library.stageSet(const StageSetId('s1')))!.title, isNull);
      expect(
          (await library.description(const StageSetId('s1')))!
              .description
              .tags
              .prefixed,
          ['theme:friendship']);
      // The tags table (the family's own) is not touched.
      expect((await library.stageSet(const StageSetId('s1')))!.tags, isEmpty);

      // Deleting the stage set deletes its description.
      await library.delete(const StageSetId('s1'));
      expect(await library.description(const StageSetId('s1')), isNull);
      expect(await library.analysedStageSets(), isEmpty);
    });

    test('an unknown stage set throws; an unreadable row reads as none',
        () async {
      expect(() => library.applyAnalysis(const StageSetId('x'), _analysis()),
          throwsArgumentError);
      await library.save(_set());
      expect(await library.canStoreDescription(const StageSetId('s1')), isTrue);
      await db.into(db.stageSetDescriptions).insert(
          StageSetDescriptionsCompanion.insert(
              stageSetId: 's1',
              descriptionJson: '{}',
              version: 99,
              source: 'ai'));
      expect(await library.description(const StageSetId('s1')), isNull);
    });

    test(
        'a description of a newer version is never replaced; a broken one is '
        '(architecture review A8)', () async {
      await library.save(_set());
      expect(await library.canStoreDescription(const StageSetId('s1')), isTrue);
      await db.into(db.stageSetDescriptions).insert(
          StageSetDescriptionsCompanion.insert(
              stageSetId: 's1',
              descriptionJson: '{"summary":"newer"}',
              version: 99,
              source: 'family'));
      expect(await library.canStoreDescription(const StageSetId('s1')), isFalse,
          reason: 'asked before a paid send');
      await expectLater(
          library.applyAnalysis(const StageSetId('s1'), _analysis()),
          throwsStateError);
      await expectLater(
          library.editDescription(const StageSetId('s1'),
              summary: () => 'mine'),
          throwsStateError);
      final row = await db.select(db.stageSetDescriptions).getSingle();
      expect((row.version, row.descriptionJson, row.source),
          (99, '{"summary":"newer"}', 'family'));
      expect(
          (await library.stageSet(const StageSetId('s1')))!.title, _set().title,
          reason: 'nothing of the answer is applied');

      await (db.update(db.stageSetDescriptions)).write(
          const StageSetDescriptionsCompanion(
              version: Value(descriptionFormatVersion),
              descriptionJson: Value('[')));
      await library.applyAnalysis(const StageSetId('s1'), _analysis());
      expect(
          (await library.description(const StageSetId('s1')))!
              .description
              .summary,
          'A meadow with friends.',
          reason: 'a broken row is not newer: analysing again replaces it');
    });
  });
}
