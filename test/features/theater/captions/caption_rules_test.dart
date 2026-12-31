// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption_style.dart';
import 'package:kritzel_theater/features/theater/effects/effects_model.dart'
    show StageLook;
import 'package:kritzel_theater/features/theater/captions/domain/caption_rules.dart';

import '../stage/scene_looks_test.dart' show catalog;

/// The captions' rules (plan design-settings-theater, Decisions 5 and 7 to 10).
void main() {
  test('the tone follows the scene\'s time of day: night for nights and darks',
      () {
    CaptionLight tone(String time) {
      final look = catalog.time(time).look;
      return captionToneFor(
          StageLook(timeId: time, timeLook: look, night: look.isNight));
    }

    expect(captionToneFor(StageLook.plain), CaptionLight.day);
    for (final time in [
      'day',
      'dawn',
      'sunrise',
      'morning',
      'noon',
      'afternoon',
      'goldenHour',
      'sunset',
      'blueHour',
      'dusk',
    ]) {
      expect(tone(time), CaptionLight.day, reason: time);
    }
    for (final time in ['night', 'moonlitNight', 'darkRoom', 'pitchBlack']) {
      expect(tone(time), CaptionLight.night, reason: time);
    }
  });

  test('high contrast shows every background solid', () {
    for (final background in CaptionBackground.values) {
      expect(background.shown(highContrast: false), background);
      expect(background.shown(highContrast: true), CaptionBackground.solid);
    }
  });

  test('the caption font: a bundled family, else as the look', () {
    const bundled = ['Chewy', 'Schoolbell'];
    expect(captionFontOf(null, bundled), isNull);
    expect(captionFontOf('Chewy', bundled), 'Chewy');
    expect(captionFontOf('Gone', bundled), isNull);
    expect(captionFontOf('Chewy', const []), isNull);
  });

  group('a subtitle\'s place', () {
    // (screen, the picture's aspect ratio or null for none, hangs under the picture)
    for (final (screen, aspect, hangs) in const [
      ((844.0, 390.0), 4 / 3, false),
      ((844.0, 390.0), 16 / 9, false),
      ((844.0, 390.0), null, false),
      ((1180.0, 820.0), 4 / 3, true),
      ((1180.0, 820.0), 16 / 9, true),
      ((1180.0, 820.0), null, true),
      ((1280.0, 800.0), 16 / 9, false),
      ((1280.0, 800.0), 4 / 3, false),
      ((1366.0, 1024.0), 16 / 9, true),
      ((1366.0, 1024.0), 4 / 3, true),
      ((820.0, 1180.0), 4 / 3, true),
      ((820.0, 1180.0), 16 / 9, true),
      ((820.0, 1180.0), null, true),
    ]) {
      test('on $screen with a ${aspect ?? 'full'} picture', () {
        final (width, height) = screen;
        // the stage: 16:9, as large as fits, in the middle
        final stageHeight = width / height > 16 / 9 ? height : width * 9 / 16;
        final stageWidth = stageHeight * 16 / 9;
        final stageTop = (height - stageHeight) / 2;
        final unit = stageHeight * 0.05;
        // the picture inside the stage: as high as the stage unless it is wider than 16:9
        final pictureHeight = aspect == null || aspect <= 16 / 9
            ? stageHeight
            : stageWidth / aspect;
        final pictureBottom = stageTop + (stageHeight + pictureHeight) / 2;
        for (final lines in [1, 2]) {
          final plate = unit * (1.3 * lines + 0.6);
          final top = subtitleTop(
              pictureBottom: pictureBottom,
              safeBottom: height,
              plateHeight: plate,
              unit: unit);
          // always whole on the screen
          expect(top, greaterThanOrEqualTo(0));
          expect(top + plate, lessThanOrEqualTo(height + 1e-9));
          final under = top >= pictureBottom;
          if (lines == 1) expect(under, hangs, reason: '$top, $pictureBottom');
          if (under) {
            expect(top - pictureBottom, closeTo(subtitleGap * unit, 1e-9));
          } else {
            expect(height - (top + plate), closeTo(subtitleGap * unit, 1e-9));
          }
        }
      });
    }

    test('never above the safe top, whatever the room', () {
      expect(
          subtitleTop(
              pictureBottom: 300,
              safeBottom: 100,
              plateHeight: 200,
              unit: 20,
              top: 24),
          24);
    });
  });

  group('a bubble\'s place', () {
    const stage = CaptionBox(0, 0, 1600, 900);
    const unit = 45.0;
    const width = 400.0, height = 150.0;

    test('above its speaker when nothing is in the way', () {
      const speaker = CaptionBox(700, 500, 900, 800);
      final place = bubblePlace(
          width: width,
          height: height,
          speaker: speaker,
          figures: const [speaker],
          stage: stage,
          unit: unit);
      expect(place.spot, BubbleSpot.above);
      expect(place.score, 0);
      expect(place.box,
          const CaptionBox(600, 500 - unit - height, 1000, 500 - unit));
    });

    test('each of the five places lies beside the speaker', () {
      const speaker = CaptionBox(700, 500, 900, 800);
      CaptionBox at(BubbleSpot spot) => bubbleAt(spot,
              width: width,
              height: height,
              speaker: speaker,
              stage: stage,
              unit: unit)
          .box;
      expect(at(BubbleSpot.aboveLeft).right, 800);
      expect(at(BubbleSpot.aboveRight).left, 800);
      expect(at(BubbleSpot.left).right, 700 - unit);
      expect(at(BubbleSpot.right).left, 900 + unit);
      expect(at(BubbleSpot.left).centerY, 500 + 300 * 0.2);
      for (final spot in BubbleSpot.values) {
        expect(at(spot).overlap(speaker), 0, reason: spot.name);
      }
    });

    test('a neighbour\'s head sends it to the other side', () {
      const speaker = CaptionBox(700, 400, 900, 800);
      // a tall figure whose head lies where "above" and "above right" would be
      const tall = CaptionBox(850, 150, 1150, 800);
      final place = bubblePlace(
          width: width,
          height: height,
          speaker: speaker,
          figures: const [speaker, tall],
          stage: stage,
          unit: unit);
      expect(place.spot, BubbleSpot.aboveLeft);
      expect(place.box.overlap(tall), 0);
    });

    test('a head counts four times a body', () {
      const figure = CaptionBox(0, 0, 100, 100);
      const onHead = CaptionBox(0, 0, 100, 10);
      const onBody = CaptionBox(0, 60, 100, 70);
      expect(bubbleScore(onBody, const [figure], shift: 0, unit: unit), 1000);
      expect(bubbleScore(onHead, const [figure], shift: 0, unit: unit), 4000);
      // being moved to stay inside the stage costs too
      expect(bubbleScore(onBody, const [], shift: 2, unit: unit), 2 * unit);
    });

    test('a tie goes to the earlier place', () {
      // nobody on stage but a speaker in the middle: above, above left and above right all
      // cost nothing
      const speaker = CaptionBox(700, 500, 900, 800);
      expect(
          bubblePlace(
                  width: width,
                  height: height,
                  speaker: speaker,
                  figures: const [],
                  stage: stage,
                  unit: unit)
              .spot,
          BubbleSpot.values.first);
    });

    test('it stays inside the stage, by the margin', () {
      // a speaker in the top left corner, as high as the stage
      const speaker = CaptionBox(0, 0, 200, 900);
      for (final spot in BubbleSpot.values) {
        final at = bubbleAt(spot,
            width: width,
            height: height,
            speaker: speaker,
            stage: stage,
            unit: unit);
        const margin = subtitleGap * unit;
        expect(at.box.left, greaterThanOrEqualTo(margin), reason: spot.name);
        expect(at.box.top, greaterThanOrEqualTo(margin), reason: spot.name);
        expect(at.box.right, lessThanOrEqualTo(1600 - margin));
        expect(at.box.bottom, lessThanOrEqualTo(900 - margin));
      }
      final place = bubblePlace(
          width: width,
          height: height,
          speaker: speaker,
          figures: const [speaker],
          stage: stage,
          unit: unit);
      // beside it: the only place that covers nothing of it
      expect(place.spot, BubbleSpot.right);
      expect(place.box.overlap(speaker), 0);
    });

    test('it keeps its place while the speaker moves less than its width', () {
      bool keeps(double dx, double dy) => bubbleKeepsSpot(
          thenX: 100, thenY: 100, nowX: 100 + dx, nowY: 100 + dy, width: 400);
      expect(keeps(0, 0), isTrue);
      expect(keeps(399, 0), isTrue);
      expect(keeps(300, 200), isTrue);
      expect(keeps(400, 0), isFalse);
      expect(keeps(300, 300), isFalse);
    });

    test('the tail ends a quarter unit outside the speaker, towards the mouth',
        () {
      const speaker = CaptionBox(700, 500, 900, 800);
      const bubble = CaptionBox(600, 305, 1000, 455);
      final tip = tailTip(
          bubble: bubble,
          speaker: speaker,
          targetX: 800,
          targetY: 560,
          unit: unit)!;
      expect(tip.x, 800);
      expect(tip.y, closeTo(500 - tailGap * unit, 1e-9));
      // from the side
      const beside = CaptionBox(945, 485, 1345, 635);
      final side = tailTip(
          bubble: beside,
          speaker: speaker,
          targetX: 800,
          targetY: 560,
          unit: unit)!;
      expect(side.x, closeTo(900 + tailGap * unit, 1e-9));
      expect(side.y, inInclusiveRange(500, 635));
      // a bubble whose middle lies on its speaker has no tail
      expect(
          tailTip(
              bubble: const CaptionBox(700, 500, 900, 600),
              speaker: speaker,
              targetX: 800,
              targetY: 560,
              unit: unit),
          isNull);
    });
  });

  group('pages', () {
    bool Function(String) upTo(int letters) => (page) => page.length <= letters;

    test('a line that fits is one page', () {
      expect(captionPages('Hello, Hedgehog!', upTo(40)), ['Hello, Hedgehog!']);
      expect(captionPages('   ', upTo(40)), ['']);
    });

    test('a long line splits at sentence ends, then clause marks, then words',
        () {
      expect(
          captionPages(
              'I found a red kite. It flew over the hill and far away.',
              upTo(30)),
          ['I found a red kite.', 'It flew over the hill and far', 'away.']);
      expect(
          captionPages(
              'We ran up the green hill, and then we rolled down', upTo(30)),
          ['We ran up the green hill,', 'and then we rolled down']);
      // a sentence end too early in the page doesn't split it
      expect(
          captionPages(
              'Oh. We ran up the hill and rolled down again', upTo(30)),
          ['Oh. We ran up the hill and', 'rolled down again']);
    });

    test('a word wider than a page is split between letters', () {
      expect(captionPages('Donaudampfschifffahrt ahoi', upTo(8)),
          ['Donaudam', 'pfschiff', 'fahrt', 'ahoi']);
    });

    test(
        'a one-letter word or a word\'s last letter never leaves an empty word',
        () {
      // the review's case: a page fits one letter only
      expect(captionPages('ab c', upTo(1)), ['a', 'b', 'c']);
      expect(captionPages('x yz', upTo(1)), ['x', 'y', 'z']);
    });

    test('where not even one letter fits, the rest is one page', () {
      expect(captionPages('Hello there', (_) => false), ['Hello there']);
      // after a page that fitted
      expect(captionPages('Hi you all', (page) => page == 'Hi'),
          ['Hi', 'you all']);
    });

    test('nothing is cut: the pages give the whole line', () {
      final long = List.generate(400,
              (i) => i % 9 == 8 ? 'word$i.' : (i % 5 == 4 ? 'w$i,' : 'w$i'))
          .join(' ');
      for (final letters in [12, 40, 97]) {
        final pages = captionPages(long, upTo(letters));
        expect(pages.join(' '), long);
        expect(pages.every((p) => p.isNotEmpty && p.length <= letters), isTrue);
      }
    });

    test('each page shows for its share of the line; the times sum to it', () {
      const length = Duration(milliseconds: 7001);
      final pages = ['a' * 10, 'b' * 30, 'c' * 7, ''];
      final times = pageTimes(pages, length);
      expect(times.fold(Duration.zero, (a, b) => a + b), length);
      expect(
          times[1].inMicroseconds / times[0].inMicroseconds, closeTo(3, 0.01));
      expect(times.every((t) => t > Duration.zero), isTrue);
      expect(pageTimes(const [], length), isEmpty);
      expect(pageTimes(const ['one'], length), [length]);

      expect(pageAt(times, Duration.zero), 0);
      expect(pageAt(times, times[0] - const Duration(microseconds: 1)), 0);
      expect(pageAt(times, times[0]), 1);
      expect(pageAt(times, times[0] + times[1]), 2);
      // the last page stays when the line runs longer
      expect(pageAt(times, length * 3), 3);
      expect(pageAt(const [], length), 0);
    });
  });
}
