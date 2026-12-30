// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/app/home_figures.dart';
import 'package:material_ui/material_ui.dart';

import '../features/themes/screens/home_golden_test.dart'
    show MadeUpFigures, settleFigures;
import '../features/themes/screens/screen_golden.dart';
import '../support/carry_on.dart';
import '../support/golden.dart';

/// Home in the look (plan design-home-library, T1; "Checks for a converted screen"): at a
/// phone's and a tablet's size, both ways round, in English and German, at text scale 1.0
/// and 2.0, and in every preset.
void main() {
  const actions = [
    'homePlayStory',
    'homeCreateStory',
    'library',
    'scanDrawing',
    'playSampleShow',
  ];

  Future<void> pumpHome(WidgetTester tester, Size size,
      {String preset = 'kids',
      String locale = 'en',
      double textScale = 1,
      bool still = true,
      bool wideFigures = false}) async {
    await pumpScreen(tester,
        size: size,
        preset: preset,
        locale: Locale(locale),
        textScale: textScale,
        still: still,
        home: const StartScreen(),
        overrides: nothingToCarryOn(
            homeFigures: MadeUpFigures(wideFigures
                ? await madeUpSprite(tester, width: 176, height: 120)
                : await madeUpSprite(tester))));
    await settleFigures(tester);
  }

  Future<void> checkActions(WidgetTester tester) async {
    for (final key in actions) {
      final action = find.byKey(ValueKey(key));
      await tester.ensureVisible(action);
      await tester.pump();
      final size = tester.getSize(action);
      // a primary action is at least 64 points high, every other target 48
      expect(
          size.height, greaterThanOrEqualTo(actions.indexOf(key) < 3 ? 64 : 48),
          reason: key);
      expect(size.width, greaterThanOrEqualTo(48), reason: key);
      expect(action.hitTestable(), findsOneWidget, reason: key);
    }
    for (final key in const ['settings', 'hint-home']) {
      final size = tester.getSize(find.byKey(ValueKey(key)));
      expect(size.width, greaterThanOrEqualTo(48), reason: key);
      expect(size.height, greaterThanOrEqualTo(48), reason: key);
    }
    expect(tester.takeException(), isNull);
  }

  for (final MapEntry(key: label, value: size) in goldenSizes.entries) {
    for (final locale in const ['en', 'de']) {
      for (final textScale in const [1.0, 2.0]) {
        testWidgets(
            'home shows its name, actions and figures '
            '($label, $locale, text scale $textScale)', (tester) async {
          await pumpHome(tester, size, locale: locale, textScale: textScale);
          expect(tester.takeException(), isNull);
          expect(find.bySemanticsLabel('Kritzel-Theater'), findsOneWidget);
          expect(find.byKey(const ValueKey('homeFigures')), findsOneWidget);
          await checkActions(tester);
        });
      }
    }
  }

  for (final preset in const ['little', 'teens', 'grown']) {
    testWidgets('home in the preset $preset (phone, German, text scale 2.0)',
        (tester) async {
      await pumpHome(tester, screenPhone,
          preset: preset, locale: 'de', textScale: 2);
      await checkActions(tester);
    });
  }

  testWidgets(
      'a phone held sideways: the title on the left, the actions on the right, '
      '"Library" on the first screen (U13)', (tester) async {
    await pumpHome(tester, screenPhoneLandscape);
    final name = tester.getRect(find.byKey(const ValueKey('homeName')));
    final library = tester.getRect(find.byKey(const ValueKey('library')));
    expect(name.right, lessThan(library.left));
    expect(library.bottom, lessThanOrEqualTo(screenPhoneLandscape.height));
    expect(find.byKey(const ValueKey('library')).hitTestable(), findsOneWidget);
  });

  for (final locale in ['en', 'de']) {
    testWidgets(
        'a tablet held sideways ($locale): all five actions on the first screen, '
        'each at least 48 points high', (tester) async {
      const size = Size(1280, 740);
      await pumpHome(tester, size, locale: locale);
      for (final key in actions) {
        final action = find.byKey(ValueKey(key));
        expect(tester.getRect(action).bottom, lessThanOrEqualTo(size.height),
            reason: key);
        expect(action.hitTestable(), findsOneWidget, reason: key);
        // what is shown: the strip after the fitting
        final shown = tester.getRect(find
            .descendant(of: action, matching: find.byType(GestureDetector))
            .first);
        expect(shown.height, greaterThanOrEqualTo(48), reason: key);
      }
    });
  }

  testWidgets(
      'a tablet held sideways with enlarged text keeps its sizes and scrolls',
      (tester) async {
    await pumpHome(tester, const Size(1280, 740), textScale: 2);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('homeActions')),
            matching: find.byType(FittedBox)),
        findsNothing);
    await checkActions(tester);
  });

  testWidgets(
      'a tablet is not a stretched phone: a larger logo, strips of a '
      'strip\'s width', (tester) async {
    await pumpHome(tester, screenPhone);
    final phoneName =
        tester.getSize(find.byKey(const ValueKey('homeName'))).height;
    await pumpHome(tester, screenTablet);
    expect(tester.getSize(find.byKey(const ValueKey('homeName'))).height,
        greaterThan(phoneName * 1.3));
    expect(tester.getSize(find.byKey(const ValueKey('library'))).width,
        lessThan(screenTablet.width * 0.7));
  });

  testWidgets(
      'a narrow phone with three wide figures, German, text scale 2.0: '
      'the figures shrink, nothing overflows', (tester) async {
    await pumpHome(tester, const Size(320, 640),
        locale: 'de', textScale: 2, wideFigures: true);
    expect(find.byKey(const ValueKey('homeFigures')), findsOneWidget);
    await checkActions(tester);
  });

  testWidgets('turning the phone keeps the figures: they are not read again',
      (tester) async {
    await pumpHome(tester, screenPhone);
    final before = tester.state(find.byType(HomeFigures));
    await tester.binding.setSurfaceSize(screenPhoneLandscape);
    tester.view.physicalSize = screenPhoneLandscape;
    await tester.pump();
    await tester.pump();
    expect(tester.state(find.byType(HomeFigures)), same(before));
    await tester.binding.setSurfaceSize(null);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tapped figure waves once and comes to rest', (tester) async {
    await pumpHome(tester, screenPhone, still: false);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    final figure = find.byKey(const ValueKey('homeFigure-made-up-1'));
    Matrix4 turn() => tester
        .widget<Transform>(
            find.descendant(of: figure, matching: find.byType(Transform)))
        .transform;
    final rest = turn();
    await tester.tap(figure);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(turn(), isNot(rest));
    await tester.pumpAndSettle();
    expect(turn(), rest);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with reduced motion a tapped figure stays still',
      (tester) async {
    await pumpHome(tester, screenPhone);
    final figure = find.byKey(const ValueKey('homeFigure-made-up-1'));
    await tester.tap(figure);
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });
}
