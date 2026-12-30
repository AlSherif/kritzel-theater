// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/resources/resources.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_usage.dart';
import '../../../support/finding.dart';
import 'recording_fakes.dart';
import '../../../support/parent_gate.dart';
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
  late FakeUsage usage;
  late ListenLog playback;

  const story = ResourceUse(ResourceRef(ResourceKind.story, 's1'), 'Fox story');

  setUp(() {
    library = FakeRecordingLibrary();
    usage = FakeUsage({});
    playback = ListenLog(manual: true);
  });

  Future<void> pump(WidgetTester tester,
      {Size size = const Size(390, 844),
      String locale = 'en',
      double textScale = 1,
      ItemLinks? links}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        ...recordingOverrides(library, playback: playback),
        recordingUsageProvider.overrideWithValue(usage),
        if (links != null) soundItemLinksProvider.overrideWithValue(links),
      ],
      child: withLook(MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!),
        home: const Scaffold(body: SoundsTab()),
      )),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String value) async {
    await tester.ensureVisible(key(value));
    await tester.pumpAndSettle();
    await tester.tap(key(value));
    await tester.pumpAndSettle();
  }

  Future<void> holdGate(WidgetTester tester) => passParentGate(tester);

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

  // The sound's page (plan item-pages-and-links).
  for (final (size, label) in sizes) {
    for (final locale in ['en', 'de']) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
            'a tap opens the sound\'s page: its name, "Used in" as links, its '
            'actions ($label, $locale, ×$scale)', (tester) async {
          final l10n = lookupAppLocalizations(Locale(locale));
          library.seed('r1', name: 'Hello, I am the fox', tags: ['fox']);
          usage.uses = {
            const ResourceRef(ResourceKind.recording, 'r1'): [story],
          };
          final opened = <ResourceRef>[];
          await pump(tester,
              size: size,
              locale: locale,
              textScale: scale,
              links: ItemLinks(
                  open: (_, item) async => opened.add(item),
                  preview: (item, {size = 72}) => const SizedBox.shrink()));
          await tap(tester, 'sound-r1');
          expect(key('soundPage'), findsOneWidget);
          expect(tester.widget<Text>(key('soundPageName')).data,
              'Hello, I am the fox');
          expect(find.text(l10n.figureUsedIn, skipOffstage: false),
              findsOneWidget);
          // The story opens through the door.
          await tap(tester, 'soundUse-story-s1');
          expect(opened, const [ResourceRef(ResourceKind.story, 's1')]);
          // Listen first, rename and tags beside it, delete under "more".
          await tap(tester, 'soundPagePlay');
          expect(playback.played.single.path, '/audio/r1.m4a');
          await tap(tester, 'soundPagePlay');
          expect(playback.stops, greaterThanOrEqualTo(1));
          expect(key('soundPageRename'), findsOneWidget);
          expect(key('soundPageTags'), findsOneWidget);
          expect(key('soundPageDelete'), findsNothing);
          await tap(tester, 'itemPageMore');
          expect(key('soundPageDelete'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('the sound\'s page renames, and deletes behind the parent gate',
      (tester) async {
    library.seed('r1', name: 'Line');
    await pump(tester);
    await tap(tester, 'sound-r1');
    expect(key('soundUsedNowhere'), findsOneWidget);
    await tap(tester, 'soundPageRename');
    await tester.enterText(key('soundRenameField'), 'The fox says hello');
    await tap(tester, 'soundRenameSave');
    expect(
        tester.widget<Text>(key('soundPageName')).data, 'The fox says hello');
    await tap(tester, 'itemPageMore');
    await tap(tester, 'soundPageDelete');
    expect(key('parentGate'), findsOneWidget);
    await holdGate(tester);
    await tester.pumpAndSettle();
    expect(library.recordingsById, isEmpty);
    expect(key('soundPage'), findsNothing, reason: 'gone: its page closes');
    expect(tester.takeException(), isNull);
  });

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

  // Finding and picking (plan library-filter-sort).
  for (final (size, label) in sizes) {
    testWidgets(
        'the bar finds by word, "Not used yet", the name\'s order and the '
        'stories ($label)', (tester) async {
      library
        ..seed('roar', name: 'Roar', tags: ['dragon'])
        ..seed('hello', name: 'Hello Grandma')
        ..seed('bye', name: 'Bye', duration: const Duration(seconds: 30));
      usage.uses = {
        const ResourceRef(ResourceKind.recording, 'hello'): [story],
      };
      await pump(tester, size: size);
      // A word in a tag.
      await searchFor(tester, 'dragon');
      expect(key('sound-roar'), findsOneWidget);
      expect(key('sound-hello'), findsNothing);
      // Nothing with that word: it says so and offers the way back.
      await searchFor(tester, 'unicorn');
      expect(key('nothingFound'), findsOneWidget);
      await tap(tester, 'nothingFoundClear');
      expect(key('sound-hello'), findsOneWidget);

      // The quick mark, then back.
      await tap(tester, 'findQuick');
      expect(key('sound-hello'), findsNothing);
      expect(key('sound-roar'), findsOneWidget);
      await tap(tester, 'filterMark-used-no');
      expect(key('sound-hello'), findsOneWidget);

      // By name, upwards.
      await sortBy(tester, 'name');
      final tops = [
        for (final id in ['bye', 'hello', 'roar'])
          tester.getTopLeft(key('sound-$id')).dy,
      ];
      expect([...tops]..sort(), tops);

      // By story: the story's group, then those in none.
      await groupBy(tester, 'story');
      expect(key('soundSection-s1'), findsOneWidget);
      expect(find.text('Fox story'), findsWidgets);
      await tester.scrollUntilVisible(key('soundSection-none'), 100,
          scrollable: find
              .descendant(
                  of: key('librarySounds'), matching: find.byType(Scrollable))
              .first);
      expect(key('soundSection-none'), findsOneWidget);
      // Long recordings through the sheet.
      await tester.drag(key('librarySounds'), const Offset(0, 2000));
      await tester.pumpAndSettle();
      await inFilterSheet(tester, ['group-none', 'filter-length-long']);
      expect(key('sound-bye'), findsOneWidget);
      expect(key('sound-roar'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (i, (size, label)) in sizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    testWidgets(
        'pick mode: a long press picks, tags for all picked, one delete that '
        'names the stories once ($label, $locale)', (tester) async {
      // The newest is listed first.
      library
        ..seed('c', name: 'Third')
        ..seed('b', name: 'Second')
        ..seed('a', name: 'First', tags: ['fox']);
      Future<void> tapName(String id) async {
        await tester.scrollUntilVisible(key('soundName-$id'), 60,
            scrollable: find
                .descendant(
                    of: key('librarySounds'), matching: find.byType(Scrollable))
                .first);
        await tester.pumpAndSettle();
        await tester.tap(key('soundName-$id'));
        await tester.pumpAndSettle();
      }

      usage.uses = {
        const ResourceRef(ResourceKind.recording, 'a'): [story],
        const ResourceRef(ResourceKind.recording, 'b'): [story],
      };
      await pump(tester, size: size, locale: locale);
      expect(key('soundsPickBar'), findsNothing);
      await tester.longPress(key('soundName-a'));
      await tester.pumpAndSettle();
      expect(key('soundsPickBar'), findsOneWidget);
      expect(key('soundPicked-a'), findsOneWidget);
      // While picking a card has no actions of its own; play stays.
      expect(key('soundDelete-a'), findsNothing);
      expect(key('soundPlay-a'), findsOneWidget);
      await tapName('b');
      expect(actionLabel(tester, 'soundsPickDelete'), contains('(2)'));

      await tap(tester, 'soundsPickTag');
      await tester.enterText(key('soundTagField'), 'Forest');
      await tap(tester, 'soundTagsSave');
      expect(library.recordingsById[const RecordingId('a')]!.tags,
          ['Forest', 'fox']);
      expect(library.recordingsById[const RecordingId('b')]!.tags, ['Forest']);
      expect(library.recordingsById[const RecordingId('c')]!.tags, isEmpty);
      expect(key('soundsPickBar'), findsNothing);

      // "Pick", "All", then delete: one gate, the story named once.
      // (On a phone held sideways the bar scrolls with the list: back up to it.)
      await tester.scrollUntilVisible(key('soundsPick'), -60,
          scrollable: find
              .descendant(
                  of: key('librarySounds'), matching: find.byType(Scrollable))
              .first);
      await tap(tester, 'soundsPick');
      await tap(tester, 'pickBarAll');
      expect(actionLabel(tester, 'soundsPickDelete'), contains('(3)'));
      await tap(tester, 'pickBarNone');
      expect(actionEnabled(tester, 'soundsPickDelete'), isFalse);
      await tapName('a');
      await tapName('b');
      await tap(tester, 'soundsPickDelete');
      final l10n = lookupAppLocalizations(Locale(locale));
      expect(find.text(l10n.deleteSoundsQuestion(2)), findsOneWidget);
      final detail = tester.widget<Text>(key('parentGateDetail')).data!;
      expect('Fox story'.allMatches(detail), hasLength(1));
      await holdGate(tester);
      expect(library.recordingsById.keys, [const RecordingId('c')]);
      expect(key('soundsPickBar'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('several are not deleted while nobody knows who uses them',
      (tester) async {
    library
      ..seed('a')
      ..seed('b');
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...lookOverrides(),
        ...recordingOverrides(library, playback: playback),
        recordingUsageProvider.overrideWithValue(const UnwiredResourceUsage()),
      ],
      child: withLook(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: SoundsTab()),
      )),
    ));
    await tester.pumpAndSettle();
    await tap(tester, 'soundsPick');
    await tap(tester, 'pickBarAll');
    await tap(tester, 'soundsPickDelete');
    expect(key('parentGate'), findsNothing);
    expect(library.recordingsById, hasLength(2));
  });
}
