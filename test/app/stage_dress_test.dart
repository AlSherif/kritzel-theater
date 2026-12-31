// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/stage_dress.dart';
import 'package:kritzel_theater/features/stories/stories.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption.dart';
import 'package:kritzel_theater/features/theater/captions/domain/caption_style.dart';
import 'package:kritzel_theater/features/theater/effects/presentation/stage_geometry.dart';
import 'package:kritzel_theater/features/theater/captions/presentation/caption_overlay.dart';
import 'package:kritzel_theater/features/theater/captions/presentation/caption_facts.dart';
import 'package:kritzel_theater/features/theater/theater.dart'
    show CaptionBackground, CaptionLight, StageMark;
import 'package:kritzel_theater/features/themes/themes.dart'
    show KritzelThemeScope;
import 'package:material_ui/material_ui.dart';

import '../support/golden.dart';
import '../support/look.dart';
import '../support/look_app.dart';
import '../support/media.dart';

/// The stage's dress in the app's look ([LookStageDress], ADR-0043; plan
/// design-settings-theater, T4) with the bundled fonts: the caption fonts a family may
/// choose, how much of the stage a caption hides, its contrast in every preset and tone, and
/// the frame's pieces. The overlay's layout rules: `caption_overlay_test.dart`.
void main() {
  const dress = LookStageDress();

  /// A line of [n] letters in words of five.
  String words(int n) =>
      List.generate(n, (i) => i % 6 == 5 ? ' ' : 'a').join().trimRight();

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

  Future<Rect> pump(
    WidgetTester tester,
    Size screen, {
    String preset = 'kids',
    CaptionStyle style = CaptionStyle.band,
    CaptionBackground background = CaptionBackground.soft,
    double textScale = 1,
    Locale locale = const Locale('en'),
  }) async {
    final media = await loadTestMedia(tester);
    await tester.runAsync(loadThemeFonts);
    setGoldenView(tester, screen, pixelRatio: 1);
    final box = StageGeometry.stageBox(screen);
    await tester.pumpWidget(scopedLookApp(
      preset: preset,
      media: media,
      locale: locale,
      textScale: textScale,
      disableAnimations: true,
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
              dress: dress,
              layout: layout,
            ),
          ),
        ]),
      ),
    ));
    await tester.pump();
    return box;
  }

  Future<void> show(WidgetTester tester, Caption line,
      {CaptionLight tone = CaptionLight.day, Rect? speaker}) async {
    // a line equal to the one before is the same caption to the notifier: start anew
    caption.value = null;
    facts.value = CaptionFacts(
        line: line,
        tone: tone,
        speaker: speaker,
        figures: [if (speaker != null) speaker],
        mouth: speaker?.topCenter.translate(0, speaker.height * 0.25));
    caption.value = line;
    await tester.pump();
    await tester.pump();
  }

  BuildContext lookContext(WidgetTester tester) =>
      tester.element(find.byType(CaptionOverlay));

  testWidgets('without a look around it, it wears the plain dress',
      (tester) async {
    // as a device test that builds the theater in a bare MaterialApp (shadows_test)
    late BuildContext bare;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
      bare = context;
      return const SizedBox();
    })));
    expect(dress.captionFonts(bare), isEmpty);
    final inks = dress.captionInks(bare, CaptionLight.day);
    expect(inks.plate, isNotNull);
    expect(dress.captionFill(bare, CaptionLight.day, CaptionBackground.solid),
        greaterThan(0.9));
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Column(children: [
                  dress.frameMark(context,
                      mark: StageMark.close, label: 'Close', onPressed: () {}),
                  dress.frameNote(context,
                      mark: StageMark.turnDevice, text: 'Turn'),
                  dress.subtitlePlate(context,
                      tone: CaptionLight.night,
                      fill: 0.7,
                      padding: EdgeInsets.zero,
                      child: Text('Hi',
                          style: dress.captionText(context,
                              tone: CaptionLight.night, fontSize: 20))),
                ]))));
    expect(tester.takeException(), isNull);
    expect(find.text('Hi'), findsOneWidget);
  });

  testWidgets('the caption fonts are the bundled reading fonts',
      (tester) async {
    await pump(tester, const Size(844, 390));
    final context = lookContext(tester);
    final fonts = dress.captionFonts(context);
    expect(fonts, isNotEmpty);
    expect(fonts, [...fonts]..sort());
    expect(fonts.toSet(),
        KritzelThemeScope.of(context).readingFontFactors.keys.toSet(),
        reason: 'every bundled reading font, nothing else');
    // each gives a text style of its own family
    for (final family in fonts) {
      final style = dress.captionText(context,
          tone: CaptionLight.day, fontSize: 20, fontFamily: family);
      expect(style.fontFamily, family);
    }
  });

  for (final preset in testPresets) {
    for (final (name, screen) in const [
      ('phone landscape', Size(844, 390)),
      ('phone portrait', Size(390, 844)),
      ('tablet landscape', Size(1180, 820)),
      ('tablet portrait', Size(820, 1180)),
    ]) {
      for (final scale in const [1.0, 2.0]) {
        testWidgets(
            'captions in the look fit and are not cut ($preset, $name, '
            'text scale $scale)', (tester) async {
          for (final locale in const [Locale('en'), Locale('de')]) {
            for (final background in CaptionBackground.values) {
              for (final tone in CaptionLight.values) {
                for (final style in CaptionStyle.values) {
                  final box = await pump(tester, screen,
                      preset: preset,
                      style: style,
                      background: background,
                      textScale: scale,
                      locale: locale);
                  final line = Caption(
                      speakerName: 'Frau Schmetterling',
                      role: const RoleId('a'),
                      text: locale.languageCode == 'de'
                          ? 'Kommst du mit mir über die große Wiese zum Teich?'
                          : 'Will you come with me across the big meadow?',
                      length: const Duration(seconds: 4));
                  await show(tester, line,
                      tone: tone,
                      speaker: const Rect.fromLTWH(700, 380, 220, 420));
                  final why = '$locale $background $tone $style';
                  expect(tester.takeException(), isNull, reason: why);
                  final now = layout.value;
                  expect(now, isNotNull, reason: why);
                  expect(
                      find.byKey(const ValueKey('captionText')), findsOneWidget,
                      reason: why);
                  // whole on the screen
                  final plate = now!.plate;
                  expect(plate.left, greaterThanOrEqualTo(-0.5), reason: why);
                  expect(plate.top, greaterThanOrEqualTo(-0.5), reason: why);
                  expect(plate.right, lessThanOrEqualTo(screen.width + 0.5),
                      reason: why);
                  expect(plate.bottom, lessThanOrEqualTo(screen.height + 0.5),
                      reason: why);
                  // a bubble lies on the stage
                  if (now.spot != null) {
                    expect(box.inflate(1).contains(plate.center), isTrue,
                        reason: why);
                  }
                  expect(now.lines,
                      lessThanOrEqualTo(style == CaptionStyle.band ? 2 : 3),
                      reason: why);
                }
              }
            }
          }
        });
      }
    }

    testWidgets('a subtitle hides little of the stage ($preset)',
        (tester) async {
      const screen = Size(844, 390);
      final box = await pump(tester, screen, preset: preset);
      final stage = box.width * box.height;
      // the acceptance's numbers: a usual line of 47 letters at most 8 % of the stage, the
      // longest page at most 11 %
      await show(tester, Caption(speakerName: 'Mia', text: words(44)));
      expect(layout.value!.pages, 1);
      final usual = layout.value!.plate;
      expect(usual.width * usual.height / stage, lessThanOrEqualTo(0.08),
          reason: '47 letters with the name: $usual of $box');
      var most = 0.0;
      await show(tester, Caption(speakerName: 'Mia', text: words(400)));
      most = math.max(
          most, layout.value!.plate.width * layout.value!.plate.height);
      expect(layout.value!.pages, greaterThan(1));
      expect(most / stage, lessThanOrEqualTo(0.11),
          reason: 'the longest page: ${layout.value!.plate} of $box');
    });

    testWidgets('caption contrast in the look ($preset)', (tester) async {
      await pump(tester, const Size(844, 390), preset: preset);
      final context = lookContext(tester);
      for (final tone in CaptionLight.values) {
        final inks = dress.captionInks(context, tone);
        for (final background in [
          CaptionBackground.soft,
          CaptionBackground.solid
        ]) {
          final fill = dress.captionFill(context, tone, background);
          expect(fill, inInclusiveRange(0.5, 1.0));
          for (final behind in const [Color(0xFF000000), Color(0xFFFFFFFF)]) {
            final plate =
                Color.alphaBlend(inks.plate.withValues(alpha: fill), behind);
            expect(_contrast(inks.text, plate), greaterThanOrEqualTo(4.5),
                reason: '$preset $tone $background over $behind');
          }
        }
        // "Text only": no fill; the letters against their own outline
        expect(dress.captionFill(context, tone, CaptionBackground.textOnly), 0);
        expect(_contrast(inks.text, inks.plate), greaterThanOrEqualTo(13),
            reason: '$preset $tone: letter against outline');
        final outlined = dress.captionText(context,
            tone: tone, fontSize: 20, outlined: true);
        final plain = dress.captionText(context, tone: tone, fontSize: 20);
        expect(outlined.shadows, isNotEmpty);
        expect(plain.color, inks.text);
      }
    });

    testWidgets('the frame\'s pieces in the look ($preset)', (tester) async {
      final media = await loadTestMedia(tester);
      await tester.runAsync(loadThemeFonts);
      setGoldenView(tester, const Size(844, 390), pixelRatio: 1);
      var closed = 0, again = 0;
      await tester.pumpWidget(scopedLookApp(
        preset: preset,
        media: media,
        textScale: 2,
        locale: const Locale('de'),
        disableAnimations: true,
        home: ColoredBox(
          color: Colors.black,
          child: Builder(
            builder: (context) => Column(children: [
              Align(
                alignment: Alignment.topRight,
                child: KeyedSubtree(
                  key: const ValueKey('mark'),
                  child: dress.frameMark(context,
                      mark: StageMark.close,
                      label: 'Schließen',
                      onPressed: () => closed++),
                ),
              ),
              KeyedSubtree(
                key: const ValueKey('again'),
                child: dress.endAction(context,
                    label: 'Nochmal spielen',
                    icon: Icons.replay,
                    primary: true,
                    onPressed: () => again++),
              ),
              KeyedSubtree(
                key: const ValueKey('note'),
                child: dress.frameNote(context,
                    mark: StageMark.turnDevice,
                    text: 'Dreh das Gerät: quer ist die Bühne größer.'),
              ),
            ]),
          ),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      final mark = tester.getSize(find.byKey(const ValueKey('mark')));
      expect(mark.width, greaterThanOrEqualTo(48));
      expect(mark.height, greaterThanOrEqualTo(48));
      expect(find.bySemanticsLabel('Schließen'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('mark')));
      await tester.tap(find.byKey(const ValueKey('again')));
      expect((closed, again), (1, 1));
      expect(tester.getSize(find.byKey(const ValueKey('again'))).height,
          greaterThanOrEqualTo(48));
      expect(tester.getRect(find.byKey(const ValueKey('note'))).right,
          lessThanOrEqualTo(844));
    });
  }
}

/// The contrast of two opaque colours (WCAG 2).
double _contrast(Color a, Color b) {
  double lum(Color c) {
    double lin(double v) => v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
  }

  final la = lum(a), lb = lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}
