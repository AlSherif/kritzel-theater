// SPDX-License-Identifier: AGPL-3.0-or-later

// The language check's dialogs and "Report this" (plan language-check, T3 and T4): the blocked
// package's rows with their places, words and fixes, a word marked as fine behind the parent
// gate, the flagged answer's "Show anyway" behind the gate, and the report's gate, its "Include
// the text" switch (off) and its mail draft; at phone and tablet sizes, in English and German.

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/ai_access/ai_access.dart';
import 'package:kritzel_theater/features/ai_access/gateway/data/mail_drafts.dart';
import 'package:kritzel_theater/features/ai_access/gateway/domain/ai_report.dart';
import 'package:kritzel_theater/features/ai_access/gateway/presentation/ai_providers.dart';
import 'package:kritzel_theater/features/ai_access/safety/safety.dart';
import 'package:kritzel_theater/features/ai_access/settings/presentation/fine_words_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../support/parent_gate.dart';
import '../../../support/finding.dart';
import '../../../support/look_app.dart';

const _sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

final class _FineWords implements FineWords {
  final words = <String>[];

  @override
  Future<List<String>> read() async => List.of(words);

  @override
  Future<void> add(String word) async => words.add(word);

  @override
  Future<void> remove(String word) async => words.remove(word);
}

final class _Mail extends MailDrafts {
  _Mail({this.opens = true});

  final bool opens;
  final opened = <Uri>[];

  @override
  Future<bool> open(Uri mailto) async {
    opened.add(mailto);
    return opens;
  }
}

void main() {
  late _FineWords fine;
  late _Mail mail;

  Future<void> pump(WidgetTester tester, Widget Function(BuildContext) body,
      {Size size = const Size(390, 844),
      Locale locale = const Locale('en'),
      bool mailOpens = true}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(const {});
    fine = _FineWords();
    mail = _Mail(opens: mailOpens);
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        ...lookOverrides(),
        fineWordsProvider.overrideWithValue(fine),
        mailDraftsProvider.overrideWithValue(mail),
      ],
      child: withLook(MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Builder(builder: body)),
      )),
    ));
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('the blocked package', () {
    test(
        'the audience\'s name per id: the looks\' names; an unknown id as kids',
        () {
      final en = lookupAppLocalizations(const Locale('en'));
      final de = lookupAppLocalizations(const Locale('de'));
      expect({
        for (final id in ['little', 'child', 'teen', 'someone-new'])
          id: (unsuitableAudienceName(en, id), unsuitableAudienceName(de, id))
      }, {
        'little': ('the little ones', 'die Kleinsten'),
        'child': ('kids', 'Kinder'),
        'teen': ('big kids and teens', 'Große'),
        'someone-new': ('kids', 'Kinder'),
      });
    });

    for (final locale in const [Locale('en'), Locale('de')]) {
      testWidgets(
          'a package blocked for the little ones names them '
          '(${locale.languageCode})', (tester) async {
        await pump(tester, locale: locale, (context) {
          return Center(
            child: FilledButton(
              key: const ValueKey('go'),
              onPressed: () => resolveUnsuitableInput(context,
                  audience: 'little',
                  findings: const [
                    (kind: 'prompt', ref: null, words: ['zonk']),
                  ],
                  placeOf: (kind, ref) =>
                      (place: 'Your idea', fixes: const <InputFix>[])),
              child: const Text('go'),
            ),
          );
        });
        await tap(tester, 'go');
        final l10n = lookupAppLocalizations(locale);
        expect(saying(l10n.unsuitableInputTitle(l10n.unsuitableAudienceLittle)),
            findsOneWidget);
        expect(
            l10n.unsuitableInputTitle(l10n.unsuitableAudienceLittle),
            contains(locale.languageCode == 'de'
                ? 'die Kleinsten'
                : 'the little ones'));
        expect(tester.takeException(), isNull);
      });
    }

    for (final (size, name) in _sizes) {
      for (final locale in const [Locale('en'), Locale('de')]) {
        testWidgets('rows, words and a fix ($name, ${locale.languageCode})',
            (tester) async {
          UnsuitableInputChoice? choice;
          var opened = 0;
          await pump(tester, size: size, locale: locale, (context) {
            return Center(
              child: FilledButton(
                key: const ValueKey('go'),
                onPressed: () async {
                  choice = await resolveUnsuitableInput(context,
                      audience: 'teen',
                      findings: const [
                        (kind: 'figureName', ref: 'f1', words: ['zonk']),
                        (kind: 'extraRules', ref: null, words: ['blah']),
                      ],
                      placeOf: (kind, ref) => (
                            place: 'Figure “Rumpel”',
                            fixes: [
                              InputFix('Rename', () async => opened++),
                            ],
                          ));
                },
                child: const Text('go'),
              ),
            );
          });
          await tap(tester, 'go');
          final l10n = AppLocalizations.of(
              tester.element(find.byKey(const ValueKey('unsuitableInput'))));
          expect(saying(l10n.unsuitableInputTitle(l10n.unsuitableAudienceTeen)),
              findsOneWidget);
          expect(saying('Figure “Rumpel”'), findsOneWidget);
          expect(saying(l10n.unsuitableWords('zonk')), findsOneWidget);
          expect(saying(l10n.unsuitablePlaceExtraRules), findsOneWidget);
          expect(actionSaying(l10n.unsuitableFixExtraRules), findsOneWidget);
          // No "send anyway"; "Try again" only once every word is fine.
          expect(
              find.byKey(const ValueKey('unsuitableTryAgain')), findsNothing);
          final fix = find.byKey(const ValueKey('unsuitableFix-0-0'));
          expect(tester.getSize(fix).height, greaterThanOrEqualTo(48));
          await tap(tester, 'unsuitableFix-0-0');
          expect(find.byKey(const ValueKey('unsuitableInput')), findsNothing);
          expect(opened, 1);
          expect(choice, UnsuitableInputChoice.fixed);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('a word marked as fine behind the parent gate, then try again',
        (tester) async {
      UnsuitableInputChoice? choice;
      await pump(tester, (context) {
        return Center(
          child: FilledButton(
            key: const ValueKey('go'),
            onPressed: () async {
              choice = await resolveUnsuitableInput(context,
                  audience: 'child',
                  findings: const [
                    (kind: 'prompt', ref: null, words: ['Mist']),
                  ],
                  placeOf: (kind, ref) =>
                      (place: 'Your idea', fixes: const <InputFix>[]));
            },
            child: const Text('go'),
          ),
        );
      });
      await tap(tester, 'go');
      await tap(tester, 'unsuitableMarkFine-0-Mist');
      // The gate first: nothing is stored before a parent answers.
      expect(fine.words, isEmpty);
      await passParentGate(tester);
      expect(fine.words, ['Mist']);
      expect(
          find.byKey(const ValueKey('unsuitableFine-0-Mist')), findsOneWidget);
      await tap(tester, 'unsuitableTryAgain');
      expect(choice, UnsuitableInputChoice.tryAgain);
    });

    testWidgets('closing sends nothing', (tester) async {
      UnsuitableInputChoice? choice;
      await pump(tester, (context) {
        return FilledButton(
          key: const ValueKey('go'),
          onPressed: () async {
            choice = await resolveUnsuitableInput(context,
                audience: 'child',
                findings: const [
                  (kind: 'unlabelled', ref: null, words: ['zonk']),
                ],
                placeOf: (kind, ref) => throw StateError('not asked'));
          },
          child: const Text('go'),
        );
      });
      await tap(tester, 'go');
      expect(find.byKey(const ValueKey('unsuitableFix-0-0')), findsNothing);
      await tap(tester, 'unsuitableClose');
      expect(choice, UnsuitableInputChoice.closed);
    });
  });

  group('the flagged answer', () {
    for (final (size, name) in [_sizes.first, _sizes.last]) {
      testWidgets('show anyway needs a parent ($name)', (tester) async {
        UnsuitableAnswerChoice? choice;
        await pump(tester, size: size, (context) {
          return FilledButton(
            key: const ValueKey('go'),
            onPressed: () async {
              choice = await resolveUnsuitable(context,
                  audience: 'child', words: const ['zonk']);
            },
            child: const Text('go'),
          );
        });
        await tap(tester, 'go');
        expect(find.byKey(const ValueKey('unsuitableRetry')), findsOneWidget);
        await tap(tester, 'unsuitableShowAnyway');
        expect(choice, isNull);
        await passParentGate(tester);
        expect(choice, UnsuitableAnswerChoice.showAnyway);
      });
    }

    testWidgets('without a kept answer there is no show anyway',
        (tester) async {
      await pump(tester, (context) {
        return FilledButton(
          key: const ValueKey('go'),
          onPressed: () => resolveUnsuitable(context,
              audience: 'teen', words: const ['zonk'], canShow: false),
          child: const Text('go'),
        );
      });
      await tap(tester, 'go');
      expect(find.byKey(const ValueKey('unsuitableShowAnyway')), findsNothing);
    });
  });

  group('report this', () {
    final report = ReportContext(
        date: DateTime.utc(2026, 12, 24, 9),
        slot: AiModelSlot.story,
        model: 'some/model',
        audience: 'child',
        text: 'Der Igel sagt Hallo.');

    for (final (size, name) in _sizes) {
      for (final locale in const [Locale('en'), Locale('de')]) {
        testWidgets(
            'the gate, then the draft without the text '
            '($name, ${locale.languageCode})', (tester) async {
          await pump(tester, size: size, locale: locale, (context) {
            return FilledButton(
              key: const ValueKey('go'),
              onPressed: () => reportAiOutput(context, report),
              child: reportThisLabel(context),
            );
          });
          await tap(tester, 'go');
          // The parent gate comes first.
          expect(find.byKey(const ValueKey('reportSheet')), findsNothing);
          await passParentGate(tester);
          expect(find.byKey(const ValueKey('reportSheet')), findsOneWidget);
          final include = tester.widget<SwitchListTile>(
              find.byKey(const ValueKey('reportIncludeText')));
          expect(include.value, isFalse);
          await tap(tester, 'reportWriteMail');
          expect(mail.opened, hasLength(1));
          final uri = mail.opened.single;
          expect(uri.scheme, 'mailto');
          expect(uri.path, supportAddress);
          final body = uri.queryParameters['body']!;
          expect(body, contains('Kritzel-Theater $reportAppVersion'));
          expect(body, contains('Slot: story'));
          expect(body, contains('Model: some/model'));
          expect(body, contains('Date: 2026-12-24'));
          expect(body, contains('Audience: child'));
          expect(body, isNot(contains('Igel')));
          expect(find.byKey(const ValueKey('reportSheet')), findsNothing);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('the text only when ticked; no mail app says where to write',
        (tester) async {
      await pump(tester, mailOpens: false, (context) {
        return FilledButton(
          key: const ValueKey('go'),
          onPressed: () => reportAiOutput(context, report),
          child: const Text('go'),
        );
      });
      await tap(tester, 'go');
      await passParentGate(tester);
      await tap(tester, 'reportIncludeText');
      await tap(tester, 'reportWriteMail');
      expect(mail.opened.single.queryParameters['body'],
          contains('Der Igel sagt Hallo.'));
      expect(find.byKey(const ValueKey('reportNoMailApp')), findsOneWidget);
    });

    testWidgets('a report without a text can\'t include one', (tester) async {
      await pump(tester, (context) {
        return FilledButton(
          key: const ValueKey('go'),
          onPressed: () => reportAiOutput(
              context, ReportContext(date: DateTime.utc(2026, 12, 24))),
          child: const Text('go'),
        );
      });
      await tap(tester, 'go');
      await passParentGate(tester);
      final include = tester.widget<SwitchListTile>(
          find.byKey(const ValueKey('reportIncludeText')));
      expect(include.onChanged, isNull);
    });

    test('the report names the app version of the pubspec', () {
      final version = RegExp(r'^version:\s*(\S+)', multiLine: true)
          .firstMatch(File('pubspec.yaml').readAsStringSync())!
          .group(1);
      expect(reportAppVersion, version);
    });
  });

  testWidgets('the fine words card lists and removes the words',
      (tester) async {
    await pump(tester,
        (context) => const SingleChildScrollView(child: FineWordsCard()));
    expect(find.byKey(const ValueKey('aiFineWordsEmpty')), findsOneWidget);
    await fine.add('Mist');
    final container =
        ProviderScope.containerOf(tester.element(find.byType(FineWordsCard)));
    container.invalidate(fineWordListProvider);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('aiFineWord-Mist')), findsOneWidget);
  });
}
