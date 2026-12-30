// SPDX-License-Identifier: AGPL-3.0-or-later

// The shared removable chip (plan exploration-fixes, U26): a 48 × 48 remove target, and a tap
// next to the × never removes; used by the tag editor and the AI's tag chips.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/removable_chip.dart';
import 'package:kritzel_theater/features/drawings/ai_scan/presentation/figure_fields.dart';
import 'package:kritzel_theater/features/drawings/library/presentation/tag_editor.dart';
import 'package:material_ui/material_ui.dart';
import '../support/look_app.dart';
import 'package:kritzel_theater/features/resources/resources.dart'
    show TagCategory, TagSet;

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(1024, 1366), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

void main() {
  Future<void> pump(WidgetTester tester, Size size, Widget child) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(lookScoped(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Center(child: child)),
    )));
  }

  /// Checks the remove target of [removeKey] (inside [chipKey]) and that a tap on the chip
  /// just before it removes nothing ([removed] counts removals).
  Future<void> checkTarget(WidgetTester tester, String chipKey,
      String removeKey, int Function() removed) async {
    final target = tester.getSize(find.byKey(ValueKey(removeKey)));
    expect(target.width, greaterThanOrEqualTo(48), reason: removeKey);
    expect(target.height, greaterThanOrEqualTo(48), reason: removeKey);
    final chip = tester.getRect(find.byKey(ValueKey(chipKey)));
    final remove = tester.getRect(find.byKey(ValueKey(removeKey)));
    await tester.tapAt(Offset(remove.left - 4, chip.center.dy));
    await tester.pump();
    expect(removed(), 0, reason: 'a tap next to the × keeps it');
    await tester.tap(find.byKey(ValueKey(removeKey)));
    await tester.pump();
    expect(removed(), 1);
  }

  for (final (size, label) in _sizes) {
    testWidgets(
        'RemovableChip: 48 px remove target, label taps select ($label)',
        (tester) async {
      var removed = 0;
      var selected = <bool>[];
      await pump(
          tester,
          size,
          RemovableChip(
            key: const ValueKey('chip'),
            label: 'Sword',
            removeKey: const ValueKey('remove'),
            removeTooltip: 'Remove Sword',
            onRemove: () => removed++,
            onSelected: selected.add,
          ));
      expect(tester.getSize(find.byKey(const ValueKey('chip'))).height,
          greaterThanOrEqualTo(48));
      await checkTarget(tester, 'chip', 'remove', () => removed);
      expect(selected, [true], reason: 'the tap next to the × selected it');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the tag editor\'s chips ($label)', (tester) async {
      final writes = <List<String>>[];
      await pump(
          tester,
          size,
          TagEditor(
              tags: const ['Knights'],
              suggestions: const [],
              onChanged: (tags) async {
                writes.add(tags);
                return tags;
              }));
      await checkTarget(
          tester, 'tagChip-Knights', 'tagRemove-Knights', () => writes.length);
      expect(writes.single, isEmpty);
    });

    testWidgets('the AI\'s tag chips ($label)', (tester) async {
      final changes = <TagSet>[];
      await pump(
          tester,
          size,
          AiTagChips(
              tags: TagSet({
                TagCategory.mood: ['cheerful'],
              }),
              onChanged: changes.add));
      await checkTarget(tester, 'aiTag-mood-cheerful',
          'aiTagRemove-mood-cheerful', () => changes.length);
      expect(changes.single.words, isEmpty);
    });
  }
}
