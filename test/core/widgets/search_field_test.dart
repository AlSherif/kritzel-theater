// SPDX-License-Identifier: AGPL-3.0-or-later

// The shared search field (plan library-polish, Decision 5): an X clears the text of every
// search or text filter in the app, tells the screen and keeps the focus.

import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/core/widgets/search_field.dart';
import 'package:material_ui/material_ui.dart';

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(1024, 1366), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

const _words = ['apple', 'banana', 'cherry'];

/// A screen with a filtered list, like the model picker.
class _Filtered extends StatefulWidget {
  const _Filtered(this.changes);

  final List<String> changes;

  @override
  State<_Filtered> createState() => _FilteredState();
}

class _FilteredState extends State<_Filtered> {
  var _query = '';

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SearchField(
              key: const ValueKey('search'),
              hintText: 'Search',
              onChanged: (value) {
                widget.changes.add(value);
                setState(() => _query = value);
              },
            ),
          ),
          for (final word in _words)
            if (word.contains(_query)) Text(word),
        ],
      );
}

void main() {
  Future<List<String>> pump(
      WidgetTester tester, Size size, String locale) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final changes = <String>[];
    await tester.pumpWidget(MaterialApp(
      locale: Locale(locale),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: _Filtered(changes)),
    ));
    return changes;
  }

  final clear = find.byKey(const ValueKey('search-clear'));

  for (final (size, label) in _sizes) {
    for (final (locale, tooltip) in [
      ('en', 'Clear search'),
      ('de', 'Suche löschen'),
    ]) {
      testWidgets(
          'the X shows only with text, clears it in one tap, tells the screen '
          'and keeps the focus ($label, $locale)', (tester) async {
        final changes = await pump(tester, size, locale);
        expect(clear, findsNothing);
        for (final word in _words) {
          expect(find.text(word), findsOneWidget);
        }

        await tester.enterText(find.byKey(const ValueKey('search')), 'an');
        await tester.pump();
        expect(find.text('banana'), findsOneWidget);
        expect(find.text('apple'), findsNothing);
        expect(clear, findsOneWidget);
        expect(find.byTooltip(tooltip), findsOneWidget);
        final target = tester.getSize(clear);
        expect(target.width, greaterThanOrEqualTo(searchClearTarget));
        expect(target.height, greaterThanOrEqualTo(searchClearTarget));
        expect(
            tester.getSemantics(clear),
            matchesSemantics(
                tooltip: tooltip,
                isButton: true,
                hasTapAction: true,
                hasFocusAction: true,
                isFocusable: true,
                hasEnabledState: true,
                isEnabled: true));

        await tester.tap(clear);
        await tester.pump();
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.controller!.text, isEmpty);
        expect(changes.last, '');
        for (final word in _words) {
          expect(find.text(word), findsOneWidget, reason: 'all shown again');
        }
        expect(clear, findsNothing);
        expect(field.focusNode!.hasFocus, isTrue);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a controller of the caller keeps the text and is cleared',
      (tester) async {
    final controller = TextEditingController(text: 'cherry');
    addTearDown(controller.dispose);
    final changes = <String>[];
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SearchField(
            hintText: 'Search', controller: controller, onChanged: changes.add),
      ),
    ));
    // A field that starts with text shows the X at once.
    final clear = find.byKey(const ValueKey('searchFieldClear'));
    expect(clear, findsOneWidget);
    await tester.tap(clear);
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(changes, ['']);
    expect(clear, findsNothing);
  });
}
