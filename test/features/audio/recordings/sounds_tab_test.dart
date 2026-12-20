// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_usage.dart';
import 'recording_fakes.dart';

const sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  late FakeRecordingLibrary library;
  late FakeUsage usage;
  late ListenLog playback;

  const story = ResourceUse(ResourceRef(ResourceKind.story, 's1'), 'Fox story');

  setUp(() {
    library = FakeRecordingLibrary();
    usage = FakeUsage({});
    playback = ListenLog(manual: true);
  });

  Future<void> pump(WidgetTester tester,
      {Size size = const Size(390, 844), String locale = 'en'}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...recordingOverrides(library, playback: playback),
        recordingUsageProvider.overrideWithValue(usage),
      ],
      child: MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: SoundsTab()),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String value) async {
    await tester.ensureVisible(key(value));
    await tester.pumpAndSettle();
    await tester.tap(key(value));
    await tester.pumpAndSettle();
  }

  Future<void> holdGate(WidgetTester tester) async {
    final hold =
        await tester.startGesture(tester.getCenter(key('parentGateHold')));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await hold.up();
    await tester.pumpAndSettle();
  }

  for (final (size, label) in sizes) {
    group('on a $label', () {
      testWidgets('without recordings it says where they come from',
          (tester) async {
        await pump(tester, size: size);
        expect(key('soundsEmpty'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('lists the recordings newest first, with where they are used',
          (tester) async {
        library
          ..seed('old', name: 'Old line', tags: ['fox'])
          ..seed('new', name: 'Hello, I am the fox');
        usage.uses = {
          const ResourceRef(ResourceKind.recording, 'new'): [story],
        };
        await pump(tester, size: size);
        expect(find.text('Hello, I am the fox'), findsOneWidget);
        expect(
            tester.getTopLeft(key('sound-new')).dy <
                tester.getTopLeft(key('sound-old')).dy,
            isTrue);
        expect(find.text('Used in “Fox story”.'), findsOneWidget);
        expect(key('soundUsedIn-old'), findsNothing);
        expect(find.text('fox'), findsOneWidget);
        expect(tester.getSize(key('soundDelete-new')).height,
            greaterThanOrEqualTo(48));
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('plays and stops a recording', (tester) async {
    library.seed('r1');
    await pump(tester);
    await tap(tester, 'soundPlay-r1');
    expect(playback.played.single.path, '/audio/r1.m4a');
    await tap(tester, 'soundPlay-r1');
    expect(playback.stops, greaterThanOrEqualTo(1));
  });

  testWidgets('renames and tags a recording', (tester) async {
    library.seed('r1', name: 'Line');
    await pump(tester);
    await tap(tester, 'soundRename-r1');
    await tester.enterText(key('soundRenameField'), 'The fox says hello');
    await tap(tester, 'soundRenameSave');
    expect(library.recordingsById[const RecordingId('r1')]!.name,
        'The fox says hello');
    expect(find.text('The fox says hello'), findsOneWidget);

    await tap(tester, 'soundTags-r1');
    await tester.enterText(key('soundTagField'), 'Fox');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.enterText(key('soundTagField'), 'hello');
    await tap(tester, 'soundTagsSave');
    expect(library.recordingsById[const RecordingId('r1')]!.tags,
        ['Fox', 'hello']);
  });

  testWidgets(
      'deleting a used recording asks the parent gate and names the story',
      (tester) async {
    library.seed('r1');
    usage.uses = {
      const ResourceRef(ResourceKind.recording, 'r1'): [story],
    };
    await pump(tester);
    await tap(tester, 'soundDelete-r1');
    expect(
        find.descendant(
            of: key('parentGateDetail'),
            matching: find.textContaining('Fox story'),
            matchRoot: true),
        findsOneWidget);
    expect(find.textContaining('The voice speaks that line again.'),
        findsOneWidget);
    // Cancel keeps it.
    await tap(tester, 'parentGateCancel');
    expect(library.recordingsById, hasLength(1));
    await tap(tester, 'soundDelete-r1');
    await holdGate(tester);
    expect(library.recordingsById, isEmpty);
    expect(key('soundsEmpty'), findsOneWidget);
  });
}
