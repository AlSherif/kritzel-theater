// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/app/app.dart';
import 'package:kritzel_theater/features/drawings/drawings.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/carry_on.dart';
import 'screen_golden.dart';

/// The goldens of home (plan design-home-library, T1): the kids' preset at a phone's and a
/// tablet's size and the phone held sideways, every other preset at the phone's size; with
/// three made-up figures as the decoration.
void main() {
  Future<List<Override>> overrides(WidgetTester tester) async => [
        ...nothingToCarryOn(
            homeFigures: MadeUpFigures(await madeUpSprite(tester))),
      ];

  for (final (name, size) in const [
    ('phone', screenPhone),
    ('phone_landscape', screenPhoneLandscape),
    ('tablet', screenTablet),
  ]) {
    testWidgets('home, kids, $name', (tester) async {
      await pumpScreen(tester,
          size: size,
          home: const StartScreen(),
          overrides: await overrides(tester));
      await settleFigures(tester);
      expect(find.byKey(const ValueKey('homeFigures')), findsOneWidget);
      await expectScreenGolden(tester, 'screen_home_kids_$name');
    });
  }

  for (final preset in const ['little', 'teens', 'grown']) {
    testWidgets('home, $preset, phone', (tester) async {
      await pumpScreen(tester,
          size: screenPhone,
          preset: preset,
          locale: const Locale('de'),
          home: const StartScreen(),
          overrides: await overrides(tester));
      await settleFigures(tester);
      await expectScreenGolden(tester, 'screen_home_${preset}_phone');
    });
  }
}

/// Lets the decoration's sprites decode (real work, outside the fake clock).
Future<void> settleFigures(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Three made-up figures, the newest first.
final class MadeUpFigures implements FigureCatalog {
  MadeUpFigures(this.sprite);

  final Uint8List sprite;

  @override
  Stream<void> get changes => const Stream.empty();

  @override
  Future<List<Figure>> figures(
          {DrawingId? drawing, bool withPlates = false}) async =>
      [
        for (final (i, name) in const ['Mia', 'Bo', 'Lu'].indexed)
          Figure(
              id: FigureId('made-up-$i'),
              drawing: const DrawingId('made-up'),
              defaultRole: DefaultRole.actor,
              name: name,
              box: PixelBox(x: 0, y: 0, width: 120, height: 160),
              createdAt: DateTime.utc(2026, 12, 30, 10, i)),
      ];

  @override
  Future<Uint8List?> spriteBytes(FigureId id) async => sprite;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
