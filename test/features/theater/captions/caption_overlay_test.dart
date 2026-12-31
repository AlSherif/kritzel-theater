// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption_style.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption_rules.dart';
import 'package:kritzel_theater/features/theater/captions/presentation/caption_overlay.dart';
import 'package:kritzel_theater/features/theater/captions/presentation/caption_facts.dart';
import 'package:kritzel_theater/features/theater/captions/presentation/stage_dress.dart';
import 'package:material_ui/material_ui.dart';

/// The caption overlay in the stage's plain dress (plan design-settings-theater, T4): size,
/// pages, tone and place. In the test font every letter is as wide as the font is high, so a
/// subtitle's line holds 20 letters and a bubble's 12. The look's dress with the bundled fonts:
/// `test/app/stage_dress_test.dart`.
void main() {
  late ValueNotifier<Caption?> caption;
  late ValueNotifier<CaptionFacts> facts;
  late CaptionLayoutHolder layout;

  setUp(() {
    caption = ValueNotifier(null);
    facts = ValueNotifier(CaptionFacts.none);
    layout = CaptionLayoutHolder();
  });
  tearDown(() {
    caption.dispose();
    facts.dispose();
  });

  /// Pumps the overlay over a whole [screen]; returns the stage box in it.
  Future<Rect> pump(
    WidgetTester tester,
    Size screen, {
    CaptionStyle style = CaptionStyle.band,
    CaptionBackground background = CaptionBackground.soft,
    double textScale = 1,
    bool highContrast = false,
    EdgeInsets safe = EdgeInsets.zero,
    ValueListenable<bool>? paused,
  }) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final box = StageGeometry.stageBox(screen);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            highContrast: highContrast),
        child: child!,
      ),
      home: ColoredBox(
        color: Colors.black,
        child: Stack(children: [
          Positioned.fill(
            child: CaptionOverlay(
              caption: caption,
              stageBox: box,
              style: style,
              background: background,
              facts: facts,
              safe: safe,
              layout: layout,
              paused: paused,
            ),
          ),
        ]),
      ),
    ));
    return box;
  }

  /// Shows [line] with the stage's facts for it (rectangles and the mouth in stage units).
  Future<void> show(
    WidgetTester tester,
    Caption line, {
    Rect? speaker,
    List<Rect>? figures,
    Offset? mouth,
    CaptionLight tone = CaptionLight.day,
    Rect opening = CaptionFacts.stage,
  }) async {
    facts.value = CaptionFacts(
        line: line,
        tone: tone,
        opening: opening,
        speaker: speaker,
        figures: figures ?? [if (speaker != null) speaker],
        mouth: mouth);
    caption.value = line;
    await tester.pump();
  }

  RichText words(WidgetTester tester) =>
      tester.widget<RichText>(find.byKey(const ValueKey('captionText')));

  /// The spans of the caption text: (text, underlined).
  List<(String, bool)> spans(WidgetTester tester) {
    final result = <(String, bool)>[];
    words(tester).text.visitChildren((span) {
      if (span is TextSpan && span.text != null) {
        result.add((
          span.text!,
          span.style?.decoration == TextDecoration.underline,
        ));
      }
      return true;
    });
    return result;
  }

  const phone = Size(844, 390);
  const fox = RoleId('fox');
  const foxLine = Caption(speakerName: 'Fox', text: 'Hello you!', role: fox);

  group('subtitle', () {
    testWidgets('a role\'s line starts with its name, underlined',
        (tester) async {
      await pump(tester, phone);
      await show(
          tester, const Caption(speakerName: 'Fox', text: 'Hello, Hedgehog!'));
      expect(spans(tester),
          [('Fox', true), (': ', false), ('Hello, Hedgehog!', false)]);
      final style = words(tester).text.style!;
      expect(style.fontWeight, isNull);
      expect(style.fontStyle, isNull);
    });

    testWidgets('the narrator\'s line has no name and is upright',
        (tester) async {
      await pump(tester, phone);
      await show(
          tester, const Caption(speakerName: null, text: 'Once upon a time'));
      expect(spans(tester), [('Once upon a time', false)]);
      expect(words(tester).text.style!.fontStyle, isNull);
    });

    testWidgets('clearing the caption hides it', (tester) async {
      await pump(tester, phone);
      await show(tester, const Caption(speakerName: 'Fox', text: 'Hi'));
      expect(find.byKey(const ValueKey('caption')), findsOneWidget);
      expect(layout.value, isNotNull);
      caption.value = null;
      await tester.pump();
      expect(find.byKey(const ValueKey('caption')), findsNothing);
      expect(layout.value, isNull);
    });

    testWidgets('a line waits for the stage\'s facts for it', (tester) async {
      await pump(tester, phone);
      caption.value = foxLine;
      await tester.pump();
      expect(find.byKey(const ValueKey('caption')), findsNothing);
      facts.value = const CaptionFacts(line: foxLine);
      await tester.pump();
      expect(find.byKey(const ValueKey('caption')), findsOneWidget);
    });

    for (final (screen, label) in const [
      (Size(390, 844), 'phone portrait'),
      (Size(844, 390), 'phone landscape'),
      (Size(820, 1180), 'tablet portrait'),
      (Size(1180, 820), 'tablet landscape'),
    ]) {
      for (final textScale in const [1.0, 2.0]) {
        testWidgets(
            'the font is 5 % of the stage height, the plate as wide as its '
            'text, at most two balanced lines, whole on a $label '
            '(text scale $textScale)', (tester) async {
          final box = await pump(tester, screen, textScale: textScale);
          final unit = box.height * 0.05;
          // the system text size counts, up to 1.3 times
          final letter = unit * (textScale > 1.3 ? 1.3 : textScale);
          await show(tester, const Caption(speakerName: null, text: 'Hi all'));
          expect(words(tester).text.style!.fontSize, closeTo(unit, 1e-9));
          expect(words(tester).textScaler.scale(10),
              closeTo(textScale > 1.3 ? 13 : 10 * textScale, 1e-9));
          var plate = layout.value!.plate;
          expect(layout.value!.lines, 1);
          expect(plate.width, closeTo(6 * letter + 1.6 * unit, 2));
          expect(plate.center.dx, closeTo(box.center.dx, 0.01));

          // 26 letters: two lines of 13, not 20 and 6
          await show(
              tester,
              const Caption(
                  speakerName: null, text: 'aaaa bbbb cccc dddd eeee ff'));
          plate = layout.value!.plate;
          expect(layout.value!.lines, 2);
          if (textScale == 1) {
            expect(layout.value!.pages, 1);
            expect(plate.width, lessThan(16 * letter + 1.6 * unit));
          }
          expect(plate.width, lessThanOrEqualTo(21.6 * unit + 1));
          expect(Offset.zero & screen, _holds(plate));
          expect(tester.getRect(find.byKey(const ValueKey('caption'))), plate);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets(
        'on a phone held sideways it lies on the picture\'s lower edge, '
        'see-through', (tester) async {
      final box = await pump(tester, phone);
      final unit = box.height * 0.05;
      await show(tester, const Caption(speakerName: 'Fox', text: 'Hello!'));
      final plate = layout.value!.plate;
      expect(plate.bottom, closeTo(390 - 0.4 * unit, 0.01));
      expect(layout.value!.fill, 0.60);
      expect(find.byKey(const ValueKey('captionOnBlack')), findsNothing);
      // one line: 1.25 + 0.6 units of the stage's 20
      expect(plate.height / box.height, lessThan(0.10));
    });

    testWidgets(
        'on a tablet held upright it hangs under the picture and hides '
        'nothing: drawn solid on the black', (tester) async {
      final box = await pump(tester, const Size(820, 1180));
      final unit = box.height * 0.05;
      await show(tester,
          const Caption(speakerName: 'Fox', text: 'Hello there dear Hedgehog'));
      final plate = layout.value!.plate;
      expect(layout.value!.lines, 2);
      expect(plate.top, closeTo(box.bottom + 0.4 * unit, 0.01));
      expect(plate.intersect(box).height, lessThanOrEqualTo(0));
      expect(find.byKey(const ValueKey('captionOnBlack')), findsOneWidget);
      final solid = tester.widget<DecoratedBox>(find.descendant(
          of: find.byKey(const ValueKey('captionOnBlack')),
          matching: find.byType(DecoratedBox)));
      expect((solid.decoration as BoxDecoration).color!.a, closeTo(0.94, 0.01));
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('caption')),
              matching: find.byType(DecoratedBox)),
          findsOneWidget);
    });

    testWidgets(
        'on a tablet held sideways one line hangs in the black; two lines '
        'lie on the edge, the part on black solid', (tester) async {
      final box = await pump(tester, const Size(1180, 820));
      final unit = box.height * 0.05;
      await show(tester, const Caption(speakerName: 'Fox', text: 'Hello!'));
      var plate = layout.value!.plate;
      expect(plate.top, closeTo(box.bottom + 0.4 * unit, 0.01));
      // at most 1 % of the stage's height is covered: none
      expect(plate.intersect(box).height, lessThanOrEqualTo(box.height * 0.01));

      await show(tester,
          const Caption(speakerName: 'Fox', text: 'Hello there dear Hedgehog'));
      plate = layout.value!.plate;
      expect(layout.value!.lines, 2);
      expect(plate.bottom, closeTo(820 - 0.4 * unit, 0.01));
      final covered = plate.intersect(box).height;
      expect(covered, greaterThan(0));
      expect(covered / box.height, lessThanOrEqualTo(0.08));
      // two parts: see-through on the picture, solid on the black
      final parts = tester
          .widgetList<DecoratedBox>(find.descendant(
              of: find.byKey(const ValueKey('caption')),
              matching: find.byType(DecoratedBox)))
          .map((box) => (box.decoration as BoxDecoration).color!.a)
          .toList();
      expect(parts, hasLength(2));
      expect(parts[0], closeTo(0.60, 0.01));
      expect(parts[1], closeTo(0.94, 0.01));
    });

    testWidgets('it hangs under a picture that is lower than the stage',
        (tester) async {
      final box = await pump(tester, phone);
      final scale = box.height / StageGeometry.height;
      final unit = box.height * 0.05;
      // a wide picture: the middle 60 % of the stage's height
      await show(tester, const Caption(speakerName: 'Fox', text: 'Hello!'),
          opening: const Rect.fromLTWH(0, 180, 1600, 540));
      final plate = layout.value!.plate;
      expect(plate.top, closeTo(box.top + 720 * scale + 0.4 * unit, 0.01));
      expect(find.byKey(const ValueKey('captionOnBlack')), findsOneWidget);
    });

    testWidgets('it stays above the screen\'s safe bottom edge',
        (tester) async {
      final box =
          await pump(tester, phone, safe: const EdgeInsets.only(bottom: 21));
      final unit = box.height * 0.05;
      await show(tester, const Caption(speakerName: 'Fox', text: 'Hello!'));
      expect(layout.value!.plate.bottom, closeTo(390 - 21 - 0.4 * unit, 0.01));
    });

    testWidgets('at night the tone is the night\'s, the soft fill denser',
        (tester) async {
      await pump(tester, phone);
      await show(tester, const Caption(speakerName: 'Fox', text: 'Hello!'),
          tone: CaptionLight.night);
      expect(layout.value!.tone, CaptionLight.night);
      expect(layout.value!.fill, 0.70);
      expect(words(tester).text.style!.color, PlainStageDress.paper);
    });

    testWidgets('"Solid" and the device\'s high contrast give a solid plate',
        (tester) async {
      await pump(tester, phone, background: CaptionBackground.solid);
      await show(tester, const Caption(speakerName: 'Fox', text: 'Hello!'));
      expect(layout.value!.fill, 0.94);
      for (final background in CaptionBackground.values) {
        await pump(tester, phone, background: background, highContrast: true);
        await tester.pump();
        expect(layout.value!.fill, 0.94, reason: background.name);
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('caption')),
                matching: find.byType(DecoratedBox)),
            findsOneWidget,
            reason: background.name);
      }
    });

    testWidgets('"Text only" paints no plate; the letters carry an outline',
        (tester) async {
      final box =
          await pump(tester, phone, background: CaptionBackground.textOnly);
      final unit = box.height * 0.05;
      await show(tester, const Caption(speakerName: 'Fox', text: 'Hello!'));
      expect(layout.value!.fill, 0);
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('caption')),
              matching: find.byType(DecoratedBox)),
          findsNothing);
      // a ring of the plate's colour, a tenth of the font size wide
      final ring = words(tester)
          .text
          .style!
          .shadows!
          .where((s) => s.blurRadius == 0)
          .toList();
      expect(ring, hasLength(16));
      for (final shadow in ring) {
        expect(shadow.offset.distance, closeTo(unit * 0.10, 1e-6));
        expect(shadow.color, PlainStageDress.paper);
      }
      // with a plate there is none
      await pump(tester, phone);
      await tester.pump();
      expect(
          (words(tester).text.style!.shadows ?? const <Shadow>[])
              .where((s) => s.blurRadius == 0),
          isEmpty);
    });
  });

  group('pages', () {
    /// The pages shown while a line [length] long plays, in order.
    Future<List<String>> played(WidgetTester tester, Duration length) async {
      final shown = <String>[];
      final step = Duration(microseconds: length.inMicroseconds ~/ 400);
      for (var i = 0; i <= 400; i++) {
        final value = layout.value!;
        expect(value.lines, lessThanOrEqualTo(3));
        final rich = words(tester);
        final page = (rich.text as TextSpan).children!.last as TextSpan;
        if (shown.length <= value.page) shown.add(page.text!);
        expect(shown.length, value.page + 1);
        // nothing is cut on any page
        final paragraph = tester.renderObject<RenderParagraph>(
            find.byKey(const ValueKey('captionText')));
        expect(paragraph.didExceedMaxLines, isFalse);
        await tester.pump(step);
      }
      return shown;
    }

    // 129 letters: the longest line a writer may give a role.
    final long = [
      'When the wind came over the hill,',
      'the little kite pulled harder on its string',
      'and I held on with both hands and laughed out loud!',
    ].join(' ');

    testWidgets('a 129-letter line is shown in pages, whole, over its length',
        (tester) async {
      expect(long.length, 129);
      await pump(tester, phone);
      const length = Duration(seconds: 10);
      final line = Caption(speakerName: 'Fox', text: long, length: length);
      await show(tester, line);
      expect(layout.value!.pages, greaterThan(1));
      expect(layout.value!.page, 0);
      final pages = await played(tester, length);
      expect(pages.join(' '), long);
      expect(pages.length, layout.value!.pages);
      // the name stays on every page
      expect(spans(tester).first, ('Fox', true));
      // every page turned before the line's end: the last one from 85 % of its share on
      expect(layout.value!.page, layout.value!.pages - 1);
    });

    testWidgets('a name that fills the plate is left out, the line still shows',
        (tester) async {
      // a cast name may be up to 1000 letters (ScriptLimits.maxNameLength)
      final name = 'Sir ${'Bartholomew ' * 12}the Third';
      await pump(tester, phone);
      await show(tester, Caption(speakerName: name, text: 'Hello, Hedgehog!'));
      expect(tester.takeException(), isNull);
      expect(layout.value!.pages, 1);
      final children = (words(tester).text as TextSpan).children!;
      expect(children, hasLength(1));
      expect((children.single as TextSpan).text, 'Hello, Hedgehog!');
    });

    testWidgets('a 2000-letter line loses nothing', (tester) async {
      final text =
          List.generate(400, (i) => i % 7 == 6 ? 'end$i.' : 'w${i % 97}')
              .join(' ');
      final whole = text.padRight(2000, ' z').trim();
      expect(whole.length, greaterThanOrEqualTo(1999));
      await pump(tester, phone);
      const length = Duration(minutes: 3);
      await show(
          tester, Caption(speakerName: null, text: whole, length: length));
      expect(layout.value!.pages, greaterThan(40));
      // every page comes up, in order
      final shown = <String>[];
      while (true) {
        final value = layout.value!;
        final page =
            (words(tester).text as TextSpan).children!.last as TextSpan;
        if (shown.length <= value.page) shown.add(page.text!);
        if (value.page == value.pages - 1) break;
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(shown.join(' '), whole.split(RegExp(r'\s+')).join(' '));
    });

    testWidgets('a new line starts on its first page; no page turns after it',
        (tester) async {
      await pump(tester, phone);
      await show(
          tester,
          Caption(
              speakerName: 'Fox',
              text: long,
              length: const Duration(seconds: 10)));
      await tester.pump(const Duration(seconds: 6));
      expect(layout.value!.page, greaterThan(0));
      await show(tester, const Caption(speakerName: 'Owl', text: 'Oh!'));
      expect(layout.value!.page, 0);
      expect(layout.value!.pages, 1);
      await tester.pump(const Duration(seconds: 10));
      expect(spans(tester).last, ('Oh!', false));
      caption.value = null;
      await tester.pump();
    });

    testWidgets('a held show holds its page; it turns once the show goes on',
        (tester) async {
      final paused = ValueNotifier(false);
      addTearDown(paused.dispose);
      await pump(tester, phone, paused: paused);
      await show(
          tester,
          Caption(
              speakerName: 'Fox',
              text: long,
              length: const Duration(seconds: 10)));
      paused.value = true; // plan player-pause
      await tester.pump(const Duration(seconds: 30));
      expect(layout.value!.page, 0);
      paused.value = false;
      await tester.pump(const Duration(seconds: 10));
      expect(layout.value!.page, layout.value!.pages - 1);
    });

    testWidgets('a line without a length stays on its first page',
        (tester) async {
      await pump(tester, phone);
      await show(tester, Caption(speakerName: 'Fox', text: long));
      await tester.pump(const Duration(seconds: 30));
      expect(layout.value!.page, 0);
    });
  });

  group('speech bubble', () {
    // a figure in the middle of the stage, in stage units
    const middle = Rect.fromLTWH(700, 450, 200, 350);

    for (final (screen, label) in const [
      (Size(390, 844), 'phone portrait'),
      (Size(844, 390), 'phone landscape'),
      (Size(820, 1180), 'tablet portrait'),
      (Size(1180, 820), 'tablet landscape'),
    ]) {
      testWidgets(
          'stands above its speaker, without the name, its tail short of '
          'the figure, on a $label', (tester) async {
        final box = await pump(tester, screen, style: CaptionStyle.bubble);
        final scale = box.height / StageGeometry.height;
        final unit = box.height * 0.05;
        await show(tester, foxLine,
            speaker: middle, mouth: const Offset(800, 520));
        expect(tester.takeException(), isNull);
        final value = layout.value!;
        expect(value.spot, BubbleSpot.above);
        expect(spans(tester), [('Hello you!', false)]);
        final speaker = Rect.fromLTWH(box.left + 700 * scale,
            box.top + 450 * scale, 200 * scale, 350 * scale);
        expect(value.plate.bottom, closeTo(speaker.top - unit, 0.01));
        expect(value.plate.center.dx, closeTo(speaker.center.dx, 0.01));
        expect(value.plate.width, lessThanOrEqualTo(14 * unit + 1));
        expect(box, _holds(value.plate));
        expect(tester.getRect(find.byKey(const ValueKey('speechBubble'))),
            value.plate);
        // the tail: towards the mouth, a quarter unit above the figure's box
        expect(value.tailTip!.dx, closeTo(speaker.center.dx, 0.01));
        expect(value.tailTip!.dy, closeTo(speaker.top - 0.25 * unit, 0.01));

        // the narrator's line is a subtitle
        await show(
            tester, const Caption(speakerName: null, text: 'Once upon a time'));
        expect(find.byKey(const ValueKey('speechBubble')), findsNothing);
        expect(find.byKey(const ValueKey('caption')), findsOneWidget);
        expect(layout.value!.spot, isNull);
      });
    }

    testWidgets('a speaker who is not on stage gets a subtitle with its name',
        (tester) async {
      await pump(tester, phone, style: CaptionStyle.bubble);
      await show(tester, foxLine);
      expect(find.byKey(const ValueKey('speechBubble')), findsNothing);
      expect(spans(tester).first, ('Fox', true));
    });

    testWidgets('it takes the place that covers the least of the figures',
        (tester) async {
      final box = await pump(tester, phone, style: CaptionStyle.bubble);
      final scale = box.height / StageGeometry.height;
      // a tall neighbour whose head lies above and to the right of the speaker
      const tall = Rect.fromLTWH(850, 150, 300, 650);
      await show(tester, foxLine, speaker: middle, figures: [middle, tall]);
      final value = layout.value!;
      expect(value.spot, BubbleSpot.aboveLeft);
      final neighbour = Rect.fromLTWH(box.left + 850 * scale,
          box.top + 150 * scale, 300 * scale, 650 * scale);
      expect(value.plate.overlaps(neighbour), isFalse);
    });

    testWidgets('it stays inside the stage beside a speaker at the edge',
        (tester) async {
      final box = await pump(tester, phone, style: CaptionStyle.bubble);
      for (final speaker in const [
        Rect.fromLTWH(0, 0, 200, 900),
        Rect.fromLTWH(1400, 0, 200, 900),
        Rect.fromLTWH(600, 0, 400, 900),
      ]) {
        await show(
            tester,
            Caption(
                speakerName: 'Fox', text: 'Hello ${speaker.left}', role: fox),
            speaker: speaker);
        expect(box, _holds(layout.value!.plate), reason: '$speaker');
      }
    });

    testWidgets(
        'it keeps its place while its speaker moves less than its width, '
        'and follows it', (tester) async {
      final box = await pump(tester, phone, style: CaptionStyle.bubble);
      final scale = box.height / StageGeometry.height;
      const tall = Rect.fromLTWH(850, 150, 300, 650);
      await show(tester, foxLine, speaker: middle, figures: [middle, tall]);
      expect(layout.value!.spot, BubbleSpot.aboveLeft);
      final width = layout.value!.plate.width;
      final left = layout.value!.plate.left;
      // a small step, the neighbour gone: the place stays, the bubble follows
      final step = (width * 0.5) / scale;
      final moved = middle.shift(Offset(-step, 0));
      facts.value =
          CaptionFacts(line: foxLine, speaker: moved, figures: [moved]);
      await tester.pump();
      expect(layout.value!.spot, BubbleSpot.aboveLeft);
      expect(layout.value!.plate.left, closeTo(left - width * 0.5, 0.01));
      // a walk across the stage: chosen anew
      final far = middle.shift(Offset(-(width * 1.2) / scale, 0));
      facts.value = CaptionFacts(line: foxLine, speaker: far, figures: [far]);
      await tester.pump();
      // near the left edge: above would be pushed aside, above right stands free
      expect(layout.value!.spot, BubbleSpot.aboveRight);
    });

    testWidgets('at most three lines; a longer line is shown in pages',
        (tester) async {
      final box = await pump(tester, phone, style: CaptionStyle.bubble);
      final unit = box.height * 0.05;
      const length = Duration(seconds: 8);
      const text = 'one two three four five six seven eight nine ten eleven '
          'twelve thirteen fourteen fifteen';
      const line =
          Caption(speakerName: 'Fox', text: text, role: fox, length: length);
      await show(tester, line, speaker: middle);
      expect(find.byKey(const ValueKey('speechBubble')), findsOneWidget);
      expect(layout.value!.pages, greaterThan(1));
      final shown = <String>[];
      for (var i = 0; i <= 80; i++) {
        final value = layout.value!;
        expect(value.lines, lessThanOrEqualTo(3));
        expect(value.plate.width, lessThanOrEqualTo(14 * unit + 1));
        expect(box, _holds(value.plate));
        final page =
            (words(tester).text as TextSpan).children!.last as TextSpan;
        if (shown.length <= value.page) shown.add(page.text!);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(shown.join(' '), text);
    });

    testWidgets('"Text only" keeps the bubble\'s line and tail, without a fill',
        (tester) async {
      await pump(tester, phone,
          style: CaptionStyle.bubble, background: CaptionBackground.textOnly);
      await show(tester, foxLine, speaker: middle);
      expect(find.byKey(const ValueKey('speechBubble')), findsOneWidget);
      expect(layout.value!.fill, 0);
      expect(layout.value!.tailTip, isNotNull);
    });
  });
}

/// Matches a rectangle that holds [inner] whole (half a point of rounding allowed).
Matcher _holds(Rect inner) => predicate<Rect>(
    (outer) =>
        inner.left >= outer.left - 0.5 &&
        inner.top >= outer.top - 0.5 &&
        inner.right <= outer.right + 0.5 &&
        inner.bottom <= outer.bottom + 0.5,
    'holds $inner');
