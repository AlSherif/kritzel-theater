// SPDX-License-Identifier: AGPL-3.0-or-later

// "What the AI asked for" (plan ai-wishes-and-test-stories, T4): the rows by count, the rows
// without a name, "since", Copy (exactly the header and the rows), Clear with its
// confirmation, the empty state; English and German; phone and tablet, portrait and
// landscape.

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/stories/ai_wishes/ai_wishes.dart';
import 'package:kritzel_theater/features/stories/ai_wishes/presentation/ai_wishes_screen.dart'
    show wishesText;
import 'package:material_ui/material_ui.dart';

import '../../../support/finding.dart';
import '../../../support/look_app.dart';

final class _Log implements AiWishLog {
  _Log(this.wishes);

  AiWishes wishes;
  var clears = 0;

  @override
  Future<void> record(Iterable<AiWish> asked) async {}

  @override
  Future<AiWishes> read() async => wishes;

  @override
  Future<void> clear() async {
    clears++;
    wishes = AiWishes.empty;
  }
}

AiWishes _some() => AiWishes(const [
      AiWishCount(AiWishKind.effect, null, 2),
      AiWishCount(AiWishKind.weather, 'aurora', 3),
      AiWishCount(AiWishKind('sound'), 'bell', 1),
    ], since: DateTime(2026, 12, 22));

void main() {
  String? clipboard;
  setUp(() => clipboard = null);

  Future<_Log> pump(WidgetTester tester, Size size, Locale locale,
      {AiWishes? wishes}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final log = _Log(wishes ?? _some());
    await tester.pumpWidget(ProviderScope(
      overrides: [...lookOverrides(), aiWishLogProvider.overrideWithValue(log)],
      child: withLook(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AiWishesScreen(),
      )),
    ));
    await tester.pumpAndSettle();
    return log;
  }

  for (final (size, label) in const [
    (Size(390, 844), 'phone portrait'),
    (Size(844, 390), 'phone landscape'),
    (Size(820, 1180), 'tablet portrait'),
    (Size(1366, 1024), 'tablet landscape'),
  ]) {
    for (final locale in const [Locale('en'), Locale('de')]) {
      final l10n = lookupAppLocalizations(locale);
      final lang = locale.languageCode;

      testWidgets('rows by count, since, copy and clear ($lang, $label)',
          (tester) async {
        final log = await pump(tester, size, locale);
        expect(saying(l10n.aiWishesTitle), findsOneWidget);
        expect(saying(l10n.aiWishesIntro), findsOneWidget);
        expect(
            saying(l10n.aiWishesSince(DateTime(2026, 12, 22))), findsOneWidget);
        double top(String key) =>
            tester.getTopLeft(find.byKey(ValueKey(key))).dy;
        expect(top('aiWish-0'), lessThan(top('aiWish-1')));
        expect(top('aiWish-1'), lessThan(top('aiWish-2')));
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('aiWish-0')),
                matching: saying(l10n.aiWishKindWeather)),
            findsOneWidget);
        expect(
            find.descendant(
                of: find.byKey(const ValueKey('aiWish-1')),
                matching: saying(l10n.aiWishesNoName)),
            findsOneWidget);
        expect(saying(l10n.aiWishKindOther('sound')), findsOneWidget);
        for (final key in ['aiWishesCopy', 'aiWishesClear']) {
          expect(tester.getSize(find.byKey(ValueKey(key))).height,
              greaterThanOrEqualTo(48));
        }

        await tester.ensureVisible(find.byKey(const ValueKey('aiWishesCopy')));
        await tester.tap(find.byKey(const ValueKey('aiWishesCopy')));
        await tester.pump();
        expect(saying(l10n.aiWishesCopied), findsOneWidget);
        final lines = clipboard!.split('\n');
        expect(lines, hasLength(4));
        expect(
            lines.first, startsWith(l10n.aiWishesCopyHeader(DateTime.now())));
        expect(lines.skip(1), [
          '${l10n.aiWishKindWeather}: aurora (3)',
          '${l10n.aiWishKindEffect}: ${l10n.aiWishesNoName} (2)',
          '${l10n.aiWishKindOther('sound')}: bell (1)',
        ]);
        // The note goes after its time.
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(saying(l10n.aiWishesCopied), findsNothing);

        // Clear: cancel keeps the list, confirm empties it.
        await tester.ensureVisible(find.byKey(const ValueKey('aiWishesClear')));
        await tester.tap(find.byKey(const ValueKey('aiWishesClear')));
        await tester.pumpAndSettle();
        expect(saying(l10n.aiWishesClearQuestion), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('aiWishesClearNo')));
        await tester.pumpAndSettle();
        expect(log.clears, 0);
        expect(find.byKey(const ValueKey('aiWish-0')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('aiWishesClear')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('aiWishesClearYes')));
        await tester.pumpAndSettle();
        expect(log.clears, 1);
        expect(find.byKey(const ValueKey('aiWishesEmpty')), findsOneWidget);
        expect(saying(l10n.aiWishesEmpty), findsOneWidget);
        expect(find.byKey(const ValueKey('aiWishesCopy')), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('the empty state ($lang, $label)', (tester) async {
        await pump(tester, size, locale, wishes: AiWishes.empty);
        expect(find.byKey(const ValueKey('aiWishesEmpty')), findsOneWidget);
        expect(find.byKey(const ValueKey('aiWishesSince')), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  test('the copied text holds the header and the rows, nothing else', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(wishesText(l10n, _some(), today: DateTime(2026, 12, 23)), '''
Kritzel-Theater: what the AI asked for (December 23, 2026)
Weather: aurora (3)
Stage effect: without a name (2)
Other (sound): bell (1)''');
  });
}
