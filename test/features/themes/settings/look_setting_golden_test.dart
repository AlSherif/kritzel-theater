// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/features/themes/themes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/golden.dart';
import '../../../support/look_app.dart';
import '../../../support/media.dart';

/// The goldens of choosing the look (plan look-setting, Acceptance): the first-start question
/// and the settings section "Look" in the kids' preset, at a phone's and a tablet's size, in
/// German, finished (reduced motion: nothing is caught half drawn). Kept at pixel ratio 1;
/// Linux is the reference (test/support/golden.dart).
void main() {
  const goldenKey = ValueKey('golden');
  const measureKey = ValueKey('measure');

  Future<void> show(WidgetTester tester, String name,
      {required Size size, required Widget home, bool measured = false}) async {
    final media = await loadTestMedia(tester);
    await tester.runAsync(loadThemeFonts);
    setGoldenView(tester, measured ? Size(size.width, 2400) : size,
        pixelRatio: 1);
    await tester.pumpWidget(RepaintBoundary(
      key: goldenKey,
      child: scopedLookApp(
        home: home,
        media: media,
        memory: const LookMemory(firstStartAsked: true),
        locale: const Locale('de'),
        disableAnimations: true,
      ),
    ));
    await tester.pumpAndSettle();
    if (measured) {
      final needed = tester.getSize(find.byKey(measureKey));
      setGoldenView(tester, Size(size.width, needed.height.ceilToDouble()),
          pixelRatio: 1);
      await tester.pumpAndSettle();
    }
    await expectGolden(tester, name, finder: find.byKey(goldenKey));
  }

  /// The section as the settings show it: on the ground, as wide as the screen allows (at
  /// most 720 points), as high as it needs.
  Widget section() => const Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            child: Padding(
              key: measureKey,
              padding: EdgeInsets.all(16),
              child: SizedBox(width: 720, child: LookSettingsSection()),
            ),
          ),
        ),
      );

  for (final (device, size) in const [
    ('phone', Size(390, 844)),
    ('tablet', Size(1024, 768)),
  ]) {
    testWidgets('the first-start question, kids, $device', (tester) async {
      await show(tester, 'look_first_start_kids_$device',
          size: size, home: const LookFirstStart());
    });

    testWidgets('the section Look, kids, $device', (tester) async {
      await show(tester, 'look_section_kids_$device',
          size: Size(device == 'phone' ? 390 : 752, 0),
          home: section(),
          measured: true);
    });
  }
}
