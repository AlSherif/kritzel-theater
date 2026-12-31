// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/editor/editor.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show Pressable;

import '../../support/fake_usage.dart';
import '../../support/look_app.dart';
import '../audio/recordings/recording_fakes.dart';
import 'editor_fakes.dart';
import '../../support/finding.dart';

const sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  late FakeStoryLibrary stories;
  late FakeRecordingLibrary recordings;
  late FakeStage stage;
  late FakeUsage usage;

  setUp(() {
    stories = FakeStoryLibrary()
      ..storiesById[const StoryId('s1')] = editableStory();
    recordings = FakeRecordingLibrary();
    stage = FakeStage();
    usage = FakeUsage({});
  });

  StoryScript stored() =>
      switch (stories.storiesById[const StoryId('s1')]!.content) {
        ScriptedStory(:final script) => script,
      };

  Future<void> pump(WidgetTester tester,
      {Size size = const Size(390, 844),
      StoryId story = const StoryId('s1')}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        storyLibraryProvider.overrideWithValue(stories),
        ...recordingOverrides(recordings),
        recordingUsageProvider.overrideWithValue(usage),
        ...storyStageOverrides(stage),
        ...storyEditingOverrides(const EditorStoryEditing()),
        // the leave question is the look's dialog
        ...lookOverrides(),
      ],
      child: withLook(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) => Center(
              child: FilledButton(
                key: const ValueKey('openEditor'),
                onPressed: () =>
                    ref.read(storyEditingProvider).edit(context, story),
                child: const Text('edit'),
              ),
            ),
          ),
        ),
      )),
    ));
    await tester.tap(key('openEditor'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String value) async {
    await tester.ensureVisible(key(value).first);
    await tester.pumpAndSettle();
    await tester.tap(key(value).first);
    await tester.pumpAndSettle();
  }

  Future<void> record(WidgetTester tester) async {
    await tap(tester, 'editorRecord');
    await tap(tester, 'recordStart');
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 250));
    await tap(tester, 'recordStop');
    await tap(tester, 'recordUse');
  }

  for (final (size, label) in sizes) {
    group('on a $label', () {
      testWidgets(
          'navigates scenes, edits a line\'s text, records it and saves',
          (tester) async {
        await pump(tester, size: size);
        expect(key('hint-storyEditor'), findsOneWidget);
        expect(key('editorScene-0'), findsOneWidget);
        expect(key('editorScene-1'), findsOneWidget);
        expect(key('editorLine-1'), findsOneWidget);
        expect(
            saying('Hello, I am the fox and this is my home.'), findsOneWidget);

        // Scene 2: its two lines, the second inside a together step.
        await tap(tester, 'editorScene-1');
        expect(saying('Where is my friend the owl today, I wonder.'),
            findsOneWidget);
        expect(saying('There she is, up in the old oak tree!'), findsOneWidget);

        // Tap the second line: its text large; change it.
        await tap(tester, 'editorLine-1');
        expect(key('editorLineSheet'), findsOneWidget);
        await tester.enterText(
            key('editorLineField'), 'There she is, high up in the oak!');
        await tap(tester, 'editorLineDone');
        expect(saying('There she is, high up in the oak!'), findsOneWidget);
        expect(stories.saves, 0);

        // Record it.
        await tap(tester, 'editorLine-1');
        await record(tester);
        expect(key('editorLineIsRecorded'), findsOneWidget);
        await tap(tester, 'editorLineDone');
        expect(key('editorLineRecorded-1'), findsOneWidget);
        expect(key('editorLineRecorded-0'), findsNothing);
        // The screen reader hears which line has its own recording.
        expect(tester.widget<Pressable>(key('editorLine-1')).hint, isNotNull);
        expect(tester.widget<Pressable>(key('editorLine-0')).hint, isNull);

        await tap(tester, 'editorSave');
        expect(stories.saves, 1);
        final line = lineAt(stored(), LinePath('two', [1, 1]))!;
        expect(line.text, 'There she is, high up in the oak!');
        final id = RecordingId(line.recording!.id);
        expect(recordings.recordingsById[id]!.name,
            'There she is, high up in the oak!');
        expect(lineAt(stored(), LinePath('two', [0]))!.recording, isNull);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets(
      'names the steps this version can\'t show and keeps them on save '
      '(ADR-0026)', (tester) async {
    final story = stories.storiesById[const StoryId('s1')]!;
    final script = stored();
    final first = script.scenes.first;
    stories.storiesById[const StoryId('s1')] =
        story.withContent(story.content.withScript(StoryScript(
      cast: script.cast,
      mood: script.mood,
      style: script.style,
      scenes: [
        Scene(
          id: first.id,
          transition: first.transition,
          backdrop: first.backdrop,
          onStage: first.onStage,
          travel: first.travel,
          timeline: [
            ...first.timeline,
            OpaqueStep(JsonExtras(const {'type': 'dance'})),
            OpaqueStep(JsonExtras(const {'type': 'twirl'})),
          ],
          stageWish: first.stageWish,
        ),
        ...script.scenes.skip(1),
      ],
    )));
    await pump(tester);
    await tester.scrollUntilVisible(key('editorUnknownSteps'), 200,
        scrollable: find.descendant(
            of: key('editorLines'), matching: find.byType(Scrollable)));
    expect(saying('2 steps this app can\'t show'), findsOneWidget);
    await tap(tester, 'editorLine-0');
    await tester.enterText(key('editorLineField'), 'Changed.');
    await tap(tester, 'editorLineDone');
    await tap(tester, 'editorSave');
    expect(
        stored().scenes.first.timeline.whereType<OpaqueStep>(), hasLength(2));
  });

  testWidgets('undo and redo; leaving with changes asks', (tester) async {
    await pump(tester);
    expect(actionEnabled(tester, 'editorUndo'), isFalse);
    await tap(tester, 'editorLine-0');
    await tester.enterText(key('editorLineField'), 'Once there was a fox.');
    await tap(tester, 'editorLineDone');
    expect(saying('Once there was a fox.'), findsOneWidget);
    await tap(tester, 'editorUndo');
    expect(saying('Once there was a fox.'), findsNothing);
    expect(actionEnabled(tester, 'editorSave'), isFalse);
    await tap(tester, 'editorRedo');
    expect(saying('Once there was a fox.'), findsOneWidget);

    // Back: asks; "Cancel" stays, "Discard" leaves without saving.
    await tester.tap(backMark());
    await tester.pumpAndSettle();
    expect(key('editorLeaveDialog'), findsOneWidget);
    await tap(tester, 'editorLeaveCancel');
    expect(key('editorLines'), findsOneWidget);
    await tester.tap(backMark());
    await tester.pumpAndSettle();
    await tap(tester, 'editorLeaveDiscard');
    expect(key('editorLines'), findsNothing);
    expect(stories.saves, 0);
  });

  testWidgets('leaving with "Save" saves first', (tester) async {
    await pump(tester);
    await tap(tester, 'editorLine-0');
    await tester.enterText(key('editorLineField'), 'Once there was a fox.');
    await tap(tester, 'editorLineDone');
    await tester.tap(backMark());
    await tester.pumpAndSettle();
    await tap(tester, 'editorLeaveSave');
    expect(key('editorLines'), findsNothing);
    expect(
        lineAt(stored(), LinePath('one', [0]))!.text, 'Once there was a fox.');
  });

  testWidgets('a recording made but not kept is deleted when the editor closes',
      (tester) async {
    await pump(tester);
    await tap(tester, 'editorLine-1');
    await record(tester);
    await tap(tester, 'editorLineDone');
    expect(recordings.recordingsById, hasLength(1));
    await tester.tap(backMark());
    await tester.pumpAndSettle();
    await tap(tester, 'editorLeaveDiscard');
    await tester.pumpAndSettle();
    expect(recordings.recordingsById, isEmpty);
  });

  testWidgets('a kept recording stays; removing it from the line speaks again',
      (tester) async {
    await pump(tester);
    await tap(tester, 'editorLine-1');
    await record(tester);
    await tap(tester, 'editorLineDone');
    await tap(tester, 'editorSave');
    final id = lineAt(stored(), LinePath('one', [1]))!.recording!;
    // The saved story uses it.
    usage.change({
      ResourceRef(ResourceKind.recording, id.id): [
        const ResourceUse(ResourceRef(ResourceKind.story, 's1'), 'Fox story')
      ]
    });
    await tap(tester, 'editorLine-1');
    await tap(tester, 'editorRecord');
    // The sheet opens with the recording.
    expect(key('recordListen'), findsOneWidget);
    await tap(tester, 'recordDelete');
    expect(key('editorLineIsRecorded'), findsNothing);
    await tap(tester, 'editorLineDone');
    expect(key('editorLineRecorded-1'), findsNothing);
    await tap(tester, 'editorSave');
    expect(lineAt(stored(), LinePath('one', [1]))!.recording, isNull);
    // Still in the family's sounds.
    expect(recordings.recordingsById, contains(RecordingId(id.id)));
  });

  testWidgets('a refused edit says why and changes nothing', (tester) async {
    await pump(tester);
    await tap(tester, 'editorLine-0');
    await tester.enterText(key('editorLineField'), '   ');
    await tap(tester, 'editorLineDone');
    expect(saying('A line needs words.'), findsOneWidget);
    expect(actionEnabled(tester, 'editorSave'), isFalse);
  });

  testWidgets('a save that fails says so and keeps the changes',
      (tester) async {
    stories.failSave = StateError('disk full');
    await pump(tester);
    await tap(tester, 'editorLine-0');
    await tester.enterText(key('editorLineField'), 'Once there was a fox.');
    await tap(tester, 'editorLineDone');
    await tap(tester, 'editorSave');
    expect(saying("The story couldn't be saved."), findsOneWidget);
    expect(actionEnabled(tester, 'editorSave'), isTrue);
  });

  testWidgets('plays the story as edited from the chosen scene',
      (tester) async {
    await pump(tester);
    await tap(tester, 'editorScene-1');
    await tap(tester, 'editorPlayFromScene');
    final played = stage.played.single;
    final script = switch (played.content) {
      ScriptedStory(:final script) => script,
    };
    expect([for (final s in script.scenes) s.id], ['two']);
    // The pan of the second scene is cut to when it plays first (the opening covers it).
    expect(script.scenes.single.transition, isA<Cut>());
    expect(played.id, const StoryId('s1'));
  });

  testWidgets('a story that is gone can\'t be edited', (tester) async {
    await pump(tester, story: const StoryId('gone'));
    expect(key('editorCannotOpen'), findsOneWidget);
    await tester.tap(backMark());
    await tester.pumpAndSettle();
    expect(key('openEditor'), findsOneWidget);
  });
}
