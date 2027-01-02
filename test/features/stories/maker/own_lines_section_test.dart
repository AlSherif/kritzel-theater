// SPDX-License-Identifier: AGPL-3.0-or-later

// "My own lines" in "Make a story" (plan own-lines-speakers, ADR-0044) at phone and tablet
// sizes, in English and German: a line is added through the speaker picker and never without
// a speaker; the speaker is a figure of the story, the narrator, one of several or anyone, and
// can be picked again; the words are typed or said; rows are moved (by their arrows, or
// dragged by them) and deleted; a row whose
// figure the story no longer has blocks "Write" until it is picked again or deleted. A fake
// writer and a fake dictation: nothing leaves the device. Synthetic figures only.

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/audio.dart';
import 'package:kritzel_theater/features/stories/maker/presentation/speaker_picker.dart';
import 'package:kritzel_theater/features/stories/playwright/playwright.dart'
    show playwrightProvider;
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/stories/writing/writing.dart';
import 'package:kritzel_theater/features/themes/themes.dart' show DrawnIcon;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/finding.dart';
import '../../audio/dictation/dictation_fakes.dart';
import '../../drawings/ai_scan/fake_analyzer.dart' show aiTestConsent;
import '../../drawings/library_tabs/library_tab_harness.dart';
import '../playwright/craft_deck_fixture.dart';
import '../playwright/fake_playwright.dart';
import '../writing/fake_script_author.dart';
import '../writing/look_vocabulary_fixture.dart';

final class _Stage implements StoryStage {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Editing implements StoryEditing {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final h = LibraryTabHarness.install();
  late FakeScriptAuthor author;
  late FakeDictation dictation;

  setUp(() {
    SharedPreferences.setMockInitialValues(aiTestConsent);
    author = FakeScriptAuthor();
    dictation = FakeDictation(DictationAvailability.onDevice);
  });

  FigureRef ref(String name) => FigureRef(h.figures[name]!.id.value);
  FigureSpeaks speaks(String name) => FigureSpeaks(name, ref: ref(name));

  /// The maker in "My own lines" on the garden (Mia and the tree stand there) with the ball
  /// chosen; [lines] builds the rows it starts with once the figures exist.
  Future<void> pumpMaker(WidgetTester tester, Size size,
      {String locale = 'en',
      double textScale = 1,
      List<OwnLine> Function()? lines,
      bool ownLinesMode = true}) async {
    await h.fill(tester);
    await tester.runAsync(() => h.stageSets.save(StageSet(
          id: const StageSetId('garden'),
          title: 'Garden',
          screens: [
            StageScreen(base: const PaperScreenBase(), figures: [
              for (final (i, name) in const ['Mia', 'Tree'].indexed)
                PlacedFigure(
                    figure: ref(name),
                    x: 0.3 + 0.3 * i,
                    y: 0.8,
                    role: i == 0 ? StageRole.actor : StageRole.fixed,
                    makesSounds: i == 0),
            ]),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        )));
    final maker = StoryMakerScreen(
        inputs: MakerInputs(
            stageSets: const [StageSetId('garden')],
            figures: [ref('Ball')],
            ownLinesMode: ownLinesMode,
            ownLines: lines?.call() ?? const [],
            language: locale));
    await h.pump(
        tester,
        size,
        Builder(
            builder: (context) => TextButton(
                key: const ValueKey('openMaker'),
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => maker)),
                child: const Text('open'))),
        locale: locale,
        textScale: textScale,
        extra: [
          scriptAuthorProvider.overrideWithValue(author),
          playwrightProvider.overrideWithValue(FakePlaywright()),
          ...lookVocabularyOverrides(shippedVocabulary),
          ...craftDeckOverrides(),
          dictationProvider.overrideWithValue(dictation),
          storyStageProvider.overrideWithValue(_Stage()),
          ...storyEditingOverrides(_Editing()),
        ].cast());
    await h.tapKey(tester, 'openMaker');
  }

  Future<void> type(WidgetTester tester, int row, String text) async {
    final field = find.byKey(ValueKey('ownLineText-$row'));
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
    await tester.pump();
  }

  String textOf(WidgetTester tester, int row) => tester
      .widget<TextField>(find.byKey(ValueKey('ownLineText-$row')))
      .controller!
      .text;

  String chipOf(WidgetTester tester, int row) => (tester
          .widget<ActionChip>(find.byKey(ValueKey('ownLineSpeaker-$row')))
          .label as Text)
      .data!;

  /// Brings a tile of the open picker into view (its grid builds what is far below only
  /// when it is scrolled to).
  Future<void> showTile(WidgetTester tester, String key) async {
    final tile = find.byKey(ValueKey(key));
    if (tile.evaluate().isEmpty) {
      final list = find.descendant(
          of: find.byKey(const ValueKey('speakerPickerList')),
          matching: find.byType(Scrollable));
      // From the top: the tile may be above what is shown.
      tester.state<ScrollableState>(list).position.jumpTo(0);
      await tester.pump();
      await tester.scrollUntilVisible(tile, 80, scrollable: list);
    }
    expect(tile, findsOneWidget, reason: key);
  }

  /// Taps a tile of the open picker.
  Future<void> pick(WidgetTester tester, String key) async {
    await showTile(tester, key);
    await h.tapKey(tester, key);
  }

  Future<void> add(WidgetTester tester, String speakerKey) async {
    await h.tapKey(tester, 'ownLineAdd');
    expect(find.byKey(const ValueKey('speakerPickerList')), findsOneWidget);
    await pick(tester, speakerKey);
    expect(find.byKey(const ValueKey('speakerPickerList')), findsNothing);
  }

  Future<void> write(WidgetTester tester) async {
    await h.tapKey(tester, 'makerWrite');
    await h.settle(tester);
    expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
  }

  for (final (i, (size, label)) in librarySizes.indexed) {
    final locale = i.isEven ? 'en' : 'de';
    testWidgets(
        'a line gets its speaker first, then its words; the story says it '
        'by that figure ($label, $locale)', (tester) async {
      await pumpMaker(tester, size, locale: locale);
      final l10n = lookupAppLocalizations(Locale(locale));
      expect(find.byKey(const ValueKey('makerHintOwnLines')), findsOneWidget);
      expect(find.byKey(const ValueKey('makerHintIdea')), findsNothing);
      expect(saying(l10n.makerOwnLinesEmpty), findsOneWidget);
      expect(actionLabel(tester, 'ownLineAdd'), l10n.makerOwnLinesAdd);
      // Without a line nothing can be written.
      expect(actionEnabled(tester, 'makerWrite'), isFalse);

      // The picker: the story's figures (the chosen ball, Mia and the tree of the garden),
      // the narrator, one of several, anyone. Closed without a pick: no row.
      await h.tapKey(tester, 'ownLineAdd');
      expect(saying(l10n.speakerPickTitle), findsOneWidget);
      for (final name in const ['Ball', 'Mia', 'Tree']) {
        await showTile(tester, 'speakerFigure-${ref(name).id}');
      }
      // A figure that is neither chosen nor on a chosen stage set is not offered.
      expect(
          find.byKey(ValueKey('speakerFigure-${ref('Sun').id}')), findsNothing);
      for (final key in const [
        'speakerNarrator',
        'speakerOneOf',
        'speakerAnyone'
      ]) {
        await showTile(tester, key);
      }
      await h.tapKey(tester, 'speakerPickerClose');
      expect(find.byKey(const ValueKey('ownLineText-0')), findsNothing);
      expect(actionEnabled(tester, 'makerWrite'), isFalse);

      // Mia's line: the row opens with its field focused.
      await add(tester, 'speakerFigure-${ref('Mia').id}');
      expect(chipOf(tester, 0), 'Mia');
      expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('ownLineText-0')))
              .focusNode!
              .hasFocus,
          isTrue);
      expect(saying(l10n.makerOwnLinesEmpty), findsNothing);
      // A row without words is no line yet.
      expect(actionEnabled(tester, 'makerWrite'), isFalse);
      await type(tester, 0, 'Ball: where are you?');
      expect(actionEnabled(tester, 'makerWrite'), isTrue);
      // The narrator's line.
      await add(tester, 'speakerNarrator');
      expect(chipOf(tester, 1), l10n.speakerNarrator);
      await type(tester, 1, 'The end.');
      await write(tester);

      // Sent as picked; the words as typed (a name in them is no speaker).
      expect(author.requests.single.brief.ownLines, [
        OwnLine(speaks('Mia'), 'Ball: where are you?'),
        const OwnLine(NarratorSpeaks(), 'The end.'),
      ]);
      final stored = (await tester.runAsync(
          () async => h.stories.story((await h.stories.stories()).single.id)))!;
      final script = (stored.content as ScriptedStory).script;
      final says = {
        for (final step
            in script.scenes.expand((s) => s.timeline).whereType<SayStep>())
          step.text: step.speaker,
      };
      final mia = script.cast.singleWhere((c) => c.figure == ref('Mia'));
      expect((says['Ball: where are you?']! as RoleSpeaker).role, mia.id);
      expect(says['The end.'], isA<Narrator>());
      expect(stored.brief!.ownLines, hasLength(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the speaker is picked again: one of several, anyone, a figure '
        '($label, $locale)', (tester) async {
      await pumpMaker(tester, size,
          locale: locale, lines: () => [OwnLine(speaks('Mia'), 'I found it!')]);
      final l10n = lookupAppLocalizations(Locale(locale));
      expect(chipOf(tester, 0), 'Mia');

      // "One of these …": two or more are ticked, then "Done".
      await h.tapKey(tester, 'ownLineSpeaker-0');
      await pick(tester, 'speakerOneOf');
      expect(saying(l10n.speakerOneOfTitle), findsOneWidget);
      // From the top: the title says what to do now, and the first figures show.
      expect(
          tester
              .state<ScrollableState>(find.descendant(
                  of: find.byKey(const ValueKey('speakerPickerList')),
                  matching: find.byType(Scrollable)))
              .position
              .pixels,
          0);
      expect(find.byKey(const ValueKey('speakerNarrator')), findsNothing);
      expect(actionEnabled(tester, 'speakerOneOfDone'), isFalse);
      await pick(tester, 'speakerFigure-${ref('Mia').id}');
      expect(actionEnabled(tester, 'speakerOneOfDone'), isFalse);
      await pick(tester, 'speakerFigure-${ref('Ball').id}');
      expect(actionEnabled(tester, 'speakerOneOfDone'), isTrue);
      // Back shows the single speakers again; the row is unchanged until "Done".
      await h.tapKey(tester, 'speakerOneOfBack');
      await showTile(tester, 'speakerNarrator');
      await pick(tester, 'speakerOneOf');
      await pick(tester, 'speakerFigure-${ref('Mia').id}');
      await pick(tester, 'speakerFigure-${ref('Tree').id}');
      await h.tapKey(tester, 'speakerOneOfDone');
      // In the picker's order, whatever was ticked first.
      expect(chipOf(tester, 0), l10n.speakerOneOfLabel('Mia, Tree'));
      expect(textOf(tester, 0), 'I found it!');

      await h.tapKey(tester, 'ownLineSpeaker-0');
      await pick(tester, 'speakerAnyone');
      expect(chipOf(tester, 0), l10n.speakerAnyone);
      await h.tapKey(tester, 'ownLineSpeaker-0');
      // Closed: the speaker stays.
      await h.tapKey(tester, 'speakerPickerClose');
      expect(chipOf(tester, 0), l10n.speakerAnyone);
      await h.tapKey(tester, 'ownLineSpeaker-0');
      await pick(tester, 'speakerFigure-${ref('Ball').id}');
      expect(chipOf(tester, 0), 'Ball');

      await write(tester);
      expect(author.requests.single.brief.ownLines,
          [OwnLine(speaks('Ball'), 'I found it!')]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a tap on an arrow moves a row one place ($label, $locale)',
        (tester) async {
      await pumpMaker(tester, size,
          locale: locale,
          lines: () => [
                OwnLine(speaks('Mia'), 'One.'),
                const OwnLine(NarratorSpeaks(), 'Two.'),
                const OwnLine(AnyoneSpeaks(), 'Three.'),
              ]);
      List<String> rows() => [for (var i = 0; i < 3; i++) textOf(tester, i)];
      // The list's ends are ends: greyed out.
      void endsAreGrey() => expect([
            for (var i = 0; i < 3; i++) ...[
              actionEnabled(tester, 'ownLineUp-$i'),
              actionEnabled(tester, 'ownLineDown-$i'),
            ]
          ], [
            false, true, true, true, true, false, //
          ]);
      endsAreGrey();

      await h.tapKey(tester, 'ownLineDown-0');
      expect(rows(), ['Two.', 'One.', 'Three.']);
      expect(chipOf(tester, 1), 'Mia');
      await h.tapKey(tester, 'ownLineDown-1');
      expect(rows(), ['Two.', 'Three.', 'One.']);
      endsAreGrey();
      await h.tapKey(tester, 'ownLineUp-1');
      expect(rows(), ['Three.', 'Two.', 'One.']);
      // A tap on a greyed one does nothing.
      await h.tapKey(tester, 'ownLineUp-0');
      expect(rows(), ['Three.', 'Two.', 'One.']);

      await write(tester);
      expect(author.requests.single.brief.ownLines, [
        const OwnLine(AnyoneSpeaks(), 'Three.'),
        const OwnLine(NarratorSpeaks(), 'Two.'),
        OwnLine(speaks('Mia'), 'One.'),
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'a moved row stays in view, with the focus where it was '
        '($label, $locale)', (tester) async {
      await pumpMaker(tester, size,
          locale: locale,
          lines: () => [
                for (var i = 0; i < 8; i++)
                  OwnLine(const NarratorSpeaks(), 'Line $i.'),
              ]);
      // The page shows the row's whole note.
      void inView(int i) {
        final page = tester.getRect(find
            .ancestor(
                of: find.byKey(const ValueKey('makerOwnLines')),
                matching: find.byType(Scrollable))
            .first);
        for (final key in ['ownLineUp-$i', 'ownLineText-$i']) {
          final rect = tester.getRect(find.byKey(ValueKey(key)));
          expect(rect.top >= page.top && rect.bottom <= page.bottom, isTrue,
              reason: '$key at $rect in $page');
        }
      }

      await tester.ensureVisible(find.byKey(const ValueKey('ownLineDown-0')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 7; i++) {
        // As a family would: the arrow is there, the test scrolls no further.
        await tester.tap(find.byKey(ValueKey('ownLineDown-$i')));
        await tester.pumpAndSettle();
        expect(textOf(tester, i + 1), 'Line 0.');
        inView(i + 1);
      }

      // While a row is typed in, its keyboard stays with it.
      final field = find.byKey(const ValueKey('ownLineText-7'));
      await tester.showKeyboard(field);
      await tester.tap(find.byKey(const ValueKey('ownLineUp-7')));
      await tester.pumpAndSettle();
      expect(textOf(tester, 6), 'Line 0.');
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.enterText('Said.');
      await tester.pumpAndSettle();
      expect(textOf(tester, 6), 'Said.');
      inView(6);

      // With a hardware keyboard: the arrow keeps the focus, at the end the other one has it.
      bool onArrow(String key) => Focus.of(tester.element(find.descendant(
              of: find.byKey(ValueKey(key)), matching: find.byType(DrawnIcon))))
          .hasPrimaryFocus;
      Focus.of(tester.element(find.descendant(
              of: find.byKey(const ValueKey('ownLineUp-2')),
              matching: find.byType(DrawnIcon))))
          .requestFocus();
      await tester.pumpAndSettle();
      final moved = textOf(tester, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(textOf(tester, 1), moved);
      expect(onArrow('ownLineUp-1'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(textOf(tester, 0), moved);
      expect(onArrow('ownLineDown-0'), isTrue);
      inView(0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('rows are dragged and deleted ($label, $locale)',
        (tester) async {
      await pumpMaker(tester, size,
          locale: locale,
          lines: () => [
                OwnLine(speaks('Mia'), 'One.'),
                const OwnLine(NarratorSpeaks(), 'Two.'),
                const OwnLine(AnyoneSpeaks(), 'Three.'),
              ]);
      final l10n = lookupAppLocalizations(Locale(locale));
      expect(find.bySemanticsLabel(l10n.makerLineUp), findsNWidgets(3));
      expect(find.bySemanticsLabel(l10n.makerLineDown), findsNWidgets(3));
      expect(actionLabel(tester, 'ownLineDelete-1'), l10n.makerLineDelete);

      // The first row is dragged by its arrows below the second, after a moment's hold.
      final handle = find.byKey(const ValueKey('ownLineMove-0'));
      await tester.ensureVisible(handle);
      await tester.pumpAndSettle();
      final rowHeight =
          tester.getCenter(find.byKey(const ValueKey('ownLineMove-1'))).dy -
              tester.getCenter(handle).dy;
      final drag = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('ownLineDown-0'))));
      await tester.pump(const Duration(milliseconds: 800));
      await drag.moveBy(const Offset(0, 12));
      await tester.pump(const Duration(milliseconds: 100));
      // Step by step, into the lower half of the second row: that is where it changes
      // places.
      for (var step = 0; step < 3; step++) {
        await drag.moveBy(Offset(0, rowHeight / 4));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect([for (var i = 0; i < 3; i++) textOf(tester, i)],
          ['Two.', 'One.', 'Three.']);
      expect(chipOf(tester, 1), 'Mia');

      await h.tapKey(tester, 'ownLineDelete-0');
      expect(
          [for (var i = 0; i < 2; i++) textOf(tester, i)], ['One.', 'Three.']);
      expect(find.byKey(const ValueKey('ownLineText-2')), findsNothing);

      await write(tester);
      expect(author.requests.single.brief.ownLines, [
        OwnLine(speaks('Mia'), 'One.'),
        const OwnLine(AnyoneSpeaks(), 'Three.'),
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'a row whose figure the story no longer has blocks "Write" until '
        'it is picked again or deleted ($label, $locale)', (tester) async {
      await pumpMaker(tester, size,
          locale: locale,
          lines: () => [
                // The sun is in the library, but not in this story.
                OwnLine(speaks('Sun'), 'Good morning!'),
                OwnLine(OneOfSpeaks([speaks('Mia'), speaks('Sun')]), 'Hello!'),
                OwnLine(speaks('Mia'), 'Hi!'),
              ]);
      final l10n = lookupAppLocalizations(Locale(locale));
      expect(saying(l10n.makerLineGone('Sun')), findsNWidgets(2));
      expect(find.byKey(const ValueKey('ownLineGone-2')), findsNothing);
      expect(actionEnabled(tester, 'makerWrite'), isFalse);

      await h.tapKey(tester, 'ownLineSpeaker-0');
      await pick(tester, 'speakerFigure-${ref('Tree').id}');
      expect(find.byKey(const ValueKey('ownLineGone-0')), findsNothing);
      expect(actionEnabled(tester, 'makerWrite'), isFalse);
      await h.tapKey(tester, 'ownLineDelete-1');
      expect(saying(l10n.makerLineGone('Sun')), findsNothing);
      expect(actionEnabled(tester, 'makerWrite'), isTrue);
      await write(tester);
      expect(author.requests.single.brief.ownLines, [
        OwnLine(speaks('Tree'), 'Good morning!'),
        OwnLine(speaks('Mia'), 'Hi!'),
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'ten rows with long names at a large text size: nothing overflows '
        '($label, $locale)', (tester) async {
      const long = 'Bartholomew the very sleepy dragon of the far hills';
      await pumpMaker(tester, size,
          locale: locale,
          textScale: 2,
          lines: () => [
                for (var i = 0; i < 10; i++)
                  OwnLine(
                      switch (i % 3) {
                        0 => OneOfSpeaks([
                            FigureSpeaks('$long $i', ref: ref('Mia')),
                            FigureSpeaks(long, ref: ref('Ball')),
                          ]),
                        1 => FigureSpeaks('$long $i', ref: ref('Mia')),
                        _ => const AnyoneSpeaks(),
                      },
                      'A long line that is said on the stage, number $i, '
                      'with many words in it.'),
              ]);
      for (var i = 0; i < 10; i++) {
        final field = find.byKey(ValueKey('ownLineText-$i'));
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'row $i');
        for (final key in [
          'ownLineUp-$i',
          'ownLineDown-$i',
          'ownLineDelete-$i'
        ]) {
          final target = tester.getSize(find.byKey(ValueKey(key)));
          expect(target.width >= 48 && target.height >= 48, isTrue,
              reason: '$key is $target');
        }
        expect(tester.getSize(find.byKey(ValueKey('ownLineSpeaker-$i'))).height,
            greaterThanOrEqualTo(48));
      }
      await h.tapKey(tester, 'ownLineSpeaker-9');
      expect(find.byKey(const ValueKey('speakerPickerList')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'the picker');
      await pick(tester, 'speakerOneOf');
      expect(tester.takeException(), isNull, reason: 'one of these');
    });
  }

  for (final (locale, (size, label)) in [
    ('en', librarySizes.first),
    ('de', librarySizes.last)
  ]) {
    testWidgets(
        'a line the story gives to somebody else is named with its speaker; '
        'the story can be kept as it is ($label, $locale)', (tester) async {
      await pumpMaker(tester, size,
          locale: locale, lines: () => [OwnLine(speaks('Mia'), 'Juhu!')]);
      final l10n = lookupAppLocalizations(Locale(locale));
      // The writer gives every line to the narrator.
      author.everyLineByNarrator = true;
      await h.tapKey(tester, 'makerWrite');
      await h.settle(tester);
      expect(find.byKey(const ValueKey('storyReview')), findsNothing);
      expect(saying(l10n.makerOwnLinesMisgiven('Mia: Juhu!')), findsOneWidget);
      expect(actionLabel(tester, 'writingKeepWithout'), l10n.makerKeepAsIs);
      await h.tapKey(tester, 'writingKeepWithout');
      await h.settle(tester);
      expect(find.byKey(const ValueKey('storyReview')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, label) in [librarySizes.first, librarySizes.last]) {
    testWidgets('said words go into the row they were said for ($label)',
        (tester) async {
      await pumpMaker(tester, size,
          lines: () => [
                OwnLine(speaks('Mia'), 'Hello'),
                const OwnLine(NarratorSpeaks(), ''),
              ]);
      Finder mic(int row) => find.descendant(
          of: find.byKey(ValueKey('ownLineDictate-$row')),
          matching: find.byKey(const ValueKey('dictationButton')));
      expect(find.byKey(const ValueKey('dictationButton')), findsNWidgets(2));

      await tester.ensureVisible(mic(1));
      await tester.pumpAndSettle();
      await tester.tap(mic(1));
      await h.settle(tester);
      dictation.hear('And then it rained', isFinal: true);
      await dictation.end();
      await h.settle(tester);
      expect(textOf(tester, 1), 'And then it rained');
      // Said words join what the row already says.
      await tester.ensureVisible(mic(0));
      await tester.pumpAndSettle();
      await tester.tap(mic(0));
      await h.settle(tester);
      dictation.hear('my friend', isFinal: true);
      await dictation.end();
      await h.settle(tester);
      expect(textOf(tester, 0), 'Hello my friend');
      expect(dictation.listens.map((l) => l.$1), ['en-US', 'en-US']);

      await write(tester);
      expect(author.requests.single.brief.ownLines, [
        OwnLine(speaks('Mia'), 'Hello my friend'),
        const OwnLine(NarratorSpeaks(), 'And then it rained'),
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'at the most lines a story takes, no more can be added ($label)',
        (tester) async {
      await pumpMaker(tester, size,
          lines: () => [
                for (var i = 0; i < maxMakerOwnLines; i++)
                  OwnLine(const AnyoneSpeaks(), 'Line $i.'),
              ]);
      final l10n = lookupAppLocalizations(const Locale('en'));
      await tester.scrollUntilVisible(
          find.byKey(const ValueKey('ownLineAdd')), 400,
          scrollable: find.byType(Scrollable).first);
      expect(actionEnabled(tester, 'ownLineAdd'), isFalse);
      expect(
          saying(
              l10n.makerOwnLinesTooMuch(maxMakerOwnLines, maxMakerLineLength)),
          findsOneWidget);
      await h.tapKey(tester, 'ownLineDelete-${maxMakerOwnLines - 1}');
      expect(actionEnabled(tester, 'ownLineAdd'), isTrue);
      expect(find.byKey(const ValueKey('makerOwnLinesFull')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'the rows are kept while the family looks at "An idea"; the idea '
        'has its own hint ($label)', (tester) async {
      await pumpMaker(tester, size, ownLinesMode: false);
      expect(find.byKey(const ValueKey('makerHintIdea')), findsOneWidget);
      expect(find.byKey(const ValueKey('ownLineAdd')), findsNothing);
      await h.tapKey(tester, 'makerModeOwnLines');
      expect(find.byKey(const ValueKey('makerHintOwnLines')), findsOneWidget);
      await add(tester, 'speakerAnyone');
      await type(tester, 0, 'Hooray!');
      await h.tapKey(tester, 'makerModeIdea');
      expect(find.byKey(const ValueKey('ownLineText-0')), findsNothing);
      await h.tapKey(tester, 'makerModeOwnLines');
      expect(textOf(tester, 0), 'Hooray!');
      expect(chipOf(tester, 0),
          lookupAppLocalizations(const Locale('en')).speakerAnyone);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'a pasted line break becomes a blank; a row with too many characters '
      'says why "Write" waits', (tester) async {
    await pumpMaker(tester, librarySizes.first.$1,
        lines: () => [OwnLine(speaks('Mia'), '')]);
    final l10n = lookupAppLocalizations(const Locale('en'));
    final tooMuch =
        l10n.makerOwnLinesTooMuch(maxMakerOwnLines, maxMakerLineLength);
    await type(tester, 0, 'Hello!\r\n  Who are you?\n');
    expect(textOf(tester, 0), 'Hello! Who are you? ');
    expect(find.text(tooMuch), findsNothing);
    // 60 characters to see, 420 code points.
    const family = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466}';
    await type(tester, 0, family * 60);
    expect(find.text(tooMuch), findsOneWidget);
    expect(actionEnabled(tester, 'makerWrite'), isFalse);
    await type(tester, 0, 'Hello!\nWho are you?');
    expect(find.text(tooMuch), findsNothing);
    await write(tester);
    expect(author.requests.single.brief.ownLines,
        [OwnLine(speaks('Mia'), 'Hello! Who are you?')]);
  });

  testWidgets('a figure renamed after it was picked goes by its new name',
      (tester) async {
    await pumpMaker(tester, librarySizes.first.$1,
        lines: () => [
              OwnLine(FigureSpeaks('Mimi', ref: ref('Mia')), 'Hi!'),
              OwnLine(
                  OneOfSpeaks([
                    FigureSpeaks('Mimi', ref: ref('Mia')),
                    speaks('Ball'),
                  ]),
                  'Ho!'),
            ]);
    expect(chipOf(tester, 0), 'Mia');
    expect(
        chipOf(tester, 1),
        lookupAppLocalizations(const Locale('en'))
            .speakerOneOfLabel('Mia, Ball'));
  });

  testWidgets('"One of" two long names takes more lines on a phone',
      (tester) async {
    await pumpMaker(tester, librarySizes.first.$1,
        locale: 'de',
        lines: () => [
              OwnLine(
                  OneOfSpeaks(const [
                    FigureSpeaks('der orange Oktopus'),
                    FigureSpeaks('der rote Krebs'),
                  ]),
                  'Hier!'),
              OwnLine(speaks('Mia'), 'Da!'),
            ]);
    double heightOf(int row, String said) => tester
        .getSize(find.descendant(
            of: find.byKey(ValueKey('ownLineSpeaker-$row')),
            matching: find.textContaining(said)))
        .height;
    // The tests' font is too wide for a real pair of names: three lines are what it can show.
    expect(heightOf(0, 'Oktopus'), 3 * heightOf(1, 'Mia'));
    expect(tester.takeException(), isNull);
  });

  test('how a speaker is called on its chip', () {
    expect(
        speakerLabel(lookupAppLocalizations(const Locale('en')),
            OneOfSpeaks(const [FigureSpeaks('A'), FigureSpeaks('B')])),
        'One of: A, B');
    expect(
        speakerLabel(lookupAppLocalizations(const Locale('de')),
            const OtherSpeaker('together')),
        'together');
  });
}
