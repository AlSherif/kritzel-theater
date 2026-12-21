// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kritzel_theater/core/l10n/app_localizations.dart';
import 'package:kritzel_theater/features/audio/dictation/data/dictation_preferences.dart';
import 'package:kritzel_theater/features/audio/dictation/dictation.dart';
import 'package:kritzel_theater/features/audio/playback/playback.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dictation_fakes.dart';

const sizes = [
  (Size(390, 844), 'phone portrait'),
  (Size(844, 390), 'phone landscape'),
  (Size(820, 1180), 'tablet portrait'),
  (Size(1366, 1024), 'tablet landscape'),
];

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  late List<String> texts;
  late List<String> partials;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    texts = [];
    partials = [];
  });

  Future<void> pump(WidgetTester tester, FakeDictation dictation,
      {Size size = const Size(390, 844),
      Locale locale = const Locale('en'),
      Duration afterSpeech = const Duration(seconds: 4)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        dictationProvider.overrideWithValue(dictation),
        dictationPreferencesProvider.overrideWithValue(DictationPreferences()),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: DictationButton(
                onText: texts.add,
                onPartial: partials.add,
                afterSpeech: afterSpeech),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tapMic(WidgetTester tester) async {
    await tester.tap(key('dictationButton'));
    await tester.pumpAndSettle();
  }

  Future<void> holdGate(WidgetTester tester) async {
    final hold =
        await tester.startGesture(tester.getCenter(key('parentGateHold')));
    for (var i = 0; i < 22; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await hold.up();
    await tester.pumpAndSettle();
  }

  Future<bool> allowed() => DictationPreferences().allowDeviceService();

  testWidgets(
      'holds the sound focus from the tap until listening ends (plan '
      'screen-hints)', (tester) async {
    final dictation = FakeDictation(DictationAvailability.onDevice);
    await pump(tester, dictation);
    final focus =
        ProviderScope.containerOf(tester.element(key('dictationButton')))
            .read(soundFocusProvider);
    final hint = focus.claim(SoundUse.hint);
    await tapMic(tester);
    expect(hint.held, isFalse, reason: 'a playing hint stops');
    expect(focus.holder?.use, SoundUse.dictation);
    dictation.hear('Hello', isFinal: true);
    await dictation.end();
    await tester.pumpAndSettle();
    expect(focus.holder, isNull);
    expect(texts, ['Hello']);
  });

  for (final (size, label) in sizes) {
    group('on a $label', () {
      testWidgets('on the device: listens, shows the words, hands the text on',
          (tester) async {
        final dictation = FakeDictation(DictationAvailability.onDevice);
        await pump(tester, dictation, size: size);
        expect(tester.getSize(key('dictationButton')).height,
            greaterThanOrEqualTo(DictationButton.dimension));

        await tapMic(tester);
        expect(dictation.listens, [('en-US', true)]);
        expect(find.text('Listening…'), findsOneWidget);
        expect(find.byIcon(Icons.stop), findsOneWidget);

        dictation.hear('A dragon');
        await tester.pumpAndSettle();
        expect(find.text('A dragon'), findsOneWidget);
        expect(partials, ['A dragon']);

        dictation.hear('A dragon who is afraid of the dark', isFinal: true);
        await dictation.end();
        await tester.pumpAndSettle();
        expect(texts, ['A dragon who is afraid of the dark']);
        expect(find.byIcon(Icons.mic), findsOneWidget);
        expect(key('dictationLiveText'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('allowed by a parent: the device service, no question',
          (tester) async {
        await DictationPreferences().setAllowDeviceService(true);
        final dictation = FakeDictation(DictationAvailability.deviceService);
        await pump(tester, dictation, size: size);
        await tapMic(tester);
        expect(key('dictationExplain'), findsNothing);
        expect(dictation.listens, [('en-US', false)]);
      });

      testWidgets('allowed, but on the device works: on the device',
          (tester) async {
        await DictationPreferences().setAllowDeviceService(true);
        final dictation = FakeDictation(DictationAvailability.onDevice);
        await pump(tester, dictation, size: size);
        await tapMic(tester);
        expect(dictation.listens, [('en-US', true)]);
      });

      testWidgets('only the device service: explains; type instead',
          (tester) async {
        final dictation = FakeDictation(DictationAvailability.deviceService);
        await pump(tester, dictation, size: size);
        await tapMic(tester);
        expect(key('dictationExplain'), findsOneWidget);
        expect(find.textContaining('Apple or Google'), findsOneWidget);
        await tester.tap(key('dictationTypeInstead'));
        await tester.pumpAndSettle();
        expect(dictation.listens, isEmpty);
        expect(await allowed(), isFalse);
        expect(tester.takeException(), isNull);
      });

      testWidgets('explains, the parent gate is closed: nothing changes',
          (tester) async {
        final dictation = FakeDictation(DictationAvailability.deviceService);
        await pump(tester, dictation, size: size);
        await tapMic(tester);
        await tester.tap(key('dictationAskGrownUp'));
        await tester.pumpAndSettle();
        expect(key('parentGate'), findsOneWidget);
        await tester.tap(key('parentGateCancel'));
        await tester.pumpAndSettle();
        expect(dictation.listens, isEmpty);
        expect(await allowed(), isFalse);
      });

      testWidgets('explains, the parent allows: saved on, then listens',
          (tester) async {
        final dictation = FakeDictation(DictationAvailability.deviceService);
        await pump(tester, dictation, size: size);
        await tapMic(tester);
        await tester.tap(key('dictationAskGrownUp'));
        await tester.pumpAndSettle();
        await holdGate(tester);
        expect(await allowed(), isTrue);
        expect(dictation.listens, [('en-US', false)]);
        expect(tester.takeException(), isNull);
      });

      testWidgets('nothing can listen: explains, the button stays',
          (tester) async {
        final dictation = FakeDictation(DictationAvailability.none);
        await pump(tester, dictation, size: size);
        await tapMic(tester);
        expect(key('dictationNone'), findsOneWidget);
        await tester.tap(key('dictationNoneOk'));
        await tester.pumpAndSettle();
        expect(dictation.listens, isEmpty);
        expect(key('dictationButton'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('switched off again: the next tap explains again',
      (tester) async {
    await DictationPreferences().setAllowDeviceService(true);
    final dictation = FakeDictation(DictationAvailability.deviceService);
    await pump(tester, dictation);
    await tapMic(tester);
    expect(dictation.listens, [('en-US', false)]);
    await dictation.end();
    await tester.pumpAndSettle();

    await DictationPreferences().setAllowDeviceService(false);
    await tapMic(tester);
    expect(key('dictationExplain'), findsOneWidget);
    expect(dictation.listens, hasLength(1));
  });

  testWidgets('a tap while listening stops, and the words count',
      (tester) async {
    final dictation = FakeDictation(DictationAvailability.onDevice);
    await pump(tester, dictation);
    await tapMic(tester);
    dictation.hear('Once upon a time');
    await tester.pumpAndSettle();
    await tapMic(tester);
    expect(dictation.stops, 1);
    expect(texts, ['Once upon a time']);
  });

  testWidgets('stops by itself after a pause in speech', (tester) async {
    final dictation = FakeDictation(DictationAvailability.onDevice);
    await pump(tester, dictation, afterSpeech: const Duration(seconds: 2));
    await tapMic(tester);
    dictation.hear('A cat');
    await tester.pump(const Duration(seconds: 1));
    expect(dictation.stops, 0);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(dictation.stops, 1);
    expect(texts, ['A cat']);
  });

  testWidgets('a refused permission says how to allow it', (tester) async {
    final dictation = FakeDictation(DictationAvailability.onDevice);
    await pump(tester, dictation);
    await tapMic(tester);
    dictation.current!
        .addError(const DictationFailure(DictationProblem.permissionDenied));
    await tester.pumpAndSettle();
    expect(
        find.text(lookupAppLocalizations(const Locale('en'))
            .dictationPermissionDenied),
        findsOneWidget);
    expect(find.byIcon(Icons.mic), findsOneWidget);
    expect(texts, isEmpty);
  });

  testWidgets('German: listens in German and explains in German',
      (tester) async {
    final dictation = FakeDictation(DictationAvailability.deviceService);
    await pump(tester, dictation, locale: const Locale('de'));
    await tapMic(tester);
    final l10n = lookupAppLocalizations(const Locale('de'));
    expect(find.text(l10n.dictationExplainTitle), findsOneWidget);
    await tester.tap(key('dictationAskGrownUp'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.dictationGateAction), findsOneWidget);
    await holdGate(tester);
    expect(dictation.listens, [('de-DE', false)]);
  });
}
