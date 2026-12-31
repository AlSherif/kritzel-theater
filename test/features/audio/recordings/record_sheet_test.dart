// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/audio/recordings/presentation/record_sheet.dart'
    show RecordLevel;
import 'package:material_ui/material_ui.dart';

import 'recording_fakes.dart';
import '../../../support/finding.dart';
import '../../../support/look_app.dart';

const sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  late FakeRecordingLibrary library;
  late FakeRecorder recorder;
  late ListenLog playback;
  RecordSheetResult? result;
  var closed = false;

  setUp(() {
    library = FakeRecordingLibrary();
    recorder = FakeRecorder(library);
    playback = ListenLog();
    result = null;
    closed = false;
  });

  Future<void> open(WidgetTester tester,
      {Size size = const Size(390, 844), RecordingId? recording}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        ...recordingOverrides(library, recorder: recorder, playback: playback),
      ],
      child: withLook(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                key: const ValueKey('open'),
                onPressed: () async {
                  result = await showRecordSheet(context,
                      text: 'Hello, I am the fox.',
                      speaker: 'Fox',
                      recording: recording);
                  closed = true;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      )),
    ));
    await tester.tap(key('open'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String value) async {
    await tester.ensureVisible(key(value));
    await tester.pumpAndSettle();
    await tester.tap(key(value));
    await tester.pumpAndSettle();
  }

  Future<void> recordFor(WidgetTester tester, Duration length) async {
    await tap(tester, 'recordStart');
    expect(key('recordTimer'), findsOneWidget);
    expect(recorder.recordingTo, startsWith('/audio/takes/'));
    // The sheet's own clock runs on real time; let a little pass.
    await tester.runAsync(() => Future<void>.delayed(length));
    await tester.pump(const Duration(milliseconds: 250));
    await tap(tester, 'recordStop');
  }

  for (final (size, label) in sizes) {
    group('on a $label', () {
      testWidgets('record, listen, trim and use a new recording',
          (tester) async {
        await open(tester, size: size);
        expect(key('recordLineText'), findsOneWidget);
        expect(saying('Fox'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await recordFor(tester, const Duration(milliseconds: 600));
        expect(key('recordListen'), findsOneWidget);
        expect(key('recordTrim'), findsOneWidget);

        await tap(tester, 'recordListen');
        expect(playback.played.single.path, startsWith('/audio/takes/'));
        expect(playback.played.single.start, Duration.zero);

        // Drag the start handle a little to the right: the clip starts later.
        final slider = tester.getRect(key('recordTrim'));
        await tester.dragFrom(
            Offset(slider.left + 24, slider.center.dy), const Offset(60, 0));
        await tester.pumpAndSettle();
        await tap(tester, 'recordListen');
        expect(playback.played.last.start, greaterThan(Duration.zero));

        await tap(tester, 'recordUse');
        expect(closed, isTrue);
        final kept = result as RecordingKept;
        expect(kept.isNew, isTrue);
        final stored = library.recordingsById[kept.id]!;
        expect(stored.name, 'Hello, I am the fox.');
        expect(stored.trimStart, greaterThan(Duration.zero));
        expect(stored.duration, greaterThan(Duration.zero));
        expect(library.files, contains('/audio/${kept.id.value}.m4a'));
        expect(library.files.where((f) => f.contains('takes')), isEmpty);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets(
      'recording and listening hold the sound focus; the sheet has its hint '
      '(plan screen-hints)', (tester) async {
    await open(tester);
    expect(key('hint-record'), findsOneWidget);
    final focus = ProviderScope.containerOf(tester.element(key('recordSheet')))
        .read(soundFocusProvider);
    final hint = focus.claim(SoundUse.hint);
    await tap(tester, 'recordStart');
    expect(hint.held, isFalse, reason: 'a playing hint stops');
    expect(focus.holder?.use, SoundUse.recording);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 250));
    await tap(tester, 'recordStop');
    expect(focus.holder, isNull);
    await tap(tester, 'recordListen');
    expect(playback.played, hasLength(1));
    expect(focus.holder, isNull, reason: 'released when the clip ended');
  });

  testWidgets('the drawn level is as long as the microphone is loud',
      (tester) async {
    Future<double> barAt(double level) async {
      await tester.pumpWidget(lookScoped(MaterialApp(
          home: Scaffold(
              body: Center(
                  child: SizedBox(
                      width: 300, child: RecordLevel(level: level)))))));
      await tester.pump();
      return tester.getSize(key('recordLevelBar')).width;
    }

    expect(await barAt(0), 0);
    expect(await barAt(0.5), 150);
    expect(await barAt(1), 300);
    expect(await barAt(double.nan), 0);
    expect(await barAt(7), 300);
  });

  testWidgets('record again replaces the take; closing discards it',
      (tester) async {
    await open(tester);
    await recordFor(tester, const Duration(milliseconds: 400));
    final first = library.files.single;
    await tap(tester, 'recordAgain');
    expect(recorder.starts, 2);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 250));
    await tap(tester, 'recordStop');
    expect(library.files, isNot(contains(first)));
    expect(library.files, hasLength(1));
    await tap(tester, 'recordClose');
    expect(closed, isTrue);
    expect(result, isNull);
    expect(library.files, isEmpty);
    expect(library.recordingsById, isEmpty);
    expect(recorder.disposed, isTrue);
  });

  testWidgets('closing while recording cancels the take', (tester) async {
    await open(tester);
    await tap(tester, 'recordStart');
    await tap(tester, 'recordClose');
    expect(result, isNull);
    expect(recorder.cancels, 1);
    expect(library.recordingsById, isEmpty);
  });

  testWidgets('delete of a new take goes back to the start', (tester) async {
    await open(tester);
    await recordFor(tester, const Duration(milliseconds: 400));
    await tap(tester, 'recordDelete');
    expect(key('recordStart'), findsOneWidget);
    expect(library.files, isEmpty);
    expect(closed, isFalse);
  });

  testWidgets('an existing recording: listen, trim and keep it',
      (tester) async {
    final r = library.seed('r1', duration: const Duration(seconds: 4));
    await open(tester, recording: r.id);
    expect(key('recordStart'), findsNothing);
    await tap(tester, 'recordListen');
    expect(playback.played.single.path, '/audio/r1.m4a');
    final slider = tester.getRect(key('recordTrim'));
    await tester.dragFrom(
        Offset(slider.right - 24, slider.center.dy), const Offset(-80, 0));
    await tester.pumpAndSettle();
    await tap(tester, 'recordUse');
    // A changed trim is a new recording (a copy), so undo, "Discard" and the other stories
    // that use the old one are not touched.
    final kept = result as RecordingKept;
    expect(kept.id, isNot(r.id));
    expect(kept.isNew, isTrue);
    expect(library.recordingsById[kept.id]!.trimEnd, isNotNull);
    expect(library.recordingsById[kept.id]!.name, r.name);
    expect(library.recordingsById[r.id]!.trimEnd, isNull);
  });

  testWidgets('an existing recording kept unchanged stays the same recording',
      (tester) async {
    final r = library.seed('r1', duration: const Duration(seconds: 4));
    await open(tester, recording: r.id);
    await tap(tester, 'recordUse');
    final kept = result as RecordingKept;
    expect(kept.id, r.id);
    expect(kept.isNew, isFalse);
    expect(library.recordingsById, hasLength(1));
  });

  testWidgets(
      'an existing recording: delete after record again throws the take away '
      'and keeps the recording', (tester) async {
    final r = library.seed('r1');
    await open(tester, recording: r.id);
    await tap(tester, 'recordAgain');
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 250));
    await tap(tester, 'recordStop');
    await tap(tester, 'recordDelete');
    expect(closed, isFalse);
    expect(library.files.where((f) => f.contains('takes')), isEmpty);
    await tap(tester, 'recordListen');
    expect(playback.played.last.path, '/audio/r1.m4a');
    await tap(tester, 'recordDelete');
    expect(result, isA<RecordingRemoved>());
  });

  testWidgets('a take the system interrupts ends there, with its length',
      (tester) async {
    await open(tester);
    await tap(tester, 'recordStart');
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.runAsync(recorder.interrupt);
    await tester.pumpAndSettle();
    expect(key('recordTimer'), findsNothing);
    expect(key('recordListen'), findsOneWidget);
    // Time going on after the interruption isn't counted.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pump(const Duration(milliseconds: 250));
    await tap(tester, 'recordUse');
    final kept = result as RecordingKept;
    expect(library.recordingsById[kept.id]!.duration,
        lessThan(const Duration(milliseconds: 950)));
  });

  testWidgets('an existing recording: delete removes it from the line',
      (tester) async {
    final r = library.seed('r1');
    await open(tester, recording: r.id);
    await tap(tester, 'recordDelete');
    expect(result, isA<RecordingRemoved>());
    // The recording stays in the family's sounds.
    expect(library.recordingsById, contains(r.id));
  });

  testWidgets('a recording that is gone says so and can be recorded again',
      (tester) async {
    await open(tester, recording: const RecordingId('gone'));
    expect(key('recordMissing'), findsOneWidget);
    expect(key('recordStart'), findsOneWidget);
    await tap(tester, 'recordDelete');
    expect(result, isA<RecordingRemoved>());
  });

  testWidgets('a refused microphone explains how to allow it', (tester) async {
    recorder.problem = RecorderProblem.permissionDenied;
    await open(tester, size: const Size(390, 844));
    await tap(tester, 'recordStart');
    expect(key('recordProblem'), findsOneWidget);
    expect(find.textContaining('settings'), findsOneWidget);
    expect(key('recordStart'), findsOneWidget);
  });

  test('a recording is named after its line', () {
    expect(recordingNameFor('  Hello,\n  fox!  '), 'Hello, fox!');
    final long = recordingNameFor('word ' * 30);
    expect(long.runes.length, lessThanOrEqualTo(60));
    expect(long, endsWith('…'));
  });
}
