// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/editor_wiring.dart';
import 'package:kritzel_theater/app/usage_wiring.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/audio/recordings/data/audio_database.dart';
import 'package:kritzel_theater/features/audio/recordings/data/drift_recording_library.dart';
import 'package:kritzel_theater/features/audio/recordings/presentation/recording_providers.dart';
import 'package:kritzel_theater/features/stories/library/data/drift_story_library.dart';
import 'package:kritzel_theater/features/stories/stage_sets/data/stories_database.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/theater.dart';
import 'package:material_ui/material_ui.dart';

/// Records with the device's microphone instead of the stand-in (locally, after granting the
/// simulator the microphone: `xcrun simctl privacy <udid> grant microphone <bundle id>`).
const _realRecorder = bool.fromEnvironment('KRITZEL_REAL_RECORDER');

/// A recorder that writes a few bytes as its take (the device's microphone isn't there in CI).
class _FileRecorder implements Recorder {
  String? _path;

  @override
  Stream<double> get levels => const Stream.empty();

  @override
  Stream<void> get interrupted => const Stream.empty();

  @override
  Future<void> start(String path) async => _path = path;

  @override
  Future<void> stop() async {
    final path = _path;
    _path = null;
    if (path != null) await File(path).writeAsBytes(List.filled(64, 1));
  }

  @override
  Future<void> cancel() async => _path = null;

  @override
  Future<void> dispose() async {}
}

/// Logs the clips it plays; each plays at once.
class _Playback implements AudioPlayback {
  final played = <Clip>[];

  @override
  Future<void> play(Clip clip) async => played.add(clip);

  @override
  Future<void> stop() async {}
}

/// Logs the lines it speaks; each is spoken at once.
class _Voice implements VoiceSource {
  final spoken = <String>[];

  @override
  Future<void> prepare(Iterable<SpokenLine> lines) async {}

  @override
  Future<void> speak(SpokenLine line) async => spoken.add(line.text);

  @override
  Future<void> stop() async {}
}

const _line1 = 'Once upon a time a fox lived in the woods.';
const _line2 = 'Every morning it went down to the river.';
const _line3 = 'One day the fox found a shiny stone.';
const _line4 = 'It took the stone home and smiled.';

/// Record a line in place (plan record-in-place): a stored story opens in the story editor from
/// the Stories tab; the second scene's first line is recorded (a stand-in recorder; the real
/// microphone with `--dart-define=KRITZEL_REAL_RECORDER=true`), listened to and kept; the story
/// is saved and played from the second scene: the recording plays at that line, the others
/// speak. Undo and redo of a text change; leaving with it unsaved asks. The Sounds tab lists the
/// recording "Used in" the story; it is renamed and played; deleting it is behind the parent gate, names
/// the story, and the line speaks again. Screenshots `editor`, `editor-record`, `sounds-tab`.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  bool shows(Finder finder) => finder.evaluate().isNotEmpty;

  /// Waits (bounded by real time) for database and file work to finish.
  Future<void> settle(WidgetTester tester) async {
    final clock = Stopwatch()..start();
    var calm = 0;
    while (clock.elapsed < const Duration(seconds: 30)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      calm = shows(find.byType(CircularProgressIndicator, skipOffstage: false))
          ? 0
          : calm + 1;
      if (calm >= 3) break;
    }
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key)).first;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  /// Waits (bounded by real time) until [done], pumping frames (the theater never settles).
  Future<void> waitUntil(WidgetTester tester, bool Function() done,
      {required String reason}) async {
    final clock = Stopwatch()..start();
    while (!done()) {
      expect(clock.elapsed, lessThan(const Duration(seconds: 60)),
          reason: reason);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.pump();
    }
  }

  Future<void> holdGate(WidgetTester tester) async {
    final hold = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('parentGateHold'))));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await hold.up();
    await settle(tester);
  }

  Future<void> closeTheater(WidgetTester tester) async {
    await waitUntil(tester, () => shows(find.byKey(const ValueKey('close'))),
        reason: 'close');
    await tester.tap(find.byKey(const ValueKey('close')));
    await settle(tester);
    expect(find.byType(TheaterScreen), findsNothing);
  }

  testWidgets(
      'a line is recorded in the editor, plays in the show, is listed in '
      'Sounds and speaks again once deleted', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final root = await Directory.systemTemp.createTemp('record_in_place');
    addTearDown(() => root.delete(recursive: true));
    final db = StoriesDatabase(NativeDatabase.memory());
    final stories = DriftStoryLibrary(db);
    final recordings = DriftRecordingLibrary(
        AudioDatabase(NativeDatabase.memory()),
        () async => Directory('${root.path}/audio'));
    addTearDown(() async {
      await stories.close();
      await recordings.close();
    });
    final voice = _Voice();
    final playback = _Playback();
    final listen =
        _Playback(); // the record sheet's and the Sounds tab's player

    final story = Story(
      id: const StoryId('fox'),
      title: 'Fox story',
      language: 'en',
      createdAt: DateTime.utc(2026, 12, 20),
      updatedAt: DateTime.utc(2026, 12, 20),
      content: ScriptedStory(StoryScript(cast: const [], scenes: [
        Scene(id: 'one', timeline: [
          SayStep(const Narrator(), _line1),
          SayStep(const Narrator(), _line2),
        ]),
        Scene(id: 'two', transition: const Curtain(), timeline: [
          SayStep(const Narrator(), _line3),
          SayStep(const Narrator(), _line4),
        ]),
      ])),
    );
    await tester.runAsync(() => stories.save(story));
    Future<SayStep> storedLine(LinePath path) async {
      final s = (await tester.runAsync(() => stories.story(story.id)))!;
      return lineAt(
          switch (s.content) {
            ScriptedStory(:final script) => script,
          },
          path)!;
    }

    await binding.convertFlutterSurfaceToImage();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        storyLibraryProvider.overrideWithValue(stories),
        recordingLibraryProvider.overrideWithValue(recordings),
        if (!_realRecorder)
          recorderProvider.overrideWithValue(_FileRecorder.new),
        if (!_realRecorder)
          recordingPlaybackProvider.overrideWithValue(() => listen),
        ...usageOverrides(),
        ...storyStageOverrides(
            TheaterStoryStage(voice: voice, playback: playback)),
        ...editorOverrides(),
      ],
      child: const KritzelTheaterApp(),
    ));
    await tester.pumpAndSettle();
    await tapKey(tester, 'library');
    await tapKey(tester, 'libraryTab-stories');

    // Edit → the editor with the two scenes.
    await tapKey(tester, 'editStory-fox');
    expect(find.byKey(const ValueKey('editorScene-1')), findsOneWidget);
    expect(find.text(_line1), findsOneWidget);
    await binding.takeScreenshot('editor');

    // Scene 2, its first line: record, listen, keep.
    await tapKey(tester, 'editorScene-1');
    await tapKey(tester, 'editorLine-0');
    await tapKey(tester, 'editorRecord');
    expect(find.text(_line3), findsWidgets);
    await tapKey(tester, 'recordStart');
    final recordFor = Stopwatch()..start();
    while (recordFor.elapsed < const Duration(seconds: 2)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
    }
    await binding.takeScreenshot('editor-record');
    await tapKey(tester, 'recordStop');
    expect(find.byKey(const ValueKey('recordListen')), findsOneWidget);
    await tapKey(tester, 'recordListen');
    if (!_realRecorder) expect(listen.played, hasLength(1));
    await tapKey(tester, 'recordUse');
    await tapKey(tester, 'editorLineDone');
    expect(find.byKey(const ValueKey('editorLineRecorded-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('editorLineRecorded-1')), findsNothing);
    await tapKey(tester, 'editorSave');
    final recorded = (await storedLine(LinePath('two', [0]))).recording!;
    expect((await storedLine(LinePath('two', [1]))).recording, isNull);
    final [recording] = (await tester.runAsync(recordings.recordings))!;
    expect(recording.id.value, recorded.id);
    expect(recording.name, _line3);

    // Play from scene 2: the recording plays at its line, the other line speaks.
    await tester.tap(find.byKey(const ValueKey('editorPlayFromScene')));
    await waitUntil(tester, () => voice.spoken.contains(_line4),
        reason: 'the show reaches the last line');
    expect(playback.played.map((c) => c.path).single,
        endsWith('${recorded.id}.m4a'));
    expect(voice.spoken, isNot(contains(_line3)));
    expect(voice.spoken, isNot(contains(_line1)),
        reason: 'it starts at scene 2');
    await closeTheater(tester);

    // Undo and redo a text change; leaving with it unsaved asks.
    await tapKey(tester, 'editorScene-0');
    await tapKey(tester, 'editorLine-1');
    await tester.enterText(
        find.byKey(const ValueKey('editorLineField')), 'It ran to the river.');
    // The keyboard closes first (on a phone it covers the sheet's buttons).
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    await tapKey(tester, 'editorLineDone');
    expect(find.text('It ran to the river.'), findsOneWidget);
    await tapKey(tester, 'editorUndo');
    expect(find.text(_line2), findsOneWidget);
    await tapKey(tester, 'editorRedo');
    expect(find.text('It ran to the river.'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(find.byKey(const ValueKey('editorLeaveDialog')), findsOneWidget);
    await tapKey(tester, 'editorLeaveDiscard');
    expect(find.byKey(const ValueKey('editorLines')), findsNothing);
    expect((await storedLine(LinePath('one', [1]))).text, _line2);

    // Sounds: the recording, used in the story; rename it.
    final id = recording.id.value;
    await tapKey(tester, 'libraryTab-sounds');
    expect(find.byKey(ValueKey('sound-$id')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(ValueKey('soundUsedIn-$id'))).data,
        'Used in “Fox story”.');
    await binding.takeScreenshot('sounds-tab');
    await tapKey(tester, 'soundRename-$id');
    await tester.enterText(
        find.byKey(const ValueKey('soundRenameField')), 'The shiny stone');
    await tapKey(tester, 'soundRenameSave');
    expect(find.text('The shiny stone'), findsOneWidget);
    await tapKey(tester, 'soundPlay-$id');
    if (!_realRecorder) {
      expect(listen.played.last.path, endsWith('$id.m4a'));
    }

    // Deleting it is behind the parent gate and names the story.
    await tapKey(tester, 'soundDelete-$id');
    expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('parentGateDetail')))
            .data,
        'Used in “Fox story”. The voice speaks that line again.');
    await holdGate(tester);
    expect(find.byKey(ValueKey('sound-$id')), findsNothing);
    expect(await tester.runAsync(recordings.recordings), isEmpty);

    // The line speaks again.
    voice.spoken.clear();
    playback.played.clear();
    await tapKey(tester, 'libraryTab-stories');
    await tester.tap(find.byKey(const ValueKey('playStory-fox')));
    await waitUntil(tester, () => voice.spoken.contains(_line4),
        reason: 'the show reaches the last line');
    expect(voice.spoken, contains(_line3));
    expect(playback.played, isEmpty);
    await closeTheater(tester);
    expect(tester.takeException(), isNull);
  });
}
